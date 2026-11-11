"""gold_moon_chopsticks: a pair of Korean flat metal chopsticks in solid gold. Each stick is one lofted bar (flat
underside, rounded top, tapering to a fine rounded tip) with two turned BrassShade collars, each with two cut lines,
and a crescent cut into the grip's top as real geometry.

One textured mesh, GoldChopsticks:
- colour: the gold with soft value drift and fine lengthwise polish lines, brighter on rubbed edges; the crescent's
  floor and the collars in BrassShade, the floor a stippled matte.
- normal: the stipple punched into the crescent's floor, turning lines on the collars, fine cross ridges near the tips
  (the grip of a Korean metal chopstick), faint lengthwise polish.
- roughness: polished gold against the satin collars and the matte stippled floor.
Metalness is one value (uniform swatch)."""
import math

import bpy

from items import _chop_kit as K
from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

DETAILS = (
    ("grip: crescent and collars", (-0.3, 0.01, 0.0), 0.42, 25, 50),
    ("grip, top", (-0.31, 0.01, 0.0), 0.16, 0, 80),
    ("tips: grip ridges", (0.43, 0.005, 0.0), 0.2, 25, 40),
)

MESH_NAME = "GoldChopsticks"
GOLD_PIECE, BAND_PIECE, ENGRAVING_PIECE = "Grip", "Band", "Engraving"
GOLD_SLOT, BRASS_SLOT = 0, 1
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.25, 4
COLLAR_LINES = ((0.3, 0.06), (0.7, 0.06))  # (t along the collar, half-width fraction) of each cut line
COLLAR_LINE_DEPTH = 0.06
# Engraving: crescent proportions from the dumped arc pieces (outer radius = half their z span).
INNER_RADIUS = 0.85  # fractions of the outer radius
INNER_OFFSET = 0.3
BACK_FRACTION = 0.84  # outer centre sits this far (of R) in front of the engraving's back edge
ENGRAVE_DEPTH_FRACTION = 0.14  # of the grip height
ENGRAVE_OVERSHOOT = 0.002  # cutter's height above the top (studs)
CRESCENT_SEGMENTS = 64
ROUGHNESS_SURFACE = "Foil"  # gold's dumped Roblox material
# surface (studs unless named)
RIDGE_RUN = 0.075  # item units from the tip over which the cross ridges run
RIDGE_PITCH = 0.0032
RIDGE_RELIEF = 0.00035
STIPPLE = 1 / 0.0011
STIPPLE_RELIEF = 0.00025
TURN_PITCH = 0.0012
TURN_RELIEF = 0.0001
POLISH_RELIEF = 0.00004


