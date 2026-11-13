#!/usr/bin/env python3
"""Driver for studio/lifts/tests/towerrun.luau, then studio/lifts/tests/parkrun.luau (the park lift's bank on the
lifts' runtime with a mock of gust-hall's built lift): towerrun, the lifts' runtime with two mock tower banks beside
Moonlight's, then
with the tower banks alone (no Workspace.Dalbit.Building), on build_mock_test's mock. Runs through runtime.py's driver
(its PROLOGUE and bundle of the lifts' sources). Run from the repo root (a few seconds):
    python3 studio/lifts/tests/towerrun.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import runtime  # noqa: E402

if __name__ == "__main__":
    sys.exit(runtime.main("towerrun.luau") or runtime.main("parkrun.luau"))
