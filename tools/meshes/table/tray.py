"""tray: the walnut service tray (FoodDevices.tray), one stage: an oiled walnut tray of inlaid planks inside a raised
border capped in brass, a brass hand-bar on each short end and a riveted brass bracket on each corner.

Meshes:
- Wood: one turned-round-a-rounded-rectangle body: the eased outer wall, the border's inner wall and the floor at the
  parts Board's top (where FoodTray lays the loaded pieces), the planks drawn in the floor as tones and seams from the
  parts Planks' own colours (colour and normal maps: grain and pores, the grain running along each wall as along
  the top: _setting.GrainTex).
- Brass: the cap round the border on the parts Edge strips, the two hand-bars arched a little off the cap on the parts
  Handles, an L bracket on each corner on the parts CornerLong and CornerShort, and a domed rivet on the parts
  CornerRivet.
Kept part: Board, invisible (FoodTray welds the loaded pieces to it and makes it the PrimaryPart)."""
import math

import mathutils

from items import _chop_kit as C
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID
from table import _setting as S

NAME = "ServiceTray"
BOARD = "Board"  # FoodNames.TRAY.Base
WALNUT, BRASS = "Palette.Walnut", "Palette.Brass"
CORNER = 0.12  # studs: the tray's rounded corners in plan
EASE = 0.008  # studs: the outer wall's eased bottom edge and the floor's fillet
CAP_EASE = 0.005  # studs: the brass cap's rounded edges
SEAM = 0.003  # studs: half a plank seam's width
HANDLE_ARCH = 0.012  # studs the hand-bar's middle stands off the cap
HANDLE_SECTION = 0.6  # the bar's width, a share of the parts Handle's
HANDLE_FEET = 0.12  # the bar's feet, a share of its length at each end
RIVET_SEG = 16
WOOD_RELIEF = 0.0008  # studs of grain relief

DETAILS = (
    ("corner bracket and rivet", (1.3, 0.14, 0.8), 0.4, 35, 40),
    ("hand-bar", (1.35, 0.14, 0.0), 0.6, 60, 25),
    ("planks and grain", (0.0, 0.07, 0.0), 1.0, 20, 60),
)


def _rgb(p):
    return sum(p["resolved"]["rgb"]) / 3


def wood(ctx):
    board = ctx.piece(BOARD)
    planks = sorted(ctx.find("Plank"), key=lambda p: p["cf"]["pos"][2])
    border = ctx.piece("BorderLong")
    length, thick, width = board["size"]
    rim = border["size"][2]
    top = border["cf"]["pos"][1] + border["size"][1] / 2
    prof = [(EASE, 0.0), (0.0, EASE), (0.0, top), (rim, top), (rim, thick + EASE), (rim + EASE, thick)]
    obj = S.rrect(ctx.mesh_name("Wood"), length / 2, width / 2, CORNER, prof, cap_bottom=True, cap_top=True)
    m, t = S.grain_mat(ctx, WALNUT, ctx.name + "Walnut")  # the walls' grain runs along them, as the top's
    z = t.axis("Z")
    edges = [p["cf"]["pos"][2] - p["size"][2] / 2 for p in planks] + [planks[-1]["cf"]["pos"][2] + planks[-1]["size"][2] / 2]
    tone = 0.0
    for k, p in enumerate(planks):
        lo, hi = edges[k], edges[k + 1]
        inside = t.mul(t.remap(z, lo - 1e-4, lo, 0.0, 1.0, smooth=False), t.remap(z, hi, hi + 1e-4, 1.0, 0.0, smooth=False))
        tone = t.add(tone, t.mul(inside, _rgb(p) / _rgb(board) - 1.0))
    floor = t.remap(t.axis("Y"), thick + 0.002, thick + 0.004, 1.0, 0.0)  # the planks are drawn on the floor only
    seams = 0.0
    for e in edges[1:-1]:
        seams = t.math("MAXIMUM", seams, t.remap(t.math("ABSOLUTE", t.math("SUBTRACT", z, e)), SEAM, SEAM * 2, 1.0, 0.0))
    value = t.math("MULTIPLY_ADD", t.mul(tone, floor), 1.0, 1.0)
    value = t.mul(value, t.math("MULTIPLY_ADD", t.mul(seams, floor), -0.45, 1.0))
    S.wood(t, bump=WOOD_RELIEF, value=value)
    S.finish(obj, [m])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, WALNUT))


