"""setting_tools: the table's meat scissors on their walnut rest (SettingModels.tools, recipe ToolRest), one stage,
the scissors on the rest's middle: decor at the table's centre. The seat SCISSORS in the hand take the Scissors
model's meshes (docs/detail-notes/74/two-tools-contract.md section 5).

Meshes:
- Tray (root): an oiled walnut board inside a pressed stainless edge band that wraps its sides and stands up as the
  parts TrayLip round the top; the board's top at the parts Tray's top, where the scissors lie.
- TrayBand (root): that stainless band.
- ScissorSteel (model Scissors): two stainless blades, tapering to a point, their cutting edges ground bright and
  facing each other, crossed at the parts pivot under a slotted pivot screw.
- ScissorGrips (model Scissors): the black moulded handles: a sleeve over each shank and an oval finger loop on the
  parts ScissorLoop ring.
Surfaces: brushed stainless, oiled walnut (colour and normal maps: grain and pores), moulded black plastic."""
import math

import mathutils

from items import _chop_kit as C
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID
from table import _setting as S

NAME = "ToolTray"
SCISSORS = "Scissors"  # the nested model (SettingModels.tools)
STEEL, WALNUT, GRIP = "Palette.Stainless", "Palette.Walnut", "Palette.Hood"
TRAY_CORNER = 0.03  # studs: the rest's eased corners
BAND_T = 0.003  # studs: the pressed steel band's sheet
BAND_ROUND = 0.004  # studs: the band's rolled top edges
BLADE_SHEET = 0.6  # a blade's thickness as a share of the parts half's: ground sheet steel
TANG_IN = 0.3  # the blade's tang runs this share of the shank back under the grip
GRIP_PROUD = 1.1  # the grip sleeve's width over the parts shank's
LOOP_OVAL = (1.15, 0.85)  # the finger loop's half sizes along and across the shank, shares of the parts ring's radius
LOOP_SEG = 6
SCREW_SEG = 24
WOOD_RELIEF = 0.0008  # studs of grain relief in the normal map

DETAILS = (
    ("scissor pivot and grips", (-0.15, 0.05, 0.0), 0.35, 20, 50),
)


def _steel_mat(ctx, name):
    m, t = S.mat(ctx, STEEL, ctx.name + name)
    S.steel(t)
    return m


def tray(ctx, out):
    board = ctx.piece("Tray")
    lips = ctx.find("TrayLip")
    length, thick, width = board["size"]
    lip_w = min(min(p["size"][0], p["size"][2]) for p in lips)
    top = max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in lips)
    a, b = length / 2, width / 2
    wood = S.rrect(ctx.mesh_name("Board"), a - BAND_T, b - BAND_T, TRAY_CORNER - BAND_T,
                   [(0.0, 0.0), (0.0, thick)], cap_bottom=True, cap_top=True)
    m, t = S.mat(ctx, WALNUT, ctx.name + "Walnut")
    S.wood(t, bump=WOOD_RELIEF)
    S.finish(wood, [m])
    S.place(wood)
    out.append(ctx.tag(wood, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, WALNUT)))
    r = BAND_ROUND
    arc = [(r * (1 - math.cos(math.pi / 2 * k / 3)), top - r + r * math.sin(math.pi / 2 * k / 3)) for k in range(4)]
    arc_in = [(lip_w - r + r * math.sin(math.pi / 2 * k / 3), top - r * (1 - math.cos(math.pi / 2 * k / 3)))
              for k in range(4)]
    prof = [(0.0, BAND_T)] + arc + arc_in[1:] + [(lip_w, thick), (BAND_T, thick), (BAND_T, BAND_T)]
    band = S.rrect(ctx.mesh_name("Band"), a, b, TRAY_CORNER, prof, closed=True)
    S.finish(band, [_steel_mat(ctx, "BandSteel")])
    S.place(band)
    out.append(ctx.tag(band, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, STEEL)))


def _half_frame(blade):
    """A scissor half's frame: its pivot at the origin, x along the blade, its underside on y 0."""
    rot = mathutils.Matrix(blade["cf"]["rot"])
    sx, sy = blade["size"][0], blade["size"][1]
    origin = mathutils.Vector(blade["cf"]["pos"]) - rot @ mathutils.Vector((sx / 2, sy / 2, 0.0))
    m = rot.to_4x4()
    m.translation = origin
    return m


def _loop_shift(frame, lc, loop, ring):
    """How far along the half's x to move a loop modelled about lc so its far end (the least item x of its vertices)
    is the parts ring's (the least item x of its blocks' boxes)."""
    def far(p):
        rot = p["cf"]["rot"][0]
        return p["cf"]["pos"][0] - sum(abs(rot[k]) * p["size"][k] / 2 for k in range(3))

    centre = mathutils.Vector((lc.x, 0.0, lc.z))
    mesh = min((frame @ (centre + v.co)).x for v in loop.data.vertices)
    return (min(far(p) for p in ring) - mesh) / frame[0][0]


