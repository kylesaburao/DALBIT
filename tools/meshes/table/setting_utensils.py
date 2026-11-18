"""setting_utensils: a diner's place utensils (SettingModels.utensils, recipe Utensils), one stage. Korean flat stainless
chopsticks (a pair in the nested model Chopsticks, which the cosmetic chopsticks flair replaces) and the long sujeo
spoon (nested model Spoon) lie side by side, their eating ends raised on a glazed white ceramic rest with a raised end
each side.

Meshes:
- Rest (root): a saddle bar, its middle at the parts Rest's height where the utensils lie, rising to the RestEnds'
  height at each end.
- Chopstick (model Chopsticks): one stick on the parts Grip/Shank/Tip line, tapering to a rounded tip, with a
  fine cross-ridged grip over the tip's span and an etched diamond band where the parts Band sits; shown twice (the
  second stick by ctx.copy).
- Spoon (model Spoon): a flat handle narrowing from its end to the neck, a thin pressed oval bowl over the two
  SpoonBowl discs, dished and a little wider toward its tip, and the same etched band as the chopsticks at the same
  distance from the handle's end.
Surfaces: satin brushed stainless a shade darker than the house steel (colour and normal maps: the etching and ridges;
_setting.etched_steel and steel_swatch), glazed stoneware (colour)."""
import math

import mathutils

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID, roblox_matrix
from table import _setting as S

NAME = "PlaceUtensils"
CHOPSTICKS, SPOON = "Chopsticks", "Spoon"  # the nested models (SettingModels.utensils)
STEEL, CERAMIC = "Palette.Stainless", "Palette.Ceramic"
STATION = 0.01  # studs between a stick's sections
STICK_CORNER, STICK_SEG = 0.3, 3  # a flat stick's section: corner radius as a share of its thickness, arc segments
TIP_NARROW = 0.7  # a flat stainless chopstick narrows and thins to about this share of the Tip piece at its point
TIP_THIN = 0.85  # its thickness at the Tip piece's middle, a share of the grip's
GRIP_FLAT = 0.6  # the grip keeps its full width over this share of its length, then tapers into the shank
SPOON_ENDS = (0.25, 0.5)  # the handle keeps its end width over this share, and narrows to midway to the neck's width
BOWL_SHELL = 0.45  # the pressed bowl's thickness as a share of the handle's: thin sheet, so its edge reads as a rim
BOWL_NARROW = 0.8  # the bowl's width, a share of the parts SpoonBowl's: an oval about one and a half times as long
BOWL_EGG = 0.08  # it widens by this share toward its tip and narrows as much toward the neck
BOWL_DEEPEN = 1.25  # its depth, a share of the parts SpoonBowl's thickness: dished, still clear of the rest under it
BOWL_JOIN = 0.012  # studs the neck runs on into the bowl, so the two meet without a gap
BOWL_GRID = 18  # the bowl's grid, each way
REST_RISE = (1.6, 0.4)  # the rest's ends rise between these multiples of the RestEnd's length in from its ends
REST_NOSE = 0.012  # studs at each end of the rest rounded in
REST_CORNER, REST_SEG = 0.4, 4

DETAILS = (
    ("chopstick tips on the rest", (0.31, 0.04, 0.1), 0.26, 25, 40),
    ("handle ends, etched bands", (-0.4, 0.02, 0.03), 0.3, 15, 55),
    ("spoon bowl", (0.38, 0.04, -0.09), 0.24, 20, 45),
)


def _frame(piece):
    """A utensil's own frame: the piece's cf, origin moved down to the bar's underside."""
    return S.cf4(piece) @ mathutils.Matrix.Translation((0.0, -piece["size"][1] / 2, 0.0))


def _rgb_mean(piece):
    return sum(piece["resolved"]["rgb"]) / 3


def chopstick_form(ctx):
    """The place chopstick read from its parts (ctx over this item): {frame (the first stick's), grips (each stick's
    Grip, across the pair), knots (x, width, height) along the frame's x from the grip end, band (the etching's centre
    x, length and value: the parts Band's darker steel), ridges (the ridged span x0, x1 over the Tip)}. The utensil box
    prop stands the same chopsticks."""
    grips = sorted(ctx.find("ChopstickGrip"), key=lambda p: p["cf"]["pos"][2])
    first = grips[0]
    frame = _frame(first)

    def along(name):
        p = min(ctx.find(name), key=lambda q: abs(q["cf"]["pos"][2] - first["cf"]["pos"][2]))
        return S.local(frame, p["cf"]["pos"]).x, p

    gx, grip = along("ChopstickGrip")
    sx, shank = along("ChopstickShank")
    tx, tip = along("ChopstickTip")
    bx, band = along("ChopstickBand")
    t_grip = grip["size"][1]
    g0 = gx - grip["size"][0] / 2
    t_end = tx + tip["size"][0] / 2
    knots = [(g0, grip["size"][2], t_grip), (g0 + grip["size"][0] * GRIP_FLAT, grip["size"][2], t_grip),
             (sx, shank["size"][2], t_grip), (tx, tip["size"][2], t_grip * TIP_THIN),
             (t_end, tip["size"][2] * TIP_NARROW, t_grip * TIP_NARROW)]
    tone = _rgb_mean(band) / _rgb_mean(grip)  # the parts Band's darker steel, as the etching's value
    return {"frame": frame, "grips": grips, "knots": knots, "band": (bx, band["size"][0], tone),
            "ridges": (tx - tip["size"][0] / 2, t_end)}


