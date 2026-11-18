"""setting_tools: the table's tongs and meat scissors on their walnut rest (SettingModels.tools, recipe ToolRest), one
stage. The hand lifts the ToolRest as the scissors; the cosmetic tongs flair replaces the nested Tongs model.

Meshes:
- Tray (root): an oiled walnut board inside a pressed stainless edge band that wraps its sides and stands up as the
  parts TrayLip round the top; the board's top at the parts Tray's top, where the tools lie.
- TrayBand (root): that stainless band.
- Tongs (model Tongs): two arms of pressed stainless channel, each widening into a head with three raised cross ribs
  over the parts TongRidges, the upper arm stepping down from the hinge so its head lies on the tray beside the
  lower one; a turned hinge barrel on the parts TongHinge.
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
TONGS, SCISSORS = "Tongs", "Scissors"  # the nested models (SettingModels.tools)
STEEL, WALNUT, GRIP = "Palette.Stainless", "Palette.Walnut", "Palette.Hood"
STATION = 0.01  # studs between a lofted bar's sections
TRAY_CORNER = 0.03  # studs: the rest's eased corners
BAND_T = 0.003  # studs: the pressed steel band's sheet
BAND_ROUND = 0.004  # studs: the band's rolled top edges
SHEET = 0.25  # a tong arm's sheet as a share of its height: pressed channel, not solid bar
CHANNEL_ROUND = 0.3  # the channel's outer corners, a share of its height
HEAD_FLARE = 0.12  # studs of the shaft before the head over which it widens
STEP = (0.15, 0.45)  # the upper arm steps down over this span of its length from the hinge (shares)
RIDGE_ROUND = 0.45  # a rib's rounding, a share of its height
HINGE_SEG = 32
HINGE_RIM = 0.15  # the barrel's rolled ends, a share of its radius
BLADE_SHEET = 0.6  # a blade's thickness as a share of the parts half's: ground sheet steel
TANG_IN = 0.3  # the blade's tang runs this share of the shank back under the grip
GRIP_PROUD = 1.1  # the grip sleeve's width over the parts shank's
LOOP_OVAL = (1.15, 0.85)  # the finger loop's half sizes along and across the shank, shares of the parts ring's radius
LOOP_SEG = 6
SCREW_SEG = 24
WOOD_RELIEF = 0.0008  # studs of grain relief in the normal map

DETAILS = (
    ("tong heads and ribs", (0.35, 0.06, -0.11), 0.3, 30, 45),
    ("hinge", (-0.5, 0.06, -0.11), 0.18, 300, 25),
    ("scissor pivot and grips", (-0.15, 0.05, 0.11), 0.35, 20, 50),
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


def _channel(w, h, x):
    """An arm's section: an inverted pressed channel, flanges down, its top rounded at the corners."""
    th = h * SHEET
    r = h * CHANNEL_ROUND
    out = [(w / 2, 0.0), (w / 2, h - r)]
    out += [(w / 2 - r + r * math.cos(math.pi / 2 * k / 3), h - r + r * math.sin(math.pi / 2 * k / 3)) for k in (1, 2)]
    out += [(-w / 2 + r - r * math.cos(math.pi / 2 * k / 3), h - r + r * math.sin(math.pi / 2 * k / 3))
            for k in (2, 1)]
    out += [(-w / 2, h - r), (-w / 2, 0.0), (-w / 2 + th, 0.0), (-w / 2 + th, h - th), (w / 2 - th, h - th),
            (w / 2 - th, 0.0)]
    return out


