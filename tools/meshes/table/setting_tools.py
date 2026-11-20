"""setting_tools: the table's meat scissors on their walnut rest (SettingModels.tools, recipe ToolRest), one stage,
the scissors on the rest's middle: decor at the table's centre. The seat SCISSORS in the hand take the Scissors
model's meshes (docs/detail-notes/74/two-tools-contract.md section 5).

The scissors are built as real shears: two halves, each one steel piece (a blade, a round pivot boss, a shank and a
tang) with its own moulded handle and finger loop, crossed through one pivot screw. Each half runs from its loop
through the pivot to its tip on the other side, the two steel sheets stacked (the lower half's under the upper's, as
the parts halves are) so they cross as an X at the parts halves' opening angle. A blade's cutting edge is straight,
passes just by the screw and is ground on the blade's outer face; its spine curves to the tip.

Meshes:
- Tray (root): an oiled walnut board inside a pressed stainless edge band that wraps its sides and stands up as the
  parts TrayLip round the top; the board's top at the parts Tray's top, where the scissors lie.
- TrayBand (root): that stainless band.
- ScissorSteel (model Scissors): both halves' steel, the raised pads round the pivot on each outer face, the domed
  pivot screw head on top and its nut under the lower half.
- ScissorGrips (model Scissors): each half's black moulded handle over its tang and its oval finger loop, fitted to
  the parts ScissorLoop ring's far end and outer side.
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
WOOD_RELIEF = 0.0008  # studs of grain relief in the normal map
# The scissors. Shares of the parts half's sizes: its thickness (T), the blade's width (BladeW), the tip's (TipW).
BLADE_SHEET = 0.75  # a blade's thickness as a share of T: the two sheets meet at the halves' plane
EDGE_IN = 0.3  # the cutting edge's offset past the half's line at the pivot, a share of the blade's width: the edges
#                run just by the screw, so the blades part soon after it, as real shears do
SPINE_TAPER = 0.3  # how much the spine narrows from the pivot to where it sweeps round to the tip (share)
SPINE_SWEEP = 0.75  # the share of the blade's length after which the spine curves round to the tip
EDGE_GRIND = (0.22, 0.55)  # the cutting edge's bevel on the outer face: width (share of the blade there), drop (of the sheet)
SOFT_CHAMFER = (0.1, 0.25)  # every other long steel edge's small chamfer on the outer face, the same shares
TIP_ROUND = 0.05  # half the blade's width at its very tip, a share of TipW: a point, not a needle
BOSS_R = 0.55  # the round pivot boss on each half, its radius a share of the blade's width
SHANK_W = 0.55  # the steel shank's width behind the boss, a share of the blade's width
TANG = 0.6  # the tang's length inside the handle, a share of the blade's width
HANDLE_W = (0.75, 0.55)  # the handle's width at its collar and where it meets the loop, shares of the blade's width
HANDLE_WRAP = 0.1  # how far the handle's collar stands past the steel's faces, a share of T
HANDLE_CLEAR = 0.15  # the gap between the two handles where they start, a share of the blade's width
LOOP_OVAL = (1.15, 0.85)  # the finger loop's half sizes along and across the shank, shares of the parts ring's radius
LOOP_SEG = 6
PAD = (1.0, 0.25)  # the raised pad round the pivot on each half's outer face: radius (share of the parts pivot's), height (of T)
HEAD_R = 0.75  # the domed screw head's radius, a share of the parts pivot's
SCREW_SEG = 24
DOME_STEPS = 6
SHANK_ROWS, BOSS_ROWS, BLADE_ROWS, HANDLE_ROWS = 12, 10, 32, 12  # loft rows along each part

DETAILS = (
    ("scissor pivot and grips", (-0.15, 0.05, 0.0), 0.35, 20, 50),
    ("the scissors from above", (-0.02, 0.05, 0.0), 0.75, 0, 88),
    ("the scissor pivot from above", (-0.055, 0.05, 0.0), 0.2, 0, 88),
    ("the pivot from the side: the two blades stacked", (-0.035, 0.05, 0.0), 0.12, 0, 12),  # over the tray's lip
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


def _smooth(u):
    u = min(max(u, 0.0), 1.0)
    return u * u * (3 - 2 * u)


def _boss(x, r):
    """Half the width of a round boss of radius r about the pivot at local x."""
    return math.sqrt(max(r * r - x * x, 0.0))


def _fit_shift(frame, lc, loop, ring, axis, far):
    """How far along the half's local `axis` (0 x, 2 z) to move a loop modelled about lc so its extreme vertex that way
    (far -1: the least item coordinate, +1: the greatest) is the parts ring's (its blocks' boxes)."""
    def extent(p):
        rot = p["cf"]["rot"][axis]
        return p["cf"]["pos"][axis] + far * sum(abs(rot[k]) * p["size"][k] / 2 for k in range(3))

    centre = mathutils.Vector((lc.x, 0.0, lc.z))
    pick = min if far < 0 else max
    mesh = pick((frame @ (centre + v.co))[axis] for v in loop.data.vertices)
    return (pick(extent(p) for p in ring) - mesh) / frame[axis][axis]


def _half(ctx, i, blade, tip, other, loops):
    """One half's frame and sizes from its parts, and its finger loop fitted to the parts ring."""
    frame = _half_frame(blade)
    t, bw = blade["size"][1], blade["size"][2]
    # the side the other blade lies on ahead of the pivot; behind it, this half's own loop is on the same side
    side = 1.0 if S.local(frame, other["cf"]["pos"]).z > 0 else -1.0
    mine = [p for p in loops if abs(p["cf"]["pos"][1] - blade["cf"]["pos"][1]) < 1e-3]
    centre = sum((mathutils.Vector(p["cf"]["pos"]) for p in mine), mathutils.Vector()) / len(mine)
    lc = S.local(frame, centre)
    assert lc.z * side > 0, "a scissor half's loop must lie across the pivot from its blade's tip"
    ring_r = max((S.local(frame, p["cf"]["pos"]) - lc).length for p in mine) + mine[0]["size"][0] / 2
    loop_t = mine[0]["size"][0]
    a, b = ring_r * LOOP_OVAL[0], ring_r * LOOP_OVAL[1]
    prof = [(dd, y) for dd, y in S.round_profile(t, t * 0.35)] + [
        (loop_t - dd, y) for dd, y in reversed(S.round_profile(t, t * 0.35))]
    loop = S.rrect(ctx.mesh_name("Loop", i), a, b, b, prof, closed=True, seg=LOOP_SEG)
    # the loop's outer side, then its far end, on the parts ring's: the handle end a held Tool's grip is measured from
    outward = 1 if lc.z * frame[2][2] > 0 else -1  # the loop's outer side in item z
    lc.z += _fit_shift(frame, lc, loop, mine, 2, outward)
    lc.x += _fit_shift(frame, lc, loop, mine, 0, -1)
    return {"frame": frame, "t": t, "bw": bw, "tw": tip["size"][2], "side": side, "lc": lc, "loop": loop,
            "tip_end": S.local(frame, tip["cf"]["pos"]).x + tip["size"][0] / 2, "front": lc.x + a - loop_t / 2}


