// slide-capture: picture and sound for Slide Replay on Windows, what gpu-screen-recorder is on Linux.
//
//   slide-capture list
//       says as JSON which microphones there are, which one is the usual one and which programs have sound.
//   slide-capture record <window|screen> <fps> <height> <stamp> <track>... -- <ffmpeg> <what to do with it>...
//       records the window of WoW or its screen until its own input is closed. <height> 0 keeps the size. A track is app:<program>|<program>
//       or mic:<id>, without an id the usual one. ffmpeg gets the picture as input 0 and all tracks together as input 1, two channels each.
//       Once it begins, the file <stamp> gets the time of the first picture in microseconds.
//
// Both follow one clock from the first picture on, so they stay together: a picture for every tick, the last one again if there is no new one,
// and silence wherever a program says nothing. The picture is made small and turned into NV12 on the graphics card.
// Needs nothing but Windows 10 2004 or newer.
#define NOMINMAX
#include <windows.h>
#include <dwmapi.h>
#include <d3d11_4.h>
#include <dxgi1_2.h>
#include <d3dcompiler.h>
#include <audioclient.h>
#include <audioclientactivationparams.h>
#include <audiopolicy.h>
#include <mmdeviceapi.h>
#include <functiondiscoverykeys_devpkey.h>
#include <tlhelp32.h>
#include <windows.graphics.capture.interop.h>
#include <windows.graphics.directx.direct3d11.interop.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Metadata.h>
#include <winrt/Windows.Graphics.Capture.h>
#include <winrt/Windows.Graphics.DirectX.Direct3D11.h>
#include <winrt/Windows.Security.Authorization.AppCapabilityAccess.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <thread>
#include <vector>

using winrt::check_hresult;
using winrt::com_ptr;
using namespace winrt::Windows::Graphics::Capture;
using std::wstring;

constexpr int RATE = 48000;
constexpr UINT WIDEST = 4096;              // more than that no H.264 encoder on a graphics card takes
constexpr int64_t SECOND = 10'000'000;     // everything counts in 100 ns
constexpr int64_t LATE = RATE / 10;        // sound is handed on so many samples later, that long it may take to arrive
constexpr int64_t RING = RATE * 8;
constexpr size_t WAITING = 200'000'000;    // bytes of pictures that wait for ffmpeg at most

std::atomic<bool> ended = false;

[[noreturn]] void fail(const char* what, HRESULT code = 0) {
    fprintf(stderr, "slide-capture: %s (0x%08lX)\n", what, code);
    fflush(stderr);
    ExitProcess(1);
}

int64_t now() {
    static const int64_t frequency = [] { LARGE_INTEGER f; QueryPerformanceFrequency(&f); return f.QuadPart; }();
    LARGE_INTEGER count;
    QueryPerformanceCounter(&count);
    return count.QuadPart / frequency * SECOND + count.QuadPart % frequency * SECOND / frequency;
}

std::string utf8(const wstring& text) {
    std::string out(WideCharToMultiByte(CP_UTF8, 0, text.data(), (int)text.size(), nullptr, 0, nullptr, nullptr), 0);
    WideCharToMultiByte(CP_UTF8, 0, text.data(), (int)text.size(), out.data(), (int)out.size(), nullptr, nullptr);
    return out;
}

// ---- programs and windows

wstring stem(const wstring& path) {
    wstring name = path.substr(path.find_last_of(L'\\') + 1);
    return name.substr(0, name.rfind(L'.'));
}

wstring program(DWORD process) {
    wchar_t path[MAX_PATH * 4]; DWORD size = ARRAYSIZE(path);
    winrt::handle opened{OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, process)};
    return opened && QueryFullProcessImageNameW(opened.get(), 0, path, &size) ? stem(path) : L"";
}

bool among(const std::vector<wstring>& names, const wstring& name) {
    return std::any_of(names.begin(), names.end(), [&](auto& one) { return !_wcsicmp(one.c_str(), name.c_str()); });
}

// The programs with these names, only the first of each family: the sound of those they started comes along.
std::set<DWORD> running(const std::vector<wstring>& names) {
    std::map<DWORD, DWORD> parents;
    winrt::file_handle shot{CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)};
    PROCESSENTRY32W entry{sizeof entry};
    for (BOOL more = shot && Process32FirstW(shot.get(), &entry); more; more = Process32NextW(shot.get(), &entry))
        if (among(names, stem(entry.szExeFile))) parents[entry.th32ProcessID] = entry.th32ParentProcessID;
    std::set<DWORD> found;
    for (auto [process, parent] : parents)
        if (!parents.count(parent)) found.insert(process);
    return found;
}

// The biggest window of WoW. Its launcher and crash reporter are other programs.
HWND game() {
    struct Search { HWND found; LONG size; } search{nullptr, -1};
    EnumWindows([](HWND window, LPARAM asked) {
        auto& search = *(Search*)asked;
        wchar_t title[64]; DWORD process = 0; RECT area;
        if (!IsWindowVisible(window) || !GetWindowTextW(window, title, ARRAYSIZE(title)) || wcscmp(title, L"World of Warcraft")) return TRUE;
        GetWindowThreadProcessId(window, &process);
        if (!among({L"Wow", L"Wow-ARM64"}, program(process)) || !GetWindowRect(window, &area)) return TRUE;
        LONG size = (area.right - area.left) * (area.bottom - area.top);
        if (size > search.size) search = {window, size};
        return TRUE;
    }, (LPARAM)&search);
    return search.found;
}

// ---- sound

struct Track {
    std::mutex lock;
    std::vector<float> ring = std::vector<float>(RING * 2);
    int64_t given = 0;  // everything before that is handed on already

    void add(int64_t place, const float* sound, int64_t frames) {
        std::lock_guard hold(lock);
        for (int64_t i = std::max<int64_t>(0, given - place); i < frames && place + i < given + RING; i++)
            for (int side = 0; side < 2; side++) ring[(place + i) % RING * 2 + side] += sound[i * 2 + side];
    }
};

