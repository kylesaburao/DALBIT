"""Shared modelling helpers for the HEAD slot's hats and headset (batch 4). Everything is modelled in item units in
the item frame (Roblox axes: x right, y up, front at -Z) and turned into a Blender object in studs by `to_object`.
Not an item: build.py never loads it by id."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry

V = mathutils.Vector
WELD = 1e-7  # item units: vertices closer than this are one
FIXED_LAYER = "fixed"  # a face-int layer: 1 on faces wound by MB.face(normal=...), which to_object leaves as they are


class MB:
    """A mesh builder: vertices and faces in item units, each face with a material slot index."""

    def __init__(self):
        self.bm = bmesh.new()
        self.fixed = self.bm.faces.layers.int.new(FIXED_LAYER)

    def vert(self, p):
        return self.bm.verts.new(tuple(p))

    def face(self, vs, mat=0, normal=None):
        """A face through vs. With `normal` (a direction) the face is wound to face it and kept out of to_object's
        normal recalculation: an open sheet with no side walls (a lattice strand) has no inside to recalculate from."""
        out = []
        for v in vs:
            if not out or out[-1] is not v:
                out.append(v)
        if len(out) > 1 and out[0] is out[-1]:
            out.pop()
        if len(set(out)) < 3:
            return None
        try:
            f = self.bm.faces.new(out)
        except ValueError:  # the same face twice
            return None
        f.material_index = mat
        f.smooth = True
        if normal is not None:
            f.normal_update()
            if f.normal.dot(V(normal)) < 0:
                f.normal_flip()
            f[self.fixed] = 1
        return f

    def grid(self, rows, wrap_cols=False, wrap_rows=False, mat=0):
        """Quads between consecutive rows of vertices (rows: list of vertex lists)."""
        nr = len(rows)
        for i in range(nr if wrap_rows else nr - 1):
            a, b = rows[i], rows[(i + 1) % nr]
            m = len(a)
            for j in range(m if wrap_cols else m - 1):
                k = (j + 1) % m
                self.face([a[j], b[j], b[k], a[k]], mat)

    def points(self, rows):
        return [[self.vert(p) for p in row] for row in rows]


def chaikin(pts, passes, closed=False):
    """Corner-cutting smoothing of a polyline of (x, y) tuples; an open line keeps its two ends."""
    for _ in range(passes):
        out = []
        n = len(pts)
        if not closed:
            out.append(pts[0])
        for i in range(n if closed else n - 1):
            a, b = pts[i], pts[(i + 1) % n]
            out.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
            out.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
        if not closed:
            out.append(pts[-1])
        pts = out
    return pts


def revolve(mb, profile, thetas, origin=(0, 0, 0), axis=(0, 1, 0), e1=(1, 0, 0), mat=0, mod=None, closed=False):
    """Spins a profile of (radius, height) points about the line through `origin` along `axis`. thetas: the angles
    (radians) of the rings, measured from e1 toward axis x e1. mod(k, r, h, theta) -> (r, h) reshapes point k of a ring.
    A point on the axis is one shared vertex. The profile is open (start and end on the axis) or, with closed=True,
    a loop that joins its last point back to its first."""
    o, a = V(origin), V(axis).normalized()
    u = V(e1)
    u = (u - a * u.dot(a)).normalized()
    w = a.cross(u)
    rows = []
    for k, (r, h) in enumerate(profile):
        if r <= 1e-9:
            rows.append([mb.vert(o + a * h)] * len(thetas))
            continue
        ring = []
        for th in thetas:
            rr, hh = (r, h) if mod is None else mod(k, r, h, th)
            ring.append(mb.vert(o + a * hh + (u * math.cos(th) + w * math.sin(th)) * rr))
        rows.append(ring)
    mb.grid(rows, wrap_cols=True, wrap_rows=closed, mat=mat)
    return rows


def even_thetas(n, start=0.0):
    return [start + 2 * math.pi * i / n for i in range(n)]


def rounded_rect(w, h, corner_fraction=0.35, per_corner=3):
    """A rounded-rectangle section, (u across, v up), width w, height h."""
    r = min(w, h) * corner_fraction
    pts = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(per_corner + 1):
            a = math.radians(a0 + 90 * k / per_corner)
            pts.append((cx * (w / 2 - r) + r * math.cos(a), cy * (h / 2 - r) + r * math.sin(a)))
    return pts


def circle_section(r, n=8):
    return [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def sweep(mb, path, ups, section, mat=0, closed=False, caps=True, scales=None):
    """A section swept along a path (item units). ups: the up direction at each point (a single vector is repeated).
    scales: a per-point factor on the section (a rounded end shrinks to a small one before the cap)."""
    path = [V(p) for p in path]
    n = len(path)
    if isinstance(ups, mathutils.Vector) or (len(ups) == 3 and not hasattr(ups[0], "__len__")):
        ups = [V(ups)] * n
    rings = []
    for i, p in enumerate(path):
        t = (path[(i + 1) % n] - path[(i - 1) % n]) if closed else (path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
        t.normalize()
        up = V(ups[i])
        up = (up - t * up.dot(t)).normalized()
        side = t.cross(up)
        s = 1.0 if scales is None else scales[i]
        rings.append([mb.vert(p + side * (u * s) + up * (v * s)) for u, v in section])
    mb.grid(rings, wrap_cols=True, wrap_rows=closed, mat=mat)
    if caps and not closed:
        mb.face(list(reversed(rings[0])), mat)
        mb.face(list(rings[-1]), mat)
    return rings


def end_scales(n, taper, steps):
    """Per-point scales for n path points: 1, except the first and last `steps` points, which shrink along a quarter
    circle to a small value at each end (a rounded tip). `taper` is unused."""
    out = [1.0] * n
    for s in range(steps):
        k = math.cos(math.pi / 2 * (steps - s) / (steps + 0.5))
        out[s] = min(out[s], k)
        out[n - 1 - s] = min(out[n - 1 - s], k)
    return out


def thick_sheet(mb, top, bot, round_push, mat=0):
    """A closed slab between two grids of points (top[i][j], bot[i][j], item units). The perimeter is closed with a
    rounded edge pushed out by round_push. Returns the (top, bottom, middle) vertex grids' perimeter for reuse."""
    n, m = len(top), len(top[0])
    T, B = mb.points(top), mb.points(bot)
    mb.grid(T, mat=mat)
    mb.grid(B, mat=mat)
    per = ([(0, j) for j in range(m)] + [(i, m - 1) for i in range(1, n)]
           + [(n - 1, j) for j in range(m - 2, -1, -1)] + [(i, 0) for i in range(n - 2, 0, -1)])
    mids = []
    for i, j in per:
        nb = [(i + di, j + dj) for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= i + di < n and 0 <= j + dj < m]
        mean = V((0, 0, 0))
        for a, b in nb:
            mean += (V(top[a][b]) + V(bot[a][b])) / 2
        mean /= len(nb)
        mid = (V(top[i][j]) + V(bot[i][j])) / 2
        out = mid - mean
        out.y = 0.0
        out = out.normalized() if out.length > 1e-9 else V((0, 0, 0))
        mids.append(mb.vert(mid + out * round_push))
    for k in range(len(per)):
        k2 = (k + 1) % len(per)
        (i, j), (i2, j2) = per[k], per[k2]
        mb.face([T[i][j], T[i2][j2], mids[k2], mids[k]], mat)
        mb.face([mids[k], mids[k2], B[i2][j2], B[i][j]], mat)
    return T, B


