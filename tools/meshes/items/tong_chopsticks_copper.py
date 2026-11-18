"""tong_chopsticks_copper: a pair of Korean metal chopsticks in hand-planished copper, a turned shaded-brass band on
each grip and a brass cap on each grip end: the copper tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_copper's own settings): copper planished into small facets (a value shift per facet
and a dished bump), a slow mottle, the grips polished by handling, edges rubbed bright, hollows darker; the fittings in
mottled brass, rubbed bright on their crowns. Meshes: the sticks (colour, roughness, normal: the facets need relief,
the rubbed edges and grips a smoother surface) and the fittings, bands and caps (colour; one brass roughness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_copper as SOURCE
from lib.ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS

FINISH = "copper"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
ACCENTS = (T.Accent("Band"), T.Accent("Cap", long=True))
ACCENTS_PART = "Fittings"
CORNER, CORNER_SEGMENTS = 0.25, 4  # metal sticks: gently rounded edges
# the fittings: the brass warmed and darkened toward the copper (fuller saturation, lower value; the finish's own hue)
# with a stronger mottle, so the cap and band read as deliberate dark brass on the copper, not putty
FITTINGS_TONE = dict(value=0.8, sat=1.6)
FITTINGS = T.tuned(SOURCE.BRASS, mottle={"amount": 0.1})

DETAILS = (
    ("grips: band, cap and facets", (-0.36, 0.017, 0.0), 0.34, 25, 50),
    ("grip end, cap", (-0.48, 0.017, 0.0), 0.12, 60, 30),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, accents_name = T.mesh_names(FINISH, ACCENTS_PART)
    stick_f = T.stick_finish(ctx)
    band_f = T.accent_finish(ctx, ACCENTS)
    copper = F.dressed(ctx, stick_f, sticks_name, **T.on_grip(ctx, SOURCE.ARMS))
    brass = F.dressed(ctx, band_f, accents_name, **FITTINGS_TONE, **FITTINGS)
    sticks = T.sticks(ctx, sticks_name, copper, CORNER, CORNER_SEGMENTS)
    fittings = T.accents(ctx, accents_name, brass, CORNER, CORNER_SEGMENTS, ACCENTS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS, MAP_NORMAL)),
            T.tag(ctx, fittings, band_f)]
