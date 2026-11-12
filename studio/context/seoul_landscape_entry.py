#!/usr/bin/env python3
"""The stadium site's entry plaza (seoul_landscape): the paving on the axis from the boulevard's end to the drum, its
borders, the brass axis line, the 한마당 CONVERGENCE inlay (brass strokes as parts), the bollards across the
boulevard's end and the wayfinding totem. Pure Python 3: entry(site, out) writes its rows through the Out writer.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))   # the site's sibling modules
from seoul_landscape_base import (  # noqa: E402
    BAND, BAND_EVERY, BOLLARD, BRASS_W, D, FACE_LEFT, Fam, FACE_RIGHT, FLAG_N, FLAG_S, F_BAND, F_BED, F_BRASS, F_DARK,
    F_SLAB, GRID, JOINT, L, L_AXIS, L_BORDER, L_INLAY, L_LETTER, ROAD_Z, SET, SIGN_FONT, SP, SURF_OVER, SURF_PAVE,
    house_meta,
)


def line_w(v, ref):
    """A grid line's width: a band on every second line from ref, else a joint."""
    return BAND if round((v - ref) / GRID) % BAND_EVERY == 0 else JOINT


def entry(s, o):
    """The entry plaza on the axis from the boulevard's end to the drum, as wide as the boulevard and its sidewalks:
    Stone tiles on the 8 grid from the axis and the boulevard's end with Paving bands, each row on a bed; the borders,
    the wordmark inlay and the brass axis line; bollards across the boulevard's end and the totem."""
    meta = house_meta(o, "entry_paving", "entry")
    x0 = s.end_x + JOINT / 2
    y0, y1 = s.d["boulevard"]
    tt, rin = D["tile_t"], s.drum + JOINT

    def east(ya, yb):   # the drum's nearest x over ya..yb
        dy = 0.0 if ya <= s.cy <= yb else min(abs(ya - s.cy), abs(yb - s.cy))
        return s.cx - math.sqrt(rin * rin - dy * dy)

    span = int((y1 - y0) / GRID) + 1
    ys = sorted({y0, y1} | {s.cy + k * GRID for k in range(-span, span + 1) if y0 < s.cy + k * GRID < y1})
    xs = [x0 + k * GRID for k in range(int((s.cx - x0) / GRID) + 1)]
    for j in range(len(ys) - 1):
        ya = ys[j] + (line_w(ys[j], s.cy) / 2 if j > 0 else JOINT / 2)
        yb = ys[j + 1] - (line_w(ys[j + 1], s.cy) / 2 if j + 1 < len(ys) - 1 else JOINT / 2)
        xe = east(ya, yb)
        o.box(((x0 + xe) / 2, (ya + yb) / 2, (xe - x0) / 2, (yb - ya) / 2, 0), ROAD_Z, -tt - SET * (j % 2), F_BED,
              Fam.ENTRY, meta, base=True)
        for i in range(len(xs)):
            xa = xs[i] + (line_w(xs[i], x0) / 2 if i > 0 else 0)
            xb = min(xs[i + 1] - line_w(xs[i + 1], x0) / 2 if i + 1 < len(xs) else xe, xe)
            if xb - xa >= D["min_piece"]:
                o.box(((xa + xb) / 2, (ya + yb) / 2, (xb - xa) / 2, (yb - ya) / 2, 0), -tt, 0, F_SLAB, Fam.ENTRY, meta,
                      surface=SURF_PAVE)
            if i > 0 and line_w(xs[i], x0) == BAND and xs[i] + BAND / 2 < xe:
                o.box((xs[i], (ya + yb) / 2, BAND / 2, (yb - ya) / 2, 0), -tt, 0, F_BAND, Fam.ENTRY, meta,
                      surface=SURF_PAVE)
    for j in range(1, len(ys) - 1):
        if line_w(ys[j], s.cy) == BAND:
            xe = east(ys[j] - BAND / 2, ys[j] + BAND / 2)
            o.box(((x0 + xe) / 2, ys[j], (xe - x0) / 2, BAND / 2, 0), -tt, 0, F_BAND, Fam.ENTRY, meta,
                  surface=SURF_PAVE)
    entry_borders(s, o)
    inlay = wordmark(s, o, x0)
    axis_line(s, o, x0, east(s.cy, s.cy), inlay)
    n = int((y1 - y0 - 2 * s.walk_w) / D["entry_bollard"])
    for k in range(n + 1):
        o.piece(BOLLARD, x0 + D["entry_bollard"] / 2, s.cy + (k - n / 2) * D["entry_bollard"], 0, 0)
    totem(s, o, x0)