def tongs(ctx, out):
    arms = sorted(ctx.find("TongArm"), key=lambda p: p["cf"]["pos"][1])
    heads = sorted(ctx.find("TongHead"), key=lambda p: p["cf"]["pos"][1])
    ridges = ctx.find("TongRidge")
    hinge = ctx.piece("TongHinge", path=[TONGS])
    low_y = arms[0]["cf"]["pos"][1] - arms[0]["size"][1] / 2
    parts = []
    for i, (arm, head) in enumerate(zip(arms, heads)):
        frame = S.cf4(arm) @ mathutils.Matrix.Translation((0.0, -arm["size"][1] / 2, 0.0))
        h = arm["size"][1]
        x0 = -arm["size"][0] / 2
        hx = S.local(frame, head["cf"]["pos"]).x
        x1 = hx + head["size"][0] / 2
        hx0 = hx - head["size"][0] / 2
        drop = (arm["cf"]["pos"][1] - arm["size"][1] / 2) - low_y  # the upper arm steps down onto the tray
        n = int(round((x1 - x0) / STATION))
        rows = []
        for k in range(n + 1):
            x = x0 + (x1 - x0) * k / n
            f = min(max((x - hx0 + HEAD_FLARE) / HEAD_FLARE, 0.0), 1.0)
            w = arm["size"][2] + (head["size"][2] - arm["size"][2]) * f * f * (3 - 2 * f)
            s = min(max(((x - x0) / (x1 - x0) - STEP[0]) / (STEP[1] - STEP[0]), 0.0), 1.0)
            end = min((x1 - x) / (head["size"][2] / 2), 1.0)  # the head's end rounded off in plan
            w *= math.sqrt(max(1 - (1 - end) ** 2, 0.05))
            rows.append((x, 0.0, w, h, -drop * s * s * (3 - 2 * s)))
        arm_obj = S.strip(ctx.mesh_name("Arm", i), rows, _channel)
        S.to_world(arm_obj, frame)
        parts.append(arm_obj)
        mine = [r for r in ridges if abs(r["cf"]["pos"][1] - (head["cf"]["pos"][1] + head["size"][1] / 2
                                                              + r["size"][1] / 2)) < 1e-3]
        for j, rg in enumerate(mine):
            rx, ry, rz = rg["size"]
            rib = S.strip(ctx.mesh_name("Rib", i, j), [(-rz / 2 * 0.9, 0, rx, ry * 1.5, 0), (rz / 2 * 0.9, 0, rx, ry * 1.5, 0)],
                          lambda ww, hh, x: C.rounded_profile(ww, hh, RIDGE_ROUND, 3))
            m4 = S.cf4(rg) @ mathutils.Matrix.Translation((0.0, -ry - drop, 0.0)) @ mathutils.Matrix.Rotation(
                math.pi / 2, 4, "Y")
            S.to_world(rib, m4)
            parts.append(rib)
    r = hinge["size"][1] / 2
    hl = hinge["size"][0]
    rim = r * HINGE_RIM
    prof = [(0.0, -hl / 2), (r - rim, -hl / 2), (r, -hl / 2 + rim), (r, hl / 2 - rim), (r - rim, hl / 2), (0.0, hl / 2)]
    barrel = S.lathe_y(ctx.mesh_name("Hinge"), prof, HINGE_SEG)
    # the barrel's axis is the parts cylinder's (its local x): turn the y-axis lathe onto x
    S.to_world(barrel, S.cf4(hinge) @ mathutils.Matrix.Rotation(-math.pi / 2, 4, "Z"))
    parts.append(barrel)
    obj = S.join(ctx.mesh_name(TONGS), parts)
    S.finish(obj, [_steel_mat(ctx, "TongSteel")])
    out.append(ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, STEEL), model=TONGS))


def _half_frame(blade):
    """A scissor half's frame: its pivot at the origin, x along the blade, its underside on y 0."""
    rot = mathutils.Matrix(blade["cf"]["rot"])
    sx, sy = blade["size"][0], blade["size"][1]
    origin = mathutils.Vector(blade["cf"]["pos"]) - rot @ mathutils.Vector((sx / 2, sy / 2, 0.0))
    m = rot.to_4x4()
    m.translation = origin
    return m


def scissors(ctx, out):
    blades = sorted(ctx.find("ScissorBlade"), key=lambda p: p["cf"]["pos"][1])
    tips = sorted(ctx.find("ScissorTip"), key=lambda p: p["cf"]["pos"][1])
    shanks = sorted(ctx.find("ScissorShank"), key=lambda p: p["cf"]["pos"][1])
    loops = ctx.find("ScissorLoop")
    pivot = ctx.piece("ScissorPivot", path=[SCISSORS])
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
    st = S.join(ctx.mesh_name("ScissorSteel"), steel)
    S.finish(st, [_steel_mat(ctx, "ScissorSteel")])
    out.append(ctx.tag(st, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, STEEL), model=SCISSORS))
    gr = S.join(ctx.mesh_name("ScissorGrips"), grips)
    m, tx = S.mat(ctx, GRIP, ctx.name + "Grip")
    S.plastic(tx)
    S.finish(gr, [m])
    out.append(ctx.tag(gr, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, GRIP), model=SCISSORS))


def build(ctx):
    out = []
    tray(ctx, out)
    tongs(ctx, out)
    scissors(ctx, out)
    return out
