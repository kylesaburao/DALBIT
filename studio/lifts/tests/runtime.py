#!/usr/bin/env python3
"""Driver for studio/lifts/tests/runtime.luau: the lifts' runtime and ServiceLift on build_mock_test's mock (the
service lift's round trip). Bundles build_mock_test.py's sources (its bundle() owns the list) with the test and the
sources of studio/lifts/Lifts.luau, LiftBuild.luau, Dispatch.luau and ServiceLift.luau, runs the chunk with luau and
exits with its status. Run from the repo root (a few seconds):
    python3 studio/lifts/tests/runtime.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))

import build_mock_test as bmt  # noqa: E402


def source(path):
    with open(os.path.join(REPO, path), encoding="utf-8") as f:
        return bmt.long_string(f.read())


def main():
    with open(os.path.join(HERE, "runtime.luau"), encoding="utf-8") as f:
        harness = f.read()
    sources = "return { Lifts = %s, LiftBuild = %s, Dispatch = %s, ServiceLift = %s }" % tuple(
        source("studio/lifts/" + name + ".luau") for name in ("Lifts", "LiftBuild", "Dispatch", "ServiceLift"))
    return bmt.run(bmt.bundle({"harness": harness, "gate": sources}), ["-O2"])


if __name__ == "__main__":
    sys.exit(main())
