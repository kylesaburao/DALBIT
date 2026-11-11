"""The hand group's kit: holo_lightstick, hand_unbroken_lightstick, lantern_umbrella and hand_terrace_umbrella.

Three owners in one file, each used by more than one of those items:
- Surface: per-vertex texture coordinates and a wear mask written as mesh attributes, and in-hue finish recipes
  (wood, metal, lacquer, slate, paper, cloth, gold leaf, strand) built as shader nodes on top of the finish's own
  Principled values. The bake reads them through the Base Color and Roughness inputs, so the colour and roughness maps
  carry them. Colour only ever changes in value and saturation, never hue.
- The lightstick body both lightsticks share (the Catalogue's lightstick(): handle, grip sleeve, butt cap, eyelet,
  wrist loop, accent bands), built in a stick-local frame from the dumped pieces.
- The furled umbrella both umbrellas share (the Catalogue's crook, grip, collar, lathe canopy, ring strap and tip).

Attributes (point domain, survive bevel, join and modifiers):
- POS_ATTR: the coordinate a pattern runs in, studs. Grain and brushing run along its Z, so a stick's is its
  stick-local position and a crook's runs along the curve.
- MASK_ATTR: signed wear, -1..1: above 0 a raised or handled place (rubbed: brighter, smoother), below 0 a recess
  (occluded: darker, rougher).
"""
import math

import bmesh
import bpy
import mathutils
import numpy as np

from lib import frames, geometry, materials

POS_ATTR = "hk_pos"
MASK_ATTR = "hk_mask"


# ======================================================================== attributes

def write_attrs(obj, pos=None, mask=None):
    """Writes POS_ATTR and MASK_ATTR on every vertex of obj (its transform baked first). pos / mask: a function of the
    vertex position (a Vector, studs) or a list per vertex; None writes the position itself and a zero mask."""
    if obj.matrix_world != mathutils.Matrix.Identity(4):
        geometry.bake_transform(obj)
    me = obj.data
    cos = [v.co.copy() for v in me.vertices]
    pv = [tuple(c) for c in cos] if pos is None else (pos if isinstance(pos, list) else [tuple(pos(c)) for c in cos])
    mv = [0.0] * len(cos) if mask is None else (mask if isinstance(mask, list) else [float(mask(c)) for c in cos])
    assert len(pv) == len(cos) and len(mv) == len(cos), obj.name
    for name in (POS_ATTR, MASK_ATTR):
        if name in me.attributes:
            me.attributes.remove(me.attributes[name])
    a = me.attributes.new(POS_ATTR, "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", [x for p in pv for x in p])
    m = me.attributes.new(MASK_ATTR, "FLOAT", "POINT")
    m.data.foreach_set("value", mv)
    return obj


# ======================================================================== surface recipes

