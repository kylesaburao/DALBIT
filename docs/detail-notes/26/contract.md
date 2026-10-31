# Brief 26: the slices' contract (builder3)

Brief: `docs/prompts/26-lift-car-numbers.md` (items 1 to 6). Two slices, each on its own branch off
`26-builder3`, merged back by builder3:

- **Slice A, dispatch** (branch `26-dispatch`): `studio/lifts/Dispatch.luau`, `studio/lifts/Lifts.luau`,
  `studio/lifts/ServiceLift.luau` (internals only), `studio/lifts/tests/run.luau`, `lifts.luau`, `service.luau`,
  and the server half of `runtime.luau`.
- **Slice B, displays** (branch `26-display`): `studio/build/Kit.luau` (display and arrow values),
  `studio/lifts/LiftBuild.luau`, `studio/lifts/client/LiftClient.client.luau`, `LiftGui.luau`,
  `studio/lifts/tests/hud.luau`, `liftbuild.luau`/`.py`, and the client half of `runtime.luau`.

Neither slice edits the other's files. A change to this contract goes through builder3.

## Already in Kit (this commit)

- `Kit.Lifts.Numbers[carName]`: "1" to "6" for Lift1 to Lift6, "S" for ServiceLift (`Kit.Lifts.Service.Number`).
- `Kit.Lifts.Ways = { [1] = "Up", [-1] = "Down" }`, `Kit.Lifts.HallsName = "Halls"`,
  `Kit.Lifts.CallLedTag = "LiftCallLed"`.

## Dispatch (A)

- Hall calls have a direction: `Dispatch.hall(d, floor, dir, now)`, dir 1 or -1 (a floor's panel offers only its
  ways: no up on the top floor, no down on the bottom; any other is an error).
- `Dispatch.lamp(d, floor, dir) -> string?`: the assigned car's id, `""` while lit and unassigned, nil when not lit.
  `Dispatch.lit(d, floor, dir?)`: whether that way (or either, with no dir) is lit.
- Locked assignment: once a call has a car it keeps it. A second call in the same direction joins it. Only the
  assigned car serves it, when its doors begin to open at that floor (`HallServed { floor, dir }`); another car of
  the bank opening there does not. A car of the bank already open, opening or closing at the floor (not reserved, not
  kept) takes the call at once (assigned and served in the same input). With every car reserved, the call stays
  unassigned (`""`) until one is free.
- The rider keep does not begin while the car has an assigned hall call (the rider rides on, as with a floor still
  called), so a kept car never holds a locked call.

## Lifts (A)

- Publishes `ReplicatedStorage.DalbitLifts.Halls` (Configuration): attribute `<bank>_<floor>_<Ways[dir]>` = the
  assigned car's name, `""` unassigned, absent when not lit. Each car state Configuration gets `Number`
  (Kit.Lifts.Numbers).
- Wires one ProximityPrompt per way from `LiftBuild`'s panel (below); each calls `Dispatch.hall` with its way. The
  buttons light per way: `LiftBuild.light(button, lit)` (B owns it; Lifts' own `light` is replaced by it).
- `Lifts.assignedCar(floor, dir) -> string?`: the number of the car assigned to the NPC parties' own call at floor in
  dir (`Lifts.depart` routes every party departing one floor and direction to the same bank's call), nil while no
  party's call is waiting or it has no car yet. For a passenger car the number is its door's index in
  `Lifts.doors(plan)`. Never "S": tickets ride the passenger banks only.
- `Lifts.depart` waits for its assigned car (not any car of the bank open at the floor). Its dir: toward `to` when given,
  else down (the street), or up on the lowest floor.
- ServiceLift's external contract with builder2 is unchanged. Inside, `load` calls in the direction from `from` to
  `to`; `unload` and `call` call in the way toward the car (either way when it stands at the floor).

## LiftBuild (B)

- `callPanel` returns `{ part, buttons = { [way] = button }, prompts = { [way] = ProximityPrompt }, led = BasePart }`.
  `part` and `led` carry `LiftBank` and `LiftFloor`; `led` is tagged `CallLedTag`. Each prompt's ObjectText or
  ActionText names its way. The LED window sits above the buttons on the faceplate.
- `LiftBuild.light(button, lit)`: a call or car panel button lit or at rest (ring finish, marks). Marks that are GUI
  (the arrow triangles) dim by colour, not transparency.
- Every display (landing and car), the HUD, the call LED and the call buttons draw the arrow with LiftGui's one
  triangle. No new Building parts: everything here is built by LiftBuild at server start.
