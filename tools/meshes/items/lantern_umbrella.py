"""LANTERN UMBRELLA (HAND): a Korean oiled-paper umbrella (jiu-san) furled and carried as a cane, a paper lantern
hanging from its tip on a gold cord. Three meshes.

UmbrellaBody (colour; uniform metalness 0 and a mean roughness): the walnut crook and grip, the furled paper canopy
(folded into many fine pleats that twist slightly down its length, narrowing to the tip) with a bamboo rib lying in each
valley, and the red tassel. UmbrellaMetal (colour; uniform metalness 1 and a mean roughness): the brass collar and tip,
the gold strap that ties the furled paper, the gold cord, and the lantern's cap and base. UmbrellaLantern (glow, finish
SignalGlow): the paper lantern, ribbed in horizontal bands.

The umbrella hangs along the item's Y axis with the grip at the origin, like its parts version. Roblox's Y (up) is
Blender's Z, so every shape that is round about that axis is modelled directly in Blender axes with z = Roblox y; the
crook, which curls in the YZ plane, is built in Roblox axes and turned. Sizes, heights and positions come from the
dumped pieces: Grip, Collar, the five Canopy steps (their centres, lengths and diameters give the furled profile),
Strap, Tip, Cord, LanternCap, the five Lantern steps, LanternBase, Tassel, and the ten Crook blocks (a circle fitted
to their centres gives the hook)."""
import math

import bmesh
import bpy
import mathutils
import numpy as np

from lib import frames, geometry, materials
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "lantern_umbrella"
BODY_NAME = "UmbrellaBody"
METAL_NAME = "UmbrellaMetal"
LANTERN_NAME = "UmbrellaLantern"

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("crook and grip", (0.0, 0.07, -0.07), 0.42, 40, 20),
    ("furled paper and strap", (0.0, -0.45, 0.0), 0.5, 30, 10),
    ("lantern", (0.0, -1.35, 0.0), 0.5, 25, 15),
    ("tip, cord and tassel", (0.0, -1.3, 0.0), 1.0, 60, 5),
)

SEG = 40  # segments round a turned part
FLUTES = 14  # pleats round the furled paper
FLUTE_SAMPLES = 4  # samples across one pleat
FLUTE_DEPTH = 0.32  # how far a valley sits inside its ridge, as a fraction of the radius
FLUTE_FADE = 0.12  # item units over which the pleats fade out at the collar and at the tip
TWIST = 1.1  # radians the pleats turn from collar to tip
CANOPY_ROWS = 70
STRAP_PINCH = (0.12, 0.02)  # (fraction the paper narrows under the strap, item units of its falloff)
STRAP_INNER = 0.8  # the strap's inner radius, as a fraction of its dumped outer radius
RIB_RADIUS = 0.0028  # item units, a bamboo rib in a valley
RIB_ENDS = (0.04, 0.045)  # item units the rib stops short of the canopy's collar end and of its tip
RIB_SIDES, RIB_ROWS = 5, 18
CROOK_RADIUS = 0.0225  # item units: the dumped crook's 0.045 section
CROOK_KNOB = 1.18  # the crook's end knob radius over its tube radius
CROOK_END_TRIM = 11.0  # degrees trimmed from the outer ends of the arc (the dumped blocks' centres stop short)
LANTERN_RIBS = 11  # horizontal ribs on the paper lantern
LANTERN_RIB_DEPTH = 0.03  # fraction of the radius
LANTERN_ROWS = 84
TASSEL_STRANDS = 18
TASSEL_FLARE = 1.15  # strand end radius over the dumped tassel radius
TASSEL_STRAND_RADIUS = 0.0028  # item units
TASSEL_HEAD = 0.011  # item units: the bead the strands hang from


def _mono(xs, ys):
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


def _object(name, bm, mats):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def _turned(name, profile, material, bevel=0.0, segments=SEG):
    """A solid turned about the vertical axis from (radius, height) points in studs (the heights are Roblox y)."""
    obj = geometry.lathe(name, profile, segments=segments, axis="Z", closed=True)
    obj.data.materials.append(material)
    if bevel:
        geometry.bevel(obj, bevel, 2)
    geometry.smooth(obj)
    return obj


def _piece_map(ctx):
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    return pieces


def _fit_circle(points):
    """Centre and radius of the circle through 2D points, by least squares."""
    a = np.array([[2 * y, 2 * z, 1] for y, z in points])
    b = np.array([y * y + z * z for y, z in points])
    cy, cz, c = np.linalg.lstsq(a, b, rcond=None)[0]
    return (cy, cz), math.sqrt(c + cy * cy + cz * cz)