class _Graph:
    """Builds onto one material: value and saturation factors multiplied into one HSV node on the base colour, and
    roughness deltas added onto the finish's roughness."""

    def __init__(self, mat):
        self.mat = mat
        self.nt = mat.node_tree
        self.b = materials.principled(mat)
        self.values, self.sats, self.roughs = [], [], []
        self._attrs = {}

    def node(self, kind, **inputs):
        n = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            if hasattr(v, "is_output"):
                self.nt.links.new(v, n.inputs[k])
            else:
                n.inputs[k].default_value = v
        return n

    def attr(self, name):
        if name not in self._attrs:
            n = self.nt.nodes.new("ShaderNodeAttribute")
            n.attribute_type = "GEOMETRY"
            n.attribute_name = name
            self._attrs[name] = n
        return self._attrs[name]

    def coords(self, scale, offset=(0.0, 0.0, 0.0)):
        """POS_ATTR scaled per axis (pattern cells per stud) and offset."""
        mp = self.node("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        mp.inputs["Location"].default_value = offset
        self.nt.links.new(self.attr(POS_ATTR).outputs["Vector"], mp.inputs["Vector"])
        return mp.outputs["Vector"]

    def mask(self, sign):
        """The positive (sign 1: rubbed) or negative (sign -1: recessed) part of MASK_ATTR, 0..1."""
        m = self.node("ShaderNodeMath")
        m.operation = "MULTIPLY"
        self.nt.links.new(self.attr(MASK_ATTR).outputs["Fac"], m.inputs[0])
        m.inputs[1].default_value = sign
        c = self.node("ShaderNodeClamp")
        self.nt.links.new(m.outputs[0], c.inputs["Value"])
        return c.outputs["Result"]

    def noise(self, vec, detail=4.0, roughness=0.5, distortion=0.0):
        n = self.node("ShaderNodeTexNoise", Vector=vec)
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = roughness
        n.inputs["Distortion"].default_value = distortion
        return n.outputs["Fac"]

    def remap(self, sock, lo, hi, a=0.0, b=1.0):
        """sock in a..b -> lo..hi (clamped)."""
        r = self.node("ShaderNodeMapRange", Value=sock)
        r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = a, b
        r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = lo, hi
        return r.outputs["Result"]

    def value(self, sock):
        self.values.append(sock)

    def sat(self, sock):
        self.sats.append(sock)

    def rough(self, sock):
        self.roughs.append(sock)

    def _product(self, socks):
        out = socks[0]
        for s in socks[1:]:
            m = self.node("ShaderNodeMath")
            m.operation = "MULTIPLY"
            self.nt.links.new(out, m.inputs[0])
            self.nt.links.new(s, m.inputs[1])
            out = m.outputs[0]
        return out

    def finish(self):
        b = self.b
        if self.values or self.sats:
            hsv = self.node("ShaderNodeHueSaturation")
            hsv.inputs["Hue"].default_value = 0.5  # hue unchanged
            hsv.inputs["Color"].default_value = b.inputs["Base Color"].default_value
            if self.values:
                self.nt.links.new(self._product(self.values), hsv.inputs["Value"])
            if self.sats:
                self.nt.links.new(self._product(self.sats), hsv.inputs["Saturation"])
            self.nt.links.new(hsv.outputs["Color"], b.inputs["Base Color"])
        if self.roughs:
            base = b.inputs["Roughness"].default_value
            out = None
            for s in self.roughs:
                m = self.node("ShaderNodeMath")
                m.operation = "ADD"
                if out is None:
                    m.inputs[0].default_value = base
                else:
                    self.nt.links.new(out, m.inputs[0])
                self.nt.links.new(s, m.inputs[1])
                out = m.outputs[0]
            c = self.node("ShaderNodeClamp", Value=out)
            self.nt.links.new(c.outputs["Result"], b.inputs["Roughness"])
        return self.mat


def _wear(g, rub_value, rub_rough, recess_value, recess_rough):
    """Rubbed places brighter and smoother, recesses darker and rougher (MASK_ATTR)."""
    g.value(g.remap(g.mask(1), 1.0, rub_value))
    g.rough(g.remap(g.mask(1), 0.0, rub_rough))
    g.value(g.remap(g.mask(-1), 1.0, recess_value))
    g.rough(g.remap(g.mask(-1), 0.0, recess_rough))


def wood(mat, rings=45.0, axis_offset=(0.31, 0.17, 0.0)):
    """Walnut: rings round an off-centre Z axis, so a turned or swept part shows long figure streaks along its grain
    (POS_ATTR Z); open pores as fine stretched noise; satin roughness that varies with the figure; handled places
    polished and darker recesses."""
    g = _Graph(mat)
    v = g.coords((rings, rings, rings * 0.12), axis_offset)
    w = g.node("ShaderNodeTexWave", Vector=v)
    w.wave_type = "RINGS"
    w.rings_direction = "Z"
    w.inputs["Scale"].default_value = 1.0
    w.inputs["Distortion"].default_value = 6.0
    w.inputs["Detail"].default_value = 3.0
    w.inputs["Detail Scale"].default_value = 1.2
    fig = w.outputs["Fac"]
    g.value(g.remap(fig, 0.72, 1.12))
    g.sat(g.remap(fig, 1.08, 0.94))
    pores = g.noise(g.coords((420.0, 420.0, 18.0)), detail=2.0)
    g.value(g.remap(pores, 0.86, 1.06, 0.35, 0.65))
    g.rough(g.remap(fig, 0.05, -0.05))
    _wear(g, 1.12, -0.15, 0.7, 0.1)
    return g.finish()


def metal(mat, brush=(260.0, 260.0, 6.0), patina=0.88):
    """Brushed metal: streaks along POS_ATTR Z (value and roughness), a soft cloudy patina darker in value, rubbed
    peaks and edges bright and smooth, recesses dark and rough."""
    g = _Graph(mat)
    st = g.noise(g.coords(brush), detail=3.0)
    g.value(g.remap(st, 0.93, 1.05, 0.3, 0.7))
    g.rough(g.remap(st, -0.07, 0.07, 0.3, 0.7))
    cloud = g.noise(g.coords((14.0, 14.0, 14.0)), detail=5.0, roughness=0.6)
    g.value(g.remap(cloud, patina, 1.03, 0.35, 0.7))
    g.rough(g.remap(cloud, 0.1, -0.04, 0.35, 0.7))
    _wear(g, 1.16, -0.16, 0.62, 0.18)
    return g.finish()


def gold_leaf(mat, cell=45.0):
    """Gold leaf (Foil): laid square leaves (a grid turned off every axis, so turned sides and flat faces both cut
    it), each a touch brighter or darker, with a fine darker seam where they overlap."""
    g = _Graph(mat)
    mp = g.node("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (cell, cell, cell)
    mp.inputs["Rotation"].default_value = (0.62, 0.41, 0.27)
    g.nt.links.new(g.attr(POS_ATTR).outputs["Vector"], mp.inputs["Vector"])
    br = g.node("ShaderNodeTexBrick", Vector=mp.outputs["Vector"])
    br.offset, br.squash = 0.37, 1.0
    br.inputs["Color1"].default_value = (0.0, 0.0, 0.0, 1.0)
    br.inputs["Color2"].default_value = (1.0, 1.0, 1.0, 1.0)
    br.inputs["Mortar"].default_value = (0.0, 0.0, 0.0, 1.0)
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = 0.03
    br.inputs["Mortar Smooth"].default_value = 0.6
    br.inputs["Bias"].default_value = 0.0
    br.inputs["Brick Width"].default_value = 1.0
    br.inputs["Row Height"].default_value = 1.0
    g.value(g.remap(br.outputs["Color"], 0.94, 1.05))  # a grey per leaf (black seams fall to the low end)
    g.value(g.remap(br.outputs["Fac"], 1.0, 0.85))  # Fac is 1 on a seam
    g.rough(g.remap(br.outputs["Fac"], 0.0, 0.08))
    _wear(g, 1.1, -0.06, 0.65, 0.15)
    return g.finish()


def lacquer(mat):
    """Black lacquer: a deep, slightly uneven pool of value (it is a coat, never flat), fine orange-peel in the
    roughness, handled places polished brighter."""
    g = _Graph(mat)
    cloud = g.noise(g.coords((9.0, 9.0, 3.0)), detail=4.0)
    g.value(g.remap(cloud, 0.82, 1.22, 0.3, 0.7))
    peel = g.noise(g.coords((300.0, 300.0, 300.0)), detail=1.0)
    g.rough(g.remap(peel, -0.04, 0.05, 0.35, 0.65))
    _wear(g, 1.45, -0.12, 0.65, 0.12)
    return g.finish()


def slate(mat):
    """Graphite slate: a fine mineral speckle, faint layered banding along the part, worn edges lighter."""
    g = _Graph(mat)
    sp = g.noise(g.coords((520.0, 520.0, 520.0)), detail=1.0)
    g.value(g.remap(sp, 0.84, 1.16, 0.3, 0.7))
    band = g.noise(g.coords((3.0, 3.0, 40.0)), detail=2.0)
    g.value(g.remap(band, 0.9, 1.08, 0.3, 0.7))
    g.sat(g.remap(band, 0.85, 1.1, 0.3, 0.7))
    _wear(g, 1.25, -0.1, 0.7, 0.05)
    return g.finish()


def paper(mat):
    """Oiled mulberry paper: long fibres along POS_ATTR Z, soft mottling where the oil soaked unevenly (value and a
    little saturation), fold ridges rubbed lighter and smoother, valleys shadowed and rougher."""
    g = _Graph(mat)
    fib = g.noise(g.coords((180.0, 180.0, 14.0)), detail=3.0)
    g.value(g.remap(fib, 0.84, 1.04, 0.3, 0.7))
    mot = g.noise(g.coords((7.0, 7.0, 4.0)), detail=3.0)
    g.value(g.remap(mot, 0.92, 1.02, 0.35, 0.65))
    g.sat(g.remap(mot, 1.35, 0.85, 0.35, 0.65))
    g.rough(g.remap(mot, -0.05, 0.08, 0.35, 0.65))
    _wear(g, 1.04, -0.06, 0.72, 0.12)
    return g.finish()


def cloth(mat):
    """Black cloth that stays deep black: value only ever at or under the finish's own (mottling and shadowed fold
    valleys darker, ridges at the finish value), a faint twill drift along the folds."""
    g = _Graph(mat)
    mot = g.noise(g.coords((10.0, 10.0, 5.0)), detail=3.0)
    g.value(g.remap(mot, 0.8, 1.0, 0.35, 0.65))
    tw = g.noise(g.coords((140.0, 140.0, 30.0)), detail=2.0)
    g.value(g.remap(tw, 0.9, 1.0, 0.35, 0.65))
    g.value(g.remap(g.mask(-1), 1.0, 0.6))
    return g.finish()


def strand(mat):
    """Silk tassel strands and cord: per-strand value streaks along POS_ATTR Z, a little sheen variation."""
    g = _Graph(mat)
    s = g.noise(g.coords((600.0, 600.0, 10.0)), detail=2.0)
    g.value(g.remap(s, 0.78, 1.06, 0.3, 0.7))
    g.rough(g.remap(s, 0.06, -0.06, 0.3, 0.7))
    g.value(g.remap(g.mask(-1), 1.0, 0.7))
    return g.finish()


def plain(mat):
    """A smooth hard plastic (a ferrule): faint cloud only."""
    g = _Graph(mat)
    c = g.noise(g.coords((12.0, 12.0, 12.0)), detail=3.0)
    g.value(g.remap(c, 0.9, 1.08, 0.3, 0.7))
    _wear(g, 1.25, -0.08, 0.75, 0.05)
    return g.finish()


# ======================================================================== shared mesh helpers

def obj_from_bm(name, bm, mats=()):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def transform(obj, matrix):
    """Moves obj's vertices by matrix (studs): the explicit form, so nothing waits on a depsgraph update."""
    obj.data.transform(matrix)
    obj.data.update()
    return obj


def revolve_fn(name, stations, segments, u, smooth=True):
    """A closed solid round Blender Z from [(s, radius_fn(theta))] in item units, flat end caps, studs out."""
    bm = bmesh.new()
    rings = []
    for s, rf in stations:
        rings.append([bm.verts.new((rf(2 * math.pi * j / segments) * math.cos(2 * math.pi * j / segments) * u,
                                    rf(2 * math.pi * j / segments) * math.sin(2 * math.pi * j / segments) * u, s * u))
                      for j in range(segments)])
    for a, b in zip(rings, rings[1:]):
        for j in range(segments):
            k = (j + 1) % segments
            f = bm.faces.new((a[j], a[k], b[k], b[j]))
            f.smooth = smooth
    bm.faces.new(rings[0][::-1]).smooth = smooth
    bm.faces.new(rings[-1]).smooth = smooth
    return obj_from_bm(name, bm)


def lathe_u(name, profile, u, segments):
    """geometry.lathe with a (radius, s) profile in item units; first and last points on the axis cap it."""
    obj = geometry.lathe(name, [(r * u, s * u) for r, s in profile], segments=segments)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def finish_mesh(name, objs, weighted=True):
    """Joins the parts into one smooth-shaded mesh (each part's flat faces kept flat) with weighted normals."""
    mesh = geometry.join(name, objs)
    if weighted:
        w = mesh.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        w.keep_sharp = True
    return mesh


def mean_surface(ctx, finish_names):
    """The mean (roughness, metalness) of the finishes' Roblox materials, for a uniform swatch."""
    surf = [materials.SURFACE[ctx.material(n)["roblox_material"]] for n in finish_names]
    return sum(s[0] for s in surf) / len(surf), sum(s[1] for s in surf) / len(surf)


def piece_map(ctx):
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    return pieces


def tri(x):
    """A unit triangle wave of period 2 pi: 0 at multiples of 2 pi, 1 halfway."""
    f = (x / (2 * math.pi)) % 1.0
    return 1.0 - abs(2.0 * f - 1.0)


def smoothstep(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# ======================================================================== the lightstick body

# Design values in item units; why each is here.
STICK_SEGMENTS = 48
HANDLE_SEGMENTS = 32
GROOVE_COUNT, GROOVE_FIRST, GROOVE_STEP = 8, 0.04, 0.03  # fine rings on the handle, between butt and sleeve
GROOVE_DEPTH, GROOVE_HALF = 0.0045, 0.0045  # depth of a ring groove, half its width
ACCENT_BANDS = ((-0.055, 0.008), (0.275, 0.008))  # (s, width) of the steel accent rings on the handle
ACCENT_LIFT = 0.003  # accent ring radius above the handle's
KNURL_COUNT = 12  # diamonds round the sleeve
KNURL_DEPTH = 0.004  # height of a diamond's peak over the sleeve's base radius
KNURL_MARGIN = 0.012  # plain band at each end of the sleeve
SLEEVE_CHAMFER = 0.005
LOOP_RX, LOOP_RS = 0.055, 0.033  # wrist loop half width (across the stick) and half length (along it): inside the parts loop
LOOP_STRANDS = 3
LOOP_TWIST_TURNS = 6
LOOP_ROUND = 0.16  # strand relief as a fraction of the tube radius
LOOP_TUBE = 0.0125
LOOP_PATH, LOOP_SIDES = 56, 18
EYELET_R, EYELET_TUBE = 0.018, 0.0065
EDGE_RUB = 0.006  # item units from an end face over which a steel edge reads handled


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


class Stick:
    """The stick's frame from the dumped pieces: direction, the grip point and each piece's s range. Parts are built
    stick-local (Blender +Z along the stick, studs) and placed with matrix()."""

    def __init__(self, ctx):
        butt = _piece(ctx, "Butt")[0]
        rot = butt["cf"]["rot"]
        self.dir = mathutils.Vector((rot[0][0], rot[1][0], rot[2][0]))  # the pieces' X axis, Roblox axes
        self.tilt = math.atan2(self.dir.y, -self.dir.z)
        s_butt = butt["cf"]["pos"][2] / self.dir.z
        self.origin_y = butt["cf"]["pos"][1] - s_butt * self.dir.y
        self.s_mid = {p["name"]: p["cf"]["pos"][2] / self.dir.z for p in ctx.worn_pieces() if p["shape"] == "Cylinder"}
        self.u = ctx.unit

    def span(self, ctx, name):
        p = _piece(ctx, name)[0]
        s = self.s_mid[name]
        return s - p["size"][0] / 2, s + p["size"][0] / 2

    def radius(self, ctx, name):
        return _piece(ctx, name)[0]["size"][1] / 2

    def s_of(self, roblox_pos):
        """s along the stick of a Roblox-axes point (item units)."""
        return roblox_pos[2] * self.dir.z + (roblox_pos[1] - self.origin_y) * self.dir.y

    def matrix(self):
        """Stick-local (Blender, +Z along the stick, studs) to the item frame in Blender axes."""
        m = mathutils.Matrix.Rotation(self.tilt - math.pi / 2, 4, "X")
        m.translation = mathutils.Vector((0, 0, self.origin_y * self.u))
        return m

    def place(self, objs):
        m = self.matrix()
        for o in objs:
            transform(o, m)
            o.matrix_world = mathutils.Matrix.Identity(4)
        return objs


def _radial_mask(nominal, depth, sign=1.0):
    """A mask from how far a vertex sits off the nominal radius (studs): sign 1 rewards height above it (a knurl peak),
    sign -1 depth below it (a groove)."""
    def f(c):
        r = math.hypot(c.x, c.y)
        return max(-1.0, min(1.0, sign * (r - nominal) / depth))
    return f


def stick_handle(ctx, st, mat):
    """The handle, from the butt cap to inside the sleeve: fine ring grooves (recesses in the mask)."""
    u = ctx.unit
    bs0, bs1 = st.span(ctx, "Butt")
    gs0, _ = st.span(ctx, "Grip")
    r = st.radius(ctx, "Handle")
    s0, s1 = bs1 - 0.01, gs0 + 0.04
    pts = [(0.0, s0), (r - 0.007, s0), (r - 0.002, s0 + 0.003), (r, s0 + 0.008)]
    for i in range(GROOVE_COUNT):
        c = GROOVE_FIRST + i * GROOVE_STEP
        pts += [(r, c - GROOVE_HALF - 0.0025), (r - GROOVE_DEPTH, c - GROOVE_HALF),
                (r - GROOVE_DEPTH, c + GROOVE_HALF), (r, c + GROOVE_HALF + 0.0025)]
    pts.append((r, s1))  # left open: its end is inside the sleeve
    obj = lathe_u("Handle", pts, u, HANDLE_SEGMENTS)
    obj.data.materials.append(mat)
    groove = _radial_mask(r * u, GROOVE_DEPTH * u, -1.0)
    write_attrs(obj, mask=lambda c: groove(c) if groove(c) < 0 else 0.0)
    return obj


def stick_bands(ctx, st, mat):
    u = ctx.unit
    hr = st.radius(ctx, "Handle")
    out = []
    for s, w in ACCENT_BANDS:
        rr = hr + ACCENT_LIFT
        # an open ring: its inner edge sits inside the handle, so no hidden end discs take atlas space
        b = lathe_u("Band", [(hr - 0.001, s - w / 2), (rr - 0.002, s - w / 2), (rr, s - w / 2 + 0.002),
                             (rr, s + w / 2 - 0.002), (rr - 0.002, s + w / 2), (hr - 0.001, s + w / 2)], u, STICK_SEGMENTS)
        b.data.materials.append(mat)
        write_attrs(b, mask=lambda c, rr=rr: 0.6 if math.hypot(c.x, c.y) > (rr - 0.001) * u else 0.0)
        out.append(b)
    return out


def stick_sleeve(ctx, st, mat):
    """The diamond-knurled grip sleeve: flat-shaded diamonds between plain chamfered bands; peaks rubbed bright, the
    cuts between them recessed."""
    u = ctx.unit
    s0, s1 = st.span(ctx, "Grip")
    r0 = st.radius(ctx, "Grip")
    step = 2 * math.pi * r0 / KNURL_COUNT / 4
    k = KNURL_COUNT / r0
    lo, hi = s0 + KNURL_MARGIN, s1 - KNURL_MARGIN
    n = int((hi - lo) / step)

    def row(s, mask, base):
        def rf(th):
            peak = min(tri(KNURL_COUNT * th + k * (s - lo)), tri(KNURL_COUNT * th - k * (s - lo)))
            return base + mask * KNURL_DEPTH * peak
        return rf

    ramp = 2 * step
    stations = [(s0, row(s0, 0, r0 - SLEEVE_CHAMFER)), (s0 + 0.004, row(s0, 0, r0))]
    for i in range(n + 1):
        mask = min(1.0, i * step / ramp, (n - i) * step / ramp)
        stations.append((lo + i * step, row(lo + i * step, mask, r0 - KNURL_DEPTH * mask * 0.5)))
    stations += [(s1 - 0.004, row(s1, 0, r0)), (s1, row(s1, 0, r0 - SLEEVE_CHAMFER))]
    obj = revolve_fn("Sleeve", stations, STICK_SEGMENTS, u)
    for poly in obj.data.polygons:
        poly.use_smooth = not (lo * u <= poly.center.z <= hi * u)
    obj.data.materials.append(mat)
    mid = (r0 - KNURL_DEPTH * 0.5) * u

    def m(c):
        if not (lo * u <= c.z <= hi * u):
            return 0.5 if math.hypot(c.x, c.y) < (r0 - 0.001) * u else 0.0  # the chamfered ends, handled
        return max(-1.0, min(1.0, (math.hypot(c.x, c.y) - mid) / (KNURL_DEPTH * 0.5 * u)))
    write_attrs(obj, mask=m)
    return obj


def stick_cap(ctx, st, mat):
    """The butt cap: a bevelled disc; its rims rubbed."""
    u = ctx.unit
    bs0, bs1 = st.span(ctx, "Butt")
    br = st.radius(ctx, "Butt")
    obj = lathe_u("Cap", [(0, bs0), (br - 0.012, bs0), (br - 0.004, bs0 + 0.003), (br, bs0 + 0.012), (br, bs1 - 0.01),
                          (br - 0.004, bs1 - 0.003), (br - 0.012, bs1), (0, bs1)], u, STICK_SEGMENTS)
    obj.data.materials.append(mat)
    write_attrs(obj, mask=lambda c: 0.8 if min(abs(c.z - bs0 * u), abs(c.z - bs1 * u)) < EDGE_RUB * u
                and math.hypot(c.x, c.y) > (br - 0.013) * u else 0.0)
    return obj


def stick_eyelet(ctx, st, mat):
    """A small steel ring hanging from the cap's end (its axis across the stick); the loop passes through it."""
    u = ctx.unit
    bs0, _ = st.span(ctx, "Butt")
    ey = geometry.torus("Eyelet", EYELET_R * u, EYELET_TUBE * u, major_segments=28, minor_segments=10)
    m = mathutils.Matrix.Translation((0, 0, (bs0 - EYELET_R + 0.004) * u)) @ mathutils.Matrix.Rotation(math.pi / 2, 4, "X")
    transform(ey, m)
    for p in ey.data.polygons:
        p.use_smooth = True
    ey.data.materials.append(mat)
    write_attrs(ey, mask=lambda c: 0.7)  # a small ring is all handled edge
    return ey


def stick_loop(ctx, st, mat):
    """Braided wrist loop: a three-lobed strand section twisted along an ellipse through the eyelet, in the stick-local
    YZ plane (the plane of the wearer's swing). The lobes' grooves are recesses."""
    u = ctx.unit
    bs0, _ = st.span(ctx, "Butt")
    cs = bs0 - EYELET_R - LOOP_RS
    path = [mathutils.Vector((0, LOOP_RX * math.sin(2 * math.pi * i / LOOP_PATH) * u,
                              (cs + LOOP_RS * math.cos(2 * math.pi * i / LOOP_PATH)) * u)) for i in range(LOOP_PATH)]
    prof, lobe = [], []
    for j in range(LOOP_SIDES):
        a = 2 * math.pi * j / LOOP_SIDES
        c = math.cos(LOOP_STRANDS * a)
        r = LOOP_TUBE * u * (1 + LOOP_ROUND * c)
        prof.append((r * math.cos(a), r * math.sin(a)))
        lobe.append(c)
    obj = geometry.sweep("Loop", prof, path, closed_path=True, twist=2 * math.pi * LOOP_TWIST_TURNS)
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.materials.append(mat)
    # sweep makes LOOP_PATH rings of LOOP_SIDES verts in order: a vertex's lobe value is its profile index's
    write_attrs(obj, mask=[(0.35 if lobe[i % LOOP_SIDES] > 0.5 else -0.8 if lobe[i % LOOP_SIDES] < -0.5 else 0.0)
                      for i in range(len(obj.data.vertices))])
    return obj


# ======================================================================== the furled umbrella

def mono(xs, ys):
    """A monotone cubic Hermite interpolator through (xs, ys), xs ascending (Fritsch-Carlson)."""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    h, d = np.diff(xs), np.diff(ys) / np.diff(xs)
    m = np.zeros(len(xs))
    m[1:-1] = (d[:-1] + d[1:]) / 2 * (d[:-1] * d[1:] > 0)
    m[0], m[-1] = d[0], d[-1]
    for i in range(len(d)):
        if d[i] == 0:
            m[i] = m[i + 1] = 0
        else:
            a, b = m[i] / d[i], m[i + 1] / d[i]
            s = a * a + b * b
            if s > 9:
                t = 3 / math.sqrt(s)
                m[i], m[i + 1] = t * a * d[i], t * b * d[i]

    def f(x):
        x = min(max(x, xs[0]), xs[-1])
        i = min(int(np.searchsorted(xs, x, side="right") - 1), len(h) - 1)
        t = (x - xs[i]) / h[i]
        t2, t3 = t * t, t * t * t
        return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
                + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])
    return f


class Canopy:
    """The furled canopy: radius against height (a monotone curve through the dumped steps), folded into pleats that
    twist down the length, narrowed under the strap. Each fold has its own depth and width (hand-folded), and its edge
    laps a little over its neighbour. Heights are Blender Z = Roblox y, studs.

    opts: flutes, samples (per fold), rows, depth (valley inside ridge, fraction of radius), fade (item units the pleats
    fade over at each end), twist (radians collar to tip), pinch (fraction, falloff item units) under the strap,
    jitter_depth, jitter_width (fractions), tip_frac (the tip's radius over the last step's)."""

    def __init__(self, ctx, pieces, **opts):
        self.o = opts
        u = ctx.unit
        steps = sorted(pieces["Canopy"], key=lambda p: -p["cf"]["pos"][1])
        top = steps[0]["cf"]["pos"][1] + steps[0]["size"][0] / 2
        bottom = steps[-1]["cf"]["pos"][1] - steps[-1]["size"][0] / 2
        collar = pieces["Collar"][0]
        knots = [(top, collar["size"][1] / 2 * 0.95)]
        knots += [(p["cf"]["pos"][1], p["size"][1] / 2) for p in steps]
        knots.append((bottom, steps[-1]["size"][1] / 2 * opts["tip_frac"]))
        knots.sort()
        self.u = u
        self.top, self.bottom = top * u, bottom * u
        self.f = mono([k[0] for k in knots], [k[1] for k in knots])
        self.strap_y = pieces["Strap"][0]["cf"]["pos"][1] * u
        n = opts["flutes"]
        # fold edges: unequal widths summing to a full turn
        w = [1 + opts["jitter_width"] * math.sin(3.7 * k + 0.6) for k in range(n)]
        tot = sum(w)
        self.edges = [0.0]
        for x in w:
            self.edges.append(self.edges[-1] + 2 * math.pi * x / tot)
        self.depths = [1 + opts["jitter_depth"] * math.sin(2.7 * k + 1.3) for k in range(n)]

    def radius(self, y):
        r = self.f(y / self.u) * self.u
        pinch, fall = self.o["pinch"][0], self.o["pinch"][1] * self.u
        return r * (1 - pinch * math.exp(-(((y - self.strap_y) / fall) ** 2)))

    def flute(self, y):
        fade = self.o["fade"] * self.u
        return max(0.0, min(1.0, (self.top - y) / fade, (y - self.bottom) / fade))

    def twist(self, y):
        return self.o["twist"] * (self.top - y) / (self.top - self.bottom)

    def fold_at(self, theta):
        """(fold index, 0..1 across it) at an angle in the untwisted frame."""
        t = theta % (2 * math.pi)
        for k in range(len(self.edges) - 1):
            if t < self.edges[k + 1]:
                return k, (t - self.edges[k]) / (self.edges[k + 1] - self.edges[k])
        return len(self.edges) - 2, 1.0

    def shape(self, y, fold, x):
        """(radius, mask) of the fold surface: a ridge at x 0 / 1 rising out of a soft valley at the fold's lap point
        (a little off-centre, so each fold laps over the next)."""
        lap = 0.42
        v = x / lap if x < lap else (1 - x) / (1 - lap)  # 0 at a ridge... 1 at the valley
        v = 1 - v
        v = v * v * (3 - 2 * v)  # 1 at a ridge, 0 at the valley
        depth = self.o["depth"] * self.depths[fold] * self.flute(y)
        r = self.radius(y) * (1 - depth * (1 - v))
        mask = -(1 - v) * self.flute(y) + 0.4 * v ** 4 * self.flute(y)
        return r, mask

    def valley_theta(self, y, k):
        lap = 0.42
        return self.edges[k] + (self.edges[k + 1] - self.edges[k]) * lap - self.twist(y)

    def mesh(self, name, material):
        """The canopy surface, columns placed on each fold's ridge, lap point and between, so every fold is drawn."""
        bm = bmesh.new()
        n_s = self.o["samples"]
        rows_n = self.o["rows"]
        cols = []  # untwisted angles
        for k in range(len(self.edges) - 1):
            a, b = self.edges[k], self.edges[k + 1]
            xs = [0.0, 0.42 * 0.5, 0.42, 0.42 + 0.58 * 0.5][:n_s] if n_s == 4 else [i / n_s for i in range(n_s)]
            cols += [a + (b - a) * x for x in xs]
        rows, masks, pos = [], [], []
        for i in range(rows_n + 1):
            t = i / rows_n
            y = self.top + (self.bottom - self.top) * (t ** 1.0)
            row = []
            for th in cols:
                fold, x = self.fold_at(th)
                r, m = self.shape(y, fold, x)
                a = th - self.twist(y)
                row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), y)))
                masks.append(m)
            rows.append(row)
        c = len(cols)
        for i in range(rows_n):
            for k in range(c):
                k2 = (k + 1) % c
                bm.faces.new((rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k])).smooth = True
        bm.faces.new(rows[0][::-1]).smooth = True
        apex = bm.verts.new((0, 0, self.bottom))
        masks.append(0.0)
        for k in range(c):
            bm.faces.new((rows[-1][k], rows[-1][(k + 1) % c], apex)).smooth = True
        obj = obj_from_bm(name, bm, [material])
        write_attrs(obj, mask=masks)
        return obj


