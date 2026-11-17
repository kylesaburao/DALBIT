"""Plan-space helpers for the table's food meshes: seeded value noise, polygons and their distances, strokes, and a
shelf packer for item-made atlas UVs. Pure numpy and mathutils (no bpy), so the same draw comes out of every run.

Plan coordinates are Blender's (x, y): Roblox x and Roblox -z. Heights are Blender z (Roblox y).
"""
import math

import numpy as np

NOISE_PERIOD = 128  # the noise lattice repeats after this many cells: more than any piece spans at the scales used


class Noise:
    """Smooth value noise on a seeded lattice, in 2D or 3D, vectorised over numpy arrays."""

    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        self.table = rng.random(NOISE_PERIOD ** 3).reshape((NOISE_PERIOD,) * 3)

    def __call__(self, x, y, z=0.0):
        x, y, z = (np.asarray(a, dtype=np.float64) for a in (x, y, z))
        x, y, z = np.broadcast_arrays(x, y, z)
        xi, yi, zi = (np.floor(a).astype(np.int64) for a in (x, y, z))
        fx, fy, fz = x - xi, y - yi, z - zi
        sx, sy, sz = (f * f * (3 - 2 * f) for f in (fx, fy, fz))
        t, p = self.table, NOISE_PERIOD

        def at(dx, dy, dz):
            return t[(xi + dx) % p, (yi + dy) % p, (zi + dz) % p]

        lerp = lambda a, b, s: a + (b - a) * s  # noqa: E731
        x00 = lerp(at(0, 0, 0), at(1, 0, 0), sx)
        x10 = lerp(at(0, 1, 0), at(1, 1, 0), sx)
        x01 = lerp(at(0, 0, 1), at(1, 0, 1), sx)
        x11 = lerp(at(0, 1, 1), at(1, 1, 1), sx)
        return lerp(lerp(x00, x10, sy), lerp(x01, x11, sy), sz)

    def fbm(self, x, y, z=0.0, octaves=4, gain=0.5, lacunarity=2.0):
        """Fractal sum, 0..1 around 0.5."""
        total, amp, freq, norm = 0.0, 1.0, 1.0, 0.0
        for o in range(octaves):
            total = total + amp * self(np.asarray(x) * freq + 17.1 * o, np.asarray(y) * freq + 31.7 * o,
                                       np.asarray(z) * freq + 7.3 * o)
            norm += amp
            amp *= gain
            freq *= lacunarity
        return total / norm

    def signed(self, x, y=0.0, z=0.0):
        """-1..1."""
        return self(x, y, z) * 2 - 1


# ---------------------------------------------------------------- polygons

def area(poly):
    p = np.asarray(poly)
    x, y = p[:, 0], p[:, 1]
    return 0.5 * float(np.dot(x, np.roll(y, -1)) - np.dot(np.roll(x, -1), y))


def ccw(poly):
    """The polygon wound counter-clockwise."""
    return list(poly) if area(poly) > 0 else list(poly)[::-1]


def inside(points, poly):
    """Even-odd point-in-polygon for an (n, 2) array."""
    pts = np.asarray(points, dtype=np.float64)
    p = np.asarray(poly, dtype=np.float64)
    x, y = pts[:, 0:1], pts[:, 1:2]
    x0, y0 = p[:, 0][None, :], p[:, 1][None, :]
    x1, y1 = np.roll(p[:, 0], -1)[None, :], np.roll(p[:, 1], -1)[None, :]
    cond = (y0 > y) != (y1 > y)
    with np.errstate(divide="ignore", invalid="ignore"):
        xc = x0 + (y - y0) * (x1 - x0) / (y1 - y0)
    return (np.sum(cond & (x < xc), axis=1) % 2) == 1


def distance(points, loop):
    """Distance from each point to a closed polyline, and the arc length of the nearest point on it."""
    pts = np.asarray(points, dtype=np.float64)
    a = np.asarray(loop, dtype=np.float64)
    b = np.roll(a, -1, axis=0)
    seg = b - a
    seg_len = np.linalg.norm(seg, axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg_len)[:-1]])
    d2 = np.einsum("ij,ij->i", seg, seg)
    rel = pts[:, None, :] - a[None, :, :]
    t = np.clip(np.einsum("nij,ij->ni", rel, seg) / np.maximum(d2, 1e-18)[None, :], 0, 1)
    near = a[None, :, :] + t[..., None] * seg[None, :, :]
    dist = np.linalg.norm(pts[:, None, :] - near, axis=2)
    k = np.argmin(dist, axis=1)
    rows = np.arange(len(pts))
    return dist[rows, k], cum[k] + t[rows, k] * seg_len[k]


