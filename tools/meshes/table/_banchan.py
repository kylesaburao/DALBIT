"""The banchan foods as meshes (brief 72 items 9 and 11): a pile of sculpted pieces in the banchan bowl, eaten in
portions. A dish of Kit.Food.Eat.Portions.Dish[kind] portions has a stage per portions left, p<n> .. p0: one mesh per
stage holding the pieces still there and the dish's sauce, pooled under the pile, thinning as the pile goes, and at p0 a
smear dragged by chopsticks with a few bits left. Pieces keep one island in the item's atlas across every stage
(ATLAS_UV "item"); the bowl is the shared vessel (`bowl`).

The pile follows FoodDishes.pile: Kit.Food.Models.Pile counts (Mound, Layer, Little) of Kit.Food.Models.Pieces[kind]
pieces, the layer spread over LayerReach of the dish's inner radius, the mound over MoundReach, the last bits by the
smear (SmearAt, SmearR, LittleSpread); colours from the food's finish, each piece jittered Pile.Jitter tone steps, the
sauce JuiceStep steps darker or the kind's Liner finish. The pieces are dropped onto a height map so they rest on the
dish and on one another, and the pile is eaten from its top, the mound first, as setLevel hides it.

The module's own modelling choices are named where they are set.
"""
import math

import bpy
import numpy as np

from lib import materials

from . import _field

DROP_CELL = 0.004  # studs, the height map's cell
DROP_TRIES = 6  # places tried for each dropped piece
MOUND_PULL = 0.35  # studs of height a piece trades for each stud nearer the middle (how steep the heap stands)
REST_PERCENTILE = 93  # a dropped piece rests on this percentile of its contacts, not the highest
SINK = 0.25  # a piece settles this share of its thickness into what it lands on
WALL_GAP = 0.006  # studs a piece keeps off the bowl's inside
POOL_SHARE = 0.25  # the sauce pool's depth as a share of Pile.BaseH (pieces rest on the floor, half in it)
POOL_LEFT = {6: 1.0, 5: 1.0, 4: 0.85, 3: 0.7, 2: 0.5, 1: 0.32}  # the pool's depth share by portions left (a 6 dish)
POOL_SPREAD = 0.45  # the pool's reach at its last portion as a share of its full reach (it shrinks as it is mopped up)
HEAP_STRETCH_MAX = 1.5  # the most the full pile is drawn taller to stand as high as the parts' full dish
FILM = 0.0025  # studs, the thinnest sauce film
BIT_SCALE = 0.55  # the last bits are torn pieces this much of a piece's size
SMEAR_DRAG = 2.2  # the smear's length over its width: dragged by the chopsticks
DROPLETS = 5
UV_PAD = 0.01
FIT_TOL = 0.01  # studs a fitted kind's stage may stand over the parts' stage box (`stage_keeps`)


def values(ctx):
    v = getattr(ctx, "values", None)
    return v if v is not None else ctx.specs["values"]


def kit_tone(rgb, step):
    """Kit.tone: each channel moved `step` (0-255 units), clamped."""
    return [min(max(c + step, 0), 255) for c in rgb]


# ---------------------------------------------------------------- the dish

class Dish:
    """The banchan bowl's inside: the kit bowl's inside profile (`inner`, [(r, h), ...] from the floor's middle up),
    and the pile's reach ri = R - WallT as FoodDishes.pile takes it (Kit.Food.Models.Banchan)."""

    def __init__(self, models, inner):
        from . import _kit

        b = models["Banchan"]
        self.inner = inner
        self.floor = _kit.floor_top(inner)
        self.ri = b["R"] - b["WallT"]
        self.wall = max(r for r, _ in inner)
        self._radius_at = _kit.radius_at

    def inside(self, z):
        """The radius a piece may reach at height z, a gap in from the bowl's inside."""
        return self._radius_at(self.inner, max(z, self.floor)) - WALL_GAP  # below the floor: the floor's edge

    def surface(self, r):
        """The inside's height at radius r (the floor, then up the belly)."""
        prof = self.inner
        if r <= prof[0][0]:
            return prof[0][1]
        for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
            if r0 <= r <= r1 and r1 > r0:
                return h0 + (h1 - h0) * (r - r0) / (r1 - r0)
        return prof[-1][1]


