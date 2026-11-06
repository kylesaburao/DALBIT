#!/bin/sh
# Runs studio/club/tests/rave.luau with the sources it needs: Plan, Kit, ClubRig (the facade over its ClubRig* parts),
# ClubRig at BASE (the test strips its hook lines to make the template), RaveRig, ClubRig at PREV (the hook before the
# bus's headDown, which the headDown tests run beside today's), RaveRig's parts (RaveRigState and the rest), ClubRig at
# SPLIT (the last one-file ClubRig, which the split test runs beside today's) and ClubRig's parts (ClubRigNames and the
# rest). Run from the repo root: sh studio/club/tests/rave.sh
# The sources go in through a bundle file (the test wrapped in a function called with them as long strings), not as
# command-line arguments, which together pass macOS's argument limit. The bundle sits in a temporary club/tests/ folder
# beside copies of studio/club/client, studio/sound/client, studio/build/BuildNames.luau, studio/build/PlaceNames.luau
# and the shared Scope helper (studio/services/ReplicatedStorage/DalbitShared/Scope.luau) laid out as in studio/, so
# the test's relative requires (../client/..., ../../sound/client/..., ../../build/BuildNames, ../../build/PlaceNames,
# ../../services/.../Scope) resolve as in the repo.
set -e
# Explicit small calibration; no argument always runs the complete suite.
MODE=${1-}
case "$MODE" in
    ""|--imports-only) ;;
    *) echo "usage: sh studio/club/tests/rave.sh [--imports-only]" >&2; exit 2 ;;
esac
BASE=946df14e
PREV=b0f7a11c
SPLIT=d336b6bf
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
mkdir -p "$TMP/club/tests" "$TMP/sound" "$TMP/build"
cp -R studio/club/client "$TMP/club/client"
cp -R studio/sound/client "$TMP/sound/client"
cp studio/build/BuildNames.luau "$TMP/build/BuildNames.luau"
cp studio/build/PlaceNames.luau "$TMP/build/PlaceNames.luau"
mkdir -p "$TMP/services/ReplicatedStorage/DalbitShared"
cp studio/services/ReplicatedStorage/DalbitShared/Scope.luau "$TMP/services/ReplicatedStorage/DalbitShared/Scope.luau"
git show $BASE:studio/build/Build/ClubRig.client.luau > "$TMP/base.luau"
git show $PREV:studio/build/Build/ClubRig.client.luau > "$TMP/prev.luau"
git show $SPLIT:studio/build/Build/ClubRig.client.luau > "$TMP/split.luau"
python3 studio/gates/kit_source.py > "$TMP/Kit.luau"
python3 - "$TMP" "$MODE" <<'EOF'
import os, sys
sys.path.insert(0, os.path.join("studio", "gates", "tests"))
from build_mock_test import long_string

tmp = sys.argv[1]
mode = sys.argv[2]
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
    "studio/club/client/BeamCast.luau",
    "studio/club/client/LaserSystem.luau",
    "studio/club/client/LaserAims.luau",
    "studio/club/client/RaveRigLoop.luau",
    "studio/club/client/RaveRigHaze.luau",
    "studio/club/client/RaveRigDj.luau",
    "studio/club/client/RaveRigSession.luau",
    "studio/club/client/RaveRigVenue.luau",
    os.path.join(tmp, "split.luau"),
    # ClubRig's parts, in rave.luau's CLUB_PARTS order
    "studio/club/client/ClubRigNames.luau",
    "studio/club/client/ClubRigBus.luau",
    "studio/club/client/ClubRigConfig.luau",
    "studio/club/client/ClubRigFixtures.luau",
    "studio/club/client/ClubRigState.luau",
    "studio/club/client/ClubRigLevels.luau",
    "studio/club/client/ClubRigHook.luau",
    "studio/club/client/ClubRigDrops.luau",
    "studio/club/client/ClubRigLook.luau",
    "studio/club/client/ClubRigHeads.luau",
    "studio/club/client/ClubRigHaze.luau",
    "studio/club/client/ClubRigPars.luau",
    "studio/club/client/ClubRigLed.luau",
    "studio/club/client/ClubRigLasers.luau",
    "studio/club/client/ClubRigHalo.luau",
    "studio/club/client/ClubRigInlay.luau",
]
texts = []
for path in sources:
    with open(path, encoding="utf-8") as f:
        texts.append(long_string(f.read()))
if mode == "--imports-only":
    texts.append(long_string("imports-only"))
with open(os.path.join("studio", "club", "tests", "rave.luau"), encoding="utf-8") as f:
    test = f.read()
with open(os.path.join(tmp, "club", "tests", "rave.luau"), "w", encoding="utf-8") as f:
    f.write("return (function(...)\n" + test + "\nend)(\n" + ",\n".join(texts) + "\n)\n")
EOF
luau "$TMP/club/tests/rave.luau"
