#!/bin/sh
# Runs studio/npc/tests/garments.luau, which loads its own Kit in memory (its header names the command and the suite
# runner runs that, not this script). Run from the repo root.
set -e
python3 studio/gates/luau_bundle.py studio/npc/tests/garments.luau kit studio/npc/tests/kit.luau