const WAVEFORMATEX FORMAT{WAVE_FORMAT_IEEE_FLOAT, 2, RATE, RATE * 8, 8, 32, 0};
constexpr DWORD CONVERTED = AUDCLNT_STREAMFLAGS_AUTOCONVERTPCM | AUDCLNT_STREAMFLAGS_SRC_DEFAULT_QUALITY;

// What one program says, or a microphone.
class Source {
    com_ptr<IAudioClient> client;
    com_ptr<IAudioCaptureClient> capture;
    winrt::handle ready{CreateEventW(nullptr, FALSE, FALSE, nullptr)};
    int64_t next = -1;

    struct Answer : winrt::implements<Answer, IActivateAudioInterfaceCompletionHandler, IAgileObject> {
        winrt::handle done{CreateEventW(nullptr, TRUE, FALSE, nullptr)};
        HRESULT __stdcall ActivateCompleted(IActivateAudioInterfaceAsyncOperation*) noexcept override { SetEvent(done.get()); return S_OK; }
    };

    void begin(DWORD flags) {
        check_hresult(client->Initialize(AUDCLNT_SHAREMODE_SHARED, flags | CONVERTED | AUDCLNT_STREAMFLAGS_EVENTCALLBACK, 2 * SECOND, 0, &FORMAT, nullptr));
        check_hresult(client->SetEventHandle(ready.get()));
        check_hresult(client->GetService(IID_PPV_ARGS(capture.put())));
        check_hresult(client->Start());
    }

public:
    explicit Source(DWORD process) {
        AUDIOCLIENT_ACTIVATION_PARAMS wanted{AUDIOCLIENT_ACTIVATION_TYPE_PROCESS_LOOPBACK};
        wanted.ProcessLoopbackParams = {process, PROCESS_LOOPBACK_MODE_INCLUDE_TARGET_PROCESS_TREE};
        PROPVARIANT asked{};
        asked.vt = VT_BLOB, asked.blob.cbSize = sizeof wanted, asked.blob.pBlobData = (BYTE*)&wanted;
        auto answer = winrt::make_self<Answer>();
        com_ptr<IActivateAudioInterfaceAsyncOperation> operation;
        check_hresult(ActivateAudioInterfaceAsync(VIRTUAL_AUDIO_DEVICE_PROCESS_LOOPBACK, __uuidof(IAudioClient), &asked, answer.get(), operation.put()));
        if (WaitForSingleObject(answer->done.get(), 5000)) check_hresult(E_FAIL);
        HRESULT result; com_ptr<IUnknown> made;
        check_hresult(operation->GetActivateResult(&result, made.put()));
        check_hresult(result);
        client = made.as<IAudioClient>();
        begin(AUDCLNT_STREAMFLAGS_LOOPBACK);
    }

    explicit Source(IMMDevice* microphone) {
        check_hresult(microphone->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, client.put_void()));
        begin(0);
    }

    // Takes what has arrived. False once the device is gone.
    bool read(Track& track, int64_t start) {
        UINT32 frames;
        HRESULT code;
        while (SUCCEEDED(code = capture->GetNextPacketSize(&frames)) && frames) {
            BYTE* data; DWORD flags; UINT64 at = 0;
            if (FAILED(code = capture->GetBuffer(&data, &frames, &flags, nullptr, &at))) break;
            int64_t heard = (int64_t)at, latest = now();
            if (flags & AUDCLNT_BUFFERFLAGS_TIMESTAMP_ERROR || heard > latest + SECOND || heard < latest - 3 * SECOND) heard = latest - frames * SECOND / RATE;
            int64_t place = (heard - start) * RATE / SECOND;
            if (next < 0 || std::abs(place - next) > RATE / 50) next = place;
            // The clock of a sound card runs a little differently. One sample more or less now and then, before it adds up to a gap.
            int64_t off = place - next, whole = frames;
            if (off < -RATE / 400 && whole > 1) whole--;
            if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT)) {
                track.add(next, (float*)data, whole);
                if (off > RATE / 400) track.add(next + whole, (float*)data + (whole - 1) * 2, 1);
            }
            next += whole + (off > RATE / 400);
            capture->ReleaseBuffer(frames);
        }
        return SUCCEEDED(code);
    }
};

com_ptr<IMMDeviceEnumerator> devices() {
    return winrt::create_instance<IMMDeviceEnumerator>(__uuidof(MMDeviceEnumerator), CLSCTX_ALL);
}

wstring id_of(IMMDevice* device) {
    LPWSTR id = nullptr;
    if (FAILED(device->GetId(&id))) return L"";
    wstring out = id;
    CoTaskMemFree(id);
    return out;
}

com_ptr<IMMDevice> microphone(const wstring& id) {
    com_ptr<IMMDevice> found;
    if (id.empty()) devices()->GetDefaultAudioEndpoint(eCapture, eConsole, found.put());
    else devices()->GetDevice(id.c_str(), found.put());
    DWORD state = 0;
    return found && SUCCEEDED(found->GetState(&state)) && state == DEVICE_STATE_ACTIVE ? found : nullptr;
}

// Everything that is heard during a recording: reads all sources, and looks every second whether one came or went.
class Sound {
    struct Wanted { std::vector<wstring> programs; bool mic = false; wstring id; };
    std::vector<Wanted> wanted;
    std::vector<std::unique_ptr<Track>> tracks;
    std::map<std::pair<size_t, wstring>, std::unique_ptr<Source>> sources;
    std::mutex lock;
    std::atomic<int64_t> start = 0;
    std::thread watching, reading;

    void watch() {
        winrt::init_apartment();
        while (!ended) {
            look();
            for (int i = 0; i < 10 && !ended; i++) Sleep(100);
        }
    }

