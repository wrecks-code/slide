"""The open world as tools/world.png, with a made-up name in the damage meter.  tools/world.py <screenshot>"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from places import folder

picture = Image.open(sys.argv[1]).convert("RGB")
left, top, right, bottom = 2138, 1194, 2210, 1213
free = 2260 # the same bar without letters
picture.paste(picture.crop((free, top, free + right - left, bottom)), (left, top))
font = ImageFont.truetype(str(folder() / "Manrope.ttf"), 18)
ImageDraw.Draw(picture).text((left + 3, 1203), "Thornwick", (240, 241, 244), font, anchor="lm", stroke_width=1, stroke_fill=(20, 20, 24))
picture.save(Path(__file__).parent / "world.png")
