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

- Brief 82 on `lifts-82`, offline-complete: the Moving bank kind (`Kit.Lifts.Kind`, `Park.Kind/Ride 8/Soft 2`), the pure
  `Glide`, the client mover `LiftGlide` (PreSimulation; GlideFrom/GlideTo on the car state), the frozen aboard set while
  a moving car rides, RideEnd carrying no player; `ParkCab` (14 parts: floor, ceiling with LiftCar light, west and south
  glass walls, glass car doors east and north with jambs and heads); both fixed cab floors retired at server start.
  Suites lifts/tests 22/22 PASS, gate ALL PASS (NEW Glide, LiftGlide, ParkCab). Next: the check Play (item 6).

## Open items

- gust's hall change (item 8, through dir5 to d2): cab floors to markers, no cablight rows or LiftCar lights. Until it
  lands the two fixed ceiling panels stay visible (non-colliding).
- `tests/parkcab.luau` embeds a 50-row extract of the hall.tower rows; it won't follow later hall table edits.
- Only a Play shows: the rider planted on the gliding floor (HumanoidStateType), the car leaves sliding with the landing
  leaves, the cab level at each stop, how far an onlooker sees riders lag.
