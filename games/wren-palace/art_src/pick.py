"""Copies the chosen candidate of each scene (art_src/picks.json: id -> candidate number)
from builds/art/wren-palace/ to art/scenes/<id>.jpg, and makes the Arcade cover.png
(600x900, the title lettered on) from the cover plate.

    python3 art_src/pick.py [--web DIR]

--web DIR also writes the web game's pictures (the game now lives on the Chrononautics
site): DIR/<id>.webp (1344 x 768) and DIR/<id>-sm.webp (672 x 384), e.g.
--web /mnt/c/Users/chris/Documents/_Dev/chrononautics-website/public/wren-palace/art
"""
import sys
import json, pathlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = pathlib.Path(__file__).resolve().parent
GAME = HERE.parent
SRC = GAME.parents[1] / "builds" / "art" / "wren-palace"
FONT = "/mnt/c/Windows/Fonts/georgiab.ttf"


def main():
    web = pathlib.Path(sys.argv[sys.argv.index("--web") + 1]) if "--web" in sys.argv else None
    picks = json.loads((HERE / "picks.json").read_text())
    out = GAME / "art" / "scenes"
    out.mkdir(parents=True, exist_ok=True)
    for sid, n in picks.items():
        im = Image.open(SRC / f"{sid}_{n}.png").convert("RGB")
        if sid == "cover":
            cover(im)
            continue
        im.save(out / f"{sid}.jpg", quality=88, optimize=True)
        if web:
            im.save(web / f"{sid}.webp", "WEBP", quality=80, method=6)
            im.resize((672, 384), Image.LANCZOS).save(web / f"{sid}-sm.webp", "WEBP", quality=78, method=6)
        print(sid, n)


def cover(im):
    scale = max(600 / im.width, 900 / im.height)
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    left = (im.width - 600) // 2
    im = im.crop((left, 0, left + 600, 900))
    shade = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(shade)
    for y in range(300):  # darken the sky behind the title
        d.line([(0, y), (600, y)], fill=int(150 * (1 - y / 300)))
    im = Image.composite(Image.new("RGB", im.size, (8, 10, 20)), im, shade)
    d = ImageDraw.Draw(im)
    small = ImageFont.truetype(FONT, 40)
    big = ImageFont.truetype(FONT, 84)
    for text, font, y in [("THE", small, 60), ("WREN", big, 105), ("PALACE", big, 195)]:
        w = d.textlength(text, font=font)
        glow = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(glow).text(((600 - w) / 2, y), text, font=font, fill=(240, 190, 100, 160))
        im.paste(glow.filter(ImageFilter.GaussianBlur(8)), (0, 0), glow.filter(ImageFilter.GaussianBlur(8)))
        d.text(((600 - w) / 2, y), text, font=font, fill=(244, 222, 170))
    im.save(GAME / "cover.png", optimize=True)
    print("cover.png")


if __name__ == "__main__":
    main()