def to_object(ctx, name, mb, mats, weighted=True):
    """Welds, orients, scales to studs and turns the builder's mesh into a Blender object with the given materials."""
    bm = mb.bm
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD)
    fixed = bm.faces.layers.int.get(FIXED_LAYER)
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if fixed is None or not f[fixed]])
    m = frames.P4 @ mathutils.Matrix.Scale(ctx.unit, 4)
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for mt in mats:
        obj.data.materials.append(mt)
    geometry.smooth(obj, weighted=weighted)
    return obj


def render_lights(prefix, lights, colour=(0.8, 0.88, 1.0)):
    """Render-only lights (strength, elevation deg, azimuth deg): never returned, so never exported."""
    for i, (strength, elev, az) in enumerate(lights):
        data = bpy.data.lights.new("%s%d" % (prefix, i), "SUN")
        data.energy = strength
        data.angle = math.radians(30)
        data.color = colour
        light = bpy.data.objects.new("%s%d" % (prefix, i), data)
        bpy.context.collection.objects.link(light)
        light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))


def pieces_by_name(ctx):
    out = {}
    for p in ctx.worn_pieces():
        out.setdefault(p["name"], []).append(p)
    return out


def smoothstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def sheet(mb, rows, normals, lo, hi, mat=0, wrap=False):
    """A two-layer open sheet: rows[i][j] are centre points (item units) across i and along j, normals[i][j] the
    surface normal there. The top layer sits `hi` along the normal and faces it, the bottom `lo` and faces away: no
    side walls, so a thin strand costs four triangles per cell and the gaps between strands stay open. wrap closes
    the strip along j (a ring)."""
    top = [[mb.vert(V(p) + V(n) * hi) for p, n in zip(r, nr)] for r, nr in zip(rows, normals)]
    bot = [[mb.vert(V(p) + V(n) * lo) for p, n in zip(r, nr)] for r, nr in zip(rows, normals)]
    m = len(rows[0])
    for i in range(len(rows) - 1):
        for j in range(m if wrap else m - 1):
            k = (j + 1) % m
            n = (V(normals[i][j]) + V(normals[i + 1][k])).normalized()
            mb.face([top[i][j], top[i + 1][j], top[i + 1][k], top[i][k]], mat, normal=n)
            mb.face([bot[i][j], bot[i][k], bot[i + 1][k], bot[i + 1][j]], mat, normal=-n)
    return top, bot


