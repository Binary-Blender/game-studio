"""Contact sheet of rendered pieces on a mid grey, for review.
usage: python3 contact_sheet.py <dir> <out.png> [max_h=360] [names...]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

src, out = Path(sys.argv[1]), sys.argv[2]
max_h = int(sys.argv[3]) if len(sys.argv) > 3 else 360
names = sys.argv[4:]
files = sorted(p for p in src.glob("*.png") if not p.name.startswith("_") and (not names or p.stem in names))
W, x, y, row_h, placed = 1800, 0, 0, 0, []
for p in files:
    im = Image.open(p).convert("RGBA")
    s = min(1.0, max_h / im.height, (W - 20) / im.width)
    im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))))
    if x + im.width > W:
        x, y, row_h = 0, y + row_h + 26, 0
    placed.append((im, x, y, p.stem))
    x += im.width + 14
    row_h = max(row_h, im.height)
sheet = Image.new("RGBA", (W, y + row_h + 26), (112, 120, 126, 255))
d = ImageDraw.Draw(sheet)
for im, x, y, name in placed:
    sheet.alpha_composite(im, (x, y))
    d.text((x + 2, y + im.height + 4), name, fill=(20, 20, 20, 255))
sheet.convert("RGB").save(out)
print(out, sheet.size)