    void look() {
        std::map<std::pair<size_t, wstring>, std::function<std::unique_ptr<Source>()>> there;
        for (size_t i = 0; i < wanted.size(); i++) {
            if (wanted[i].mic) {
                if (auto device = microphone(wanted[i].id)) there[{i, id_of(device.get())}] = [device] { return std::make_unique<Source>(device.get()); };
            } else for (DWORD process : running(wanted[i].programs)) there[{i, std::to_wstring(process)}] = [process] { return std::make_unique<Source>(process); };
        }
        {
            std::lock_guard hold(lock);
            for (auto one = sources.begin(); one != sources.end();) one = there.count(one->first) ? std::next(one) : sources.erase(one);
        }
        for (auto& [key, open] : there) {
            {
                std::lock_guard hold(lock);
                if (sources.count(key)) continue;
            }
            try {
                auto source = open();
                std::lock_guard hold(lock);
                sources[key] = std::move(source);
            } catch (const winrt::hresult_error& error) {
                static std::set<std::pair<size_t, wstring>> told;
                if (told.insert(key).second) fprintf(stderr, "slide-capture: no sound from %s (0x%08lX)\n", utf8(key.second).c_str(), (unsigned long)error.code().value);
            }
        }
    }

    void read() {
        std::lock_guard hold(lock);
        for (auto one = sources.begin(); one != sources.end();) one = one->second->read(*tracks[one->first.first], start) ? std::next(one) : sources.erase(one);
    }

    // Hands on all tracks side by side, a tenth of a second after it was heard.
    void pump(HANDLE pipe) {
        winrt::init_apartment();
        SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_HIGHEST);
        std::vector<float> out;
        int64_t given = 0, last = INT64_MAX;
        while (given < last) {
            Sleep(10);
            read();
            if (ended && last == INT64_MAX) last = (now() - start) * RATE / SECOND;
            int64_t until = std::min(last, (now() - start) * RATE / SECOND - LATE), frames = until - given;
            if (frames <= 0) continue;
            frames = std::min(frames, RING / 2);
            size_t wide = tracks.size() * 2;
            out.assign(frames * wide, 0);
            for (size_t t = 0; t < tracks.size(); t++) {
                std::lock_guard hold(tracks[t]->lock);
                for (int64_t i = 0; i < frames; i++)
                    for (int side = 0; side < 2; side++) std::swap(out[i * wide + t * 2 + side], tracks[t]->ring[(given + i) % RING * 2 + side]);
                tracks[t]->given = given + frames;
            }
            given += frames;
            DWORD written;
            if (!WriteFile(pipe, out.data(), (DWORD)(out.size() * sizeof(float)), &written, nullptr)) { ended = true; break; }
        }
        CloseHandle(pipe);
    }

public:
    explicit Sound(const std::vector<wstring>& asked) {
        for (auto& track : asked) {
            Wanted one;
            wstring rest = track.substr(4);
            if (track.starts_with(L"mic:")) one.mic = true, one.id = rest;
            else for (size_t at = 0; at <= rest.size();) {
                size_t end = std::min(rest.find(L'|', at), rest.size());
                one.programs.push_back(rest.substr(at, end - at));
                at = end + 1;
            }
            wanted.push_back(one);
            tracks.push_back(std::make_unique<Track>());
        }
    }

    size_t channels() { return tracks.size() * 2; }

    // The first look happens at once, so what runs already is heard from the first picture on.
    void open() { look(); }

    void begin(int64_t when, HANDLE pipe) {
        start = when;
        reading = std::thread(&Sound::pump, this, pipe);
        watching = std::thread(&Sound::watch, this);
    }

    void join() { reading.join(); watching.join(); }
};

// ---- picture

struct Size { UINT width, height; };

const char SHADER[] = R"(
Texture2D picture : register(t0);
SamplerState smooth : register(s0);
cbuffer Sizes : register(b0) { float2 source; float2 target; };
struct Corner { float4 place : SV_Position; float2 at : TEXCOORD; };
Corner corner(uint i : SV_VertexID) {
    Corner c;
    c.at = float2((i << 1) & 2, i & 2);
    c.place = float4(c.at * float2(2, -2) + float2(-1, 1), 0, 1);
    return c;
}
// One smooth sample covers two pixels. Whoever makes the picture smaller than half needs more of them.
float3 seen(float2 at) {
    float2 off = max(0, source / target - 2) / 2 / source;
    float3 sum = 0;
    [unroll] for (int i = 0; i < 4; i++) sum += picture.Sample(smooth, at + off * float2(i & 1 ? 1 : -1, i & 2 ? 1 : -1)).rgb;
    return sum / 4;
}
float light(Corner c) : SV_Target { return dot(seen(c.at), float3(0.2126, 0.7152, 0.0722)) * 219 / 255 + 16.0 / 255; }
// The colour of two by two pixels belongs to the left edge of them.
float2 colour(Corner c) : SV_Target {
    float2 half_pixel = float2(0.5, 0) / target;
    float2 left = c.at - half_pixel;
    float3 rgb = (seen(left - half_pixel) + seen(left + half_pixel)) / 2;
    float y = dot(rgb, float3(0.2126, 0.7152, 0.0722));
    return float2((rgb.b - y) / 1.8556, (rgb.r - y) / 1.5748) * 224 / 255 + 128.0 / 255;
})";

// Turns pictures of any size into NV12 of one size and brings them to the main memory.
class Shrinker {
    ID3D11Device* device;
    ID3D11DeviceContext* context;
    Size size;
    com_ptr<ID3D11VertexShader> corner;
    com_ptr<ID3D11PixelShader> light, colour;
    com_ptr<ID3D11SamplerState> smooth;
    com_ptr<ID3D11Buffer> sizes;
    com_ptr<ID3D11Texture2D> drawn[2];
    com_ptr<ID3D11RenderTargetView> targets[2];
    struct Slot { com_ptr<ID3D11Texture2D> part[2]; } slots[4];