def _bend(h, x):
    """The half's centre line's local z behind the pivot (x <= 0): leaving the pivot along the half and turning out to
    its loop's front, so the two handles part where they leave the pivot."""
    u = min(max(x / h["front"], 0.0), 1.0)
    return h["lc"].z * math.sin(math.pi / 2 * u)


def _handle_start(halves):
    """The local x behind the pivot where the two handles' centre lines stand far enough apart for both collars and
    a gap: the steel shows from the pivot to there, the moulded handles take over after it."""
    a, b = halves
    need = a["bw"] * (HANDLE_W[0] + HANDLE_CLEAR)
    step = a["bw"] / 100
    x = 0.0
    while x > a["front"]:
        pa = a["frame"] @ mathutils.Vector((x, 0.0, _bend(a, x)))
        pb = b["frame"] @ mathutils.Vector((x, 0.0, _bend(b, x)))
        if math.hypot(pa.x - pb.x, pa.z - pb.z) >= need:
            return x
        x -= step
    raise ValueError("the scissor handles never part before their loops")


def _rows(h, x_grip):
    """The half's steel rows [(x, w_lo, w_hi, chamfer_lo, chamfer_hi)] in its side's terms (w = side * local z: w > 0
    toward the cutting edge ahead of the pivot and toward the loop behind it); a chamfer is (width, drop) shares."""
    bw, length = h["bw"], h["tip_end"]
    rb = BOSS_R * bw
    tip = TIP_ROUND * h["tw"]
    x_tang = x_grip - TANG * bw
    xs = [x_tang + (-rb - x_tang) * k / SHANK_ROWS for k in range(SHANK_ROWS)]
    xs += [-rb + 3 * rb * k / BOSS_ROWS for k in range(BOSS_ROWS)]
    x0 = 2 * rb
    xs += [x0 + (length - x0) * (1 - (1 - k / BLADE_ROWS) ** 1.6) for k in range(BLADE_ROWS + 1)]
    rows = []
    for x in xs:
        boss = _boss(x, rb)
        if x < 0:
            cw = h["side"] * _bend(h, x)
            hw = SHANK_W * bw / 2
            lo, hi = cw - hw, cw + hw
            if boss > 0:  # the boss's lobe joins the shank's outline only round the pivot
                lo, hi = min(lo, -boss), max(hi, boss)
            rows.append((x, lo, hi, SOFT_CHAMFER, SOFT_CHAMFER))
            continue
        u = x / length
        edge = max(EDGE_IN * bw * (1 - u), tip)
        sweep = math.sqrt(max(1 - ((u - SPINE_SWEEP) / (1 - SPINE_SWEEP)) ** 2, 0.0)) if u > SPINE_SWEEP else 1.0
        full = (1 - EDGE_IN) * bw * (1 - SPINE_TAPER * u) * sweep
        spine = max(rb + (full - rb) * _smooth(x / (1.5 * rb)), tip, boss)
        g = _smooth((x - rb) / rb)  # the edge's grind starts past the boss
        grind = tuple(s + (e - s) * g for s, e in zip(SOFT_CHAMFER, EDGE_GRIND))
        rows.append((x, -spine, max(edge, boss), SOFT_CHAMFER, grind))
    return rows


