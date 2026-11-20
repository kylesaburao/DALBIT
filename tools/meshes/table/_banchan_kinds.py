"""The banchan foods' pieces (_banchan's Kind): each sculpts one piece of its food in its own frame (resting near z = 0,
turned by the pile), sized from Kit.Food.Models.Pieces[kind] (and Mo.Pieces.garlic), with its material slots and the
per-corner attributes its look reads: `tone` (the piece's jitter, Pile.Jitter tone steps), `zone` (0..1 across the
piece's two looks: a kimchi piece's white stem to its leaf, a garlic slice's core to its rim) and, on kimchi, `rib`
(1 on the pale midrib).

Density: how many sculpted pieces per Pile.Counts piece. Sink: how far a piece settles into what it lands on, as a
share of its thickness. Both are this module's modelling choices.
"""
import math

import numpy as np

from ._banchan import Kind, Part, blob_solid, join, sheet, tube, _rot

# material slot names (each kind lists the ones it uses, in slot order)
FOOD, STEM, HEAD, SEED, POOL, SMEAR = "Food", "Stem", "Head", "Seed", "Pool", "Smear"


def _between(rng, pair):
    return float(rng.uniform(pair[0], pair[1]))


def _grid(nu, nv):
    u, v = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing="ij")
    return u, v


def _const(shape, value):
    return np.full(shape, float(value))


class _Kind(Kind):
    def __init__(self, v, models):
        super().__init__(v, models)
        self.pc = models["Pieces"][self.key]
        self.jitter = models["Pile"]["Jitter"]

    def slot(self, name):
        return self.slots.index(name)

    def slot_names(self):
        return list(self.slots)

    def tone(self, rng):
        return float(rng.integers(-self.jitter, self.jitter + 1))


class Leaf(_Kind):
    """Kimchi: a piece of napa cabbage cut across, two layers of it (the leaves nest as they were cut), each a thick
    pale stem curled like a trough with its midrib, its leaf thin and ruffled, the far end curling up (Curl), tipped
    either way (Roll); coated in chilli paste (the look)."""
    key, density, sink = "leaf", 1.3, 0.5
    slots = (FOOD, POOL, SMEAR)
    STEM_SHARE = 0.45  # the stem's share of the piece's length
    LEAF_THIN = 0.5  # the leaf's thickness over the stem's (Pieces.leaf.T)
    TROUGH = 0.22  # the stem's trough depth as a share of the width
    RUFFLE = 0.8  # the leaf's ruffle as a share of twice its thickness
    INNER = 0.8  # the inner layer's size over the outer's
    LAYER_SLIDE = 0.12  # how far the inner layer sits along the outer one, as a share of its length
    fit_tops = True  # each stage eaten down to the parts' stage height (_banchan.stage_keeps)
    left_share = {1: 0.12}  # the last portion is a piece or two, a clear step down from two portions

    def piece(self, rng, noise, scale):
        outer = self._layer(rng, noise, scale, 1.0)
        inner = self._layer(rng, noise, scale, self.INNER)
        c = self.pc
        inner.v[:, 0] += self.LAYER_SLIDE * c["L"] * scale
        inner.v[:, 2] += c["T"] * scale * 1.1  # resting in the outer layer's trough
        roll = math.radians(_between(rng, (-c["Roll"], c["Roll"])))
        return join([outer, inner]).transform(_rot(0.0, 0.0, roll))

    def _layer(self, rng, noise, scale, size):
        c = self.pc
        L = c["L"] * scale * size * _between(rng, (0.85, 1.25))
        W = c["W"] * scale * size * _between(rng, (0.8, 1.25))
        nu, nv = 8, 6
        u, v = _grid(nu, nv)
        seed = rng.uniform(0, 50)
        x = (u - 0.5) * L
        edge = 1 + 0.12 * noise.signed(u * 4 + seed, 3.3)  # torn, uneven edges
        y = (v - 0.5) * W * edge
        leafy = np.clip((u - self.STEM_SHARE) / (1 - self.STEM_SHARE), 0, 1)
        trough = self.TROUGH * W * (2 * v - 1) ** 2 * (1 - leafy)
        ruffle = self.RUFFLE * c["T"] * 2 * noise.signed(u * 7 + seed, v * 7) * leafy
        curl = math.sin(math.radians(c["Curl"])) * L * leafy ** 2 * 0.5
        mid = np.stack([x, y, trough + ruffle + curl], axis=-1)
        # the midrib (Pieces.leaf Rib wide, RibT proud, RibAt off the middle, RibLen of the length): a pale ridge down
        # the stem that thins out into the leaf
        across = (v - 0.5) * W - c["RibAt"] * W
        along = np.clip(1 - u / c["RibLen"], 0, 1) ** 0.5
        rib = np.exp(-(across / (c["Rib"] * scale)) ** 2 * 2) * along
        thick = c["T"] * scale * (1 - (1 - self.LEAF_THIN) * leafy) + c["RibT"] * scale * rib
        mid[..., 2] += c["RibT"] * scale * rib / 2
        p = sheet(mid, thick, (L, W), self.slot(FOOD),
                  {"zone": leafy, "rib": rib, "tone": _const(u.shape, self.tone(rng))})
        p.v[:, 2] -= p.v[:, 2].min()
        return p


