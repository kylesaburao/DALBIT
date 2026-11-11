"""One stadium roof deck run (b1's section `Roof`): a bay's boards cut, fitted as chords on S, split for S's curve and
the gate's corners, then laid with their lifts and clears as Boards. Pure, values passed in, no rows and no ctx.
seoul_roof_deck's docstring is the deck's design ("The layer", "The runs", "The joints", "Misfits"); seoul_roof_deck_lay
reads this, and seoul_roof_deck_joints is the joints rule it keeps.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    _run(shell, bay, sz, counts, lifts, held, clears) -> [Board]: the bay's boards with these lifts and fills to clear,
        counting into counts; held memoizes each bay's cut run across the lays.
    _cut_run, _fit_run, _lifted, _misfit: the run's cuts and fits, a board with its lift, and the misfit test (each
        documented where it is defined).
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional

import seoul_roof_deck_joints as joints_of   # the board joints under the joints gate
import seoul_roof_geom as geom
import seoul_roof_ribs_corner as corr   # the gate's corner measure's boxes
from seoul_roof_deck_base import (
    BAR_ASPECT, BOARD_ID, BOARD_L, BOARD_MIN, C_BOARD, CHAIN_ASPECT, CHAIN_ROUNDS, FIT_MARGIN, FIT_ROUNDS, FIT_TOL,
    JOINT_TOL, LIFT_THIN_MIN, N_CLEARED, N_DROPPED, N_EMPTY, N_MISFIT, N_SPLIT, OWNER_STRIDE, P2, SEAM_W, SPLIT_ROUNDS,
    WARN, Bay, Board, Frame, Sizes, Vec, _add, _along, _cross, _dot, _dot2, _mul, _sub, _unit,
)
from seoul_roof_deck_board import Joint, _clear, _part, _region, _strays, pieces


# --------------------------------------------------------------------------------------------- a run
class Fit(NamedTuple):
    fr: Frame
    region: list[P2]
    under: float            # a flat board's underside over its plane; a chord's rise still needed for S to stay under it
    sag: float
    bend: float
    at: float               # where along a chord (0 its start, 1 its end) S stands highest over the underside
    even: bool = False      # a chord: its sides even about the run's axis


Ends = tuple[Optional[Joint], Optional[Joint]]


def _chord(shell: geom.Shell, bay: Bay, a: Vec, b: Vec, x0: float, x1: float) -> Frame:
    """A board's frame on the chord from end line point a to b: o their midpoint, t along the chord, n S's normal at the
    board's plan centre square to t, b across (n x t)."""
    c = _along(bay.mid, bay.axis, (x0 + x1) / 2)
    t = _unit(_sub(b, a))
    n0 = shell.normal(c[0], c[1])
    n = _unit(_sub(n0, _mul(t, _dot(n0, t))))
    return Frame(_mul(_add(a, b), 0.5), t, _cross(n, t), n)


def _rise(f: Fit) -> tuple[float, float]:
    """How far a board still dipping under S raises its start and end: its rise split between them by where S stands
    highest (the least squares split that lifts that point by the rise)."""
    if len(f.region) < 3 or f.under <= FIT_TOL:
        return 0.0, 0.0
    a, b = 1.0 - f.at, f.at
    k2 = a * a + b * b
    return f.under * a / k2, f.under * b / k2


def _narrow(f: Fit) -> bool:
    """Whether a board is long for its width (CHAIN_ASPECT): its region's s extent over its w extent."""
    if len(f.region) < 3:
        return False
    ss, ws = [p[0] for p in f.region], [p[1] for p in f.region]
    return max(ss) - min(ss) >= CHAIN_ASPECT * (max(ws) - min(ws))


Lifts = list[list[float]]   # each board's start and end lifted along S's normal at its cuts


class Layout(NamedTuple):
    """How a run's boards lie: which joints share an end line (by cut), which boards are chords (else flat) and which
    keep their sides even about the run's axis (a shared end)."""
    shared: set[int]
    chord: list[bool]
    even: list[bool]


