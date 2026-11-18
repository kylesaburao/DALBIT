"""Held and laid food as sheets and tubes with painted maps (the lettuce, the wrap, the mushroom slice, the bites off a
dish): pure numpy shapes, turned into Blender objects whose colour and relief come from images painted in numpy.

A sheet is a plan outline (Blender x, y) less any bites (table/_bite.py), triangulated with interior points, given a
mid-surface height and a thickness per point, and closed by a rim. Its faces carry a `paint` corner attribute: where
the face reads the painted images (the top in the left half, the bottom in the right half, each the plan's box), and
its UVMap starts as the same layout (the pipeline packs it into the item atlas; an own_maps mesh keeps it). The rim
along the outline reads the top's edge; the rim along a bite is a separate material slot, the food's inside.

    Noise(seed)                                   smooth 2D value noise, vectorised; .fbm(x, y, octaves)
    EdgeField(loop)                               distance to an outline, gridded: field(x, y) per pixel
    Sheet(outline, bites, spacing)               the plan domain: .co (n, 2), .tris, .edge_d (to the outline),
                                                  .bite_d (to the bites' edges), .boundary edges
    sheet_mesh(name, sheet, mid, thick, box)      -> Mesh (numpy): top, bottom and rim; mid(x, y), thick(x, y, d)
    tube_mesh(name, path, radius, sides, box)     -> Mesh along a path, ends capped; paint = (along, round)
    Mesh.transform(fn) / .matrix(m4)              moves its vertices (fn maps an (n, 3) array)
    to_object(mesh, materials)                    the Blender object (UVMap and paint from the layout)
    paint_material(name, fn, box, px, relief, roughness)  a material from painted images: fn(x, y, side) ->
                                                  (rgb 0..1 sRGB (h, w, 3), height 0..1 (h, w)) over plan points
    flat_material(name, rgb_a, rgb_b, scale, roughness, relief)  a noise-mottled material (the inside of a bite)
    srgb(rgb255)                                  a dump colour as 0..1 sRGB
"""
import math

import bpy
import numpy as np
from mathutils.geometry import delaunay_2d_cdt

from . import _bite

PAINT = "paint"  # the corner attribute the painted images are read through
UV_NAME = "UVMap"
CDT_EPS = 1e-7
TOP, BOTTOM = 0, 1
HALF = 0.5  # the top fills u 0..HALF of the image, the bottom HALF..1
UV_PAD = 0.01  # a gap round each half, so the bake's margin stays in it
NOISE_SIZE = 256
FIELD_RES = 320  # an EdgeField's grid side
SLOT_SKIN, SLOT_CUT = 0, 1  # a sheet's material slots: the painted skin and the bitten inside
ON_EDGE = 1e-6  # studs: a point this near a bite's edge lies on it


def srgb(rgb):
    return np.asarray(rgb, dtype=np.float64) / 255.0


class Noise:
    """Smooth value noise on a seeded 256 x 256 lattice (it repeats every 256 units)."""

    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        self.t = rng.random((NOISE_SIZE, NOISE_SIZE))
        self.off = rng.uniform(0, NOISE_SIZE, 2)

    def __call__(self, x, y):
        x = np.asarray(x, dtype=np.float64) + self.off[0]
        y = np.asarray(y, dtype=np.float64) + self.off[1]
        xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
        fx, fy = x - xi, y - yi
        sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        m = NOISE_SIZE - 1
        a = self.t[xi & m, yi & m]
        b = self.t[(xi + 1) & m, yi & m]
        c = self.t[xi & m, (yi + 1) & m]
        d = self.t[(xi + 1) & m, (yi + 1) & m]
        return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy

    def fbm(self, x, y, octaves=4, gain=0.5):
        total, amp, norm, f = 0.0, 1.0, 0.0, 1.0
        for o in range(octaves):
            total = total + amp * self(np.asarray(x) * f + 37.1 * o, np.asarray(y) * f + 11.3 * o)
            norm += amp
            amp *= gain
            f *= 2.03
        return total / norm

    def signed(self, x, y):
        return self(x, y) * 2 - 1


# ---------------------------------------------------------------- plan geometry

