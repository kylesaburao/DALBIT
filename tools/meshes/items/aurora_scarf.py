"""AURORA SCARF (NECK): a silk neckerchief in the northern lights' colours, three glow meshes and no textured mesh.

Same neckerchief form as midnight_velvet_scarf (band, fold, knot at the wearer's left front, two unequal tails), in
silk: smoother and rounder, a lighter drape with wider soft folds, a sheen in the renders. The game colours every piece
(the dump gives each an fx or a Neon finish), so nothing is textured:
  ScarfTeal (glow, glow_finish SilkTeal, fx Drift to SilkRoyal): the band, fold, knot and both tails.
  ScarfRoyalBands (glow, SilkRoyal, Drift to SilkTeal): the two royal silk bands across the tails.
  ScarfVioletBands (glow, VisorEdge, lit Neon): the two lit violet bands across the tails.
The NECK stand stays parts (not modelled). Shapes are modelled in the item frame (Roblox axes, studs) and turned to
Blender axes at the end."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_GLOW

ITEM_ID = "aurora_scarf"
DETAILS = (
    ("tails and bands", (-0.06, -0.25, -0.37), 0.4, 20, 20),
    ("knot", (-0.06, -0.02, -0.33), 0.3, 25, 25),
)

BODY_NAME = "ScarfTeal"
ROYAL_NAME = "ScarfRoyalBands"
VIOLET_NAME = "ScarfVioletBands"

RING_STEPS = 72  # segments round a ring
SECTION_EXPONENT = 2.4  # superellipse exponent of a rolled cloth section (2 = ellipse)
SECTION_POINTS = 10
WAVES = ((4, 0.6, 0.009), (7, 2.1, 0.003))  # (lobes, phase, radial amplitude in studs) of a ring's soft undulation
SAG = 0.025  # studs the band dips at the front under the knot
FRONT_ANGLE = -math.pi / 2  # theta of the wearer's front (-Z)

TAIL_ROWS = (-1, -0.92, -0.8, -0.64, -0.46, -0.26, -0.06, 0.14, 0.34, 0.54, 0.72, 0.86, 0.95, 1.0)  # length samples
TAIL_COLS = (-1, -0.92, -0.75, -0.58, -0.4, -0.2, 0, 0.2, 0.4, 0.58, 0.75, 0.92, 1)  # width samples
TAIL_THICKNESS = 0.03  # studs, from the dumped tail sheet (0.015 units) times the unit
TAIL_TOP_WIDTH = 0.5  # the width fraction left where a tail is gathered into the knot
TAIL_GATHER = 0.35  # the part of a tail's length (from the knot) over which it widens to full width
TAIL_CURL = 0.012  # studs the tail's side edges lift
TAIL_FOLDS = (0.9, 0.014)  # (soft folds across the width, their depth in studs)
TAIL_WAVE = 0.03  # studs of the S-fold along a tail
TAIL_TWIST = (0.12, -0.15)  # radians a tail turns along its length, long then short
BAND_THICK = 0.012  # studs a band stands proud of the tail on each face
BAND_WIDEN = 1.03  # a band is a little wider than the tail it wraps


BAND_ROWS = 6


def _wave(theta):
    return sum(a * math.sin(n * theta + ph) for n, ph, a in WAVES)


def _sag(theta):
    return SAG * max(0.0, math.cos(theta - FRONT_ANGLE)) ** 4


def _section(hu, hv, k):
    """Point k of a rounded-rectangle section, half-sizes hu (radial) and hv (vertical)."""
    a = 2 * math.pi * k / SECTION_POINTS
    c, s = math.cos(a), math.sin(a)
    e = 2.0 / SECTION_EXPONENT
    return hu * math.copysign(abs(c) ** e, c), hv * math.copysign(abs(s) ** e, s)


def _ring_centre(R, y, theta, breathing):
    r = R + _wave(theta + breathing)
    return r * math.cos(theta), y - _sag(theta), r * math.sin(theta), r


def _grid(bm, rows, close_cols):
    """Faces between consecutive rows of vertex lists; close_cols wraps each row, and the last row joins the first."""
    n_rows = len(rows)
    for i in range(n_rows):
        j = (i + 1) % n_rows
        for k in range(len(rows[i]) - (0 if close_cols else 1)):
            k2 = (k + 1) % len(rows[i])
            bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))


def _to_object(name, bm, material):
    """A Blender-axes object from a bmesh built in Roblox axes."""
    for v in bm.verts:
        v.co = frames.to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def _ring(bm, R, y, hu, hv, breathing, height_wobble=0.06):
    rows = []
    for i in range(RING_STEPS):
        th = 2 * math.pi * i / RING_STEPS
        cx, cy, cz, _ = _ring_centre(R, y, th, breathing)
        out = mathutils.Vector((math.cos(th), 0, math.sin(th)))
        h = hv * (1 + height_wobble * math.sin(7 * th + breathing))
        row = []
        for k in range(SECTION_POINTS):
            du, dv = _section(hu, h, k)
            p = mathutils.Vector((cx, cy + dv, cz)) + out * du
            row.append(bm.verts.new(p))
        rows.append(row)
    _grid(bm, rows, True)


def _grid_open(bm, rows):
    for i in range(len(rows) - 1):
        for k in range(len(rows[i])):
            k2 = (k + 1) % len(rows[i])
            bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k2], rows[i][k2]))


class Tail:
    """A tail sheet from its dumped piece: surface(s, t) with s along its length (-1 knot end .. +1 free end) and t
    across its width, in Roblox studs, with a curl across, an S-fold along and a slow twist."""

    def __init__(self, ctx, piece, twist):
        m = frames.cf_matrix(piece["cf"], ctx.unit)
        self.c = m.translation.copy()
        self.L = m.col[0].xyz.normalized()
        self.N = m.col[1].xyz.normalized()
        self.W = m.col[2].xyz.normalized()
        sx, _, sz = ctx.studs(piece["size"])
        self.hl, self.hw = sx / 2, sz / 2
        self.twist = twist

    def surface(self, s, t):
        width = self.hw * (TAIL_TOP_WIDTH + (1 - TAIL_TOP_WIDTH) * min(1.0, (s + 1) / (2 * TAIL_GATHER)))
        ang = self.twist * s
        w_dir = self.W * math.cos(ang) + self.N * math.sin(ang)
        n_dir = self.N * math.cos(ang) - self.W * math.sin(ang)
        out = (TAIL_WAVE * math.sin(math.pi * (s + 1) * 1.1 + 0.4) + TAIL_CURL * (t * t - 0.4)
               + TAIL_FOLDS[1] * math.sin(TAIL_FOLDS[0] * math.pi * t + 2.0 * s) * min(1.0, (s + 1) / 0.8))
        return self.c + self.L * (s * self.hl) + w_dir * (t * width) + n_dir * out, n_dir

    def cloth(self, name, material):
        bm = bmesh.new()
        rows = [[bm.verts.new(self.surface(s, t)[0]) for t in TAIL_COLS] for s in TAIL_ROWS]
        _grid_open(bm, rows)
        obj = _to_object(name, bm, material)
        sol = obj.modifiers.new("Solidify", "SOLIDIFY")
        sol.thickness = TAIL_THICKNESS
        sol.offset = 0.0
        sol.use_rim = True
        obj.modifiers.new("Subsurf", "SUBSURF").levels = 1
        return obj

    def band(self, name, s0, s1, material):
        """A sheet wrapping the tail between length fractions s0 and s1, standing proud of both faces."""
        bm = bmesh.new()
        rows = []
        for i in range(BAND_ROWS + 1):
            s = s0 + (s1 - s0) * i / BAND_ROWS
            row = []
            for t in TAIL_COLS:
                p, _ = self.surface(s, t * BAND_WIDEN)
                row.append(bm.verts.new(p))
            rows.append(row)
        _grid_open(bm, rows)
        obj = _to_object(name, bm, material)
        sol = obj.modifiers.new("Solidify", "SOLIDIFY")
        sol.thickness = TAIL_THICKNESS + 2 * BAND_THICK
        sol.offset = 0.0
        sol.use_rim = True
        obj.modifiers.new("Subsurf", "SUBSURF").levels = 1
        return obj


def _knot(bm, centre, radii):
    """A tied knot: a bulge wrapped by slanting cloth bands (ridges and grooves round it), squeezed where the tails
    come out of its underside."""
    seg, rings = 24, 14
    verts = []
    for j in range(1, rings):
        pol = math.pi * j / rings
        row = []
        for i in range(seg):
            az = 2 * math.pi * i / seg
            wrap = 1 + 0.09 * math.sin(3 * pol * 2 + az * 1.0)  # slanting wrap bands
            belly = 1 - 0.18 * max(0.0, (pol / math.pi - 0.6) / 0.4) ** 2  # narrower toward the tails
            d = mathutils.Vector((math.sin(pol) * math.cos(az), math.cos(pol), math.sin(pol) * math.sin(az)))
            row.append(bm.verts.new(centre + mathutils.Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2]))
                                    * wrap * belly))
        verts.append(row)
    _grid_open(bm, verts)
    top = bm.verts.new(centre + mathutils.Vector((0, radii[1] * 0.97, 0)))
    bot = bm.verts.new(centre - mathutils.Vector((0, radii[1] * 0.8, 0)))
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((top, verts[0][j], verts[0][i]))
        bm.faces.new((bot, verts[-1][i], verts[-1][j]))


SHEEN_WEIGHT, SHEEN_ROUGHNESS, SHEEN_TINT = 0.5, 0.3, 0.5
GLOW_LIFT = 0.35  # render-only emission of the drifting silk, in its own colour, so it reads as game-coloured  # render-only grazing lift: neutral grey, no new hue
# render-only suns (strength, elevation deg, azimuth deg): world-fixed, so every turnaround view gets some rim and fill
RENDER_LIGHTS = ((2.0, 55, 200), (1.5, 35, 90), (1.2, 35, 290), (1.0, 20, 0))


def _sheen(mat):
    b = materials.principled(mat)
    b.inputs["Sheen Weight"].default_value = SHEEN_WEIGHT
    b.inputs["Sheen Roughness"].default_value = SHEEN_ROUGHNESS
    t = SHEEN_TINT
    b.inputs["Sheen Tint"].default_value = (t, t, t, 1.0)


def _render_lights():
    """Soft cool lights in the scene only for the renders: they are not returned, so they are never exported."""
    for i, (strength, elev, az) in enumerate(RENDER_LIGHTS):
        data = bpy.data.lights.new("AuroraRim%d" % i, "SUN")
        data.energy = strength
        data.angle = math.radians(30)
        data.color = (0.8, 0.88, 1.0)
        light = bpy.data.objects.new("AuroraRim%d" % i, data)
        bpy.context.collection.objects.link(light)
        light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))


def _lift(mat):
    b = materials.principled(mat)
    b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value
    b.inputs["Emission Strength"].default_value = GLOW_LIFT


def _band_s(tail, centre, half):
    """The length-fraction range of a dumped band piece (its centre and its extent along the tail)."""
    s = 2 * float(mathutils.Vector(centre - tail.c).dot(tail.L)) / (2 * tail.hl)
    h = half / tail.hl
    return s - h, s + h


def build(ctx):
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    u = ctx.unit
    band, fold, knot = pieces["Band"][0], pieces["Fold"][0], pieces["Knot"][0]
    band_r = abs(band["cf"]["pos"][0]) * u
    fold_r = abs(fold["cf"]["pos"][0]) * u
    band_y, band_h = band["cf"]["pos"][1] * u, band["size"][1] * u / 2
    fold_y, fold_h = fold["cf"]["pos"][1] * u, fold["size"][1] * u / 2
    band_t, fold_t = band["size"][0] * u / 2, fold["size"][0] * u / 2

    teal_f, royal_f, violet_f = band["finish"], band["fxTo"], pieces["TailBand"][-1]["finish"]
    teal_mat = ctx.material(teal_f)
    royal_mat = ctx.material(royal_f)
    violet_mat = ctx.material(violet_f)
    for m in (teal_mat, royal_mat):
        _sheen(m)
        _lift(m)
    _render_lights()

    bm = bmesh.new()
    _ring(bm, band_r, band_y, band_t, band_h, 0.0, height_wobble=0.04)
    _ring(bm, fold_r, fold_y, fold_t, fold_h, 1.7, height_wobble=0.07)
    kc = mathutils.Vector(ctx.studs(knot["cf"]["pos"]))
    kr = knot["size"][0] * u / 2
    _knot(bm, kc, (kr * 1.3, kr * 1.2, kr * 1.2))
    body = _to_object(BODY_NAME + "Body", bm, teal_mat)
    tails = [Tail(ctx, pieces["TailLong"][0], TAIL_TWIST[0]), Tail(ctx, pieces["TailShort"][0], TAIL_TWIST[1])]
    sheets = [t.cloth("T%d" % i, teal_mat) for i, t in enumerate(tails)]
    body_mesh = geometry.join(BODY_NAME, [body] + sheets)

    def tail_for(piece):
        pos = mathutils.Vector(ctx.studs(piece["cf"]["pos"]))
        return min(tails, key=lambda t: (t.c - pos).length)

    groups = {royal_f: [], violet_f: []}
    for i, p in enumerate(pieces["TailBand"]):
        t = tail_for(p)
        pos = mathutils.Vector(ctx.studs(p["cf"]["pos"]))
        sx, sy, sz = ctx.studs(p["size"])
        s0, s1 = _band_s(t, pos, sz / 2)  # a band's Z is its extent along the tail
        groups[p["finish"]].append(t.band("B%d" % i, s0, s1, royal_mat if p["finish"] == royal_f else violet_mat))
    royal = geometry.join(ROYAL_NAME, groups[royal_f])
    violet = geometry.join(VIOLET_NAME, groups[violet_f])
    for o in (body_mesh, royal, violet):
        for p in o.data.polygons:
            p.use_smooth = True
        w = o.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        w.keep_sharp = True
    return [
        ctx.tag(body_mesh, KIND_GLOW, glow_finish=teal_f),
        ctx.tag(royal, KIND_GLOW, glow_finish=royal_f),
        ctx.tag(violet, KIND_GLOW, glow_finish=violet_f),
    ]
