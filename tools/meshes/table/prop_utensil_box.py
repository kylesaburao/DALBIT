"""prop_utensil_box: the empty setting's cutlery holder (Props.utensilBox, a sujeo box at the low end of a grill table,
swapped at run time by its existing name), one stage: an oiled walnut box, open at the top, split by a low divider,
the house's flat stainless spoons in one half (three standing bowl-up, fanned so their bowls show, and three
handle-up between them) and six pairs of its flat stainless chopsticks grip-up in the other, each leaning a little out
from its bunch.

Meshes:
- Box: the walnut box on the parts UtensilBox, its walls rounded over at the top and its inside hollowed to a floor,
  with a divider between the parts Spoons and Chopsticks blocks (colour and normal maps: grain and pores, the grain
  running along each wall: _setting.GrainTex).
- Utensils: the spoons on the parts Spoons block and the chopsticks on the parts Chopsticks block, their ends at the
  blocks' top, each cut flat where it meets the box's floor. The chopsticks are the place chopsticks (setting_utensils'
  chopstick_form, read from that item's parts in the same dump); the spoons are the house's long sujeo spoon
  (spoon_form, as long as the chopsticks: a flat handle narrowing from its end to the neck and a thin pressed oval
  bowl, dished and a little wider toward its tip). A handle-up one has the chopsticks' etched band at the same distance
  from its end, a bowl-up spoon plain steel (colour and normal maps: satin brushed steel, the etching;
  _setting.etched_steel and steel_swatch)."""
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
STICK_STATION = 0.1  # studs between a standing utensil's sections: straight, a section at every knot besides
STICK_SEG = 2  # arc segments in a standing utensil's corners: seen from a little way off, lighter than the place set's
BOWL_GRID = 10  # a standing spoon's bowl grid, each way
PAIRS = 6  # pairs of chopsticks
CLEAR = 0.004  # studs kept between two pairs' widest sections
LEAN = math.radians(3.0)  # the lean of a pair at the bunch's edge (none at its middle): the bunch fans out a little
SPOON_FAN = 3  # spoons standing bowl-up, fanned round the bunch's middle, and as many handle-up between them
BOWL_UP = (0.035, math.radians(6.0))  # a bowl-up spoon's foot from the bunch's middle (studs) and its lean outward
HANDLE_UP = (0.09, math.radians(3.0))  # a handle-up spoon's foot from the middle and its lean
# The spoon: as long as the place chopsticks, its handle's end as wide as their grip (both read from their parts). Its
# other sizes are studs, since no dumped piece or Kit value sizes a spoon (the parts Spoons block stands for the bunch).
SPOON_T = 0.016  # the handle's flat sheet
SPOON_NECK = (0.25, 0.028)  # the neck: its share of the handle's length up to the bowl, its width
SPOON_BOWL = (0.185, 0.06, 0.025)  # the oval bowl: its length, half width and depth
SPOON_ENDS = (0.25, 0.5)  # the handle keeps its end width over this share, and narrows to midway to the neck's width
BOWL_SHELL = 0.45  # the pressed bowl's thickness as a share of the handle's: thin sheet, so its edge reads as a rim
BOWL_EGG = 0.08  # the bowl widens by this share toward its tip and narrows as much toward the neck
BOWL_JOIN = 0.012  # studs the neck runs on into the bowl, so the two meet without a gap
WOOD_RELIEF = 0.0008  # studs of grain relief

DETAILS = (
    ("spoon bowls, handle ends, etched bands", (0.0, 0.58, 0.0), 0.5, 25, 30),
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
    m, tx = S.grain_mat(ctx, piece["finish"], ctx.name + "Walnut")
    S.wood(tx, bump=WOOD_RELIEF)
    S.finish(obj, [m])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, piece["finish"]))


def _spots(ctx, block, reach, count):
    """count feet (x, z, yaw) on the parts block's footprint: cells of a grid at least one pair's widest reach plus
    CLEAR across, chosen at random and jittered within, so no two pairs touch."""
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


