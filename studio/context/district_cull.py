"""Ground district plan (district_plan.py is the entry): numpy culling for its many-shape distance searches.

district_plan's checks ask, for a plan segment or a point, the least distance to many rects (x0, y0, x1, y1) and
circles (x, y, r), or every shape nearer than a threshold. Here a Shapes table gives, for a query box, a lower bound
per shape on that distance; `least` and `under` use the bounds to pick the only shapes that can matter, and the caller
measures those with its own pure-Python distance, in source order. Numpy decides only which shapes cannot matter,
never a value that is compared, printed or written, so every result matches measuring each shape in turn.

The bound for a rect is the Chebyshev gap between the query box and the rect (no greater than any Euclidean distance
between them); for a circle, the Chebyshev gap from the query box to its centre less its radius (no greater than the
signed distance `centre distance - r`, which is negative where the query crosses the circle). `overlap_any` and
`inside` are the exact numpy forms of district_plan's `overlaps` and `contains`: they use only the comparisons and the
subtractions those make, so they agree with them bit for bit.

Pure geometry: plain floats and tuples in, Python ints, bools and lists out.
"""
import math

import numpy as np

SLACK = 1e-9   # a bound counts as reaching a limit this far past it: room for the bound's own float rounding
PAIR_STEPS = 512   # near_pairs takes this many steps at a time, so its arrays stay a few megabytes
DECIDE = 1e-7      # grid_at_least lets numpy's hypot settle a point this far or further from the limit; nearer, measure


class Shapes:
    """Rects (x0, y0, x1, y1) and circles (x, y, r), each as a box and a radius (0 for a rect), for lower bounds."""

    def __init__(self, shapes):
        boxes = [(s[0], s[1], s[0], s[1]) if len(s) == 3 else tuple(s[:4]) for s in shapes]
        self.n = len(boxes)
        arr = np.array(boxes, dtype=float).reshape(self.n, 4)
        self.x0, self.y0, self.x1, self.y1 = arr[:, 0], arr[:, 1], arr[:, 2], arr[:, 3]
        self.rad = np.array([s[2] if len(s) == 3 else 0.0 for s in shapes], dtype=float)

    @classmethod
    def segments(cls, segs):
        """The bounding boxes of plan segments (a, b), a and b points."""
        return cls([seg_box(a, b) for a, b in segs])

    def apart(self, x0, y0, x1, y1):
        """Per shape, whether its rect (a circle's square) lies wholly outside the box (x0, y0, x1, y1)."""
        return ((self.x1 + self.rad < x0) | (self.x0 - self.rad > x1)
                | (self.y1 + self.rad < y0) | (self.y0 - self.rad > y1))

    def lower(self, x0, y0, x1, y1):
        """Per shape, a lower bound on the distance from any point of the box (x0, y0, x1, y1) to it."""
        gx = np.maximum(np.maximum(self.x0 - x1, x0 - self.x1), 0.0)
        gy = np.maximum(np.maximum(self.y0 - y1, y0 - self.y1), 0.0)
        return np.maximum(gx, gy) - self.rad

    def lower_seg(self, a, b):
        """Per shape, a lower bound on the distance from plan segment a-b to it."""
        return self.lower(min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1]))

    def lower_shape(self, q):
        """Per shape, a lower bound on the distance from rect or circle q to it (q's radius taken off too)."""
        if len(q) == 3:
            return self.lower(q[0], q[1], q[0], q[1]) - q[2]
        return self.lower(q[0], q[1], q[2], q[3])


def seg_box(a, b):
    """Plan segment a-b's bounding box (x0, y0, x1, y1)."""
    return (min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1]))


class ByLevel(list):
    """A list of items, kept as given, with each level's item indices (`levels`, ascending) and their geometry as a
    Shapes (`shapes`): level(item) names an item's level, geom(item) gives its rect or circle."""

    def __init__(self, items, level, geom):
        super().__init__(items)
        self.levels = {}
        for i, item in enumerate(self):
            self.levels.setdefault(level(item), []).append(i)
        self.shapes = {lv: Shapes([geom(self[i]) for i in idx]) for lv, idx in self.levels.items()}


def least(lower, measure):
    """Every candidate that can hold the least measured value, as [(index, measure(index))] in index order: measured
    in ascending order of its lower bound until a bound passes the least value measured so far. An index left out
    measures more than the least, so a first-least scan of the result in index order picks what a scan of all does."""
    best = math.inf
    out = []
    for i in np.argsort(lower, kind="stable").tolist():
        if lower[i] > best + SLACK:
            break
        d = measure(i)
        out.append((i, d))
        if d < best:
            best = d
    out.sort(key=lambda q: q[0])
    return out