def seg_distance(points, a, b):
    """Distance from each point (n, 2) to the nearest of the segments a[i]..b[i] (m, 2)."""
    pts = np.asarray(points, dtype=np.float64)
    if len(a) == 0:
        return np.full(len(pts), np.inf)
    out = np.full(len(pts), np.inf)
    seg = b - a
    d2 = np.maximum(np.einsum("ij,ij->i", seg, seg), 1e-18)
    chunk = 256
    for s in range(0, len(a), chunk):
        aa, ss, dd = a[s:s + chunk], seg[s:s + chunk], d2[s:s + chunk]
        rel = pts[:, None, :] - aa[None, :, :]
        t = np.clip(np.einsum("nij,ij->ni", rel, ss) / dd[None, :], 0, 1)
        near = aa[None, :, :] + t[..., None] * ss[None, :, :]
        out = np.minimum(out, np.min(np.linalg.norm(pts[:, None, :] - near, axis=2), axis=1))
    return out


class EdgeField:
    """Distance to a closed outline, exact on a res x res grid over its box (plus a margin) and read bilinearly: what
    the paint asks per pixel, at the cost of a grid."""

    def __init__(self, loop, res=FIELD_RES, margin=0.01):
        a, b = loop_segments(loop)
        lo, hi = np.asarray(loop).min(axis=0) - margin, np.asarray(loop).max(axis=0) + margin
        self.lo, self.step = lo, (hi - lo) / (res - 1)
        gx, gy = np.meshgrid(np.linspace(lo[0], hi[0], res), np.linspace(lo[1], hi[1], res), indexing="ij")
        self.d = seg_distance(np.column_stack([gx.ravel(), gy.ravel()]), a, b).reshape(res, res)
        self.res = res

    def __call__(self, x, y):
        fx = np.clip((np.asarray(x) - self.lo[0]) / self.step[0], 0, self.res - 1.001)
        fy = np.clip((np.asarray(y) - self.lo[1]) / self.step[1], 0, self.res - 1.001)
        i, j = fx.astype(np.int64), fy.astype(np.int64)
        u, v = fx - i, fy - j
        d = self.d
        return ((d[i, j] * (1 - u) + d[i + 1, j] * u) * (1 - v) + (d[i, j + 1] * (1 - u) + d[i + 1, j + 1] * u) * v)


def loop_segments(loop):
    a = np.asarray(loop, dtype=np.float64)
    return a, np.roll(a, -1, axis=0)


def resample(loop, step):
    """A closed polyline resampled at even arc length about `step` apart."""
    a = np.asarray(loop, dtype=np.float64)
    closed = np.concatenate([a, a[:1]])
    seg = np.linalg.norm(np.diff(closed, axis=0), axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg)])
    n = max(int(round(cum[-1] / step)), 8)
    at = np.linspace(0, cum[-1], n, endpoint=False)
    return np.stack([np.interp(at, cum, closed[:, 0]), np.interp(at, cum, closed[:, 1])], axis=1)