def _steel(ctx, i, h, x_grip, outer_top):
    """The half's steel: one plate from the tang through the boss to the tip, flat on its inner face (where the
    blades shear), its long edges chamfered on the outer face, the cutting edge's the deepest."""
    sheet = h["t"] * BLADE_SHEET
    side = h["side"]
    sections = {}
    for x, lo, hi, (dl, yl), (dh, yh) in _rows(h, x_grip):
        width = hi - lo
        cl, ch = (lo, dl * width, yl * sheet), (hi, -dh * width, yh * sheet)
        if outer_top:
            pts = [(lo, 0.0), (hi, 0.0), (hi, sheet - ch[2]), (hi + ch[1], sheet), (lo + cl[1], sheet),
                   (lo, sheet - cl[2])]
        else:
            pts = [(lo, cl[2]), (lo + cl[1], 0.0), (hi + ch[1], 0.0), (hi, ch[2]), (hi, sheet), (lo, sheet)]
        sections[x] = [(side * w, y) for w, y in pts]
    plate = S.strip(ctx.mesh_name("Blade", i), [(x, 0.0, 0.0, 0.0, 0.0) for x in sections],
                    lambda w, hh, x: sections[x])
    y0 = 0.0 if outer_top else h["t"] - sheet  # the sheets meet at the plane between the halves
    S.to_world(plate, h["frame"] @ mathutils.Matrix.Translation((0.0, y0, 0.0)))
    return plate


