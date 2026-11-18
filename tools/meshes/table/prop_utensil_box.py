"""prop_utensil_box: the empty setting's cutlery holder (Props.utensilBox, a sujeo box at the low end of a grill table,
swapped at run time by its existing name), one stage: an oiled walnut box, open at the top, split by a low divider,
the house's flat stainless spoons standing handle-up in one half and its flat stainless chopsticks grip-up in the
other, each leaning a little out from its bunch.

Meshes:
- Box: the walnut box on the parts UtensilBox, its walls rounded over at the top and its inside hollowed to a floor,
  with a divider between the parts Spoons and Chopsticks blocks (colour and normal maps: grain and pores).
- Utensils: the spoons on the parts Spoons block and the chopsticks on the parts Chopsticks block, their ends at the
  blocks' top. Each is the place utensil (setting_utensils' chopstick_form and spoon_form, read from that item's parts
  in the same dump) cut flat where it meets the box's floor, with the same etched band at the same distance from its
  end (colour and normal maps: brushed steel and the etching)."""
import math

import mathutils

from lib import table_ctx as tc
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID
from table import _kit as kit
from table import _setting as S
from table import setting_utensils as U

NAME = "CutleryBox"
BOX, SPOONS, CHOPSTICKS = "UtensilBox", "Spoons", "Chopsticks"  # the parts Props.utensilBox names
PLACE = "setting_utensils"  # the dump item whose parts give the place utensils' form
CORNER = 0.03  # studs: the box's rounded corners in plan
EASE = 0.006  # studs: the box's eased bottom edge and the inside floor's fillet
WALL = 0.016  # studs: the walls' thickness
LIP = 0.4  # the rounded-over top of a wall, its radius a share of the wall
FLOOR = 0.15  # the inside floor's height, a share of the box's: a deep box, the utensils standing well down in it
DIVIDER = (0.012, 0.03)  # studs: the divider's thickness and how far its top stands below the rim
DIVIDER_EASE = 0.003  # studs: its rounded top edges
STICK_STATION = 0.05  # studs between a standing utensil's sections (straight, so a few are enough)
COUNT = {SPOONS: 8, CHOPSTICKS: 12}  # utensils in each bunch: eight spoons, six pairs of chopsticks
CLEAR = 0.004  # studs kept between two utensils' widest sections
LEAN = math.radians(4.0)  # the lean of a utensil at the bunch's edge (none at its middle): the bunch fans out a little
WOOD_RELIEF = 0.0008  # studs of grain relief

DETAILS = (
    ("handle ends, etched bands", (0.0, 0.6, 0.0), 0.5, 25, 35),
    ("walnut corner and rim", (0.33, 0.3, 0.16), 0.16, 35, 25),
    ("inside the box", (0.0, 0.35, 0.0), 0.75, 15, 75),
)


def _base(piece):
    """The parts box's bottom centre (x, y, z) in the item frame."""
    x, y, z = piece["cf"]["pos"]
    return x, y - piece["size"][1] / 2, z


def box(ctx, floor):
    """The walnut box; floor is the inside floor's height in the item frame."""
    piece = ctx.piece(BOX)
    length, height, width = piece["size"]
    bx, by, bz = _base(piece)
    inside = floor - by
    r = WALL * LIP
    lip = [(r * (1 - math.cos(math.pi / 2 * k / 4)), height - r + r * math.sin(math.pi / 2 * k / 4)) for k in range(5)]
    lip += [(WALL - r + r * math.sin(math.pi / 2 * k / 4), height - r * (1 - math.cos(math.pi / 2 * k / 4)))
            for k in range(5)]
    prof = [(EASE, 0.0), (0.0, EASE), (0.0, height - r)] + lip[1:] + [(WALL, inside + EASE), (WALL + EASE, inside)]
    shell = S.rrect(ctx.mesh_name("Shell"), length / 2, width / 2, CORNER, prof, cap_bottom=True, cap_top=True)
    shell.data.transform(mathutils.Matrix.Translation((bx, by, bz)))
    xs = sorted(ctx.piece(n)["cf"]["pos"][0] for n in (SPOONS, CHOPSTICKS))
    t, below = DIVIDER
    inner = width / 2 - WALL + EASE  # the divider runs into the walls, so no gap shows at its ends
    divider = S.rrect(ctx.mesh_name("Divider"), t / 2, inner, DIVIDER_EASE,
                      S.round_profile(height - inside - below, DIVIDER_EASE, bottom=False), cap_bottom=True,
                      cap_top=True)
    divider.data.transform(mathutils.Matrix.Translation(((xs[0] + xs[1]) / 2, floor, bz)))
    obj = S.join(ctx.mesh_name("Box"), [shell, divider])
    m, tx = S.mat(ctx, piece["finish"], ctx.name + "Walnut")
    S.wood(tx, bump=WOOD_RELIEF)
    S.finish(obj, [m])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, piece["finish"]))


