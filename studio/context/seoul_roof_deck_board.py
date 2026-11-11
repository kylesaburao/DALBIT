"""One stadium roof deck board (b1's section `Roof`): its frame's coordinates, its region inside its bay and joints,
S's stray under it, and the pieces (boxes and wedges) its region is cut into. Pure, values passed in, no rows and no
ctx. seoul_roof_deck's docstring is the deck's design ("The layer", "The joints", "The ends"); seoul_roof_deck_run
reads this.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    pieces(region) -> ([Piece], dropped): the region cut at its corners' s into boxes and wedges, and the slivers left
        out.
    _plan, _clear, _region, _strays, _part: a board's frame point, its region clipped clear of fills, its region, S's
        strays over it and one piece as a lattice part (each documented where it is defined).
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional, Sequence

import seoul_roof_geom as geom
import seoul_roof_ribs_layout as rlay
import seoul_rows as rows
from seoul_roof_deck_base import (
    BAR_ASPECT, BIG, C_BOARD, C_BOARD_CUT, COPLANAR_SET, FACE_SET, FIT_GRID, FIT_TOL, JOINT_TOL, LOCKED, MITER_MIN_DEG,
    P2, SEAM_W, SLICE_MIN, SPLIT_ROUNDS, WINDOW_ROUNDS, Bay, Face2, Frame, Poly, Sizes, Vec, _add, _cross, _dot, _dot2,
    _mul, _sub,
)


# --------------------------------------------------------------------------------------------- a board's frame
def _plan(fr: Frame, s: float, w: float, h: float) -> Vec:
    return _add(_add(_add(fr.o, _mul(fr.t, s)), _mul(fr.b, w)), _mul(fr.n, h))


def _to_sw(fr: Frame, p: P2, h: float) -> P2:
    """The board coordinates (s, w) of the point over plan p at height h above the board's plane."""
    rx, ry = p[0] - fr.o[0] - h * fr.n[0], p[1] - fr.o[1] - h * fr.n[1]
    det = fr.t[0] * fr.b[1] - fr.t[1] * fr.b[0]
    return ((rx * fr.b[1] - ry * fr.b[0]) / det, (fr.t[0] * ry - fr.t[1] * rx) / det)


Line3 = tuple[float, float, float]   # A s + B w + C >= 0 inside


def _face_line(fr: Frame, f: Face2, h0: float, h1: float) -> Line3:
    """A plumb face as a board-coordinate half-plane holding the board's points at both heights h0 and h1 FACE_SET
    inside it."""
    a, b, mn = _dot2(f.m, fr.t), _dot2(f.m, fr.b), _dot2(f.m, fr.n)
    c = _dot2(f.m, (fr.o[0] - f.q[0], fr.o[1] - f.q[1])) + min(h0 * mn, h1 * mn) - FACE_SET
    return (a, b, c)


def _meet_sw(l0: Line3, l1: Line3) -> Optional[P2]:
    den = l0[0] * l1[1] - l1[0] * l0[1]
    n0, n1 = math.hypot(l0[0], l0[1]), math.hypot(l1[0], l1[1])
    if abs(den) < math.sin(math.radians(MITER_MIN_DEG)) * n0 * n1:
        return None
    return ((l0[1] * l1[2] - l1[1] * l0[2]) / den, (l1[0] * l0[2] - l0[0] * l1[2]) / den)


def _map(fr: Frame, poly: Poly, h0: float, h1: float) -> list[P2]:
    """The bay's cover in the board's coordinates: each face edge on its conservative line (both heights inside),
    each clip edge through its mapped ends; the corners where consecutive lines meet."""
    n = len(poly)
    pts = [_to_sw(fr, p, h0) for p, _ in poly]
    lines: list[Line3] = []
    for i in range(n):
        lab = poly[i][1]
        if lab is not None:
            lines.append(_face_line(fr, lab, h0, h1))
        else:
            p, q = pts[i], pts[(i + 1) % n]
            dx, dy = q[0] - p[0], q[1] - p[1]
            lines.append((-dy, dx, dy * p[0] - dx * p[1]))
    out = []
    for i in range(n):
        got = _meet_sw(lines[i - 1], lines[i]) if math.hypot(*lines[i][:2]) > geom.EPS else None
        out.append(_onto(pts[i], lines[i]) if got is None else got)
    return out


def _onto(p: P2, line: Line3) -> P2:
    """p moved square onto the line (two consecutive edges on one face, or nearly so, meet there)."""
    nn = line[0] * line[0] + line[1] * line[1]
    if nn < geom.EPS:
        return p
    k = (line[0] * p[0] + line[1] * p[1] + line[2]) / nn
    return (p[0] - line[0] * k, p[1] - line[1] * k)