def chopstick(ctx, out, form):
    obj = S.stick(ctx.mesh_name("Chopstick"), form["knots"], STATION, STICK_CORNER, STICK_SEG)
    S.finish(obj, [S.etched_steel(ctx, STEEL, ctx.name + "ChopstickSteel", form["band"], form["ridges"])])
    S.place(obj, form["frame"])
    out.append(ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.steel_swatch(), model=CHOPSTICKS))
    first = form["grips"][0]
    for other in form["grips"][1:]:
        d = mathutils.Vector(other["cf"]["pos"]) - mathutils.Vector(first["cf"]["pos"])
        ctx.copy(obj, roblox_matrix(tuple(d)), model=CHOPSTICKS)


def spoon_form(ctx):
    """The place spoon read from its parts (ctx over this item): {frame (the handle's), t (its sheet), knots (x,
    width, height) of the bar along the frame's x from the handle's end into the bowl, bowl (its centre x, half length,
    half width, depth)}. The utensil box prop stands the same spoons."""
    handle = ctx.piece("SpoonHandle", path=[SPOON])
    neck = ctx.piece("SpoonNeck", path=[SPOON])
    bowls = sorted(ctx.find("SpoonBowl"), key=lambda p: -p["size"][1])
    frame = _frame(handle)
    t = handle["size"][1]
    hx0 = -handle["size"][0] / 2
    hx1 = handle["size"][0] / 2
    nx = S.local(frame, neck["cf"]["pos"]).x
    nx1 = nx + neck["size"][0] / 2
    big, small = bowls[0], bowls[-1]
    bx_big = S.local(frame, big["cf"]["pos"]).x
    bx_small = S.local(frame, small["cf"]["pos"]).x
    b_lo = bx_small - small["size"][1] / 2
    b_hi = bx_big + big["size"][1] / 2
    a, b = (b_hi - b_lo) / 2, big["size"][1] / 2
    cx = (b_hi + b_lo) / 2
    wh, wn = handle["size"][2], neck["size"][2]
    knots = [(hx0, wh, t), (hx0 + handle["size"][0] * SPOON_ENDS[0], wh, t),
             (hx1, wh + (wn - wh) * SPOON_ENDS[1], t), (nx, wn, t), (b_lo + BOWL_JOIN, wn, t)]
    return {"frame": frame, "t": t, "knots": knots,
            "bowl": (cx, a, big["size"][1] / 2 * BOWL_NARROW, big["size"][0] * BOWL_DEEPEN)}


def spoon_mesh(name, form, grid=BOWL_GRID, x_from=None, station=STATION, seg=STICK_SEG):
    """The spoon in its frame's local axes, not placed: the bar from the handle's end (or from x_from, cut flat
    there: a spoon standing bowl-up in the utensil box) into the bowl, and the bowl on a grid x grid sheet."""
    knots, t = form["knots"], form["t"]
    cx, a, b, depth = form["bowl"]
    cut = x_from is not None
    bar = S.stick(name + "Bar", S.knots_from(knots, x_from) if cut else knots, station, STICK_CORNER, seg,
                  flat_end=True, at_knots=cut)
    shell_t = t * BOWL_SHELL

    def bowl_point(u, v):
        su, sv = 2 * u - 1, 2 * v - 1
        x = su * math.sqrt(max(1 - sv * sv / 2, 0.0))
        z = sv * math.sqrt(max(1 - su * su / 2, 0.0))
        r2 = min(x * x + z * z, 1.0)
        return (cx + a * x, t - shell_t / 2 - depth * (1 - r2) ** 1.2, b * z * (1 + BOWL_EGG * x))

    cup = S.grid_shell(name + "Bowl", grid, grid, bowl_point, shell_t)
    return S.join(name, [bar, cup])


def spoon(ctx, out, form, band):
    """The spoon, its etched band at the chopsticks' distance from the end: band (that distance, length, value)."""
    hx0 = form["knots"][0][0]
    obj = spoon_mesh(ctx.mesh_name("Spoon"), form)
    S.finish(obj, [S.etched_steel(ctx, STEEL, ctx.name + "SpoonSteel", (hx0 + band[0], band[1], band[2]))])
    S.place(obj, form["frame"])
    out.append(ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.steel_swatch(), model=SPOON))


def rest(ctx, out):
    bar = ctx.piece("Rest")
    ends = ctx.find("RestEnd")
    w, h = bar["size"][0], bar["size"][1]
    reach = max(abs(e["cf"]["pos"][2]) + e["size"][2] / 2 for e in ends)
    end_l = ends[0]["size"][2]
    top = max(e["cf"]["pos"][1] + e["size"][1] / 2 for e in ends)
    rise = (reach - REST_RISE[0] * end_l, reach - REST_RISE[1] * end_l)
    obj = S.saddle(ctx.mesh_name("Rest"), reach, w, h, top, rise, REST_NOSE, STATION, REST_CORNER, REST_SEG)
    m, tx = S.mat(ctx, CERAMIC, ctx.name + "RestGlaze")
    S.ceramic(tx)
    S.finish(obj, [m])
    S.place(obj, mathutils.Matrix.Translation((bar["cf"]["pos"][0], 0.0, bar["cf"]["pos"][2]))
            @ mathutils.Matrix.Rotation(math.pi / 2, 4, "Y"))
    out.append(ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, CERAMIC)))


def build(ctx):
    out = []
    rest(ctx, out)
    form = chopstick_form(ctx)
    chopstick(ctx, out, form)
    bx, length, tone = form["band"]
    spoon(ctx, out, spoon_form(ctx), (bx - form["knots"][0][0], length, tone))
    return out
