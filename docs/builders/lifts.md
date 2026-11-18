# lifts: the lifts' runtime

Builder **lifts**'s durable state (`docs/builders/README.md`). Started by director dir5 on 2026-11-17 for brief 82
(`docs/prompts/82-moving-park-lift.md`). Older lift history: `b5.md` (a record).

## Area

The lifts' runtime, `studio/lifts` (server: Lifts, Dispatch, LiftBanks, LiftCars, LiftLoop, ParkLift, ParkGeometry,
ServiceLift and the rest; client: LiftClient and its modules) and the `Kit.Lifts` values it reads. Not mine: the park
lift's hall geometry (the shaft, leaves, door heads, cab pieces and markers in gust-hall's hall build,
`tools/rs/seoul-facades/src/game/hall/lift.rs`), which is gust's under director d2; changes to it go through dir5.

## Worktrees and branches

- `~/Documents/MOONLIGHT/k-bbq-roblox-lifts-82`, branch `lifts-82` (from main cbde365a4): brief 82.

## Live

Nothing of brief 82 yet. The park lift today: README section 22 "Park lift" (two fixed cabs, the stationary RideNear
ride).

## In flight

- Brief 82 step 1: the design sent to dir5 (a moving lift kind; the cab moved by each client on the shared clock;
  the server writes the car only at rest). Waiting on dir5's answers before coding.

## Open items

- The build change for gust (d2), routed through dir5, once the design is settled.
- The check Play (item 6) needs the GUST park: dir5 chooses the place.
