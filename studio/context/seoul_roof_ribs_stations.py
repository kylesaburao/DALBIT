"""The stadium roof lattice's stations along a rib (brief 42 answer 121, brief 50 item 9; b1's section `Roof`): pure
geometry for seoul_roof_ribs_layout, values passed in, no rows and no ctx. seoul_roof_ribs' docstring is the lattice's
design.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it lays
- A run's stations (stations): its ends and every crossing it runs through, and between them the splits
  _sag_split makes (the fewest even pieces within the sag, each split again where its chord
  would stand more than RIB_RISE over S).
- Settled turns: a turn too slight for its pieces (seoul_roof_ribs_corner.backs: one end's draw-back to the joints
  gate's inner corner would cut its piece back past BACK_SHARE of its length, so the turn would stand both ends back
  the mean and leave a shortfall) has its shorter piece's split stations moved or merged: the shorter piece's far
  split dropped, else the turn's own split dropped, else the far split moved away from the turn in MOVE_STEPS steps
  up to its next station. A change holds only while every chord it makes keeps the sag and RIB_RISE and no turn it
  touches is left too slight; the ends and crossings never move. A turn no change settles keeps its stations.

- An end past its guess: a run's end stands on the plane of the member face it meets; where its end piece would run on
  past that station and its top stand more than RIB_RISE over S out to where it ends (its stop, less the draw-back
  its fill's turn takes: seoul_roof_ribs_layout's end_at), the run ends at the stop (past_end). An end whose piece
  stays within RIB_RISE keeps its station.

API
    stations(sh, r, run, inner, sz) -> (ss, at): the run's station parameters along its line, and each crossing's
        number -> its index in ss.
    past_end(sh, sz, (placed, slack), run, (ss, frames), back) -> the run with an end moved out to its stop, or None
        (back(frame, stop, high): the draw-back of the fill at that stop, seoul_roof_ribs_layout.Builder.fill's).
"""
from __future__ import annotations

import math
from typing import Any, Callable, Optional, Sequence

import seoul_roof_ribs_corner as corner
import seoul_roof_ribs_follow as follow
import seoul_roof_ribs_layout as layout   # its records and frames (it imports this module back)

MOVE_STEPS = 8        # tries moving a far split, evenly up to its next station
MAX_SETTLE = 64       # changes per run (a guard)
SAG_SPLIT_MAX = 64    # a station span splits into at most this many pieces (a guard)


def _slight(f1: layout.Frame, f2: layout.Frame, sz: layout.Sizes) -> bool:
    """Whether the turn from f1 to f2 is a corner to the joints gate yet too slight for its pieces (module docstring)."""
    if corner.straight(f1.t, (f1.b, f1.up), f2.t, (f2.b, f2.up), sz.w, sz.h, layout.JOINT_TOL):
        return False
    got = corner.reach_backs(f1.t, (f1.b, f1.up), f2.t, (f2.b, f2.up), sz.w, sz.h)
    return got is not None and max(got[0] / f1.length, got[1] / f2.length) > corner.BACK_SHARE


def _sag_split(sh: Any, r: layout.RibLine, s0: float, s1: float, sag: float, least: float) -> list[float]:
    """s0, the stations between, s1: the fewest equal pieces whose chords sag at most `sag` under S, each then split
    at the point it stands highest over S while that passes RIB_RISE, so no top stands into the deck."""
    ss = [s0 + (s1 - s0) * k / SAG_SPLIT_MAX for k in range(SAG_SPLIT_MAX + 1)]
    for n in range(1, SAG_SPLIT_MAX + 1):
        even = [s0 + (s1 - s0) * k / n for k in range(n + 1)]
        if all(_sag(sh, layout._xy(r, a), layout._xy(r, b)) <= sag for a, b in zip(even, even[1:])):
            ss = even
            break
    out = [ss[0]]
    for a, b in zip(ss, ss[1:]):
        out += follow.rise_split(sh.height, lambda s: layout._xy(r, s), a, b, least, layout.RIB_RISE)[1:]
    return out


def _sag(sh: Any, p: tuple[float, float], q: tuple[float, float]) -> float:
    m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
    return sh.height(*m) - (sh.height(*p) + sh.height(*q)) / 2


def _frames(sh: Any, r: layout.RibLine, ss: Sequence[float], sz: layout.Sizes) -> list[layout.Frame]:
    return layout._centred([layout._frame(sh, layout._xy(r, a), layout._xy(r, b)) for a, b in zip(ss, ss[1:])], sz.h)


def _chord_ok(sh: Any, r: layout.RibLine, a: float, b: float, sz: layout.Sizes) -> bool:
    """Whether the chord a..b keeps the sag and RIB_RISE (_sag_split's rules)."""
    least = sz.w * layout.RISE_MIN_SHARE
    if _sag(sh, layout._xy(r, a), layout._xy(r, b)) > sz.sag:
        return False
    return len(follow.rise_split(sh.height, lambda s: layout._xy(r, s), a, b, least, layout.RIB_RISE)) == 2


