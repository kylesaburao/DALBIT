#!/bin/sh
# Runs the rave tests (rave.luau's header names the set and its parts) with the sources they need: Plan, Kit, ClubRig
# (the facade over its ClubRig* parts), ClubRig at BASE (the tests strip its hook lines to make the template), RaveRig,
# ClubRig at PREV (the hook before the bus's headDown, which the headDown tests run beside today's), RaveRig's parts
# (RaveRigState and the rest), ClubRig at SPLIT (the last one-file ClubRig, which rave_bus's split test runs beside today's) and
# ClubRig's parts (ClubRigNames and the rest). From the repo root, with the parts to run (each a test file in
# studio/club/tests, without .luau), or none for every part in PARTS, one after another:
#     sh studio/club/tests/rave.sh [<part> ...]
# or, as an explicit small calibration of the published numerics' loading (one test of rave_room, not the suite):
#     sh studio/club/tests/rave.sh --imports-only
# Each part also has its own suite command (rave_pure.sh for rave.luau, rave_<part>.sh for the rest), which runs it
# through here, so run_suites runs the parts side by side; this script names no suite command of its own. With
# several parts it runs them all and exits with an error naming the parts that failed.
# The sources go in through a bundle file per part (the test wrapped in a function called with them as long strings),
# not as command-line arguments, which together pass macOS's argument limit. The bundles sit in a temporary club/tests/
# folder beside the parts' shared modules (RaveSuite, RaveRoblox, RaveMock) and copies of studio/club/client,
# studio/sound/client, studio/build/BuildNames.luau, studio/build/PlaceNames.luau, studio/build/BuildingFrame.luau and the
# shared Scope helper (studio/services/ReplicatedStorage/DalbitShared/Scope.luau) laid out as in studio/, so the tests'
# relative requires (./RaveSuite, ../client/..., ../../sound/client/..., ../../build/BuildNames, ../../build/PlaceNames,
# ../../build/BuildingFrame, ../../services/.../Scope) resolve as in the repo. luau runs them with native code generation
# (LUAU_FLAGS).
set -e
BASE=946df14e
PREV=b0f7a11c
SPLIT=d336b6bf
PARTS="rave rave_hook rave_bus rave_room"
SHARED="RaveSuite RaveRoblox RaveMock"
LUAU_FLAGS="-O2 --codegen"
MODE=""
if [ "${1-}" = "--imports-only" ]; then
	MODE=$1
	PARTS="rave_room"
elif [ $# -gt 0 ]; then
	PARTS="$*"
fi
for part in $PARTS; do
	if [ ! -f "studio/club/tests/$part.luau" ]; then
		echo "rave.sh: no part studio/club/tests/$part.luau" >&2
		exit 2
	fi
done
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
mkdir -p "$TMP/club/tests" "$TMP/sound" "$TMP/build"
cp -R studio/club/client "$TMP/club/client"
cp -R studio/sound/client "$TMP/sound/client"
cp studio/build/BuildNames.luau "$TMP/build/BuildNames.luau"
cp studio/build/PlaceNames.luau "$TMP/build/PlaceNames.luau"
cp studio/build/BuildingFrame.luau "$TMP/build/BuildingFrame.luau"
mkdir -p "$TMP/services/ReplicatedStorage/DalbitShared"
cp studio/services/ReplicatedStorage/DalbitShared/Scope.luau "$TMP/services/ReplicatedStorage/DalbitShared/Scope.luau"
cp studio/services/ReplicatedStorage/DalbitShared/ProximityGate.luau "$TMP/services/ReplicatedStorage/DalbitShared/ProximityGate.luau"
for module in $SHARED; do
	cp "studio/club/tests/$module.luau" "$TMP/club/tests/$module.luau"
done
git show $BASE:studio/build/Build/ClubRig.client.luau > "$TMP/base.luau"
git show $PREV:studio/build/Build/ClubRig.client.luau > "$TMP/prev.luau"
git show $SPLIT:studio/build/Build/ClubRig.client.luau > "$TMP/split.luau"
python3 studio/gates/kit_source.py > "$TMP/Kit.luau"
python3 - "$TMP" "$MODE" $PARTS <<'EOF'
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
    # RaveRig's parts, in RaveSuite's RAVE_PARTS order
    "studio/club/client/RaveRigState.luau",
    "studio/club/client/RaveRigBeat.luau",
    "studio/club/client/RaveRigCones.luau",
    "studio/club/client/BeamCast.luau",
    "studio/club/client/LaserSystem.luau",
    "studio/club/client/LaserAims.luau",
    "studio/club/client/RaveRigLoop.luau",
    "studio/club/client/RaveRigHaze.luau",
    "studio/club/client/DjLight.luau",
    "studio/club/client/RaveRigDj.luau",
    "studio/club/client/RigSight.luau",
    "studio/club/client/RigSession.luau",
    "studio/club/client/RigClub.luau",
    "studio/club/client/RaveRigVenue.luau",
    "studio/club/client/ClubAir.luau",
    "studio/club/client/PlayerOnAir.luau",
    os.path.join(tmp, "split.luau"),
    # ClubRig's parts, in RaveSuite's CLUB_PARTS order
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
for part in sys.argv[3:]:
    with open(os.path.join("studio", "club", "tests", part + ".luau"), encoding="utf-8") as f:
        test = f.read()
    with open(os.path.join(tmp, "club", "tests", part + ".luau"), "w", encoding="utf-8") as f:
        f.write("return (function(...)\n" + test + "\nend)(\n" + ",\n".join(texts) + "\n)\n")
EOF
FAILED=""
for part in $PARTS; do
	luau $LUAU_FLAGS "$TMP/club/tests/$part.luau" || FAILED="$FAILED $part"
done
if [ -n "$FAILED" ]; then
	echo "rave.sh: failed:$FAILED" >&2
	exit 1
fi