class Canopy:
    """The furled paper's outline: radius against height, a monotone curve through the dumped steps."""

    def __init__(self, ctx, pieces):
        u = ctx.unit
        steps = sorted(pieces["Canopy"], key=lambda p: -p["cf"]["pos"][1])
        top = steps[0]["cf"]["pos"][1] + steps[0]["size"][0] / 2
        bottom = steps[-1]["cf"]["pos"][1] - steps[-1]["size"][0] / 2
        collar = pieces["Collar"][0]
        knots = [(top, collar["size"][1] / 2 * 0.95)]
        knots += [(p["cf"]["pos"][1], p["size"][1] / 2 * 1.0) for p in steps]
        knots.append((bottom, steps[-1]["size"][1] / 2 * 0.22))
        knots.sort()
        self.u = u
        self.top, self.bottom = top * u, bottom * u
        self.f = _mono([k[0] for k in knots], [k[1] for k in knots])
        strap = pieces["Strap"][0]
        self.strap_y = strap["cf"]["pos"][1] * u

    def radius(self, y):
        """The ridge radius at height y (studs), narrowed under the strap."""
        r = self.f(y / self.u) * self.u
        pinch, fall = STRAP_PINCH[0], STRAP_PINCH[1] * self.u
        return r * (1 - pinch * math.exp(-(((y - self.strap_y) / fall) ** 2)))

    def flute(self, y):
        """How deep the pleats are at y: full in the middle, fading at both ends."""
        fade = FLUTE_FADE * self.u
        return min(1.0, (self.top - y) / fade, (y - self.bottom) / fade)

    def twist(self, y):
        return TWIST * (self.top - y) / (self.top - self.bottom)

    def surface_radius(self, y, theta):
        """Ridge-and-valley radius at (y, theta): a triangle wave with softly rounded ridges and valleys."""
        t = (FLUTES * (theta + self.twist(y)) / (2 * math.pi)) % 1.0
        tri = abs(t * 2 - 1)  # 0 at a valley (t = 0.5), 1 at a ridge
        tri = tri * tri * (3 - 2 * tri)
        return self.radius(y) * (1 - FLUTE_DEPTH * self.flute(y) * (1 - tri))

    def valley_theta(self, y, k):
        return 2 * math.pi * (k + 0.5) / FLUTES - self.twist(y)

    def mesh(self, material):
        bm = bmesh.new()
        cols = FLUTES * FLUTE_SAMPLES
        rows = []
        for i in range(CANOPY_ROWS + 1):
            y = self.top + (self.bottom - self.top) * i / CANOPY_ROWS
            rows.append([bm.verts.new((self.surface_radius(y, 2 * math.pi * k / cols) * math.cos(2 * math.pi * k / cols),
                                       self.surface_radius(y, 2 * math.pi * k / cols) * math.sin(2 * math.pi * k / cols),
                                       y)) for k in range(cols)])
        for i in range(CANOPY_ROWS):
            for k in range(cols):
                k2 = (k + 1) % cols
                bm.faces.new((rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k]))
        bm.faces.new(rows[0][::-1])
        apex = bm.verts.new((0, 0, self.bottom))
        for k in range(cols):
            bm.faces.new((rows[-1][k], rows[-1][(k + 1) % cols], apex))
        return _object("Paper", bm, [material])

    def ribs(self, material):
        objs = []
        y0 = self.top - RIB_ENDS[0] * self.u
        y1 = self.bottom + RIB_ENDS[1] * self.u
        prof = geometry.circle_profile(RIB_RADIUS * self.u, RIB_SIDES)
        for k in range(FLUTES):
            path = []
            for i in range(RIB_ROWS + 1):
                y = y0 + (y1 - y0) * i / RIB_ROWS
                th = self.valley_theta(y, k)
                r = self.surface_radius(y, th)
                path.append((r * math.cos(th), r * math.sin(th), y))
            o = geometry.sweep("Rib", prof, path)
            o.data.materials.append(material)
            geometry.smooth(o)
            objs.append(o)
        return objs


def _crook(ctx, pieces, material):
    u = ctx.unit
    pts = [(p["cf"]["pos"][1] * u, p["cf"]["pos"][2] * u) for p in pieces["Crook"]]  # (y, z) in the fan plane
    (cy, cz), r = _fit_circle(pts)
    ang = [math.atan2(z - cz, y - cy) for y, z in pts]
    a_start = ang[-1] + math.radians(CROOK_END_TRIM)
    a_end = ang[0] - math.radians(CROOK_END_TRIM)
    # the dumped blocks run from the grip end (last) round the top to the front (first)
    n = 60
    path = []
    for i in range(n + 1):
        a = a_start + (a_end - a_start) * i / n
        path.append(frames.to_blender((0.0, cy + r * math.cos(a), cz + r * math.sin(a))))
    tube = geometry.sweep("Crook", geometry.circle_profile(CROOK_RADIUS * u, 14), path)
    knob = geometry.sphere("CrookKnob", CROOK_RADIUS * u * CROOK_KNOB, segments=20)
    knob.location = path[-1]
    out = [tube, knob]
    for o in out:
        o.data.materials.append(material)
        geometry.smooth(o)
    return out


