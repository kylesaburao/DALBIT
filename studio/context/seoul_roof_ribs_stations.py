"""The stadium roof lattice's stations along a rib (brief 42 answer 121, brief 50 item 9; b1's section `Roof`): pure
geometry for seoul_roof_ribs_layout, values passed in, no rows and no ctx. seoul_roof_ribs' docstring is the lattice's
design.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it lays
- A run's stations (stations): its ends and every crossing it runs through, and between them the splits
  seoul_roof_ribs_layout._sag_split makes (the fewest even pieces within the sag, each split again where its chord
  would stand more than RIB_RISE over S).
- Settled turns: a turn too slight for its pieces (seoul_roof_ribs_corner.backs: one end's draw-back to the joints
  gate's inner corner would cut its piece back past BACK_SHARE of its length, so the turn would stand both ends back
  the mean and leave a shortfall) has its shorter piece's split stations moved or merged: the shorter piece's far
  split dropped, else the turn's own split dropped, else the far split moved away from the turn in MOVE_STEPS steps
  up to its next station. A change holds only while every chord it makes keeps the sag and RIB_RISE and no turn it
  touches is left too slight; the ends and crossings never move. A turn no change settles keeps its stations.

API
    stations(sh, r, run, inner, sz) -> (ss, at): the run's station parameters along its line, and each crossing's
        number -> its index in ss.
"""
from __future__ import annotations

import math
from typing import Any, Optional, Sequence

import seoul_roof_ribs_corner as corner
import seoul_roof_ribs_follow as follow
import seoul_roof_ribs_layout as layout   # its records, frames and sag split (it imports this module back)

MOVE_STEPS = 8        # tries moving a far split, evenly up to its next station
MAX_SETTLE = 64       # changes per run (a guard)


def _slight(f1: layout.Frame, f2: layout.Frame, sz: layout.Sizes) -> bool:
    """Whether the turn from f1 to f2 is a corner to the joints gate yet too slight for its pieces (module docstring)."""
    if corner.straight(f1.t, (f1.b, f1.up), f2.t, (f2.b, f2.up), sz.w, sz.h, layout.JOINT_TOL):
        return False
    got = corner._raw(f1.t, (f1.b, f1.up), f2.t, (f2.b, f2.up), sz.w, sz.h)
    return got is not None and max(got[0] / f1.length, got[1] / f2.length) > corner.BACK_SHARE


def _frames(sh: Any, r: layout.RibLine, ss: Sequence[float], sz: layout.Sizes) -> list[layout.Frame]:
    return layout._centred([layout._frame(sh, layout._xy(r, a), layout._xy(r, b)) for a, b in zip(ss, ss[1:])], sz.h)


def _chord_ok(sh: Any, r: layout.RibLine, a: float, b: float, sz: layout.Sizes) -> bool:
    """Whether the chord a..b keeps the sag and RIB_RISE (seoul_roof_ribs_layout._sag_split's rules)."""
    least = sz.w * layout.RISE_MIN_SHARE
    if layout._sag(sh, layout._xy(r, a), layout._xy(r, b)) > sz.sag:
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
            nf = _frames(sh, r, new, sz)
            if any(_slight(f1, f2, sz) for f1, f2 in zip(nf, nf[1:])
                   if min(abs(f1.length - f.length) for f in frames) >= 0.0) and \
                    _first_slight(nf, sz, set()) is not None and _count(nf, sz) >= _count(frames, sz):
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
        ss += layout._sag_split(sh, r, s0, s1, sz.sag, sz.w * layout.RISE_MIN_SHARE)[1:-1] + [s1]   # its end exact
    ss = _settle(sh, r, ss, set(fixed), sz)
    return ss, {n: ss.index(s) for s, n in inner}
