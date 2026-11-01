#!/usr/bin/env python3
"""Offline check that no function name of Eat's world is installed twice: Eat.core's world is one table that EatWorld
builds and EatHeldModel, EatDrinkWorld, EatFoodWorld, EatHandWorld and Eat.connect add to, so a name two of them define
is silently replaced by the later one. Their install functions need Roblox (game, Instances), so this reads their
sources for `function world.<name>(` and `world.<name> =` instead of running them. Run from the repo root:
    python3 studio/services/ServerScriptService/DalbitFood/tests/world_names.py
Exits nonzero, listing each name and where it is defined, when a name is defined in more than one place.
"""
import collections
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.dirname(HERE)
# the modules that put functions on Eat's world, in the order Eat.connect runs them
INSTALLERS = ("EatWorld", "EatHeldModel", "EatDrinkWorld", "EatFoodWorld", "EatHandWorld", "Eat")
DEFINITION = re.compile(r"^\s*(?:function\s+world\.([A-Za-z_]\w*)\s*\(|world\.([A-Za-z_]\w*)\s*=(?!=))")


def definitions():
    """{name: ["Module:line", ...]} for every world function the installers define."""
    out = collections.defaultdict(list)
    for module in INSTALLERS:
        with open(os.path.join(FOLDER, module + ".luau"), encoding="utf-8") as f:
            for n, line in enumerate(f, 1):
                m = DEFINITION.match(line)
                if m is not None:
                    out[m.group(1) or m.group(2)].append(f"{module}:{n}")
    return out


def main():
    defs = definitions()
    twice = {name: where for name, where in sorted(defs.items()) if len(where) > 1}
    for name, where in twice.items():
        print(f"FAIL world.{name} is installed more than once: {', '.join(where)}")
    if not defs:
        print("FAIL no world definitions found: the installers' sources moved")
        return 1
    if twice:
        return 1
    print(f"{len(defs)} world names, each installed once: ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
