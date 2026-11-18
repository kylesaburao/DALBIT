"""prop_chopstick_rest: the empty setting's per-place chopstick rest (Props.chopstickRest, swapped at run time by its
existing name), one stage: a small glazed white stoneware rest, dipped in the middle where the chopsticks lie and
rising to a rounded end each side, in the look of the place utensils' rest (setting_utensils).

Mesh: Rest, the saddle bar on the parts ChopstickRest's footprint and height (colour: the glaze's cloud and iron
specks)."""
import math

import mathutils

from lib.table_ctx import MAP_COLOR, ROLE_SOLID
from table import _setting as S
from table import setting_utensils as U

NAME = "ChopstickRest"
REST = "ChopstickRest"  # the parts Props.chopstickRest names
DIP = 0.55  # the middle's height, a share of the ends': the chopsticks lie in the dip
RISE = (0.3, 0.75)  # the ends rise between these shares of the half length from the middle
NOSE = 0.15  # each end is rounded in over this share of the half length
STATION = 0.006  # studs between sections along it

DETAILS = (
    ("saddle and glaze", (0.0, 0.04, 0.0), 0.36, 30, 30),
    ("rounded end", (0.12, 0.03, 0.0), 0.14, 60, 20),
)


def build(ctx):
    piece = ctx.piece(REST)
    sx, h, sz = piece["size"]
    reach, width = max(sx, sz) / 2, min(sx, sz)
    obj = S.saddle(ctx.mesh_name("Body"), reach, width, h * DIP, h, (reach * RISE[0], reach * RISE[1]), reach * NOSE,
                   STATION, U.REST_CORNER, U.REST_SEG)
    m, t = S.mat(ctx, piece["finish"], ctx.name + "Glaze")
    S.ceramic(t)
    S.finish(obj, [m])
    turn = mathutils.Matrix.Rotation(math.pi / 2, 4, "Y") if sz > sx else mathutils.Matrix.Identity(4)  # along z
    S.place(obj, S.cf4(piece) @ mathutils.Matrix.Translation((0.0, -h / 2, 0.0)) @ turn)
    return [ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, piece["finish"]))]