def _first_slight(frames: Sequence[layout.Frame], sz: layout.Sizes, skip: set[int]) -> Optional[int]:
    for k, (f1, f2) in enumerate(zip(frames, frames[1:])):
        if k + 1 not in skip and _slight(f1, f2, sz):
            return k
    return None


def _tries(ss: list[float], k: int, frames: Sequence[layout.Frame], fixed: set[int]) -> list[list[float]]:
    """The candidate station lists settling the turn at ss[k + 1] (module docstring's order)."""
    turn = k + 1
    far = k if frames[k].length <= frames[k + 1].length else k + 2
    out = []
    if far not in fixed:
        out.append(ss[:far] + ss[far + 1:])
    if turn not in fixed:
        out.append(ss[:turn] + ss[turn + 1:])
    if far not in fixed:
        nxt = far - 1 if far < turn else far + 1
        for step in range(1, MOVE_STEPS):
            moved = ss[far] + (ss[nxt] - ss[far]) * step / MOVE_STEPS
            out.append(ss[:far] + [moved] + ss[far + 1:])
    return out


def _changed(old: Sequence[float], new: Sequence[float]) -> list[tuple[float, float]]:
    """The chords in new that old lacks."""
    have = set(zip(old, old[1:]))
    return [(a, b) for a, b in zip(new, new[1:]) if (a, b) not in have]


def _settle(sh: Any, r: layout.RibLine, ss: list[float], fixed_s: set[float], sz: layout.Sizes) -> list[float]:
    skip: set[int] = set()
    for _ in range(MAX_SETTLE):
        frames = _frames(sh, r, ss, sz)
        k = _first_slight(frames, sz, skip)
        if k is None:
            return ss
        fixed = {i for i, s in enumerate(ss) if s in fixed_s}
        for new in _tries(ss, k, frames, fixed):
            if not all(_chord_ok(sh, r, a, b, sz) for a, b in _changed(ss, new)):
                continue
            if _count(_frames(sh, r, new, sz), sz) >= _count(frames, sz):
                continue
            ss = new
            break
        else:
            skip.add(k + 1)
    return ss


def _count(frames: Sequence[layout.Frame], sz: layout.Sizes) -> int:
    return sum(1 for f1, f2 in zip(frames, frames[1:]) if _slight(f1, f2, sz))


def stations(sh: Any, r: layout.RibLine, run: layout.Run, inner: Sequence[tuple[float, int]], sz: layout.Sizes
             ) -> tuple[list[float], dict[int, int]]:
    """The run's stations and its crossings' places among them (module docstring)."""
    fixed = [run.a] + [s for s, _ in inner] + [run.b]
    ss: list[float] = [fixed[0]]
    for s0, s1 in zip(fixed, fixed[1:]):
        ss += _sag_split(sh, r, s0, s1, sz.sag, sz.w * layout.RISE_MIN_SHARE)[1:-1] + [s1]   # its end exact
    ss = _settle(sh, r, ss, set(fixed), sz)
    return ss, {n: ss.index(s) for s, n in inner}


def past_end(sh: Any, sz: layout.Sizes, near: tuple[Sequence[Any], float], run: layout.Run,
             pieces: tuple[Sequence[float], Sequence[layout.Frame]],
             back: Callable[[layout.Frame, Any, bool], float]) -> Optional[layout.Run]:
    """The run with an end moved out to where its end piece stops (seoul_roof_ribs_layout's end_at stop on the run's end
    face, with the members' placed solids near it and the slack its corners reach), when the piece would run on past
    the end's station and its top stand more than RIB_RISE over S out to where it ends (the stop less its fill's
    draw-back, as end_at cuts it): the end guessed on the plane of a face met far from its member (a return turned
    against its mouth, a hub's clearance). None when neither end moves."""
    ss, frames = pieces
    moved = run
    for high, end, k in ((False, run.start, 0), (True, run.end, len(frames) - 1)):
        f, tip = frames[k], frames[k].length if high else 0.0
        if end.face is None:
            continue
        at = layout._at(f.o, (f.t, tip))
        got, _ = layout._stop(f, sz, end.face, layout._near(near[0], (at[0], at[1]), f.length + near[1]), high,
                              f.length - tip)
        if got is None:
            continue
        drawn = back(f, got, high) if got.fill > layout.COPLANAR_SET else 0.0
        cut = got.s - drawn if high else got.s + drawn
        if cut <= tip if high else cut >= tip:
            continue
        if follow.stands_over(sh.height, f.o, f.t, (tip, cut), layout.RIB_RISE):
            at_s = ss[k] + got.s * (ss[k + 1] - ss[k]) / f.length
            moved = moved._replace(b=at_s) if high else moved._replace(a=at_s)
    return None if moved is run else moved