def _clip_sw(pts: list[P2], line: Line3) -> list[P2]:
    out = []
    n = len(pts)
    for i in range(n):
        p, q = pts[i], pts[(i + 1) % n]
        fp = line[0] * p[0] + line[1] * p[1] + line[2]
        fq = line[0] * q[0] + line[1] * q[1] + line[2]
        if fp >= 0:
            out.append(p)
        if (fp >= 0) != (fq >= 0):
            k = fp / (fp - fq)
            out.append((p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k))
    return out


def _clear(fr: Frame, region: list[P2], fills: Sequence[Sequence[Vec]]) -> list[P2]:
    """A board's region clipped COPLANAR_SET clear of each fill's corners (seen square to the board's plane, along
    which its parts stand), by whichever cut along its run or across it keeps the most of the board."""
    for cs in fills:
        if len(region) < 3:
            return []
        ss = [_dot(_sub(c, fr.o), fr.t) for c in cs]
        ws = [_dot(_sub(c, fr.o), fr.b) for c in cs]
        lines = ((1.0, 0.0, -max(ss) - COPLANAR_SET), (-1.0, 0.0, min(ss) - COPLANAR_SET),
                 (0.0, 1.0, -max(ws) - COPLANAR_SET), (0.0, -1.0, min(ws) - COPLANAR_SET))
        region = max((_clip_sw(region, line) for line in lines),
                     key=lambda r: abs(geom.polygon_area(r)) if len(r) >= 3 else 0.0)
    return region


# --------------------------------------------------------------------------------------------- one board
class Window(NamedTuple):
    s0: float
    s1: float
    w0: float
    w1: float


Joint = tuple[Vec, Vec]   # a point on two boards' shared end line and the unit normal of the plane they butt about


def _joint_s(fr: Frame, joint: Joint, ws: Sequence[float], hs: Sequence[float], start: bool) -> float:
    """The s where the board's end butts the joint's plane: every corner (w, h) on it or behind it."""
    q, m = joint
    mt, mb, mn = _dot(m, fr.t), _dot(m, fr.b), _dot(m, fr.n)
    base = _dot(m, _sub(fr.o, q))
    ss = [(-base - w * mb - h * mn) / mt for w in ws for h in hs]
    return max(ss) if start else min(ss)


def _side_w(fr: Frame, f: Face2, ss: Sequence[float], hs: Sequence[float]) -> tuple[float, float]:
    """The w range a side's plumb line leaves the board: every corner (s, h) SEAM_W / 2 inside it."""
    lo, hi = -BIG, BIG
    a, b, mn = _dot2(f.m, fr.t), _dot2(f.m, fr.b), _dot2(f.m, fr.n)
    base = _dot2(f.m, (fr.o[0] - f.q[0], fr.o[1] - f.q[1]))
    if abs(b) < geom.EPS:
        return lo, hi
    for s in ss:
        for h in hs:
            w = (SEAM_W / 2 - base - s * a - h * mn) / b
            lo, hi = (max(lo, w), hi) if b > 0 else (lo, min(hi, w))
    return lo, hi


def _window(fr: Frame, bay: Bay, cov: list[P2], joints: tuple[Optional[Joint], Optional[Joint]],
            hs: Sequence[float], even: bool) -> Window:
    """The board's s and w ranges: its ends at its joints for its w range, its sides inside the bay's for its s range and
    even about the run's axis (so consecutive boards share a centre line), each settled against the other WINDOW_ROUNDS
    times from the cover's ranges (so an end stands no farther back than the board's own corners need)."""
    cs0, cs1 = min(p[0] for p in cov), max(p[0] for p in cov)
    cw0, cw1 = min(p[1] for p in cov), max(p[1] for p in cov)
    s0, s1, w0, w1 = cs0, cs1, cw0, cw1
    for _ in range(WINDOW_ROUNDS):
        s0 = cs0 if joints[0] is None else max(cs0, _joint_s(fr, joints[0], (w0, w1), hs, True))
        s1 = cs1 if joints[1] is None else min(cs1, _joint_s(fr, joints[1], (w0, w1), hs, False))
        lo, hi = -BIG, BIG
        for f in bay.sides:
            a, b = _side_w(fr, f, (s0, s1), hs)
            lo, hi = max(lo, a), min(hi, b)
        half = min(-lo, hi)
        w0, w1 = (max(cw0, -half), min(cw1, half)) if even else (max(cw0, lo), min(cw1, hi))
    return Window(s0, s1, w0, w1)


