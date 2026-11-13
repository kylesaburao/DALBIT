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
- **Worktree:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-sky-rain`, branch `sky-rain-plan` (docs).
- **Live:** nothing of this area changed yet.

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

## The plan (brief 66 answer 21.5; sent to dir1 2026-11-13, awaiting answers)

Planning only: nothing below is authorized to build until dir1 answers. Handoff workflow: unconfirmed (assessed
applicable: six ordered steps a to f, each fit for a fresh helper); the question goes to dir1.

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

## Open items

- Q1 (the user): seen from MOONLIGHT, rain is now only beyond J's glass (the far ring), and MOONLIGHT's own glass gets
  no drops. Recommended: yes, as the rule gives. Option, cost unknown: drops on every glass face open to the rain (J's
  outer glass and the towers'), found by the same build step. A height field alone can't give them, so they stay out
  of the core plan unless the user asks.
- Q2 (the user): the rays are vertical, as the user worded it, so a balcony with anything overhead stays dry.
  Recommended: vertical. gust-hall sends the balconies' footprints and what stands above them once they are designed.
- Q3 (dir1 and dir-1): the mask decides the stadium and SKY GATE's park by their geometry. If the stadium roof has an
  opening, rain falls through it (answer 129 said dry under the roof). Rain over SKY GATE's park needs dir-1's word.
  Recommended: follow the geometry.
- Q4 (dir1): may sky-rain add the `skymask` kind to `Build5o.luau`, its rows to `Snapshot.luau` and the stale-mask
  check to the gates (gust-sky's), and the step to `docs/ops/build.md`'s swap recipe and the moonlight-writer role?
  It runs in every turn that swaps built output, in the test places too; its time is unmeasured until step b.
