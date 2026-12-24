"""Rivers, given time: wears a height field down the way water does, so ridges branch and
valleys join up. Only ever used on the backdrop and on pictures of the land; what the ball
rolls on comes from make_courses.py alone."""
import numpy as np

AROUND = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]


def _shifted(h, dz, dx):
    return np.roll(np.roll(h, -dz, 0), -dx, 1)


def downhill(h, step):
    """For every cell: which neighbour it drains to, and how steeply."""
    n = h.shape[0]
    best = np.zeros(h.shape, np.float32)
    to = np.arange(n * n, dtype=np.int64).reshape(h.shape)
    own = to.copy()
    for dz, dx in AROUND:
        fall = (h - _shifted(h, dz, dx)) / (step * (1.41421 if dz and dx else 1.0))
        if dz:
            fall[-1 if dz > 0 else 0, :] = -1
        if dx:
            fall[:, -1 if dx > 0 else 0] = -1
        steeper = fall > best
        best = np.where(steeper, fall, best)
        to = np.where(steeper, own + dz * n + dx, to)
    return to, best


def overflow(h, step, fixed, rounds=400):
    """Fills every hollow until it spills, so all water finds a way out to a fixed cell."""
    w = np.where(fixed, h, h.max() + 500.0).astype(np.float32)
    for r in range(rounds):
        low = np.minimum.reduce([_shifted(w, dz, dx) for dz, dx in AROUND]) + 0.002 * step
        new = np.where(fixed, h, np.minimum(w, np.maximum(h, low)))
        if r % 20 == 19 and np.array_equal(new, w):
            break
        w = new
    return w


def erode(h, step, mask, rounds, strength, talus=1.1, area=None, power=0.45, lift=0.0, wander=0.0, seed=1, spill=0):
    """h (metres) on a square grid `step` metres apart. mask: 1 where the water may work.
    lift: metres the ground rises each round, so a range can grow while it's being cut.
    wander: how much (metres) the water is jostled, or streams all run in eight directions.
    spill: every this many rounds, hollows fill and overflow.
    Returns the new heights, the water passing each cell (square metres), and what was
    dropped at the foot of slopes."""
    rng = np.random.default_rng(seed)
    h = h.astype(np.float32).copy()
    n = h.shape[0]
    cell = step * step
    area = np.full(h.shape, cell, np.float32) if area is None else area
    scree = np.zeros(h.shape, np.float32)
    for r in range(rounds):
        h = h + lift * mask
        if spill and r % spill == 0:
            h = overflow(h, step, mask <= 0)
        to, fall = downhill(h + wander * rng.random(h.shape, np.float32) if wander else h, step)
        # The water upstream, handed down one cell a round: settles as the land does.
        passed = np.bincount(to.ravel(), weights=np.where(to.ravel() != np.arange(n * n), area.ravel(), 0), minlength=n * n)
        area = cell + passed.reshape(h.shape).astype(np.float32)
        # Stream power, solved so a cell never drops below the one it drains to.
        k = strength * mask * area ** power / step
        low = h.ravel()[to]
        sunk = (h + k * np.minimum(low, h)) / (1 + k)
        pit = fall <= 0
        h = np.where(pit, h, sunk)
        if r % 4 == 0:
            around = sum(_shifted(h, dz, dx) for dz, dx in AROUND) / 8
            h = np.where(pit & (mask > 0), np.maximum(h, around - 0.02 * step), h)
            # Slopes too steep to stand slump onto the ones below.
            for dz, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
                d = step * (1.41421 if dz and dx else 1.0)
                diff = h - _shifted(h, dz, dx)
                slip = np.clip(np.abs(diff) - talus * d, 0, None) * np.sign(diff) * 0.22 * mask
                slip[-1, :] = slip[0, :] = 0
                slip[:, -1] = slip[:, 0] = 0
                back = np.roll(np.roll(slip, dz, 0), dx, 1)
                h = h - slip + back
                scree += np.clip(back - slip, 0, None)
    return h, area, scree


def finer(a, times):
    """The same field with more samples, smoothly in between (Catmull-Rom)."""
    n = a.shape[0]
    m = (n - 1) * times + 1
    x = np.arange(m) / times
    i = np.minimum(np.floor(x).astype(int), n - 2)
    t = (x - i).astype(np.float32)
    w = [((-t + 2) * t - 1) * t / 2, ((3 * t - 5) * t * t + 2) / 2, ((-3 * t + 4) * t + 1) * t / 2, (t - 1) * t * t / 2]
    ids = [np.clip(i + k, 0, n - 1) for k in (-1, 0, 1, 2)]
    rows = sum(a[j, :] * w[k][:, None] for k, j in enumerate(ids))
    return sum(rows[:, j] * w[k][None, :] for k, j in enumerate(ids)).astype(np.float32)
