"""Memos for the Seoul plan's repeated pure work (seoul_plan.py and its sections): a value built once and handed out
as a copy, so a caller that edits what it gets never changes what the next caller sees.

API
    on_ctx(ctx, name, build) -> value
        build() once per ctx while ctx.tables holds the same tables (each the same object, under the same key, in the
        same order), so a value read from a section table is rebuilt once a later section adds its table. The memo is
        held on the ctx (MEMO_ATTR); a ctx that takes no attributes builds every time. Each call returns a deep copy.
    on_object(owner, name, build, deps=()) -> value
        build() once per owner object (an immutable input such as seoul_roof_geom.Shell) and the same deps (the other
        inputs build reads, compared by identity), held on the owner (MEMO_ATTR); each call returns a deep copy.
    process(name, key, build) -> value
        build() once per process for a hashable key (PROCESS holds them), whichever namespace asks: the cache for work
        that runpy re-executes in a fresh namespace per load (seoul_plan.district_interface). Each call returns a deep
        copy.

The suite: python3 studio/context/tests/seoul_memo_test.py
"""
from __future__ import annotations

import copy
from typing import Any, Callable, Hashable, TypeVar

T = TypeVar("T")

MEMO_ATTR = "_seoul_memo"      # the attribute holding an owner's memos: {name: (key, value)}
PROCESS: dict[tuple[str, Hashable], Any] = {}   # process(): (name, key) -> value


def _memos(owner: Any) -> dict[str, Any] | None:
    memos = getattr(owner, MEMO_ATTR, None)
    if memos is None:
        memos = {}
        try:
            setattr(owner, MEMO_ATTR, memos)
        except (AttributeError, TypeError):
            return None
    return memos


def _same_tables(a: tuple[tuple[str, Any], ...], b: tuple[tuple[str, Any], ...]) -> bool:
    return len(a) == len(b) and all(ka == kb and ta is tb for (ka, ta), (kb, tb) in zip(a, b))


def on_ctx(ctx: Any, name: str, build: Callable[[], T]) -> T:
    tables = tuple(getattr(ctx, "tables", {}).items())
    memos = _memos(ctx)
    if memos is None:
        return build()
    held = memos.get(name)
    if held is None or not _same_tables(held[0], tables):
        held = (tables, build())
        memos[name] = held
    return copy.deepcopy(held[1])


def on_object(owner: Any, name: str, build: Callable[[], T], deps: tuple[Any, ...] = ()) -> T:
    memos = _memos(owner)
    if memos is None:
        return build()
    held = memos.get(name)
    if held is None or len(held[0]) != len(deps) or any(a is not b for a, b in zip(held[0], deps)):
        held = (deps, build())
        memos[name] = held
    return copy.deepcopy(held[1])


def process(name: str, key: Hashable, build: Callable[[], T]) -> T:
    if (name, key) not in PROCESS:
        PROCESS[(name, key)] = build()
    return copy.deepcopy(PROCESS[(name, key)])
