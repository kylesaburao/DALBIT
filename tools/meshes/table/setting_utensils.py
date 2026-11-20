"""setting_utensils: a diner's place utensils (SettingModels.utensils, recipe Utensils), one stage. A pair of Korean
flat stainless chopsticks (the nested model Chopsticks, which the cosmetic chopsticks flair replaces) lies with its
eating ends raised on a glazed white ceramic rest with a raised end each side. The seat CHOPSTICKS in the hand take
the Chopsticks model's mesh (docs/detail-notes/74/two-tools-contract.md section 5).

Meshes:
- Rest (root): a saddle bar, its middle at the parts Rest's height where the utensils lie, rising to the RestEnds'
  height at each end.
- Chopstick (model Chopsticks): one stick on the parts Grip/Shank/Tip line, tapering to a rounded tip, with a
  fine cross-ridged grip over the tip's span and an etched diamond band where the parts Band sits; shown twice (the
  second stick by ctx.copy).
Surfaces: satin brushed stainless a shade darker than the house steel (colour and normal maps: the etching and ridges;
_setting.etched_steel and steel_swatch), glazed stoneware (colour)."""
import math

import mathutils

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID, roblox_matrix
from table import _setting as S

NAME = "PlaceUtensils"
CHOPSTICKS = "Chopsticks"  # the nested model (SettingModels.utensils)
STEEL, CERAMIC = "Palette.Stainless", "Palette.Ceramic"
STATION = 0.01  # studs between a stick's sections
STICK_CORNER, STICK_SEG = 0.3, 3  # a flat stick's section: corner radius as a share of its thickness, arc segments
TIP_NARROW = 0.7  # a flat stainless chopstick narrows and thins to about this share of the Tip piece at its point
TIP_THIN = 0.85  # its thickness at the Tip piece's middle, a share of the grip's
GRIP_FLAT = 0.6  # the grip keeps its full width over this share of its length, then tapers into the shank
REST_RISE = (1.6, 0.4)  # the rest's ends rise between these multiples of the RestEnd's length in from its ends
REST_NOSE = 0.012  # studs at each end of the rest rounded in
REST_CORNER, REST_SEG = 0.4, 4

DETAILS = (
    ("chopstick tips on the rest", (0.31, 0.04, 0.0), 0.26, 25, 40),
    ("handle ends, etched bands", (-0.4, 0.02, 0.0), 0.3, 15, 55),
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


def chopstick(ctx, out, form, model=CHOPSTICKS, token="Chopstick"):
    """The pair from `form`: one stick mesh named by `token`, shown on each grip, in the nested `model` (None: the
    item's root, as the held pair is)."""
    obj = S.stick(ctx.mesh_name(token), form["knots"], STATION, STICK_CORNER, STICK_SEG)
    S.finish(obj, [S.etched_steel(ctx, STEEL, ctx.name + "ChopstickSteel", form["band"], form["ridges"])])
    S.place(obj, form["frame"])
    out.append(ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.steel_swatch(), model=model))
    first = form["grips"][0]
    for other in form["grips"][1:]:
        d = mathutils.Vector(other["cf"]["pos"]) - mathutils.Vector(first["cf"]["pos"])
        ctx.copy(obj, roblox_matrix(tuple(d)), model=model)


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
    chopstick(ctx, out, chopstick_form(ctx))
    return out
