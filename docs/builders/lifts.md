# lifts: the lifts' runtime

Builder **lifts**'s durable state (`docs/builders/README.md`). Started by director dir5 on 2026-11-17 for brief 82
(`docs/prompts/82-moving-park-lift.md`). Older lift history: `b5.md` (a record).

## Area

The lifts' runtime, `studio/lifts` (server: Lifts, Dispatch, LiftBanks, LiftCars, LiftLoop, ParkLift, ParkGeometry,
ServiceLift and the rest; client: LiftClient and its modules) and the `Kit.Lifts` values it reads. Not mine: the park
lift's hall geometry (the shaft, leaves, door heads, cab pieces and markers in gust-hall's hall build,
`tools/rs/seoul-facades/src/game/hall/lift.rs`), which is gust's under director d2; changes to it go through dir5.

## Worktrees and branches

- `~/Documents/MOONLIGHT/k-bbq-roblox-lifts-82`, branch `lifts-82` (pushed): brief 82, the merge of `lifts-82-motion`
  (worktree `-lifts-motion`) and `lifts-82-cab` (worktree `-lifts-cab`); remove those two once lifts-82 lands.

## Live

Nothing of brief 82 on main yet. The park lift on main: README section 22 "Park lift" (two fixed cabs, the stationary
ride).

## In flight

- Brief 82 on `lifts-82` (pushed), Play-passed in TestPlace at f8a40729b; it waits to land on dir5's ping after gust's
  hall turn (item 8), with land.sh. The branch's content is f8a40729b. The rider-carry commit 92560a00a was reverted:
  the user, "a tenth of a stud is nothing".
  - The Moving bank kind (`Kit.Lifts.Kind`, `Park.Kind`, `Park.Ride` 8, `Park.Soft` 2) and the pure `Glide` curve.
  - The car is one assembly: every static part is welded to the anchored Cab, and the 4 car leaves are separate.
  - Each client's `LiftGlide` sets only the Cab's CFrame and velocity from GlideFrom/GlideTo, first in RenderStepped
    and before LiftDoors.
  - The server holds the car still mid-ride (the aboard set is frozen to `car.boarded`) and sets it at GlideTo at
    RideEnd, carrying no player.
  - `ParkCab`: floor, ceiling with the LiftCar light, west and south glass walls, glass car doors east and north.
- Play results (TestPlace):
  - Both rides: level arrivals (32.00 and 1.20), the rider Running.
  - Outside watch: the parts stay locked to the Cab (0.0000 drift), smooth.
  - A rider bob of about 0.14 stud on a 0.43 s period, accepted by the user.

## Open items

- gust's hall change (item 8, through dir5 to d2): cab floors to markers, no cablight rows or LiftCar lights. Until it
  lands the two fixed ceiling panels stay visible (non-colliding).
- `tests/parkcab.luau` embeds a 50-row extract of the hall.tower rows; it won't follow later hall table edits.
- Only a Play shows: the rider planted on the gliding floor (HumanoidStateType), the car leaves sliding with the landing
  leaves, the cab level at each stop, how far an onlooker sees riders lag.
