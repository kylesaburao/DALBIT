"""GOLD-RIM COUPE (CUP slot): a clear glass coupe: a domed foot, a slim stem with a round knop, a solid glass base
under a wide shallow bowl curving out to a gold-wrapped lip. Two textured meshes: GoldRimCoupe (the glass,
transparent, a colour map, uniform roughness) and GoldRimCoupeBand (the gold lip sleeve: a colour map, uniform metal
and roughness), and the KIND_LIQUID GoldRimCoupeFill shaped to the bowl. Colour: faint cloudiness in the glass; the
hand-laid gold slightly uneven.

Item units (origin the centre of the base underside, y up); Blender axes: item y is Blender Z."""
from items import _cup_kit as kit
from items._cup_kit import P
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

GLASS_NAME = "GoldRimCoupe"
BAND_NAME = "GoldRimCoupeBand"
FILL_NAME = "GoldRimCoupeFill"
SEGMENTS = 64
CHAIKIN_PASSES = 0  # the profile is already finely pointed
RING_STEP = 0.12
BAND_BOX = (0.79, 0.89, 1.03, 1.07)  # r in, r out, y low, y high: the parts rim's band, wrapped over the lip
BAND_PASSES = 2
BAND_SEGMENTS = 64

GLASS_TONE = (12.5, 0.04)  # (cells per item unit, value swing)
GOLD_TONE = (45.0, 0.07, 0.04)  # (cells per item unit, value swing, saturation swing)

DETAILS = (
    ("stem and knop", (0.0, 0.4, -0.12), 0.7, 0, -10),
    ("gold lip", (0.0, 1.05, -0.88), 0.45, 0, 25),
    ("domed foot", (0.0, 0.06, -0.5), 0.6, 0, 10),
)


def profile():
    outer = [P(0, 0.035), P(0.30, 0.035), P(0.48, 0.02), P(0.53, 0.0), P(0.55, 0.0), P(0.555, 0.012), P(0.54, 0.03),
             P(0.45, 0.045), P(0.30, 0.06), P(0.16, 0.085), P(0.09, 0.115), P(0.07, 0.15), P(0.07, 0.30),
             P(0.085, 0.31), P(0.11, 0.34), P(0.12, 0.38), P(0.12, 0.42), P(0.12, 0.46), P(0.11, 0.50),
             P(0.085, 0.53), P(0.07, 0.545), P(0.07, 0.60), P(0.08, 0.63), P(0.12, 0.655), P(0.20, 0.68),
             P(0.32, 0.705), P(0.45, 0.74), P(0.60, 0.79), P(0.72, 0.85), P(0.80, 0.91), P(0.85, 0.97),
             P(0.875, 1.015), P(0.88, 1.04)]
    lip = [P(0.875, 1.05), P(0.85, 1.056), P(0.81, 1.052), P(0.797, 1.04)]
    inner = [P(0, 0.785), P(0.50, 0.785), P(0.55, 0.80), P(0.62, 0.83), P(0.70, 0.88), P(0.76, 0.94), P(0.795, 1.0),
             P(0.798, 1.035)]
    return outer + lip + inner[::-1]


def build(ctx):
    u = ctx.unit
    base = kit.chaikin(profile(), CHAIKIN_PASSES)
    prof = kit.resample(base, RING_STEP)
    glass = kit.revolve(GLASS_NAME, prof, SEGMENTS, u)
    glass.data.materials.append(ctx.material("Glass"))
    kit.shade(glass, 40)
    glass_mat = ctx.material("Glass")
    kit.glassy(glass_mat)
    kit.mottle(glass_mat, u, GLASS_TONE[0], GLASS_TONE[1])
    ctx.tag(glass, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: kit.roughness_of(ctx.material("Glass"))})

    r0, r1, y0, y1 = BAND_BOX
    band_pts = kit.chaikin([P(r0, y0), P(r1, y0), P(r1, y1), P(r0, y1)], BAND_PASSES, closed=True)
    band = kit.revolve(BAND_NAME, band_pts, BAND_SEGMENTS, u, closed=True)
    band.data.materials.append(ctx.material("Gold"))
    kit.shade(band, 40)
    gold = ctx.material("Gold")
    kit.mottle(gold, u, GOLD_TONE[0], GOLD_TONE[1], GOLD_TONE[2])
    ctx.tag(band, KIND_TEXTURED, uniform={MAP_METALNESS: kit.metallic_of(gold), MAP_ROUGHNESS: kit.roughness_of(gold)})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS)
    return [glass, band, fill]
