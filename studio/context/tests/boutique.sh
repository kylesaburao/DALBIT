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
# The files the bundle holds, named in code so a change to one selects this suite (which_suites reads a script's paths;
# the driver is Rust, whose reads it doesn't walk): the harness and its gate chunk's sources, then the mock's
# (tools/rs/luaubundle/src/mock.rs lists them: the build folder and its constructors, the NPC, food and bar modules
# the mock loads, the context constructors and the park page's stand-in).
HARNESS=studio/context/tests/boutique.luau
SOURCES="studio/context/DistrictPlan.luau studio/gates/joints.luau
studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau studio/gates/tests/build_mock_test.luau
studio/build/*.luau studio/build/Build/*.luau studio/context/*.luau studio/context/tests/skygatepark_fixture.luau
studio/npc/ClubSpots.luau studio/npc/SeatGroups.luau studio/npc/SeatBench.luau studio/npc/SeatOrder.luau
studio/npc/Claims.luau studio/npc/HostRules.luau
studio/services/ReplicatedStorage/DalbitFood/FoodModels.luau studio/services/ReplicatedStorage/DalbitFood/FoodModelKit.luau
studio/services/ReplicatedStorage/DalbitFood/FoodMeat.luau studio/services/ReplicatedStorage/DalbitFood/FoodDishes.luau
studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau studio/services/ReplicatedStorage/DalbitFood/FoodPot.luau
studio/services/ReplicatedStorage/DalbitFood/FoodDevices.luau studio/services/ReplicatedStorage/DalbitFood/FoodSides.luau
studio/services/ReplicatedStorage/DalbitFood/FoodTone.luau
studio/services/ServerScriptService/DalbitBars/BarRules.luau studio/services/ServerScriptService/DalbitBars/BarModels.luau"
test -f "$HARNESS"
for source in $SOURCES; do
	test -f "$source"
done
tools/rs/bin/mockrun boutique
