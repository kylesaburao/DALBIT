"""BRASS SOJU CUP (CUP slot): a hand-beaten brass yugi cup: a turned stepped foot, a straight wall flaring to a rolled
lip, a darker beaten band round the middle and a hammered outer face (dimples as geometry). One textured mesh
BrassCup (Brass and the BrassShade band; colour and roughness maps, uniform metal) and the KIND_LIQUID
BrassCupFill shaped to the bowl. The colour carries a cloudy tone, a darker patina in the dents, the band's edges and
the foot's step, and a brighter rubbed lip (the hammer marks are geometry); the roughness map makes the rubbed lip
glossier and the patina duller.

Item units (origin the centre of the base underside, y up); Blender axes: item y is Blender Z."""
import math

import mathutils
from mathutils import noise

from items import _cup_kit as kit
from items._cup_kit import P
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

BODY_NAME = "BrassCup"
FILL_NAME = "BrassCupFill"
SEGMENTS = 80
CHAIKIN_PASSES = 1  # corner rounding of the hand-placed profile
RING_STEP = 0.03  # item units between rings on the outer wall, so the hammering has vertices to move
INNER_STEP = 0.12  # the smooth inside needs far fewer
DIMPLE_DEPTH = 0.026  # how far a hammer mark dents the outer face (item units)
DIMPLE_FREQ = 8.0  # hammer marks per item unit
BAND = (0.41, 0.49)  # y span of the BrassShade band (the parts Band piece)
BAND_RISE = 0.012  # the band stands this far proud of the wall
BAND_STEPS = 8

TONE = (15.0, 0.08, 0.06)  # (cells per item unit, value swing, saturation swing): the metal's uneven colour
PATINA = (0.05, 0.3, 0.1)  # (reach item units, value, saturation): darker, duller brass in hollows
RUBBED = (0.68, 0.78, 0.1)  # (from y, full at y, value): the lip polished bright by use
ROUGH = (0.26, 0.38, 0.14, 0.12)  # (low, high from the tone noise, + in hollows, - on the rubbed lip)

DETAILS = (
    ("hammered wall, band", (0.0, 0.42, -0.55), 0.5, 0, -15),
    ("rolled lip, top", (0.0, 0.7, 0.0), 0.9, 0, 55),
    ("foot, underside", (0.0, 0.0, 0.0), 0.9, 0, -55),
)


def wall_r(y):
    """The outer wall's radius at y: flares from the foot's shoulder to the lip."""
    return 0.49 + 0.1727 * (y - 0.17)


def profile():
    outer = [P(0, 0.02), P(0.28, 0.02), P(0.31, 0.0), P(0.35, 0.0), P(0.36, 0.01, 0, 0, 1), P(0.36, 0.07, 0, 0, 1),
             P(0.40, 0.08, 0, 0, 1), P(0.455, 0.095, 0, 0, 1), P(0.465, 0.15, 0, 0, 1), P(wall_r(0.17), 0.17, 0, 0.5, 1),
             P(wall_r(0.2), 0.2, 0, 1, 1)]
    y0, y1 = BAND
    for k in range(BAND_STEPS + 1):
        y = y0 + (y1 - y0) * k / BAND_STEPS
        bump = BAND_RISE * math.sin(math.pi * k / BAND_STEPS) ** 0.6
        outer.append(P(wall_r(y) + bump, y, 0, 0.0 if k in (0, BAND_STEPS) else 0.3, 1))
    outer += [P(wall_r(0.6), 0.6, 0, 1, 1), P(wall_r(0.7), 0.7, 0, 0.6, 1)]
    lip = [P(0.60, 0.72, 0, 0, 1), P(0.607, 0.745, 0, 0, 1), P(0.598, 0.768, 0, 0, 1), P(0.575, 0.778, 0, 0, 1),
           P(0.545, 0.778), P(0.527, 0.765)]
    inner = [P(0, 0.15), P(0.38, 0.15), P(0.41, 0.157), P(0.43, 0.18), P(0.45, 0.3), P(0.49, 0.5), P(0.52, 0.7),
             P(0.527, 0.76)]
    return outer + lip + inner[::-1]


def hammer(a, h, r):
    """A hammered dent: a bowl-shaped dimple around each Voronoi point."""
    v = mathutils.Vector((math.cos(a) * r * DIMPLE_FREQ, math.sin(a) * r * DIMPLE_FREQ, h * DIMPLE_FREQ))
    dist = noise.voronoi(v)[0][0]
    return -DIMPLE_DEPTH * max(0.0, 1.0 - dist * 1.1) ** 0.7


def surface(mat, u):
    """The brass's colour and roughness (both Brass and BrassShade take it)."""
    tone = kit.noise(mat, u, TONE[0])
    kit.mottle(mat, u, TONE[0], TONE[1], TONE[2])
    hollow = kit.hollows(mat, u, PATINA[0])
    kit.shift(mat, hollow, value=-PATINA[1], sat=-PATINA[2])
    lip = kit.height(mat, u, RUBBED[0], RUBBED[1])
    kit.shift(mat, lip, value=RUBBED[2])
    r = kit.remap(mat, tone, kit.NOISE_BAND[0], kit.NOISE_BAND[1], ROUGH[0], ROUGH[1])
    r = kit.math_op(mat, "ADD", r, kit.math_op(mat, "MULTIPLY", hollow, ROUGH[2]))
    r = kit.math_op(mat, "SUBTRACT", r, kit.math_op(mat, "MULTIPLY", lip, ROUGH[3]))
    mat.node_tree.links.new(r, kit.principled(mat).inputs["Roughness"])


def build(ctx):
    u = ctx.unit
    base = kit.chaikin(profile(), CHAIKIN_PASSES)
    prof = kit.resample(base, lambda a, b: RING_STEP if min(a[4], b[4]) > 0.5 and max(a[3], b[3]) > 0 else INNER_STEP)

    def mat_fn(pa, pb, ang):
        mid = (pa[1] + pb[1]) / 2
        return 1 if (pa[4] > 0.5 and pb[4] > 0.5 and BAND[0] + 0.004 <= mid <= BAND[1] - 0.004) else 0

    body = kit.revolve(BODY_NAME, prof, SEGMENTS, u, disp=hammer, mat_fn=mat_fn)
    body.data.materials.append(ctx.material("Brass"))
    body.data.materials.append(ctx.material("BrassShade"))
    kit.shade(body, 35)
    brass = ctx.material("Brass")
    metal = kit.metallic_of(brass)
    for mat in body.data.materials:
        surface(mat, u)
    ctx.tag(body, KIND_TEXTURED, maps=[MAP_COLOR, MAP_ROUGHNESS], uniform={MAP_METALNESS: metal})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS)
    return [body, fill]
