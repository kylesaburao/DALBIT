"""TERRACE UMBRELLA (HAND): a furled black umbrella carried as a cane: a walnut crook and grip, a brass collar, the black
cloth rolled into soft twisting folds that narrow to the tip, tied by a black cloth strap with a brass snap button, a
dark ferrule and a brass tip. Three meshes.

TerraceCloth (colour; uniform roughness and metalness of Fabric): the furled canopy and the strap. TerraceWood (colour;
uniform values of Wood): the crook, the grip and the ferrule. TerraceBrass (colour; uniform values of Metal): the collar,
the snap button and the tip.

The umbrella hangs along the item's Y axis with the grip at the origin, like its parts version. Roblox's Y (up) is
Blender's Z, so every shape that is round about that axis is modelled directly in Blender axes with z = Roblox y; the
crook, which curls in the YZ plane, is built in Roblox axes and turned. Sizes, heights and positions come from the
dumped pieces: Grip, Collar, the five Canopy steps (their centres, lengths and diameters give the furled profile),
Strap, Snap, Shaft, Tip and the ten Crook blocks (a circle fitted to their centres gives the hook)."""
import math

import bmesh
import bpy
import mathutils
import numpy as np

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "hand_terrace_umbrella"
CLOTH_NAME = "TerraceCloth"
WOOD_NAME = "TerraceWood"
BRASS_NAME = "TerraceBrass"

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("crook and grip", (0.0, 0.07, -0.07), 0.42, 40, 20),
    ("furled cloth and strap", (0.0, -0.6, 0.0), 0.5, 30, 10),
    ("collar", (0.0, -0.15, 0.0), 0.3, 35, 20),
    ("ferrule and tip", (0.0, -1.5, 0.0), 0.3, 40, 10),
)

SEG = 40  # segments round a turned part
FLUTES = 12  # pleats round the furled paper
FLUTE_SAMPLES = 4  # samples across one pleat
FLUTE_DEPTH = 0.26  # how far a valley sits inside its ridge, as a fraction of the radius
FLUTE_FADE = 0.12  # item units over which the pleats fade out at the collar and at the tip
TWIST = 1.1  # radians the pleats turn from collar to tip
CANOPY_ROWS = 56
STRAP_PINCH = (0.12, 0.02)  # (fraction the paper narrows under the strap, item units of its falloff)
STRAP_INNER = 0.8  # the strap's inner radius, as a fraction of its dumped outer radius
FOLD_JITTER = 0.18  # each fold's depth varies by up to this fraction, so the roll looks hand-rolled
CROOK_RADIUS = 0.0225  # item units: the dumped crook's 0.045 section
CROOK_KNOB = 1.18  # the crook's end knob radius over its tube radius
CROOK_END_TRIM = 11.0  # degrees trimmed from the outer ends of the arc (the dumped blocks' centres stop short)
SNAP_DOME = 0.45  # the snap button's height over its radius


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
        knots.append((bottom, steps[-1]["size"][1] / 2))  # meets the ferrule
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
        x = FLUTES * (theta + self.twist(y)) / (2 * math.pi)
        t = x % 1.0
        tri = abs(t * 2 - 1)  # 0 at a valley (t = 0.5), 1 at a ridge
        tri = tri * tri * (3 - 2 * tri)
        jitter = 1 + FOLD_JITTER * math.sin(2.7 * math.floor(x) + 1.3)  # a fixed pseudo-random depth per fold
        return self.radius(y) * (1 - FLUTE_DEPTH * jitter * self.flute(y) * (1 - tri))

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


def _finish_mesh(name, objs):
    mesh = geometry.join(name, objs)
    for p in mesh.data.polygons:
        p.use_smooth = True
    w = mesh.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    return mesh


def _snap(ctx, pieces, material):
    """A domed brass snap button on the strap's front (item -Z), a rim and a domed top."""
    u = ctx.unit
    sn = pieces["Snap"][0]
    r, h = sn["size"][1] * u / 2, sn["size"][0] * u
    base = sn["cf"]["pos"][2] * u  # item z of the button's centre (negative = front)
    dome = r * SNAP_DOME
    prof = [(0, -h / 2), (r, -h / 2), (r, h / 2 - dome * 0.3), (r * 0.9, h / 2 + dome * 0.2), (r * 0.6, h / 2 + dome * 0.75),
            (r * 0.25, h / 2 + dome), (0, h / 2 + dome)]
    obj = geometry.lathe("Snap", prof, segments=24, axis="Z", closed=False)
    # a lathe's +Z faces the item front, Blender +Y; its centre goes to the strap's front
    obj.data.transform(mathutils.Matrix.Rotation(-math.pi / 2, 4, "X"))
    obj.location = (sn["cf"]["pos"][0] * u, -base, sn["cf"]["pos"][1] * u)
    obj.data.materials.append(material)
    geometry.smooth(obj)
    return obj


def _ferrule(ctx, pieces, material):
    u = ctx.unit
    s = pieces["Shaft"][0]
    h, r, y = s["size"][0] * u / 2, s["size"][1] * u / 2, s["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.85, y + h), (r, y + h * 0.7), (r, y - h * 0.7), (r * 0.85, y - h), (0, y - h)]
    return _turned("Ferrule", prof, material, bevel=r * 0.03, segments=SEG)


def _mean_surface(ctx, finish_names):
    surf = [materials.SURFACE[ctx.material(n)["roblox_material"]] for n in finish_names]
    return sum(s[0] for s in surf) / len(surf), sum(s[1] for s in surf) / len(surf)


# render-only rim sun (strength, elevation deg, azimuth deg): from behind and above, so the black cloth's silhouette reads
RENDER_LIGHTS = ((2.0, 50, 200),)


def _render_lights():
    """Lights in the scene only for the renders: not returned, so never exported."""
    for i, (strength, elev, az) in enumerate(RENDER_LIGHTS):
        data = bpy.data.lights.new("UmbrellaRim%d" % i, "SUN")
        data.energy = strength
        data.angle = math.radians(30)
        light = bpy.data.objects.new("UmbrellaRim%d" % i, data)
        bpy.context.collection.objects.link(light)
        light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))


def build(ctx):
    pieces = _piece_map(ctx)
    mat = {n: ctx.material(pieces[piece][0]["finish"]) for n, piece in
           (("wood", "Grip"), ("brass", "Collar"), ("cloth", "Canopy"), ("hood", "Shaft"))}
    canopy = Canopy(ctx, pieces)
    # deep black cloth: matte, no specular sheen (the finish's own colour is the look)
    materials.principled(mat["cloth"]).inputs["Specular IOR Level"].default_value = 0.0
    _render_lights()

    cloth = [canopy.mesh(mat["cloth"]), _strap(ctx, pieces, mat["cloth"])]
    wood = [_grip(ctx, pieces, mat["wood"]), *_crook(ctx, pieces, mat["wood"]), _ferrule(ctx, pieces, mat["hood"])]
    brass = [_collar(ctx, pieces, mat["brass"]), _snap(ctx, pieces, mat["brass"]), _tip(ctx, pieces, mat["brass"])]

    out = []
    for name, objs, finishes in ((CLOTH_NAME, cloth, ("Canopy",)), (WOOD_NAME, wood, ("Grip",)),
                                 (BRASS_NAME, brass, ("Collar", "Tip"))):
        mesh = _finish_mesh(name, objs)
        rough, metal = _mean_surface(ctx, [pieces[n][0]["finish"] for n in finishes])
        out.append(ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_ROUGHNESS: rough, MAP_METALNESS: metal}))
    return out
