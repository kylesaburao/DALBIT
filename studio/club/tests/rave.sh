#!/bin/sh
# Runs studio/club/tests/rave.luau with the sources it needs: Plan, Kit, ClubRig (with its rave hook), ClubRig at BASE
# (the test strips its hook lines to make the template), RaveRig, ClubRig at PREV (the hook before the bus's headDown,
# which the headDown tests run beside today's) and RaveRig's parts (RaveRigState and the rest). Run from the repo root: sh studio/club/tests/rave.sh
# The sources go in through a bundle file (the test wrapped in a function called with them as long strings), not as
# command-line arguments, which together pass macOS's argument limit. The bundle sits in a temporary club/tests/ folder
# beside copies of studio/club/client, studio/sound/client and studio/build/BuildNames.luau laid out as in studio/, so
# the test's relative requires (../client/..., ../../sound/client/..., ../../build/BuildNames) resolve as in the repo.
set -e
BASE=946df14e
PREV=b0f7a11c
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
mkdir -p "$TMP/club/tests" "$TMP/sound" "$TMP/build"
cp -R studio/club/client "$TMP/club/client"
cp -R studio/sound/client "$TMP/sound/client"
cp studio/build/BuildNames.luau "$TMP/build/BuildNames.luau"
git show $BASE:studio/build/Build/ClubRig.client.luau > "$TMP/base.luau"
git show $PREV:studio/build/Build/ClubRig.client.luau > "$TMP/prev.luau"
python3 studio/gates/kit_source.py > "$TMP/Kit.luau"
python3 - "$TMP" <<'EOF'
import os, sys
sys.path.insert(0, os.path.join("studio", "gates", "tests"))
from build_mock_test import long_string

tmp = sys.argv[1]
sources = [
    "studio/build/Plan.luau",
    os.path.join(tmp, "Kit.luau"),
    "studio/build/Build/ClubRig.client.luau",
    os.path.join(tmp, "base.luau"),
    "studio/club/client/RaveRig.client.luau",
    os.path.join(tmp, "prev.luau"),
    # RaveRig's parts, in rave.luau's RAVE_PARTS order
    "studio/club/client/RaveRigState.luau",
    "studio/club/client/RaveRigBeat.luau",
    "studio/club/client/RaveRigCones.luau",
    "studio/club/client/RaveRigLasers.luau",
    "studio/club/client/RaveRigLoop.luau",
    "studio/club/client/RaveRigHaze.luau",
    "studio/club/client/RaveRigDj.luau",
]
texts = []
for path in sources:
    with open(path, encoding="utf-8") as f:
        texts.append(long_string(f.read()))
with open(os.path.join("studio", "club", "tests", "rave.luau"), encoding="utf-8") as f:
    test = f.read()
with open(os.path.join(tmp, "club", "tests", "rave.luau"), "w", encoding="utf-8") as f:
    f.write("return (function(...)\n" + test + "\nend)(\n" + ",\n".join(texts) + "\n)\n")
EOF
luau "$TMP/club/tests/rave.luau"
