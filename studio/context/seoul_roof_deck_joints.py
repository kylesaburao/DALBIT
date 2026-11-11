"""The stadium roof deck's board joints under the joints gate (brief 50 item 9; b1's section `Roof`): pure, values
passed in, no rows and no ctx. seoul_roof_deck's docstring is the deck's design; seoul_roof_deck_lay._deck and
seoul_roof_deck_run._cut_run read this.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

What it does
- A lifted board is thinner by its lift, its top kept (seoul_roof_deck_run._lifted), so its centre line stands half its lift
  over an unlifted neighbour's. Two boards of one run meeting end to end are one joint to the joints gate, which reads
  that offset across their thin side: so along each run the lifts step by at most `step` from board to board, the
  smaller raised (a lift only raises a board's underside off what is under it, so raising one never makes it meet
  more).
- A turn between two boards of a run that are both joint members (bars: JOINT_ASPECT times as long as wide) is one
  run to the gate only while it snaps (seoul_roof_ribs_corner.snaps); past that the gate reads a corner whose inner
  corner lies under the boards, held by nothing (corner_turns finds them, and the run's cut halves a board there).

API
    even(runs, lifts, step) -> bool: each run (its boards' ids in order) with its lifts (id -> lift, 0 when absent)
        raised until consecutive boards differ by at most step, in place; whether any rose.
    corner_turns(boards, aspect, tol) -> [k]: each k where boards k and k + 1 (Box each, seoul_roof_ribs_corner, its
        run first, its across axis its width) are both bars of aspect and the gate reads their turn as a corner.
"""
from __future__ import annotations

from typing import Sequence

import seoul_roof_ribs_corner as corner   # the gate's snap


def even(runs: Sequence[Sequence[str]], lifts: dict[str, float], step: float) -> bool:
    """Consecutive boards' lifts within step of each other along every run, the smaller raised (module docstring)."""
    rose = False
    for run in runs:
        got = [lifts.get(sid, 0.0) for sid in run]
        for order in (range(1, len(got)), range(len(got) - 2, -1, -1)):
            for k in order:
                prev = k - 1 if order.step > 0 else k + 1
                if got[k] < got[prev] - step:
                    got[k] = got[prev] - step
        for sid, lift in zip(run, got):
            if lift > lifts.get(sid, 0.0):
                lifts[sid] = lift
                rose = True
    return rose


def corner_turns(boards: Sequence[corner.Box], aspect: float, tol: float) -> list[int]:
    """The turns between consecutive bars the gate reads as corners (module docstring)."""
    def bar(b: corner.Box) -> bool:
        return b.size[0] >= aspect * max(b.size[1:])
    return [k for k, (a, b) in enumerate(zip(boards, boards[1:])) if bar(a) and bar(b) and not corner.snaps(a, b, tol)]
