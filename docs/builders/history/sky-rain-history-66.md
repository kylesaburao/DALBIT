# sky-rain history: brief 66, 2026-11-13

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