    com_ptr<ID3DBlob> compile(const char* entry, const char* kind) {
        com_ptr<ID3DBlob> code, errors;
        HRESULT result = D3DCompile(SHADER, sizeof SHADER - 1, nullptr, nullptr, nullptr, entry, kind, D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, code.put(), errors.put());
        if (FAILED(result)) fail(errors ? (char*)errors->GetBufferPointer() : "the shader", result);
        return code;
    }

public:
    Shrinker(ID3D11Device* device, ID3D11DeviceContext* context, Size size) : device(device), context(context), size(size) {
        auto code = compile("corner", "vs_4_0");
        check_hresult(device->CreateVertexShader(code->GetBufferPointer(), code->GetBufferSize(), nullptr, corner.put()));
        code = compile("light", "ps_4_0");
        check_hresult(device->CreatePixelShader(code->GetBufferPointer(), code->GetBufferSize(), nullptr, light.put()));
        code = compile("colour", "ps_4_0");
        check_hresult(device->CreatePixelShader(code->GetBufferPointer(), code->GetBufferSize(), nullptr, colour.put()));
        CD3D11_SAMPLER_DESC sampling{CD3D11_DEFAULT{}};
        check_hresult(device->CreateSamplerState(&sampling, smooth.put()));
        CD3D11_BUFFER_DESC numbers{16, D3D11_BIND_CONSTANT_BUFFER};
        check_hresult(device->CreateBuffer(&numbers, nullptr, sizes.put()));
        for (int part = 0; part < 2; part++) {
            CD3D11_TEXTURE2D_DESC form{part ? DXGI_FORMAT_R8G8_UNORM : DXGI_FORMAT_R8_UNORM, size.width >> part, size.height >> part, 1, 1, D3D11_BIND_RENDER_TARGET};
            check_hresult(device->CreateTexture2D(&form, nullptr, drawn[part].put()));
            check_hresult(device->CreateRenderTargetView(drawn[part].get(), nullptr, targets[part].put()));
            form.BindFlags = 0, form.Usage = D3D11_USAGE_STAGING, form.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
            for (auto& slot : slots) check_hresult(device->CreateTexture2D(&form, nullptr, slot.part[part].put()));
        }
    }

    static constexpr int SLOTS = ARRAYSIZE(slots);

    // The part `area` of a picture goes into a slot, as big as it fits, with black around it.
    void draw(ID3D11Texture2D* picture, Size area, int slot) {
        D3D11_TEXTURE2D_DESC form;
        picture->GetDesc(&form);
        com_ptr<ID3D11Texture2D> copy;
        area = {std::min(area.width, form.Width), std::min(area.height, form.Height)};
        if (!area.width || !area.height) return;
        CD3D11_TEXTURE2D_DESC readable{form.Format, area.width, area.height, 1, 1, D3D11_BIND_SHADER_RESOURCE};
        com_ptr<ID3D11ShaderResourceView> view;
        if (form.BindFlags & D3D11_BIND_SHADER_RESOURCE && area.width == form.Width && area.height == form.Height) {
            check_hresult(device->CreateShaderResourceView(picture, nullptr, view.put()));
        } else {
            // While a window changes its size, its picture is only a corner of a bigger one.
            check_hresult(device->CreateTexture2D(&readable, nullptr, copy.put()));
            CD3D11_BOX box{0, 0, 0, (LONG)area.width, (LONG)area.height, 1};
            context->CopySubresourceRegion(copy.get(), 0, 0, 0, 0, picture, 0, &box);
            check_hresult(device->CreateShaderResourceView(copy.get(), nullptr, view.put()));
        }
        float scale = std::min((float)size.width / area.width, (float)size.height / area.height);
        float wide = std::min(std::round(area.width * scale / 2) * 2, (float)size.width), high = std::min(std::round(area.height * scale / 2) * 2, (float)size.height);
        float left = std::floor((size.width - wide) / 4) * 2, top = std::floor((size.height - high) / 4) * 2;
        float numbers[4] = {(float)area.width, (float)area.height, wide, high};
        context->UpdateSubresource(sizes.get(), 0, nullptr, numbers, 0, 0);
        ID3D11Buffer* buffer = sizes.get(); ID3D11SamplerState* sampling = smooth.get(); ID3D11ShaderResourceView* seen = view.get();
        context->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
        context->VSSetShader(corner.get(), nullptr, 0);
        context->PSSetConstantBuffers(0, 1, &buffer);
        context->PSSetSamplers(0, 1, &sampling);
        context->PSSetShaderResources(0, 1, &seen);
        for (int part = 0; part < 2; part++) {
            const float black[2][4] = {{16 / 255.f}, {128 / 255.f, 128 / 255.f}};
            ID3D11RenderTargetView* target = targets[part].get();
            CD3D11_VIEWPORT place{left / (1 << part), top / (1 << part), wide / (1 << part), high / (1 << part)};
            context->OMSetRenderTargets(1, &target, nullptr);
            context->ClearRenderTargetView(target, black[part]);
            context->RSSetViewports(1, &place);
            context->PSSetShader(part ? colour.get() : light.get(), nullptr, 0);
            context->Draw(3, 0);
            context->CopyResource(slots[slot].part[part].get(), drawn[part].get());
        }
        seen = nullptr;
        context->PSSetShaderResources(0, 1, &seen);
        context->Flush();
    }

    std::shared_ptr<std::vector<BYTE>> fetch(int slot) {
        auto out = std::make_shared<std::vector<BYTE>>((size_t)size.width * size.height * 3 / 2);
        BYTE* to = out->data();
        for (int part = 0; part < 2; part++) {
            D3D11_MAPPED_SUBRESOURCE mapped;
            check_hresult(context->Map(slots[slot].part[part].get(), 0, D3D11_MAP_READ, 0, &mapped));
            for (UINT row = 0; row < size.height >> part; row++, to += size.width) memcpy(to, (BYTE*)mapped.pData + row * mapped.RowPitch, size.width);
            context->Unmap(slots[slot].part[part].get(), 0);
        }
        return out;
    }

    std::shared_ptr<std::vector<BYTE>> black() {
        auto out = std::make_shared<std::vector<BYTE>>((size_t)size.width * size.height * 3 / 2, (BYTE)16);
        std::fill(out->begin() + (size_t)size.width * size.height, out->end(), (BYTE)128);
        return out;
    }
};

// Where pictures come from. A new one is only there until the next is asked for.
struct Camera {
    virtual ~Camera() = default;
    virtual ID3D11Texture2D* look(Size& area) = 0;  // null if nothing changed
    virtual bool gone() = 0;
};

