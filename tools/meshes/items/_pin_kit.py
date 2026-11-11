"""Shared by the pin group (the PIN pins, the POCKET square and the norigae charm): the pin frame, solids spun round a
convex polygon, per-corner masks written from the geometry, and finish materials whose variation the bake carries.

Masks: an item writes a colour attribute (MASK, corner domain) after joining its mesh, one value per channel:
  R polish  (1 on polished faces and crisp edges: brighter, smoother)
  G cavity  (1 in recesses: darker, rougher; the patina or grime that collects there)
  B brushed (1 on brushed or satin faces: directional fine lines, rougher)
The finish materials read it through an Attribute node, so the EEVEE turnaround and the Cycles bake see the same thing.
Every colour is the finish's own (from the dump) times a value factor: variation stays in the finish's hue.
"""
import math

import bmesh
import bpy
import mathutils

from lib import geometry, materials

# pin frame (a, b, c) -> Blender world: a = -item x (the viewer's right), b = item y, c = -item z (toward the viewer)
PIN_TO_BLENDER = mathutils.Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
MASK = "Mask"
SILK_ROUGH = 0.42  # silk's broad satin sheen (the pocket square and the norigae's cords and tassel)
BRUSH_BUMP_DISTANCE = 0.0003  # studs: brush lines are fine, so their relief is shallow (deeper ones bake garbage)


def piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


# ---------------------------------------------------------------- geometry

def regular_polygon(n, apothem, phase=0.0):
    """A regular n-gon (CCW) of the given apothem, its first corner at angle `phase`."""
    corner = apothem / math.cos(math.pi / n)
    return [(corner * math.cos(phase + 2 * math.pi * k / n), corner * math.sin(phase + 2 * math.pi * k / n))
            for k in range(n)]


def offset_polygon(poly, d):
    """A convex CCW polygon moved out by d (in by -d) along its edges' normals, its corners staying mitred."""
    n = len(poly)
    out = []
    for i in range(n):
        p0, p1, p2 = (mathutils.Vector(poly[(i - 1) % n]), mathutils.Vector(poly[i]), mathutils.Vector(poly[(i + 1) % n]))
        e0, e1 = (p1 - p0).normalized(), (p2 - p1).normalized()
        n0, n1 = mathutils.Vector((e0.y, -e0.x)), mathutils.Vector((e1.y, -e1.x))
        out.append(tuple(p1 + (n0 + n1) * (d / (1 + n0.dot(n1)))))
    return out


def clip_convex(poly, clip):
    """The part of convex polygon `poly` inside convex CCW polygon `clip` (Sutherland-Hodgman)."""
    def inside(p, a, b):
        return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) >= 0

    def cut(p, q, a, b):
        x1, y1, x2, y2 = p[0], p[1], q[0], q[1]
        x3, y3, x4, y4 = a[0], a[1], b[0], b[1]
        den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
        t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
        return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))

    out = list(poly)
    for i in range(len(clip)):
        a, b = clip[i], clip[(i + 1) % len(clip)]
        src, out = out, []
        for j in range(len(src)):
            p, q = src[j], src[(j + 1) % len(src)]
            if inside(q, a, b):
                if not inside(p, a, b):
                    out.append(cut(p, q, a, b))
                out.append(q)
            elif inside(p, a, b):
                out.append(cut(p, q, a, b))
    return out