def _grip(ctx, pieces, material):
    u = ctx.unit
    g = pieces["Grip"][0]
    half, r = g["size"][0] * u / 2, g["size"][1] * u / 2
    y = g["cf"]["pos"][1] * u
    # a slight swell in the middle, a carved band near each end, flared and softly domed ends
    prof = [(0, y + half)]
    prof += [(r * 0.5, y + half), (r * 0.86, y + half * 0.97)]
    prof += [(r * 0.96, y + half * 0.8), (r * 0.9, y + half * 0.76), (r * 0.96, y + half * 0.72)]
    prof += [(r * 1.04, y + half * 0.15), (r * 1.04, y - half * 0.15)]
    prof += [(r * 0.96, y - half * 0.72), (r * 0.9, y - half * 0.76), (r * 0.96, y - half * 0.8)]
    prof += [(r * 0.86, y - half * 0.97), (r * 0.5, y - half), (0, y - half)]
    return _turned("Grip", prof, material, bevel=r * 0.02)


def _collar(ctx, pieces, material):
    u = ctx.unit
    c = pieces["Collar"][0]
    h, r, y = c["size"][0] * u / 2, c["size"][1] * u / 2, c["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.78, y + h), (r * 0.9, y + h * 0.7), (r, y + h * 0.3), (r, y - h * 0.5),
            (r * 0.9, y - h * 0.9), (r * 0.8, y - h), (0, y - h)]
    return _turned("Collar", prof, material, bevel=r * 0.02)


def _strap(ctx, pieces, material):
    u = ctx.unit
    s = pieces["Strap"][0]
    outer = (abs(s["cf"]["pos"][0]) + s["size"][0] / 2) * u
    inner = outer * STRAP_INNER
    h, y = s["size"][1] * u / 2, s["cf"]["pos"][1] * u
    mid = (outer + inner) / 2
    t = (outer - inner) / 2
    prof = []
    for k in range(16):  # a rounded-rectangle section, so the band has soft edges
        a = 2 * math.pi * k / 16
        c, sn = math.cos(a), math.sin(a)
        prof.append((mid + t * math.copysign(abs(c) ** 0.5, c), y + h * math.copysign(abs(sn) ** 0.5, sn)))
    obj = geometry.lathe("Strap", prof, segments=SEG * 2, axis="Z", closed=True)
    obj.data.materials.append(material)
    geometry.smooth(obj)
    return obj


def _tip(ctx, pieces, material):
    u = ctx.unit
    t = pieces["Tip"][0]
    h, r, y = t["size"][0] * u / 2, t["size"][1] * u / 2, t["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.5, y + h), (r * 0.82, y + h * 0.7), (r, y + h * 0.1), (r * 0.95, y - h * 0.5),
            (r * 0.65, y - h * 0.9), (r * 0.3, y - h), (0, y - h)]
    return _turned("Tip", prof, material, bevel=r * 0.02, segments=SEG)


def _cord(ctx, pieces, material):
    u = ctx.unit
    c = pieces["Cord"][0]
    h, r, y = c["size"][0] * u / 2, c["size"][1] * u / 2, c["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 1.4, y + h), (r * 1.4, y + h * 0.85), (r, y + h * 0.7), (r * 0.85, y), (r, y - h * 0.7),
            (r * 1.4, y - h * 0.85), (r * 1.4, y - h), (0, y - h)]
    return _turned("Cord", prof, material, segments=16)


def _disc(ctx, piece, material, name):
    """A gold cap or base: a low disc with a rounded edge."""
    u = ctx.unit
    h, r, y = piece["size"][0] * u / 2, piece["size"][1] * u / 2, piece["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.7, y + h), (r * 0.94, y + h * 0.6), (r, y), (r * 0.94, y - h * 0.6),
            (r * 0.7, y - h), (0, y - h)]
    return _turned(name, prof, material, bevel=h * 0.2, segments=SEG)