def _lay_run(shell: geom.Shell, bay: Bay, cuts: list[float], feet: list[tuple[Vec, Vec]], lifts: Lifts, lay: Layout,
             sz: Sizes) -> tuple[list[Fit], list[Ends]]:
    """The run's boards (feet: S's point and normal at each cut): a chord between its lifted end points, or flat on S's
    tangent plane at its plan centre. Each butts the next about its own end face (through the shared end point, or S's
    point at the cut): the earlier board's end square on the joint, the later board's every corner on it or past it."""
    n = len(cuts) - 1
    starts = [_add(feet[k][0], _mul(feet[k][1], lifts[k][0])) for k in range(n)]
    stops = [_add(feet[k + 1][0], _mul(feet[k + 1][1], lifts[k][1])) for k in range(n)]
    frames = [_chord(shell, bay, starts[k], stops[k], cuts[k], cuts[k + 1]) if lay.chord[k]
              else _frame(shell, _along(bay.mid, bay.axis, (cuts[k] + cuts[k + 1]) / 2), bay.axis) for k in range(n)]
    joints: list[Joint] = [(stops[k - 1] if k in lay.shared else feet[k][0], frames[k - 1].t) for k in range(1, n)]
    ends: list[Ends] = [(None if k == 0 else joints[k - 1], None if k == n - 1 else joints[k]) for k in range(n)]
    fits = [_fit(shell, bay, frames[k], ends[k], sz, math.dist(starts[k], stops[k]), lay.even[k]) if lay.chord[k]
            else _flat_fit(shell, bay, frames[k], ends[k], sz) for k in range(n)]
    return fits, ends


def _fit_run(shell: geom.Shell, bay: Bay, cuts: list[float], sz: Sizes) -> tuple[list[Fit], list[Ends]]:
    """The run's boards as chords, each end line through S's point on the axis at its cut, lifted along S's normal
    until no chord's underside dips under S (FIT_MARGIN / 2 to spare), CHAIN_ROUNDS rounds at most. Where two narrow
    boards meet (_narrow, read off the boards laid flat on S's tangent planes first), both share that end line and keep
    their sides even about the axis, so they meet on one line in plane and height; any other end lifts on its own."""
    plan = [_along(bay.mid, bay.axis, x) for x in cuts]
    feet = [(shell.point(p[0], p[1]), shell.normal(p[0], p[1])) for p in plan]
    n = len(cuts) - 1
    lifts: Lifts = [[0.0, 0.0] for _ in range(n)]
    fits, ends = _lay_run(shell, bay, cuts, feet, lifts, Layout(set(), [False] * n, [False] * n), sz)
    narrow = [_narrow(f) for f in fits]
    shared = {k for k in range(1, n) if narrow[k - 1] and narrow[k]}
    lay = Layout(shared, [True] * n, [k in shared or k + 1 in shared for k in range(n)])
    for _ in range(CHAIN_ROUNDS):
        fits, ends = _lay_run(shell, bay, cuts, feet, lifts, lay, sz)
        rise = [list(_rise(f)) for f in fits]
        for k in shared:
            rise[k - 1][1] = rise[k][0] = max(rise[k - 1][1], rise[k][0])
        if max(max(r) for r in rise) <= 0.0:
            break
        lifts = [[a + ra, b + rb] for (a, b), (ra, rb) in zip(lifts, rise)]
    else:
        print("%s seoul_roof_deck: a run's end lines did not settle in %d rounds at (%.1f, %.1f); a board still under S "
              "lifts off its end lines" % (WARN, CHAIN_ROUNDS, bay.mid[0], bay.mid[1]))
    out = [f._replace(under=max(f.under, 0.0)) for f in fits]
    for k, f in enumerate(out):
        if f.even and _misfit(f, sz):
            free = _fit(shell, bay, f.fr, ends[k], sz, math.inf, False)   # its rise's place is not read
            if len(free.region) >= 3 and not _misfit(free, sz):
                out[k] = f._replace(region=free.region, sag=free.sag, bend=free.bend, even=False)
    return out, ends