def poly_solid(name, poly, profile, scale, closed=False):
    """Spins a profile [(offset, c)] round a convex CCW polygon (pin frame, item units): each point is the polygon
    moved out by `offset` at height c; offset None is the polygon's centre (a single vertex). Open profiles are capped
    by their first and last rings; `closed` joins the last ring back to the first (a frame). Corners stay mitred, as
    cut metal shows them. Returns an object in the pin frame, studs (scale = studs per item unit)."""
    bm = bmesh.new()
    cx = sum(p[0] for p in poly) / len(poly)
    cy = sum(p[1] for p in poly) / len(poly)
    rings = []
    for off, c in profile:
        if off is None:
            rings.append([bm.verts.new((cx * scale, cy * scale, c * scale))] * len(poly))
        else:
            rings.append([bm.verts.new((x * scale, y * scale, c * scale)) for x, y in offset_polygon(poly, off)])
    n = len(poly)
    pairs = list(zip(rings, rings[1:] + ([rings[0]] if closed else [])))
    for r0, r1 in pairs:
        for k in range(n):
            quad = list(dict.fromkeys((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k])))
            if len(quad) >= 3:
                bm.faces.new(quad)
    if not closed:
        for ring, rev in ((rings[0], True), (rings[-1], False)):
            if len(set(ring)) == n:
                bm.faces.new(ring[::-1] if rev else ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return geometry._object(name, bm)


def to_studs_object(name, bm, scale):
    """An object from a bmesh authored in the pin frame in item units."""
    for v in bm.verts:
        v.co = v.co * scale
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return geometry._object(name, bm)


# ---------------------------------------------------------------- masks

def write_mask(obj, fn, unit, frame=None, per_vertex=None):
    """Writes MASK (corner domain) from fn(corner, centre, normal, material_index[, vertex value]) -> (polish,
    cavity, brushed). corner is the face corner's position, centre the face's centre (decide crisp regions such as a
    groove by it, so the value doesn't bleed across a neighbouring face), normal the face's; all in the pin frame
    (a, b, c), item units, or in `frame` (a 4x4 from that frame to Blender, such as the item frame's frames.P4).
    per_vertex (a list by vertex index, such as vertex_curvature's) is passed as the fifth argument. Called on the
    final joined mesh, whose vertices are in Blender axes, studs (unit = studs per item unit)."""
    mesh = obj.data
    attr = mesh.color_attributes.get(MASK) or mesh.color_attributes.new(MASK, "FLOAT_COLOR", "CORNER")
    data = attr.data
    inv = (frame or PIN_TO_BLENDER).to_3x3().inverted()
    for poly in mesh.polygons:
        centre = inv @ poly.center / unit
        normal = inv @ poly.normal
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            co = inv @ mesh.vertices[vi].co / unit
            args = (co, centre, normal, poly.material_index) + ((per_vertex[vi],) if per_vertex is not None else ())
            r, g, b = fn(*args)
            data[li].color = (r, g, b, 1.0)
    return attr


def vertex_curvature(obj, rings=2):
    """Per vertex, how far it stands out of (positive: a crest) or sinks into (negative: a trough) its neighbourhood,
    along its normal, over the mean edge length: a discrete mean curvature, smoothed over `rings` neighbour rings."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    vals = []
    for v in bm.verts:
        nb = [e.other_vert(v) for e in v.link_edges]
        if not nb:
            vals.append(0.0)
            continue
        mean = sum((u.co for u in nb), mathutils.Vector()) / len(nb)
        span = sum((u.co - v.co).length for u in nb) / len(nb)
        vals.append((v.co - mean).dot(v.normal) / max(span, 1e-9))
    for _ in range(rings):
        vals = [(vals[v.index] + sum(vals[e.other_vert(v).index] for e in v.link_edges)) / (1 + len(v.link_edges))
                for v in bm.verts]
    bm.free()
    return vals


def hex_apothem(a, b, n=6, phase=0.0):
    """The apothem of the regular n-gon (first corner at `phase`) through point (a, b)."""
    return max(a * math.cos(phase + math.pi / n * (2 * k + 1)) + b * math.sin(phase + math.pi / n * (2 * k + 1))
               for k in range(n))


def smoothstep(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- materials

class Tree:
    """A small node-graph builder over one material."""

    def __init__(self, mat):
        self.mat = mat
        self.nt = mat.node_tree
        self.bsdf = materials.principled(mat)

    def node(self, kind, **inputs):
        n = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            self.set(n.inputs[k], v)
        return n

    def set(self, socket, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.nt.links.new(v, socket)
        else:
            socket.default_value = v

    def math(self, op, a, b=0.0, clamp=False):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        self.set(n.inputs[0], a)
        self.set(n.inputs[1], b)
        return n.outputs[0]

    def mask(self):
        """(polish, cavity, brushed) sockets from the MASK attribute."""
        a = self.node("ShaderNodeAttribute")
        a.attribute_name = MASK
        sep = self.node("ShaderNodeSeparateColor")
        self.set(sep.inputs["Color"], a.outputs["Color"])
        return sep.outputs[0], sep.outputs[1], sep.outputs[2]

    def coords(self, scale):
        """Object-space coordinates (studs) scaled per axis (Blender axes)."""
        tc = self.node("ShaderNodeTexCoord")
        mp = self.node("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        self.set(mp.inputs["Vector"], tc.outputs["Object"])
        return mp.outputs["Vector"]

    def noise(self, scale, detail=4.0, rough=0.5, vector=None):
        """Noise Fac (about 0.5 +- 0.2). scale: a number (studs^-1) or an (x, y, z) per-axis scale."""
        sc = scale if isinstance(scale, (tuple, list)) else (scale,) * 3
        n = self.node("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        self.set(n.inputs["Vector"], vector if vector is not None else self.coords(sc))
        return n.outputs["Fac"]

    def remap(self, x, lo, hi, from_lo=0.3, from_hi=0.7):
        n = self.node("ShaderNodeMapRange")
        n.inputs["From Min"].default_value = from_lo
        n.inputs["From Max"].default_value = from_hi
        self.set(n.inputs["To Min"], lo)
        self.set(n.inputs["To Max"], hi)
        self.set(n.inputs["Value"], x)
        return n.outputs["Result"]

    def lerp(self, a, b, t):
        """a + (b - a) * t for scalars (sockets or numbers)."""
        return self.math("ADD", a, self.math("MULTIPLY", self.math("SUBTRACT", b, a), t))

    def tint(self, rgba, factor):
        """The colour times a scalar factor socket: the same hue, a different value."""
        m = self.node("ShaderNodeMix")
        m.data_type = "RGBA"
        m.blend_type = "MULTIPLY"
        m.inputs["Factor"].default_value = 1.0
        m.inputs["A"].default_value = rgba
        c = self.node("ShaderNodeCombineColor")
        for i in range(3):
            self.set(c.inputs[i], factor)
        self.set(m.inputs["B"], c.outputs["Color"])
        return m.outputs["Result"]

    def mix_rgb(self, a, b, t):
        m = self.node("ShaderNodeMix")
        m.data_type = "RGBA"
        self.set(m.inputs["Factor"], t)
        self.set(m.inputs["A"], a)
        self.set(m.inputs["B"], b)
        return m.outputs["Result"]

    def bump(self, height, strength, distance):
        b = self.node("ShaderNodeBump")
        b.inputs["Strength"].default_value = strength
        b.inputs["Distance"].default_value = distance
        self.set(b.inputs["Height"], height)
        if self.bsdf.inputs["Normal"].is_linked:
            self.set(b.inputs["Normal"], self.bsdf.inputs["Normal"].links[0].from_socket)
        self.set(self.bsdf.inputs["Normal"], b.outputs["Normal"])


def object_ab(t):
    """(a, b) sockets of the pin frame from object coordinates (studs): a = -Blender x, b = Blender z."""
    tc = t.node("ShaderNodeTexCoord")
    sep = t.node("ShaderNodeSeparateXYZ")
    t.set(sep.inputs["Vector"], tc.outputs["Object"])
    return t.math("MULTIPLY", sep.outputs["X"], -1.0), sep.outputs["Z"]


def rect_mitre(t, hx, hy, line):
    """For a rectangular frame whose inner edge has half extents (hx, hy) studs: (side, seam) sockets. side is 1 on
    the side bars (beyond the corner mitres), 0 on the top and bottom bars; seam is 1 on the four mitre lines (a line
    `line` = (full, faded) studs from the mitre)."""
    a, b = object_ab(t)
    da = t.math("SUBTRACT", t.math("ABSOLUTE", a), hx)
    db = t.math("SUBTRACT", t.math("ABSOLUTE", b), hy)
    diff = t.math("SUBTRACT", da, db)
    side = t.math("GREATER_THAN", diff, 0.0)
    dist = t.math("MULTIPLY", t.math("ABSOLUTE", diff), 1 / math.sqrt(2))
    on = t.math("GREATER_THAN", t.math("MAXIMUM", da, db), -line[1])
    return side, t.math("MULTIPLY", t.remap(dist, 1.0, 0.0, line[0], line[1]), on)


def finish_copy(ctx, finish, name):
    """A private copy of a finish's material (the cached one is shared by every item in a run)."""
    m = ctx.material(finish).copy()
    m.name = name
    return m


def base_rgba(mat):
    return tuple(materials.principled(mat).inputs["Base Color"].default_value)


def _cavity(t, cavity, extra):
    return t.math("MAXIMUM", cavity, extra(t)) if extra else cavity


def metal_finish(ctx, finish, name, polish_rough=0.10, brushed_rough=0.34, cavity_rough=0.55, cavity_dark=0.55,
                 polish_bright=1.10, mottle=0.06, brush_axis=(1.0, 1.0, 1.0), brush_scale=1600.0, brush_bump=0.0,
                 hammer_bump=0.0, hammer_scale=900.0, extra_cavity=None, lines=None):
    """A metal finish driven by MASK: polished faces brighter and near-mirror, brushed faces satin with fine lines
    (noise stretched along brush_axis's small component), recesses darker and rougher (patina), a low mottle in value
    over all. brush_bump / hammer_bump add relief a normal map carries (0 = none). extra_cavity(tree) -> socket adds
    a procedural recess (a mitre seam) to the mask's. lines(tree) -> socket (about 0.5 +- 0.2) replaces the brush
    lines (a frame brushed along each bar)."""
    mat = finish_copy(ctx, finish, name)
    t = Tree(mat)
    polish, cavity, brushed = t.mask()
    cavity = _cavity(t, cavity, extra_cavity)
    rgba = base_rgba(mat)
    base_rough = t.bsdf.inputs["Roughness"].default_value
    mott = t.remap(t.noise(60.0, detail=3.0), 1.0 - mottle, 1.0 + mottle)
    lines = lines(t) if lines else t.noise(tuple(brush_scale * a for a in brush_axis), detail=2.0)
    value = t.math("MULTIPLY", mott, t.lerp(1.0, polish_bright, polish))
    value = t.math("MULTIPLY", value, t.lerp(1.0, cavity_dark, cavity))
    value = t.math("MULTIPLY", value, t.lerp(1.0, t.remap(lines, 0.94, 1.04), brushed))
    t.set(t.bsdf.inputs["Base Color"], t.tint(rgba, value))
    rough = t.lerp(base_rough, polish_rough, polish)
    rough = t.lerp(rough, t.remap(lines, brushed_rough - 0.08, brushed_rough + 0.08), brushed)
    rough = t.lerp(rough, cavity_rough, cavity)
    t.set(t.bsdf.inputs["Roughness"], rough)
    if brush_bump:
        t.bump(t.math("MULTIPLY", lines, brushed), brush_bump, BRUSH_BUMP_DISTANCE)
    if hammer_bump:
        t.bump(t.noise(hammer_scale, detail=2.0, rough=0.3), hammer_bump, 0.002)
    return mat, t


def enamel_finish(ctx, finish, name, depth=0.12, edge_glow=0.10, mottle=0.04, gloss=0.06, cavity_dark=0.7,
                  polish_bright=1.08, extra_cavity=None):
    """A glass enamel: glossy, its value deepening toward the middle of a cell (MASK brushed channel carries the
    cell's depth, 0 at its metal wall and 1 at its deepest) and lifting at the wall's meniscus, with a faint mottle
    of fired glass. Recesses (cavity) darken; polished faces (crisp chamfers, a cabochon's crown) lift."""
    mat = finish_copy(ctx, finish, name)
    t = Tree(mat)
    polish, cavity, deep = t.mask()
    cavity = _cavity(t, cavity, extra_cavity)
    rgba = base_rgba(mat)
    mott = t.remap(t.noise(90.0, detail=5.0, rough=0.6), 1.0 - mottle, 1.0 + mottle)
    value = t.math("MULTIPLY", mott, t.lerp(1.0 + edge_glow, 1.0 - depth, deep))
    value = t.math("MULTIPLY", value, t.lerp(1.0, polish_bright, polish))
    value = t.math("MULTIPLY", value, t.lerp(1.0, cavity_dark, cavity))
    t.set(t.bsdf.inputs["Base Color"], t.tint(rgba, value))
    t.set(t.bsdf.inputs["Roughness"], t.lerp(gloss, 0.3, cavity))
    return mat, t


def clean_mesh(obj, dist=1e-7):
    """Welds coincident vertices and dissolves zero-area faces (a collapsed ring, a clipped corner's sliver): a
    degenerate face has no tangent frame and bakes garbage into a normal map."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=dist)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def sharpen(obj, angle_deg):
    """Marks edges whose faces meet at more than angle_deg sharp, so a smooth-shaded mesh keeps its crisp facets."""
    limit = math.radians(angle_deg)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > limit:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def radial_lines(t, scale):
    """Concentric fine lines about the pin's axis (a spun or turned finish): noise over the radius (studs^-1)."""
    a, b = object_ab(t)
    r = t.math("SQRT", t.math("ADD", t.math("MULTIPLY", a, a), t.math("MULTIPLY", b, b)))
    v = t.node("ShaderNodeCombineXYZ")
    t.set(v.inputs["X"], t.math("MULTIPLY", r, scale))
    t.set(v.inputs["Y"], 0.37)
    return t.noise(1.0, detail=2.0, vector=v.outputs["Vector"])


def star_bm(bm, centre, outer, inner_ratio, back, wall_top, apex_c, points=5, phase=math.pi / 2):
    """A faceted star (pin frame, item units): a straight wall from back to wall_top, then a pyramid of facets to
    the apex (each arm a ridge)."""
    low, high = [], []
    for k in range(points * 2):
        ang = phase + math.pi * k / points
        r = outer if k % 2 == 0 else outer * inner_ratio
        xy = (centre[0] + r * math.cos(ang), centre[1] + r * math.sin(ang))
        low.append(bm.verts.new((*xy, back)))
        high.append(bm.verts.new((*xy, wall_top)))
    apex = bm.verts.new((centre[0], centre[1], apex_c))
    n = len(low)
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((low[k], low[k2], high[k2], high[k]))
        bm.faces.new((high[k], high[k2], apex))
    bm.faces.new(low[::-1])


def lune_fit(blocks):
    """Outer radius, the hollow's nearest radius on the body side and half the lune's angular span, fitted from its
    dumped blocks (each sits at radius rc with radial width w; the tips are half a block step beyond the end blocks).
    The lune's body is on +a."""
    ang = sorted(math.atan2(b["cf"]["pos"][1], -b["cf"]["pos"][0]) for b in blocks)
    outer = max(math.hypot(*b["cf"]["pos"][:2]) + b["size"][1] / 2 for b in blocks)
    widest = max(blocks, key=lambda b: b["size"][1])
    step = (ang[-1] - ang[0]) / (len(ang) - 1)
    return outer, outer - widest["size"][1], (ang[-1] - ang[0]) / 2 + step / 2


def lune_bm(bm, outer, inner_near, half_span, base, section, length_steps=64, width_steps=12, grow=0.0, cols=None):
    """A true lune (the outer circle's arc against an inner circle through the same tips) into bm, pin frame, item
    units: a flat base at c = base and a top given by section(t, w) -> height above base, t 0..1 across from the outer
    edge to the inner, w the lune's local width. grow widens it outward by that much all round (negative: a cell
    inside a setting's wall). cols(w) -> the across fractions t of one row (the same count for every w; default
    width_steps + 1, closer toward the edges). Returns the grid rows (tips are single points)."""
    tx, ty = outer * math.cos(half_span), outer * math.sin(half_span)
    m = (tx * tx + ty * ty - inner_near * inner_near) / (2 * (inner_near - tx))  # the inner circle's centre is (-m, 0)
    R, r_in = outer + grow, inner_near + m - grow
    x = (r_in * r_in - R * R - m * m) / (2 * m)  # where the grown circles meet: the tips
    y = math.sqrt(max(R * R - x * x, 0.0))
    half, inner_span = math.atan2(y, x), math.atan2(y, x + m)
    if cols is None:
        def cols(w):
            return [(1 - math.cos(math.pi * j / width_steps)) / 2 for j in range(width_steps + 1)]
    ncol = len(cols(1.0))
    rows = []
    for k in range(length_steps + 1):
        f = k / length_steps * 2 - 1
        o = (R * math.cos(f * half), R * math.sin(f * half))
        i = (-m + r_in * math.cos(f * inner_span), r_in * math.sin(f * inner_span))
        if k in (0, length_steps):
            rows.append([bm.verts.new((o[0], o[1], base))] * ncol)
            continue
        w = math.hypot(i[0] - o[0], i[1] - o[1])
        row = []
        for t in cols(w):
            row.append(bm.verts.new((o[0] + (i[0] - o[0]) * t, o[1] + (i[1] - o[1]) * t, base + section(t, w))))
        rows.append(row)
    width_steps = ncol - 1
    for k in range(length_steps):
        for j in range(width_steps):
            bm.faces.new(list(dict.fromkeys((rows[k][j], rows[k + 1][j], rows[k + 1][j + 1], rows[k][j + 1]))))
    bm.faces.new([rows[k][0] for k in range(length_steps + 1)] +
                 [rows[k][width_steps] for k in range(length_steps - 1, 0, -1)])
    return rows


def silk_finish(ctx, finish, name, sheen=0.14, fold_dark=0.30, drift=0.06, weave_scale=110.0, weave_bump=0.18,
                rough=SILK_ROUGH, threads=None):
    """Silk driven by MASK: R crest (a fold's ridge: lighter, the sheen the bake keeps) and G trough (a fold's
    hollow: deeper), a slow drift in value, and a fine twill (diagonal Wave bands, the bump and a whisper of value).
    threads (studs^-1 across, along Blender z) swaps the twill for long parallel fibres (a tassel's strands).
    Roughness is `rough` give or take the weave."""
    mat = finish_copy(ctx, finish, name)
    t = Tree(mat)
    crest, trough, _ = t.mask()
    rgba = base_rgba(mat)
    if threads:
        weave = t.noise((threads, threads, threads / 40.0), detail=2.0)
    else:
        w = t.node("ShaderNodeTexWave")
        w.wave_type = "BANDS"
        w.bands_direction = "DIAGONAL"
        w.inputs["Scale"].default_value = weave_scale
        w.inputs["Distortion"].default_value = 0.6
        t.set(w.inputs["Vector"], t.coords((1.0, 1.0, 1.0)))
        weave = w.outputs["Fac"]
    value = t.remap(t.noise(9.0, detail=2.0), 1.0 - drift, 1.0 + drift)
    value = t.math("MULTIPLY", value, t.remap(weave, 0.99, 1.01, 0.0, 1.0))
    value = t.math("MULTIPLY", value, t.lerp(1.0, 1.0 + sheen, crest))
    value = t.math("MULTIPLY", value, t.lerp(1.0, 1.0 - fold_dark, trough))
    t.set(t.bsdf.inputs["Base Color"], t.tint(rgba, value))
    t.set(t.bsdf.inputs["Roughness"], t.remap(weave, rough - 0.04, rough + 0.04, 0.0, 1.0))
    if weave_bump:
        t.bump(weave, weave_bump, 0.002)
    return mat, t
