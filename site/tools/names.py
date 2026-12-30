"""Cuts the clip and the still out of a recording. Writes made-up names over the real ones in every frame, so no other player
shows up on the page.  tools/names.py <recording> <start> <end> <still>"""
import subprocess, sys
from pathlib import Path
import numpy
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from places import folder

ROOT = Path(__file__).parent.parent
FONT = folder() / "Manrope.ttf"
WIDTH, HEIGHT, RATE = 2560, 1440, 60
# where a name begins and ends, middle of its line, a row of the bar without letters or marks
SLOTS = [(447, 562, 510, 531), (475, 592, 607, 590), (447, 562, 710, 731), (1886, 2002, 505, 489), (1860, 2002, 610, 591), (1860, 2002, 710, 690)]
# a Solo Shuffle mixes the teams, so every round has its own order
CLIP = ("Thornwick", "Calmira", "Grimvar", "Lumenna", "Vexhollow", "Rimeheart")
STILL = CLIP
font = ImageFont.truetype(str(FONT), 21)


def labels(names):
    for (left, right, middle, row), name in zip(SLOTS, names):
        box = (left, middle - 17, max(int(left + 6 + font.getlength(name)) + 6, right), middle + 17)
        size = (box[2] - box[0], box[3] - box[1])
        shade, ink = Image.new("L", size, 0), Image.new("L", size, 0)
        ImageDraw.Draw(shade).text((6, 17), name, 255, font, anchor="lm", stroke_width=2)
        ImageDraw.Draw(ink).text((6, 17), name, 255, font, anchor="lm")
        shade = shade.filter(ImageFilter.GaussianBlur(0.7))
        yield box, right, row, *(numpy.asarray(part, dtype=numpy.float32)[..., None] / 255 for part in (shade, ink))


def rename(frame, labels):
    for (left, top, end, bottom), right, row, shade, ink in labels:
        frame[top:bottom, left:right] = frame[row - 1:row + 2, left:right].mean(axis=0)
        part = frame[top:bottom, left:end].astype(numpy.float32)
        part += (numpy.array([20, 20, 24]) - part) * shade
        part += (numpy.array([240, 241, 244]) - part) * ink
        frame[top:bottom, left:end] = part.round().astype(numpy.uint8)


def cut():
    recording = sys.argv[1]
    start, end, moment = map(float, sys.argv[2:])
    raw = ["-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{WIDTH}x{HEIGHT}", "-r", str(RATE)]
    source = subprocess.Popen(["ffmpeg", "-v", "error", "-ss", str(start), "-t", str(end - start), "-i", recording, "-vf", f"fps={RATE}", *raw, "-"], stdout=subprocess.PIPE)
    out = ["-an", "-vf", "scale=1920:-2:flags=lanczos", "-pix_fmt", "yuv420p"]
    sink = subprocess.Popen(["ffmpeg", "-v", "error", "-y", *raw, "-i", "-",
        *out, "-c:v", "libsvtav1", "-crf", "50", "-pix_fmt", "yuv420p10le", "-preset", "4", "-g", "360", str(ROOT / "img/arena.webm"),
        *out, "-c:v", "libx264", "-crf", "28", "-preset", "slower", "-movflags", "+faststart", str(ROOT / "img/arena.mp4")], stdin=subprocess.PIPE)
    names, frames = list(labels(CLIP)), 0
    while len(data := source.stdout.read(WIDTH * HEIGHT * 3)) == WIDTH * HEIGHT * 3:
        frame = numpy.frombuffer(data, numpy.uint8).reshape(HEIGHT, WIDTH, 3).copy()
        rename(frame, names)
        sink.stdin.write(frame.tobytes())
        if frames == 0:
            Image.fromarray(frame).resize((1920, 1080), Image.LANCZOS).save(ROOT / "img/arena-first.webp", quality=80, method=6)
        frames += 1
    sink.stdin.close()
    sink.wait()
    data = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(moment), "-i", recording, "-frames:v", "1", *raw[:4], "-"], capture_output=True, check=True).stdout
    frame = numpy.frombuffer(data, numpy.uint8).reshape(HEIGHT, WIDTH, 3).copy()
    rename(frame, labels(STILL))
    Image.fromarray(frame).save(ROOT / "tools/arena.png")


if __name__ == "__main__":
    cut()
