#!/usr/bin/env python3
"""Driver for studio/gates/tests/circulation_build_test.luau: the module sources it takes in order outgrow the
command line (luau -a "$(cat ...)" fails with "Argument list too long" once Kit is large), so this passes them as
long strings to the test wrapped in a function, in one chunk run with luau, and exits with its status. Optional
argument: another Kit's path, whose Kit.Joint audits the parts instead (the test's argument after the module sources). Run from the repo
root:
    python3 studio/gates/tests/circulation_build_test.py [other Kit.luau]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
BUILD = os.path.join(REPO, "studio", "build")
sys.path.insert(0, HERE)
import build_mock_test as bmt  # noqa: E402

sys.path.insert(0, os.path.dirname(HERE))
import kit_source  # noqa: E402

# the test's NAMES, in its argument order; KIT is read through kit_source
KIT = "Kit.luau"
SOURCES = ["Plan.luau", KIT, "Build/Walls.luau", "Build/Surfaces.luau", "Build/Fitout.luau",
           "Build/Furniture.luau", "Build/Facade.luau", "Build/Stair.luau", "Build/Circulation.luau", "BuildNames.luau"]


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def main(extra):
    args = [bmt.long_string(kit_source.kit_chunk() if p == KIT else read(os.path.join(BUILD, p))) for p in SOURCES]
    args += [bmt.long_string(read(p)) for p in extra]
    test = read(os.path.join(HERE, "circulation_build_test.luau"))
    return bmt.run("return (function(...)\n" + test + "\nend)(" + ", ".join(args) + ")\n")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
