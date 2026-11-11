"""SMOKE GLASS SOJU CUP (CUP slot): a heavy smoked-glass cup: a thick round puck of a base, an eight-sided wall flaring
to a lip, crisp bevelled ridges between the facets, a thick polished lip and a faceted inside. One textured
transparent mesh SmokeCup (the glass: a colour map, uniform roughness and metalness) and the KIND_LIQUID SmokeCupFill,
eight-sided like the inside. Colour: a faint cloudiness in the smoked glass, deeper through the thick base.

Item units (origin the centre of the base underside, y up); Blender axes: item y is Blender Z."""
from items import _cup_kit as kit
from items._cup_kit import P
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

BODY_NAME = "SmokeCup"
FILL_NAME = "SmokeCupFill"
FACETS = 8
SEGMENTS = 64  # 8 per facet: the round base is smooth, the facets flat
CHAIKIN_PASSES = 1
BEVEL = 0.0025  # studs: the ridge bevel between facets
BEVEL_SEGMENTS = 3

TONE = (15.0, 0.06)  # (cells per item unit, value swing): uneven smoke in the glass
THICK_BASE = (0.24, 0.12, 0.18)  # (fades by y, full at y, value): the thick base reads darker

DETAILS = (
    ("lip and facet ridges", (0.0, 0.93, -0.58), 0.42, 22, -5),
    ("base and wall join", (0.0, 0.2, -0.5), 0.6, 20, 20),
    ("inside, top", (0.0, 0.5, 0.0), 1.2, 0, 70),
)


def profile():
    outer = [P(0, 0.03), P(0.36, 0.03), P(0.43, 0.0), P(0.48, 0.0), P(0.50, 0.02), P(0.50, 0.17),
             P(0.507, 0.19, 0.4), P(0.515, 0.22, 1), P(0.52, 0.3, 1), P(0.58, 0.92, 1), P(0.589, 0.94, 1)]
    lip = [P(0.593, 0.953, 1), P(0.585, 0.963, 1), P(0.56, 0.966, 1), P(0.535, 0.964, 1), P(0.522, 0.95, 1)]
    inner = [P(0, 0.2), P(0.40, 0.2), P(0.43, 0.206, 0.5), P(0.455, 0.23, 1), P(0.51, 0.92, 1), P(0.516, 0.94, 1)]
    return outer + lip + inner[::-1]


def build(ctx):
    u = ctx.unit
    base = kit.chaikin(profile(), CHAIKIN_PASSES)
    body = kit.revolve(BODY_NAME, base, SEGMENTS, u, facets=FACETS)
    body.data.materials.append(ctx.material("SmokedGlass"))
    geometry.bevel(body, BEVEL, BEVEL_SEGMENTS)
    geometry.apply_modifiers(body)
    kit.shade(body, 25)
    glass = ctx.material("SmokedGlass")
    kit.glassy(glass)
    kit.mottle(glass, u, TONE[0], TONE[1])
    kit.shift(glass, kit.height(glass, u, THICK_BASE[0], THICK_BASE[1]), value=-THICK_BASE[2])
    ctx.tag(body, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: kit.roughness_of(ctx.material("SmokedGlass"))})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS, facets=FACETS)
    return [body, fill]
