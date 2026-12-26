// "Slide Replay.exe": runs the app with the Python beside it. So it has a name and an icon of its own in Windows, and no black window.
#include <windows.h>
#include <string>
#include <vector>

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    wchar_t path[32768];
    GetModuleFileNameW(nullptr, path, ARRAYSIZE(path));
    std::wstring self = path, folder = self.substr(0, self.find_last_of(L'\\')), script = folder + L"\\slide-replay";
    HMODULE python = LoadLibraryExW((folder + L"\\python\\" PYTHON).c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
    auto run = python ? (int (*)(int, wchar_t**))GetProcAddress(python, "Py_Main") : nullptr;
    if (!run) {
        MessageBoxW(nullptr, L"Parts of Slide Replay are missing. Install it once more.", L"Slide Replay", MB_ICONERROR);
        return 1;
    }
    std::vector<wchar_t*> asked{path, (wchar_t*)L"-X", (wchar_t*)L"utf8", script.data()};
    asked.insert(asked.end(), __wargv + 1, __wargv + __argc);
    asked.push_back(nullptr);
    return run((int)asked.size() - 1, asked.data());
}