def bowl(pieces, name):
    """The shared banchan bowl (one upload, its own texture set) from a dish's parts pieces (the dump's): the lip's
    outer radius and top, the wall's thickness, the foot's radius and height. Returns (obj, inner)."""
    from . import _kit

    def named(n):
        return [p for p in pieces if p["name"] == n]

    lips, walls, foot = named("Lip"), named("Wall"), named("Foot")[0]
    r = max(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) + p["size"][0] / 2 for p in lips)
    h = max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in lips)
    return _kit.bowl(name, r, h, walls[0]["size"][0], foot["size"][1] / 2, foot["size"][0])


# ---------------------------------------------------------------- mesh pieces

class Part:
    """A piece of a stage mesh: vertices (bowl frame, studs), faces with a material slot, per-corner uv in the
    piece's own island (studs) and attributes. island: (w, h) studs, or a named shared island."""

    def __init__(self, island):
        self.v = np.zeros((0, 3))
        self.faces, self.uv, self.mat, self.attr = [], [], [], {}
        self.island = island
        self.band, self.top = 3, 0.0

    def add(self, verts, faces, uvs, mat, attrs=None):
        base = len(self.v)
        self.v = np.concatenate([self.v, np.asarray(verts, dtype=np.float64)])
        for f, fu in zip(faces, uvs):
            self.faces.append(tuple(i + base for i in f))
            self.uv.append(list(fu))
            self.mat.append(mat)
        for name, per_face in (attrs or {}).items():
            self.attr.setdefault(name, [])
            self.attr[name].extend(per_face)
        return self

    def transform(self, m):
        self.v = self.v @ m[:3, :3].T + m[:3, 3]
        return self


def _rot(yaw, pitch=0.0, roll=0.0):
    cy, sy, cp, sp, cr, sr = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(
        roll)
    rz = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    ry = np.array([[cp, 0, sp], [0, 1, 0], [-sp, 0, cp]])
    rx = np.array([[1, 0, 0], [0, cr, -sr], [0, sr, cr]])
    m = np.eye(4)
    m[:3, :3] = rz @ ry @ rx
    return m


def sheet(mid, thick, size, mat, attrs=None, zone=None):
    """A closed sheet from a grid of mid-surface points (nu+1, nv+1, 3) and a thickness per point: top and bottom
    faces and a rim. Its island is size (w, h) studs for the top, the bottom beside it. attrs: per-point arrays of
    attributes, laid on the corners. Returns a Part."""
    nu, nv = mid.shape[0] - 1, mid.shape[1] - 1
    du = np.gradient(mid, axis=0)
    dv = np.gradient(mid, axis=1)
    n = np.cross(du, dv)
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-12)
    top = mid + n * (thick[..., None] / 2)
    bot = mid - n * (thick[..., None] / 2)
    w, h = size
    pad = UV_PAD * 2
    part = Part((2 * w + pad, h))
    nvt = (nu + 1) * (nv + 1)
    verts = np.concatenate([top.reshape(-1, 3), bot.reshape(-1, 3)])
    idx = lambda i, j, b=0: b * nvt + i * (nv + 1) + j  # noqa: E731
    uv_top = lambda i, j: (i / nu * w, j / nv * h)  # noqa: E731
    uv_bot = lambda i, j: (w + pad + (1 - i / nu) * w, j / nv * h)  # noqa: E731
    faces, uvs, fattr = [], [], {k: [] for k in (attrs or {})}

    def corner_attrs(ij):
        for k, arr in (attrs or {}).items():
            fattr[k].append([float(arr[i, j]) for i, j in ij])

    for i in range(nu):
        for j in range(nv):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            faces.append([idx(a, b) for a, b in q])
            uvs.append([uv_top(a, b) for a, b in q])
            corner_attrs(q)
            qb = q[::-1]
            faces.append([idx(a, b, 1) for a, b in qb])
            uvs.append([uv_bot(a, b) for a, b in qb])
            corner_attrs(qb)
    ring = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [
        (0, j) for j in range(nv, 0, -1)]
    for k in range(len(ring)):
        a, b = ring[k], ring[(k + 1) % len(ring)]
        faces.append([idx(*b), idx(*a), idx(*a, 1), idx(*b, 1)])
        uvs.append([uv_top(*b), uv_top(*a), uv_top(*a), uv_top(*b)])
        corner_attrs([b, a, a, b])
    part.add(verts, faces, uvs, mat, fattr)
    return part