def entry_borders(s, o):
    """Dark-stone borders along the entry plaza's long edges on the ring's side, over its cut courses, from the lawn
    ring's outer edge to the drum."""
    meta = house_meta(o, "entry_border", "entry")
    y0, y1 = s.d["boulevard"]
    w = D["border"]
    for ya, yb in ((y0 - w, y0 - JOINT / 2), (y1 + JOINT / 2, y1 + w)):
        near = min(abs(ya - s.cy), abs(yb - s.cy))
        xw = s.cx - math.sqrt((D["plaza_r"] + D["lawn_ring"]) ** 2 - near * near)
        xe = s.cx - math.sqrt((s.drum + JOINT) ** 2 - near * near)
        o.box(((xw + xe) / 2, (ya + yb) / 2, (xe - xw) / 2, (yb - ya) / 2, 0), -D["tile_t"], L(L_BORDER), F_DARK,
              Fam.ENTRY, meta, surface=SURF_OVER, base=True)


def axis_line(s, o, x0, x1, inlay):
    """The brass line on the arrival axis (as Moonlight's lobby axis), broken by the inlay."""
    meta = house_meta(o, "entry_axis", "entry")
    for a, b in ((x0, inlay[0] - JOINT), (inlay[1] + JOINT, x1)):
        if b - a > D["min_piece"]:
            o.box(((a + b) / 2, s.cy, (b - a) / 2, BRASS_W / 2, 0), 0, L(L_AXIS), F_BRASS, Fam.ENTRY, meta,
                  flags=FLAG_S + FLAG_N)


# Glyph strokes, ((x0, y0), (x1, y1)) on a cell of LATIN_W x LATIN_H units (Latin) or HANGUL_W square (Hangul), y up
LATIN = {
    "C": [((4, 6), (0, 6)), ((0, 6), (0, 0)), ((0, 0), (4, 0))],
    "O": [((0, 0), (4, 0)), ((4, 0), (4, 6)), ((4, 6), (0, 6)), ((0, 6), (0, 0))],
    "N": [((0, 0), (0, 6)), ((0, 6), (4, 0)), ((4, 0), (4, 6))],
    "V": [((0, 6), (2, 0)), ((2, 0), (4, 6))],
    "E": [((4, 6), (0, 6)), ((0, 6), (0, 0)), ((0, 0), (4, 0)), ((0, 3), (3, 3))],
    "R": [((0, 0), (0, 6)), ((0, 6), (4, 6)), ((4, 6), (4, 3)), ((4, 3), (0, 3)), ((1.5, 3), (4, 0))],
    "G": [((4, 6), (0, 6)), ((0, 6), (0, 0)), ((0, 0), (4, 0)), ((4, 0), (4, 3)), ((4, 3), (2, 3))],
}


_O = [((1.5, 0), (3.5, 0)), ((3.5, 0), (4.5, 1)), ((4.5, 1), (4.5, 2)), ((4.5, 2), (3.5, 3)),
      ((3.5, 3), (1.5, 3)), ((1.5, 3), (0.5, 2)), ((0.5, 2), (0.5, 1)), ((0.5, 1), (1.5, 0))]   # ㅇ, an octagon


def _moved(strokes, dx, dy):
    return [((a[0] + dx, a[1] + dy), (b[0] + dx, b[1] + dy)) for a, b in strokes]


HANGUL = {
    "한": [((1.5, 8), (3.5, 8)), ((0.5, 6.8), (4.5, 6.8))] + _moved(_O, 0, 3)
          + [((6.5, 2.5), (6.5, 8)), ((6.5, 5.2), (8, 5.2)), ((1, 2), (1, 0)), ((1, 0), (8, 0))],
    "마": [((0.5, 7.5), (4.5, 7.5)), ((4.5, 7.5), (4.5, 1)), ((4.5, 1), (0.5, 1)), ((0.5, 1), (0.5, 7.5)),
          ((6.5, 0), (6.5, 8)), ((6.5, 4.2), (8, 4.2))],
    "당": [((4.5, 8), (0.5, 8)), ((0.5, 8), (0.5, 4.5)), ((0.5, 4.5), (4.5, 4.5)), ((6.5, 3.8), (6.5, 8)),
          ((6.5, 6), (8, 6))] + _moved(_O, 1, 0),
}


