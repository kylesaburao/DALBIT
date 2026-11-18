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

DETAILS = (
    ("grips: sleeves", (-0.26, 0.018, 0.0), 0.42, 25, 50),
    ("sleeve ends", (-0.1, 0.018, 0.0), 0.16, 30, 35),
    ("tips", (0.42, 0.006, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, accents_name = T.mesh_names(FINISH, ACCENTS_PART)
    stick_f = T.stick_finish(ctx)
    sleeve_f = T.accent_finish(ctx, ACCENTS)
    steel = F.dressed(ctx, stick_f, sticks_name, **T.on_grip(ctx, SOURCE.STEEL))
    stone = F.dressed(ctx, sleeve_f, accents_name, **SOURCE.STONE)
    sticks = T.sticks(ctx, sticks_name, steel, CORNER, CORNER_SEGMENTS)
    sleeves = T.accents(ctx, accents_name, stone, SLEEVE_CORNER, SLEEVE_SEGMENTS, ACCENTS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR, MAP_ROUGHNESS)),
            T.tag(ctx, sleeves, sleeve_f)]
