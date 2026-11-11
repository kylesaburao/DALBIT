"""Shared kit for the chopstick items (not an item itself): the stick form (a lofted bar with a flat underside and a
rounded or chamfered section, built from the dumped Grip/Shank/Tip), turned collars that wrap a stick, boxes placed
from dumped pieces, and the procedural surface every chopstick's maps are baked from.

Surface: every tone is the finish's own dumped colour moved in value and saturation only (a Hue/Saturation/Value node
with the hue untouched), so a map never brings a new hue. Patterns use object coordinates (studs), so the EEVEE
renders and the Cycles bakes see the same thing. Edge wear reads a per-vertex convexity attribute (WEAR_ATTR), which
both engines read, not Cycles' Pointiness. A material only gets a roughness or bump network when its mesh bakes that
map, so a render never shows relief or sheen the game won't have."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials

SHARP_ANGLE = math.radians(40)
TIP_X = 0.5  # the stick's far end in item units (the dumped Tip piece ends here)
TIP_SCALE = 0.55  # section at the very tip as a fraction of the Tip piece
GRIP_ROUND = ((0.0, 0.8), (0.005, 0.92), (0.02, 1.0))  # (distance from the grip end, section scale)
TIP_ROUND = ((0.0, 0.3), (0.003, 0.6), (0.012, 0.85), (0.025, 1.0))
WEAR_ATTR = "Convexity"  # per-vertex: how convex the surface is there (0 flat or concave, up to about 1 on an edge)
COLLAR_SHOULDER = 0.3  # a collar's rounded shoulder as a fraction of its length, each end
COLLAR_INSET = 0.985  # a collar's ends start just inside the stick's surface so they never share a plane
COLLAR_WRAP = 0.0004  # item units: a collar wraps under the flat underside by this much at its crown
UV_SEGMENTS = 4  # a stick's UV islands are cut into this many lengths, so the long thin islands pack densely
UV_ANGLE_DEG = 66.0  # smart-projection angle, as the bake's own unwrap
UV_MARGIN = 0.006  # island spacing in the atlas (fraction of its side)
UV_NAME = "UVMap"


# ---------------------------------------------------------------- the dump

def pieces(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def ramp(table, d):
    for (d0, s0), (d1, s1) in zip(table, table[1:]):
        if d <= d1:
            return s0 + (s1 - s0) * (d - d0) / (d1 - d0)
    return table[-1][1]


def surface(ctx, finish_name):
    """(roughness, metalness) the finish's Roblox material gives, as the renders use it."""
    f = ctx.specs["finishes"][finish_name]
    rough, metal = materials.SURFACE.get(f["material"], materials.DEFAULT_SURFACE)
    return rough * (1.0 - materials.REFLECT_SMOOTHING * f.get("reflectance", 0.0)), metal


def set_surface(mat, rough, metal):
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal


# ---------------------------------------------------------------- form

def sharpen(obj, angle=SHARP_ANGLE):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > angle:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def finish_mesh(name, objs, mats, sharp=SHARP_ANGLE):
    """Joins the parts, gives the material slots, sharpens hard edges, records convexity, smooths with weighted
    normals."""
    m = geometry.join(name, objs)
    for mat in mats:
        if mat.name not in [s.material.name for s in m.material_slots if s.material]:
            m.data.materials.append(mat)
    sharpen(m, sharp)
    convexity(m)
    unwrap(m)
    geometry.smooth(m)
    return m


