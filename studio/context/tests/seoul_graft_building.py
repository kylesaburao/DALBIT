#!/usr/bin/env python3
"""Driver for studio/context/tests/seoul_graft_building.luau: SeoulGraft on the real whole Building.

Bundles build_mock_test's sources with seoul_graft_roots_lib.luau, the test and this tree's sources, through
seoul_graft_roots.run_harness. Run from the repo root:
    python3 studio/context/tests/seoul_graft_building.py
Prints PASS or FAIL per check; the last line is "DONE ALL PASS", and it exits nonzero on a failure.
"""
import sys

import seoul_graft_roots as roots

TEST = "seoul_graft_building.luau"


def main():
    return roots.run_harness(TEST, [("working tree", roots.REPO)])


if __name__ == "__main__":
    sys.exit(main())