def _stand(obj, foot, out, lean, length, turn):
    """Stands a utensil built along its local x: turn (4x4) takes it upright with its foot at the origin and its top
    `length` up; it is then leant by `lean` outward along `out` (a horizontal Vector from the bunch's middle) about its
    foot and set at `foot` (x, y, z)."""
    tilt = (mathutils.Matrix.Rotation(lean, 4, mathutils.Vector((out.z, 0.0, -out.x)).normalized())
            if out.length > 1e-6 and lean else mathutils.Matrix.Identity(4))
    obj.data.transform(mathutils.Matrix.Translation(foot) @ tilt @ turn)
    return obj


def _grip_up(length, yaw, under):
    """The turn of a utensil built from its top end (local x 0) down: upright, its top `length` up, turned by yaw
    about the vertical, its section moved `under` along its thickness first."""
    return (mathutils.Matrix.Translation((0.0, length, 0.0)) @ mathutils.Matrix.Rotation(yaw, 4, "Y")
            @ mathutils.Matrix.Rotation(-math.pi / 2, 4, "Z") @ mathutils.Matrix.Translation((0.0, under, 0.0)))


def chopsticks(ctx, block, form, floor, top, steel, parts):
    """The pairs: two sticks face to face, grip up, each pair at its own spot and turn."""
    centre = mathutils.Vector((block["cf"]["pos"][0], 0.0, block["cf"]["pos"][2]))
    x0 = form["knots"][0][0]
    knots = [(x - x0, w, h) for x, w, h in form["knots"]]
    w, h = knots[0][1], knots[0][2]
    edge = math.hypot(block["size"][0] / 2, block["size"][2] / 2)
    for k, (x, z, yaw) in enumerate(_spots(ctx, block, math.hypot(w / 2, h), PAIRS)):
        out = mathutils.Vector((x, 0.0, z)) - centre
        lean = LEAN * min(out.length / edge, 1.0)
        length = (top - floor) / math.cos(lean)
        for side, under in enumerate((0.0, -h)):  # the pair's two sticks, either side of its middle
            stick = S.stick(ctx.mesh_name(CHOPSTICKS, k, side), S.cut_knots(knots, length), STICK_STATION,
                            U.STICK_CORNER, STICK_SEG, flat_end=True, at_knots=True)
            stick.data.materials.append(steel)
            parts.append(_stand(stick, (x, floor, z), out, lean, length, _grip_up(length, yaw, under)))


def spoon_form(chop):
    """The spoon from the place chopsticks' form (setting_utensils.chopstick_form): {t (its sheet), knots (x, width,
    height) of the bar along its x from the handle's end at 0 into the bowl, bowl (its centre x, half length, half
    width, depth)}."""
    length = chop["knots"][-1][0] - chop["knots"][0][0]
    wh = chop["knots"][0][1]
    share, wn = SPOON_NECK
    bowl_l, bowl_b, depth = SPOON_BOWL
    handle = length - bowl_l  # the handle and neck, up to the bowl
    neck0 = handle * (1 - share)
    t = SPOON_T
    knots = [(0.0, wh, t), (neck0 * SPOON_ENDS[0], wh, t), (neck0, wh + (wn - wh) * SPOON_ENDS[1], t),
             ((neck0 + handle) / 2, wn, t), (handle + BOWL_JOIN, wn, t)]
    return {"t": t, "knots": knots, "bowl": (length - bowl_l / 2, bowl_l / 2, bowl_b, depth)}