class Sheet:
    """A plan domain: the outline less the bites, triangulated with interior points `spacing` apart."""

    def __init__(self, outline, bites=(), spacing=0.01, edge_step=None, seed=0, keep_outline=False):
        step = edge_step or spacing * 0.5
        out = np.asarray(outline, dtype=np.float64) if keep_outline else resample(outline, step)
        bites = [resample(b, min(step, _bite.TOOTH_SPACING / _bite.POINTS_PER_TOOTH * 1.5)) for b in bites]
        lo, hi = out.min(axis=0), out.max(axis=0)
        rnd = np.random.default_rng(seed)
        gx, gy = np.meshgrid(np.arange(lo[0], hi[0], spacing), np.arange(lo[1], hi[1], spacing * 0.866))
        gx = gx + (np.arange(gx.shape[0])[:, None] % 2) * spacing * 0.5
        grid = np.stack([gx.ravel(), gy.ravel()], axis=1) + rnd.uniform(-0.15, 0.15, (gx.size, 2)) * spacing
        keep = _bite.inside(grid, out)
        for b in bites:
            keep &= ~_bite.inside(grid, b)
        grid = grid[keep]
        oa, ob = loop_segments(out)
        segs = [loop_segments(b) for b in bites]
        near = seg_distance(grid, oa, ob)
        for a, b in segs:
            near = np.minimum(near, seg_distance(grid, a, b))
        grid = grid[near > spacing * 0.45]
        pts = [tuple(p) for p in out]
        faces = [list(range(len(out)))]
        for b in bites:
            faces.append(list(range(len(pts), len(pts) + len(b))))
            pts += [tuple(p) for p in b]
        pts += [tuple(p) for p in grid]
        co, _, tris, _, _, _ = delaunay_2d_cdt(pts, [], faces, 0, CDT_EPS, True)
        co = np.array([(v.x, v.y) for v in co])
        tris = [list(t) for t in tris]
        cent = np.array([co[t].mean(axis=0) for t in tris])
        keep_t = _bite.inside(cent, out)
        for b in bites:
            keep_t &= ~_bite.inside(cent, b)
        kept = []
        for t, ok in zip(tris, keep_t):
            if ok:
                tt = list(t)
                p = co[tt]
                area = (p[1, 0] - p[0, 0]) * (p[2, 1] - p[0, 1]) - (p[2, 0] - p[0, 0]) * (p[1, 1] - p[0, 1])
                if abs(area) < 1e-14:
                    continue
                kept.append(tt if area > 0 else tt[::-1])
        used = sorted({i for t in kept for i in t})
        remap = {o: n for n, o in enumerate(used)}
        self.co = co[used]
        self.tris = [[remap[i] for i in t] for t in kept]
        count = {}
        for t in self.tris:
            for k in range(3):
                e = (t[k], t[(k + 1) % 3])
                count[(min(e), max(e))] = count.get((min(e), max(e)), 0) + 1
        directed = []
        for t in self.tris:
            for k in range(3):
                a, b = t[k], t[(k + 1) % 3]
                if count[(min(a, b), max(a, b))] == 1:
                    directed.append((a, b))  # ccw triangles: the outside is on the edge's right
        self.boundary = directed
        self.outline = out
        self.bites = bites
        self.edge_d = seg_distance(self.co, oa, ob)
        self.bite_d = np.full(len(self.co), np.inf)
        for a, b in segs:
            self.bite_d = np.minimum(self.bite_d, seg_distance(self.co, a, b))
        self.lo, self.hi = lo, hi

    def on_bite(self, i):
        return self.bite_d[i] < ON_EDGE


# ---------------------------------------------------------------- meshes as numpy

class Mesh:
    """Vertices (n, 3) in Blender axes, faces (vertex index lists), per-corner paint (u, v) and a material slot per
    face."""

    def __init__(self, name):
        self.name = name
        self.v = np.zeros((0, 3))
        self.faces, self.paint, self.slot = [], [], []

    def add(self, verts, faces, paint, slot):
        base = len(self.v)
        self.v = np.concatenate([self.v, np.asarray(verts, dtype=np.float64).reshape(-1, 3)])
        for f, p in zip(faces, paint):
            self.faces.append([i + base for i in f])
            self.paint.append([tuple(q) for q in p])
            self.slot.append(slot)
        return self

    def extend(self, other):
        base = len(self.v)
        self.v = np.concatenate([self.v, other.v])
        self.faces += [[i + base for i in f] for f in other.faces]
        self.paint += other.paint
        self.slot += other.slot
        return self

    def transform(self, fn):
        self.v = np.asarray(fn(self.v), dtype=np.float64)
        return self

    def matrix(self, m):
        m = np.asarray(m, dtype=np.float64)
        self.v = self.v @ m[:3, :3].T + m[:3, 3]
        return self


def box_uv(box, side, x, y):
    """Plan point(s) to the painted image's (u, v): side TOP in the left half, BOTTOM in the right (mirrored in x, so
    the bottom reads the right way up from below)."""
    (x0, y0), (x1, y1) = box
    s = (np.asarray(x) - x0) / max(x1 - x0, 1e-9)
    t = (np.asarray(y) - y0) / max(y1 - y0, 1e-9)
    if side == BOTTOM:
        s = 1 - s
    u = UV_PAD + s * (HALF - 2 * UV_PAD) + (HALF if side == BOTTOM else 0.0)
    v = UV_PAD + t * (1 - 2 * UV_PAD)
    return np.stack([u, v], axis=-1)


def uv_box(box, side, u, v):
    """The inverse of box_uv over arrays of image (u, v): plan x, y."""
    (x0, y0), (x1, y1) = box
    s = (u - (HALF if side == BOTTOM else 0.0) - UV_PAD) / (HALF - 2 * UV_PAD)
    if side == BOTTOM:
        s = 1 - s
    t = (v - UV_PAD) / (1 - 2 * UV_PAD)
    return x0 + s * (x1 - x0), y0 + t * (y1 - y0)


