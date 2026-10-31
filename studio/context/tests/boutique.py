#!/usr/bin/env python3
"""Driver for studio/context/tests/boutique.luau: the MOONLIGHT boutique's interior (Shops.build's boutique) built on
build_mock_test's mock, its checks and the joints gate on it.
Bundles build_mock_test.py's sources (its bundle() owns the list) with the test and the sources of
studio/context/Shops.luau, studio/context/DistrictPlan.luau, studio/gates/joints.luau and DalbitProfile's
DisplayRules.luau, runs the chunk with luau and
exits with its status. Run from the repo root:
    python3 studio/context/tests/boutique.py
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
    with open(os.path.join(HERE, "boutique.luau"), encoding="utf-8") as f:
        harness = f.read()
    sources = "return { Shops = %s, DistrictPlan = %s, joints = %s, DisplayRules = %s }" % (
        source("studio/context/Shops.luau"), source("studio/context/DistrictPlan.luau"),
        source("studio/gates/joints.luau"),
        source("studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau"))
    # -O2: the gate's geometry is heavy for the default build
    return bmt.run(bmt.bundle({"harness": harness, "gate": sources}), ["-O2"])


if __name__ == "__main__":
    sys.exit(main())
