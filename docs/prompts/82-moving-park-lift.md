# Brief 82: the glass park lift really moves

## The user's request

2026-11-13 (ROADMAP "Moving lifts where the lift is exposed"): lifts come in two kinds, teleporting (the enclosed
towers' lifts, as now) and moving. An exposed glass lift, such as the park lift on GUST's sky floor, really travels its
shaft with the rider aboard, "because a teleport there is jarring and obvious".

2026-11-17: "Begin work on the moving exposed elevator that I mentioned a while back. The glass elevator in gust
skypark should actually move rather than be a direct teleport."

## Today's build

README section 22 "Park lift" and `docs/detail-notes/66/hall-park-lift.md`: bank ParkCar (car 7), stops ParkMain (151,
cab floor 2,032.0, door east) and ParkCourt (the park court, cab floor 2,001.2, door north), about 31 studs apart.
gust-hall's hall build makes a fixed glass cab at each stop; `DalbitLifts.ParkLift` builds an invisible Cab and moves
the car and its riders by PivotTo between the cabs after RideNear (4 s), the house's stationary ride.

## Owner

Builder **lifts** (dir5), area `studio/lifts` (Lifts, ParkLift, Dispatch, LiftClient). The park lift's hall geometry is
gust's (director d2): the cab change below goes to gust through the directors.

## Items

1. **One cab that travels.** The park lift has one glass cab that rides the shaft between the two stops with everyone
   aboard (players; the bank takes no NPC tickets). The two fixed cabs become the one moving cab; the stop it has left
   shows its closed landing doors and the empty shaft. The cab has a door on each face a stop opens on (east at 151,
   north at the park).
2. **Ride time:** the user, "About 8 seconds" (Rec) for the full travel between the two stops.
3. **Ride feel:** the user, "Smooth glide" (Rec): a soft start and stop, no rumble or jolt; the glass and the moving
   view do the work. The hum and chime stay.
4. **The kind is a lift property** (director): a bank is teleporting (as now) or moving; only the park lift is moving in
   this brief. No other lift changes.
5. **Riders stay put and see it move** (director): riders stand in the cab through the whole travel (no falling
   through, no sliding, no camera snap), other players see the cab move, and the doors, displays, HUD and call panels
   behave as today's park lift (the arrow glides while riding; LOADING only if the far stop isn't streamed in).
6. **Check:** one Play where the park is built: ride up and down once each as a rider and watch one ride from outside.
   PASS when the rider stays standing in the cab, the cab arrives level with each stop's floor, and the console is clean.

Never change HttpEnabled; never load code over HTTP.

## Round 2 (2026-11-17, from lifts' design)

7. **The cab's walls:** the user chose "Own glass walls" (Rec): the moving cab is a clear-glass cab with its own glass
   walls on its two blind faces (west, south) and glass car doors on the east and north faces, riding inside the glass
   shaft, so a rider can't catch on the shaft's rings or door head. It differs from the accepted hall table (where the
   shaft glass was the cab's walls) by the user's word.
8. **The hall build** (director): the two fixed cab floor plates become invisible, non-colliding markers (same names and
   places); the two fixed ceiling panels and their two LiftCar lights are no longer built (gust's hall emitters, through
   director d2). The runtime builds the moving cab in the car model in the table's look (TowerSteel floor, TowerHanji
   ceiling with the LiftCar light) and works against today's build until gust's change lands.
9. **The hall turn's release** (2026-11-17, asked by dir5): "Release it": gust's small MOONLIGHT context turn
   (gust-park-lift-cab e1dae4f35; Towers.Gust detail.21.0.0 only: the two cab ceiling panels and their LiftCar lights
   removed, the two cab floors made invisible markers; possibly the four lounge armchair Seats of b8675bb62), after
   quality's check Play and gust's tuning Play; lifts' runtime lands right after; the user saves both together.