def _frame(shell: geom.Shell, c: P2, axis: P2) -> Frame:
    n, t, b = shell.frame(c[0], c[1], axis)
    return Frame(shell.point(*c), t, b, n)


def _flat_fit(shell: geom.Shell, bay: Bay, fr: Frame, joints: Ends, sz: Sizes) -> Fit:
    """One board flat on S's tangent plane at its plan centre, its underside lifted to the highest point of S over it
    (FIT_MARGIN / 2 to spare), FIT_ROUNDS rounds (the underside's height moves its conservative faces)."""
    under, sag, bend = 0.0, 0.0, 0.0
    region: list[P2] = []
    for _ in range(FIT_ROUNDS):
        region = _region(fr, bay, joints, under, under + sz.t, False)
        if len(region) < 3:
            return Fit(fr, [], 0.0, 0.0, 0.0, 0.0)
        strays, bend = _strays(shell, fr, region)
        top = max(v for _, v in strays)
        settled = abs(top + FIT_MARGIN / 2 - under) <= FIT_TOL
        under, sag = max(under, top + FIT_MARGIN / 2), top - min(v for _, v in strays)
        if settled:
            break
    return Fit(fr, region, under, sag, bend, 0.0)


def _fit(shell: geom.Shell, bay: Bay, fr: Frame, joints: Ends, sz: Sizes, length: float, even: bool) -> Fit:
    """One board on its chord (`length` long, its frame's o at the middle; even: its sides even about the axis): its
    region, how far its underside must still rise for S to stay under it (FIT_MARGIN / 2 to spare), S's stray from its
    plane, S's sharpest bend over it and where S stands highest."""
    region = _region(fr, bay, joints, 0.0, sz.t, even)
    if len(region) < 3:
        return Fit(fr, [], 0.0, 0.0, 0.0, 0.0, even)
    strays, bend = _strays(shell, fr, region)
    top_s, top = max(strays, key=lambda v: v[1])
    lo = min(v for _, v in strays)
    return Fit(fr, region, top + FIT_MARGIN / 2, top - lo, bend, min(1.0, max(0.0, 0.5 + top_s / length)), even)


def _misfit(f: Fit, sz: Sizes) -> bool:
    """Whether a board strays past the share or lies over a crease of S."""
    return _over(f, sz) or f.bend > sz.crease


def _over(f: Fit, sz: Sizes) -> bool:
    """Whether S strays from the board's plane past the share (with the layer's tolerance to spare)."""
    return f.sag > sz.sag - FIT_MARGIN


def _extent(bay: Bay) -> tuple[float, float]:
    xs = [_dot2(bay.axis, (p[0] - bay.mid[0], p[1] - bay.mid[1])) for p, _ in bay.poly]
    return min(xs), max(xs)


CutRun = tuple[list[float], list[Fit], list[Ends], int]   # (cuts, each board's fit, each board's ends, splits made)


def _cut_run(shell: geom.Shell, bay: Bay, sz: Sizes) -> CutRun:
    x0, x1 = _extent(bay)
    cap = BOARD_L if bay.taper <= 0 else min(BOARD_L, (sz.rib_w - SEAM_W) / 2 / bay.taper)
    n = max(1, math.ceil((x1 - x0) / cap))
    cuts = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    fits: list[Fit] = []
    ends: list[Ends] = []
    splits = 0
    for r in range(SPLIT_ROUNDS + 1):
        fits, ends = _fit_run(shell, bay, cuts, sz)
        turns = joints_of.corner_turns([_box(f, sz) for f in fits], BAR_ASPECT, JOINT_TOL)
        longer = {k if cuts[k + 1] - cuts[k] >= cuts[k + 2] - cuts[k + 1] else k + 1 for k in turns}
        split = [k for k, f in enumerate(fits)
                 if (_over(f, sz) or k in longer) and (cuts[k + 1] - cuts[k]) / 2 >= BOARD_MIN]
        if len(split) == 0 or r == SPLIT_ROUNDS:
            break
        splits += len(split)
        for k in reversed(split):
            cuts.insert(k + 1, (cuts[k] + cuts[k + 1]) / 2)
    return cuts, fits, ends, splits


