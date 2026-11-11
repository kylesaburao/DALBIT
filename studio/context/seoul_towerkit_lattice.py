#!/usr/bin/env python3
"""The shared tower kit's lattice screens (brief 60 item 9; docs/detail-notes/60-towers/kit.md piece 8): the bar
centrelines of a slot's screen, one classic pattern per tower in one family. Pure Python 3, stdlib only: no rows, no
Roblox; the slot skin (seoul_towerkit_skin) builds the bars, with the one frame, bar section and glow every pattern
shares.

Panel coordinates: x across the panel (0 to w), y up it (0 to h); the panel is the frame's opening. Every pattern is
centred on the panel, its repeat LATTICE_CELL (seoul_towerkit_values), so a slot's screen reads the same wherever it
stands. The frame covers the panel's edges, so a bar along an edge (closer to it than half the bar section,
LATTICE_BAR) is left to the frame, and a clipped piece shorter than MIN_SIZE (the part limit) is dropped.

Patterns (seoul_towerkit_values.PATTERN_*):
- bitsal (GUST): diagonal bars crossing at right angles, at 45 degrees, one cell apart along the panel's edges.
- ajasal (NEEDLE): the 亞 motif repeated: in each cell a cross whose arms are a third of the cell wide, its outline
  drawn with the neighbours' arms meeting at the cell's edges, so the crosses interlock with square rings round the
  cells' corners.
- tteulsal (SKY GATE): the open square grid, one cell apart both ways.
- x (GUST's junction screens): one X per panel, its two bars corner to corner, whatever the panel's size.

API
    Segment2 = seoul_towerkit_form.Segment2, ((x0, y0), (x1, y1))
    bars(pattern, w, h) -> list[Segment2]: the bars of `pattern` clipped to a w x h panel, in a fixed order. Raises
        ValueError on an unknown pattern or a panel side that isn't positive.

The suite: python3 studio/context/tests/seoul_towerkit_lattice_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

Pt2 = F.Point2
Segment2 = F.Segment2

ARM_SHARE = 1 / 3          # ajasal: a cross's arm is a third of its cell wide (the 亞 motif's proportion)
HALF = 0.5


def bars(pattern: str, w: float, h: float) -> list[Segment2]:
    """The pattern's bars clipped to the panel (module docstring)."""
    if not (w > 0 and h > 0):
        raise ValueError("seoul_towerkit_lattice.bars: the panel %r x %r has a side that isn't positive" % (w, h))
    lines = _PATTERNS.get(pattern)
    if lines is None:
        raise ValueError("seoul_towerkit_lattice.bars: unknown pattern %r (expected one of %r)" % (pattern, V.PATTERNS))
    out: list[Segment2] = []
    for seg in lines(w, h, V.LATTICE_CELL):
        clipped = _clip(seg, w, h)
        if clipped is not None and _keeps(clipped, w, h):
            out.append(clipped)
    return out


# ---------------------------------------------------------------------------------------------------- patterns
def _repeats(span: float, cell: float) -> range:
    """The cell offsets k (centre + k * cell) that reach past a panel of `span` from its centre, one extra each way."""
    n = math.ceil(span / cell) + 1
    return range(-n, n + 1)


def _bitsal(w: float, h: float, cell: float) -> list[Segment2]:
    cx, cy = w * HALF, h * HALF
    reach = w + h
    out: list[Segment2] = []
    for k in _repeats(reach, cell):
        x = cx + k * cell                      # where the bar crosses the panel's mid height
        out.append(((x - reach, cy - reach), (x + reach, cy + reach)))
        out.append(((x - reach, cy + reach), (x + reach, cy - reach)))
    return out


def _tteulsal(w: float, h: float, cell: float) -> list[Segment2]:
    cx, cy = w * HALF, h * HALF
    out: list[Segment2] = [((cx + i * cell, 0.0), (cx + i * cell, h)) for i in _repeats(w, cell)]
    out += [((0.0, cy + j * cell), (w, cy + j * cell)) for j in _repeats(h, cell)]
    return out


def _ajasal(w: float, h: float, cell: float) -> list[Segment2]:
    """Per cell, the cross centred at (x, y): its arms' long sides bridged to the next cell right and up (a run of
    cell - arm between two crosses' notches), and the arm ends it shares with those neighbours."""
    arm = cell * ARM_SHARE
    a, c = arm * HALF, cell * HALF
    out: list[Segment2] = []
    for i in _repeats(w, cell):
        for j in _repeats(h, cell):
            x, y = w * HALF + i * cell, h * HALF + j * cell
            out += [((x + a, y - a), (x + cell - a, y - a)), ((x + a, y + a), (x + cell - a, y + a)),
                    ((x - a, y + a), (x - a, y + cell - a)), ((x + a, y + a), (x + a, y + cell - a)),
                    ((x + c, y - a), (x + c, y + a)), ((x - a, y + c), (x + a, y + c))]
    return out


def _x(w: float, h: float, cell: float) -> list[Segment2]:
    """The panel's two diagonals; the cell plays no part."""
    return [((0.0, 0.0), (w, h)), ((0.0, h), (w, 0.0))]


_PATTERNS = {V.PATTERN_BITSAL: _bitsal, V.PATTERN_AJASAL: _ajasal, V.PATTERN_TTEULSAL: _tteulsal, V.PATTERN_X: _x}


# ---------------------------------------------------------------------------------------------------- clipping
def _clip(seg: Segment2, w: float, h: float) -> Segment2 | None:
    """The part of the segment inside [0, w] x [0, h] (Liang-Barsky), None when nothing is."""
    (x0, y0), (x1, y1) = seg
    dx, dy = x1 - x0, y1 - y0
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, x0), (dx, w - x0), (-dy, y0), (dy, h - y0)):
        if p == 0:
            if q < 0:
                return None
            continue
        t = q / p
        if p < 0:
            t0 = max(t0, t)
        else:
            t1 = min(t1, t)
        if t0 > t1:
            return None
    return _inside(x0 + t0 * dx, y0 + t0 * dy, w, h), _inside(x0 + t1 * dx, y0 + t1 * dy, w, h)


def _inside(x: float, y: float, w: float, h: float) -> Pt2:
    """A clipped end on the panel, its float error at an edge taken back onto the edge."""
    return min(max(x, 0.0), w), min(max(y, 0.0), h)


def _keeps(seg: Segment2, w: float, h: float) -> bool:
    """Whether a clipped bar stays: at least MIN_SIZE long, and not along an edge the frame covers."""
    (x0, y0), (x1, y1) = seg
    if math.hypot(x1 - x0, y1 - y0) < V.MIN_SIZE:
        return False
    edge = V.LATTICE_BAR * HALF
    if x0 == x1 and (x0 < edge or x0 > w - edge):
        return False
    if y0 == y1 and (y0 < edge or y0 > h - edge):
        return False
    return True