class Heap(_Kind):
    """Spinach (sigeumchi namul): a cluster of two wilted leaves draped and folded, a thin stem and a sesame seed, as
    Pieces.heap's cluster (Blade, BladeW, T, Tilt, Tip, Curl, Stem, Seed)."""
    key, density, sink = "heap", 2.0, 0.5
    slots = (FOOD, STEM, SEED, POOL, SMEAR)
    SEEDS = 3  # sesame seeds per cluster (the parts lay one; dressed namul is well seeded)

    def _blade(self, rng, noise, scale):
        c = self.pc
        L = _between(rng, c["Blade"]) * scale
        W = _between(rng, c["BladeW"]) * scale
        nu, nv = 8, 4
        u, v = _grid(nu, nv)
        seed = rng.uniform(0, 50)
        width = np.sin(math.pi * np.clip(u, 0.02, 1) ** 0.75) * (0.7 + 0.3 * u)
        x = (u - 0.5) * L
        y = (v - 0.5) * W * width
        fold = W * 0.25 * np.abs(2 * v - 1) * (0.6 + 0.4 * noise(u * 3 + seed, 1.1))
        droop = -L * 0.35 * (u - 0.4) ** 2 + math.sin(math.radians(_between(rng, c["Curl"]))) * L * c["Tip"] * u ** 3
        wrinkle = c["T"] * 1.2 * noise.signed(u * 9 + seed, v * 5)
        mid = np.stack([x, y, fold + droop + wrinkle], axis=-1)
        part = sheet(mid, _const(u.shape, c["T"] * scale), (L, W), self.slot(FOOD),
                     {"zone": v, "tone": _const(u.shape, self.tone(rng))})
        tilt = math.radians(c["Tilt"])
        return part.transform(_rot(rng.uniform(-0.6, 0.6), rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt)))

    def piece(self, rng, noise, scale):
        c = self.pc
        a = self._blade(rng, noise, scale)
        b = self._blade(rng, noise, scale)
        b.transform(_rot(rng.uniform(1.5, 4.5)))
        b.v[:, :2] += rng.uniform(-1, 1, 2) * c["R"] * c["Spread"] * 0.5
        st = c["Stem"]
        sl = st["L"] * scale
        t = np.linspace(0, 1, 7)
        bend = rng.uniform(-0.4, 0.4)
        path = np.stack([(t - 0.5) * sl, sl * bend * (t - 0.5) ** 2, 0.004 + 0.01 * np.sin(math.pi * t)], axis=-1)
        stem = tube(path, st["W"] / 2 * scale, 5, self.slot(STEM), sl, {"tone": float(st["Step"])})
        stem.transform(_rot(rng.uniform(0, math.pi)))
        sd = c["Seed"]
        top = max(float(a.v[:, 2].max()), float(b.v[:, 2].max()))
        seeds = []
        for _ in range(self.SEEDS):  # sesame scattered over the cluster, resting on its top
            seed = blob_solid(None, (rng.uniform(-1, 1) * c["R"], rng.uniform(-1, 1) * c["R"], 0.0), sd["L"] / 2,
                              sd["W"] / 2, sd["T"] / 2, self.slot(SEED), seg=6, rings=3, noise=noise,
                              attrs={"tone": 0.0})
            seed.transform(_rot(rng.uniform(0, math.pi)))
            seed.v[:, 2] += top - sd["T"] * rng.uniform(0.5, 2.5)
            seeds.append(seed)
        return join([a, b, stem] + seeds)