def _box(f: Fit, sz: Sizes) -> corr.Box:
    """A board as the joints gate reads it (seoul_roof_ribs_corner.Box): its region's s and w extents, sz.t thick."""
    if len(f.region) < 3:
        return corr.box(f.fr.o, f.fr.t, f.fr.n, 0.0, 0.0, sz.t)
    ss, ws = [p[0] for p in f.region], [p[1] for p in f.region]
    return corr.box(f.fr.o, f.fr.t, f.fr.n, max(ss) - min(ss), max(ws) - min(ws), sz.t)


def _lifted(f: Fit, bay: Bay, ends: Ends, sz: Sizes, lift: float) -> tuple[list[P2], float, Sizes]:
    """A board's region, underside and sizes with its lift (its fit's own when it has none, or when the lift empties
    it): thinner by the lift, down to LIFT_THIN_MIN of its thickness."""
    if lift <= 0.0:
        return f.region, f.under, sz
    t = max(sz.t - lift, sz.t * LIFT_THIN_MIN)
    region = _region(f.fr, bay, ends, f.under + lift, f.under + lift + t, f.even)
    if len(region) < 3:
        print("%s seoul_roof_deck: a lift of %.3f empties a board at (%.1f, %.1f); it stays at its fit"
              % (WARN, lift, f.fr.o[0], f.fr.o[1]))
        return f.region, f.under, sz
    return region, f.under + lift, sz._replace(t=t)


def _run(shell: geom.Shell, bay: Bay, sz: Sizes, counts: dict[str, int], lifts: dict[str, float],
         held: dict[str, CutRun], clears: dict[str, list[list[Vec]]]) -> list[Board]:
    # Exact: _cut_run reads only the shell (one per _deck), the bay and the sizes, whose repr tells apart every value,
    # and never the lifts, and nothing below edits its result; so a later lay of an equal bay gets the same run. Its
    # one effect, the splits it counts, is added again per lay.
    key = repr((bay, sz))
    run = held.get(key)
    if run is None:
        run = _cut_run(shell, bay, sz)
        held[key] = run
    cuts, fits, ends, splits = run
    counts[N_SPLIT] += splits
    out = []
    number = 0
    for k, f in enumerate(fits):
        if len(f.region) < 3:
            counts[N_EMPTY] += 1
            continue
        number += 1
        sid = BOARD_ID % (bay.lobe, bay.pass_, bay.index, number)
        owner = (C_BOARD, bay.lobe, (bay.pass_ * OWNER_STRIDE + bay.index) * OWNER_STRIDE + number)
        region, under, fitted = _lifted(f, bay, ends[k], sz, lifts.get(sid, 0.0))
        fills = clears.get(sid, [])
        if len(fills) > 0:
            region = _clear(f.fr, region, fills)
            counts[N_CLEARED] += 1
        got, dropped = pieces(region)
        counts[N_DROPPED] += dropped
        parts = [_part(f.fr, pc, under, fitted, sid, owner) for pc in got]
        if len(parts) == 0:
            if len(fills) > 0:
                print("%s seoul_roof_deck: clearing %d fills leaves nothing of the board at (%.1f, %.1f)"
                      % (WARN, len(fills), f.fr.o[0], f.fr.o[1]))
            continue
        misfit = _misfit(f, sz)
        counts[N_MISFIT] += 1 if misfit else 0
        out.append(Board(sid, (f.fr.o[0], f.fr.o[1]), cuts[k + 1] - cuts[k], f.sag, f.bend, misfit, parts))
    return out