def sheet_mesh(name, sh, mid, thick, box=None, bottom=None):
    """A closed sheet over the plan domain: top at mid + t/2, bottom at mid - t/2 (or bottom(x, y, d) when given), the
    rim joining them. mid(x, y) and thick(x, y, d) take arrays (d the distance to the outline). box: the plan box the
    paint layout maps (default the outline's)."""
    box = box or (tuple(sh.lo), tuple(sh.hi))
    x, y = sh.co[:, 0], sh.co[:, 1]
    zc = mid(x, y)
    t = thick(x, y, sh.edge_d)
    top = np.column_stack([x, y, zc + t / 2])
    bot = np.column_stack([x, y, bottom(x, y, sh.edge_d) if bottom is not None else zc - t / 2])
    n = len(sh.co)
    me = Mesh(name)
    uv_top = box_uv(box, TOP, x, y)
    uv_bot = box_uv(box, BOTTOM, x, y)
    me.add(top, sh.tris, [[uv_top[i] for i in tr] for tr in sh.tris], SLOT_SKIN)
    me.v = np.concatenate([me.v, bot])
    for tr in sh.tris:
        me.faces.append([n + i for i in tr[::-1]])
        me.paint.append([tuple(uv_bot[i]) for i in tr[::-1]])
        me.slot.append(SLOT_SKIN)
    for a, b in sh.boundary:
        me.faces.append([b, a, n + a, n + b])
        cut = sh.on_bite(a) and sh.on_bite(b)
        if cut:
            pa, pb = uv_top[a], uv_top[b]
            me.paint.append([tuple(pb), tuple(pa), tuple(pa), tuple(pb)])
            me.slot.append(SLOT_CUT)
        else:
            me.paint.append([tuple(uv_top[b]), tuple(uv_top[a]), tuple(uv_top[a]), tuple(uv_top[b])])
            me.slot.append(SLOT_SKIN)
    return me


def tube_mesh(name, path, radius, sides=8, box=((0.0, 0.0), (1.0, 1.0)), cap=True, side=TOP):
    """A tube along path (n, 3) with a radius per point; ends capped (a fan) when cap. Paint: (arc length along,
    circumference) mapped through box into the image half `side`."""
    path = np.asarray(path, dtype=np.float64)
    r = np.broadcast_to(np.asarray(radius, dtype=np.float64), (len(path),))
    tang = np.gradient(path, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-12)
    ref = np.array([0.0, 0.0, 1.0]) if abs(tang[0, 2]) < 0.9 else np.array([1.0, 0.0, 0.0])
    nrm = np.cross(tang[0], ref)
    nrm /= np.linalg.norm(nrm)
    rings = []
    ang = np.linspace(0, 2 * math.pi, sides + 1)
    for k in range(len(path)):
        nrm = nrm - tang[k] * np.dot(nrm, tang[k])
        nrm /= max(np.linalg.norm(nrm), 1e-12)
        up = np.cross(tang[k], nrm)
        rings.append(path[k] + r[k] * (np.cos(ang)[:, None] * nrm + np.sin(ang)[:, None] * up))
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    circ = 2 * math.pi * float(r.max())
    me = Mesh(name)
    verts = np.concatenate(rings)
    m = sides + 1
    faces, paints = [], []
    for k in range(len(path) - 1):
        for s in range(sides):
            a, b = k * m + s, k * m + s + 1
            faces.append([a, a + m, b + m, b])
            q = [(along[k], s / sides * circ), (along[k + 1], s / sides * circ),
                 (along[k + 1], (s + 1) / sides * circ), (along[k], (s + 1) / sides * circ)]
            paints.append([tuple(box_uv(box, side, *p)) for p in q])
    me.add(verts, faces, paints, SLOT_SKIN)
    if cap:
        ends = np.array([path[0], path[-1]])
        base = len(me.v)
        me.v = np.concatenate([me.v, ends])
        last = (len(path) - 1) * m
        for s in range(sides):
            me.faces.append([s + 1, s, base])
            me.paint.append([tuple(box_uv(box, side, 0.0, 0.0))] * 3)
            me.slot.append(SLOT_CUT)
            me.faces.append([last + s, last + s + 1, base + 1])
            me.paint.append([tuple(box_uv(box, side, along[-1], 0.0))] * 3)
            me.slot.append(SLOT_CUT)
    return me


