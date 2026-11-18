"""tong_chopsticks_moonstone: a pair of Korean steel chopsticks, a white moonstone sleeve over each grip, beaded
slightly at its ends: the moonstone tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; tongs_moonstone's own settings): brushed steel in fine lengthwise lines, a faint mottle,
edges rubbed bright, hollows darker; the stone with thin veins and soft cloudy patches in its own white, polished
edges. Meshes: the sticks (colour, roughness: the brushing and rubbed edges) and the sleeves (colour; one polished
roughness)."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import tongs_moonstone as SOURCE
from lib.ctx import MAP_COLOR, MAP_ROUGHNESS

FINISH = "moonstone"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
ACCENTS = (T.Accent("Sleeve", long=True, crown_of=T.bead(SOURCE.END_BEAD)),)
ACCENTS_PART = "Sleeves"
CORNER, CORNER_SEGMENTS = 0.25, 4  # metal sticks: gently rounded edges
SLEEVE_CORNER, SLEEVE_SEGMENTS = 0.45, 4  # a polished stone sleeve: well rounded
# the sticks: darker, more strongly brushed steel, so they read as steel beside the stone, not bare aluminium
STEEL_TONE = dict(value=0.78)
STEEL = T.tuned(SOURCE.STEEL, streak={"amount": 0.12, "rough": 0.14})
# the sleeves: a shade under the finish's near-white so the mottle and veins show, rubbed to a brighter, fuller sheen
# on their edges (the finish's own hue)
STONE_TONE = dict(value=0.86, sat=1.2)
STONE = T.tuned(SOURCE.STONE, mottle={"amount": 0.06}, veins={"amount": 0.8},
                wear={"colour": (1.12, 1.6), "amount": 0.6})

DETAILS = (
    ("grips: sleeves", (-0.26, 0.018, 0.0), 0.42, 25, 50),
    ("sleeve ends", (-0.1, 0.018, 0.0), 0.16, 30, 35),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, accents_name = T.mesh_names(FINISH, ACCENTS_PART)
    stick_f = T.stick_finish(ctx)
    sleeve_f = T.accent_finish(ctx, ACCENTS)
    steel = F.dressed(ctx, stick_f, sticks_name, **STEEL_TONE, **T.on_grip(ctx, STEEL))
    stone = F.dressed(ctx, sleeve_f, accents_name, **STONE_TONE, **STONE)
    sticks = T.sticks(ctx, sticks_name, steel, CORNER, CORNER_SEGMENTS)
    sleeves = T.accents(ctx, accents_name, stone, SLEEVE_CORNER, SLEEVE_SEGMENTS, ACCENTS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS)),
            T.tag(ctx, sleeves, sleeve_f)]