def _grip(ctx, i, h, x_grip, upper):
    """The half's moulded handle from its collar over the tang to its loop, and the loop."""
    t, bw = h["t"], h["bw"]
    rows = []
    for k in range(HANDLE_ROWS + 1):
        f = k / HANDLE_ROWS
        x = x_grip + (h["front"] - x_grip) * f
        wrap = HANDLE_WRAP * t * (1 - f)  # the collar wraps the steel; the handle meets the loop at its height
        rows.append((x, _bend(h, x), bw * (HANDLE_W[0] + (HANDLE_W[1] - HANDLE_W[0]) * f), t + wrap,
                     -wrap if upper else 0.0))
    handle = S.strip(ctx.mesh_name("Handle", i), rows, lambda ww, hh, x: C.rounded_profile(ww, hh, 0.45, 3))
    S.to_world(handle, h["frame"])
    S.to_world(h["loop"], h["frame"] @ mathutils.Matrix.Translation((h["lc"].x, 0.0, h["lc"].z)))
    return [handle, h["loop"]]


def _pivot(ctx, halves, pivot):
    """The pivot screw: a raised pad round it on each half's outer face, the domed head on the upper pad up to the
    parts pivot's top, the nut under the lower half down to the halves' underside."""
    low, up = halves
    pr, ph = pivot["size"][1] / 2, pivot["size"][0]
    px, py, pz = pivot["cf"]["pos"]
    up_top = up["frame"].translation.y + up["t"] * BLADE_SHEET
    low_bottom = low["frame"].translation.y + low["t"] * (1 - BLADE_SHEET)
    r, pad_h = PAD[0] * pr, PAD[1] * up["t"]
    rh, head_h = HEAD_R * pr, py + ph / 2 - up_top - pad_h
    assert head_h > 0, "the scissor pad stands above the parts pivot's top"
    parts = []
    pad = S.lathe_y(ctx.mesh_name("Pad"), [(0.0, 0.0), (r, 0.0), (r, pad_h * 0.6), (r * 0.94, pad_h), (0.0, pad_h)],
                    SCREW_SEG, px, pz)
    parts.append(S.to_world(pad, mathutils.Matrix.Translation((0.0, up_top, 0.0))))
    dome = [(rh * math.cos(math.pi / 2 * k / DOME_STEPS), head_h * (0.3 + 0.7 * math.sin(math.pi / 2 * k / DOME_STEPS)))
            for k in range(DOME_STEPS + 1)]
    head = S.lathe_y(ctx.mesh_name("Screw"), [(0.0, 0.0), (rh, 0.0)] + dome, SCREW_SEG, px, pz)
    parts.append(S.to_world(head, mathutils.Matrix.Translation((0.0, up_top + pad_h, 0.0))))
    nut_h = low_bottom - low["frame"].translation.y
    nut = S.lathe_y(ctx.mesh_name("Nut"), [(0.0, 0.0), (r * 0.94, 0.0), (r, nut_h * 0.4), (r, nut_h), (0.0, nut_h)],
                    SCREW_SEG, px, pz)
    parts.append(S.to_world(nut, mathutils.Matrix.Translation((0.0, low["frame"].translation.y, 0.0))))
    return parts


def scissors(ctx, out, model=SCISSORS, steel_token="ScissorSteel", grips_token="ScissorGrips"):
    """The scissors from their parts: the steel mesh and the grips mesh, named by the tokens, in the nested `model`
    (None: the item's root, as the held scissors are)."""
    def by_y(name):
        return sorted(ctx.find(name), key=lambda p: p["cf"]["pos"][1])

    blades, tips = by_y("ScissorBlade"), by_y("ScissorTip")
    loops = ctx.find("ScissorLoop")
    pivot = ctx.piece("ScissorPivot", path=[model] if model else [])
    halves = [_half(ctx, i, blades[i], tips[i], blades[1 - i], loops) for i in range(2)]
    x_grip = _handle_start(halves)
    steel, grips = [], []
    for i, h in enumerate(halves):
        upper = i == 1  # the halves sorted by height: the upper half's outer face is its top
        steel.append(_steel(ctx, i, h, x_grip, upper))
        grips += _grip(ctx, i, h, x_grip, upper)
    steel += _pivot(ctx, halves, pivot)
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
