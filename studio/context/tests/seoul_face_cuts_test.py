#!/usr/bin/env python3
"""Offline test of studio/context/seoul_face_cuts.py: an exporter answers no cuts inside a placement, builds once per
ctx outside one (inside a placement of its own, so a spec it reads sees no cuts), placements nest and unwind on an
error.
Run from the repo root: python3 studio/context/tests/seoul_face_cuts_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_face_cuts as FC  # noqa: E402

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


class Ctx:
    tables: dict = {}


def test_exporter():
    ctx, calls = Ctx(), []

    def spec_cuts():
        return FC.exported(ctx, "cuts", build)   # what a spec read inside the exporter sees

    def build():
        calls.append(FC.is_placing(ctx))
        return {"Gust": [len(spec_cuts())]}

    got = FC.exported(ctx, "cuts", build)
    check(got == {"Gust": [0]}, "the exporter's spec sees no cuts inside its own placement (got %r)" % (got,))
    check(calls == [True], "the exporter builds inside a placement (calls %r)" % (calls,))
    again = FC.exported(ctx, "cuts", build)
    check(again == got and len(calls) == 1, "the exporter builds once per ctx (calls %d)" % len(calls))
    again["Gust"].append(9)
    check(FC.exported(ctx, "cuts", build) == {"Gust": [0]}, "each call gets its own copy")
    check(not FC.is_placing(ctx), "no placement is left running")


def test_nesting():
    ctx = Ctx()
    with FC.placing(ctx):
        with FC.placing(ctx):
            check(FC.exported(ctx, "x", lambda: {"a": [1]}) == {}, "an exporter inside a placement answers {}")
        check(FC.is_placing(ctx), "the outer placement still runs after the inner ends")
    check(not FC.is_placing(ctx), "both placements end")
    try:
        with FC.placing(ctx):
            raise ValueError("boom")
    except ValueError:
        pass
    check(not FC.is_placing(ctx), "a placement ends on an error")


def main():
    test_exporter()
    test_nesting()
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
