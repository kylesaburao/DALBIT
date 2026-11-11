"""MIDNIGHT VELVET SCARF (NECK): a black velvet neckerchief with a thin gold edge, two meshes.

VelvetScarf (colour + a baked nap normal; roughness and metalness are uniform swatches): the neck band, the fold under
it, the knot at the wearer's left front and the two unequal tails. ScarfGoldEdge (colour; uniform metalness and
roughness): the piping along the band's top, and the piping and a stitched line at each tail's end. Two meshes instead
of one because gold needs metalness 1 and low roughness while velvet needs 0 and high: one mesh would bake a metalness
and a roughness map too (4 PNGs against 3 here, with one more FBX).

All shapes are modelled in the item frame (Roblox axes, studs) and turned to Blender axes at the end. Placement and
sizes come from the dumped pieces: Band and Fold rings, Knot, TailLong and TailShort (their frames give each tail's
centre, length, width and face direction) and the gold Edge and TailBand pieces."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

ITEM_ID = "midnight_velvet_scarf"
VELVET_NAME = "VelvetScarf"
GOLD_NAME = "ScarfGoldEdge"

RING_STEPS = 96  # segments round a ring
SECTION_EXPONENT = 3.0  # superellipse exponent of a rolled cloth section (2 = ellipse)
SECTION_POINTS = 10
WAVES = ((13, 0.6, 0.0025), (21, 2.1, 0.0015))  # (lobes, phase, radial amplitude in studs) of a ring's soft undulation
SAG = 0.0
NECK_GAP = 0.012  # studs between the neck form and the band's inside
FOLD_OUT = 0.035  # studs the fold ring's centre sits outside the band's, so it tucks under it
TAILS_IN = 0.045  # studs the tails and knot move toward the body with the snugger band  # studs the band dips at the front under the knot
FRONT_ANGLE = -math.pi / 2  # theta of the wearer's front (-Z)

TAIL_ROWS = (-1, -0.92, -0.8, -0.64, -0.46, -0.26, -0.06, 0.14, 0.34, 0.54, 0.72, 0.86, 0.95, 1.0)  # length samples
TAIL_COLS = (-1, -0.92, -0.75, -0.58, -0.4, -0.2, 0, 0.2, 0.4, 0.58, 0.75, 0.92, 1)  # width samples
TAIL_THICKNESS = 0.03  # studs, from the dumped tail sheet (0.015 units) times the unit
TAIL_TOP_WIDTH = 0.5  # the width fraction left where a tail is gathered into the knot
TAIL_GATHER = 0.35  # the part of a tail's length (from the knot) over which it widens to full width
TAIL_CURL = 0.008  # studs the tail's side edges lift
TAIL_FOLDS = (1.1, 0.01)  # (soft folds across the width, their depth in studs)
TAIL_WAVE = 0.018  # studs of the S-fold along a tail
TAIL_TWIST = (0.12, -0.15)  # radians a tail turns along its length, long then short
PIPE_ALONG, PIPE_ACROSS = 0.017, 0.021  # the end piping's half-sizes along the tail and out of its face
STITCH_LIFT = 0.002  # studs the stitched line stands off the face
STITCH_UP = 0.075  # studs from a tail's end to its stitched line
NAP_SCALE, NAP_STRENGTH, NAP_DISTANCE = 160.0, 0.5, 0.01  # velvet nap bump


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


def _ring(bm, R, y, hu, hv, breathing, height_wobble=0.03):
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


def _tube(bm, path, side_up, half_a, half_b, closed, steps=8):
    """An elliptical tube along path (Roblox points); side_up gives, for each point, the unit direction of the half_b
    axis; half_a runs along the tangent-by-up direction."""
    n = len(path)
    rows = []
    for i in range(n):
        a = path[(i - 1) % n] if closed else path[max(i - 1, 0)]
        b = path[(i + 1) % n] if closed else path[min(i + 1, n - 1)]
        t = (b - a).normalized()
        up = side_up[i]
        side = t.cross(up).normalized()
        row = []
        for k in range(steps):
            ang = 2 * math.pi * k / steps
            row.append(bm.verts.new(path[i] + side * (half_a * math.cos(ang)) + up * (half_b * math.sin(ang))))
        rows.append(row)
    _grid(bm, rows, closed) if closed else _grid_open(bm, rows)
    if not closed:
        for row in (rows[0], rows[-1]):
            bm.faces.new(row)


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
        self.c = m.translation.copy() + mathutils.Vector((0, 0, TAILS_IN))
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

    def edge_path(self, s, n=24):
        pts, ups = [], []
        for i in range(n + 1):
            p, nd = self.surface(s, -1 + 2 * i / n)
            pts.append(p)
            ups.append(nd)
        return pts, ups


def _gold_ring_piping(bm, R, y, hv, breathing):
    path, ups = [], []
    for i in range(RING_STEPS):
        th = 2 * math.pi * i / RING_STEPS
        cx, cy, cz, _ = _ring_centre(R, y, th, breathing)
        h = hv * (1 + 0.03 * math.sin(7 * th + breathing))
        path.append(mathutils.Vector((cx, cy + h, cz)))
        ups.append(mathutils.Vector((0, 1, 0)))
    return path, ups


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


# render-only rim sun (strength, elevation deg, azimuth deg): from behind and above, so the silhouette and nap edges read
RENDER_LIGHTS = ((2.2, 50, 200),)


def _render_lights():
    """Soft cool lights in the scene only for the renders: they are not returned, so they are never exported."""
    for i, (strength, elev, az) in enumerate(RENDER_LIGHTS):
        data = bpy.data.lights.new("ScarfRim%d" % i, "SUN")
        data.energy = strength
        data.angle = math.radians(30)
        data.color = (0.8, 0.88, 1.0)
        light = bpy.data.objects.new("ScarfRim%d" % i, data)
        bpy.context.collection.objects.link(light)
        light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))


def build(ctx):
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    u = ctx.unit
    band, fold, knot = pieces["Band"][0], pieces["Fold"][0], pieces["Knot"][0]
    neck = next(p for p in ctx.pieces if p["name"] == "StandNeck")
    neck_r = neck["size"][1] * u / 2  # the neck form's radius (its cylinder's diameter is size.y)
    band_t, fold_t = band["size"][0] * u / 2, fold["size"][0] * u / 2
    band_r = neck_r + NECK_GAP + band_t  # snug: the band's inside just clears the neck
    fold_r = band_r + FOLD_OUT
    band_y, band_h = band["cf"]["pos"][1] * u, band["size"][1] * u / 2
    fold_y, fold_h = fold["cf"]["pos"][1] * u, fold["size"][1] * u / 2
    top_edge_y = band_y + band_h  # the dumped Edge sits on the band's top

    velvet_mat = ctx.material("BlackCloth")
    materials.noise_bump(velvet_mat, scale=NAP_SCALE, strength=NAP_STRENGTH, distance=NAP_DISTANCE)
    gold_mat = ctx.material(pieces["Edge"][0]["finish"])

    _render_lights()

    # ---- velvet
    bm = bmesh.new()
    _ring(bm, band_r, band_y, band_t, band_h, 0.0)
    _ring(bm, fold_r, fold_y, fold_t, fold_h, 1.7, height_wobble=0.05)
    kc = mathutils.Vector(ctx.studs(knot["cf"]["pos"])) + mathutils.Vector((0, 0, TAILS_IN))
    kr = knot["size"][0] * u / 2
    _knot(bm, kc, (kr * 1.3, kr * 1.2, kr * 1.2))
    velvet = _to_object(VELVET_NAME + "Body", bm, velvet_mat)
    tails = [Tail(ctx, pieces["TailLong"][0], TAIL_TWIST[0]), Tail(ctx, pieces["TailShort"][0], TAIL_TWIST[1])]
    sheets = [t.cloth("T%d" % i, velvet_mat) for i, t in enumerate(tails)]
    mesh = geometry.join(VELVET_NAME, [velvet] + sheets)
    # the tails were subdivided when joined; the rings and knot are dense already
    for p in mesh.data.polygons:
        p.use_smooth = True
    w = mesh.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True

    # ---- gold
    bm = bmesh.new()
    path, ups = _gold_ring_piping(bm, band_r - 0.0, band_y, band_h, 0.0)
    _tube(bm, path, ups, PIPE_ALONG * 0.8, PIPE_ACROSS * 0.7, True)
    for t in tails:
        path, ups = t.edge_path(1.0)
        _tube(bm, path, ups, PIPE_ALONG, PIPE_ACROSS, False)
        stitch_s = 1.0 - STITCH_UP / t.hl
        path, ups = t.edge_path(stitch_s)
        path = [p + n * (TAIL_THICKNESS / 2 + STITCH_LIFT) for p, n in zip(path, ups)]
        _tube(bm, path, ups, PIPE_ALONG * 0.4, PIPE_ACROSS * 0.4, False, steps=6)
    gold = _to_object(GOLD_NAME, bm, gold_mat)
    geometry.smooth(gold)

    vel_rough = materials.SURFACE[velvet_mat["roblox_material"]]
    gold_rough = materials.SURFACE[gold_mat["roblox_material"]]
    return [
        ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL),
                uniform={MAP_ROUGHNESS: vel_rough[0], MAP_METALNESS: vel_rough[1]}),
        ctx.tag(gold, KIND_TEXTURED, maps=(MAP_COLOR,),
                uniform={MAP_ROUGHNESS: gold_rough[0], MAP_METALNESS: gold_rough[1]}),
    ]
