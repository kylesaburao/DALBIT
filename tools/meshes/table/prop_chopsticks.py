"""prop_chopsticks: the Edit-time place setting's chopstick pair (Props.chopsticks, one block before anyone sits), one
stage: two Korean flat stainless chopsticks lying side by side on the table, in the place chopsticks' look (the
etched diamond band near the grip end, fine cross ridges over the eating ends).

Mesh: Chopstick, one stick shown twice (the second by ctx.copy), the pair filling the parts block's length and width.
The block's height is the pair's only stand-in: a flat stick lies far thinner (STICK_T below), so the mesh box is
lower than the block's."""
import mathutils

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID, roblox_matrix
from table import _setting as S

NAME = "PropChopsticks"
STEEL = "Palette.Stainless"
GAP = 0.2  # the space between the two sticks, a share of the pair's width
STICK_T = 0.4  # a flat stick's thickness, a share of its grip's width
TIP_W = 0.55  # the stick's width at its point, a share of its grip's: flat stainless chopsticks taper to about half
GRIP_FLAT = 0.25  # the grip keeps its full width over this share of the length, then tapers
TIP_THIN = 0.75  # the thickness at the point, a share of the grip's
BAND = (0.07, 0.03)  # the etched band's middle from the grip end and its length, shares of the length
RIDGES = 0.3  # the eating end's cross ridges cover this share of the length
BAND_TONE = 0.7  # the etching's value over the steel (the place chopsticks' band reads this dark)
STATION = 0.012  # studs between sections
CORNER, SEG = 0.3, 3

DETAILS = (
    ("grip ends, etched bands", (-0.52, 0.02, 0.0), 0.25, 20, 50),
    ("eating ends", (0.5, 0.02, 0.0), 0.25, 20, 50),
)


def build(ctx):
    block = ctx.piece("Chopsticks")
    length, _, width = block["size"]
    w = width * (1 - GAP) / 2
    t = w * STICK_T
    x0, x1 = -length / 2, length / 2
    knots = [(x0, w, t), (x0 + length * GRIP_FLAT, w, t), (x1, w * TIP_W, t * TIP_THIN)]
    obj = S.stick(ctx.mesh_name("Chopstick"), knots, STATION, CORNER, SEG)
    band = (x0 + length * BAND[0], length * BAND[1], BAND_TONE)
    S.finish(obj, [S.etched_steel(ctx, STEEL, ctx.name + "Steel", band, (x1 - length * RIDGES, x1))])
    centre = block["cf"]["pos"]
    base = block["cf"]["pos"][1] - block["size"][1] / 2
    off = (w + width * GAP) / 2
    S.place(obj, mathutils.Matrix.Translation((centre[0], base, centre[2] - off)))
    out = [ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, STEEL))]
    ctx.copy(obj, roblox_matrix((0.0, 0.0, 2 * off)))
    return out