def ellipsoid_mesh(name, centre, radii, seg=12, rings=8, box=((0.0, 0.0), (1.0, 1.0)), side=TOP, bump=None):
    """A UV-sphere ellipsoid (a bean head, a seed); bump(theta, phi) scales the radius. Paint (phi, theta) through
    box."""
    th = np.linspace(0, math.pi, rings + 1)
    ph = np.linspace(0, 2 * math.pi, seg + 1)
    T, P = np.meshgrid(th, ph, indexing="ij")
    k = bump(T, P) if bump is not None else 1.0
    pts = np.stack([np.sin(T) * np.cos(P) * radii[0] * k, np.sin(T) * np.sin(P) * radii[1] * k,
                    np.cos(T) * radii[2] * k], axis=-1) + np.asarray(centre)
    me = Mesh(name)
    faces, paints = [], []
    m = seg + 1
    for i in range(rings):
        for j in range(seg):
            a, b = i * m + j, i * m + j + 1
            if i == 0:
                faces.append([a, a + m, b + m])
                q = [(P[i, j], T[i, j]), (P[i + 1, j], T[i + 1, j]), (P[i + 1, j + 1], T[i + 1, j + 1])]
            elif i == rings - 1:
                faces.append([a, a + m, b])
                q = [(P[i, j], T[i, j]), (P[i + 1, j], T[i + 1, j]), (P[i, j + 1], T[i, j + 1])]
            else:
                faces.append([a, a + m, b + m, b])
                q = [(P[i, j], T[i, j]), (P[i + 1, j], T[i + 1, j]), (P[i + 1, j + 1], T[i + 1, j + 1]),
                     (P[i, j + 1], T[i, j + 1])]
            paints.append([tuple(box_uv(box, side, *p)) for p in q])
    me.add(pts.reshape(-1, 3), faces, paints, SLOT_SKIN)
    return me


def weld(me, eps=1e-7):
    """Merges coincident vertices (a tube's seam, a sphere's poles), keeping each face's paint."""
    key = np.round(me.v / eps).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    me.v = me.v[first]
    faces, paint, slot = [], [], []
    for f, p, s in zip(me.faces, me.paint, me.slot):
        g = [int(inv[i]) for i in f]
        keep = [k for k in range(len(g)) if g[k] != g[k - 1]]
        if len(keep) < 3:
            continue
        faces.append([g[k] for k in keep])
        paint.append([p[k] for k in keep])
        slot.append(s)
    me.faces, me.paint, me.slot = faces, paint, slot
    return me


def to_object(me, materials, smooth=True, recalc=False):
    """The Blender object of a Mesh: its UVMap and paint attribute both the painted layout; one material per slot.
    recalc: turn every face outward (a closed mesh assembled from parts)."""
    mesh = bpy.data.meshes.new(me.name)
    mesh.vertices.add(len(me.v))
    mesh.vertices.foreach_set("co", me.v.ravel())
    sizes = [len(f) for f in me.faces]
    mesh.loops.add(sum(sizes))
    mesh.loops.foreach_set("vertex_index", [i for f in me.faces for i in f])
    mesh.polygons.add(len(me.faces))
    mesh.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(sizes)[:-1]]).astype(np.int32))
    mesh.polygons.foreach_set("loop_total", sizes)
    used = sorted(set(me.slot))
    remap = {s: i for i, s in enumerate(used)}
    mesh.polygons.foreach_set("material_index", [remap[s] for s in me.slot])
    flat = np.array([c for p in me.paint for c in p], dtype=np.float64)
    uv = mesh.uv_layers.new(name=UV_NAME)
    uv.data.foreach_set("uv", flat.ravel())
    attr = mesh.attributes.new(PAINT, "FLOAT_VECTOR", "CORNER")
    attr.data.foreach_set("vector", np.column_stack([flat, np.zeros(len(flat))]).ravel())
    mesh.update()
    mesh.validate()
    if recalc:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    obj = bpy.data.objects.new(me.name, mesh)
    bpy.context.collection.objects.link(obj)
    for s in used:
        obj.data.materials.append(materials[s])
    return obj