LATIN_W, LATIN_H, HANGUL_W, GLYPH_GAP = 4, 6, 8, 1.5


WORDMARK = (("한마당", HANGUL, HANGUL_W, HANGUL_W), ("CONVERGENCE", LATIN, LATIN_W, LATIN_H))


def wordmark(s, o, x0):
    """한마당 CONVERGENCE inlaid in brass strokes (parts, not text) on a dark-stone plate on the axis, upright to people
    walking east (a glyph's up is plan east, its reading direction plan south), Korean over English. Returns the
    plate's x extent."""
    meta = house_meta(o, "entry_inlay", "entry")
    u, st = D["glyph"], D["stroke"]
    widths = [(len(t) * gw + (len(t) - 1) * GLYPH_GAP) * u for t, _, gw, _ in WORDMARK]
    pad = 2 * u
    plate_w = max(widths) + 2 * pad
    plate_d = sum(gh * u for _, _, _, gh in WORDMARK) + 3 * pad
    xp0 = x0 + GRID / 2
    xp1 = xp0 + plate_d
    o.box(((xp0 + xp1) / 2, s.cy, plate_d / 2, plate_w / 2, 0), 0, L(L_INLAY), F_DARK, Fam.ENTRY, meta,
          surface=SURF_OVER)
    top = xp1 - pad
    for (text, font, gw, gh), w in zip(WORDMARK, widths):
        left = s.cy + w / 2
        for ch in text:
            for a, b in font[ch]:
                pa = (top - (gh - a[1]) * u, left - a[0] * u)
                pb = (top - (gh - b[1]) * u, left - b[0] * u)
                ln = math.hypot(pb[0] - pa[0], pb[1] - pa[1]) + st
                yaw = math.degrees(math.atan2(pb[1] - pa[1], pb[0] - pa[0]))
                o.box(((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, ln / 2, st / 2, yaw), L(L_INLAY), L(L_LETTER),
                      F_BRASS, Fam.ENTRY, meta, flags=FLAG_S + FLAG_N)
            left -= (gw + GLYPH_GAP) * u
        top -= gh * u + pad
    return xp0, xp1


TOTEM_LINES = (("한마당", "CONVERGENCE", ""), ("바늘", "NEEDLE", "needle"), ("바람", "GUST", "gust"),
               ("하늘문", "SKY GATE", "skyGate"))   # Korean, English, the landmark the name stands for


def relative(bearing, view):
    """A bearing's angle to a reader looking along view (degrees, in (-180, 180]: positive to the left)."""
    return (bearing - view + 540) % 360 - 180


def totem(s, o, x0):
    """A dark-stone stele on a base with a brass cap on the entry plaza's south walk, its west face to arrivals and its
    east face to leavers: on each, 한마당 / CONVERGENCE, then the three towers' names in the order they stand from the
    reader's left to right, each name in two rows (Korean over English), as lettered plates down the face."""
    meta = house_meta(o, "entry_totem", "entry")
    w, dpt, h, base, cap = D["totem"]
    cx, cy = x0 + GRID + dpt / 2 + base, s.d["boulevard"][0] + s.walk_w / 2
    o.box((cx, cy, dpt / 2 + base, w / 2 + base, 0), 0, base, F_DARK, Fam.ENTRY, meta)
    o.box((cx, cy, dpt / 2, w / 2, 0), base, h - cap, F_DARK, Fam.ENTRY, meta)
    o.box((cx, cy, dpt / 2, w / 2, 0), h - cap, h, F_BRASS, Fam.ENTRY, meta)
    marks = SP["landmarks"](s.ctx)
    sh, gap, t = D["sign_h"], D["sign_gap"], D["sign_t"]
    for side, face, view in ((-1, FACE_LEFT, 0), (1, FACE_RIGHT, 180)):
        z = h - cap - gap

        def left_first(line, view=view):
            tx, ty = marks[line[2]]
            return -relative(math.degrees(math.atan2(ty - cy, tx - cx)), view)
        lines = [TOTEM_LINES[0]] + sorted(TOTEM_LINES[1:], key=left_first)
        for kr, en, _ in lines:
            for text in (kr, en):
                plate = o.box((cx + side * (dpt / 2 + t / 2), cy, t / 2, w / 2 - gap, 0), z - sh, z, F_DARK, Fam.ENTRY,
                              meta)
                o.w.sign(plate, face, text, SIGN_FONT, F_BRASS)
                z -= sh + gap
