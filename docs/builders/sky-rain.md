# sky-rain: the rain system

Started 2026-11-13 by dir1 (working under the main director dir-1) on brief 66 answer 21.5
(`docs/prompts/66-moonlight-move.md`, "The hall, park and walls interview"; then 21.13 to 21.15, 21.24 and 21.31).
Reports to dir1 as `main`. This file is the handover state (the overlapped replacement, 2026-11-13).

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
| `k-bbq-roblox-sky-rain-ta` | `sky-rain-mask-ta` | 72612acf9 (final checks running at handover) | The mask: SkyMaskRaster, SkyMaskDriver, SkyMaskWalk, SkyMask, SkyMaskPlan, WetGlass (windward rule), SkyMaskGrid's delta kind, the Build5o kind with cancel and generation, SwapStamp, Kit.windToward and Drop.reach, the build.md and writer steps, build_mock_test's KINDS |
| same | `sky-rain-candidate` | 45e261acf (pushed) | Round 1's candidate: mask-ta at f27f17c2e merged with the client. Rebuild it from the final mask-ta for round 2 |
| `k-bbq-roblox-sky-rain-client` | `sky-rain-client` | a0856f9d1 | The one client rain on RainPlan, SkyMaskLive and WetGlass (pooled carriers, glassCap 64), Weather.client clouds only, no server rain carriers, WeatherPlace on the mask, BowlRoof, README 9, 13, 14 and 33.6. Holds for the mask turn (no mask means no rain). StreetRain.fallOf should move to Kit.windToward |
| `k-bbq-roblox-sky-rain-stamp` | `sky-rain-stamp` | b7c654e35 | SwapStamp plus the owners' stamp writes; rides turn B (dir-1 has the order) |
| `k-bbq-roblox-sky-rain-glass` | `sky-rain-glass` | 38182afe7 | Folded into mask-ta (57c068c3f, 769225458, 38182afe7 cherry-picked); remove after round 2 |
| `k-bbq-roblox-sky-rain` | `sky-rain-build` | 04bf09142 | Superseded by mask-ta; remove |
| `k-bbq-roblox-sky-rain-plan` | docs branches | | Docs landings |

On main: the skeleton (4c4ec9f71: SkyMaskGrid, SkyMaskLive, WeatherConfig.Mask), the planner (d53b5da65: RainPlan,
maxIn, base64), this file and the spec's allowance.

## Patches and their owners

Scratchpad folder: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad/sky-rain/`.

- The stamp chain (on `sky-rain-stamp`): c6bc2deeb Build5o.swap (skygate-sky); 3129e903b + fcdc1de2b SeoulBuild.swap,
  SeoulGraft and SeoulFingerprint's skip of `SwapStamp.Attr` (b5, approved; the skip is required: a stamped district
  root makes plan refuse); b26f2528e the Building's recipe lines (gust-sky, approved); all on cc3932d5c (SwapStamp).
  Order: SwapStamp, then b5's skip, then the rest. Focused suites 23 of 23 pass. Rides turn B.
- `build5o-cancel.patch` (skygate-sky, approved after its change: progress in the job record, the superseded-build
  header line) and `stale-gate.patch` (gust-sky, approved; clears its attribute after read-back). Both ride the mask's
  turn and must be regenerated if mask-ta's Build5o or SkyMask API moved since.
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

## The turn order

1. Turn B carries the stamp chain (dir-1's order).
2. The mask's first turn, after turn B is live: the first-stamp writer step (stamp each root `SkyMask.unstamped()`
   lists, only after turn B's chain and b5's skip are live, never before), the mask branch, the client branch, the
   cancel and gate patches. It may ride with gust-room's walls.

## Next steps, in order

1. Take `sky-rain-mask-ta`'s final hand-back (implementer a1fa9ebce3f66bf57: slicing, the encoding version and the
   wind and reach in the settings line, the size stats, the windward glass wiring); check its gate and suites.
2. Rebuild the candidate: rebase mask-ta and client on main, merge, move StreetRain.fallOf to Kit.windToward, push, run
   the folder check against TestPlace2's checkout (45e261acf), ask dir1 for the move.
3. Round 2 in TestPlace2 (sky-rain's): the `msizes snippet --digest` sync check (a Sonnet helper), then maxSliceMs by
   phase, the delta and plain sizes (4-stud only if still over budget), a mesh and a union over open sky (rays and the
   fetch), a height that changes and comes back, windward wet glass at J and a lee pane dry, the test-8 comparison
   under the new allowance.
4. A Play run by a new `playtest` agent: rain outside, none indoors, drops on windward glass, glassCap 64.
5. Update the spec's section 8 and "The data and the readers do not change" (wet glass and the delta kind), then ask
   dir1 for the mask turn.
6. Later: the club moves off `DryZone.inside` to BowlRoof (raise through dir1), then the DryZone delete with the folder
   check.