def spoon_mesh(name, form, x_from):
    """The spoon in its own axes, not placed, cut flat at x_from: the bar from there into the bowl, and the bowl on a
    BOWL_GRID x BOWL_GRID sheet."""
    knots, t = form["knots"], form["t"]
    cx, a, b, depth = form["bowl"]
    bar = S.stick(name + "Bar", S.knots_from(knots, x_from), STICK_STATION, U.STICK_CORNER, STICK_SEG, flat_end=True,
                  at_knots=True)
    shell_t = t * BOWL_SHELL

    def bowl_point(u, v):
        su, sv = 2 * u - 1, 2 * v - 1
        x = su * math.sqrt(max(1 - sv * sv / 2, 0.0))
        z = sv * math.sqrt(max(1 - su * su / 2, 0.0))
        r2 = min(x * x + z * z, 1.0)
        return (cx + a * x, t - shell_t / 2 - depth * (1 - r2) ** 1.2, b * z * (1 + BOWL_EGG * x))

    cup = S.grid_shell(name + "Bowl", BOWL_GRID, BOWL_GRID, bowl_point, shell_t)
    return S.join(name, [bar, cup])


def spoons(ctx, block, form, floor, top, banded, plain, parts):
    """SPOON_FAN spoons bowl-up round the bunch's middle, their concave sides facing out, and as many handle-up
    between them, their flat faces across the bunch."""
    centre = (block["cf"]["pos"][0], block["cf"]["pos"][2])
    t, knots = form["t"], form["knots"]
    cx, a, _, _ = form["bowl"]
    tip = cx + a  # the bowl's end along the spoon's x
    turn0 = kit.rng(ctx, SPOONS).uniform(0, 2 * math.pi)
    for k in range(SPOON_FAN):
        for up, (foot_r, lean) in ((True, BOWL_UP), (False, HANDLE_UP)):
            theta = turn0 + 2 * math.pi * (k + (0.0 if up else 0.5)) / SPOON_FAN
            out = mathutils.Vector((math.cos(theta), 0.0, math.sin(theta)))
            foot = (centre[0] + foot_r * out.x, floor, centre[1] + foot_r * out.z)
            length = (top - floor) / math.cos(lean)
            if up:
                obj = spoon_mesh(ctx.mesh_name("SpoonUp", k), form, tip - length)
                # its x up, its concave side (+y) out along `out`, the cut handle on the floor
                turn = (mathutils.Matrix.Rotation(math.pi - theta, 4, "Y") @ mathutils.Matrix.Rotation(math.pi / 2, 4, "Z")
                        @ mathutils.Matrix.Translation((-(tip - length), -t / 2, 0.0)))
                obj.data.materials.append(plain)
            else:
                obj = S.stick(ctx.mesh_name("SpoonDown", k), S.cut_knots(knots, length), STICK_STATION,
                              U.STICK_CORNER, STICK_SEG, flat_end=True, at_knots=True)
                turn = _grip_up(length, -theta, -t / 2)
                obj.data.materials.append(banded)
            parts.append(_stand(obj, foot, out, lean, length, turn))


def utensils(ctx, floor):
    place = tc.TableCtx(PLACE, ctx.specs, U.NAME)
    chop = U.chopstick_form(place)
    spoon = spoon_form(chop)
    bx, band_l, tone = chop["band"]
    finish = ctx.piece(CHOPSTICKS)["finish"]
    top = ctx.piece(CHOPSTICKS)["cf"]["pos"][1] + ctx.piece(CHOPSTICKS)["size"][1] / 2
    # the band at the place utensils' distance from the end, measured down from the ends at the blocks' top
    banded = S.etched_steel(ctx, finish, ctx.name + "Steel", (top - (bx - chop["knots"][0][0]), band_l, tone),
                            along="Y")
    plain = S.etched_steel(ctx, finish, ctx.name + "PlainSteel", None, along="Y")
    parts = []
    chopsticks(ctx, ctx.piece(CHOPSTICKS), chop, floor, top, banded, parts)
    spoons(ctx, ctx.piece(SPOONS), spoon, floor, top, banded, plain, parts)
    obj = S.join(ctx.mesh_name("Utensils"), parts)
    S.finish(obj, [])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.steel_swatch())


def build(ctx):
    piece = ctx.piece(BOX)
    floor = _base(piece)[1] + piece["size"][1] * FLOOR
    return [box(ctx, floor), utensils(ctx, floor)]
