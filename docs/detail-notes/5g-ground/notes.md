# 5g: ground-level polish (b1)

Brief `docs/prompts/17-ground-polish.md`; b1's survey `survey.md` (beside this file, the gap list A to H);
decisions DECISIONS "5g" 5g-1 to 5g-21; the built state README §23 (and §17 item 7, §25); the numbers
`docs/STATE.md` "5g". Branch `5g-ground` (from the survey commit 0c90221). b2's 5g notes (the ceiling art) are in
`docs/detail-notes/5g/`.

## The agents

b1 ran the phase and its agents, each in its own worktree off `5g-ground` with one common brief:

| Agent | Branch | What it built |
|---|---|---|
| STREET | `5g-street` | `StreetKit.luau` (every street piece: the bronze lamp, the seokdeung lantern on `Hall.seokdeung`, bench, bin, bollard, planter, grate, the house tree, the maple and its trough, the street life); `Context.maple` and `maple_plan.py` (the Sky Garden byte-identical); District's furniture, trees and lamps rewritten; the sidewalks' joints on PLACES' `pavingLine`; the café list (27 fronts) in the plan. Mock +12,456 |
| SHOPS | `5g-shops` | The Build modules' optional parameters (`Circulation.lobby`'s `at` and `runs`' floor, `Hall.seokdeung`, `Hall.moonField`, `Hall.hanji`'s heights, `Fitout.cove`'s `opts.light`), the Building byte-identical; the shopfronts (dark ceilings with one strip, sills, shade pockets, pulls, thresholds, six front-room kinds, the café fronts), the 48 vista faces, the pavilions, the six shops (coves, services, splashbacks and slats, mats, goods; the noodle hood matte), the G hall concourse and G's lift lobby fittings; the 5o gate defects on the buildings. Mock +8,362 |
| PLACES | `5g-places` | `WALK_CLEAR`, `walk_legs` and `check_walk_clear`; the plaza (joints and bands, the brass axis, the wordmark inlay, benches, the totem), the moon pool (the ring on the pool's centre line, the built reflection under GardenWater, stones, seokdeung, lotus), the pojangmacha market, the transit stop's recessed glow, the deck's trim, rings, posts, soffit glow and signs, the cross-beam end joints, the near towers' base course (`Context.stack`). Mock +4,649 (the base course's 2,057 in the Context) |
| GATE (Sonnet) | none | The offline district and garden gate before the work: 4 joints and 12 coplanar on the district, the garden 0 |
| INTEGRATION | `5g-ground` | Merged main and the three branches; `DETAIL_GROUND` down to the values the plan reads; the estimate and `tests/district.luau` to the mock's counts; the blade signs clear the string courses; the walkers' route points moved off the deck columns (b4's yes) and all 114 columns in the walk check; the Building and Sky Garden dumps identical to main |
| TRIAL | `trial-5g-halls` (not pushed) | `5g-ground` with b3's hall-zone and b4's car-panel-grid merged, G and 181 built and gated offline |
| CAMS | none | The cameras for the five captures (b1's scratchpad) |
| RECORD | `5g-record` | This record, DECISIONS 5g, README §23, STATE and HANDOFF |

The other builders' parts: b2's ceiling art (`5g-ceiling`) takes TestPlace2 and DALBIT first; b3's lift-hall light
and hall-zone (with `Kit.LiftHall.MoonFloors`, 5g-4) come through main; b4 owns the walkers' routes and agreed the
moved points, did the light-tight lift doors on b1's behalf, and builds the directory board (`5q-directory`) the G
fittings clear. Two of b1's agents worked on main at the director's ask: fresh-kit (`BuildRoot`, main 63411f6) and
the `joints_shell_test` fix (`stair-test`, main 55c5f7b); both are merged into `5g-ground`.

## Integration

`5g-ground` 192ae3a: main through 63411f6 and the three branches merged (no rebase, no force). The one conflict,
`Circulation.lobby`: main's body (its `Kit.LiftHall` spots, the lift hardware removed) kept with SHOPS' `at`, so G
gets the spots too. `StreetKit` and District require the kit through `BuildRoot`. Offline: `district_plan.py` 47
PASS, 0 FAIL (DistrictPlan regenerates unchanged); the district gate 0 joints, 0 coplanar (93,404 parts gated), the
garden 0 and 0; `tests/district.luau` ALL PASS; on the mock District 94,258 parts, 472 lights, the Context +2,057,
the Building and Sky Garden byte-identical.

## The place run

- Done (DECISIONS 5g-21): TestPlace3's fresh-tree build of all four roots and its locks gate; one Sonnet Play walk
  (b1's Play agent); captures in `docs/context-captures/5g-ground/`; DALBIT's apply from main 2c2773c by b1's place
  agent, 192,542 parts, locks PASS. The TREES and FIX agents' rounds and the other builders' branches folded in:
  5g-22 to 5g-24. The walkers: 5g-25 (b1's offline walk agent).
- The looks to check, by agent. SHOPS: the noodle hood at golden hour, the hanji moon under the coffers, the vista
  bands, the channel kerb, the pavilion directory lettering. STREET: the lamp head's orientation, the seokdeung
  pedestal's proportion, the A-frame board's text face, the bikes, the two-stem trees from the boulevard, the joints
  at y -146. PLACES: the mirrored ring through GardenWater, the glows dark by day, the inlay upright walking north,
  the totem legible, the tents, boards and signs facing out, the base course at the pavilions (the SW cheeks),
  people on the water, the strings over S-grand.