def tube(path, radius, sides, mat, island_w, attrs_along=None):
    """A closed tube along a path (n, 3) with a radius per point (tips taper to it); its island wraps round."""
    path = np.asarray(path, dtype=np.float64)
    r = np.broadcast_to(np.asarray(radius, dtype=np.float64), (len(path),))
    tang = np.gradient(path, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-12)
    ref = np.array([0.0, 0.0, 1.0]) if abs(tang[0, 2]) < 0.9 else np.array([1.0, 0.0, 0.0])
    side = np.cross(tang[0], ref)
    side /= np.linalg.norm(side)
    rings = []
    for k in range(len(path)):
        side = side - tang[k] * np.dot(side, tang[k])
        side /= max(np.linalg.norm(side), 1e-12)
        up = np.cross(tang[k], side)
        ang = np.linspace(0, 2 * math.pi, sides, endpoint=False)
        rings.append(path[k] + r[k] * (np.cos(ang)[:, None] * side + np.sin(ang)[:, None] * up))
    verts = np.concatenate(rings + [path[:1], path[-1:]])
    length = float(np.sum(np.linalg.norm(np.diff(path, axis=0), axis=1)))
    circ = 2 * math.pi * float(r.max())
    part = Part((length, circ))
    faces, uvs = [], []
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    for k in range(len(path) - 1):
        for s in range(sides):
            a, b = k * sides + s, k * sides + (s + 1) % sides
            faces.append([a, b, b + sides, a + sides])
            u0, u1 = along[k], along[k + 1]
            v0, v1 = s / sides * circ, (s + 1) / sides * circ
            uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
    c0, c1 = len(path) * sides, len(path) * sides + 1
    last = (len(path) - 1) * sides
    for s in range(sides):
        faces.append([(s + 1) % sides, s, c0])
        uvs.append([(0, 0), (0, 0), (0, 0)])
        faces.append([last + s, last + (s + 1) % sides, c1])
        uvs.append([(length, 0), (length, 0), (length, 0)])
    attrs = {}
    for name, val in (attrs_along or {}).items():
        attrs[name] = [[val] * len(f) for f in faces]
    part.add(verts, faces, uvs, mat, attrs)
    return part


def blob_solid(radii, centre, rx, ry, rz, mat, seg=10, rings=6, noise=None, attrs=None):
    """A lumpy ellipsoid (a seed, a bean head, a droplet) as a UV sphere."""
    th = np.linspace(0, math.pi, rings + 1)
    ph = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    T, P = np.meshgrid(th, ph, indexing="ij")
    x, y, z = np.sin(T) * np.cos(P) * rx, np.sin(T) * np.sin(P) * ry, np.cos(T) * rz
    if noise is not None:
        k = 1 + 0.15 * noise.signed(x * 80 + centre[0] * 9, y * 80, z * 80)
        x, y, z = x * k, y * k, z * k
    pts = np.stack([x, y, z], axis=-1) + np.asarray(centre)
    verts = pts.reshape(-1, 3)
    part = Part((2 * math.pi * max(rx, ry), math.pi * rz))
    faces, uvs = [], []
    w, h = part.island
    for i in range(rings):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            faces.append([a, a + seg, b + seg, b])
            uvs.append([(j / seg * w, i / rings * h), (j / seg * w, (i + 1) / rings * h),
                        ((j + 1) / seg * w, (i + 1) / rings * h), ((j + 1) / seg * w, i / rings * h)])
    part.add(verts, faces, uvs, mat, {k: [[v] * 4 for _ in faces] for k, v in (attrs or {}).items()})
    return part


