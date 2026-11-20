# lifts: the lifts' runtime

Builder **lifts**'s durable state (`docs/builders/README.md`). Started by director dir5 on 2026-11-17 for brief 82
(`docs/prompts/82-moving-park-lift.md`). Older lift history: `b5.md` (a record).

## Area

The lifts' runtime, `studio/lifts` (server: Lifts, Dispatch, LiftBanks, LiftCars, LiftLoop, ParkLift, ParkGeometry,
ServiceLift and the rest; client: LiftClient and its modules) and the `Kit.Lifts` values it reads. Not mine: the park
lift's hall geometry (the shaft, leaves, door heads, cab pieces and markers in gust-hall's hall build,
`tools/rs/seoul-facades/src/game/hall/lift.rs`), which is gust's under director d2; changes to it go through dir5.

## Worktrees and branches

- `~/Documents/MOONLIGHT/k-bbq-roblox-lifts-82`, branch `lifts-82`: landed; free for the next lifts work.

## Live

- Brief 82 landed on main at 3816e2ade. The 215 suites which_suites listed pass and the gate gives ALL PASS.
  - It shipped f8a40729b's content. The rider-carry commit 92560a00a was reverted: the user, "a tenth of a stud is
    nothing".
  - gust's hall change (the cab floors as markers, no cab panels or LiftCar lights) is live in MOONLIGHT.
- The park lift is a Moving bank.
  - Kit: `Kit.Lifts.Kind`, `Park.Kind`, `Park.Ride` 8, `Park.Soft` 2, and `Park.Cab`.
  - `ParkCab` builds a glass cab welded to its anchored Cab: floor, ceiling with the LiftCar light, west and south
    walls, glass car doors east and north. The 4 car leaves are separate.
  - Each client's `LiftGlide` moves only the Cab, from GlideFrom/GlideTo along the `Glide` curve, before LiftDoors.
  - The server holds the car still mid-ride (the aboard set is frozen to `car.boarded`) and sets it at GlideTo at
    RideEnd, carrying no player. No rumble in a Moving car.
- The Play in TestPlace (f8a40729b): level arrivals at 32.00 and 1.20; the rider Running; the cab's parts locked
  together (0.0000 drift). A rider bob of about 0.14 stud on a 0.43 s period, accepted by the user.

## In flight

Nothing.

## Open items

- gust's hall change (item 8, through dir5 to d2): cab floors to markers, no cablight rows or LiftCar lights. Until it
  lands the two fixed ceiling panels stay visible (non-colliding).
- `tests/parkcab.luau` embeds a 50-row extract of the hall.tower rows; it won't follow later hall table edits.
- Only a Play shows: the rider planted on the gliding floor (HumanoidStateType), the car leaves sliding with the landing
  leaves, the cab level at each stop, how far an onlooker sees riders lag.