CROOK_PATH, CROOK_SIDES = 40, 12
CROOK_RADIUS = 0.0225  # item units: the dumped crook's 0.045 section
CROOK_KNOB = 1.18  # the crook's end knob radius over its tube radius
CROOK_END_TRIM = 11.0  # degrees trimmed from the outer ends of the arc (the dumped blocks' centres stop short)
CROOK_TAPER = 0.9  # the tube's radius at the knob end over its radius at the grip end
TURNED_SEGMENTS = 32


def _fit_circle(points):
    a = np.array([[2 * y, 2 * z, 1] for y, z in points])
    b = np.array([y * y + z * z for y, z in points])
    cy, cz, c = np.linalg.lstsq(a, b, rcond=None)[0]
    return (cy, cz), math.sqrt(c + cy * cy + cz * cz)


def crook(ctx, pieces, material):
    """The hook: a tube swept round the circle fitted to the dumped blocks' centres, tapering slightly to a knob. Its
    grain runs along the curve (POS_ATTR Z = arc length); the outside of the bend and the knob are handled."""
    u = ctx.unit
    pts = [(p["cf"]["pos"][1] * u, p["cf"]["pos"][2] * u) for p in pieces["Crook"]]
    (cy, cz), r = _fit_circle(pts)
    ang = [math.atan2(z - cz, y - cy) for y, z in pts]
    a0 = ang[-1] + math.radians(CROOK_END_TRIM)
    a1 = ang[0] - math.radians(CROOK_END_TRIM)
    centre = frames.to_blender((0.0, cy, cz))
    path = [frames.to_blender((0.0, cy + r * math.cos(a0 + (a1 - a0) * i / CROOK_PATH),
                               cz + r * math.sin(a0 + (a1 - a0) * i / CROOK_PATH))) for i in range(CROOK_PATH + 1)]
    bm = bmesh.new()
    prof = geometry.circle_profile(1.0, CROOK_SIDES)
    rings, pos, mask = [], [], []
    side = mathutils.Vector((1, 0, 0))  # the bend's plane is Blender YZ, so X is always across it
    arc = 0.0
    for i, p in enumerate(path):
        if i:
            arc += (p - path[i - 1]).length
        t = (path[min(i + 1, CROOK_PATH)] - path[max(i - 1, 0)]).normalized()
        up = t.cross(side).normalized()
        rad = CROOK_RADIUS * u * (1 + (CROOK_TAPER - 1) * i / CROOK_PATH)
        ring = []
        for a, b in prof:
            co = p + side * a * rad + up * b * rad
            ring.append(bm.verts.new(co))
            pos.append((a * rad + 0.37, b * rad + 0.11, arc))
            out = (co - p).normalized().dot((p - centre).normalized())
            mask.append(0.6 * max(0.0, out) ** 2)
        rings.append(ring)
    for i in range(CROOK_PATH):
        for j in range(CROOK_SIDES):
            k = (j + 1) % CROOK_SIDES
            bm.faces.new((rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j])).smooth = True
    bm.faces.new(rings[0][::-1]).smooth = True
    tube = obj_from_bm("Crook", bm, [material])
    write_attrs(tube, pos=pos, mask=mask)
    end_r = CROOK_RADIUS * u * CROOK_TAPER * CROOK_KNOB
    knob = geometry.sphere("CrookKnob", end_r, segments=16)
    transform(knob, mathutils.Matrix.Translation(path[-1]) @ mathutils.Matrix.Diagonal((1, 1, 0.92, 1)))
    for p in knob.data.polygons:
        p.use_smooth = True
    knob.data.materials.append(material)
    write_attrs(knob, pos=lambda c: (c.x + 0.37, c.y + 0.11, arc + (c - path[-1]).dot((path[-1] - path[-2]).normalized())),
                mask=lambda c: 0.8)
    return [tube, knob]


