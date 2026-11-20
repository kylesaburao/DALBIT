"""tong_chopsticks_moonstone: a pair of Korean chopsticks in moonstone, a moonstone sleeve over each grip, beaded slightly
at its ends: the moonstone tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_moonstone's own stone: its colour, thin veins and rubbed-bright polished edges, in the
finish's own hue and saturation) with soft milky clouds drifting along the length, lighter and glossier at their cores,
so the stone reads as milky and polished rather than as a flat matte; the sticks a shade deeper than the sleeves, so the
sleeves stand out. One mesh, the sticks and sleeves together (one finish: colour; roughness baked, one metalness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_moonstone as SOURCE
from lib.ctx import MAP_COLOR, MAP_ROUGHNESS

FINISH = "moonstone"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
# a smooth sleeve's rows only where its section changes (T.smooth_sleeves): many over each rounded shoulder, so the
# blend from the stick reads smooth, and over the end bead, none over the constant middle
SLEEVES = (T.Accent("Sleeve", long=True, crown_of=T.bead(SOURCE.END_BEAD)),)
SHOULDER_ROWS, BEAD_ROWS = 8, 5
# softly rounded stone sections; the sleeves' profile is finer than the sticks' because it spends no rows on its middle
CORNER, CORNER_SEGMENTS = 0.3, 3
SLEEVE_CORNER, SLEEVE_SEGMENTS = 0.45, 4
# the stone: the tongs' own settings (colour, veins, rubbed edges at its sheen), with the grain taken out: no fine
# mottle, the veins' fine cloud left to the milky layer, the veins coarser, the edge rub's breakup soft, and the veins'
# veil at the finish's own saturation (the tongs' 1.5x on a stick's thin section reads as a cream cast)
STONE = T.tuned(SOURCE.STONE, mottle=None,
                veins={"scale": 14.0, "cloud": (SOURCE.STONE["veins"]["cloud"][0], 1.0), "cloud_amount": 0.0},
                wear={"amount": 0.6, "breakup": 45.0})
# the milky layer (T.milky): clouds elongated along the length (cells per unit along x, then across), lighter and
# glossier at their cores, drawn back toward the pearl where they peak; the sticks a shade deeper than the sleeves
MILKY = dict(scale=(5.0, 20.0, 20.0), offset=3.3, gain=(0.9, 1.12), cool=0.35, rough_swing=0.08)
SLEEVE_TONE = dict(value=1.0)
STICK_TONE = dict(value=0.92)

DETAILS = (
    ("grips: sleeves", (-0.26, 0.018, 0.0), 0.42, 25, 50),
    ("sleeve ends", (-0.1, 0.018, 0.0), 0.16, 30, 35),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    name = T.sticks_name(FINISH)
    stick_f = T.stick_finish(ctx)
    sleeve_f = T.accent_finish(ctx, SLEEVES)
    assert sleeve_f == stick_f, "the sleeves join the sticks' mesh only in the sticks' finish (%s, %s)" % (
        sleeve_f, stick_f)
    stick = F.dressed(ctx, stick_f, name, **STICK_TONE, **T.on_grip(ctx, STONE))
    sleeve = F.dressed(ctx, sleeve_f, name + "Sleeve", **SLEEVE_TONE, **STONE)
    T.milky(ctx, stick_f, stick, **STICK_TONE, **MILKY)
    T.milky(ctx, sleeve_f, sleeve, **SLEEVE_TONE, **MILKY)
    sleeves = T.smooth_sleeves(ctx, sleeve, SLEEVE_CORNER, SLEEVE_SEGMENTS, SLEEVES, SHOULDER_ROWS, BEAD_ROWS)
    mesh = T.sticks(ctx, name, stick, CORNER, CORNER_SEGMENTS, extra=((sleeve, sleeves),))
    return [T.tag(ctx, mesh, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS))]