// Windows Graphics Capture: a window, also behind others, or a whole screen.
class GraphicsCamera : public Camera {
    winrt::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice device{nullptr};
    GraphicsCaptureItem item{nullptr};
    Direct3D11CaptureFramePool pool{nullptr};
    GraphicsCaptureSession session{nullptr};
    Direct3D11CaptureFrame frame{nullptr};
    com_ptr<ID3D11Texture2D> picture;
    HWND window;
    HMONITOR screen;
    winrt::Windows::Graphics::SizeInt32 size{};
    static constexpr auto FORM = winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized;

    static bool has(const wchar_t* property) {
        return winrt::Windows::Foundation::Metadata::ApiInformation::IsPropertyPresent(L"Windows.Graphics.Capture.GraphicsCaptureSession", property);
    }

public:
    GraphicsCamera(ID3D11Device* card, HWND window, HMONITOR screen) : window(window), screen(screen) {
        com_ptr<IDXGIDevice> dxgi;
        check_hresult(card->QueryInterface(dxgi.put()));
        winrt::com_ptr<::IInspectable> made;
        check_hresult(CreateDirect3D11DeviceFromDXGIDevice(dxgi.get(), made.put()));
        device = made.as<winrt::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice>();
        auto factory = winrt::get_activation_factory<GraphicsCaptureItem, IGraphicsCaptureItemInterop>();
        check_hresult(window ? factory->CreateForWindow(window, winrt::guid_of<GraphicsCaptureItem>(), winrt::put_abi(item))
                             : factory->CreateForMonitor(screen, winrt::guid_of<GraphicsCaptureItem>(), winrt::put_abi(item)));
        size = item.Size();
        size = {std::max(size.Width, 1), std::max(size.Height, 1)};
        pool = Direct3D11CaptureFramePool::CreateFreeThreaded(device, FORM, 3, size);
        session = pool.CreateCaptureSession(item);
        if (borderless()) session.IsBorderRequired(false);
        else fprintf(stderr, "slide-capture: with a yellow border\n");
        // Since Windows 11 24H2 there is a time that has to pass between two pictures. Half of one at 120 a second, so none is left out.
        if (has(L"MinUpdateInterval")) session.MinUpdateInterval(std::chrono::microseconds(4000));
        session.StartCapture();
    }

    ~GraphicsCamera() {
        try { session.Close(); pool.Close(); } catch (const winrt::hresult_error&) {}
    }

    // Before Windows 11 there is always a yellow border around what is recorded. From then on Windows leaves it out for those who ask first,
    // unless its settings say no (Privacy, Screenshot borders).
    static bool borderless() {
        static const bool allowed = [] {
            if (!has(L"IsBorderRequired")) return false;
            try {
                auto answer = GraphicsCaptureAccess::RequestAccessAsync(GraphicsCaptureAccessKind::Borderless).get();
                return answer == winrt::Windows::Security::Authorization::AppCapabilityAccess::AppCapabilityAccessStatus::Allowed;
            } catch (const winrt::hresult_error&) {
                return false;
            }
        }();
        return allowed;
    }

    ID3D11Texture2D* look(Size& area) override {
        Direct3D11CaptureFrame newest{nullptr};
        while (auto next = pool.TryGetNextFrame()) newest = next;
        if (!newest) return nullptr;
        frame = newest;
        auto access = frame.Surface().as<::Windows::Graphics::DirectX::Direct3D11::IDirect3DDxgiInterfaceAccess>();
        picture = nullptr;
        check_hresult(access->GetInterface(IID_PPV_ARGS(picture.put())));
        auto content = frame.ContentSize();
        area = {(UINT)std::max(content.Width, 0), (UINT)std::max(content.Height, 0)};
        if (content != size && content.Width > 0 && content.Height > 0) {
            size = content;
            pool.Recreate(device, FORM, 3, size);
        }
        return picture.get();
    }

    // There is an event for that too, but it only comes to programs with a loop for messages.
    bool gone() override {
        MONITORINFO about{sizeof about};
        return window ? !IsWindow(window) : !GetMonitorInfoW(screen, &about);
    }
};

// Desktop Duplication: a whole screen without the yellow border, for Windows 10. The mouse isn't in it, so it is drawn here.
class DesktopCamera : public Camera {
    com_ptr<ID3D11DeviceContext> context;
    com_ptr<IDXGIOutputDuplication> copies;
    com_ptr<ID3D11Texture2D> desktop, picture;
    MONITORINFO screen{sizeof screen};
    bool lost = false, any = false;
    POINT mouse{};

public:
    DesktopCamera(ID3D11Device* card, IDXGIOutput* output) {
        DXGI_OUTPUT_DESC about;
        check_hresult(output->GetDesc(&about));
        GetMonitorInfoW(about.Monitor, &screen);
        card->GetImmediateContext(context.put());
        com_ptr<IDXGIOutput1> better;
        check_hresult(output->QueryInterface(better.put()));
        check_hresult(better->DuplicateOutput(card, copies.put()));
        DXGI_OUTDUPL_DESC form;
        copies->GetDesc(&form);
        CD3D11_TEXTURE2D_DESC kept{DXGI_FORMAT_B8G8R8A8_UNORM, form.ModeDesc.Width, form.ModeDesc.Height, 1, 1, D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE};
        check_hresult(card->CreateTexture2D(&kept, nullptr, desktop.put()));
        kept.MiscFlags = D3D11_RESOURCE_MISC_GDI_COMPATIBLE;
        check_hresult(card->CreateTexture2D(&kept, nullptr, picture.put()));
    }

