"""tong_chopsticks_gilt: a pair of flat Korean chopsticks in gold leaf, two turned shaded-brass bands on each grip: the
gilt tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_gilt's own leaf and collar settings): the leaf's fine crinkle as a value shimmer, a
slow mottle, the gilding rubbed through to the darker brass ground on the edges and along the grips, hollows darker;
the bands in mottled brass, rubbed bright. Meshes: the sticks (colour, roughness: the rubbed-through brass is rougher
than the leaf) and the bands (colour; one brass roughness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_gilt as SOURCE
from lib.ctx import MAP_COLOR, MAP_ROUGHNESS

FINISH = "gilt"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
ACCENTS = (T.Accent("Band"),)
ACCENTS_PART = "Bands"
CORNER, CORNER_SEGMENTS = 0.25, 4  # flat metal sticks: gently rounded edges
# the leaf on a thin stick: a stronger crinkle and mottle, rubbed through in larger patches, so it reads as leaf, not
# one flat gold
LEAF = dict(streak={"amount": 0.12}, mottle={"amount": 0.12}, wear={"breakup": 60.0})
# the bands: a brighter, fuller brass, so they stand out from the leaf rather than read dark
BAND_TONE = dict(value=1.4, sat=1.3)

DETAILS = (
    ("grips: bands", (-0.28, 0.012, 0.0), 0.3, 25, 50),
    ("grip, top", (-0.3, 0.012, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, accents_name = T.mesh_names(FINISH, ACCENTS_PART)
    stick_f = T.stick_finish(ctx)
    band_f = T.accent_finish(ctx, ACCENTS)
    leaf, ground_rough = SOURCE.leaf(ctx, band_f)
    gilt = F.dressed(ctx, stick_f, sticks_name,
                     **T.on_grip(ctx, T.tuned(leaf, grip=SOURCE.grip(ground_rough), **LEAF)))
    brass = F.dressed(ctx, band_f, accents_name, **BAND_TONE, **SOURCE.COLLAR)
    sticks = T.sticks(ctx, sticks_name, gilt, CORNER, CORNER_SEGMENTS)
    bands = T.accents(ctx, accents_name, brass, CORNER, CORNER_SEGMENTS, ACCENTS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS)),
            T.tag(ctx, bands, band_f)]
