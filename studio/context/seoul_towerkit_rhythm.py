#!/usr/bin/env python3
"""The shared tower kit's pier and slot rhythm (brief 60 item 11; docs/detail-notes/60-towers/kit.md "Pieces" 9): the
one rule the skin builds by and the face query reads, so the two can't disagree. Pure Python 3, stdlib plus
seoul_towerkit_values.

Units: plan studs along a main face, measured from the face's start (its CCW first point).

The rule: slots SLOT_W wide, piers between them PIER_W (PIER_SLOTS * SLOT_W) wide, so the pitch is SLOT_W + PIER_W.
The run of slots is centred on the face and the remainder split equally into the two end piers, each at least PIER_W
wide: n = floor((face_len - PIER_W) / PITCH) slots. A face too short for one slot gets none (all pier).

API
    PIER_W, PITCH: the pier width and the slot pitch.
    slots(face_len) -> list[(s0, s1)]: the slot spans along the face, in order.
    end_pier(face_len) -> float: the width of each end pier (face_len / 2 when there are no slots).
    kept_piers(count, keep_every) -> tuple[bool, ...]: which of a face's count piers (the end piers included, so a run
        of n slots has n + 1, in order along the face) stand through a zone that keeps every keep_every-th pier: pier
        k when min(k, count - 1 - k) is a multiple of keep_every, so the end piers always stand and the run is
        symmetric on the face (keep_every 2: openings of 2, 3, 2 slots on 7 slots, 2, 1, 2 on 5). The skin and the
        face query both read it. ValueError when keep_every is under 1.

The suite: python3 studio/context/tests/seoul_towerkit_rhythm_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_values as V  # noqa: E402

PIER_W = V.PIER_SLOTS * V.SLOT_W
PITCH = V.SLOT_W + PIER_W


def _count(face_len: float) -> int:
    return max(0, math.floor((face_len - PIER_W) / PITCH))


def slots(face_len: float) -> list[tuple[float, float]]:
    """The slot spans (s0, s1) along a main face face_len long."""
    n = _count(face_len)
    if n == 0:
        return []
    start = end_pier(face_len)
    return [(start + k * PITCH, start + k * PITCH + V.SLOT_W) for k in range(n)]


def end_pier(face_len: float) -> float:
    """Each end pier's width on a main face face_len long."""
    n = _count(face_len)
    if n == 0:
        return face_len / 2
    run = n * V.SLOT_W + (n - 1) * PIER_W
    return (face_len - run) / 2


def kept_piers(count: int, keep_every: int) -> tuple[bool, ...]:
    """Which of count piers stand through a zone keeping every keep_every-th pier (module docstring)."""
    if keep_every < 1:
        raise ValueError("seoul_towerkit_rhythm.kept_piers: keep_every %r is under 1" % keep_every)
    return tuple(min(k, count - 1 - k) % keep_every == 0 for k in range(count))