class Sprout(_Kind):
    """Bean sprouts (kongnamul muchim): a pale stem bent once (Split, Bend), lying Lift degrees up off the dish, a
    yellow bean head at its high end and a fine root at its low end (Pieces.sprout L, R, Head, Size, Lift)."""
    key, density, sink = "sprout", 4.0, 0.6
    slots = (STEM, HEAD, SEED, POOL, SMEAR)
    SIDES = 6
    ROOT_SHARE = 0.25  # the root's length over the stem's
    THICK = 1.4  # the stem's radius over Pieces.sprout R (a crisp sprout, not a pin)
    HEAD_SCALE = 1.4  # the bean head over Pieces.sprout Head
    BEAN = (1.7, 1.0, 0.8)  # the head's half-length, half-width and half-height over its radius
    BEAN_BEND = 0.35  # the head's kidney curve
    CURL = (0.1, 0.3)  # radians a stem turns each step before its bend (a sprout is never straight)

    def piece(self, rng, noise, scale):
        c = self.pc
        length = c["L"] * _between(rng, c["Size"]) * scale
        bend = math.radians(_between(rng, c["Bend"])) * rng.choice((-1, 1))
        # a whole sprout lies Lift up off the dish; the last bits (scale < 1) lie flat in the smear
        rise = math.sin(math.radians(c["Lift"])) if scale >= 1 else 0.0
        n = 9
        curl = rng.uniform(*self.CURL) * rng.choice((-1, 1))
        pts, a, a0 = [np.zeros(3)], 0.0, 0.0
        for k in range(1, n):
            t = k / (n - 1)
            if t <= c["Split"]:
                a0 = a = a0 + curl
            else:
                a = a0 + bend * min((t - c["Split"]) / 0.15, 1.0)
            step = length / (n - 1)
            pts.append(pts[-1] + step * np.array([math.cos(a), math.sin(a), rise]))
        path = np.array(pts)
        path[:, :2] -= path[:, :2].mean(axis=0)
        r = c["R"] * self.THICK * scale * (1 + 0.15 * noise.signed(np.arange(n) * 0.7 + rng.uniform(0, 9), 2.0))
        r[0] *= 0.6
        stem = tube(path, r, self.SIDES, self.slot(STEM), length, {"tone": self.tone(rng)})
        root = path[0] + (path[0] - path[1]) / np.linalg.norm(path[1] - path[0]) * np.linspace(
            0, length * self.ROOT_SHARE, 4)[:, None] * np.array([1, 1, -0.2])
        root_t = tube(root[::-1] if False else root, np.linspace(c["R"] * 0.5, c["R"] * 0.15, 4) * scale, 4,
                      self.slot(STEM), length * self.ROOT_SHARE, {"tone": float(c["HeadStep"]) * -0.3})
        hd = c["Head"] * self.HEAD_SCALE * scale
        tip = path[-1]
        d = (path[-1] - path[-2]) / np.linalg.norm(path[-1] - path[-2])
        head = blob_solid(None, (0, 0, 0), hd * self.BEAN[0], hd * self.BEAN[1], hd * self.BEAN[2], self.slot(HEAD),
                          seg=10, rings=6, noise=noise, attrs={"tone": float(c["HeadStep"])})
        head.v[:, 1] += self.BEAN_BEND * head.v[:, 0] ** 2 / hd  # a kidney curve: a bean, not a ball
        yaw = math.atan2(d[1], d[0])
        head.transform(_rot(yaw, -math.asin(max(min(d[2], 1), -1))))
        head.v += tip + d * hd
        return join([stem, root_t, head])


