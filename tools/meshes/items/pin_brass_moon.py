"""BRASS MOON PIN (PIN slot; "a full moon in brass: a domed disc in a raised rim, three shaded craters").

One mesh, all brass metal: metalness is uniform (a shared swatch); it asks for colour, normal and roughness maps
(1 FBX + 3 PNG + the swatch). The rim is mirror-polished against a frosted moon face, as on a proof coin (roughness);
the face carries a fine frost and a scatter of tiny craterlets too small for geometry (normal); the colour map shades
the craters and soft maria in the BrassShade finish, with a little patina in the step ring and the rim's foot.

Modelled as a solid of revolution (a flat back with a rounded edge, a rolled rim) closed by a heightfield moon face: a
shallow dome with a fine step ring where the Dome part ends, and the three craters as real bowls with raised lips and a
soft apron, so they read at a glance. Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the
viewer (-Z of the item), so the item's x is -a. Every size and place comes from the parts reference pieces (the
dump), in item units, then ctx.studs.
"""
import math

import bmesh

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

from . import _pin_kit as K

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("face and craters", (0.0, 0.0, -0.058), 0.14, 0, 0),
    ("craters, raking", (0.0, 0.0, -0.058), 0.12, 30, 30),
    ("rim, three-quarter", (0.03, 0.03, -0.056), 0.07, 50, 35),
)

ITEM_ID = "pin_brass_moon"
MESH_NAME = "BrassMoonPin"
FINISH_BODY, FINISH_SHADE = "Brass", "BrassShade"
PIECE_MOON, PIECE_DOME, PIECE_RIM, PIECE_CRATER = "Moon", "Dome", "Rim", "Crater"

SEGMENTS = 112  # round the moon, shared by the body and the face so their seam welds
FACE_RINGS = 30  # the face's rings, centre to rim (plus three at the step ring)
FACE_RISE = 0.0045  # the face's centre stands this high above its edge (item units)
RIM_ROUND_STEPS = 6
CORNER_ROUND = 0.0014  # the back edge's rounding
GROOVE_WIDTH = 0.0016  # the fine step ring where the Dome part ends
GROOVE_DEPTH = 0.0008
CRATER_DEPTH = 0.0026  # a crater's floor below the face (item units)
CRATER_LIP = 0.0007  # its raised lip
LIP_WIDTH = 0.20  # the lip's width, as a fraction of the crater's radius
APRON = 0.6  # the lip's outer fall, as a fraction of the radius
CRATERLET_SCALE = 95.0  # studs^-1: Voronoi cells of the face's craterlets
FROST_SCALE = 420.0  # studs^-1: the face's frost grain
WELD = 1e-6  # studs: the body's and the face's seam vertices merge within this


class _Dims:
    """The moon's measures, item units, read from the reference pieces."""

    def __init__(self, ctx):
        moon = K.piece(ctx, PIECE_MOON)[0]
        rims = K.piece(ctx, PIECE_RIM)
        dome = K.piece(ctx, PIECE_DOME)[0]
        self.back = -moon["cf"]["pos"][2] - moon["size"][0] / 2
        ring = math.hypot(*rims[0]["cf"]["pos"][:2])
        self.rim_in, self.rim_out = ring - rims[0]["size"][0] / 2, ring + rims[0]["size"][0] / 2
        self.rim_top = -rims[0]["cf"]["pos"][2] + rims[0]["size"][1] / 2
        self.face_edge = -moon["cf"]["pos"][2] + moon["size"][0] / 2
        self.dome_r = dome["size"][1] / 2
        self.craters = [(-p["cf"]["pos"][0], p["cf"]["pos"][1], p["size"][1] / 2) for p in K.piece(ctx, PIECE_CRATER)]
        self.cap_radius = (self.rim_in ** 2 + FACE_RISE ** 2) / (2 * FACE_RISE)

    def dome_c(self, r):
        return self.face_edge + FACE_RISE - self.cap_radius + math.sqrt(max(self.cap_radius ** 2 - r * r, 0.0))

    def groove(self, r):
        x = abs(r - self.dome_r) / (GROOVE_WIDTH / 2)
        return GROOVE_DEPTH * (1 - x * x) if x < 1 else 0.0

    def crater_q(self, a, b):
        """(q, crater) of the nearest crater in its own radii (q < 1 inside), or (inf, None)."""
        best = (float("inf"), None)
        for cr in self.craters:
            q = math.hypot(a - cr[0], b - cr[1]) / cr[2]
            if q < best[0]:
                best = (q, cr)
        return best

    def crater_h(self, a, b):
        """The craters' relief at (a, b): bowls with a raised lip and a soft apron (summed, each crater's own)."""
        h = 0.0
        for ca, cb, rc in self.craters:
            q = math.hypot(a - ca, b - cb) / rc
            depth = CRATER_DEPTH * min(1.0, rc / 0.011) ** 0.5  # smaller craters are shallower
            if q < 1.0:
                h -= depth * (1 - q * q) ** 1.3
            h += CRATER_LIP * min(1.0, rc / 0.011) ** 0.5 * math.exp(-((q - 1.0) / (LIP_WIDTH if q < 1 else APRON)) ** 2)
        return h

    def face_c(self, a, b):
        r = math.hypot(a, b)
        return self.dome_c(r) - self.groove(r) + self.crater_h(a, b)


