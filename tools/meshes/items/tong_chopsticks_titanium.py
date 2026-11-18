"""tong_chopsticks_titanium: a pair of Korean chopsticks in blasted titanium, a black finely ribbed pad over each
grip: the titanium tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_titanium's own settings): bead-blasted titanium, matter than bare metal, with very
fine streaks and a faint mottle, edges rubbed brighter and smoother, hollows darker; the pads in mottled black,
rubbed lighter on the ribs' crowns. Meshes: the sticks (colour, roughness) and the pads (colour; one plastic
roughness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_titanium as SOURCE
from lib.ctx import MAP_COLOR, MAP_ROUGHNESS

FINISH = "titanium"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
ACCENTS = (T.Accent("Pad", long=True, crown_of=T.ribs(*SOURCE.RIB)),)
ACCENTS_PART = "Pads"
CORNER, CORNER_SEGMENTS = 0.25, 4  # metal sticks: gently rounded edges
PAD_CORNER, PAD_SEGMENTS = 0.45, 4  # a moulded pad: well rounded
# the pads: lifted from the finish's near-black to a dark grey under the titanium, the ribs' crowns rubbed lighter so
# they catch the light, and a fine moulded grain at the titanium's own grain scale
PAD_TONE = dict(value=5.0)
PAD = T.tuned(SOURCE.PAD, wear={"amount": 0.8}, streak={"scale": SOURCE.TI["streak"]["scale"], "amount": 0.06})

DETAILS = (
    ("grips: ribbed pads", (-0.27, 0.018, 0.0), 0.34, 25, 50),
    ("pad, top", (-0.27, 0.018, 0.0), 0.14, 0, 80),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, accents_name = T.mesh_names(FINISH, ACCENTS_PART)
    stick_f = T.stick_finish(ctx)
    pad_f = T.accent_finish(ctx, ACCENTS)
    ti = F.dressed(ctx, stick_f, sticks_name, **T.on_grip(ctx, SOURCE.TI))
    pad = F.dressed(ctx, pad_f, accents_name, **PAD_TONE, **PAD)
    sticks = T.sticks(ctx, sticks_name, ti, CORNER, CORNER_SEGMENTS)
    pads = T.accents(ctx, accents_name, pad, PAD_CORNER, PAD_SEGMENTS, ACCENTS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS)),
            T.tag(ctx, pads, pad_f)]