def join(parts, island=None):
    """Parts of one piece as one Part sharing an island laid side by side (each part keeps its own rect)."""
    out = Part(None)
    rects, x = [], 0.0
    for p in parts:
        rects.append((x, p.island))
        x += p.island[0] + UV_PAD * 2
    out.island = (x, max(p.island[1] for p in parts))
    names = sorted({k for p in parts for k in p.attr})
    for (x0, _), p in zip(rects, parts):
        uvs = [[(u + x0, v) for u, v in f] for f in p.uv]
        attrs = {k: p.attr.get(k, [[0.0] * len(f) for f in p.faces]) for k in names}
        base = len(out.v)
        out.v = np.concatenate([out.v, p.v])
        out.faces += [tuple(i + base for i in f) for f in p.faces]
        out.uv += uvs
        out.mat += p.mat
        for k in names:
            out.attr.setdefault(k, []).extend(attrs[k])
    for k in names:
        assert len(out.attr[k]) == len(out.faces)
    return out


# ---------------------------------------------------------------- dropping pieces into the dish

class HeightMap:
    """The pile's top so far over the bowl, starting at the bowl's inside."""

    def __init__(self, dish):
        self.dish = dish
        r = dish.wall
        self.n = int(2 * r / DROP_CELL) + 3
        self.o = -r - DROP_CELL
        c = self.o + (np.arange(self.n) + 0.5) * DROP_CELL
        rr = np.hypot(c[:, None], c[None, :])
        self.h = np.vectorize(dish.surface)(rr)

    def _ij(self, xy):
        ij = np.floor((xy - self.o) / DROP_CELL).astype(int)
        return np.clip(ij, 0, self.n - 1)

    def lift(self, part, sink):
        """How far the part must move up (or down) to rest on the map, `sink` into it, its few highest contacts let
        pass (pieces nest into one another as wilted food does)."""
        ij = self._ij(part.v[:, :2])
        under = self.h[ij[:, 0], ij[:, 1]]
        return float(np.percentile(under - part.v[:, 2], REST_PERCENTILE)) - sink

    def rest(self, part, sink):
        part.v[:, 2] += self.lift(part, sink)
        self.stamp(part)
        return part

    def stamp(self, part):
        ij = self._ij(part.v[:, :2])
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                ii, jj = np.clip(ij[:, 0] + di, 0, self.n - 1), np.clip(ij[:, 1] + dj, 0, self.n - 1)
                np.maximum.at(self.h, (ii, jj), part.v[:, 2])


def keep_inside(part, dish):
    """Pulls a piece toward the dish's middle until every point clears the wall."""
    r = np.linalg.norm(part.v[:, :2], axis=1)
    lim = np.array([dish.inside(z) for z in part.v[:, 2]])
    over = float(np.max(r - lim))
    if over > 0:
        c = part.v[:, :2].mean(axis=0)
        d = np.linalg.norm(c)
        if d > 1e-9:
            part.v[:, :2] -= c / d * (over + 1e-4)
    return part


# ---------------------------------------------------------------- sauce

def disc_points(radius, step, noise, wobble, centre=(0.0, 0.0), stretch=1.0, angle=0.0):
    n = max(int(2 * math.pi * radius / step), 12)
    ca, sa = math.cos(angle), math.sin(angle)
    out = []
    for k in range(n):
        t = 2 * math.pi * k / n
        r = radius * (1 + wobble * float(noise.signed(math.cos(t) * 1.6 + centre[0] * 7, math.sin(t) * 1.6, 2.2)))
        x, y = r * math.cos(t) * stretch, r * math.sin(t)
        out.append((centre[0] + x * ca - y * sa, centre[1] + x * sa + y * ca))
    return out


