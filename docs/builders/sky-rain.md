# sky-rain: the rain system

Started 2026-11-13 by dir1 (working under the main director dir-1) on brief 66 answer 21.5
(`docs/prompts/66-moonlight-move.md`, "The hall, park and walls interview"; then 21.13 to 21.15, 21.24 and 21.31).
Reports to dir1 as `main`. Builder: sky-rain, the replacement builder, took over 2026-11-13 from main 257cbcc36.

## The area

- **Owns:** the rain: the build-time sky mask (`studio/context/SkyMask*.luau`, `studio/sky/client/SkyMaskGrid.luau`,
  `SkyMaskLive.luau`, `WetGlass.luau`, `studio/build/SwapStamp.luau`), the client rain (`client/StreetRain.client.luau`,
  `RainPlan`, `RainPool`, `RainParts`, the rain part of `Weather.client`), the server's rain carriers
  (`SkyCarriers.luau`, clouds only on the client branch), `client/DryZone.luau` and `BowlRoof.luau`.
- **Does not own:** the sky ceiling or rain over SKY GATE's park (changes there go to dir-1 through dir1 first),
  `studio/sound` (edited for the mask's cover with dir1's yes), the swap code (Build5o: skygate-sky; SeoulBuild and
  SeoulGraft: b5; the Building's swap and the gates: gust-sky), the club (reads `DryZone.inside`), WeatherConfig's
  `Mist` and `Indoor` (the haze, dir1's implementer).
- **Peers:** gust-hall (aec024fe3999b7edd; its designer a9d74ebd6f8ec660b), gust-room (afcb409041d2800f6). The hall,
  park, bridges and balconies all sit under the junction roof slab at 2,092 (world Y 92): dry by the rule. Final
  balconies (J frame): x 121.10..136.82, n +-162.5..174.5, floor 2,032.6.

## The rule (the user)

- 21.5: no rain where something blocks the sky directly above; decided at build time, never by runtime raycasts; no
  hand-placed rain areas anywhere. 21.14: no haze under cover (the haze reads `SkyMaskLive.covered`).
- 21.31 ("Windward and near open sky", replacing the slant): a glass face is wet when its level outward normal points
  into the wind (`dot(normal, Kit.windToward()) < 0`) and, walking outward from 1 stud off its top centre at the mask's
  cell spacing up to `Kit.Atmosphere.Rain.Drop.reach` (100: covers J's 70 to 90 stud overhang; reach + 1 must stay
  under one tile), some cell is open at the read point's height. The walk stops at the first solid on the pane's own
  level (one horizontal build-time ray per face, sky-rain's call, so a room's inner glass or a wall before the street
  reads dry). Falling rain stays vertical.
- Glazing (D1, dir1's call under 21.15): a pane counts as glass when its Material is Glass or it wears a finish on
  `Kit.SeoulTowers.Glazing` (TowerClearGlass, TowerGuardGlass; `glazingFinishes()`), matched by Material, Color and
  Transparency (`SkyMaskPlan.glassMatch`, `isGlass`). The list is in the settings line, so a change rebuilds the mask.
- 21.24: the mask is painted top down (spec `docs/detail-notes/66/skymask-algorithm.md`, read it whole): closed-form
  shapes per 128-stud tile in 16-stud bands, rays only under meshes and unions, dirty tiles only, a 10 ms slice budget,
  Build5o jobs with cancel and a generation, staleness by swap stamps plus a deep check by tile sums.
- Size (21.31): about 1 MB; encoding first (the delta tile kind, `SkyMaskGrid.Encoding` = 2, the settings line forces a
  full build on a change), 4-stud cells only as the fallback (the user's call if only that meets it).
- Test 8's in-place allowance (21.31, spec section 9 updated): one code at a Quantum step, 0.002 at an edge, short
  rays from 60 above the raster's height; never open on one side and hit on the other.

## Branches (all under `/Users/kyle/Documents/MOONLIGHT/`)

| Worktree | Branch | Sha | What |
|---|---|---|---|
| `k-bbq-roblox-sky-rain-turn` | `sky-rain-turn` | 656aa3d74 (pushed) | **The mask's turn candidate:** mask-ta 72612acf9 and the client a0856f9d1 merged onto main, plus StreetRain's fall on `Kit.windToward`, the glazing list `Kit.SeoulTowers.Glazing` with `glazingFinishes()`, `SkyMaskPlan.glassMatch`/`isGlass`, `SkyMaskPlan.Rule` 3 and the settings line `grid … rule … encoding … glass <reach> <windX> <windZ> glazing <finish>,…` |
| `k-bbq-roblox-sky-rain-ta` | `sky-rain-mask-ta` | 72612acf9 | Folded into sky-rain-turn; keep until the turn |
| `k-bbq-roblox-sky-rain-client` | `sky-rain-client` | a0856f9d1 | Folded into sky-rain-turn; keep until the turn |
| `k-bbq-roblox-sky-rain-stamp` | `sky-rain-stamp` | b7c654e35 | SwapStamp plus the owners' stamp writes; rides turn B |
| `k-bbq-roblox-sky-rain-plan` | docs branches | | Docs landings |

sky-rain-turn holds merge commits, so it is squashed onto a fresh branch from origin/main before land.sh.
`eclipse_proofs.sh` and `rave_golden.sh` run at that land.sh, because Kit.Atmosphere changed.

On main: the skeleton (4c4ec9f71: SkyMaskGrid, SkyMaskLive, WeatherConfig.Mask), the planner (d53b5da65: RainPlan,
maxIn, base64), this file and the spec sync c7718cd8d.

## Patches and their owners

Scratchpad folder: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad/sky-rain/`.

- The stamp chain (on `sky-rain-stamp`): c6bc2deeb Build5o.swap (skygate-sky); 3129e903b + fcdc1de2b SeoulBuild.swap,
  SeoulGraft and SeoulFingerprint's skip of `SwapStamp.Attr` (b5, approved; the skip is required: a stamped district
  root makes plan refuse); b26f2528e the Building's recipe lines (gust-sky, approved); all on cc3932d5c (SwapStamp).
  Order: SwapStamp, then b5's skip, then the rest. Focused suites 23 of 23 pass. Rides turn B.
- `build5o-cancel.patch` (skygate-sky, approved after its change: progress in the job record, the superseded-build
  header line) and `stale-gate.patch` (gust-sky, approved; clears its attribute after read-back). Both ride the mask's
  turn. Both match the final mask: Build5o's cancel hunk is unchanged, and `SkyMask.stale()` and `check(job?)` keep
  their signatures, so neither needs regenerating.
- b5's notes for the next pass: SeoulFingerprint and SeoulGraft require `script.Parent.Parent.DalbitBuild.SwapStamp`
  (BuildRoot's fallback would be more robust); an attribute named `SwapStamp` in built output would be invisible to the
  fingerprints.

## TestPlace2 round 1 (2026-11-13, 45e261acf, raster with the Box fetch)

| Case | Spec | Measured |
|---|---|---|
| Full build | 5 to 15 s | 6.0 s (walk 1.8, paint 3.1, encode 0.5); 374,100 parts, 440 meshes and unions |
| After one root's swap | 1 to 4 s | 0.4 to 0.8 s |
| Deep check | 2 to 4 s | 1.8 s |
| Stale check | instant | instant |
| maxSliceMs | at most 20 | FAIL, 36 to 123 (fixed on mask-ta: phase labels, slicing, stats reading one base64 group) |
| Size | about 1 MB | 1.58 MB (Tiles 1.43, 851 of 1,295 uniform; Glass 0.11, 6,617 faces; Sums 0.04) |

Raster against rays: no open/hit disagreement; the rest is f32 rounding and long-ray misses. Points: MOONLIGHT, J's
hall, the park and under the stadium roof covered; streets and beyond GUST open; just outside J's glass covered (GUST
overhangs it 70 to 90 studs). TestPlace2 holds the raster mask in ReplicatedStorage and SwapStamp attributes on the
five roots; its checkout is at 45e261acf. Mesh rays and the fetch were not exercised (every mesh is under cover).

## TestPlace2 round 2 (2026-11-13; candidates 45b04a3d6, then aa6eedd53)

| Case | Spec | Measured |
|---|---|---|
| Full build | 5 to 15 s | 6.5 s, and 6.1 s under Rule 3 |
| Slices | | maxSliceMs 25.7 in the walk, accepted per the user (below) |
| One root's swap, Box/Walk fetch | 1 to 4 s | 0.40/0.41 s, byte-identical |
| Deep check | 2 to 4 s | 1.5 s |
| Stale check | instant | 0.22 ms |
| Size | about 1 MB | 1.06 MB, accepted by dir1 (D2): tiles 893,976 delta (plain 1,430,768), glass 111,760, sums about 58k; no 4-stud cells |
| Mesh and union over open sky | rays | 169/169 and 289/289 cells match, ring middle open |
| Height up 20 and back | | exact, tiles byte-equal |
| Test 8 | | 37 tiles, 151,552 cells, 0 outside the allowance, 0 open/hit flips |
| J's wet glass under Rule 3 | | 285 of 368 windward panes wet; 0 lee faces; 0 room-side; MOONLIGHT's 1,896 glass parts dry; glass faces 6,985 |

The slice: round 2's 25.7 ms is one engine heap event of about 16 ms in a 0.8 to 1.3 GB heap, landing inside a single
GetChildren or property read. The user, 2026-11-13: "please dont overengineer the slice time, it's fine". The measured
slice stands, with no further slice work (brief 66 21.31; spec sections 6 and 9).

The Play, by playtest agent aa7ffdb4ba2ba1ea3:

- street: 285 streaks, 35 splashes, 64 drops, 0 boxes below the mask;
- inside MOONLIGHT: 2 streaks, 0 over covered cells;
- J's windward glass: 64 drops at glassCap 64, all windward;
- the planner's designed cap warning, "dropped 277 boxes past WeatherConfig.Street.maxBoxes, the farthest first", on
  the dense street. Left as is, pending the user's look; no tuning by metric.

TestPlace2 ends at aa6eedd53 with the Rule 3 mask swapped in, swap stamps on the five roots (the district's moved by
the probe), no DalbitSkyMask backups, and nothing saved. In Play, rain is cued with SkySync's `RainCue` "On" (the
server clears a hand-set RainStart).

## Decisions this round (dir1, recorded in brief 66 21.31)

- D1: the glazing list (`Kit.SeoulTowers.Glazing`, "The rule");
- D2: 1.06 MB accepted;
- the slice: the user's word (round 2).

## Next steps

1. The mask's turn, after turn B is live. It carries the first-stamp writer step (stamp each root
   `SkyMask.unstamped()` lists, only after turn B's chain and b5's skip are live, never before), sky-rain-turn
   squashed, and the cancel and stale-gate patches. It may ride with gust-room's walls.
2. Later, unordered:
   - split SkyMask.luau's ray casters into their own module before the next addition (it is 934 lines);
   - `Kit.Atmosphere.Rain.Drop.run`, `Streak.out` and `Streak.depth` have no reader (for the next pass);
   - b5's two SwapStamp notes (under "Patches and their owners"; kept as they are);
   - the club's move off `DryZone.inside` to BowlRoof, then the DryZone delete with the folder check.
