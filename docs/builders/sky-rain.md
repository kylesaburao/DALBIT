# sky-rain: the rain system

Started 2026-11-13 by dir1 (working under the main director dir-1) on brief 66 answer 21.5
(`docs/prompts/66-moonlight-move.md`, "The hall, park and walls interview"; then 21.13 to 21.15, 21.24 and 21.31).
Reports to dir1 as `main`. Builder: sky-rain, the replacement builder, took over 2026-11-13 from main 257cbcc36.
The turn records, branch table, patch notes and decisions of brief 66 are in `history/sky-rain-history-66.md`.

## The area

- **Owns:** the rain: the build-time sky mask (`studio/context/SkyMask*.luau`, `studio/sky/client/SkyMaskGrid.luau`,
  `SkyMaskLive.luau`, `WetGlass.luau`, `studio/build/SwapStamp.luau`), the client rain (`client/StreetRain.client.luau`,
  `RainPlan`, `RainPool`, `RainParts`, the rain part of `Weather.client`), the server's rain carriers
  (`SkyCarriers.luau`, clouds only on the client branch), and `BowlRoof.luau`.
- **Does not own:** the sky ceiling or rain over SKY GATE's park (changes there go to dir-1 through dir1 first),
  `studio/sound` (edited for the mask's cover with dir1's yes), the swap code (Build5o: skygate-sky; SeoulBuild and
  SeoulGraft: b5; the Building's swap and the gates: gust-sky), the club (its beam limit reads BowlRoof), WeatherConfig's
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
  shapes per 128-stud tile in 16-stud bands, rays only under meshes and unions, dirty tiles only, a 50 ms slice budget (`SkyMaskPlan.Budget` = BudgetMax),
  Build5o jobs with cancel and a generation, staleness by swap stamps plus a deep check by tile sums.
- Size (21.31): about 1 MB; encoding first (the delta tile kind, `SkyMaskGrid.Encoding` = 2, the settings line forces a
  full build on a change), 4-stud cells only as the fallback (the user's call if only that meets it).
- Test 8's in-place allowance (21.31, spec section 9 updated): one code at a Quantum step, 0.002 at an edge, short
  rays from 60 above the raster's height; never open on one side and hit on the other.

## State

- **The mask is live in MOONLIGHT** (brief 66 21.5, 21.15, 21.24, 21.31, 21.43): fingerprint c4eca51b, 1,295 tiles
  (829 uniform), 7,439 glass faces, 0 capped cells, 1,128,435 bytes in 14 modules, `SkyMask.stale()` false. The
  writer stamped Building, GroundHall and DalbitDistrict.
- **On main:**
  - the mask and the one client rain (c332f0da7, squashed from sky-rain-turn 2de573bc6), carrying `Kit.windToward`,
    `Kit.SeoulTowers.Glazing` (TowerClearGlass, TowerGuardGlass), Rule 3, the club's beam limit reading BowlRoof, and
    DryZone.luau deleted;
  - the stale gate `studio/gates/skymask.luau` (7f87fef87);
  - the slice budget 50 ms (`SkyMaskPlan.Budget` = BudgetMax; the user, 21.43; 808acb530's change);
  - the mask's snapshot rows in `studio/snapshots/skymask.sums` (9df0049ff), which the build steps name, so each turn
    that rebuilds the mask updates them.
- **Checks:** the rain Play in MOONLIGHT passed all 6 checks: street rain; none inside MOONLIGHT or at J level; 61
  wet faces, all windward; the haze eases indoors; no BowlRoof warning; a clean error gate. The J-level spot at
  (1645, 9, -373) is the open ring band past the eave line, by design. The read-only sweep of the hall and park floor
  read 28,521 of 28,521 samples covered.
- **The turn recipe:** every MOONLIGHT turn that swaps built output rebuilds the mask last (`docs/ops/build.md`
  "Rebuild the sky mask last").

## Branches and worktrees (kept only until the director clears them)

- Landed (ancestors of main): `sky-rain-budget`, `sky-rain-docs`, `sky-rain-docs2`, `sky-rain-docs3`,
  `sky-rain-docs4`, `sky-rain-mask`, `sky-rain-mask-turn`, `sky-rain-plan`, `sky-rain-rainplan-sq`, `sky-rain-spec`,
  and this close-out's `sky-rain-close`.
- Superseded (content on main by squash or rewrite): `sky-rain-build`, `sky-rain-candidate`, `sky-rain-client`,
  `sky-rain-glass`, `sky-rain-mask-ta`, `sky-rain-rainplan`, `sky-rain-stamp`, `sky-rain-turn`.
- Worktrees: `k-bbq-roblox-sky-rain-budget` (landed), `-client` (superseded), `-mturn` (landed), `-plan` (landed,
  branch sky-rain-docs3), `-stamp` (superseded), `-ta` (superseded), `-turn` (superseded).

## Next pass, open items

- Split SkyMask.luau's ray casters into their own module before the next addition.
- `Kit.Atmosphere.Rain.Drop.run`, `Streak.out` and `Streak.depth` have no reader.
- b5's two SwapStamp notes: the `script.Parent.Parent.DalbitBuild.SwapStamp` require in SeoulFingerprint and
  SeoulGraft, and an attribute named SwapStamp being invisible to fingerprints.
- The Ambience start-up line is a designed wait; a one-line grace is noted for the sound owner.
- The maxBoxes cap warning on dense streets is designed; the user judges the look.

- Next pass (dir5, 2026-11-18): the sky mask build's fetch step walks all Seoul parts in one slice (267 and 242 ms per slice at load ~57 after brief 79; brief 66 item 21.43). Slice the fetch. Players never see this, since it is an Edit-time build; the slice limit is now a reported reading, not a swap blocker (d2).