def perimeter(loop):
    a = np.asarray(loop)
    return float(np.sum(np.linalg.norm(np.roll(a, -1, axis=0) - a, axis=1)))


def resample(loop, step):
    """A closed polyline resampled at even arc length, about `step` apart."""
    a = np.asarray(loop, dtype=np.float64)
    closed = np.concatenate([a, a[:1]])
    seg = np.linalg.norm(np.diff(closed, axis=0), axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg)])
    n = max(int(round(cum[-1] / step)), 3)
    at = np.linspace(0, cum[-1], n, endpoint=False)
    x = np.interp(at, cum, closed[:, 0])
    y = np.interp(at, cum, closed[:, 1])
    return [(float(p), float(q)) for p, q in zip(x, y)]


def chaikin(loop, passes):
    """Corner-cutting smoothing of a closed polyline."""
    a = np.asarray(loop, dtype=np.float64)
    for _ in range(passes):
        b = np.roll(a, -1, axis=0)
        a = np.stack([0.75 * a + 0.25 * b, 0.25 * a + 0.75 * b], axis=1).reshape(-1, 2)
    return [tuple(p) for p in a]


def stroke(centre, half_widths):
    """A closed outline round a centreline with a half-width at each point (zero at a tip): left side out, right side
    back."""
    c = np.asarray(centre, dtype=np.float64)
    h = np.asarray(half_widths, dtype=np.float64)
    tang = np.gradient(c, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-12)
    normal = np.stack([-tang[:, 1], tang[:, 0]], axis=1)
    left = c + normal * h[:, None]
    right = c - normal * h[:, None]
    pts = np.concatenate([left, right[::-1]])
    keep = [0]
    for i in range(1, len(pts)):  # drop repeated tips
        if np.linalg.norm(pts[i] - pts[keep[-1]]) > 1e-6:
            keep.append(i)
    return ccw([tuple(p) for p in pts[keep]])


def blob(cx, cy, radius, noise, wobble, n=10, stretch=1.0, angle=0.0):
    """An irregular round outline (a fat fleck): the radius wobbles by `wobble` of itself."""
    out = []
    ca, sa = math.cos(angle), math.sin(angle)
    for i in range(n):
        t = 2 * math.pi * i / n
        r = radius * (1 + wobble * float(noise.signed(cx * 50 + math.cos(t) * 1.3, cy * 50 + math.sin(t) * 1.3)))
        x, y = r * math.cos(t) * stretch, r * math.sin(t)
        out.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    return ccw(out)


def flow(start, heading, length, step, noise, bend, scale):
    """A wandering centreline: from `start` along `heading` (radians), turning by noise (`bend` radians per stud at full
    noise, the noise sampled at `scale` per stud)."""
    pts = [np.asarray(start, dtype=np.float64)]
    a = heading
    n = max(int(length / step), 2)
    for _ in range(n):
        p = pts[-1]
        a += bend * step * float(noise.signed(p[0] * scale, p[1] * scale, 3.7))
        pts.append(p + step * np.array([math.cos(a), math.sin(a)]))
    return pts


# ---------------------------------------------------------------- atlas

def shelf_pack(rects, pad):
    """Packs named rects (name, w, h in studs) into the unit square at one scale (UV units per stud), as large as fits
    with `pad` UV between rects and at the border. Returns (scale, {name: (u0, v0)})."""

    def place(scale):
        order = sorted(rects, key=lambda r: -r[2])
        x, y, row_h, at = pad, pad, 0.0, {}
        for name, w, h in order:
            w, h = w * scale, h * scale
            if x + w + pad > 1.0:
                x, y, row_h = pad, y + row_h + pad, 0.0
            if w + 2 * pad > 1.0 or y + h + pad > 1.0:
                return None
            at[name] = (x, y)
            x += w + pad
            row_h = max(row_h, h)
        return at

    lo, hi = 0.0, 100.0
    best = None
    for _ in range(40):
        mid = (lo + hi) / 2
        at = place(mid)
        if at is None:
            hi = mid
        else:
            lo, best = mid, at
    return lo, best


# ---------------------------------------------------------------- finishes

def rgb(finish):
    """A dumped finish's colour, sRGB 0-255: a resolved one's `rgb`, or a composition's (FoodModelKit.with: Base's
    colour Mix of the way to Toward's)."""
    if "rgb" in finish:
        return list(finish["rgb"])
    base = rgb(finish["Base"])
    if "Toward" in finish:
        toward = rgb(finish["Toward"])
        return [b + (t - b) * finish["Mix"] for b, t in zip(base, toward)]
    return base
