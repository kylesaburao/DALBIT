# Brief 75: walking out of a sky car

## The user's request (2026-11-16, relayed by the director)

"when jumping out of a seat in a flying car it's often hard to get out because the player body collides with the
interior therefore the player gets stuck and has to constantly jump/shimmy it's way out of the car"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: the sky cars (brief 68's fleet, brief
69's player car; `docs/builders/sky-car.md`, `DalbitSkyCar`), builder sky-car. It rides with sky-car's current
collision group work (item 73's "Ignore people": the hull ignores characters, the cabin floor riders stand on stays
solid).

## What exists

- The pilot's EXIT (brief 69 items 18, 44, 53; `SkyCarPilotBoard.exit`) places the pilot on the exit spot nearest
  them when the car is low, else TOO HIGH. Fleet riders leaving at a pad are placed on the pad's exit spots
  (`SkyCarRiders`, `SkyCarPads.exitPoints`).
- A passenger's own jump out of a seat stands them up in the cabin, where their body catches on the seats, the
  interior and the door frame.

## The user's answer (2026-11-16)

1. **How getting out works:** "Walk out freely" (against the rec of placing every leaver outside). Jumping from any sky
   car seat (pilot or passenger, the player car or a fleet car) stands the player up where they are, and for about 2 s
   (a Kit value) their body passes through the cabin's seats, interior and walls, so they walk out of the door
   themselves. The cabin floor stays solid, so nobody falls through. Up high, the seats stay locked as now (brief 69
   item 18): the jump does nothing there.

## Build items

2. One collision group for the cabin's interior (the seats, benches, fittings, walls and door frames: every collidable
   part but the floor riders stand on), set up with item 73's hull group, and a group for a leaving character's parts
   that does not collide with it. A character moves into the leaving group when it leaves a sky car seat by a jump and
   back to its normal group after the window. If it is still overlapping the interior when the window ends, it stays
   in the leaving group until it is clear, never snapping back inside a solid part. The pilot's EXIT and the pad's
   placing keep working as now.
3. The group names and the window are Kit values; the group setup has one owner (with item 73's).
4. Offline tests for the window and the clear check; then a Play check in the player car and a fleet car, from every
   seat including the pilot's: jump, walk out of the door with no catching, the floor holding throughout, and other
   characters' collisions with the car unchanged.

## Round 2 (2026-11-16, sky-car's question through the director)

5. **The lower shell and people:** "Accept it" (Rec). For brief 69 item 73 ("Ignore people") the car's underside stops
   colliding with characters, and the lower shell is one part that is both the belly and the cabin's lower outer walls.
   So a person outside passes through a car's lower sides and tub (player and fleet cars); the dome, doors, seats and
   floor still stop people. No split of the shell and no MOONLIGHT turn for it.