def film(outline, z_of, mat, island, step):
    """A sauce film: the outline filled (a fan of rings to its middle) at heights z_of(x, y, edge share), its top
    only (it lies on the dish), its uv planar in the bowl's plan (the island's frame: a shared rect from -wall)."""
    from mathutils.geometry import delaunay_2d_cdt

    loop = np.asarray(outline)
    lo, hi = loop.min(axis=0), loop.max(axis=0)
    gx, gy = np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step))
    grid = np.stack([gx.ravel(), gy.ravel()], axis=1)
    grid = grid[_field.inside(grid, outline)]
    if len(grid):
        d, _ = _field.distance(grid, outline)
        grid = grid[d > step * 0.5]
    pts = [tuple(p) for p in outline] + [tuple(p) for p in grid]
    co, _, tris, _, _, orig = delaunay_2d_cdt(pts, [], [list(range(len(outline)))], 0, 1e-7, True)
    co = np.array([(c.x, c.y) for c in co])
    d, _ = _field.distance(co, outline)
    edge = np.clip(d / max(step * 2, 1e-6), 0, 1)
    z = z_of(co[:, 0], co[:, 1], edge)
    verts = np.column_stack([co, z])
    part = Part(island)
    faces, uvs = [], []
    for t, o in zip(tris, orig):
        if 0 not in o:
            continue
        if _field.area(co[list(t)]) < 0:
            t = t[::-1]
        faces.append(list(t))
        uvs.append([(co[i, 0], co[i, 1]) for i in t])
    part.add(verts, faces, uvs, mat, {"edge": [[float(edge[i]) for i in f] for f in faces]})
    return part


# ---------------------------------------------------------------- the item

class Kind:
    """What a food kind builds: piece(rng, noise, scale) -> Part (local frame, resting on z=0), its materials by slot,
    and its counts' density over the Kit's (a sculpted pile has more, smaller-looking pieces than the parts)."""

    density = 1.0
    slots = ()

    def __init__(self, v, models):
        self.v, self.models = v, models


