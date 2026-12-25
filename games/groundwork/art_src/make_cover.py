"""The cover: a real frame of the game (900x1350) with the title on it.
python3 -I art_src/make_cover.py <frame.jpg>
Take the frame with: --job=wreck --skip=50 --at=114,60,24,-0.5,0.16 --picture=2 --shots=DIR"""
import io
import os
import site
import sys

sys.path.append(site.getusersitepackages())
from fontTools.ttLib import TTFont  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def font(name, px):
    f = TTFont(f"{ROOT}/assets/fonts/{name}")
    f.flavor = None
    out = io.BytesIO()
    f.save(out)
    out.seek(0)
    return ImageFont.truetype(out, px)


im = Image.open(sys.argv[1]).convert("RGB").resize((1200, 1800), Image.LANCZOS)
shade = Image.new("L", (1, 1800))
for y in range(1800):
    shade.putpixel((0, y), int(max(0, (y - 1050) / 750) ** 0.8 * 215))
im.paste((12, 12, 13), (0, 0), shade.resize(im.size))
d = ImageDraw.Draw(im)
d.text((600, 1480), "GROUNDWORK", font=font("oswald-600.woff2", 196), fill=(248, 245, 238), anchor="mm")
d.rectangle((90, 1612, 1110, 1622), fill=(224, 129, 47))
d.text((600, 1682), "Knock it down. Use every piece.", font=font("barlow-condensed-700.woff2", 72), fill=(255, 176, 84), anchor="mm")
im.resize((600, 900), Image.LANCZOS).save(ROOT + "/cover.png", optimize=True)
