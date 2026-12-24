"""The six later places: what their wild land is, what grows there, and how their backdrops are
painted. A course file names its form ("form": "lake"); make_courses.py and make_scenery.py ask
here for whatever that form does its own way, and keep the first three lands as they were.

  lake   a glacier lake among golden larches        sky    crags over a sea of cloud
  karst  limestone towers in a jade bay             fire   a volcano's black shore
  falls  pools and waterfalls in a slot canyon      dunes  a sea of sand with buttes beyond

Each class may have: wild(X, Z) at any scale; shore(d, h), the side of whatever raises a hole
out of the low ground; plants(); backdrop() at 5 m; and paint(), the backdrop's colours.
"""
import numpy as np

import make_courses as mc

fbm, smooth, vnoise, mountain = mc.fbm, mc.smooth, mc.vnoise, mc.mountain


def lin(*c):
    return np.array(c, np.float32)


def mixin(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def ridged(X, Z, seed, octaves=4):
    """Sharp crests, soft hollows: 0..1."""
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + amp * (1 - np.abs(vnoise(X, Z, seed + o * 13)[0] * 2 - 1))
        norm += amp
        amp *= 0.5
        X, Z = 1.7 * X + 1.1 * Z + 3.1, -1.1 * X + 1.7 * Z + 7.7
    return total / norm


class Form:
    far_carve = True                    # rivers carry on into the backdrop
    far_kinds = 7000, 0.8, 1.7          # trees beyond the square: how many, their sizes
    tall = True                         # the backdrop is a range raised and worn by water

    def __init__(self, course):
        self.c = course
        self.seed = course.seed

    def golf_line(self, X, Z):
        """Metres to the nearest line of play."""
        d = np.full(X.shape, 999.0, np.float32)
        for h in self.c.s["holes"]:
            line = [h["tee"]] + [n[:3] for p in h["pads"] for n in p["path"]] + [h["green"]["at"]]
            d = np.minimum(d, mc.path_field(X, Z, np.array([list(n) + [0.0] for n in line]))[0])
        return d


class Lake(Form):
    def wild(self, X, Z):
        R = np.hypot(X, Z)
        y = self.c.guide(X, Z) + 8 * fbm(X / 75, Z / 75, self.seed, 5)
        peaks = mountain(X / 480 + 1.3, Z / 480 + 6.1, self.seed + 5)
        return y + smooth(230, 850, R) * (peaks * 760 - 60) + smooth(235, 420, R) * 26 * fbm(X / 110, Z / 110, self.seed + 3)

    def plants(self, p):
        c = self.c
        wood = fbm(c.X / 42, c.Z / 42, c.seed + 90, 3)
        line = smooth(125, 85, c.y)
        p("larch_a", 900, (wood * 1.6 + 0.45) * line, 0.72, 7, 1.4, (0.8, 1.45), solid=(0.45, 1.7, 6.2))
        p("larch_b", 800, (0.35 - wood * 1.2) * line, 0.72, 6, 1.2, (0.7, 1.35), solid=(0.4, 1.5, 5.0))
        p("pine_a", 420, (wood * 1.8 + 0.1) * line, 0.72, 8, 1.4, (0.8, 1.5), solid=(0.45, 1.7, 6.2))
        p("birch", 200, 0.5 - wood, 0.84, 6, 1.0, (0.8, 1.25), solid=(0.35, 1.9, 5.6))
        p("rock_a", 620, 0.6 + 0.5 * smooth(5, 0, c.above), 0.0, 5, -1.5, (0.5, 2.6), solid=(1.0, 0, 0), tilt=0.3)
        p("flowers", 1500, smooth(20, 2, c.near_turf) * 0.6, 0.86, 0.8, 0.6, (0.6, 1.1))


    # Autumn: gold among the dark firs, brown meadows, and snow a long way down.
    alpine = {"trees": (lin(0.03, 0.036, 0.012), lin(0.36, 0.2, 0.025)), "gold": 0.62, "snow": 118.0, "high": 0.72,
              "meadow": (lin(0.12, 0.115, 0.035), lin(0.25, 0.19, 0.07))}

    def reshape(self, h, X, Z):
        """The glacier: ice fills the valley it came down, bulging in the middle."""
        d, y = mc.path_field(X, Z, mc.curve(self.c.s["glacier"], 12.0))
        d = d + 16 * fbm(X / 90, Z / 90, self.seed + 60, 3)
        bulge = 20 * np.sqrt(np.clip(-d / 90, 0, 1)) - 6
        steps = 7 * ridged(X / 70, Z / 44, self.seed + 61, 3) * smooth(0, -40, d)
        away = np.maximum(np.abs(X), np.abs(Z))
        w = smooth(26, -8, d) * smooth(318, 335, away)
        self.ice = smooth(6, -10, d) * (away > 316)
        self.treeless = smooth(24, 14, d)
        return (h + (y + bulge + steps - h) * w).astype(np.float32)

    def touch(self, col, h, slope, hollow, X, Z, v):
        from erode import finer
        ice = finer(self.ice.astype(np.float32), 2)
        crack = ridged(X / 20, Z / 13, self.seed + 62, 4)
        blue = mixin(lin(0.6, 0.74, 0.82), lin(0.07, 0.3, 0.46), smooth(0.62, 0.86, crack) + 0.7 * smooth(16, 40, slope))
        dirty = smooth(0.9, 0.3, ice)[..., None] * smooth(0.02, 0.2, ice)[..., None]
        blue = blue * (1 - 0.6 * dirty) + lin(0.1, 0.095, 0.09) * 0.6 * dirty
        return mixin(col, blue, ice), ice


class Sky(Form):
    alpine = {"trees": (lin(0.03, 0.04, 0.015), lin(0.2, 0.13, 0.03)), "gold": 0.3, "snow": 70.0, "high": 1.0, "base": 0.0,
              "meadow": (lin(0.1, 0.12, 0.035), lin(0.2, 0.19, 0.07))}

    far_carve = False
    far_kinds = 260, 0.6, 1.1

    def peaks(self):
        rng = np.random.default_rng(self.seed + 77)
        out = [list(map(float, p)) for p in self.c.s["isles"]]
        for k in range(30):
            a, r = k * 2.39996 + rng.uniform(-0.3, 0.3), 430 + 1300 * (k / 30) ** 0.8
            high = rng.uniform(50, 190) + 250 * (rng.random() ** 2.2) * smooth(500, 1000, r)
            out.append([np.cos(a) * r, np.sin(a) * r, high, rng.uniform(110, 190) + high * 0.85])
        return out

    def wild(self, X, Z):
        y = -78 + 9 * fbm(X / 120, Z / 120, self.seed, 3)
        rough = fbm(X / 60, Z / 60, self.seed + 8, 5)
        ribs = mountain(X / 95 + 4, Z / 95 + 2, self.seed + 5) - 0.42
        for x, z, h, r in self.peaks():
            d = np.hypot(X - x, Z - z) / r + 0.2 * rough
            cone = (h + 80) * np.clip(1 - d, 0, 1) ** 1.15 - 80 + (h + 80) * 0.5 * ribs * smooth(1, 0.75, d) * smooth(0, 0.3, d)
            y = np.maximum(y, np.where(d < 1, cone, -99))
        return y

    def shore(self, d, h):
        """A crag: a rounded lip, then cliffs and ledges all the way down into the cloud."""
        X, Z = self.c.X, self.c.Z
        ribs = 9 * (ridged(X / 26, Z / 26, self.seed + 19, 4) - 0.45)
        out = np.clip(d - 4 - ribs, 0, 90)
        ledge = 3.2 * np.sin(out * 0.42 + 4 * fbm(X / 40, Z / 40, self.seed + 6, 2))
        return h - 0.12 * np.clip(d, 0, 6) - out * 1.75 - ledge * smooth(0, 8, out)

    def plants(self, p):
        c = self.c
        p("pine_b", 260, 0.35 + fbm(c.X / 30, c.Z / 30, c.seed + 90, 3), 0.7, 5, 6.0, (0.45, 0.9), solid=(0.4, 1.5, 5.0))
        p("larch_b", 90, 0.4 - fbm(c.X / 30, c.Z / 30, c.seed + 90, 3), 0.7, 5, 6.0, (0.45, 0.8), solid=(0.4, 1.5, 5.0))
        p("rock_a", 700, np.full(c.X.shape, 0.6), 0.6, 4, 12.0, (0.4, 2.2), solid=(1.0, 0, 0), tilt=0.4)
        p("flowers", 2600, smooth(14, 1, c.near_turf), 0.84, 0.8, 4.0, (0.6, 1.1))

    def backdrop(self, X, Z):
        h = self.wild(X, Z).astype(np.float32)
        away = np.maximum(np.abs(X), np.abs(Z))
        mask = mc_rim(smooth(322, 360, away) * smooth(-70, -30, h)).astype(np.float32)
        h = h + mask * (12 * fbm(X / 45, Z / 45, self.seed + 2, 5) + 6 * fbm(X / 14, Z / 14, self.seed + 4, 3))
        from erode import erode
        cut, area, scree = erode(h, 5, mask, 130, 0.05, talus=1.9, wander=0.8, spill=0)
        return cut.astype(np.float32), area, scree


class Karst(Form):
    far_carve = False
    far_kinds = 8500, 1.0, 1.9

    stone = lin(0.13, 0.125, 0.11), lin(0.5, 0.47, 0.41)
    steep = 57, 66

    def towers(self):
        rng = np.random.default_rng(self.seed + 7)
        out = [list(map(float, p)) for p in self.c.s["isles"]]
        near = len(out)
        for k in range(400):
            if len(out) >= near + 74:
                break
            a, r = rng.uniform(0, 2 * np.pi), 1850 * np.sqrt(rng.uniform(0.06, 1))
            x, z, w = np.cos(a) * r, np.sin(a) * r, rng.uniform(34, 80) + 45 * (r > 900) * rng.random()
            if max(abs(x), abs(z)) < 335 + w or any(np.hypot(x - q[0], z - q[1]) < (w + q[3]) * 0.8 for q in out):
                continue
            out.append([x, z, w * rng.uniform(1.1, 2.3) + 15, w])
        return out

    def tower(self, d, h, X, Z, foot=2.2):
        """A sheer side with grooves the rain has cut, and a rounded, wooded head."""
        top = h * (0.86 + 0.14 * np.sqrt(np.clip(-d / 26, 0, 1))) + 4 * fbm(X / 12, Z / 12, self.seed + 11, 3)
        side = smooth(3.0, -5.0, d)
        foot = foot * smooth(13, 2, d) - np.clip(d - 12, 0, 40) * 0.5
        return np.where(d < 60, np.maximum(foot, 0) * 0 + foot + (top - foot) * side, -99)

    def wild(self, X, Z):
        y = np.full(X.shape, -11.0) + 5 * fbm(X / 80, Z / 80, self.seed, 4)
        big, small = fbm(X / 34, Z / 34, self.seed + 9, 3), fbm(X / 9, Z / 9, self.seed + 10, 3)
        for x, z, h, r in self.towers():
            d = np.hypot(X - x, Z - z) + 0.34 * r * big + 3.2 * small - r
            y = np.maximum(y, self.tower(d, h, X, Z))
        return y

    def plants(self, p):
        c = self.c
        wood = fbm(c.X / 40, c.Z / 40, c.seed + 90, 3)
        p("jungle", 1500, 0.9 + wood, 0.55, 6, 5.0, (0.7, 1.4), solid=(0.4, 1.9, 5.6))
        p("palm_a", 330, np.full(c.X.shape, 0.8), 0.8, 5, 1.0, (0.8, 1.35), solid=(0.4, 0, 7.5))
        p("palm_b", 260, np.full(c.X.shape, 0.8), 0.8, 5, 1.0, (0.8, 1.25), solid=(0.4, 0, 7.5))
        p("bush", 3400, 0.6 + 1.2 * wood + 0.4 * smooth(12, 3, c.near_turf), 0.55, 3, 1.7, (0.8, 1.9))
        p("rock_b", 420, np.full(c.X.shape, 0.6), 0.66, 5, -4.0, (0.6, 2.8), solid=(1.0, 0, 0), tilt=0.3)
        p("flowers", 2400, smooth(16, 1, c.near_turf), 0.86, 0.8, 1.9, (0.8, 1.4))

    def backdrop(self, X, Z):
        return self.wild(X, Z).astype(np.float32), np.full(X.shape, 25.0, np.float32), np.zeros(X.shape, np.float32)


class Fire(Form):
    far_carve = False
    far_kinds = 3800, 0.9, 1.6
    CONE = 150.0, -800.0, 940.0, 520.0
    stone = lin(0.034, 0.03, 0.03), lin(0.115, 0.095, 0.087)
    steep = 40, 50
    sandy = lin(0.05, 0.046, 0.046), lin(0.09, 0.083, 0.08)

    def touch(self, col, h, slope, hollow, X, Z, v):
        """Ash and clinker above, and rivers of fire down the side that faces the golf."""
        v1, v2, v3 = v
        ash = mixin(lin(0.04, 0.036, 0.036), lin(0.13, 0.104, 0.093), 0.45 + 0.9 * v2 + 0.5 * v3)
        rust = smooth(0.1, 0.45, v1 + 0.4 * v2)
        ash = mixin(ash, lin(0.12, 0.045, 0.026), rust * 0.6)
        col = mixin(col, ash, smooth(26, 95, h + 40 * v1 + 18 * v2))
        cx, cz, r, _ = self.CONE
        best = np.full(X.shape, 999.0, np.float32)
        for f in self.c.s["flows"]:                       # the ones in the square, back up to the crater
            x, z, y, w = f["path"][0]
            mid = [(x + cx) / 2 + 40 * np.sign(x - cx), (z + cz) / 2, 0, w + 8]
            best = np.minimum(best, mc.path_field(X, Z, mc.curve([[x, z + 4, 0, w + 3], mid, [cx + 0.1 * (x - cx), cz + 60, 0, w + 14]], 12.0))[0])
        for ends in ([[cx - 40, cz + 90, 0, 16], [-190, -520, 0, 16], [-420, -380, 0, 10]], [[cx + 60, cz + 80, 0, 18], [480, -560, 0, 16], [690, -330, 0, 9]], [[cx, cz + 110, 0, 20], [70, -600, 0, 13], [30, -470, 0, 7]]):
            best = np.minimum(best, mc.path_field(X, Z, mc.curve(ends, 12.0))[0])
        best = best + 9 * fbm(X / 34, Z / 34, self.seed + 70, 4)
        pool = np.hypot(X - cx, Z - cz) - 105 + 10 * v2
        hot = np.maximum(smooth(2.5, -4, best), smooth(6, -10, pool))
        crust = smooth(0.42, 0.7, ridged(X / 16, Z / 16, self.seed + 71, 3))
        fire = mixin(lin(0.32, 0.018, 0.002), lin(1.0, 0.27, 0.012), crust)
        warm = smooth(34, 0, np.minimum(best, pool))
        col = mixin(col, lin(0.13, 0.022, 0.008), warm * 0.45)
        return mixin(col, fire, hot), np.maximum(hot, warm)

    def natural(self, X, Z):
        x, z, r, h = self.CONE
        seed = self.seed
        d = np.hypot(X - x, Z - z) * (1 + 0.09 * fbm(X / 260, Z / 260, seed + 2, 3))
        cone = h * np.clip(1 - d / r, 0, 1) ** 1.75 * (0.8 + 0.55 * mountain(X / 170, Z / 170, seed + 5))
        bowl = 1.0 - d / 150
        cone = np.where(d < 150, np.minimum(cone, cone - 150 * np.clip(bowl, 0, 1) ** 0.8 + 20), cone)      # its crater
        coast = d + 70 * fbm(X / 150, Z / 150, seed + 3, 4)
        y = cone - 15 + 24 * smooth(1190, 1010, coast)
        for ix, iz, ih, ir in [(-1300, 500, 150, 330), (1250, 700, 210, 380), (300, 1500, 90, 260)]:
            e = np.hypot(X - ix, Z - iz) / ir + 0.2 * fbm(X / 200, Z / 200, seed + 31, 4)
            y = np.maximum(y, np.clip(1 - e, 0, 1) ** 1.4 * ih * 1.3 + smooth(1.1, 0.9, e) * 16 - 15)
        return y

    def wild(self, X, Z):
        """The mountain as it would be, bent to meet the golf; ropes and blocks of old lava."""
        y = self.natural(X, Z)
        pts = [a for a in self.c.s["anchors"]]
        for h in self.c.s["holes"]:
            pts += [h["tee"], h["green"]["at"]] + [n[:3] for p in h["pads"] for n in p["path"]]
        pts = np.array(pts, dtype=float)
        want = pts[:, 2] - self.natural(pts[:, 0], pts[:, 1])
        total, weight = np.zeros(X.shape), np.full(X.shape, 1e-7)
        for (x, z, _), w0 in zip(pts, want):
            w = 1 / ((X - x) ** 2 + (Z - z) ** 2 + 24.0 ** 2) ** 1.7
            total += w * w0
            weight += w
        y = y + total / weight * smooth(330, 285, np.maximum(np.abs(X), np.abs(Z)))
        old = ridged(X / 30, Z / 30, self.seed + 14, 5) - 0.5
        y = y + (5.5 * old + 2.2 * fbm(X / 9, Z / 9, self.seed + 15, 3)) * smooth(-6, 6, y)
        # A small crater on the mountain's side: a bowl the last green lies in, broken open to the south.
        cx, cz, floor, inner, rim, high = self.c.s["crater"]
        d = np.hypot(X - cx, Z - cz) + 5 * fbm(X / 22, Z / 22, self.seed + 16, 3)
        side = np.arctan2(Z - cz, X - cx)
        gap = np.exp(-((side - 1.25) / 0.42) ** 2)
        lip = high - gap * (high - floor - 6)
        bowl = floor + (lip - floor) * np.clip((d - inner) / (rim - inner), 0, 1) ** 1.5
        cone = np.maximum(y, lip - (d - rim) * 0.62)
        return np.where(d < rim, bowl, np.where(d < rim + 90, cone, y))

    def plants(self, p):
        c = self.c
        wood = fbm(c.X / 36, c.Z / 36, c.seed + 90, 3)
        cool = smooth(10, 34, c.from_flow)
        p("palm_a", 200, (0.45 + 1.4 * wood) * cool * smooth(34, 12, c.y), 0.8, 5, 1.4, (0.8, 1.3), solid=(0.4, 0, 7.5))
        p("palm_b", 170, (0.45 + 1.4 * wood) * cool * smooth(34, 12, c.y), 0.8, 5, 1.4, (0.8, 1.2), solid=(0.4, 0, 7.5))
        p("bush", 1300, (0.2 + 1.5 * wood) * cool, 0.72, 3, 1.9, (0.5, 1.3))
        p("rock_b", 1500, np.full(c.X.shape, 0.6), 0.0, 4, -3.0, (0.4, 2.4), solid=(1.0, 0, 0), tilt=0.5)
        p("rock_a", 900, np.full(c.X.shape, 0.6), 0.0, 4, -1.0, (0.3, 1.5), solid=(1.0, 0, 0), tilt=0.5)

    def backdrop(self, X, Z):
        from erode import erode
        h = self.wild(X, Z).astype(np.float32)
        away = np.maximum(np.abs(X), np.abs(Z))
        land = mc_rim(smooth(322, 360, away) * smooth(0.5, 9, h)).astype(np.float32)
        cut, area, scree = erode(h, 5, land, 120, 0.06, talus=1.2, wander=0.8, spill=0)
        return cut.astype(np.float32), area, scree


class Falls(Form):
    far_kinds = 6500, 1.2, 2.6

    def wild(self, X, Z):
        """Red walls stand close on either side of the golf and the river, in two great steps."""
        c, seed = self.c, self.seed
        R = np.hypot(X, Z)
        y = c.guide(X, Z) + 2.5 * fbm(X / 60, Z / 60, seed, 5)
        open_ = self.golf_line(X, Z)
        for f in c.s.get("flows", []):
            open_ = np.minimum(open_, mc.path_field(X, Z, mc.curve(f["path"]))[0] + 8)
        for x, z, r in c.s.get("open", []):
            open_ = np.minimum(open_, np.hypot(X - x, Z - z) - r)
        near, wide = c.s["close"]
        d = open_ + 9 * fbm(X / 34, Z / 34, seed + 14, 4) + 2.2 * fbm(X / 9, Z / 9, seed + 15, 3)
        step = 7 * smooth(near - 7, near - 4, d) + 34 * smooth(near, near + wide, d) + 7 * smooth(near + wide, near + 26, d)
        step = step + 30 * smooth(near + 26, near + 26 + wide, d + 8 * fbm(X / 50, Z / 50, seed + 16, 3))
        return y + step + smooth(200, 330, R) * 14 * smooth(near + 10, near + 50, d)

    def plants(self, p):
        c = self.c
        damp = smooth(26, 5, c.from_flow)
        p("cottonwood", 420, 0.15 + damp, 0.78, 6, -99, (0.8, 1.5), solid=(0.4, 1.9, 5.6))
        p("palm_b", 170, damp * 0.9, 0.8, 5, -99, (0.7, 1.15), solid=(0.4, 0, 7.5))
        p("cactus", 160, 0.6 - damp, 0.8, 5, -99, (0.7, 1.2), solid=(0.45, 0, 6.0))
        p("quiver_b", 120, 0.6 - damp, 0.8, 6, -99, (0.7, 1.2), solid=(0.35, 1.3, 4.0))
        p("shrub", 3000, 0.3 + damp + fbm(c.X / 30, c.Z / 30, c.seed + 90, 3), 0.7, 3, -99, (0.35, 1.0))
        p("bush", 900, damp * 1.2, 0.72, 3, -99, (0.6, 1.4))
        p("rock_a", 900, np.full(c.X.shape, 0.7), 0.7, 4, -99, (0.3, 1.8), solid=(1.0, 0, 0), tilt=0.4)
        p("rock_b", 260, np.full(c.X.shape, 0.7), 0.7, 6, -99, (0.6, 2.8), solid=(1.0, 0, 0), tilt=0.4)
        p("flowers", 1800, damp + smooth(14, 1, c.near_turf) * 0.5, 0.86, 0.8, -99, (0.7, 1.2))


class Dunes(Form):
    far_carve = False
    tall = False
    far_kinds = 500, 0.9, 1.8

    def sand(self, X, Z):
        """Crescents and long crests: gentle to windward, as steep as sand will lie in the lee."""
        seed = self.seed
        wx, wz = 34 * fbm(X / 190, Z / 190, seed + 3, 3), 34 * fbm(X / 190 + 9, Z / 190, seed + 4, 3)
        u, v = (X * 0.82 + Z * 0.57 + wx) / 112, (-X * 0.57 + Z * 0.82 + wz) / 330
        phase = u + 0.55 * fbm(v, u * 0.25, seed + 5, 3)
        k = phase - np.floor(phase)
        lee = 0.7
        crest = np.where(k < lee, np.clip(k / lee, 0, 1) ** 1.35, 1 - np.clip((k - lee) / (1 - lee), 0, 1) ** 0.85)
        cross = ridged(X / 150 + 3, Z / 210, seed + 9, 2)              # and some that run the other way
        crest = np.maximum(crest, smooth(0.55, 1.0, cross) * 1.05)
        grow = np.clip(0.75 + 1.1 * fbm(u * 0.6 + 4, v * 1.7, seed + 6, 3), 0.15, 1.5)
        return crest * grow

    def wild(self, X, Z):
        c, seed = self.c, self.seed
        R = np.hypot(X, Z)
        open_ = self.golf_line(X, Z)
        y = c.guide(X, Z) * smooth(620, 240, R) + 16 * smooth(240, 620, R)
        high = 17 * smooth(8, 62, open_) + 38 * smooth(260, 760, R)
        y = y + high * (self.sand(X, Z) - 0.35) + 1.6 * fbm(X / 40, Z / 40, seed + 8, 3)
        for x, z, h, r in c.s["buttes"]:
            d = np.hypot((X - x) * 1.25, Z - z) + 0.24 * r * fbm(X / 70, Z / 70, seed + 21, 4) + 5 * fbm(X / 22, Z / 22, seed + 22, 3)
            talus = 0.36 * h * np.clip(1 - (d - r) / (r * 1.1), 0, 1) ** 1.3 * (d >= r) + 0.36 * h * (d < r)
            cliff = h * (0.18 * smooth(r, r - 9, d) + 0.46 * smooth(r - 12, r - 20, d))
            y = np.maximum(y, np.where(d < r * 2.1, 14 + talus + cliff, -99))
        return y

    def plants(self, p):
        c = self.c
        lone = fbm(c.X / 50, c.Z / 50, c.seed + 90, 3)
        p("quiver_a", 60, 0.2 + lone, 0.86, 8, -99, (0.8, 1.3), solid=(0.5, 1.5, 6.6))
        p("quiver_b", 60, 0.2 + lone, 0.86, 8, -99, (0.7, 1.2), solid=(0.35, 1.3, 4.0))
        p("shrub", 700, smooth(26, 4, c.near_turf) * (0.4 + lone), 0.82, 3, -99, (0.3, 0.8))
        p("rock_a", 120, smooth(0.0, 0.4, lone), 0.8, 5, -99, (0.3, 1.2), solid=(1.0, 0, 0), tilt=0.4)

    def backdrop(self, X, Z):
        return self.wild(X, Z).astype(np.float32), np.full(X.shape, 25.0, np.float32), np.zeros(X.shape, np.float32)

    def paint(self, h, n, hollow, lit, slope, X, Z, v):
        """Sand the colour of apricots, paler on the crests; layered stone where a butte stands."""
        v1, v2, v3 = v
        sand = mixin(lin(0.5, 0.25, 0.105), lin(0.64, 0.38, 0.19), 0.5 + 0.8 * v2 - 0.8 * hollow + 0.2 * v3)
        sand = sand * (1 + 0.05 * np.sin((X * 0.82 + Z * 0.57 + 14 * v2) * 0.9))[..., None]
        stone = self.c.beds[(np.floor((h + 2.5 * v2) / 96.0 * 256).astype(int)) % 256].astype(np.float32)
        stone = stone * (0.9 + 0.5 * v2 - 0.4 * np.clip(hollow * 1.2, 0, 1))[..., None]
        rubble = mixin(lin(0.34, 0.14, 0.07), lin(0.46, 0.24, 0.13), 0.5 + v3)
        col = mixin(sand, rubble, smooth(40, 62, h + 16 * v2) * 0.8)
        col = mixin(col, stone, smooth(38, 46, slope + 5 * v3) * smooth(36, 56, h))
        return col, smooth(0.25, 0.5, v1 + 0.5 * v2) * smooth(18, 8, slope)


FORMS = {"lake": Lake, "sky": Sky, "karst": Karst, "fire": Fire, "falls": Falls, "dunes": Dunes}


def mc_rim(a):
    a = np.array(a)
    a[0] = a[-1] = 0
    a[:, 0] = a[:, -1] = 0
    return a