def _body(ctx, d):
    """The solid of revolution from the back's centre round the rim, ending at the face's edge."""
    prof = [(0.0, d.back)]
    for i in range(4):
        ang = math.pi / 2 * i / 3
        prof.append((d.rim_out - CORNER_ROUND + CORNER_ROUND * math.sin(ang),
                     d.back + CORNER_ROUND - CORNER_ROUND * math.cos(ang)))
    half = (d.rim_out - d.rim_in) / 2
    shoulder = d.rim_top - half
    prof.append((d.rim_out, shoulder))
    mid = (d.rim_out + d.rim_in) / 2
    for i in range(1, RIM_ROUND_STEPS):
        ang = math.pi * i / RIM_ROUND_STEPS
        prof.append((mid + half * math.cos(ang), shoulder + half * math.sin(ang)))
    prof += [(d.rim_in, shoulder), (d.rim_in, d.face_c(d.rim_in, 0.0))]
    s = ctx.studs
    return geometry.lathe("Body", [(s(r), s(c)) for r, c in prof], segments=SEGMENTS)


def _face(ctx, d):
    """The moon face: a polar grid (rings closer at the step ring) displaced by face_c; its outer ring meets the
    body's last ring."""
    radii = [d.rim_in * i / FACE_RINGS for i in range(1, FACE_RINGS + 1)]
    radii += [d.dome_r - GROOVE_WIDTH / 2, d.dome_r, d.dome_r + GROOVE_WIDTH / 2]
    radii = sorted(set(round(r, 7) for r in radii if 0 < r <= d.rim_in))
    bm = bmesh.new()
    centre = bm.verts.new((0.0, 0.0, d.face_c(0.0, 0.0)))
    rows = []
    for r in radii:
        row = []
        for k in range(SEGMENTS):
            ang = 2 * math.pi * k / SEGMENTS
            a, b = r * math.cos(ang), r * math.sin(ang)
            row.append(bm.verts.new((a, b, d.face_c(a, b))))
        rows.append(row)
    for k in range(SEGMENTS):
        bm.faces.new((centre, rows[0][k], rows[0][(k + 1) % SEGMENTS]))
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(SEGMENTS):
            k2 = (k + 1) % SEGMENTS
            bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
    return K.to_studs_object("Face", bm, ctx.unit)