def turned(name, profile, material, bevel=0.0, segments=TURNED_SEGMENTS, mask=None):
    """A solid turned about Blender Z (Roblox y) from (radius, height) points in studs."""
    obj = geometry.lathe(name, profile, segments=segments, axis="Z", closed=True)
    obj.data.materials.append(material)
    for p in obj.data.polygons:
        p.use_smooth = True
    write_attrs(obj, mask=mask)
    if bevel:
        geometry.bevel(obj, bevel, 1)
    return obj


def grip(ctx, pieces, material):
    """The walnut grip: a slight swell, a carved band near each end (recesses), flared and softly domed ends; the
    swell is where the fist polishes it."""
    u = ctx.unit
    g = pieces["Grip"][0]
    half, r = g["size"][0] * u / 2, g["size"][1] * u / 2
    y = g["cf"]["pos"][1] * u
    prof = [(0, y + half), (r * 0.5, y + half), (r * 0.86, y + half * 0.97),
            (r * 0.96, y + half * 0.8), (r * 0.9, y + half * 0.76), (r * 0.96, y + half * 0.72),
            (r * 1.04, y + half * 0.15), (r * 1.04, y - half * 0.15),
            (r * 0.96, y - half * 0.72), (r * 0.9, y - half * 0.76), (r * 0.96, y - half * 0.8),
            (r * 0.86, y - half * 0.97), (r * 0.5, y - half), (0, y - half)]

    def m(c):
        rr = math.hypot(c.x, c.y)
        if rr < r * 0.93 and abs(abs(c.z - y) - half * 0.76) < half * 0.05:
            return -1.0
        return 0.5 * smoothstep(half * 0.6, 0.0, abs(c.z - y))
    return turned("Grip", prof, material, bevel=r * 0.03, mask=m)