def _region(fr: Frame, bay: Bay, joints: tuple[Optional[Joint], Optional[Joint]], h0: float, h1: float, even: bool
            ) -> list[P2]:
    cov = _map(fr, bay.poly, h0, h1)
    if len(cov) < 3:
        return []
    win = _window(fr, bay, cov, joints, (h0, h1), even)
    if win.s1 - win.s0 < SLICE_MIN or win.w1 - win.w0 < SLICE_MIN:
        return []
    for line in ((1.0, 0.0, -win.s0), (-1.0, 0.0, win.s1), (0.0, 1.0, -win.w0), (0.0, -1.0, win.w1)):
        cov = _clip_sw(cov, line)
        if len(cov) < 3:
            return []
    return cov


def _toward(p: P2, c: P2) -> P2:
    """p moved FIT_TOL toward c (a grid point on the region's edge counts as inside it)."""
    d = math.dist(p, c)
    return p if d < FIT_TOL else (p[0] + (c[0] - p[0]) * FIT_TOL / d, p[1] + (c[1] - p[1]) * FIT_TOL / d)


def _stray(shell: geom.Shell, fr: Frame, s: float, w: float) -> float:
    x = _plan(fr, s, w, 0.0)
    return _dot(_sub(shell.point(x[0], x[1]), x), fr.n)


def _strays(shell: geom.Shell, fr: Frame, region: list[P2]) -> tuple[list[tuple[float, float]], float]:
    """S's height over the board's plane (along its normal) at the region's corners and the grid points inside it, each
    with its s, and S's sharpest bend over the grid (its second differences along s and w, per stud squared)."""
    ss, ws = [p[0] for p in region], [p[1] for p in region]
    s0, w0 = min(ss), min(ws)
    hs, hw = (max(ss) - s0) / FIT_GRID, (max(ws) - w0) / FIT_GRID
    grid = [[_stray(shell, fr, s0 + hs * i, w0 + hw * j) for j in range(FIT_GRID + 1)] for i in range(FIT_GRID + 1)]
    out = [(s, _stray(shell, fr, s, w)) for s, w in region]
    mid = (sum(ss) / len(ss), sum(ws) / len(ws))
    out += [(s0 + hs * i, grid[i][j]) for i in range(FIT_GRID + 1) for j in range(FIT_GRID + 1)
            if geom.point_in_polygon(region, _toward((s0 + hs * i, w0 + hw * j), mid))]
    bend = 0.0
    for i in range(1, FIT_GRID):
        for j in range(FIT_GRID + 1):
            if hs > geom.EPS:
                bend = max(bend, abs(grid[i - 1][j] - 2 * grid[i][j] + grid[i + 1][j]) / (hs * hs))
            if hw > geom.EPS:
                bend = max(bend, abs(grid[j][i - 1] - 2 * grid[j][i] + grid[j][i + 1]) / (hw * hw))
    return out, bend


# --------------------------------------------------------------------------------------------- the pieces
Piece = tuple[str, float, float, float, float, int, int]   # (shape, s, w, s length, w length, s sign, w sign)


def _trapezoid(sa: float, sb: float, lo: tuple[float, float], hi: tuple[float, float], out: list[Piece],
               depth: int = 0) -> None:
    """A slice between sa and sb whose lower and upper bounds run straight from lo[0] to lo[1] and hi[0] to hi[1]:
    a box and up to two right-angled wedges (split in two while the box would be empty)."""
    wl, wh = max(lo), min(hi)
    if wl > wh:
        if depth >= SPLIT_ROUNDS or (sb - sa) / 2 < SLICE_MIN:
            return
        sm = (sa + sb) / 2
        lm, hm = (lo[0] + lo[1]) / 2, (hi[0] + hi[1]) / 2
        _trapezoid(sa, sm, (lo[0], lm), (hi[0], hm), out, depth + 1)
        _trapezoid(sm, sb, (lm, lo[1]), (hm, hi[1]), out, depth + 1)
        return
    if wh - wl >= SLICE_MIN:
        out.append((rows.SHAPE_BOX, sa, wl, sb - sa, wh - wl, 1, 1))
    if abs(lo[1] - lo[0]) >= SLICE_MIN:   # the wedge under the box: its right angle on the box's lower side
        out.append((rows.SHAPE_WEDGE, sa, wl, sb - sa, wl - lo[0], 1, -1) if lo[0] < lo[1]
                   else (rows.SHAPE_WEDGE, sb, wl, sb - sa, wl - lo[1], -1, -1))
    if abs(hi[1] - hi[0]) >= SLICE_MIN:
        out.append((rows.SHAPE_WEDGE, sa, wh, sb - sa, hi[0] - wh, 1, 1) if hi[0] > hi[1]
                   else (rows.SHAPE_WEDGE, sb, wh, sb - sa, hi[1] - wh, -1, 1))


