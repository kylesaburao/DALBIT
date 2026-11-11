#!/usr/bin/env python3
"""The towers' exported face cuts and the placement they never feed back into (brief 60 rule 2;
docs/detail-notes/60-towers/kit.md "Pieces" 10: "a placement never depends on the cuts it produces"). Pure Python 3.

A tower's spec (seoul_towerkit_spec.TowerSpec) carries the world cuts other sections export onto its faces (the tie's
plates, seoul_stadium_wall_forks.face_cuts; the roof's shoes, seoul_towers_roof_seat.face_cuts). Those exporters place
their shoes by reading the towers' joints and faces, which read the same specs: so while a placement runs on a ctx,
every exporter answers no cuts, and the specs read inside it carry none of them (the placement reads the designed
stone, face_at's cuts=False, which ignores cuts anyway). Outside a placement an exporter builds its cuts once per ctx
(seoul_memo.on_ctx) inside a placement of its own.

The state lives on the ctx (PLACING_ATTR, a depth count), never in this module.

API
    placing(ctx) -> context manager: a placement on ctx; nests.
    is_placing(ctx) -> bool: a placement is running on ctx.
    exported(ctx, name, build) -> dict: {} while placing, else build() inside placing(ctx), held per ctx under name
        (seoul_memo.on_ctx: a copy each call).

The suite: python3 studio/context/tests/seoul_face_cuts_test.py
"""
from __future__ import annotations

import contextlib
import sys
from pathlib import Path
from typing import Any, Callable, Iterator, TypeVar

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_memo  # noqa: E402

T = TypeVar("T")

PLACING_ATTR = "_seoul_placing"   # the ctx attribute holding the running placements' depth


def is_placing(ctx: Any) -> bool:
    return getattr(ctx, PLACING_ATTR, 0) > 0


@contextlib.contextmanager
def placing(ctx: Any) -> Iterator[None]:
    setattr(ctx, PLACING_ATTR, getattr(ctx, PLACING_ATTR, 0) + 1)
    try:
        yield
    finally:
        setattr(ctx, PLACING_ATTR, getattr(ctx, PLACING_ATTR) - 1)


def exported(ctx: Any, name: str, build: Callable[[], dict[str, T]]) -> dict[str, T]:
    if is_placing(ctx):
        return {}

    def placed() -> dict[str, T]:
        with placing(ctx):
            return build()

    return seoul_memo.on_ctx(ctx, name, placed)
