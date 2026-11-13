# sky-rain: the rain system

Started 2026-11-13 by dir1 (working under the main director dir-1) on brief 66 answer 21.5
(`docs/prompts/66-moonlight-move.md`, "The hall, park and walls interview"). Reports to dir1 as `main`.

## The area

- **Owns:** the rain in `studio/sky`: the rain carriers in `SkyCarriers.luau` (`SkyCarriers.rain`; the cloud banks
  `SkyCarriers.clouds` stay as they are), the client rain (`client/Weather.client.luau`'s rain part,
  `client/StreetRain.client.luau`, `client/RainParts.luau`), the stadium's dry zone (`client/DryZone.luau`,
  `client/DryZoneLive.luau`) and the build-time sky mask that replaces them (planned below).
- **Does not own:** the sky ceiling or rain over SKY GATE's park (agreed through dir1 with dir-1 first; skygate-sky works
  there on brief 67), `studio/sound` (`client/WeatherPlace.luau` reads DryZoneLive), the stadium's interior zone
  (`client/BowlZone.luau` and SkyCycle read DryZoneLive's roof data), `Build5o.luau` (studio/context), the seoul crates,
  and SkyStorm, SkyValues, DayNight and DawnMist (dir1's implementer a4dbd6a0acb304411 is fixing fog after rain there,
  branch `fog-after-storm`: message it before touching them).
- **Peers:** gust-hall (aec024fe3999b7edd: J's hall, park and the open-air balconies), gust-room (afcb409041d2800f6:
  MOONLIGHT's outer walls).
- **Worktrees and branches** (all under `/Users/kyle/Documents/MOONLIGHT/`):
  - `k-bbq-roblox-sky-rain-ta`: `sky-rain-mask-ta` (the top-down mask: SkyMaskRaster, SkyMaskDriver, SkyMaskWalk,
    SkyMask, SkyMaskPlan, WetGlass, the Build5o kind with cancel and the generation, SwapStamp; held for the mask turn)
    and `sky-rain-candidate` (that plus the client rain, pushed, for TestPlace2).
  - `k-bbq-roblox-sky-rain-client`: `sky-rain-client` (the one client rain; held for the mask turn: with no mask it
    doesn't rain).
  - `k-bbq-roblox-sky-rain-stamp`: `sky-rain-stamp` (SwapStamp plus the owners' stamp writes; lands with turn B,
    routed by dir-1).
  - `k-bbq-roblox-sky-rain` (`sky-rain-build`, superseded by `sky-rain-mask-ta`) and `k-bbq-roblox-sky-rain-plan`
    (docs).
  - Patches for other owners: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad/sky-rain/`
    (`build5o-cancel.patch` for skygate-sky, `stale-gate.patch` for gust-sky; both approved, ride the mask turn).
- **Live on main (no place has a mask yet, so the client rain and haze behave as before):** the sky mask's pure grid
  `client/SkyMaskGrid.luau` (format, lookup, `maxIn`, base64) and the client reader `client/SkyMaskLive.luau`
  (`get()`, `ready`, `covered`, `height`, `maxIn`), `WeatherConfig.Mask`, the emitter planner `client/RainPlan.luau`
  (wind-frame cells, the leaning-path rule, `topBand`, `maxBoxes`) and its `WeatherConfig.Street` values; tests
  `tests/skymaskgrid.luau` and `tests/rainplan.luau`. The haze implementer's no-haze-indoors (21.14) reads
  `live.covered`.

## The survey (2026-11-13, from the module headers and README sections 9 and 13)

- **Junction rain:** `SkyCarriers.rain(Kit, Plan)` makes three carrier kinds round the Building, placed from Plan in the
  building frame: Drop (drops on the outside of the main floor's glass, `Plan.GLASS_IN`, and the tinted runs,
  `Plan.TINTED_GLASS`), Streak (strips round the plate's edge at `Plan.Z_DECK_TOP`) and Portal (the portal's open ends).
  The server `Sky` publishes them on SkySync; `Weather.client` turns each into a RainParts emitter box in the camera.
- **Street rain:** `StreetRain.client`, a camera-centred drop box and a splash box at SkySync's WeatherWorld Ground, while
  the camera is below the cloud deck (`Outdoors.street`), times `DryZone.cover`: no rain under the stadium roof's
  polygons (SeoulShowPlan `Roof.DryZone`, emitted by the seoul generator), read once through `DryZoneLive`.
- **DryZoneLive's readers:** StreetRain (rain), `studio/sound/client/WeatherPlace.luau` (rain sound) and SkyCycle
  (`BowlZone`: the stadium's interior ambient, not rain, built from the same roof polygons).
- **Why it fails now:** the whole plate is under J's roof slab (underside 2,092) and the portal opens only into J's hall
  (gust-room); J is roofed over its whole footprint (gust-hall). All three junction kinds now fall inside J's glass.

## The plan (brief 66 answer 21.5; approved by dir1 2026-11-13, with the user's answers 21.13 to 21.15)

Approved; step 3 under way (below).

1. **Where it runs: an Edit-time Studio build step**, a new Build5o kind `skymask`, run after every swap of any kind or
   of the Building, raycasting the live Workspace. It is not an offline Rust tool, because no offline source holds the
   whole world. The Building exists only from its Luau constructors (offline only through the frozen Python mock). GUST,
   J and Seoul come from the seoul crates and the Python towers, and the district and the garden from Python generators.
   The raycast sees every roof as built, a future one included. Files: the constructor `studio/context/SkyMask.luau`
   (Roblox side: the rays, the folder) and the pure `studio/sky/client/SkyMaskGrid.luau` (tiles, refinement, encoding
   and lookup, with the ray passed in so tests drive it).
2. **What it emits: a top-surface height field.** For each world-axis cell it records the world height of the highest
   blocking surface: one ray straight down from above the world's top, so "sky directly above p" is
   `p.Y >= H(cell)`. One column holds the street, 151 and J's roof, and a height answers all three; an open/closed flag
   could not. Recommended cell: 2 studs at edges, found by a coarse 16-stud pass refined only in tiles whose samples or
   neighbours differ. A uniform tile of 64 by 64 cells stores one value. The data lives in
   `ReplicatedStorage.DalbitSkyMask`, a folder the build makes (ReplicatedStorage ignores unknown instances): ModuleScripts
   of base64 tile strings plus a header (origin, cell, tile, and the fingerprint of the roots it read). Step a measures
   the site's extent and the size; the cell is settled with dir1 if 2 studs passes about 1 MB.
   **The ray filter:** anchored BaseParts with CanQuery and Transparency below 1 block, glass included. Ignored:
   Transparency-1 volumes (zones, seats, triggers), movers (lift cars, traffic, air taxis, NPCs, players), weather
   carriers and the folders named in one constant table. Excluded folders go in the RaycastParams exclude list; a ray
   that hits a part ignored for its properties is cast again from just past the hit.
3. **The readers: one client rain, no runtime raycasts.** StreetRain becomes the rain everywhere. A dense near ring of
   streaks round the camera, with splashes at each cell's H. A sparse far ring, so rain shows beyond J's glass. Emitter
   boxes are merged runs of open cells, from above the camera down to their cells' H, with lifetimes that end at H,
   rebuilt from lookups only when the camera has moved a rebuild step of its own (a Kit value), not at every cell.
   **The fall keeps today's lean with the wind** (Kit.Atmosphere.Rain.Streak.lean), so a box goes only where every cell
   its leaning path crosses, from the box top to its landing, is open above that path's height. Otherwise a streak from
   an open cell would drift through J's glass. **No mask in the place** (the kind not yet run) means no rain, with one
   warning: the old "no zone, rain everywhere" would now rain inside MOONLIGHT. `SkyCarriers.rain` (Drop, Streak,
   Portal) retires, with the Drop runs on MOONLIGHT's glass; the clouds stay. WeatherPlace's rain sound reads the mask
   through the sound area's owner. Weather.client's overcast and the storm values are unchanged.
4. **It stays current** because the `skymask` kind is rebuilt in every MOONLIGHT turn that swaps built output (added to
   `docs/ops/build.md`'s swap recipe and the moonlight-writer turn). Its header holds the fingerprint of the Snapshot sums
   of the roots it read. An Edit-time check run with the snapshot gates FAILs when they differ (a stale mask), and the
   mask's summary rows go into the snapshot. Tiles are its elements: the expected diff lists the tiles that changed.
5. **DryZone retires in two steps.** First the rain readers switch to the mask (StreetRain, WeatherPlace), and
   `DryZone.cover`/`dry` and `WeatherConfig.Street.dryFade` go. BowlZone keeps the roof polygons: `fromPlan` and `inside`
   move into it, and the seoul data stays as it is. Then the file deletes (`client/DryZone.luau`,
   `tests/dryzone.luau`; both folders survive) go to dir1 with the folder check.
6. **Tests.** Offline (luau): the mask builder on a stub ray over a synthetic scene (a roof with a hole, an overhang, a
   balcony, stacked floors, a glass roof, an invisible volume above a roof) against a brute-force per-cell answer; an
   encode and decode round trip; the planner (no box under a roof, no box bottom below its cells' H, lifetimes ending at
   H, every leaning particle path from a box top to its landing above H in each cell it crosses, no mask giving no
   boxes); `tests/carriers.luau` loses its rain cases.
   In a test-place slot: a studio-reader samples points (MOONLIGHT, J's hall and the park are dry; outside J's glass and
   the street are open; under the stadium roof is dry), then one playtest on the main path.

Order of work: (a) SkyMaskGrid and its tests; (b) the SkyMask constructor and the Build5o kind; (c) the client rain and
the WeatherPlace switch; (d) retiring `SkyCarriers.rain` and DryZone's rain role; (e) a test-place build, a reader and a
playtest; (f) the MOONLIGHT turn dir-1 releases.

## Step 3 (2026-11-13)

- Done: (a) the mask grid and reader (main 4c4ec9f71); the planner (this landing). Measured offline: a plan is 2.5 to
  3.1 ms warm on a dense synthetic street, 320 boxes at most.
- Measured read-only in MOONLIGHT: the playable extent without the skyline is X -1863..3121, Z -2243..2146 (about
  5.5M cells at 2 studs); a ray costs 1.5 to 5.5 us; 15,323 Glass parts, about 11,000 vertical faces with open sky
  outside (98% in the district).
- In flight: (b) `studio/context/SkyMask.luau`, the Build5o `skymask` kind, the Snapshot row, `client/WetGlass.luau`
  (drops on exposed glass, 21.15), the ops/build.md and moonlight-writer steps (branch `sky-rain-build`, held for a
  turn); the stale check is a patch for gust-sky's gates, sent through dir1. Then (c) the client rain: StreetRain
  becomes the one rain on RainPlan, SkyMaskLive and WetGlass; Weather.client and the server stop the hand-placed
  carriers; WeatherPlace reads the mask; BowlZone takes the roof polygons. Then (e) a test-place build that times the
  mask step and measures its size (over about 1 MB: bring dir1 the cell choice with numbers), and (f) the turn.
- Decisions: the mask's origin sits on a world multiple of Cell * Tile; the planner's grid is in the wind frame and
  merges runs crosswind; a cell's floor covers its first path step (a kerb ends the rain at its height, never removes
  it); the cap drops far streaks, then splashes, then near streaks. SkyMask never uses Build5o's rootNames() (the
  hazard dir1 passed to dir-1).
- The balconies (gust-hall's designer, J frame x 118.96..138.96, n +-166.1..176.1, deck 2,032) are under the junction
  slab at 2,092: dry by the rule.

## The top-down mask (brief 66 21.24, 2026-11-13)

- The user switched the build to painting top down (spec `docs/detail-notes/66/skymask-algorithm.md`): closed-form
  shapes per 128-stud tile in 16-stud bands, rays only under meshes and unions, dirty tiles only, a 10 ms slice budget,
  Build5o jobs with cancel and a generation, staleness by swap stamps (instant) plus a deep check by tile sums.
- Order: turn B's stamp chain (SwapStamp in Build5o.swap, SeoulBuild.swap, SeoulGraft, the Building's recipe, and b5's
  SeoulFingerprint skip of SwapStamp.Attr) lands first; then the mask's first turn: the first-stamp writer step (stamp
  every listed root with none), the mask build, the client rain, the cancel and gate patches.
- Offline estimates (to be measured in TestPlace2): full build 15 to 22 s, after one swap 1 to 4 s (derived), deep
  check 7 to 9 s, stale check instant; partHash 1.85 us a part against the spec's 0.5.
- Open after TestPlace2: GetPartBoundsInBox in Edit; the corner wedge apex and ball radius conventions (the shape
  fixture); Include-list rays hitting children of a mesh; glassCap 64; the Sky Garden graft stamps
  DalbitContext.SkyGarden, not the root (the deep check catches it).
- Next pass (b5's notes, not now): SeoulFingerprint and SeoulGraft require `script.Parent.Parent.DalbitBuild.SwapStamp`
  at load (BuildRoot's ServerStorage fallback would be more robust); an attribute named `SwapStamp` anywhere in built
  output would be invisible to the fingerprints (a name check could guard it).
- Later: the club reads `DryZone.inside` (RigStadiumSetup, StadiumLaserStops, BeamLimit); its move to BowlRoof comes
  first, then the DryZone delete, through dir1 with the folder check.

## TestPlace2, round 1 (2026-11-13, candidate 45e261acf)

- Measured: full build 6.0 s (spec 5 to 15), after one root's swap 0.4 to 0.8 s (1 to 4), deep check 1.8 s (2 to 4),
  stale check instant; size 1.58 MB (Tiles 1.43, 851 of 1,295 tiles uniform; Glass 0.11, 6,617 faces; Sums 0.04).
- Failed: maxSliceMs 36 to 123 against a 20 ms limit (a fix is with an implementer, with per-phase labels).
- Raster against rays: no open/hit disagreement; differences are f32 rounding at code steps and edges and long-ray
  misses (the raster sides with short rays and the closed form). Spec section 9's in-place allowance updated (21.31).
- J's glass sits 70 to 90 studs under GUST's overhang, so a vertical rule makes it dry: the user chose "Slant with the
  wind" for wet glass (21.31); falling rain stays vertical.
- Size order (21.31): a delta tile encoding first, then 4-stud cells as the fallback; measured in round 2.
- Left in TestPlace2: the raster mask in ReplicatedStorage and SwapStamp attributes on the five roots.
- Round 2 to do: maxSliceMs, the encoding sizes and the 4-stud size, a mesh and a union over open sky (rays and the
  Walk fetch), a height that changes and comes back, slanted wet glass at J, and the Play run (a new playtest agent:
  rain outside, none indoors, glassCap 64).

## Open items

- None for the user. Q1 to Q4 are answered (brief 66 21.13 to 21.15; dir1's calls): wet glass yes; vertical rays;
  geometry decides the stadium and SKY GATE's park (changes there go to dir-1 first); the Build5o kind, Snapshot rows,
  ops/build.md and the writer step are mine at a turn, the gate's stale check is gust-sky's.
