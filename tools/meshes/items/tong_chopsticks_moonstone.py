"""tong_chopsticks_moonstone: a pair of Korean chopsticks in moonstone, a moonstone sleeve over each grip, beaded slightly
at its ends: the moonstone tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_moonstone's own stone settings): the stone with thin veins and soft cloudy patches
in its own white, polished edges rubbed to a brighter sheen; the sticks a shade deeper than the sleeves, so the sleeves
stand out. One mesh, the sticks and sleeves together (one finish: colour; one stone roughness and metalness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_moonstone as SOURCE

FINISH = "moonstone"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
# a smooth sleeve needs fewer rows than a ribbed pad: two over each rounded shoulder (T.SHOULDER) and a few over the
# end bead, so the pair stays near the other items' weight
SLEEVE_STATION = T.SHOULDER / 2
SLEEVES = (T.Accent("Sleeve", long=True, crown_of=T.bead(SOURCE.END_BEAD), station=SLEEVE_STATION),)
# softly rounded stone sections; three arc segments a corner read as smooth as four at a stick's few hundredths of a
# stud
CORNER, CORNER_SEGMENTS = 0.3, 3
SLEEVE_CORNER, SLEEVE_SEGMENTS = 0.45, 3
# the stone: a shade under the finish's near-white so the mottle and veins show, rubbed to a brighter, fuller sheen on
# its edges (the finish's own hue); the sticks a shade deeper than the sleeves
STONE = T.tuned(SOURCE.STONE, mottle={"amount": 0.06}, veins={"amount": 0.8},
                wear={"colour": (1.12, 1.6), "amount": 0.6})
SLEEVE_TONE = dict(value=0.86, sat=1.2)
STICK_TONE = dict(value=0.78, sat=1.2)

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
    sleeves = T.accent_parts(ctx, sleeve, SLEEVE_CORNER, SLEEVE_SEGMENTS, SLEEVES)
    mesh = T.sticks(ctx, name, stick, CORNER, CORNER_SEGMENTS, extra=((sleeve, sleeves),))
    return [T.tag(ctx, mesh, stick_f)]