def collar(ctx, pieces, material):
    """The brass collar: a domed top, a fine bead, a waist; its shoulder rubbed."""
    u = ctx.unit
    c = pieces["Collar"][0]
    h, r, y = c["size"][0] * u / 2, c["size"][1] * u / 2, c["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.72, y + h), (r * 0.9, y + h * 0.75), (r, y + h * 0.35), (r, y + h * 0.05),
            (r * 0.94, y - h * 0.05), (r * 0.94, y - h * 0.25), (r * 0.99, y - h * 0.35), (r * 0.99, y - h * 0.6),
            (r * 0.9, y - h * 0.9), (r * 0.8, y - h), (0, y - h)]

    def m(cv):
        rr = math.hypot(cv.x, cv.y)
        if rr > r * 0.975 and cv.z > y:
            return 0.8
        return -0.8 if abs(rr - r * 0.94) < r * 0.01 else 0.0
    return turned("Collar", prof, material, bevel=r * 0.02, mask=m)


def tip(ctx, pieces, material, name="Tip"):
    """The brass tip: a rounded acorn with a fine collar line; its point worn bright."""
    u = ctx.unit
    t = pieces["Tip"][0]
    h, r, y = t["size"][0] * u / 2, t["size"][1] * u / 2, t["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.62, y + h), (r * 0.66, y + h * 0.82), (r * 0.86, y + h * 0.72), (r, y + h * 0.2),
            (r * 0.96, y - h * 0.4), (r * 0.72, y - h * 0.85), (r * 0.36, y - h), (0, y - h)]
    return turned(name, prof, material, bevel=r * 0.02,
                  mask=lambda c: 0.9 * smoothstep(y, y - h, c.z) - (0.7 if c.z > y + h * 0.7 else 0.0))


def strap_ring(ctx, pieces, material, name="Strap", inner_frac=0.8, segments=48, sides=12):
    """The strap band round the furled canopy: a rounded-rectangle section; its edges rubbed."""
    u = ctx.unit
    s = pieces["Strap"][0]
    outer = (abs(s["cf"]["pos"][0]) + s["size"][0] / 2) * u
    inner = outer * inner_frac
    h, y = s["size"][1] * u / 2, s["cf"]["pos"][1] * u
    mid, t = (outer + inner) / 2, (outer - inner) / 2
    prof = []
    for k in range(sides):
        a = 2 * math.pi * k / sides
        c, sn = math.cos(a), math.sin(a)
        prof.append((mid + t * math.copysign(abs(c) ** 0.5, c), y + h * math.copysign(abs(sn) ** 0.5, sn)))
    obj = geometry.lathe(name, prof, segments=segments, axis="Z", closed=True)
    obj.data.materials.append(material)
    for p in obj.data.polygons:
        p.use_smooth = True
    write_attrs(obj, mask=lambda c: 0.6 if abs(c.z - y) > h * 0.8 else 0.0)
    return obj
