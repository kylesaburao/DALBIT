#!/usr/bin/env python3
"""Driver for studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.luau, the offline build of every food model
(FoodModels and the modules it composes) on build_mock_test.luau's Roblox mock.

It reuses the mock (build_mock_test.luau up to its build, as moon_test.py does), appends the test, bundles
build_mock_test.py's sources (its entries, FOOD_MODELS among them) into one chunk in a temporary folder, runs it with
luau and exits with its status. Run from the repo root:
    python3 studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py
"""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", ".."))
GATES = os.path.join(REPO, "studio", "gates", "tests")
sys.path.insert(0, GATES)

from build_mock_test import entries  # noqa: E402

MOCK_END = "-- ---------------------------------------------------------------- the build and its counts"


def chunk(sources):
    with open(os.path.join(GATES, "build_mock_test.luau"), encoding="utf-8") as f:
        mock = f.read()
    assert mock.count(MOCK_END) == 1, "build_mock_test.luau: the build's heading moved"
    with open(os.path.join(HERE, "foodmodels.luau"), encoding="utf-8") as f:
        test = f.read()
    return "return (function(...)\n" + mock[:mock.index(MOCK_END)] + test + "\nend)({\n" + "\n".join(sources) + "\n})\n"


def main():
    with tempfile.TemporaryDirectory() as tmp:
        bundle = os.path.join(tmp, "foodmodels_bundle.luau")
        with open(bundle, "w", encoding="utf-8") as f:
            f.write(chunk(entries(REPO)))
        return subprocess.run(["luau", bundle]).returncode


if __name__ == "__main__":
    sys.exit(main())