def under(lower, limit):
    """The indices, ascending, whose lower bound reaches limit: every one that can measure at most limit."""
    return np.nonzero(lower <= limit + SLACK)[0].tolist()


def rect_table(rects):
    """Rects (x0, y0, x1, y1) as an (n, 4) float array for overlap_any."""
    return np.array([tuple(r[:4]) for r in rects], dtype=float).reshape(len(rects), 4)


def overlap_any(table, r, eps=1e-6):
    """Whether rect r overlaps any rect of table (rect_table) by more than eps both ways: district_plan's overlaps."""
    if len(table) == 0:
        return False
    w = np.minimum(r[2], table[:, 2]) - np.maximum(r[0], table[:, 0])
    h = np.minimum(r[3], table[:, 3]) - np.maximum(r[1], table[:, 1])
    return bool(np.any((w > eps) & (h > eps)))


def inside(px, py, table, eps=1e-6):
    """An (n points, n rects) mask: point k lies in rect j of table (rect_table) within eps, district_plan's contains."""
    x = np.asarray(px, dtype=float)[:, None]
    y = np.asarray(py, dtype=float)[:, None]
    return ((table[None, :, 0] - eps <= x) & (x <= table[None, :, 2] + eps)
            & (table[None, :, 1] - eps <= y) & (y <= table[None, :, 3] + eps))


def inside_pairs(px, py, table, eps=1e-6):
    """Every (point, rect) index pair of `inside`'s mask that holds, point by point and each point's rects in order."""
    if len(px) == 0 or len(table) == 0:
        return []
    k, j = np.nonzero(inside(px, py, table, eps))
    return list(zip(k.tolist(), j.tolist()))


def near_pairs(xs, ys, groups, reach):
    """Every (step, i, j), i < j, where items i and j of different groups stand within reach of each other along
    both axes at that step (xs[step][i], ys[step][i] the positions; groups[i] item i's group): by step, then i, then j."""
    if not xs:
        return []
    n = len(groups)
    codes = {g: c for c, g in enumerate(dict.fromkeys(groups))}
    g = np.array([codes[v] for v in groups])
    i, j = np.triu_indices(n, 1)
    other = g[i] != g[j]
    i, j = i[other], j[other]
    out = []
    for s0 in range(0, len(xs), PAIR_STEPS):
        x = np.array(xs[s0:s0 + PAIR_STEPS], dtype=float).reshape(-1, n)
        y = np.array(ys[s0:s0 + PAIR_STEPS], dtype=float).reshape(-1, n)
        step, k = np.nonzero((np.abs(x[:, i] - x[:, j]) <= reach) & (np.abs(y[:, i] - y[:, j]) <= reach))
        out += zip((step + s0).tolist(), i[k].tolist(), j[k].tolist())
    return out


def box_gap(p, q):
    """The Chebyshev gap between the bounding boxes of point lists p and q: no more than any distance between them."""
    px, py = [v[0] for v in p], [v[1] for v in p]
    qx, qy = [v[0] for v in q], [v[1] for v in q]
    gx = max(min(qx) - max(px), min(px) - max(qx), 0.0)
    gy = max(min(qy) - max(py), min(py) - max(qy), 0.0)
    return max(gx, gy)


def grid_at_least(a0, b0, step, na, nb, box, rects, limit, measure):
    """The grid points (i, j), i in 0..na and j in 0..nb, by i then j, whose room is at least limit: the room of the
    point (a0 + i * step, b0 + j * step) is the least of its distances in from box's sides (x0, y0, x1, y1) and out to
    each rect. Numpy settles every point whose room stands DECIDE or more from limit; measure(i, j), the caller's exact
    room, settles the rest."""
    a = np.broadcast_to(a0 + np.arange(na + 1)[:, None] * step, (na + 1, nb + 1))
    b = np.broadcast_to(b0 + np.arange(nb + 1)[None, :] * step, (na + 1, nb + 1))
    room = np.minimum(np.minimum(a - box[0], box[2] - a), np.minimum(b - box[1], box[3] - b))
    for r in rects:
        dx = np.maximum(np.maximum(r[0] - a, 0.0), a - r[2])
        dy = np.maximum(np.maximum(r[1] - b, 0.0), b - r[3])
        room = np.minimum(room, np.hypot(dx, dy))
    sure = room >= limit + DECIDE
    near = np.abs(room - limit) < DECIDE
    i, j = np.nonzero(sure | near)
    return [(p, q) for p, q, ok in zip(i.tolist(), j.tolist(), sure[i, j].tolist()) if ok or measure(p, q) >= limit]
