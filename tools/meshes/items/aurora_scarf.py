"""AURORA SCARF (NECK): a silk neckerchief in the northern lights' colours, three glow meshes and no textured mesh.

The same neckerchief form as the other scarves (_neck_kit.Scarf: snug band on the neck form, the fold under it, the
tied knot at the wearer's left front, two unequal tails with a rolled hem), in silk with a lighter drape and wider soft
folds. The game colours every piece (the dump gives each an fx or a Neon finish), so nothing is textured:
  ScarfTeal (glow, glow_finish SilkTeal, fx Drift to SilkRoyal): the band, fold, knot and both tails.
  ScarfRoyalBands (glow, SilkRoyal, Drift to SilkTeal): the two royal silk bands wrapped across the tails.
  ScarfVioletBands (glow, VisorEdge, lit Neon): the two lit violet bands wrapped across the tails.
The NECK stand stays parts (not modelled)."""
import bmesh
import mathutils

from items import _neck_kit as kit
from lib import materials
from lib.ctx import KIND_GLOW

ITEM_ID = "aurora_scarf"
DETAILS = (
    ("tails and bands", (-0.06, -0.25, -0.37), 0.4, 20, 20),
    ("knot", (-0.06, -0.02, -0.33), 0.3, 25, 25),
)
BODY_NAME = "ScarfTeal"
ROYAL_NAME = "ScarfRoyalBands"
VIOLET_NAME = "ScarfVioletBands"

STYLE = kit.ScarfStyle(
    section_exponent=2.4,
    waves=((4, 0.6, 0.006), (7, 2.1, 0.003)),
    band_wobble=0.04,
    fold_wobble=0.07,
    creases=(12, 2.6, 0.005),
    tail_thickness=0.016,
    hem_thickness=0.03,  # the dumped tail sheet (0.015 units) times the unit: the hem keeps the parts' edge
    tail_curl=0.012,
    tail_folds=(0.6, 0.016),
    fold_sharpness=0.7,
    tail_wave=0.03,
    tail_twist=(0.12, -0.15),
    knot_wrap=(0.5, 0.18),
)
BAND_PROUD = 0.006  # studs a band stands off each face of the tail
BAND_WIDEN = 1.03  # a band is a little wider than the tail it wraps
SHEEN_WEIGHT, SHEEN_ROUGHNESS, SHEEN_TINT = 0.5, 0.3, 0.5
GLOW_LIFT = 0.35  # render-only emission of the drifting silk in its own colour, so it reads as game-coloured
RENDER_LIGHTS = ((2.0, 55, 200), (1.5, 35, 90), (1.2, 35, 290), (1.0, 20, 0))  # render-only suns, world-fixed


def _sheen_and_lift(mat):
    b = materials.principled(mat)
    b.inputs["Sheen Weight"].default_value = SHEEN_WEIGHT
    b.inputs["Sheen Roughness"].default_value = SHEEN_ROUGHNESS
    b.inputs["Sheen Tint"].default_value = (SHEEN_TINT, SHEEN_TINT, SHEEN_TINT, 1.0)
    b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value
    b.inputs["Emission Strength"].default_value = GLOW_LIFT


def _band_s(tail, centre, half):
    """The length-fraction range of a dumped band piece (its centre and its extent along the tail)."""
    s = float((centre - tail.c).dot(tail.L)) / tail.hl
    h = half / tail.hl
    return s - h, s + h


def build(ctx):
    scarf = kit.Scarf(ctx, STYLE)
    band = scarf.pieces["Band"][0]
    teal_f, royal_f = band["finish"], band["fxTo"]
    violet_f = next(p["finish"] for p in scarf.pieces["TailBand"] if p["finish"] != royal_f)
    mats = {f: ctx.material(f) for f in (teal_f, royal_f, violet_f)}
    for f in (teal_f, royal_f):
        _sheen_and_lift(mats[f])
    kit.render_suns("AuroraRim", RENDER_LIGHTS)

    body = scarf.body(BODY_NAME, mats[teal_f])
    bms = {royal_f: bmesh.new(), violet_f: bmesh.new()}
    for p in scarf.pieces["TailBand"]:
        pos = mathutils.Vector(ctx.studs(p["cf"]["pos"]))
        tail = min(scarf.tails, key=lambda t: (t.c - pos).length)
        s0, s1 = _band_s(tail, pos, ctx.studs(p["size"])[2] / 2)  # a band's Z is its extent along the tail
        tail.band(bms[p["finish"]], s0, s1, BAND_WIDEN, BAND_PROUD)
    royal = kit.shade_smooth(kit.to_object(ROYAL_NAME, bms[royal_f], mats[royal_f]))
    violet = kit.shade_smooth(kit.to_object(VIOLET_NAME, bms[violet_f], mats[violet_f]))
    return [
        ctx.tag(body, KIND_GLOW, glow_finish=teal_f),
        ctx.tag(royal, KIND_GLOW, glow_finish=royal_f),
        ctx.tag(violet, KIND_GLOW, glow_finish=violet_f),
    ]
