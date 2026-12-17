#!/bin/sh
# The Production guard: the Kit values the frozen Python Seoul Production generator reads as text, read through the kit
# crate and compared with the snapshot the committed Production pages were generated from (the test's doc comment, in
# the crate named by CRATE, is the contract). A changed value fails naming its path, old and new value. Run from the
# repo root:
#     sh studio/context/tests/production_kit_inputs.sh
# The test program comes from the prebuilt cache (tools/rs/bin/prebuilt; tools/rs/README.md "prebuilt"): a hit runs the
# program any checkout built from the same inputs, with no cargo call; a miss builds it with `cargo test --no-run` under
# machine-pool slots (tools/rs/bin/mhold slots build) in this checkout's own cargo target, the in-tree tools/rs/target
# or CARGO_TARGET_DIR when set (mhold refuses the machine's shared build folder itself), and stores it. The program runs
# as cargo test runs it, with CARGO_MANIFEST_DIR naming the crate's folder and --quiet for -q.
# The HeadLimits test compares the committed page with the frozen generator's formulas.
# Name the Kit.luau reads here for which_suites key-level selection. ClubLife.Show supplies
# PanHalfTurns and ClubLife.Rave.Cones supplies MomentPanSpeed, MomentTiltSpeed, MomentAccel and HeadTiltPastDown.
# which_suites selects this suite for a change to the crate, to a crate it depends on, or to a source below
# (tools/rs/README.md "whichsuites").
set -e
CRATE=seoul-production
TEST=kit_inputs
# Kit's source files (kit::KIT_MODULES), named so a Kit-only change selects this suite.
KIT=studio/build/Kit.luau
PALETTE=studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau
test -f studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau
test -f studio/context/seoul_production_client.py
test -f studio/context/seoul_production.py
test -f studio/context/seoul_plan_luau.py
test -f "$KIT"
test -f "$PALETTE"
CARGO_MANIFEST_DIR="$(pwd)/tools/rs/$CRATE" tools/rs/bin/prebuilt "$CRATE-$TEST" test -q -p "$CRATE" --test "$TEST" \
	--no-run -- --quiet