def _at_s(p: P2, q: P2, s: float) -> float:
    return p[1] + (q[1] - p[1]) * (s - p[0]) / (q[0] - p[0])


def pieces(region: list[P2]) -> tuple[list[Piece], int]:
    """The region cut at its corners' s into slices, each pair of edges across a slice a trapezoid (_trapezoid);
    neighbouring boxes of one w range merged. Returns the pieces and how many slivers were left out."""
    cuts = sorted({p[0] for p in region})
    n = len(region)
    out: list[Piece] = []
    dropped = 0
    for sa, sb in zip(cuts, cuts[1:]):
        if sb - sa < SLICE_MIN:
            dropped += 1
            continue
        sm = (sa + sb) / 2
        edges = []
        for i in range(n):
            p, q = region[i], region[(i + 1) % n]
            if min(p[0], q[0]) <= sm <= max(p[0], q[0]) and p[0] != q[0]:
                edges.append(((_at_s(p, q, sa), _at_s(p, q, sb)), _at_s(p, q, sm)))
        edges.sort(key=lambda e: e[1])
        for k in range(0, len(edges) - 1, 2):
            if edges[k + 1][1] - edges[k][1] >= SLICE_MIN:
                _trapezoid(sa, sb, edges[k][0], edges[k + 1][0], out)
    return _align(_merge(out)), dropped


def _align(ps: list[Piece]) -> list[Piece]:
    """Two bars end to end in a board (each at least BAR_ASPECT times as long as wide) that share one side line: one
    box over the narrower's w range runs through both slices and the wider's leftover is a box of its own (the same
    count), so a board's boxes in line share a centre line."""
    out: list[Piece] = []
    last: Optional[int] = None   # out's index of the box in line with the next slice's
    for p in ps:
        q = out[last] if last is not None else None
        if p[0] != rows.SHAPE_BOX or q is None or abs(q[1] + q[3] - p[1]) >= JOINT_TOL:
            if p[0] == rows.SHAPE_BOX:
                last = len(out)
            out.append(p)
            continue
        same_lo, same_hi = abs(q[2] - p[2]) < JOINT_TOL, abs(q[2] + q[4] - p[2] - p[4]) < JOINT_TOL
        lo, hi = max(q[2], p[2]), min(q[2] + q[4], p[2] + p[4])
        wide = q if q[4] > p[4] else p
        rest = (hi, wide[2] + wide[4]) if same_lo else (wide[2], lo)
        if (same_lo == same_hi or q[3] < BAR_ASPECT * q[4] or p[3] < BAR_ASPECT * p[4]
                or rest[1] - rest[0] < SLICE_MIN):
            last = len(out)
            out.append(p)
            continue
        out[last] = (rows.SHAPE_BOX, q[1], lo, q[3] + p[3], hi - lo, 1, 1)
        out.append((rows.SHAPE_BOX, wide[1], rest[0], wide[3], rest[1] - rest[0], 1, 1))
    return out


def _merge(ps: list[Piece]) -> list[Piece]:
    out: list[Piece] = []
    for p in ps:
        prev = out[-1] if len(out) > 0 else None
        if (prev is not None and p[0] == prev[0] == rows.SHAPE_BOX and abs(prev[1] + prev[3] - p[1]) < JOINT_TOL
                and abs(prev[2] - p[2]) < JOINT_TOL and abs(prev[4] - p[4]) < JOINT_TOL):
            w0, w1 = max(prev[2], p[2]), min(prev[2] + prev[4], p[2] + p[4])
            out[-1] = (rows.SHAPE_BOX, prev[1], w0, p[1] + p[3] - prev[1], w1 - w0, 1, 1)
        else:
            out.append(p)
    return out


def _part(fr: Frame, pc: Piece, under: float, sz: Sizes, sid: str, owner: rlay.Owner) -> rlay.Part:
    shape, s, w, ls, lw, ks, kw = pc
    mid = under + sz.t / 2
    if shape == rows.SHAPE_BOX:
        c = _plan(fr, s + ls / 2, w + lw / 2, mid)
        return rlay.Part(shape, c, ls, lw, sz.t, fr.t, fr.n, sz.oak, LOCKED, C_BOARD, sid, owner)
    ey = _mul(fr.b, float(kw))            # the w leg, from the right angle
    along = _mul(fr.t, float(ks))         # the s leg
    ex = _cross(ey, _mul(along, -1.0))
    c = _add(_add(_plan(fr, s, w, mid), _mul(ey, lw / 2)), _mul(along, ls / 2))
    return rlay.Part(shape, c, sz.t, ls, lw, ex, ey, sz.oak, LOCKED, C_BOARD_CUT, sid, (C_BOARD_CUT,) + owner[1:])
