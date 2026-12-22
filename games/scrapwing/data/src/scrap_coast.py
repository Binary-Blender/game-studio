"""Writes data/stages/scrap_coast.json: Stage 1's ground zones, its coast road and its
wave timeline. The Blender ground script (art_src/ground.py) reads the same JSON, so the
road the crawlers drive on is the road that's drawn.

    python3 games/scrapwing/data/src/scrap_coast.py

Ground distance d (units) is at the top of the screen at stage time (d - 720) / scroll.
"""

import json
import math
import os
import random

OUT = os.path.join(os.path.dirname(__file__), "..", "stages", "scrap_coast.json")
SCROLL = 36.0
BOSS_AT = 250.0
rnd = random.Random(11)


def top_at(t):
    """Ground distance at the top of the screen at time t."""
    return t * SCROLL + 720.0


# Zones, by ground distance (from the start of the stage, upward).
ZONES = [
    ["sea", 0, 2520],
    ["surf", 2520, 2900],
    ["beach", 2900, 4750],
    ["flats", 4750, 5600],
    ["road", 5600, 7750],
    ["docks", 7750, 9000],
    ["basin", 9000, 9800],
]
ROAD = {"from": 5450, "to": 7900, "x": 270, "amp": 80, "period": 1500, "width": 70}


def road_x(d):
    return ROAD["x"] + ROAD["amp"] * math.sin((d - ROAD["from"]) / ROAD["period"] * math.tau)


waves = []


def w(t, enemy, x, **kw):
    entry = {"t": round(t, 2), "enemy": enemy, "x": round(x, 3)}
    entry.update(kw)
    waves.append(entry)


def gnats(t, side):
    # side -1: from the right curling left; +1: from the left curling right.
    w(t, "gnat", 0.22 if side > 0 else 0.78, count=5, gap=0.28, dir=side)


def ground_at(t, enemy, x, **kw):
    w(t, enemy, x, **kw)


# --- 0-50 s: open sea -----------------------------------------------------------------
gnats(2.0, 1)
gnats(5.5, -1)
ground_at(8.0, "boat", 0.25, vx=14)
ground_at(9.5, "boat", 0.72, vx=-14)
w(12.0, "kite", 0.3, count=3, gap=0.9, dx=110)
w(15.0, "carrier", 0.5)
gnats(19.0, -1)
gnats(21.0, 1)
for i, x in enumerate([0.18, 0.5, 0.82]):
    ground_at(24.0 + i * 1.4, "boat", x, vx=rnd.choice([-12, 12]))
w(28.0, "hornet", 0.3)
w(31.0, "kite", 0.6, count=3, gap=0.9, dx=-110)
gnats(34.0, 1)
ground_at(36.0, "boat", 0.4, vx=10)
w(38.5, "hornet", 0.72)
ground_at(40.0, "boat", 0.85, vx=-16)
w(43.0, "carrier", 0.3)
gnats(46.0, -1)
gnats(47.5, 1)

# --- 50-60 s: the surf; 60-112 s: the breaker's beach -----------------------------------
for i, x in enumerate([0.15, 0.3, 0.7, 0.85]):
    ground_at(52.0 + i * 0.6, "depot", x, drop="medal" if i != 2 else "bomb")
w(55.0, "kite", 0.5, count=4, gap=0.7, dx=0)
for i in range(10):
    t = 60.0 + i * 5.0
    ground_at(t, "turret", 0.2 if i % 2 == 0 else 0.8)
    if i % 3 == 1:
        ground_at(t + 1.5, "turret", 0.5)
gnats(62.0, 1)
gnats(66.0, -1)
w(70.0, "hornet", 0.5)
w(75.0, "carrier", 0.7, drop="darts")
w(78.0, "kite", 0.25, count=3, gap=0.8, dx=120)
for i, x in enumerate([0.35, 0.42, 0.58, 0.65]):
    ground_at(82.0 + i * 0.3, "depot", x)
