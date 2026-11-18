#!/bin/sh
# Runs the boutique's check: the MOONLIGHT boutique's interior built on build_mock_test's mock, its checks and the joints
# gate on it (studio/context/tests/boutique.luau; the driver is the Rust crate tools/rs/luaubundle, built and run by its
# wrapper). Run from the repo root:
#     sh studio/context/tests/boutique.sh
# It writes no files under the repo (the driver's bundle is in a private temporary folder).
set -e
# The crate the wrapper builds, named so a change to it or a crate it depends on selects this suite (tools/rs/README.md
# "whichsuites").
CRATE=luaubundle
# The sources the bundle holds beyond the mock's, named in code so a change to one selects this suite (which_suites reads
# a script's paths; the driver is Rust, whose reads it doesn't walk).
HARNESS=studio/context/tests/boutique.luau
SOURCES="studio/context/Shops.luau studio/context/DistrictPlan.luau studio/gates/joints.luau
studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau studio/gates/tests/build_mock_test.luau"
test -f "$HARNESS"
tools/rs/bin/mockrun boutique