def brass(ctx):
    edge = ctx.piece("EdgeLong")
    board = ctx.piece(BOARD)
    length, _, width = board["size"]
    rim = edge["size"][2]
    y0 = edge["cf"]["pos"][1] - edge["size"][1] / 2
    y1 = y0 + edge["size"][1]
    e = CAP_EASE
    prof = [(0.0, y0), (0.0, y1 - e), (e, y1), (rim - e, y1), (rim, y1 - e), (rim, y0)]
    parts = [S.to_world(S.rrect(ctx.mesh_name("Cap"), length / 2, width / 2, CORNER, prof, closed=True))]
    for i, h in enumerate(ctx.find("Handle")):
        hl, ht, hw = h["size"][2], h["size"][1], h["size"][0] * HANDLE_SECTION
        hy = h["cf"]["pos"][1] - ht / 2
        n = 24
        rows = []
        for k in range(n + 1):
            s = -hl / 2 + hl * k / n
            f = min(max((abs(s) - (hl / 2 - hl * HANDLE_FEET)) / (hl * HANDLE_FEET), 0.0), 1.0)
            lift = HANDLE_ARCH * (1 - f * f * (3 - 2 * f))
            rows.append((s, 0.0, hw, ht, lift))
        bar = S.strip(ctx.mesh_name("Handle", i), rows, lambda w, hh, x: C.rounded_profile(w, hh, 0.5, 3))
        S.to_world(bar, mathutils.Matrix.Translation((h["cf"]["pos"][0], hy, h["cf"]["pos"][2]))
                   @ mathutils.Matrix.Rotation(math.pi / 2, 4, "Y"))
        parts.append(bar)
    longs = ctx.find("CornerLong")
    shorts = ctx.find("CornerShort")
    for i, cl in enumerate(longs):
        cs = min(shorts, key=lambda p: (p["cf"]["pos"][0] - cl["cf"]["pos"][0]) ** 2 + (p["cf"]["pos"][2] - cl["cf"]["pos"][2]) ** 2)
        sx, sz = math.copysign(1, cl["cf"]["pos"][0]), math.copysign(1, cl["cf"]["pos"][2])
        x_out = cl["cf"]["pos"][0] + sx * cl["size"][0] / 2
        z_out = cl["cf"]["pos"][2] + sz * cl["size"][2] / 2
        x_in = x_out - sx * cl["size"][0]
        z_in = z_out - sz * cl["size"][2]
        x_arm = cs["cf"]["pos"][0] - sx * cs["size"][0] / 2
        z_arm = cs["cf"]["pos"][2] - sz * cs["size"][2] / 2
        x_arm2 = cs["cf"]["pos"][0] + sx * cs["size"][0] / 2
        pts = [(x_out, z_out), (x_in, z_out), (x_in, z_in), (x_arm, z_in), (x_arm, z_arm), (x_arm2, z_arm),
               (x_arm2, z_in), (x_out, z_in)]
        pts = _rounded_outline(pts, min(cl["size"][2], cs["size"][0]) * 0.3)
        if sx * sz < 0:
            pts = pts[::-1]
        ct = cl["size"][1]
        plate = S.shell(ctx.mesh_name("Bracket", i), pts, ct, 0.4)
        plate.data.transform(mathutils.Matrix.Translation((0.0, cl["cf"]["pos"][1] - ct / 2, 0.0)))
        S.to_world(plate)
        parts.append(plate)
    for i, rv in enumerate(ctx.find("CornerRivet")):
        r, h = rv["size"][1] / 2, rv["size"][0]
        dome = S.lathe_y(ctx.mesh_name("Rivet", i), [(0.0, 0.0), (r, 0.0)] + [
            (r * math.cos(math.pi / 2 * k / 6), h * math.sin(math.pi / 2 * k / 6)) for k in range(1, 7)], RIVET_SEG)
        p = rv["cf"]["pos"]
        S.to_world(dome, mathutils.Matrix.Translation((p[0], p[1] - h / 2, p[2])))
        parts.append(dome)
    obj = S.join(ctx.mesh_name("Brass"), parts)
    m, t = S.mat(ctx, BRASS, ctx.name + "Brass")
    S.brass(t)
    S.finish(obj, [m])
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, BRASS))


def _rounded_outline(pts, r, steps=4):
    """A closed polygon with every corner rounded by up to r."""
    out = []
    n = len(pts)
    for i in range(n):
        p0, p1, p2 = (mathutils.Vector(pts[(i - 1) % n]), mathutils.Vector(pts[i]), mathutils.Vector(pts[(i + 1) % n]))
        a, b = (p0 - p1), (p2 - p1)
        rr = min(r, a.length / 2, b.length / 2)
        a0, b0 = p1 + a.normalized() * rr, p1 + b.normalized() * rr
        for k in range(steps + 1):
            u = k / steps
            q = (1 - u) ** 2 * a0 + 2 * (1 - u) * u * p1 + u * u * b0
            out.append((q.x, q.y))
    return out


def build(ctx):
    ctx.keep_part(BOARD, show=False)
    return [wood(ctx), brass(ctx)]
