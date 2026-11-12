#!/usr/bin/env python3
"""Driver for studio/lifts/tests/liftbuild.luau: the lifts (LiftBuild) built on build_mock_test's mock, the service
car's checks and the joints gate on Workspace.DalbitLifts.

Bundles build_mock_test.py's sources (its bundle() owns the list) with the test and the sources of studio/lifts/Lifts.luau,
studio/lifts/LiftBuild.luau and the modules they require (LiftGeometry, Dispatch, LiftParts, ServiceBuild, LiftRules,
LiftTypes, LiftTowers, LiftFrame),
studio/lifts/client/LiftGui.luau and LiftNames.luau (which LiftBuild requires) and studio/gates/joints.luau,
runs the chunk with luau and exits with its status. Run from the repo root (a few seconds):
    python3 studio/lifts/tests/liftbuild.py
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
    with open(os.path.join(HERE, "liftbuild.luau"), encoding="utf-8") as f:
        harness = f.read()
    paths = {name: "studio/lifts/" + name + ".luau"
             for name in ("Lifts", "LiftGeometry", "Dispatch", "LiftBuild", "LiftParts", "ServiceBuild",
                         "LiftRules", "LiftTypes", "LiftTowers", "LiftFrame")}
    paths.update({name: "studio/lifts/client/" + name + ".luau" for name in ("LiftGui", "LiftNames")})
    paths["joints"] = "studio/gates/joints.luau"
    sources = "return { %s }" % ", ".join("%s = %s" % (name, source(path)) for name, path in paths.items())
    # -O2: the gate's geometry is heavy for the default build
    return bmt.run(bmt.bundle({"harness": harness, "gate": sources}), ["-O2"])


if __name__ == "__main__":
    sys.exit(main())
