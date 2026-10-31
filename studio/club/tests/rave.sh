#!/bin/sh
# Runs studio/club/tests/rave.luau with the sources it needs: Plan, Kit, ClubRig (with its rave hook), today's ClubRig
# (the template at BASE, before the hook) and RaveRig. Run from the repo root: sh studio/club/tests/rave.sh
set -e
BASE=14bd855
luau studio/club/tests/rave.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)" \
	"$(cat studio/build/Build/ClubRig.client.luau)" "$(git show $BASE:studio/build/Build/ClubRig.client.luau)" \
	"$(cat studio/club/client/RaveRig.client.luau)"