class Cube(_Kind):
    """Braised radish (mu jorim): a rounded cube of S (Size), its corners softened and its faces a little uneven,
    tipped up to Tilt degrees (Pieces.cube)."""
    key, density, sink = "cube", 1.3, 0.15
    slots = (FOOD, SEED, POOL, SMEAR)
    ROUND = 5.0  # the superellipsoid exponent: higher is squarer
    N = 4  # grid cells per face

    def piece(self, rng, noise, scale):
        """One closed, welded rounded cube: each face an N x N grid pushed out to the superellipsoid, outward-facing,
        its own island (the six laid in a 3 x 2 block)."""
        c = self.pc
        s = c["S"] * _between(rng, c["Size"]) * scale
        seed = rng.uniform(0, 30)
        n = self.N
        index, verts, faces, uvs = {}, [], [], []

        def vert(p):
            key = tuple(np.round(p, 6))
            if key not in index:
                q = np.array(p, dtype=np.float64)
                q = q / (np.abs(q) ** self.ROUND).sum() ** (1 / self.ROUND) * s / 2
                q *= 1 + 0.05 * float(noise.signed(q[0] * 40 + seed, q[1] * 40, q[2] * 40))
                index[key] = len(verts)
                verts.append(q)
            return index[key]

        for f in range(6):
            axis, sign = f // 2, 1 if f % 2 == 0 else -1
            ua, va = (axis + 1) % 3, (axis + 2) % 3
            col, row = f % 3, f // 3
            for i in range(n):
                for j in range(n):
                    quad = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        p = [0.0, 0.0, 0.0]
                        p[axis], p[ua], p[va] = sign, (i + di) / n * 2 - 1, (j + dj) / n * 2 - 1
                        quad.append((vert(p), ((col + (i + di) / n) * s, (row + (j + dj) / n) * s)))
                    if sign < 0:  # (ua, va, axis) is right-handed, so the -axis face winds the other way to face out
                        quad = quad[::-1]
                    faces.append([q[0] for q in quad])
                    uvs.append([q[1] for q in quad])
        piece = Part((3 * s, 2 * s))
        t = self.tone(rng)
        piece.add(np.array(verts), faces, uvs, self.slot(FOOD), {"tone": [[t] * 4 for _ in faces],
                                                                 "zone": [[0.0] * 4 for _ in faces]})
        tilt = math.radians(c["Tilt"])
        piece.transform(_rot(0.0, rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt)))
        piece.v[:, 2] -= piece.v[:, 2].min()
        return piece


class Garlic(_Kind):
    """Sliced garlic: a thin slice of a clove, round on its back and flatter where it met the next clove, its core
    paler (Core, CoreStep), R (times GROW), T (times THICK) and Size from Mo.Pieces.garlic, tipped up to Tilt
    degrees."""
    key, density, sink = "garlic", 1.5, 0.3
    slots = (FOOD, POOL, SMEAR)
    mound_pull = 1.0  # slices heaped in a steep little cone, so it sinks a step at each portion
    FLAT = 0.62  # the slice's flat side reaches this share of the radius
    GROW = 1.3  # the slice's radius over Mo.Pieces.garlic R (read at the table, the parts' slices are specks)
    THICK = 1.6  # its thickness over T (a slice with a cut edge, not a foil)

    def piece(self, rng, noise, scale):
        c = self.pc
        r = c["R"] * self.GROW * _between(rng, c["Size"]) * scale
        nu = nv = 4  # a slice is small: a coarse grid keeps a dish of them light
        u, v = _grid(nu, nv)
        a, b = u * 2 - 1, v * 2 - 1
        x = a * np.sqrt(1 - b ** 2 / 2) * r
        y = b * np.sqrt(1 - a ** 2 / 2) * r
        y = np.where(y < 0, y * self.FLAT, y)
        seed = rng.uniform(0, 30)
        z = c["T"] * 0.4 * noise.signed(x * 60 + seed, y * 60)
        mid = np.stack([x, y * (1 + 0.1 * noise.signed(seed, 1.0)), z], axis=-1)
        rad = np.sqrt((x / r) ** 2 + (np.maximum(y, 0) / r) ** 2 + (np.minimum(y, 0) / (r * self.FLAT)) ** 2)
        part = sheet(mid, _const(u.shape, c["T"] * self.THICK * scale), (2 * r, 2 * r), self.slot(FOOD),
                     {"zone": np.clip(rad, 0, 1), "tone": _const(u.shape, self.tone(rng))})
        tilt = math.radians(c["Tilt"])
        return part.transform(_rot(0.0, rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt)))


KINDS = {k.key: k for k in (Leaf, Heap, Sprout, Cube, Garlic)}