def build(ctx, kind, colours, seed, bowl_name, food_name):
    """Every mesh of one banchan item: the shared bowl in every stage, and per stage (the dump's p<k>, its value the
    portions left) the food mesh, named food_name + Food + stage. kind: a _banchan_kinds Kind; colours: {slot name:
    sRGB 0-255} (the food's, the sauce's, a stem's...)."""
    from . import _banchan_look

    v = values(ctx)
    models = v["Models"]
    src_stages = ctx.item["stages"]
    bowl_obj, inner = bowl(src_stages[0]["pieces"], bowl_name)
    out = [_banchan_look.dress_bowl(ctx, bowl_obj)]
    dish = Dish(models, inner)
    pile = models["Pile"]
    counts = pile["Counts"][kind.key]
    rng = np.random.default_rng(seed)
    noise = _field.Noise(seed)
    pool_top = dish.floor + pile["BaseH"] * POOL_SHARE
    hm = HeightMap(dish)
    ri = dish.ri
    stages = {s["name"]: int(s["value"]) for s in src_stages}
    portions = max(stages.values())

    def scatter(reach):
        a, rr = rng.uniform(0, 2 * math.pi), math.sqrt(rng.uniform()) * reach * ri
        return rr * math.cos(a), rr * math.sin(a)

    # the last bits by the smear, then the layer, then the mound (FoodDishes.pile's order)
    a = rng.uniform(0, 2 * math.pi)
    smear_at = np.array([pile["SmearAt"] * ri * math.cos(a), pile["SmearAt"] * ri * math.sin(a)])
    pieces = []
    for band, count, reach in ((3, counts["Little"], None), (2, counts["Layer"], pile["LayerReach"]),
                               (1, counts["Mound"], pile["MoundReach"])):
        for _ in range(int(round(count * kind.density))):
            p = kind.piece(rng, noise, BIT_SCALE if band == 3 else 1.0)
            p.transform(_rot(rng.uniform(0, 2 * math.pi)))
            p.v[:, 2] += dish.floor - float(p.v[:, 2].min())  # from the floor up, until it rests
            thick = float(np.ptp(p.v[:, 2]))
            sink = SINK * kind.sink * min(thick, kind.pc.get("H", thick))
            if band == 3:
                p.v[:, :2] += smear_at + rng.uniform(-0.5, 0.5, 2) * ri * pile["LittleSpread"]
                keep_inside(p, dish)
            else:
                # a piece settles where it lies lowest among a few tries (a heap slumps instead of towering), pulled
                # a little toward the middle so it stays a mound
                base = p.v.copy()
                best = None
                for _ in range(DROP_TRIES):
                    p.v = base.copy()
                    x, y = scatter(reach)
                    p.v[:, :2] += (x, y)
                    keep_inside(p, dish)
                    pull = getattr(kind, "mound_pull", MOUND_PULL) if band == 1 else MOUND_PULL
                    z = float(p.v[:, 2].max()) + hm.lift(p, sink) + pull * math.hypot(x, y)
                    if best is None or z < best[0]:
                        best = (z, p.v.copy())
                p.v = best[1]
            hm.rest(p, sink)
            keep_inside(p, dish)
            p.band = band
            p.top = float(p.v[:, 2].max())
            pieces.append(p)
    # the heap stands as high as the parts' full dish (the dump's first stage box): pressed down, or drawn up (at most
    # HEAP_STRETCH_MAX) where the dropped pile settled lower
    top_now = max(p.top for p in pieces)
    top_parts = src_stages[0]["box"]["max"][1]
    k = min((top_parts - dish.floor) / (top_now - dish.floor), HEAP_STRETCH_MAX)
    if abs(k - 1) > 1e-3:
        for p in pieces:
            if k > 1 and p.band == 3:
                continue  # the last bits stay lying in the smear
            ground = np.vectorize(dish.surface)(np.hypot(p.v[:, 0], p.v[:, 1]))
            p.v[:, 2] = ground + np.maximum(p.v[:, 2] - ground, 0) * k
            p.top = float(p.v[:, 2].max())
    # eaten from the top down, the highest piece first, so every portion lowers the pile
    eatable = sorted([p for p in pieces if p.band < 3], key=lambda p: -p.top)
    bits = [p for p in pieces if p.band == 3]

    # the sauce: a pool under the pile, lower as the dish empties; at none left a dragged smear and droplets
    pools = {}
    for left in range(portions, 0, -1):
        share = POOL_LEFT.get(round(left * 6 / portions), POOL_LEFT[1])
        level = dish.floor + max((pool_top - dish.floor) * share, FILM)
        reach = min(dish.inside(level) - WALL_GAP, pile["LayerReach"] * ri * (0.8 + 0.25 * share)) * (
            POOL_SPREAD + (1 - POOL_SPREAD) * share)
        outline = disc_points(reach, 0.012, noise, 0.04 * (1 - share))

        def z_of(x, y, edge, level=level):
            r = np.hypot(x, y)
            ground = np.vectorize(dish.surface)(r) + FILM * 0.5
            return np.maximum(level + 0.0012 * (1 - edge), ground)

        pools[left] = film(outline, z_of, kind.slot("Pool"), "pool", 0.03)
    sm_w = pile["SmearR"] * ri
    drag = math.atan2(smear_at[1], smear_at[0]) + math.pi / 2 + rng.uniform(-0.4, 0.4)
    s_out = disc_points(sm_w, 0.006, noise, 0.25, centre=tuple(smear_at), stretch=SMEAR_DRAG / 1.5, angle=drag)

    def smear_z(x, y, edge):
        return np.vectorize(dish.surface)(np.hypot(x, y)) + FILM * (0.4 + 0.8 * edge)

    smear = [film(s_out, smear_z, kind.slot("Smear"), "smear", 0.012)]
    for _ in range(DROPLETS):
        c = smear_at + rng.uniform(-1, 1, 2) * sm_w * 1.8
        r = rng.uniform(0.004, 0.012)
        smear.append(film(disc_points(r, 0.003, noise, 0.3, centre=tuple(c)), smear_z, kind.slot("Smear"), "smear", r))

    # the atlas: each piece's island once; the pool and the smear planar over the dish
    rects = [("piece%d" % i, p.island[0], p.island[1]) for i, p in enumerate(pieces)]
    planar = {}  # the sauce islands, each the plan box of every film laid in it
    for name, films in (("pool", list(pools.values())), ("smear", smear)):
        pts = np.concatenate([f.v[:, :2] for f in films])
        lo, hi = pts.min(axis=0), pts.max(axis=0)
        planar[name] = lo
        rects.append((name, hi[0] - lo[0], hi[1] - lo[1]))
    scale, at = _field.shelf_pack(rects, UV_PAD)
    index = {id(p): i for i, p in enumerate(pieces)}

    def uv_of(p):
        if p.island in planar:
            (u0, v0), (x0, y0) = at[p.island], planar[p.island]
            return [[(u0 + (u - x0) * scale, v0 + (v - y0) * scale) for u, v in f] for f in p.uv]
        u0, v0 = at["piece%d" % index[id(p)]]
        return [[(u0 + u * scale, v0 + v * scale) for u, v in f] for f in p.uv]

    looks = _banchan_look.Looks(kind, colours, drag, smear_at, seed)
    n_eat = len(eatable)
    kept = stage_keeps(kind, eatable, src_stages, portions)
    for stage, left in stages.items():
        keep = eatable[n_eat - kept[stage]:] + bits
        parts = keep + ([pools[left]] if left > 0 else smear)
        obj = _object(food_name + "Food" + stage.capitalize(), parts, uv_of, kind.slot_names())
        looks.dress(obj)
        # the sauce is glossier than the food: roughness is baked, not one swatch
        out.append(ctx.tag(obj, "solid", stages=[stage], maps=["color", "normal", "roughness"]))
    return out


