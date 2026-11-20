#!/usr/bin/env python3
"""Driver for studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.luau, the offline build of every food model
(FoodModels and the modules it composes) on build_mock_test.luau's Roblox mock.

It reuses the mock (build_mock_test.luau up to its build, as moon_test.py does), appends the test, bundles
build_mock_test.py's sources (its entries, FOOD_MODELS among them) and EXTRA's into one chunk in a temporary folder, runs it with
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

from build_mock_test import entries, long_string  # noqa: E402

# the recipes' and the laying's sources beside the mock's (keyed by their paths under studio/build, as entries' are): what
# a delivered item lays (FoodRules.layPieces) for every menu item (MenuData), built by its recipe (FoodRecipes on
# TableDetail, TableItems and Grill, with the Grill* modules Grill requires, Spots and Hand, which TableItems requires, and
# FoodActRules, which FoodRecipes requires);
# the setting's recipes (SettingRecipes on SettingModels) and Eat's recipe names (EatNames), which every recipe the hand
# lays or reads must be one of; and what the hand takes off each laid dish (HandRules.lift, ToolRules.laysAs, with
# ToolNames and Interact, which ToolRules requires) and the entry a portion is carried as (EatHandWorld.laidAttrs); and
# where the tablet's screen draws on its Screen part (TabletLayout); the meshes' runtime switch the recipes dress through
# (FoodMeshModels, with the generated FoodMeshes, FoodMeshKeys, FoodMeshNames, FoodMeshRules and Stew, and the session
# cache ProfileMeshCache with SayOnce)
EXTRA = [("services", "ReplicatedStorage", "DalbitFood", name + ".luau")
         for name in ("MenuData", "FoodRecipes", "TableItems", "TableDetail", "Grill", "GrillPiece", "GrillCuts",
                      "GrillFlare", "GrillGrate", "GrillChef", "Spots", "Hand", "FoodActRules", "SettingRecipes",
                      "SettingModels", "HandRules", "ToolRules", "ToolNames", "Interact", "TabletLayout",
                      "FoodMeshModels", "FoodMeshes", "FoodMeshKeys", "FoodMeshNames", "FoodMeshRules", "Stew")] + [
    ("services", "ServerScriptService", "DalbitFood", name + ".luau")
    for name in ("FoodRules", "EatNames", "EatHandWorld")] + [
    ("services", "ReplicatedStorage", "DalbitProfile", "ProfileMeshCache.luau"),
    ("services", "ReplicatedStorage", "DalbitShared", "SayOnce.luau")]


def extra(repo=REPO):
    out = []
    for parts in EXTRA:
        path = os.path.join(repo, "studio", *parts)
        key = "../" + "/".join(parts)
        with open(path, encoding="utf-8") as f:
            out.append("[ %s ] = %s," % (long_string(key), long_string(f.read())))
    return out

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
            f.write(chunk(entries(REPO) + extra(REPO)))
        return subprocess.run(["luau", bundle]).returncode


if __name__ == "__main__":
    sys.exit(main())
