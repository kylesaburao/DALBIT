#!/usr/bin/env python3
"""Driver for studio/context/tests/seat_facing.luau (brief 52 item 2): every outside seat built from code faces away
from its backrest, and a cafe chair toward its table, on build_mock_test's mock with the real Kit and every
studio/context module (StreetKit's bench and cafe at several facings, District, SkyGarden and SeoulSite). Bundles
build_mock_test.py's sources (its bundle() owns the list) with the test and the context sources (mock_snapshot.py's
context_args), runs the chunk with luau and exits with its status. Run from the repo root:
    python3 studio/context/tests/seat_facing_test.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
import build_mock_test as bmt  # noqa: E402
from mock_snapshot import LUAU_FLAGS, context_args  # noqa: E402


def main():
    with open(os.path.join(HERE, "seat_facing.luau"), encoding="utf-8") as f:
        harness = f.read()
    return bmt.run(bmt.bundle({"harness": harness, "gate": context_args(REPO)}), LUAU_FLAGS)


if __name__ == "__main__":
    sys.exit(main())