gnats(85.0, 1)
gnats(86.5, -1)
w(90.0, "hornet", 0.25)
w(92.0, "hornet", 0.75)
w(97.0, "carrier", 0.5)
gnats(101.0, -1)
w(104.0, "kite", 0.7, count=3, gap=0.8, dx=-120)

# --- 110-135 s: the shallows, and the mid-boss --------------------------------------------
w(110.0, "shrike", 0.5, y=-120)
ground_at(118.0, "depot", 0.12, drop="bomb")
ground_at(124.0, "depot", 0.88)

# --- 135-195 s: the coast road ------------------------------------------------------------
def convoy(t, n):
    d = top_at(t) + 30
    w(t, "crawler", round(road_x(d) / 540.0, 3), count=n, gap=1.1, vy=18)


convoy(138.0, 3)
w(140.0, "carrier", 0.3)
gnats(143.0, 1)
for i in range(6):
    t = 146.0 + i * 6.0
    d = top_at(t)
    side = 1 if i % 2 == 0 else -1
    ground_at(t, "turret", round((road_x(d) + side * 110) / 540.0, 3))
convoy(150.0, 4)
w(153.0, "kite", 0.5, count=4, gap=0.7)
w(158.0, "hornet", 0.3)
convoy(162.0, 3)
for i in range(3):
    d = top_at(165.0 + i)
    ground_at(165.0 + i, "depot", round((road_x(d) - 120) / 540.0, 3))
gnats(167.0, -1)
w(170.0, "carrier", 0.7, drop="busters")
convoy(174.0, 5)
w(178.0, "hornet", 0.7)
gnats(181.0, 1)
gnats(182.5, -1)
convoy(186.0, 4)
w(189.0, "kite", 0.3, count=3, gap=0.8, dx=110)

# --- 195-250 s: the harbour docks -----------------------------------------------------------
w(196.0, "carrier", 0.5)
for i in range(8):
    t = 198.0 + i * 5.0
    ground_at(t, "turret", [0.15, 0.85, 0.35, 0.65][i % 4])
for i, x in enumerate([0.25, 0.75]):
    ground_at(203.0 + i * 8, "boat", x, vx=-10 if x > 0.5 else 10)
gnats(205.0, 1)
w(209.0, "hornet", 0.3)
w(211.0, "hornet", 0.7)
for i, x in enumerate([0.45, 0.55]):
    ground_at(216.0 + i * 0.4, "depot", x, drop="bomb" if i == 0 else "medal")
gnats(219.0, -1)
w(222.0, "kite", 0.5, count=5, gap=0.6)
w(226.0, "carrier", 0.3)
gnats(230.0, 1)
gnats(231.5, -1)
w(235.0, "hornet", 0.5)
for i, x in enumerate([0.2, 0.4, 0.6, 0.8]):
    ground_at(240.0 + i * 0.5, "depot", x)

waves.sort(key=lambda e: e["t"])
assert all(e["t"] < BOSS_AT for e in waves)

stage = {
    "_comment": "Made by data/src/scrap_coast.py; edit that and rerun. Times in seconds; x is across the playfield (0 left, 1 right); ground waves appear at the top edge and ride the scroll. zones and road are in ground units from the start of the stage (art_src/ground.py draws them).",
    "id": "scrap_coast",
    "number": 1,
    "name": "Scrap Coast",
    "music": "stage_1",
    "boss_music": "boss",
    "scroll": SCROLL,
    "boss_at": BOSS_AT,
    "checkpoints": [0.0, 128.0, BOSS_AT],
    "ground": {"art": "scrap_coast", "slice": 540, "slices": 19},
    "zones": ZONES,
    "road": ROAD,
    "boss": {"enemy": "hulkbreaker"},
    "waves": waves,
}
with open(OUT, "w", newline="\n") as f:
    text = json.dumps(stage, indent=2)
    f.write(text + "\n")
print(f"{len(waves)} waves, {sum(e.get('count', 1) for e in waves)} enemies")