def _lantern(ctx, pieces, material):
    u = ctx.unit
    steps = sorted(pieces["Lantern"], key=lambda p: p["cf"]["pos"][1])
    bottom = steps[0]["cf"]["pos"][1] - steps[0]["size"][0] / 2
    top = steps[-1]["cf"]["pos"][1] + steps[-1]["size"][0] / 2
    knots = [(bottom, steps[0]["size"][1] / 2 * 0.62)]
    knots += [(p["cf"]["pos"][1], p["size"][1] / 2) for p in steps]
    knots.append((top, steps[-1]["size"][1] / 2 * 0.62))
    f = _mono([k[0] for k in knots], [k[1] for k in knots])
    prof = [(0.0, bottom * u)]
    for i in range(LANTERN_ROWS + 1):
        y = bottom + (top - bottom) * i / LANTERN_ROWS
        rib = 1 + LANTERN_RIB_DEPTH * (0.5 - 0.5 * math.cos(2 * math.pi * LANTERN_RIBS * (y - bottom) / (top - bottom)))
        prof.append((max(f(y) * u * rib, 1e-4), y * u))
    prof.append((0.0, top * u))
    obj = geometry.lathe(LANTERN_NAME, prof, segments=SEG, axis="Z", closed=True)
    obj.data.materials.append(material)
    for p in obj.data.polygons:
        p.use_smooth = True
    geometry.smooth(obj)
    return obj


def _tassel(ctx, pieces, material):
    u = ctx.unit
    t = pieces["Tassel"][0]
    half, rad = t["size"][0] * u / 2, t["size"][1] * u / 2
    y_top, y_bot = t["cf"]["pos"][1] * u + half, t["cf"]["pos"][1] * u - half
    head_y = y_top - TASSEL_HEAD * u * 0.9
    head = geometry.sphere("TasselHead", TASSEL_HEAD * u, segments=16)
    head.location = (0, 0, head_y)
    head.data.materials.append(material)
    geometry.smooth(head)
    objs = [head]
    prof = geometry.circle_profile(TASSEL_STRAND_RADIUS * u, 4)
    for k in range(TASSEL_STRANDS):
        a = 2 * math.pi * (k + 0.5 * (k % 2)) / TASSEL_STRANDS
        flare = rad * TASSEL_FLARE * (0.8 + 0.2 * (k % 3) / 2)
        path = []
        for i in range(6):
            t_ = i / 5
            r = flare * (t_ ** 1.6) + TASSEL_HEAD * u * 0.55 * (1 - t_)
            path.append((r * math.cos(a), r * math.sin(a), head_y - TASSEL_HEAD * u * 0.4 + (y_bot - head_y + TASSEL_HEAD * u * 0.4) * t_))
        o = geometry.sweep("Strand", prof, path)
        o.data.materials.append(material)
        geometry.smooth(o)
        objs.append(o)
    return objs


def _finish_mesh(name, objs):
    mesh = geometry.join(name, objs)
    for p in mesh.data.polygons:
        p.use_smooth = True
    w = mesh.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    return mesh


def _mean_surface(ctx, finish_names):
    surf = [materials.SURFACE[ctx.material(n)["roblox_material"]] for n in finish_names]
    return sum(s[0] for s in surf) / len(surf), sum(s[1] for s in surf) / len(surf)


def build(ctx):
    pieces = _piece_map(ctx)
    mat = {n: ctx.material(pieces[piece][0]["finish"]) for n, piece in
           (("wood", "Grip"), ("brass", "Collar"), ("paper", "Canopy"), ("gold", "Strap"), ("glow", "Lantern"),
            ("red", "Tassel"))}
    canopy = Canopy(ctx, pieces)

    body = [_grip(ctx, pieces, mat["wood"]), *_crook(ctx, pieces, mat["wood"]), canopy.mesh(mat["paper"]),
            *canopy.ribs(mat["wood"]), *_tassel(ctx, pieces, mat["red"])]
    metal = [_collar(ctx, pieces, mat["brass"]), _strap(ctx, pieces, mat["gold"]), _tip(ctx, pieces, mat["brass"]),
             _cord(ctx, pieces, mat["gold"]), _disc(ctx, pieces["LanternCap"][0], mat["gold"], "Cap"),
             _disc(ctx, pieces["LanternBase"][0], mat["gold"], "Base")]
    lantern = _lantern(ctx, pieces, mat["glow"])

    body_mesh = _finish_mesh(BODY_NAME, body)
    metal_mesh = _finish_mesh(METAL_NAME, metal)
    body_rough = _mean_surface(ctx, [pieces[n][0]["finish"] for n in ("Grip", "Canopy", "Tassel")])
    metal_rough = _mean_surface(ctx, [pieces[n][0]["finish"] for n in ("Collar", "Strap")])
    return [
        ctx.tag(body_mesh, KIND_TEXTURED, uniform={MAP_ROUGHNESS: body_rough[0], MAP_METALNESS: body_rough[1]}),
        ctx.tag(metal_mesh, KIND_TEXTURED, uniform={MAP_ROUGHNESS: metal_rough[0], MAP_METALNESS: metal_rough[1]}),
        ctx.tag(lantern, KIND_GLOW, glow_finish=pieces["Lantern"][0]["finish"]),
    ]