def project_uvs(obj, up_cut=0.7, top_box=(0.01, 0.01, 0.6), side_box=(0.62, 0.01, 0.37, 0.98), span=None):
    """Projected UVs for a hat that is mostly a surface of revolution about Blender Z (studs): faces that face up or
    down take a top-down projection into top_box (u0, v0, side); the rest a cylindrical one (angle across, height up)
    into side_box (u0, v0, width, height). span: the (x half-width, z lo, z hi) the projections cover, default the
    object's own box. Overlapping layers (a strand's top and bottom) share texels: their colour comes from the same
    object-space texture, so they agree."""
    me = obj.data
    xs = [v.co for v in me.vertices]
    half = span[0] if span else max(max(abs(c.x), abs(c.y)) for c in xs)
    zlo = span[1] if span else min(c.z for c in xs)
    zhi = span[2] if span else max(c.z for c in xs)
    uv = me.uv_layers.new(name="UVMap")
    tu, tv, ts = top_box
    su, sv, sw, sh = side_box
    for poly in me.polygons:
        loops = list(poly.loop_indices)
        if abs(poly.normal.z) >= up_cut:
            for li in loops:
                c = me.vertices[me.loops[li].vertex_index].co
                uv.data[li].uv = (tu + ts * (c.x / half + 1) / 2, tv + ts * (c.y / half + 1) / 2)
            continue
        angs = [math.atan2(me.vertices[me.loops[li].vertex_index].co.y, me.vertices[me.loops[li].vertex_index].co.x)
                for li in loops]
        if max(angs) - min(angs) > math.pi:  # a face across the seam: unwrap it to one side
            angs = [a + 2 * math.pi if a < 0 else a for a in angs]
        for li, a in zip(loops, angs):
            c = me.vertices[me.loops[li].vertex_index].co
            u = (a + math.pi) / (2 * math.pi)
            uv.data[li].uv = (su + sw * min(u, 1.04) / 1.04, sv + sh * (c.z - zlo) / max(zhi - zlo, 1e-6))
    return uv


