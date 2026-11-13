#!/usr/bin/env python3
"""Driver for studio/lifts/tests/parkrun.luau: the park lift's bank on the lifts' runtime beside Moonlight's, on
build_mock_test's mock with a mock of gust-hall's built lift. Runs through runtime.py's driver (its PROLOGUE and bundle
of the lifts' sources). Run from the repo root (a few seconds):
    python3 studio/lifts/tests/parkrun.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import runtime  # noqa: E402

if __name__ == "__main__":
    sys.exit(runtime.main("parkrun.luau"))