# ---------------------------------------------------------------- painted materials

def _image(name, arr, colour):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True, float_buffer=not colour)
    img.colorspace_settings.name = "sRGB" if colour else "Non-Color"
    px = np.ones((h, w, 4), dtype=np.float32)
    if arr.ndim == 2:
        px[..., 0] = px[..., 1] = px[..., 2] = arr
    else:
        px[..., :arr.shape[2]] = arr
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def paint_images(fn, box, px):
    """Calls fn(x, y, side) over the image's pixels (plan points) for each half (box: one plan box, or {side: box});
    returns (rgba (px, px, 4), height
    (px, px)). fn returns (rgb (n, 3), height (n,)) or (rgb, height, alpha)."""
    v, u = np.meshgrid((np.arange(px) + 0.5) / px, (np.arange(px) + 0.5) / px, indexing="ij")
    rgba = np.ones((px, px, 4))
    height = np.zeros((px, px))
    boxes = box if isinstance(box, dict) else {TOP: box, BOTTOM: box}
    for side, mask in ((TOP, u < HALF), (BOTTOM, u >= HALF)):
        x, y = uv_box(boxes[side], side, u[mask], v[mask])
        out = fn(x, y, side)
        rgba[mask, :3] = np.clip(out[0], 0, 1)
        height[mask] = np.clip(out[1], 0, 1)
        if len(out) > 2:
            rgba[mask, 3] = np.clip(out[2], 0, 1)
    return rgba, height


def _principled(mat):
    return mat.node_tree.nodes["Principled BSDF"]


def _base(name, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = _principled(mat)
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Roughness"].default_value = roughness
    return mat


def paint_material(name, fn, box, px, relief, roughness, alpha=False):
    """A material reading painted colour and height images through the `paint` attribute: colour into Base Color,
    height through a Bump of `relief` studs into Normal (the pipeline bakes both)."""
    rgba, height = paint_images(fn, box, px)
    mat = _base(name, roughness)
    nt, b = mat.node_tree, _principled(mat)
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = PAINT
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = _image(name + "Paint", rgba.astype(np.float32), True)
    tex.interpolation = "Cubic"
    nt.links.new(at.outputs["Vector"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    if alpha:
        nt.links.new(tex.outputs["Alpha"], b.inputs["Alpha"])
        mat.surface_render_method = "BLENDED"
    if relief > 0:
        ht = nt.nodes.new("ShaderNodeTexImage")
        ht.image = _image(name + "Height", height.astype(np.float32), False)
        ht.interpolation = "Cubic"
        nt.links.new(at.outputs["Vector"], ht.inputs["Vector"])
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 1.0
        bump.inputs["Distance"].default_value = relief
        nt.links.new(ht.outputs["Color"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return mat


def flat_material(name, rgb_a, rgb_b, scale, roughness, relief=0.0):
    """Object-space noise mixing two dump-scale colours (0-255 sRGB): the torn inside of a bite, a cut face."""
    from lib import materials as libmat

    mat = _base(name, roughness)
    nt, b = mat.node_tree, _principled(mat)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[0].color = libmat.linear_rgba(rgb_a)
    ramp.color_ramp.elements[1].color = libmat.linear_rgba(rgb_b)
    nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    if relief > 0:
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Distance"].default_value = relief
        nt.links.new(n.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return mat


# ---------------------------------------------------------------- painting helpers (over arrays of plan points)

def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def smooth01(e0, e1, x):
    t = np.clip((np.asarray(x) - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def stage_matrix(cf, frames_mod):
    """A dumped cf as a numpy 4x4 placing Roblox-local points in the Blender world (frames.world_matrix)."""
    return np.array(frames_mod.world_matrix(cf, 1.0))


def blender_of_roblox(v):
    """Roblox (x, y, z) arrays as Blender (x, -z, y)."""
    v = np.asarray(v, dtype=np.float64)
    return np.column_stack([v[:, 0], -v[:, 2], v[:, 1]])


def bitten_stages(ctx):
    """The stages that have pieces (b0 has none: the item is gone), with the share gone at each: [(stage, share)]."""
    out = []
    for s in ctx.item["stages"]:
        if not s["pieces"]:
            continue
        d = s["driver"]
        out.append((s["name"], _bite.left_of(d["BitesLeft"], d["BitesTotal"])))
    return out
