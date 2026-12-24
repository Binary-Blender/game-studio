"""The numbers on the flags, 1 to 9 side by side, in the game's own title font.

  python3 art_src/make_flag.py

Writes assets/textures/flag_numbers.webp; flag.gdshader shows one ninth of it.
"""
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
WIDE, TALL = 96, 128

sheet = Image.new("L", (WIDE * 9, TALL), 0)
draw = ImageDraw.Draw(sheet)
font = ImageFont.truetype(os.path.join(HERE, "..", "assets", "fonts", "oswald-600.woff2"), 122)
for i in range(9):
    draw.text((WIDE * (i + 0.5), TALL / 2), str(i + 1), fill=255, font=font, anchor="mm")
sheet.convert("RGB").save(os.path.join(HERE, "..", "assets", "textures", "flag_numbers.webp"), quality=95)
