#!/bin/sh
# Checks that the stadium's looks (SeoulLookData, brief 42 answers 41 and 42) never feed ECLIPSE's, the house's or the
# streets' draws: none of the modules those draws take their looks from names SeoulLookData. ECLIPSE's pools come from
# ClubLooks and EventLooks (over ClubLookData and ClubberLookData), the house's from HouseLooks (Life's parties, staff
# and bodies), the streets' from StreetLooks (the walkers, the shopkeepers and the performers). The data half (no look of
# the stadium's in those pools) is in studio/npc/tests/looks.luau. Run from the repo root:
#     sh studio/club/tests/seoulisolation.sh
# It prints one line per module and ends with the totals; it exits nonzero when a module names SeoulLookData.
STADIUM=SeoulLookData
passed=0
failed=0
for f in \
	studio/club/ClubLooks.luau \
	studio/club/EventLooks.luau \
	studio/club/ClubLookData.luau \
	studio/club/ClubberLookData.luau \
	studio/npc/HouseLooks.luau \
	studio/npc/HouseLookData.luau \
	studio/npc/LifeParties.luau \
	studio/npc/LifeStaff.luau \
	studio/npc/LifeBodies.luau \
	studio/streets/StreetLooks.luau \
	studio/streets/StreetLookData.luau \
	studio/streets/StreetPerformers.luau \
	studio/streets/Streets.server.luau; do
	if [ ! -f "$f" ]; then
		echo "FAIL  $f is missing"
		failed=$((failed + 1))
	elif grep -q "$STADIUM" "$f"; then
		echo "FAIL  $f names $STADIUM: the stadium's looks would reach its draw"
		failed=$((failed + 1))
	else
		echo "ok    $f never names $STADIUM"
		passed=$((passed + 1))
	fi
done
echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