def _bsdf_link(mat, name):
    b = mat.node_tree.nodes["Principled BSDF"]
    return b.inputs[name]


def _obj_coords(mat, scale):
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale if hasattr(scale, "__len__") else (scale,) * 3
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def vary_value(mat, scale, amount, detail=4.0, sat=0.0, stretch=(1.0, 1.0, 1.0)):
    """In-hue colour variation: object-space noise scales the base colour's value by 1 +- amount (and its saturation by
    1 +- sat), never its hue. Stacks: each call varies whatever already feeds Base Color."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    sock = _bsdf_link(mat, "Base Color")
    n = nodes.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = detail
    links.new(_obj_coords(mat, tuple(scale * s for s in stretch)), n.inputs["Vector"])
    hsv = nodes.new("ShaderNodeHueSaturation")
    if sock.is_linked:
        links.new(sock.links[0].from_socket, hsv.inputs["Color"])
    else:
        hsv.inputs["Color"].default_value = sock.default_value
    for name, amt in (("Value", amount), ("Saturation", sat)):
        mr = nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = 0.3, 0.7
        mr.inputs["To Min"].default_value, mr.inputs["To Max"].default_value = 1 - amt, 1 + amt
        links.new(n.outputs["Fac"], mr.inputs["Value"])
        links.new(mr.outputs["Result"], hsv.inputs[name])
    links.new(hsv.outputs["Color"], sock)
    return n


def bands(mat, scale, direction="DIAGONAL", distortion=0.0, detail=2.0):
    """An object-space wave-band texture (0..1): weave ribs, twill lines, brushing. Returns its Fac socket."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    w = nodes.new("ShaderNodeTexWave")
    w.wave_type = "BANDS"
    w.bands_direction = direction
    w.inputs["Scale"].default_value = 1.0
    w.inputs["Distortion"].default_value = distortion
    w.inputs["Detail"].default_value = detail
    links.new(_obj_coords(mat, scale), w.inputs["Vector"])
    return w.outputs["Fac"]


def bump(mat, height, strength, distance):
    """Feeds a height socket into the material's normal through a Bump node (stacking on any bump already there)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    b = mat.node_tree.nodes["Principled BSDF"]
    bn = nodes.new("ShaderNodeBump")
    bn.inputs["Strength"].default_value = strength
    bn.inputs["Distance"].default_value = distance
    links.new(height, bn.inputs["Height"])
    if b.inputs["Normal"].is_linked:
        links.new(b.inputs["Normal"].links[0].from_socket, bn.inputs["Normal"])
    links.new(bn.outputs["Normal"], b.inputs["Normal"])
    return bn


def shade_by(mat, fac, amount):
    """Darkens the base colour's value by up to `amount` where fac is 0 (a weave's hollows), in hue."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    sock = _bsdf_link(mat, "Base Color")
    hsv = nodes.new("ShaderNodeHueSaturation")
    if sock.is_linked:
        links.new(sock.links[0].from_socket, hsv.inputs["Color"])
    else:
        hsv.inputs["Color"].default_value = sock.default_value
    mr = nodes.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value, mr.inputs["To Max"].default_value = 1 - amount, 1.0
    links.new(fac, mr.inputs["Value"])
    links.new(mr.outputs["Result"], hsv.inputs["Value"])
    links.new(hsv.outputs["Color"], sock)


def copy_material(mat, name):
    """A copy of a finish's material for a mesh that treats the finish its own way (another mesh keeps the shared one)."""
    out = mat.copy()
    out.name = name
    return out
