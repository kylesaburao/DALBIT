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

STAGE_PREFIX = "p"  # a stage's id: STAGE_PREFIX + portions left (the dump's p6 .. p0)
DROP_CELL = 0.004  # studs, the height map's cell
SINK = 0.25  # a piece settles this share of its thickness into what it lands on
WALL_GAP = 0.006  # studs a piece keeps off the bowl's inside
POOL_SHARE = 0.45  # the sauce pool's depth as a share of Pile.BaseH (pieces rest on the floor, half in it)
POOL_LEFT = {6: 1.0, 5: 1.0, 4: 0.85, 3: 0.7, 2: 0.5, 1: 0.32}  # the pool's depth share by portions left (a 6 dish)
FILM = 0.0025  # studs, the thinnest sauce film
BIT_SCALE = 0.55  # the last bits are torn pieces this much of a piece's size
SMEAR_DRAG = 2.2  # the smear's length over its width: dragged by the chopsticks
DROPLETS = 5
UV_PAD = 0.01


def stage_id(left):
    return "%s%d" % (STAGE_PREFIX, left)


def values(ctx):
    v = getattr(ctx, "values", None)
    return v if v is not None else ctx.specs["values"]


def kit_tone(rgb, step):
    """Kit.tone: each channel moved `step` (0-255 units), clamped."""
    return [min(max(c + step, 0), 255) for c in rgb]


# ---------------------------------------------------------------- the dish

class Dish:
    """The banchan bowl's inside, from Kit.Food.Models.Banchan as FoodDishes.bowl builds it: the floor's top and the
    inner radius the pile keeps within (FoodDishes.pile's ri = R - WallT)."""

    def __init__(self, models):
        b = models["Banchan"]
        self.b = b
        self.floor = b["FootH"] + b["FloorT"]
        self.ri = b["R"] - b["WallT"]
        self.wall = b["R"] - b["WallT"] / 2  # the wall's inner face
        self.rim = b["H"]

    def inside(self, z):
        """The radius a piece may reach at height z: the wall's inner face less a gap; above the rim, the rim's."""
        return self.wall - WALL_GAP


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
    def __init__(self, dish, base):
        self.dish = dish
        r = dish.wall
        self.n = int(2 * r / DROP_CELL) + 3
        self.o = -r - DROP_CELL
        self.h = np.full((self.n, self.n), base)

    def _ij(self, xy):
        ij = np.floor((xy - self.o) / DROP_CELL).astype(int)
        return np.clip(ij, 0, self.n - 1)

    def rest(self, part, sink):
        """Moves the part down (or up) so its lowest points rest on the map, `sink` into it; then stamps it."""
        ij = self._ij(part.v[:, :2])
        under = self.h[ij[:, 0], ij[:, 1]]
        dz = float(np.max(under - part.v[:, 2])) - sink
        part.v[:, 2] += dz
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