    ID3D11Texture2D* look(Size& area) override {
        DXGI_OUTDUPL_FRAME_INFO about;
        com_ptr<IDXGIResource> found;
        HRESULT code = copies->AcquireNextFrame(0, &about, found.put());
        if (code == DXGI_ERROR_WAIT_TIMEOUT) return nullptr;
        if (FAILED(code)) { lost = true; return nullptr; }
        if (about.LastPresentTime.QuadPart || !any) context->CopyResource(desktop.get(), found.as<ID3D11Texture2D>().get()), any = true;
        copies->ReleaseFrame();
        context->CopyResource(picture.get(), desktop.get());
        CURSORINFO cursor{sizeof cursor};
        ICONINFO shape;
        if (GetCursorInfo(&cursor) && cursor.flags & CURSOR_SHOWING && GetIconInfo(cursor.hCursor, &shape)) {
            HDC canvas;
            auto surface = picture.as<IDXGISurface1>();
            if (SUCCEEDED(surface->GetDC(FALSE, &canvas))) {
                DrawIconEx(canvas, cursor.ptScreenPos.x - screen.rcMonitor.left - (int)shape.xHotspot, cursor.ptScreenPos.y - screen.rcMonitor.top - (int)shape.yHotspot,
                           cursor.hCursor, 0, 0, 0, nullptr, DI_NORMAL | DI_DEFAULTSIZE);
                surface->ReleaseDC(nullptr);
            }
            DeleteObject(shape.hbmMask);
            if (shape.hbmColor) DeleteObject(shape.hbmColor);
        }
        D3D11_TEXTURE2D_DESC form;
        picture->GetDesc(&form);
        area = {form.Width, form.Height};
        return picture.get();
    }

    bool gone() override { return lost; }
};

// ---- the recording

// Gives pictures to ffmpeg. If it falls behind, the last one is repeated, so the time stays right.
class Writer {
    std::deque<std::shared_ptr<std::vector<BYTE>>> waiting;
    std::shared_ptr<std::vector<BYTE>> last;
    size_t bytes = 0;
    bool done = false;
    std::mutex lock;
    std::condition_variable news;
    std::thread thread;

public:
    explicit Writer(HANDLE pipe) : thread([this, pipe] {
        SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_ABOVE_NORMAL);
        std::shared_ptr<std::vector<BYTE>> before;
        for (;;) {
            std::unique_lock hold(lock);
            news.wait(hold, [&] { return done || !waiting.empty(); });
            if (waiting.empty()) break;
            auto picture = waiting.front();
            waiting.pop_front();
            if (picture != before) bytes -= picture->size();
            before = picture;
            hold.unlock();
            DWORD written;
            for (size_t at = 0; at < picture->size(); at += written)
                if (!WriteFile(pipe, picture->data() + at, (DWORD)(picture->size() - at), &written, nullptr)) { ended = true; CloseHandle(pipe); return; }
        }
        CloseHandle(pipe);
    }) {}

    void give(std::shared_ptr<std::vector<BYTE>> picture) {
        std::lock_guard hold(lock);
        if (last && bytes > WAITING) picture = last;
        if (picture != last) bytes += picture->size();
        last = picture;
        waiting.push_back(last);
        news.notify_one();
    }

    void finish() {
        { std::lock_guard hold(lock); done = true; news.notify_one(); }
        thread.join();
    }
};

wstring in_quotes(const wstring& part) {
    if (!part.empty() && part.find_first_of(L" \t\"") == wstring::npos) return part;
    wstring out = L"\"";
    size_t slashes = 0;
    for (wchar_t letter : part) {
        if (letter == L'"') out.append(slashes + 1, L'\\');
        slashes = letter == L'\\' ? slashes + 1 : 0;
        out += letter;
    }
    return out.append(slashes, L'\\') + L"\"";
}

struct Card { com_ptr<IDXGIAdapter1> adapter; com_ptr<IDXGIOutput> output; };

// The graphics card this screen is plugged into.
Card card_of(HMONITOR screen) {
    com_ptr<IDXGIFactory1> factory;
    check_hresult(CreateDXGIFactory1(IID_PPV_ARGS(factory.put())));
    Card card;
    for (UINT i = 0; factory->EnumAdapters1(i, card.adapter.put()) == S_OK; i++, card.adapter = nullptr) {
        for (UINT j = 0; card.adapter->EnumOutputs(j, card.output.put()) == S_OK; j++, card.output = nullptr) {
            DXGI_OUTPUT_DESC about;
            if (SUCCEEDED(card.output->GetDesc(&about)) && about.Monitor == screen) return card;
        }
    }
    return {};
}

com_ptr<ID3D11Device> open_card(IDXGIAdapter1* adapter) {
    com_ptr<ID3D11Device> device;
    const UINT flags = D3D11_CREATE_DEVICE_BGRA_SUPPORT;
    if (adapter && SUCCEEDED(D3D11CreateDevice(adapter, D3D_DRIVER_TYPE_UNKNOWN, nullptr, flags, nullptr, 0, D3D11_SDK_VERSION, device.put(), nullptr, nullptr))) return device;
    for (auto kind : {D3D_DRIVER_TYPE_HARDWARE, D3D_DRIVER_TYPE_WARP})
        if (SUCCEEDED(D3D11CreateDevice(nullptr, kind, nullptr, flags, nullptr, 0, D3D11_SDK_VERSION, device.put(), nullptr, nullptr))) return device;
    fail("no graphics card can be used");
}