def _engrave(ctx, stick, z, grip_top, R, back_x):
    u = ctx.unit
    r, d = INNER_RADIUS * R, INNER_OFFSET * R
    depth = ENGRAVE_DEPTH_FRACTION * grip_top * u
    height = depth + ENGRAVE_OVERSHOOT
    cutter = geometry.crescent("Cut", R * u, r * u, d * u, height, segments=CRESCENT_SEGMENTS)
    cx = back_x + BACK_FRACTION * R
    cutter.location = frames.to_blender((cx * u, grip_top * u - depth + height / 2, z * u))
    for s in (GOLD_SLOT, BRASS_SLOT):
        cutter.data.materials.append(stick.data.materials[s])
    for p in cutter.data.polygons:
        p.material_index = BRASS_SLOT
    mod = stick.modifiers.new("Engrave", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    mod.solver = "EXACT"
    geometry.apply_modifiers(stick)
    bpy.data.objects.remove(cutter)


def _band_mask(t, ctx, bands):
    """1 inside the collars' x extent (studs), else 0."""
    lo = min(p["cf"]["pos"][0] - p["size"][0] / 2 for p in bands) * ctx.unit
    hi = max(p["cf"]["pos"][0] + p["size"][0] / 2 for p in bands) * ctx.unit
    x = t.axis("X")
    return t.mul(t.math("GREATER_THAN", x, lo), t.math("LESS_THAN", x, hi))


def _gold(ctx, mat, rough):
    t = K.Tex(mat)
    polish = t.noise(t.coords((1.5, 260.0, 260.0)), 1.0, 3.0, 0.5)  # stretched along the stick: polish lines
    drift = t.noise(t.coords(offset=(1.7, 0.3, 2.2)), 9.0, 4.0, 0.5)
    wear = t.wear()
    value = t.mul(t.mul(t.remap(drift, 0.3, 0.7, 0.95, 1.04), t.remap(polish, 0.35, 0.65, 0.97, 1.03)),
                  t.math("MULTIPLY_ADD", wear, 0.08, 1.0))
    t.colour(value, t.remap(drift, 0.3, 0.7, 1.04, 0.97))
    tip0 = (K.TIP_X - RIDGE_RUN) * ctx.unit
    ridges = t.mul(t.math("SINE", t.mul(t.axis("X"), 2 * math.pi / RIDGE_PITCH)),
                   t.remap(t.axis("X"), tip0, tip0 + RIDGE_PITCH * 3))
    t.roughness(t.add(t.remap(polish, 0.3, 0.7, rough - 0.03, rough + 0.04), t.mul(wear, -0.05),
                      t.mul(t.math("ABSOLUTE", ridges), 0.06)))
    t.bump(t.add(t.mul(ridges, 0.5), t.mul(polish, POLISH_RELIEF / RIDGE_RELIEF)), RIDGE_RELIEF)


def _shade(ctx, mat, rough, bands):
    t = K.Tex(mat)
    band = _band_mask(t, ctx, bands)
    stip = t.voronoi(t.coords(), STIPPLE, out="Distance")
    stip = t.remap(stip, 0.0, 0.45)
    turn = t.math("SINE", t.mul(t.axis("X"), 2 * math.pi / TURN_PITCH))
    mott = t.noise(t.coords(offset=(0.4, 2.1, 0.9)), 30.0, 5.0, 0.55)
    wear = t.wear()
    floor = t.math("SUBTRACT", 1.0, band)  # the crescent's floor: everything BrassShade that is not a collar
    value = t.mul(t.remap(mott, 0.3, 0.7, 0.88, 1.04),
                  t.add(t.mul(band, t.math("MULTIPLY_ADD", wear, 0.14, 1.0)), t.mul(floor, t.remap(stip, 0, 1, 0.8, 0.95))))
    t.colour(value, t.remap(mott, 0.3, 0.7, 0.95, 1.05))
    t.roughness(t.add(t.mul(band, rough + 0.1), t.mul(floor, 0.55), t.mul(t.mul(band, wear), -0.08)))
    t.bump(t.add(t.mul(t.mul(floor, stip), 1.0), t.mul(t.mul(band, turn), TURN_RELIEF / STIPPLE_RELIEF)), STIPPLE_RELIEF)


def build(ctx):
    knots = K.stick_knots(ctx)
    grips = K.pieces(ctx, GOLD_PIECE)
    engr = K.pieces(ctx, ENGRAVING_PIECE)
    bands = K.pieces(ctx, BAND_PIECE)
    gold, brass = ctx.material(grips[0]["finish"]), ctx.material(engr[0]["finish"])
    top = knots[0][2]
    parts = []
    for i, g in enumerate(grips):
        z = g["cf"]["pos"][2]
        near = [p for p in engr if abs(p["cf"]["pos"][2] - z) < g["size"][2]]
        zc = sum(p["cf"]["pos"][2] for p in near) / len(near)
        Rg = (max(p["cf"]["pos"][2] for p in near) - min(p["cf"]["pos"][2] for p in near)) / 2
        back = min(p["cf"]["pos"][0] for p in near)
        cut = [back + BACK_FRACTION * Rg + Rg * k / 6 for k in range(-6, 7)]  # stations where the crescent cuts
        stick = K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, z, STATION, extra=cut),
                       lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS))
        stick.data.materials.append(gold)
        stick.data.materials.append(brass)
        _engrave(ctx, stick, zc, top, Rg, back)
        parts.append(stick)

    def lines(t):
        return 1.0 - sum(COLLAR_LINE_DEPTH * math.exp(-((t - c) / w) ** 2) for c, w in COLLAR_LINES)

    for p in bands:
        c = K.paint(K.collar(ctx, "Band", p, knots, CORNER, CORNER_SEGMENTS, steps=20, crown=lines), BRASS_SLOT)
        c.data.materials.append(gold)
        c.data.materials.append(brass)
        parts.append(c)
    mesh = K.finish_mesh(MESH_NAME, parts, (gold, brass), sharp=math.radians(35))
    rough = materials.SURFACE[ROUGHNESS_SURFACE][0]
    metal = materials.SURFACE[ctx.specs["finishes"][grips[0]["finish"]]["material"]][1]
    for m in (gold, brass):
        K.set_surface(m, rough, metal)
    _gold(ctx, gold, rough)
    _shade(ctx, brass, rough, bands)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal})]