def _spots(ctx, block, reach, count):
    """count bottoms (x, z) on the parts block's footprint: cells of a grid at least one utensil's widest reach plus
    CLEAR across, chosen at random and jittered within, so no two utensils touch."""
    rnd = kit.rng(ctx, block["name"])
    sx, _, sz = block["size"]
    cell = 2 * reach + CLEAR
    nx, nz = max(int(sx // cell), 1), max(int(sz // cell), 1)
    cx, cz = sx / nx, sz / nz
    cells = rnd.sample([(i, j) for i in range(nx) for j in range(nz)], min(count, nx * nz))
    x0, z0 = block["cf"]["pos"][0] - sx / 2, block["cf"]["pos"][2] - sz / 2
    jx, jz = max(cx / 2 - reach - CLEAR / 2, 0.0), max(cz / 2 - reach - CLEAR / 2, 0.0)
    return [(x0 + cx * (i + 0.5) + rnd.uniform(-jx, jx), z0 + cz * (j + 0.5) + rnd.uniform(-jz, jz), rnd.uniform(0, math.pi))
            for i, j in cells]


def _bunch(ctx, block, knots, floor, count, parts):
    """The utensils of one bunch, standing on the floor with their ends at the block's top, each a stick from its end
    (local x 0) cut flat at the floor, leaning out from the bunch's middle in proportion to its distance from it."""
    top = block["cf"]["pos"][1] + block["size"][1] / 2
    centre = mathutils.Vector((block["cf"]["pos"][0], 0.0, block["cf"]["pos"][2]))
    w, h = knots[0][1], knots[0][2]
    reach = math.hypot(w / 2, h / 2)
    spots = _spots(ctx, block, reach, count)
    edge = math.hypot(block["size"][0] / 2, block["size"][2] / 2)
    for k, (x, z, yaw) in enumerate(spots):
        out = mathutils.Vector((x, 0.0, z)) - centre
        lean = LEAN * min(out.length / edge, 1.0)
        length = (top - floor) / math.cos(lean)
        stick = S.stick(ctx.mesh_name(block["name"], k), S.cut_knots(knots, length), STICK_STATION, U.STICK_CORNER,
                        U.STICK_SEG, flat_end=True)
        tilt = (mathutils.Matrix.Rotation(lean, 4, mathutils.Vector((out.z, 0.0, -out.x)).normalized())
                if out.length > 1e-6 else mathutils.Matrix.Identity(4))
        stick.data.transform(mathutils.Matrix.Translation((x, floor, z)) @ tilt
                             @ mathutils.Matrix.Translation((0.0, length, 0.0)) @ mathutils.Matrix.Rotation(yaw, 4, "Y")
                             @ mathutils.Matrix.Rotation(-math.pi / 2, 4, "Z")
                             @ mathutils.Matrix.Translation((0.0, -h / 2, 0.0)))
        parts.append(stick)


def utensils(ctx, floor):
    place = tc.TableCtx(PLACE, ctx.specs, U.NAME)
    chop = U.chopstick_form(place)
    spoon = U.spoon_form(place)
    g0 = chop["knots"][0][0]
    bx, band_l, tone = chop["band"]
    parts = []
    for name, form in ((CHOPSTICKS, chop), (SPOONS, spoon)):
        x0 = form["knots"][0][0]
        knots = [(x - x0, w, h) for x, w, h in form["knots"]]
        _bunch(ctx, ctx.piece(name), knots, floor, COUNT[name], parts)
    top = ctx.piece(CHOPSTICKS)["cf"]["pos"][1] + ctx.piece(CHOPSTICKS)["size"][1] / 2
    obj = S.join(ctx.mesh_name("Utensils"), parts)
    steel = ctx.piece(CHOPSTICKS)["finish"]
    # the band at the place utensils' distance from the end, measured down from the ends at the blocks' top
    S.finish(obj, [S.etched_steel(ctx, steel, ctx.name + "Steel", (top - (bx - g0), band_l, tone), along="Y")])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, steel))


def build(ctx):
    piece = ctx.piece(BOX)
    floor = _base(piece)[1] + piece["size"][1] * FLOOR
    return [box(ctx, floor), utensils(ctx, floor)]
