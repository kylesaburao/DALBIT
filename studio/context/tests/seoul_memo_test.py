#!/usr/bin/env python3
"""Offline test of studio/context/seoul_memo.py: on_ctx builds once while the ctx's tables stay the same and again
once a table is added or replaced, on_object once per owner, deps and key, process once per key across callers, each
handing out a copy a caller may edit, and a ctx that takes no attributes building every time.
Run from the repo root: python3 studio/context/tests/seoul_memo_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_memo  # noqa: E402

failures: list[str] = []
NAME, OTHER = "value", "other"
SITE, STADIUM = "Site", "Stadium"   # stand-in section keys


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


class Ctx:
    def __init__(self) -> None:
        self.tables: dict[str, dict[str, int]] = {}


class Counter:
    def __init__(self) -> None:
        self.calls = 0

    def __call__(self) -> dict[str, list[int]]:
        self.calls += 1
        return {NAME: [self.calls]}


def test_on_ctx() -> None:
    ctx, build = Ctx(), Counter()
    first = seoul_memo.on_ctx(ctx, NAME, build)
    first[NAME].append(99)
    again = seoul_memo.on_ctx(ctx, NAME, build)
    check(build.calls == 1 and again == {NAME: [1]}, "on_ctx: built once, and a caller's edit never reaches the memo")
    ctx.tables[SITE] = {}
    check(seoul_memo.on_ctx(ctx, NAME, build) == {NAME: [2]}, "on_ctx: rebuilt once a section adds its table")
    check(seoul_memo.on_ctx(ctx, NAME, build) == {NAME: [2]} and build.calls == 2, "on_ctx: held again after that")
    ctx.tables[SITE] = {}
    check(seoul_memo.on_ctx(ctx, NAME, build) == {NAME: [3]}, "on_ctx: rebuilt once a table is replaced")
    other = Counter()
    check(seoul_memo.on_ctx(ctx, OTHER, other) == {NAME: [1]} and build.calls == 3, "on_ctx: one memo per name")
    bare = Counter()
    for _ in range(2):
        seoul_memo.on_ctx(object(), NAME, bare)
    check(bare.calls == 2, "on_ctx: a ctx that takes no attributes builds every time")


def test_on_object() -> None:
    owner, build, deps = Ctx(), Counter(), (Ctx(),)
    seoul_memo.on_object(owner, NAME, build, deps)
    check(seoul_memo.on_object(owner, NAME, build, deps) == {NAME: [1]} and build.calls == 1,
          "on_object: built once per owner and deps")
    check(seoul_memo.on_object(owner, NAME, build, (Ctx(),)) == {NAME: [2]}, "on_object: rebuilt for other deps")
    check(seoul_memo.on_object(Ctx(), NAME, build, deps) == {NAME: [3]}, "on_object: one memo per owner")
    keyed, build = Ctx(), Counter()
    seoul_memo.on_object(keyed, NAME, build, key=[(1.0, 2.0)])
    seoul_memo.on_object(keyed, NAME, build, key=[(1.0, 2.0)])
    check(build.calls == 1, "on_object: an equal key (a fresh list) is the same memo")
    seoul_memo.on_object(keyed, NAME, build, key=[(1.0, -0.0)])
    seoul_memo.on_object(keyed, NAME, build, key=[(1.0, 0.0)])
    seoul_memo.on_object(keyed, NAME, build, key=[(1, 0.0)])
    check(build.calls == 4, "on_object: a key differing in a signed zero or a number's type builds again")


def test_process() -> None:
    build = Counter()
    key = (STADIUM, 1)
    got = seoul_memo.process(NAME, key, build)
    got[NAME].append(99)
    check(seoul_memo.process(NAME, key, build) == {NAME: [1]} and build.calls == 1,
          "process: built once per key, handed out as copies")
    check(seoul_memo.process(NAME, (STADIUM, 2), build) == {NAME: [2]}, "process: one value per key")
    seoul_memo.PROCESS.clear()


def main() -> None:
    test_on_ctx()
    test_on_object()
    test_process()
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
