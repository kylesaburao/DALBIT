#!/usr/bin/env python3
"""Driver for studio/gates/tests/joints_mock_test.luau, the offline joints and coplanar gate on the whole Building.

Bundles the same sources as build_mock_test.py (its bundle() owns the source list) with the test and studio/gates/joints.luau,
runs the chunk with luau and exits with its status. Run from the repo root (a few seconds):
    python3 studio/gates/tests/joints_mock_test.py
"""
import os
import sys

import build_mock_test as bmt

GATE = os.path.join(bmt.REPO, "studio", "gates", "joints.luau")


def main():
    with open(os.path.join(bmt.HERE, "joints_mock_test.luau"), encoding="utf-8") as f:
        harness = f.read()
    with open(GATE, encoding="utf-8") as f:
        gate = f.read()
    # -O2: the gate's geometry is heavy for the default build
    return bmt.run(bmt.bundle({"harness": harness, "gate": gate}), ["-O2"])


if __name__ == "__main__":
    sys.exit(main())