int record(const std::vector<wstring>& asked) {
    bool whole = asked[0] != L"window";
    int fps = _wtoi(asked[1].c_str());
    UINT height = _wtoi(asked[2].c_str());
    const wstring& stamp = asked[3];
    auto split = std::find(asked.begin() + 4, asked.end(), L"--");
    if (fps < 1 || asked.end() - split < 2) return 2;
    Sound sound({asked.begin() + 4, split});

    // The variable is for tests: it takes the way of Windows 10 everywhere.
    bool duplicate = whole && (!GraphicsCamera::borderless() || GetEnvironmentVariableW(L"SLIDE_CAPTURE_DUPLICATE", nullptr, 0));

    HWND window = game();
    if (!window && !whole) fail("the window of World of Warcraft is not there");
    HMONITOR screen = MonitorFromWindow(window, MONITOR_DEFAULTTOPRIMARY);
    MONITORINFO about{sizeof about};
    GetMonitorInfoW(screen, &about);
    auto device = open_card(card_of(screen).adapter.get());
    com_ptr<ID3D11DeviceContext> context;
    device->GetImmediateContext(context.put());
    device.as<ID3D11Multithread>()->SetMultithreadProtected(TRUE);
    // The game keeps the card busy, and what is asked for here is little. If Windows says no, it goes on without.
    if (auto dxgi = device.try_as<IDXGIDevice>()) dxgi->SetGPUThreadPriority(7);

    std::unique_ptr<Camera> camera;
    auto open = [&]() -> HRESULT {
        // Another one may have come: the game starts anew, a screen was switched off or got another size.
        if (HWND there = game(); there && there != window) window = there, screen = MonitorFromWindow(window, MONITOR_DEFAULTTOPRIMARY);
        else if (!GetMonitorInfoW(screen, &about)) screen = MonitorFromWindow(window, MONITOR_DEFAULTTOPRIMARY);
        try {
            if (!whole) {
                if (IsWindow(window)) camera = std::make_unique<GraphicsCamera>(device.get(), window, nullptr);
            } else if (Card now = duplicate ? card_of(screen) : Card{}; now.output) camera = std::make_unique<DesktopCamera>(device.get(), now.output.get());
            else if (!duplicate) camera = std::make_unique<GraphicsCamera>(device.get(), nullptr, screen);
        } catch (const winrt::hresult_error& error) {
            return error.code().value;
        }
        return camera ? S_OK : E_FAIL;
    };
    HRESULT code = open();
    // Some laptops don't give their screen away like that. With a yellow border is better than not at all.
    if (!camera && duplicate) duplicate = false, code = open();
    if (!camera) fail("nothing can be recorded there", code);

    // A minimized window has no size worth keeping: it opens on its screen again.
    RECT area = about.rcMonitor;
    if (!whole && !IsIconic(window)) DwmGetWindowAttribute(window, DWMWA_EXTENDED_FRAME_BOUNDS, &area, sizeof area);
    double scale = std::min({1.0, (double)WIDEST / (area.right - area.left), height ? (double)height / (area.bottom - area.top) : 1.0});
    Size size{std::max(2u, (UINT)((area.right - area.left) * scale / 2 + 0.01) * 2), std::max(2u, (UINT)((area.bottom - area.top) * scale / 2 + 0.01) * 2)};
    Shrinker shrinker(device.get(), context.get(), size);
    sound.open();

    // ffmpeg reads the picture from its input and the sound from a pipe with a name.
    SECURITY_ATTRIBUTES inherited{sizeof inherited, nullptr, TRUE};
    HANDLE theirs, ours;
    if (!CreatePipe(&theirs, &ours, &inherited, size.width * size.height * 3 / 2)) fail("no pipe", GetLastError());
    SetHandleInformation(ours, HANDLE_FLAG_INHERIT, 0);
    wstring name = L"\\\\.\\pipe\\slide-capture-" + std::to_wstring(GetCurrentProcessId());
    HANDLE heard = CreateNamedPipeW(name.c_str(), PIPE_ACCESS_OUTBOUND | FILE_FLAG_FIRST_PIPE_INSTANCE, PIPE_TYPE_BYTE | PIPE_REJECT_REMOTE_CLIENTS, 1, 1 << 20, 0, 0, nullptr);
    if (heard == INVALID_HANDLE_VALUE) fail("no pipe for the sound", GetLastError());
    std::vector<wstring> command{split[1], L"-probesize", L"32", L"-analyzeduration", L"0", L"-f", L"rawvideo", L"-pixel_format", L"nv12", L"-video_size", std::to_wstring(size.width) + L"x" + std::to_wstring(size.height),
        L"-framerate", std::to_wstring(fps), L"-color_range", L"tv", L"-colorspace", L"bt709", L"-color_primaries", L"bt709", L"-color_trc", L"bt709", L"-i", L"pipe:0",
        L"-probesize", L"32", L"-analyzeduration", L"0", L"-f", L"f32le", L"-sample_rate", std::to_wstring(RATE), L"-ch_layout", std::to_wstring(sound.channels()) + L"c", L"-i", name};
    command.insert(command.end(), split + 2, asked.end());
    wstring line;
    for (auto& part : command) line += (line.empty() ? L"" : L" ") + in_quotes(part);
    STARTUPINFOW how{sizeof how};
    how.dwFlags = STARTF_USESTDHANDLES;
    how.hStdInput = theirs;
    how.hStdOutput = how.hStdError = GetStdHandle(STD_ERROR_HANDLE);
    SetHandleInformation(how.hStdError, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
    PROCESS_INFORMATION ffmpeg;
    if (!CreateProcessW(nullptr, line.data(), nullptr, nullptr, TRUE, CREATE_NO_WINDOW, nullptr, nullptr, &how, &ffmpeg)) fail("ffmpeg does not start", GetLastError());
    CloseHandle(theirs);
    CloseHandle(ffmpeg.hThread);
    // Whoever started this ends it by closing its input, also by ending itself. ffmpeg then gets to the end of both and finishes the file.
    std::thread([] {
        char any[64]; DWORD read;
        while (ReadFile(GetStdHandle(STD_INPUT_HANDLE), any, sizeof any, &read, nullptr) && read) {}
        ended = true;
    }).detach();
    std::thread([process = ffmpeg.hProcess, name] {
        WaitForSingleObject(process, INFINITE);
        ended = true;
        // If it ended before it asked for the sound, nobody else ever will.
        CreateFileW(name.c_str(), GENERIC_READ, 0, nullptr, OPEN_EXISTING, 0, nullptr);
    }).detach();
    HANDLE timer = CreateWaitableTimerExW(nullptr, nullptr, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);

    // The clock starts with the first picture. A window that shows nothing yet doesn't hold it up for long.
    Size seen{};
    ID3D11Texture2D* picture = nullptr;
    for (int64_t until = now() + SECOND / 2; !(picture = camera->look(seen)) && now() < until && !ended;) Sleep(2);
    int64_t start = now();
    FILETIME clock;
    GetSystemTimePreciseAsFileTime(&clock);
    if (FILE* file = _wfopen(stamp.c_str(), L"w")) {
        fprintf(file, "0 %lld", (long long)(((int64_t)clock.dwHighDateTime << 32 | clock.dwLowDateTime) - 116444736000000000) / 10);
        fclose(file);
    }
    // ffmpeg asks for the sound only after it got a picture.
    std::thread connecting([&sound, heard, start] {
        ConnectNamedPipe(heard, nullptr);
        sound.begin(start, heard);
    });

    // Each picture needs a moment on the card. The ones before the last two are fetched, so nothing waits for it.
    Writer writer(ours);
    auto last = shrinker.black();
    std::deque<int> drawn;
    int slot = 0;
    int64_t looked = start;
    auto hand_on = [&](size_t keep) {
        for (; drawn.size() > keep; drawn.pop_front()) {
            if (drawn.front() >= 0) last = shrinker.fetch(drawn.front());
            writer.give(last);
        }
    };
    SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_HIGHEST);
    try {
        for (int64_t tick = 0; !ended; tick++) {
            int64_t left = start + tick * SECOND / fps - now();
            if (left > 0) {
                LARGE_INTEGER due{.QuadPart = -left};
                SetWaitableTimer(timer, &due, 0, nullptr, nullptr, FALSE);
                WaitForSingleObject(timer, 1000);
            }
            if (tick && camera) picture = left > -SECOND / fps ? camera->look(seen) : nullptr;
            if (picture) shrinker.draw(picture, seen, slot), drawn.push_back(slot), slot = (slot + 1) % Shrinker::SLOTS;
            else drawn.push_back(-1);
            picture = nullptr;
            hand_on(2);
            if (camera && camera->gone()) camera.reset();
            if (!camera && now() - looked > SECOND / 4) looked = now(), open();
        }
        hand_on(0);
    } catch (const winrt::hresult_error& error) {
        fprintf(stderr, "slide-capture: the graphics card stopped (0x%08lX)\n", (unsigned long)error.code().value);
        ended = true;
    }
    writer.finish();
    connecting.join();
    sound.join();
    DWORD result = 1;
    WaitForSingleObject(ffmpeg.hProcess, 8000);
    GetExitCodeProcess(ffmpeg.hProcess, &result);
    fflush(stderr);
    ExitProcess(result);
}