def scissors(ctx, out, model=SCISSORS, steel_token="ScissorSteel", grips_token="ScissorGrips", fit_loops=False,
             unwrap_steel=False):
    """The scissors from their parts: the steel mesh and the grips mesh, named by the tokens, in the nested `model`
    (None: the item's root, as the held scissors are). fit_loops moves each oval loop along its half until its far
    end is the parts ring's, so the handle end (where a held Tool's grip is measured from) is the parts version's.
    unwrap_steel drops the screw's lathe UVs before the steel parts are joined, so the atlas unwraps the whole mesh and
    the blades get their own islands; without it the blades join with no UVs and each takes one texel (the tray's
    uploaded ScissorSteel was exported so: dark blades)."""
    blades = sorted(ctx.find("ScissorBlade"), key=lambda p: p["cf"]["pos"][1])
    tips = sorted(ctx.find("ScissorTip"), key=lambda p: p["cf"]["pos"][1])
    shanks = sorted(ctx.find("ScissorShank"), key=lambda p: p["cf"]["pos"][1])
    loops = ctx.find("ScissorLoop")
    pivot = ctx.piece("ScissorPivot", path=[model] if model else [])
    steel, grips = [], []
    for i, (blade, tip, shank) in enumerate(zip(blades, tips, shanks)):
        frame = _half_frame(blade)
        other = blades[1 - i]
        edge_side = 1.0 if S.local(frame, other["cf"]["pos"]).z > 0 else -1.0  # the cutting edges face each other
        t = blade["size"][1]
        sheet = t * BLADE_SHEET
        y0 = t * (1 - BLADE_SHEET) if i == 0 else 0.0  # the halves meet at the pivot's plane
        tip_end = S.local(frame, tip["cf"]["pos"]).x + tip["size"][0] / 2
        bw, tw = blade["size"][2], tip["size"][2]
        sx = S.local(frame, shank["cf"]["pos"]).x
        tang0 = sx + shank["size"][0] / 2 - shank["size"][0] * TANG_IN

        def width(x):
            u = x / tip_end
            return bw if u <= 0 else (bw + (tw - bw) * min(u / 0.75, 1.0) if u < 0.75 else tw * (1 - u) / 0.25)

        n = 40
        xs = [tang0 + (tip_end - tang0) * k / n for k in range(n + 1)]
        edge = [(x, edge_side * (bw / 2 - 0.2 * bw * max(x, 0) / tip_end)) for x in xs]
        back = [(x, ez - edge_side * max(width(x), 0.002)) for x, ez in edge]
        outline = edge + back[::-1]
        if edge_side > 0:
            outline = outline[::-1]
        b = S.shell(ctx.mesh_name("Blade", i), outline, sheet, 0.2)
        S.to_world(b, frame @ mathutils.Matrix.Translation((0.0, y0, 0.0)))
        steel.append(b)
        # the grip: a sleeve over the shank and an oval loop on the parts ring
        mine = [p for p in loops if abs(p["cf"]["pos"][1] - shank["cf"]["pos"][1]) < 1e-3]
        centre = sum((mathutils.Vector(p["cf"]["pos"]) for p in mine), mathutils.Vector()) / len(mine)
        lc = S.local(frame, centre)
        ring_r = max((S.local(frame, p["cf"]["pos"]) - lc).length for p in mine) + mine[0]["size"][0] / 2
        loop_t = mine[0]["size"][0]
        a, bb = ring_r * LOOP_OVAL[0], ring_r * LOOP_OVAL[1]
        prof = [(dd, y) for dd, y in S.round_profile(t, t * 0.35)] + [
            (loop_t - dd, y) for dd, y in reversed(S.round_profile(t, t * 0.35))]
        loop = S.rrect(ctx.mesh_name("Loop", i), a, bb, bb, prof, closed=True, seg=LOOP_SEG)
        if fit_loops:
            lc.x += _loop_shift(frame, lc, loop, mine)
        S.to_world(loop, frame @ mathutils.Matrix.Translation((lc.x, 0.0, lc.z)))
        s0 = lc.x + a - loop_t / 2
        s1 = sx + shank["size"][0] * (0.5 - TANG_IN / 2)  # the steel shows between the grip and the pivot
        sleeve = S.strip(ctx.mesh_name("Sleeve", i),
                         [(s0, lc.z * 0.5, bw * GRIP_PROUD, t, 0.0), ((s0 + s1) / 2, lc.z * 0.15, bw * GRIP_PROUD, t, 0.0),
                          (s1, 0.0, bw * GRIP_PROUD * 0.9, t, 0.0)],
                         lambda ww, hh, x: C.rounded_profile(ww, hh, 0.45, 3))
        S.to_world(sleeve, frame)
        grips += [loop, sleeve]
    pr, ph = pivot["size"][1] / 2, pivot["size"][0]
    screw = S.lathe_y(ctx.mesh_name("Screw"), [(0.0, 0.0), (pr, 0.0), (pr, ph * 0.5), (pr * 0.8, ph), (0.0, ph)],
                      SCREW_SEG)
    py = pivot["cf"]["pos"]
    S.to_world(screw, mathutils.Matrix.Translation((py[0], py[1] - ph / 2, py[2])))
    steel.append(screw)
    if unwrap_steel:
        for o in steel:
            while o.data.uv_layers:
                o.data.uv_layers.remove(o.data.uv_layers[0])
    st = S.join(ctx.mesh_name(steel_token), steel)
    S.finish(st, [_steel_mat(ctx, "ScissorSteel")])
    out.append(ctx.tag(st, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, STEEL), model=model))
    gr = S.join(ctx.mesh_name(grips_token), grips)
    m, tx = S.mat(ctx, GRIP, ctx.name + "Grip")
    S.plastic(tx)
    S.finish(gr, [m])
    out.append(ctx.tag(gr, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, GRIP), model=model))


def build(ctx):
    out = []
    tray(ctx, out)
    scissors(ctx, out)
    return out