def stage_keeps(kind, eatable, src_stages, portions):
    """{stage: how many of the eatable pieces (highest first) it keeps, the lowest ones}: its share of the portions
    left (the kind's `left_share` where it names one, else left / portions). A kind that fits its stages (`fit_tops`)
    also eats down until the pile stands no more than FIT_TOL over the parts' stage box, each stage keeping at least
    one piece fewer than the stage before it."""
    n = len(eatable)
    shares = getattr(kind, "left_share", {})
    out, before = {}, n
    for s in sorted(src_stages, key=lambda s: -int(s["value"])):
        left = int(s["value"])
        keep = int(round(n * shares[left] if left in shares else n * left / portions))
        if getattr(kind, "fit_tops", False) and 0 < left < portions:
            top = s["box"]["max"][1] + FIT_TOL
            while keep > 1 and eatable[n - keep].top > top:
                keep -= 1
            keep = max(min(keep, before - 1), 1)
        out[s["name"]] = keep
        before = keep
    return out


def _object(name, parts, uv_of, slot_names):
    verts, faces, uvs, mats, attrs = [], [], [], [], {}
    names = sorted({k for p in parts for k in p.attr})
    base = 0
    for p in parts:
        verts.append(p.v)
        faces += [[i + base for i in f] for f in p.faces]
        uvs += uv_of(p)
        mats += p.mat
        for k in names:
            attrs.setdefault(k, []).extend(p.attr.get(k, [[0.0] * len(f) for f in p.faces]))
        base += len(p.v)
    pos = np.concatenate(verts)
    mesh = bpy.data.meshes.new(name)
    mesh.vertices.add(len(pos))
    mesh.vertices.foreach_set("co", pos.ravel())
    sizes = [len(f) for f in faces]
    mesh.loops.add(sum(sizes))
    mesh.loops.foreach_set("vertex_index", [i for f in faces for i in f])
    mesh.polygons.add(len(faces))
    mesh.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(sizes)[:-1]]).astype(np.int32))
    mesh.polygons.foreach_set("loop_total", sizes)
    mesh.polygons.foreach_set("material_index", mats)
    uv = mesh.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.array([c for f in uvs for c in f], dtype=np.float64).ravel())
    for k in names:
        layer = mesh.attributes.new(k, "FLOAT", "CORNER")
        layer.data.foreach_set("value", [x for f in attrs[k] for x in f])
    mesh.update()
    mesh.validate()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def linear(rgb):
    return materials.linear_rgba(rgb)
