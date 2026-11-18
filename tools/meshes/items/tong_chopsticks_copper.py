"""tong_chopsticks_copper: a pair of Korean metal chopsticks in hand-planished copper, a darker copper cap on each grip
end and a turned shaded-brass band on each grip: the copper tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_copper's own settings): copper planished into small facets (a value shift per facet
and a dished bump), a slow mottle, the grips polished by handling, edges rubbed bright, hollows darker; the caps the
same copper, darker and unhandled; the bands in mottled brass, rubbed bright on their crowns. Meshes: the sticks with
the caps (colour, roughness, normal: the facets need relief, the rubbed edges and grips a smoother surface) and the
bands (colour; one brass roughness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_copper as SOURCE
from lib.ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS

FINISH = "copper"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
CAPS = (T.Accent("Cap", long=True),)  # the sticks' own finish: joined into the sticks' mesh
BANDS = (T.Accent("Band"),)
BANDS_PART = "Bands"
CORNER, CORNER_SEGMENTS = 0.25, 4  # metal sticks: gently rounded edges
# the caps: the sticks' planished copper, darker and with no handled band, so each reads as a deliberate end piece
CAP_TONE = dict(value=0.7)
CAP = {k: v for k, v in SOURCE.ARMS.items() if k != "grip"}
# the bands: the brass warmed and darkened (fuller saturation, lower value; the finish's own hue) with a stronger
# mottle, so they read as deliberate dark brass on the copper, not putty
BANDS_TONE = dict(value=0.8, sat=1.6)
BANDS_LOOK = T.tuned(SOURCE.BRASS, mottle={"amount": 0.1})

DETAILS = (
    ("grips: band, cap and facets", (-0.36, 0.017, 0.0), 0.34, 25, 50),
    ("grip end, cap", (-0.48, 0.017, 0.0), 0.12, 60, 30),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, bands_name = T.mesh_names(FINISH, BANDS_PART)
    stick_f = T.stick_finish(ctx)
    cap_f = T.accent_finish(ctx, CAPS)
    assert cap_f == stick_f, "the caps join the sticks' mesh only in the sticks' finish (%s, %s)" % (cap_f, stick_f)
    band_f = T.accent_finish(ctx, BANDS)
    copper = F.dressed(ctx, stick_f, sticks_name, **T.on_grip(ctx, SOURCE.ARMS))
    cap = F.dressed(ctx, cap_f, sticks_name + "Cap", **CAP_TONE, **CAP)
    brass = F.dressed(ctx, band_f, bands_name, **BANDS_TONE, **BANDS_LOOK)
    caps = T.accent_parts(ctx, cap, CORNER, CORNER_SEGMENTS, CAPS)
    sticks = T.sticks(ctx, sticks_name, copper, CORNER, CORNER_SEGMENTS, extra=((cap, caps),))
    bands = T.accents(ctx, bands_name, brass, CORNER, CORNER_SEGMENTS, BANDS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS, MAP_NORMAL)),
            T.tag(ctx, bands, band_f)]
