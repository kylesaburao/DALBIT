#!/usr/bin/env python3
"""Driver for studio/gates/tests/build_mock_test.luau, the offline smoke build of Build.building and Build.slice.

The luau CLI has no file IO and the kit's sources outgrow the command line, so this bundles the sources of
studio/build/*.luau, studio/build/Build/*.luau, studio/npc/ClubSpots.luau, SeatGroups.luau, Claims.luau and HostRules.luau,
the food runtime's FoodModels.luau and FoodTone.luau, the bars' BarRules.luau and BarModels.luau and studio/context/*.luau (keyed by their paths under studio/build) with the test into one chunk in a temporary folder, runs it with luau and exits with its status. Run from the repo root:
    python3 studio/gates/tests/build_mock_test.py
"""
import glob
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
BUILD = os.path.join(REPO, "studio", "build")


def long_string(text):
    """text as a Lua long bracket string whose level appears nowhere in it."""
    level = 1
    while "]" + "=" * level + "]" in text:
        level += 1
    return "[" + "=" * level + "[\n" + text + "]" + "=" * level + "]"


def duplicate_kit_names(path):
    """Kit.Detail, Kit.Light and Kit.Motion names defined more than once in Kit.luau: a later section's value
    silently overrides an earlier one. Forms: a key in the Kit.Detail = { ... } literal, Kit.<Table>.NAME = ...,
    and d.NAME = ... where `local d = Kit.Detail`."""
    defs = {}
    in_literal = False
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            if line.startswith("Kit.Detail = {"):
                in_literal = True
                continue
            if in_literal and line.startswith("}"):
                in_literal = False
            m = in_literal and re.match(r"^\t([A-Z][A-Z_0-9]*)\s*=", line)
            if m:
                key = "Detail." + m.group(1)
            else:
                m = re.match(r"^\s*Kit\.(Detail|Light|Motion)\.([A-Z][A-Za-z_0-9]*)\s*=", line)
                if m:
                    key = m.group(1) + "." + m.group(2)
                else:
                    m = re.match(r"^\s*d\.([A-Z][A-Z_0-9]*)\s*=", line)
                    if not m:
                        continue
                    key = "Detail." + m.group(1)
            defs.setdefault(key, []).append(n)
    return {k: v for k, v in defs.items() if len(v) > 1}


# ReplicatedStorage.DalbitFood's model modules the mock loads: FoodModels (the facade), the modules it composes and FoodTone
FOOD_MODELS = ("FoodModels", "FoodModelKit", "FoodMeat", "FoodDishes", "FoodDrinks", "FoodPot", "FoodDevices", "FoodSides",
               "FoodTone")


def entries(repo=REPO):
    """The single owner of the mock's source list: one Luau table entry per source, keyed by its path under
    studio/build, for build_mock_test.luau's argument table (bundle) and the drivers that reuse its mock."""
    build = os.path.join(repo, "studio", "build")
    paths = sorted(glob.glob(os.path.join(build, "*.luau")) + glob.glob(os.path.join(build, "Build", "*.luau")))
    # the dance pit's spots, checked against the built pit floor (keyed ../npc/ClubSpots.luau, not a kit module); the
    # NPCs' seat grouping, its claims and what a player hold is (HostRules), which the communal counter's grill sections
    # are built from
    for name in ("ClubSpots", "SeatGroups", "Claims", "HostRules"):
        paths.append(os.path.join(repo, "studio", "npc", name + ".luau"))
    # the tablets' facing check: the runtime's tablet model (keyed ../services/ReplicatedStorage/DalbitFood/...; FoodModels
    # and the modules it composes, FOOD_MODELS) and the context constructors, whose SkyGarden builds the jeongja's tablet
    # place (keyed ../context/...)
    for name in FOOD_MODELS:
        paths.append(os.path.join(repo, "studio", "services", "ReplicatedStorage", "DalbitFood", name + ".luau"))
    # the bars' rules and the champagne tower's model: the towers' clearance and where a drink lays at the bars' seats
    for name in ("BarRules", "BarModels"):
        paths.append(os.path.join(repo, "studio", "services", "ServerScriptService", "DalbitBars", name + ".luau"))
    paths += sorted(glob.glob(os.path.join(repo, "studio", "context", "*.luau")))
    entries = []
    for path in paths:
        key = os.path.relpath(path, build).replace(os.sep, "/")
        with open(path, encoding="utf-8") as f:
            entries.append("[ %s ] = %s," % (long_string(key), long_string(f.read())))
    return entries


def bundle(extra=None, repo=REPO):
    """The one chunk the luau CLI runs: build_mock_test.luau wrapped in a function whose arguments are the sources
    (entries) and, for a harness, EXTRA = {harness, gate} Luau sources."""
    with open(os.path.join(HERE, "build_mock_test.luau"), encoding="utf-8") as f:
        test = f.read()
    args = "{\n" + "\n".join(entries(repo)) + "\n}"
    if extra:
        args += ", { harness = %s, gate = %s }" % (long_string(extra["harness"]), long_string(extra["gate"]))
    return "return (function(...)\n" + test + "\nend)(" + args + ")\n"


def run(chunk, flags=()):
    """Run the chunk with luau (plus flags such as -O2) from a temporary folder; the exit status."""
    with tempfile.TemporaryDirectory() as tmp:
        bundle_path = os.path.join(tmp, "build_mock_bundle.luau")
        with open(bundle_path, "w", encoding="utf-8") as f:
            f.write(chunk)
        return subprocess.run(["luau", *flags, bundle_path]).returncode


def main():
    dups = duplicate_kit_names(os.path.join(BUILD, "Kit.luau"))
    for key, lines in sorted(dups.items()):
        print("FAIL duplicate Kit.%s at Kit.luau lines %s" % (key, ", ".join(map(str, lines))))
    if dups:
        return 1
    return run(bundle())


if __name__ == "__main__":
    sys.exit(main())