def build(ctx, prefix, kind, food_rgb, liner_rgb, portions, seed):
    """The stage meshes of one banchan item. kind: a Kind; food_rgb / liner_rgb: sRGB 0-255; portions: the dish's
    Portions.Dish count."""
    from . import _banchan_look

    v = values(ctx)
    models = v["Models"]
    dish = Dish(models)
    pile = models["Pile"]
    counts = pile["Counts"][kind.key]
    rng = np.random.default_rng(seed)
    noise = _field.Noise(seed)
    pool_z = dish.floor + pile["BaseH"] * POOL_SHARE
    hm = HeightMap(dish, dish.floor)
    ri = dish.ri

    def scatter(reach):
        a, rr = rng.uniform(0, 2 * math.pi), math.sqrt(rng.uniform()) * reach * ri
        return rr * math.cos(a), rr * math.sin(a)

    # the last bits by the smear, then the layer, then the mound (FoodDishes.pile's order of building)
    a = rng.uniform(0, 2 * math.pi)
    smear_at = np.array([pile["SmearAt"] * ri * math.cos(a), pile["SmearAt"] * ri * math.sin(a)])
    pieces = []
    for band, count, reach in ((3, counts["Little"], None), (2, counts["Layer"], pile["LayerReach"]),
                               (1, counts["Mound"], pile["MoundReach"])):
        for _ in range(int(round(count * kind.density))):
            p = kind.piece(rng, noise, BIT_SCALE if band == 3 else 1.0)
            p.transform(_rot(rng.uniform(0, 2 * math.pi)))
            if band == 3:
                off = (rng.uniform(-0.5, 0.5, 2) * ri * pile["LittleSpread"])
                x, y = smear_at + off
            else:
                x, y = scatter(reach)
            p.v[:, :2] += (x, y)
            keep_inside(p, dish)
            hm.rest(p, SINK * kind.sink)
            p.band = band
            p.top = float(p.v[:, 2].max())
            pieces.append(p)
    # eating order: the mound, then the layer, each from its top; the last bits stay to p0
    eatable = sorted([p for p in pieces if p.band < 3], key=lambda p: (p.band, -p.top))
    bits = [p for p in pieces if p.band == 3]

    # sauce: the pool under the pile and the p0 smear with its droplets
    pool_island, smear_island = "pool", "smear"
    wall = dish.wall
    pools = {}
    for left in range(portions, 0, -1):
        share = POOL_LEFT.get(round(left * 6 / portions), POOL_LEFT[1])
        depth = max((pool_z - dish.floor) * share, FILM)
        reach = (dish.inside(dish.floor) - 0.004) * (0.75 + 0.25 * share)
        outline = disc_points(reach, 0.012, noise, 0.06 * (1 - share), stretch=1.0)

        def z_of(x, y, edge, depth=depth):
            return dish.floor + FILM + (depth - FILM) * (0.6 + 0.4 * edge) + 0.0015 * noise.signed(x * 20, y * 20)

        pools[left] = film(outline, z_of, kind.slot("Pool"), pool_island, 0.03)
    sm_w = pile["SmearR"] * ri
    drag = math.atan2(smear_at[1], smear_at[0]) + math.pi / 2 + rng.uniform(-0.4, 0.4)
    s_out = disc_points(sm_w, 0.006, noise, 0.25, centre=tuple(smear_at), stretch=SMEAR_DRAG / 1.5, angle=drag)

    def smear_z(x, y, edge):
        return dish.floor + FILM * (0.5 + 0.8 * edge)

    smear = [film(s_out, smear_z, kind.slot("Smear"), smear_island, 0.012)]
    for _ in range(DROPLETS):
        c = smear_at + rng.uniform(-1, 1, 2) * sm_w * 1.8
        r = rng.uniform(0.004, 0.012)
        smear.append(film(disc_points(r, 0.003, noise, 0.3, centre=tuple(c)), smear_z, kind.slot("Smear"),
                          smear_island, r))

    # the atlas: every piece's island once, the pool and smear islands planar over the dish
    rects = [("piece%d" % i, p.island[0], p.island[1]) for i, p in enumerate(pieces)]
    rects += [(pool_island, 2 * wall, 2 * wall), (smear_island, 2 * wall, 2 * wall)]
    scale, at = _field.shelf_pack(rects, UV_PAD)

    def uv_of(p, i):
        if p.island == pool_island or p.island == smear_island:
            u0, v0 = at[p.island]
            return [[(u0 + (u + wall) * scale, v0 + (v + wall) * scale) for u, v in f] for f in p.uv]
        u0, v0 = at["piece%d" % i]
        return [[(u0 + u * scale, v0 + v * scale) for u, v in f] for f in p.uv]

    looks = _banchan_look.Looks(kind, models, food_rgb, liner_rgb, seed)
    index = {id(p): i for i, p in enumerate(pieces)}
    out = []
    n_eat = len(eatable)
    for left in range(portions, -1, -1):
        keep = eatable[n_eat - int(round(n_eat * left / portions)):] + bits
        parts = keep + ([pools[left]] if left > 0 else smear)
        obj = _object(prefix + "P%d" % left, parts, lambda p: uv_of(p, index.get(id(p))), kind.slot_names())
        looks.dress(obj)
        ctx.tag(obj, "solid", stages=(stage_id(left),), maps=["color", "normal"])
        out.append(obj)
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
    obj["slot_names"] = list(slot_names)
    return obj


def linear(rgb):
    return materials.linear_rgba(rgb)