def _mask(d):
    def fn(co, centre, normal, slot):
        r = math.hypot(co.x, co.y)
        if r > d.rim_in - 1e-5 and centre.z > d.face_edge - 0.002 and normal.z > -0.5:
            return 1.0, 0.0, 0.0  # the rim: mirror
        if normal.z < -0.5 or centre.z < d.face_edge - 0.002:
            return 0.3, 0.0, 0.0  # the back and the outer wall: plain turned brass, no frost
        q, cr = d.crater_q(co.x, co.y)
        shade = 1.0 - K.smoothstep(0.75, 1.02, q)  # the crater's bowl, faded over its lip
        groove = 1.0 - min(abs(r - d.dome_r) / GROOVE_WIDTH, 1.0)
        foot = K.smoothstep(d.rim_in - 0.004, d.rim_in, r)
        lip = math.exp(-((q - 1.0) / 0.12) ** 2) if cr else 0.0
        return 0.5 * lip, max(shade, 0.7 * groove, 0.5 * foot), 1.0
    return fn


def _material(ctx):
    """Brass driven by MASK: R polish (mirror rim, bright crater lips), G shade (crater bowls, step ring, the rim's
    foot: toward the BrassShade finish, rougher), B frost (the face: satin, soft maria in BrassShade, fine frost and
    tiny craterlets in the bump)."""
    mat = K.finish_copy(ctx, FINISH_BODY, "BrassMoonBrass")
    t = K.Tree(mat)
    polish, shade, frost = t.mask()
    body = K.base_rgba(mat)
    dark = K.base_rgba(ctx.material(FINISH_SHADE))
    maria = t.math("MULTIPLY", t.remap(t.noise(28.0, detail=4.0, rough=0.55), 0.0, 0.55, 0.42, 0.62), frost)
    amount = t.math("MAXIMUM", t.math("MULTIPLY", shade, 0.9), maria)
    col = t.mix_rgb(body, dark, amount)
    value = t.math("MULTIPLY", t.remap(t.noise(140.0, detail=3.0), 0.96, 1.04), t.lerp(1.0, 1.10, polish))
    m = t.node("ShaderNodeMix")
    m.data_type = "RGBA"
    m.blend_type = "MULTIPLY"
    m.inputs["Factor"].default_value = 1.0
    t.set(m.inputs["A"], col)
    c = t.node("ShaderNodeCombineColor")
    for i in range(3):
        t.set(c.inputs[i], value)
    t.set(m.inputs["B"], c.outputs["Color"])
    t.set(t.bsdf.inputs["Base Color"], m.outputs["Result"])
    base_rough = t.bsdf.inputs["Roughness"].default_value
    rough = t.lerp(base_rough, t.remap(t.noise(400.0, detail=2.0), 0.40, 0.50), frost)
    rough = t.lerp(rough, 0.55, shade)
    rough = t.lerp(rough, 0.08, polish)
    t.set(t.bsdf.inputs["Roughness"], rough)
    # craterlets: Voronoi cells (about 6 px and up on the baked face), a random third of them sunk into bowls
    vor = t.node("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 1.0
    t.set(vor.inputs["Vector"], t.coords((CRATERLET_SCALE,) * 3))
    bowl = t.remap(vor.outputs["Distance"], 0.0, 1.0, 0.05, 0.32)
    sep = t.node("ShaderNodeSeparateColor")
    t.set(sep.inputs["Color"], vor.outputs["Color"])
    pick = t.math("GREATER_THAN", sep.outputs[0], 0.66)
    craterlets = t.math("SUBTRACT", 1.0, t.math("MULTIPLY", t.math("SUBTRACT", 1.0, bowl), pick))
    grain = t.noise(FROST_SCALE, detail=2.0)
    height = t.math("MULTIPLY", t.math("ADD", craterlets, t.math("MULTIPLY", grain, 0.25)), frost)
    t.bump(height, 0.5, 0.002)
    return mat


def build(ctx):
    d = _Dims(ctx)
    body, face = _body(ctx, d), _face(ctx, d)
    mat = _material(ctx)
    for o in (body, face):
        o.data.materials.append(mat)
        o.matrix_world = K.PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, [body, face])
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD)
    bm.to_mesh(mesh.data)
    bm.free()
    K.clean_mesh(mesh)
    geometry.smooth(mesh)
    K.sharpen(mesh, 60)
    K.write_mask(mesh, _mask(d), ctx.unit)
    metal = materials.SURFACE["Metal"][1]
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal})]