// ---- what there is

wstring json(const wstring& text) {
    wstring out = L"\"";
    for (wchar_t letter : text) {
        wchar_t code[8];
        if (letter == L'"' || letter == L'\\') out += L'\\', out += letter;
        else if (letter < 32) swprintf(code, 8, L"\\u%04x", letter), out += code;
        else out += letter;
    }
    return out + L"\"";
}

int list() {
    wstring microphones, playing;
    auto all = devices();
    com_ptr<IMMDeviceCollection> found;
    UINT count = 0;
    if (SUCCEEDED(all->EnumAudioEndpoints(eCapture, DEVICE_STATE_ACTIVE, found.put()))) found->GetCount(&count);
    for (UINT i = 0; i < count; i++) {
        com_ptr<IMMDevice> device; com_ptr<IPropertyStore> about; PROPVARIANT name{};
        if (FAILED(found->Item(i, device.put())) || FAILED(device->OpenPropertyStore(STGM_READ, about.put())) || FAILED(about->GetValue(PKEY_Device_FriendlyName, &name))) continue;
        microphones += (microphones.empty() ? L"" : L", ") + json(id_of(device.get())) + L": " + json(name.vt == VT_LPWSTR ? name.pwszVal : L"Microphone");
        PropVariantClear(&name);
    }
    com_ptr<IMMDevice> usual;
    all->GetDefaultAudioEndpoint(eCapture, eConsole, usual.put());
    std::set<wstring> names;
    found = nullptr, count = 0;
    if (SUCCEEDED(all->EnumAudioEndpoints(eRender, DEVICE_STATE_ACTIVE, found.put()))) found->GetCount(&count);
    for (UINT i = 0; i < count; i++) {
        com_ptr<IMMDevice> device; com_ptr<IAudioSessionManager2> manager; com_ptr<IAudioSessionEnumerator> sessions; int heard = 0;
        if (FAILED(found->Item(i, device.put())) || FAILED(device->Activate(__uuidof(IAudioSessionManager2), CLSCTX_ALL, nullptr, manager.put_void()))
            || FAILED(manager->GetSessionEnumerator(sessions.put())) || FAILED(sessions->GetCount(&heard))) continue;
        for (int j = 0; j < heard; j++) {
            com_ptr<IAudioSessionControl> session; DWORD process = 0;
            if (FAILED(sessions->GetSession(j, session.put()))) continue;
            auto more = session.try_as<IAudioSessionControl2>();
            if (more && more->IsSystemSoundsSession() != S_OK && SUCCEEDED(more->GetProcessId(&process)) && process) names.insert(program(process));
        }
    }
    names.erase(L"");
    for (auto& name : names) playing += (playing.empty() ? L"" : L", ") + json(name);
    printf("%s\n", utf8(L"{\"microphones\": {" + microphones + L"}, \"usual\": " + json(usual ? id_of(usual.get()) : L"") + L", \"playing\": [" + playing + L"], \"borderless\": "
        + (GraphicsCamera::borderless() ? L"true" : L"false") + L"}").c_str());
    return 0;
}

int wmain(int count, wchar_t** given) {
    std::vector<wstring> asked(given + 1, given + count);
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    winrt::init_apartment();
    try {
        if (asked.size() == 1 && asked[0] == L"list") return list();
        if (asked.size() > 6 && asked[0] == L"record") return record({asked.begin() + 1, asked.end()});
    } catch (const winrt::hresult_error& error) {
        fail(utf8(wstring(error.message())).c_str(), error.code().value);
    }
    fprintf(stderr, "slide-capture list, or slide-capture record <window|screen> <fps> <height> <stamp> <track>... -- <ffmpeg> ...\n");
    return 2;
}
