"""Draws the pictures of the brand for the game from the files in ../brand: SlideUI/icon.tga, name.tga, name_small.tga, name_button.tga
and stroke.tga, and copies the painted letters, slide-brush.ttf. Sizes are powers of two, the alpha is straight, and what is clear
keeps the colour beside it, so no dark rim shows when the game scales. Needs rsvg-convert, Pillow and numpy."""
import io, pathlib, shutil, subprocess
import numpy
from PIL import Image

root = pathlib.Path(__file__).resolve().parent.parent
BRAND = next(folder for folder in (root.parent / "brand", root / "brand") if folder.exists())
FINE = 4 # drawn that much bigger first

def picture(name, wide, high):
    made = subprocess.run(["rsvg-convert", "-w", str(wide * FINE), "-h", str(high * FINE), BRAND / f"{name}.svg"], check=True, capture_output=True).stdout
    big = numpy.asarray(Image.open(io.BytesIO(made)).convert("RGBA"), dtype=float) / 255
    alpha = big[..., 3:]
    small = numpy.concatenate([big[..., :3] * alpha, alpha], axis=2).reshape(high, FINE, wide, FINE, 4).mean(axis=(1, 3))
    clear = small[..., 3] < 1 / 512
    color = small[..., :3] / numpy.where(clear, 1, small[..., 3])[..., None]
    for _ in range(max(wide, high)): # the colour grows into what is clear
        if not clear.any():
            break
        total, count = numpy.zeros_like(color), numpy.zeros(clear.shape)
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = numpy.roll(~clear, step, axis)
            total += numpy.roll(color, step, axis) * near[..., None]
            count += near
        grown = clear & (count > 0)
        color[grown] = total[grown] / count[grown][:, None]
        clear = clear & ~grown
    return Image.fromarray((numpy.dstack([color, small[..., 3]]) * 255 + 0.5).astype("uint8"), "RGBA")

def save(name, wide, high, *parts):
    """parts: (file in ../brand, left, top, wide, high)"""
    sheet = Image.new("RGBA", (wide, high), (255, 255, 255, 0))
    for part, left, top, across, down in parts:
        sheet.paste(picture(part, across, down), (left, top))
    sheet.save(root / "SlideUI" / f"{name}.tga")

if __name__ == "__main__":
    save("icon", 64, 64, ("app", 0, 0, 64, 64))
    # The name is 243 by 68, so its picture has room at the right: ns.brandName in Theme.lua cuts it off.
    save("name", 512, 128, ("name-ui", 0, 0, 457, 128))
    save("name_small", 256, 64, ("name-ui", 0, 0, 228, 64))
    save("name_button", 256, 64, ("name-ui-button", 0, 0, 256, 55))
    shutil.copy(BRAND / "slide-brush.ttf", root / "SlideUI")
    # White, the game paints it.
    save("stroke", 512, 64, ("stroke", 0, 0, 512, 64))
    stroke = Image.open(root / "SlideUI" / "stroke.tga")
    white = Image.new("L", stroke.size, 255)
    Image.merge("RGBA", (white, white, white, stroke.getchannel("A"))).save(root / "SlideUI" / "stroke.tga")
