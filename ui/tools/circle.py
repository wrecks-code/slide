"""Draws the ring around the mouse, SlideUI/circle.tga and circle_big.tga: white, with a soft dark edge on both sides."""
import pathlib
import numpy
from PIL import Image

root = pathlib.Path(__file__).parent.parent / "SlideUI"
for name, size in (("circle", 128), ("circle_big", 512)):
    fine = size * 4  # drawn larger and made smaller, that is what makes it smooth
    row = (numpy.arange(fine) + 0.5) / fine * 2 - 1
    away = numpy.abs(numpy.hypot(*numpy.meshgrid(row, row)) - 0.88) * 64  # from the middle of the line, in pixels of the small one
    white = numpy.clip(2.6 - away + 0.5, 0, 1)
    dark = 0.8 * numpy.clip(1 - (away - 2.6) / 4.6, 0, 1) ** 1.6
    alpha = white + dark * (1 - white)
    shade = white / numpy.maximum(alpha, 1e-6)
    parts = [(part.reshape(size, 4, size, 4).mean((1, 3))) for part in (shade * alpha, alpha)]
    light = parts[0] / numpy.maximum(parts[1], 1e-6) * 255
    image = numpy.dstack([light, light, light, parts[1] * 255]).round().astype("uint8")
    Image.fromarray(image, "RGBA").save(root / f"{name}.tga")