def rounded_profile(w, h, corner, segments):
    """A rounded rectangle (z, y), flat underside at y = 0, counter-clockwise. corner: radius as a fraction of the
    thinner side; segments 1 is a chamfer."""
    r = corner * min(w, h)
    pts = []
    corners = ((w / 2 - r, r, -90), (w / 2 - r, h - r, 0), (-w / 2 + r, h - r, 90), (-w / 2 + r, r, 180))
    for cz, cy, a0 in corners:
        for k in range(segments + 1):
            a = math.radians(a0 + 90 * k / segments)
            pts.append((cz + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def loft(ctx, name, rows, profile_of, cap_start=True, cap_end=True, material_of=None):
    """rows: (x, z_centre, w, h, y0) in item units; profile_of(w, h, x) -> [(z, y)]. material_of(row index) -> slot."""
    u = ctx.unit
    bm = bmesh.new()
    rings = []
    for x, z, w, h, y0 in rows:
        rings.append([bm.verts.new(tuple(frames.to_blender((x * u, (y0 + py) * u, (z + pz) * u))))
                      for pz, py in profile_of(w, h, x)])
    m = len(rings[0])
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(m):
            f = bm.faces.new((a[j], a[(j + 1) % m], b[(j + 1) % m], b[j]))
            if material_of:
                f.material_index = material_of(i)
    if cap_start:
        bm.faces.new(rings[0][::-1])
    if cap_end:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def stick_knots(ctx):
    """(x, width, height) knots along a stick from the dumped Grip, Shank and Tip."""
    grip, shank, tip = (pieces(ctx, n)[0] for n in ("Grip", "Shank", "Tip"))
    gx, gs = grip["cf"]["pos"][0], grip["size"]
    return [
        (gx - gs[0] / 2, gs[2], gs[1]),
        (gx + gs[0] / 2 - 0.1, gs[2], gs[1]),
        (shank["cf"]["pos"][0], shank["size"][2], shank["size"][1]),
        (tip["cf"]["pos"][0], tip["size"][2], tip["size"][1]),
        (TIP_X, tip["size"][2] * TIP_SCALE, tip["size"][1] * TIP_SCALE),
    ]


def size_at(knots, x):
    for (x0, w0, h0), (x1, w1, h1) in zip(knots, knots[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    return knots[-1][1], knots[-1][2]


def stick_xs(knots, station, x_end=None, extra=()):
    """Station x's for one stick: even spacing, the rounded ends' knots, and any extra x's (grooves, collars)."""
    x0 = knots[0][0]
    x1 = x_end if x_end is not None else knots[-1][0]
    n = int(round((x1 - x0) / station))
    xs = {round(x0 + (x1 - x0) * i / n, 5) for i in range(n + 1)}
    xs |= {round(x0 + d, 5) for d, _ in GRIP_ROUND}
    if x_end is None:
        xs |= {round(x1 - d, 5) for d, _ in TIP_ROUND}
    xs |= {round(x, 5) for x in extra if x0 < x < x1}
    return sorted(xs)


def stick_rows(knots, z, station, x_end=None, extra=(), shape=None):
    """Rows for one stick from the grip end to x_end (default the tip, rounded to a fine point; a stick cut short at
    x_end ends flat). shape(x) -> (width scale, height scale) adds an item's own variation (grooves, forging)."""
    x0 = knots[0][0]
    x1 = x_end if x_end is not None else knots[-1][0]
    rows = []
    for x in stick_xs(knots, station, x_end, extra):
        w, h = size_at(knots, x)
        s = 1.0
        if x - x0 <= GRIP_ROUND[-1][0]:
            s = ramp(GRIP_ROUND, x - x0)
        if x_end is None and x1 - x <= TIP_ROUND[-1][0]:
            s = ramp(TIP_ROUND, x1 - x)
        sw, sh = shape(x) if shape else (1.0, 1.0)
        rows.append((x, z, w * s * sw, h * s * sh, 0.0))
    return rows


def collar(ctx, name, piece, knots, corner, segments, steps=14, shoulder=COLLAR_SHOULDER, crown=None):
    """A turned collar over a stick at a dumped piece: its section grows from just inside the stick's own section to
    the piece's full size through rounded shoulders, and wraps a hair under the flat underside. crown(t) -> extra
    section scale along the collar (t 0..1), for a bead or a groove."""
    sx, sy, sz = piece["size"]
    cx, _, cz = piece["cf"]["pos"]
    x0 = cx - sx / 2
    rows = []
    for i in range(steps + 1):
        t = i / steps
        x = x0 + sx * t
        bw, bh = size_at(knots, x)
        d = min(t, 1 - t) / shoulder
        b = math.sin(math.pi / 2 * min(d, 1.0)) ** 0.6
        k = crown(t) if crown else 1.0
        w = (bw * COLLAR_INSET + (sz - bw * COLLAR_INSET) * b) * k
        h = (bh * COLLAR_INSET + (sy - bh * COLLAR_INSET) * b) * k
        rows.append((x, cz, w, h + COLLAR_WRAP * b, -COLLAR_WRAP * b))
    return loft(ctx, name, rows, lambda w, h, x: rounded_profile(w, h, corner, segments))


def place(ctx, obj, piece):
    """Moves a centred object, modelled in Roblox-local axes, to a dumped piece's place."""
    obj.data.transform(ctx.piece_matrix(piece))
    return obj


def box(ctx, name, piece, bevel, segments=3, size=None, lift=0.0):
    """A bevelled box at a dumped piece (size overrides the piece's, item units; lift moves it along item y)."""
    u = ctx.unit
    sx, sy, sz = size or piece["size"]
    o = geometry.bevelled_box(name, (sx * u, sy * u, sz * u), bevel * u, segments)
    geometry.apply_modifiers(o)
    place(ctx, o, piece)
    if lift:
        o.data.transform(mathutils.Matrix.Translation(frames.to_blender((0, lift * u, 0))))
    return o


def paint(obj, slot):
    for p in obj.data.polygons:
        p.material_index = slot
    return obj


def unwrap(obj, segments=UV_SEGMENTS):
    """UVs for a long thin mesh: faces are cut into `segments` lengths along Blender X, each length smart-projected
    on its own, then every island repacked together (rotation allowed). A whole-stick island would set the atlas'
    scale by the stick's length and leave most of the square empty."""
    me = obj.data
    if UV_NAME not in me.uv_layers:
        me.uv_layers.new(name=UV_NAME)
    xs = [p.center.x for p in me.polygons]
    lo, hi = min(xs), max(xs)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    for k in range(segments):
        a, b = lo + (hi - lo) * k / segments, lo + (hi - lo) * (k + 1) / segments
        for p in me.polygons:
            p.select = a - 1e-9 <= p.center.x <= b + 1e-9 and (k == segments - 1 or p.center.x < b)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bpy.ops.uv.smart_project(angle_limit=math.radians(UV_ANGLE_DEG), island_margin=UV_MARGIN)
        bpy.ops.object.mode_set(mode="OBJECT")
    for p in me.polygons:
        p.select = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=UV_MARGIN)
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def convexity(obj, name=WEAR_ATTR):
    """Stores per vertex how convex the surface is there (mean of the vertex normal against its edges), for edge
    wear both EEVEE and Cycles can read through an Attribute node."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    vals = []
    for v in bm.verts:
        s, k = 0.0, 0
        for e in v.link_edges:
            d = v.co - e.other_vert(v).co
            if d.length > 1e-9:
                s += v.normal.dot(d.normalized())
                k += 1
        vals.append(max(s / k, 0.0) if k else 0.0)
    bm.free()
    if name in me.attributes:
        me.attributes.remove(me.attributes[name])
    a = me.attributes.new(name, "FLOAT", "POINT")
    a.data.foreach_set("value", vals)
    return obj


# ---------------------------------------------------------------- surface

class Tex:
    """A small node builder over one material: object-space patterns, arithmetic, and the three outputs a chopstick
    uses (colour as the finish moved in value and saturation, roughness, bump). Inputs are sockets or numbers."""

    def __init__(self, mat):
        self.mat = mat
        self.nt = mat.node_tree
        self.bsdf = materials.principled(mat)
        self.base = tuple(self.bsdf.inputs["Base Color"].default_value)
        self._tc = None

    def _set(self, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.nt.links.new(v, sock)
        else:
            sock.default_value = v

    def coords(self, scale=(1.0, 1.0, 1.0), offset=(0.0, 0.0, 0.0)):
        """Object coordinates (studs; Blender x along the stick, y across, z up) scaled per axis, then offset."""
        if self._tc is None:
            self._tc = self.nt.nodes.new("ShaderNodeTexCoord")
        mp = self.nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        mp.inputs["Location"].default_value = offset
        self.nt.links.new(self._tc.outputs["Object"], mp.inputs["Vector"])
        return mp.outputs["Vector"]

    def axis(self, a):
        """One object coordinate (studs): 'X', 'Y' or 'Z'."""
        if self._tc is None:
            self._tc = self.nt.nodes.new("ShaderNodeTexCoord")
        sep = self.nt.nodes.new("ShaderNodeSeparateXYZ")
        self.nt.links.new(self._tc.outputs["Object"], sep.inputs["Vector"])
        return sep.outputs[a]

    def noise(self, vec, scale=1.0, detail=4.0, rough=0.5, distortion=0.0):
        n = self.nt.nodes.new("ShaderNodeTexNoise")
        self.nt.links.new(vec, n.inputs["Vector"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distortion
        return n.outputs["Fac"]

    def voronoi(self, vec, scale=1.0, feature="F1", out="Distance", randomness=1.0, metric="EUCLIDEAN"):
        v = self.nt.nodes.new("ShaderNodeTexVoronoi")
        v.feature = feature
        v.distance = metric
        self.nt.links.new(vec, v.inputs["Vector"])
        v.inputs["Scale"].default_value = scale
        v.inputs["Randomness"].default_value = randomness
        return v.outputs[out]

    def math(self, op, a, b=0.0, c=0.0, clamp=False):
        m = self.nt.nodes.new("ShaderNodeMath")
        m.operation = op
        m.use_clamp = clamp
        for i, v in enumerate((a, b, c)):
            self._set(m.inputs[i], v)
        return m.outputs[0]

    def add(self, *xs):
        out = xs[0]
        for x in xs[1:]:
            out = self.math("ADD", out, x)
        return out

    def mul(self, a, b):
        return self.math("MULTIPLY", a, b)

    def remap(self, x, lo, hi, out_lo=0.0, out_hi=1.0, smooth=True):
        """x from [lo, hi] to [out_lo, out_hi], clamped (smoothstep when smooth)."""
        r = self.nt.nodes.new("ShaderNodeMapRange")
        r.interpolation_type = "SMOOTHSTEP" if smooth else "LINEAR"
        r.clamp = True
        self._set(r.inputs["Value"], x)
        for k, v in (("From Min", lo), ("From Max", hi), ("To Min", out_lo), ("To Max", out_hi)):
            self._set(r.inputs[k], v)
        return r.outputs["Result"]

    def wear(self, lo=0.05, hi=0.35):
        """0..1 edge wear from the convexity attribute."""
        a = self.nt.nodes.new("ShaderNodeAttribute")
        a.attribute_type = "GEOMETRY"
        a.attribute_name = WEAR_ATTR
        return self.remap(a.outputs["Fac"], lo, hi)

    def colour(self, value, saturation=1.0):
        """The finish's colour with its value and saturation scaled (sockets or numbers around 1); hue untouched."""
        h = self.nt.nodes.new("ShaderNodeHueSaturation")
        h.inputs["Hue"].default_value = 0.5  # 0.5 leaves the hue as it is
        h.inputs["Fac"].default_value = 1.0
        h.inputs["Color"].default_value = self.base
        self._set(h.inputs["Value"], value)
        self._set(h.inputs["Saturation"], saturation)
        self.nt.links.new(h.outputs["Color"], self.bsdf.inputs["Base Color"])

    def roughness(self, value):
        self._set(self.bsdf.inputs["Roughness"], value)

    def bump(self, height, distance):
        """Relief from a 0..1 height (studs of relief = distance); feeds the baked normal map."""
        b = self.nt.nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = 1.0
        b.inputs["Distance"].default_value = distance
        self.nt.links.new(height, b.inputs["Height"])
        self.nt.links.new(b.outputs["Normal"], self.bsdf.inputs["Normal"])


# ---------------------------------------------------------------- finishes shared by the lacquer pairs

def lacquer(mat, depth=(0.94, 1.05), edge=0.14):
    """Urushi-style lacquer: a slow, deep drift in value, faint brush lines along the stick, a lighter sheen worn
    onto its edges."""
    t = Tex(mat)
    drift = t.noise(t.coords(offset=(2.3, 0.6, 1.1)), 6.0, 3.0, 0.45)
    brush = t.noise(t.coords((1.2, 320.0, 320.0)), 1.0, 2.0, 0.5)
    wear = t.wear()
    value = t.mul(t.mul(t.remap(drift, 0.3, 0.7, *depth), t.remap(brush, 0.35, 0.65, 0.97, 1.03)),
                  t.math("MULTIPLY_ADD", wear, edge, 1.0))
    t.colour(value, t.remap(drift, 0.3, 0.7, 1.02, 0.98))
    return t


def nacre(mat):
    """Mother-of-pearl: thin layered bands and patches of shimmer, in value and saturation only (no rainbow)."""
    t = Tex(mat)
    layers = t.noise(t.coords((900.0, 260.0, 600.0)), 1.0, 3.0, 0.6, distortion=3.0)
    patch = t.noise(t.coords(offset=(0.5, 1.9, 0.3)), 160.0, 4.0, 0.6)
    value = t.mul(t.remap(layers, 0.3, 0.7, 0.8, 1.04), t.remap(patch, 0.3, 0.7, 0.88, 1.04))
    t.colour(value, t.mul(t.remap(layers, 0.3, 0.7, 0.6, 1.7), t.remap(patch, 0.3, 0.7, 0.7, 1.4)))
    return t


def stick_top(w, h, corner, z):
    """The height (item units) of a rounded-rectangle section's top at z off its centre line."""
    r = corner * min(w, h)
    e = abs(z) - (w / 2 - r)
    if e <= 0:
        return h
    return h - r + math.sqrt(max(r * r - min(e, r) ** 2, 0.0))


def inlay_plate(ctx, name, piece, knots, corner, proud, depth, grid=12):
    """A thin plate set into a stick's top at a dumped piece (its x, z footprint and yaw), following the section's
    rounded top so it sits `proud` above it everywhere and reaches `depth` below; edges softened a hair."""
    sx, _, sz = piece["size"]
    cx, _, cz0 = piece["cf"]["pos"]
    rot = piece["cf"]["rot"]
    u = ctx.unit
    bm = bmesh.new()
    rows = []
    for i in range(grid + 1):
        row = []
        for j in range(grid + 1):
            a, b = (i / grid - 0.5) * sx, (j / grid - 0.5) * sz
            x = cx + rot[0][0] * a + rot[0][2] * b
            z = cz0 + rot[2][0] * a + rot[2][2] * b
            w, h = size_at(knots, x)
            edge = min(i, grid - i, j, grid - j)
            soft = proud * (0.55 if edge == 0 else 1.0)
            row.append((x, z, stick_top(w, h, corner, z - _centre_z(ctx, z)) + soft))
        rows.append(row)
    top = [[bm.verts.new(frames.to_blender((x * u, y * u, z * u))) for x, z, y in row] for row in rows]
    bot = [[bm.verts.new(frames.to_blender((x * u, (y - proud - depth) * u, z * u))) for x, z, y in row] for row in rows]
    n = grid
    for i in range(n):
        for j in range(n):
            bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
            bm.faces.new((bot[i][j], bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j]))
    ring = [(i, 0) for i in range(n)] + [(n, j) for j in range(n)] + [(i, n) for i in range(n, 0, -1)] + \
           [(0, j) for j in range(n, 0, -1)]
    for k in range(len(ring)):
        (i0, j0), (i1, j1) = ring[k], ring[(k + 1) % len(ring)]
        bm.faces.new((top[i0][j0], bot[i0][j0], bot[i1][j1], top[i1][j1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def _centre_z(ctx, z):
    """The z of the stick nearest z (the dumped grips' centre lines)."""
    return min((p["cf"]["pos"][2] for p in pieces(ctx, "Grip")), key=lambda c: abs(c - z))
