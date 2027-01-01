# Brief 93 efficiency review

**Verdict.** The assembled residence passes the offline fit and lock assertions. The largest identifiable rendering risk is the number and reach of lights with shadows. The strongest repeatable geometry opportunity is a small family of floor shapes. No runtime slowdown or speedup was measured. All changes below are recommendations for the director, with no edits to the game.

## Scope and evidence

I reviewed main `f0a5fe470` and reran the assembly and census at the installed revision `3f35bfe7e` after checking `git diff f0a5fe470..3f35bfe7e -- studio/`. The two production changes affected wardrobe light clearance and pool finishes. I read the brief through item 56, the design notes and the relevant text and callouts extracted directly from all 6 study, 10 furnishing and 5 wall sheets. My checklist was to preserve the continuous ring, four open axes and pier trim, grained floors, detailed fittings, raised levels, solid roofs and light seals, privacy, room and master scenes, independent task and step lights, moving parts, player seats, local effects and mirror sightlines. Items 28–32, 36, 43, 45, 47, 51–54 and Q19, Q25, Q68–75 limit the trade-offs. The lift is separate.

I independently rebuilt `Residence.build(stage)` with the real source list in `studio/build/tests/residence93.luau:2–35,166` via `python3 -B`, `luau_bundle.bundle_text` and `luau -O2` over stdin. I resolved the two shared symlinks to the actual source and inlined the three dependent modules for relative requires in memory. The complete assembly, nine garment lights over 24 bays, 168 cuffs and hems, art and retention checks, 337 rigid strokes, 371 occupied seat envelopes, 16 piers, 54 doorway approaches, 4 m ring and 6 m galleries passed. A separate traversal found 29,813 locked, zero unanchored and zero lock vs Structural mismatches. I grouped actual descendants by owner, class, flags, geometry, circuit and links, tracked clone origins separately through the fixture, and used the ground schedule to distinguish split cuts of one board from neighboring boards.

Offline totals include 90,057 descendants. BaseParts comprise 43,466 Parts, 24,063 UnionOperations, 18,283 WedgeParts and 371 Seats. There are 1,380 partially transparent and 416 fully transparent parts. Results include the hall, the fitted rooms and receiving trim. They exclude backups, game scripts, live prompts and ephemeral effects.

**Cross-check against the installation.** The writer reported a Residence snapshot of `86,798 / 468372688`, 86,183 anchored parts, 29,813 locks, 371 seats and 615 lights enabled with positive brightness. The row count equals parts plus lights. I compared the writer’s Edit census to the independent assembly. All seven counts in each of 17 owner groups matched, as did all 13 light rows by owner and type, including count, shadow count and brightness sum, minimum and maximum. The writer confirmed Hull collision and Precise rendering for all 24,063 unions. I did not inspect Studio or reproduce the live checksum. The reported `Stats.PrimitivesCount` of 680,332 included journaled originals. A direct count of the three active roots in `docs/ops/rules.md:346–352` would be needed to state the exact headroom under the approximate 750,000-part limit.

Finishes is split into floors, ceilings and general fixtures using the offline tree. Those rows sum to the writer’s 29,201 parts. Every group has the same count for CanCollide and CanTouch. The shadow-casting unions are a subset of all shadow-casting parts.

| Constructor group | Parts | Unions | CastShadow | Unions casting | Collide / touch | Query | Lights | Light shadows |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Floors | 21,997 | 0 | 0 | 0 | 0 | 21,997 | 0 | 0 |
| Ceilings | 4,854 | 0 | 4,854 | 0 | 5 | 4,854 | 0 | 0 |
| General fixtures | 2,350 | 544 | 2,350 | 544 | 0 | 2,350 | 327 | 327 |
| East | 19,449 | 13,007 | 17,260 | 12,613 | 2,453 | 19,446 | 72 | 56 |
| Art | 7,719 | 224 | 1,406 | 36 | 72 | 7,719 | 16 | 8 |
| South | 7,353 | 2,784 | 6,894 | 2,662 | 437 | 7,221 | 45 | 34 |
| Suites | 7,305 | 3,878 | 6,304 | 3,358 | 1,042 | 7,284 | 67 | 34 |
| Wellness | 4,481 | 1,503 | 4,160 | 1,342 | 460 | 4,478 | 41 | 7 |
| Architecture | 4,344 | 1,238 | 4,293 | 1,238 | 3,382 | 4,344 | 0 | 0 |
| Structure | 1,622 | 204 | 1,565 | 204 | 1,622 | 1,622 | 0 | 0 |
| Doors | 1,539 | 448 | 1,473 | 448 | 0 | 1,489 | 0 | 0 |
| Detail | 1,042 | 31 | 218 | 0 | 0 | 1,042 | 46 | 40 |
| Core | 454 | 0 | 454 | 0 | 78 | 454 | 0 | 0 |
| Shell | 393 | 0 | 393 | 0 | 393 | 393 | 0 | 0 |
| Steps | 368 | 0 | 334 | 0 | 368 | 368 | 0 | 0 |
| Frame | 327 | 0 | 327 | 0 | 327 | 327 | 0 | 0 |
| Receiving trim | 290 | 202 | 0 | 0 | 0 | 0 | 0 | 0 |
| Facade | 240 | 0 | 240 | 0 | 0 | 240 | 0 | 0 |
| Services | 56 | 0 | 56 | 0 | 45 | 56 | 1 | 1 |
| **Total** | **86,183** | **24,063** | **52,581** | **22,445** | **10,684** | **85,684** | **615** | **507** |

## Ranked findings

### 1. High priority for rendering risk — each loaded room can keep its shadows

`studio/build/Build/Residence93Finishes.luau:116–121,151–152,223–224` sets `light.Range = K.Light.RaftDown.Range` and `light.Angle = ANGLE`. `studio/build/Kit.luau:948–956,6677–6692` starts from `l.Shadows = true`. I counted 272 downward buttons and 55 coves, all shadowed, 25 studs (7.5 m), 155°. The other shadowed lights comprise 115 Lamp points at 8 studs, 40 retained hall surface lights at 38/50/52 studs, nine narrow wardrobe washes at 6, five Trough at 12, and 11 at 16. By type, 386/494 surfaces, 117/117 points and 4/4 spots have shadows.

All 615 have positive authored brightness and no explicit off flag. Of 537 controlled lamps, 409 start in AUTO, 121 in EVENING, seven in NIGHT. `studio/services/ReplicatedStorage/DalbitShared/Residence93Names.luau:180–207` sets NIGHT to 0.18. `Residence93Client.client.luau:32–74,179–188` sets `bulb.Brightness = base * level`. It never turns distant lights off. A camera in the cinema can therefore have the other rooms' lights enabled whenever they remain streamed. Engine culling and actual GPU work are unknown.

**Overlap estimate.** I tested every seat center against the 327 downward lamps using a cone at the middle of each lens with half-angle 77.5° and slant range 7.5 m. Median four, maximum ten at the Suite 03 WC, with 229/371 in reach of more than one circuit. A 1 m U,V grid over ±60 by ±44 at 1.5 m yielded a sampled peak of 12 near (−51,34). This ignores obstructions, attenuation and extended emitting faces. It measures potential overlap. In particular, a cinema recliner at (−23.97,−36.682) lies within nominal reach of five cinema lamps plus one each in the karaoke room, spa, gallery and sauna. Removing shadows indiscriminately risks wash through closed partitions. The existing dining view `r93-t34-Dining-S.jpg` also shows the lantern frames projecting distinct ceiling shadows.

**Direction.** Prioritize local suppression of fully distant, concealed emitters via the existing streamed client lifetime and coarse proximity check. Keep the current dimmer state and lens glow, preserve open sightlines through glass, the hall and galleries and restore state on re-entry or unload. Avoid global changes to Lighting or Kit presets. Preserve the nine wardrobe side masks (`Residence93EastCabinets.luau:293–299`), independent task lamps and six wet-step lights.

**Scale, illustrative only.** Of the 507 shadowed lamps, 454 are room-controlled. At each seat I counted these if distance to the host center was at most `Kit.Motion.Range + light.Range + host.Size.Magnitude/2` in studs, retaining the other 53 everywhere. This existing 120-stud motion radius with source margin leaves 145–247 shadow-enabled lamps, median 186. This is a sensitivity calculation before any visible-room exceptions or hysteresis. It is neither a proposed cap nor evidence the renderer processes 507 lamps. Changes must preserve the visible lighting through thresholds and the upper walk.

### 2. Medium — reuse a few exact floor and plant shapes

`studio/build/Build/Residence93FinishesPlan.luau:52–65,178–203,249–283` retains a stock and index per cut. `Residence93FinishesCut.luau:216–258` splits a center and end wedges. `Residence93Finishes.luau:94–106` calls `sheet(m, piece.part, piece.stock, 0, Floors.top, opts)` separately with one tone per index. On entry these become individual instances even where the geometry repeats.

| Candidate | Measured now | Conditional replacement | Fewer parts |
|---|---:|---:|---:|
| Dining, two handed full chevron shapes, 565 and 536 staves | 3,303 | 1,101 | 2,202 |
| Twelve pier collars, three bands of 32 sectors each | 3,456 | 1,152 | 2,304 |
| Wellness, 26 fern clumps, two finishes each | 1,638 | 52 | 1,586 |

I grouped floor pieces by field, stock and index and compared widths, depths, hands, centered offsets and relative angles in the stave frame at five decimal places. Only the identical full trapezoidal cuts are included. The room has 4,179 FrenchChevron pieces in total. The 876 remaining irregular or edge pieces stay intact. The pier groups contain 1,152 CollarEdging, 1,152 BrassString, 576 Collar and 576 Keystone pieces. Keep the existing 32-sided border, alternating stone, joint gaps, structural locks, grain and individual tones. Full sectors save **4,506** with the chevrons. Alternatively one continuous faceted edging ring and brass ring per pier plus 32 separate stone sectors would use 408 parts there and save **5,250** across floors, conditional on unchanged finish and seam appearance. The two estimates overlap.

`Residence93WellnessKit.luau:160–198` repeats seven fronds with three segments, a tube and two leaves per segment. I counted 546 cylinders and 1,092 wedges in two materials, all decorative, with no children, attributes or direct object references. Repeated finish-specific masters could retain the exact arrangement. Thin tips and separated blades can suffer during CSG, and a simpler primitive may be cheaper to render. Keep the silhouettes and both finishes.

**Direction.** Prefer reusable molds for the repeated sectors and staves first. Add the ferns only if their geometry survives. Those combinations project 80,091 parts with sectors or 79,347 with full rings, conditional on the measured construction inputs. The sector-plus-fern case adds 2,305 union instances while removing 8,397 primitives. These are instance reductions only. Do not combine whole rooms, mixed finishes, moving fittings, sensor parts, seats, mirror glass or controls.

### 3. Medium — decorative shadows and collision complexity

`studio/build/Kit.luau:5143–5156` disables touch and collision for `opts.decor` but leaves opaque CastShadow at its default. 42,442 noncolliding pieces still cast shadows, including 18,052 unions. Pure ornament includes 964 East TitleBand, 318 suite Foil, 254 South Knurl and 128 Pulse parts plus 874 ceiling fixture housings, lampholders, fins, gaskets and air returns. All 2,538 have no children, attributes, collision or direct object references. Source examples include `Residence93EastCollection.luau:53–70`, `Residence93SuitesDetails.luau:261`, `Residence93SouthDeck.luau:112–115,144–159` and `Residence93Finishes.luau:147–151,190–194`. Removing every shadow in this selection would reduce the flag count to 50,043 without reducing parts. Preserve shading wherever visible. The books in `r93-t39-UpperReading-N.jpg` have distinct depth behind glazing.

The same model has 10,684 parts with collision and touch, 4,394 of them unions. `Residence93Architecture.luau:186–211` adds `member(parent, w, names.backing, ...)` then collidable skins. I counted 630 LinenPanel and 248 union Absorber skins there. Treat the 878 as candidates for simpler wall collision only where the full exterior face, door gaps, privacy rays and support stay identical. The recessed backing alone is narrower. Never bridge a pocket or stair opening with a convex hull. Retain the five solid ceiling backings, including the sauna, and the explicit shadow seals in `Residence93Architecture.luau:50–69`.

The matching owner counts total 22,445 shadow-casting unions, 10,684 touch-enabled parts and 85,684 queryable parts. The mock treats unset CanQuery as true. Its 75,000 queryable noncolliders include all 21,997 floor pieces and the three spa pools that set CanQuery explicitly (`Residence93WellnessKit.luau:68–74`). `Residence93Sight.luau:11` and `ResidenceMediaAudio.luau:322` respect collision, while `ResidenceMediaMirror.luau:96–125` samples queryable scenery. Blanket changes can remove reflected furniture without benefiting the collision-based rays.

**Direction.** Exclude only proven nonessential ornament from shadow casting and queries, separately from collision. Keep thin roof seals, light masks and privacy surfaces as authored.

### 4. Medium — repeated prompt work in idle rooms

`studio/services/ReplicatedStorage/DalbitShared/Residence93Client.client.luau:85–95,133–137,179–182` writes `prompt.MaxActivationDistance = 0` on every far control every 0.25 s, even when already zero. The nearby path already checks for a change. At full residency the 576 buttons imply up to 2,304 distance comparisons and redundant far assignments per second per client, before scheduling variation. At the 371 seat centers the 12-stud scan found a median zero and maximum 14 nearby controls. These are sample locations, not avatar traces. `Residence93Stream.luau:95–106,162–168` also revisits every seat offer when an occupied-seat choice arrives, including choices for another player.

The server creates one prompt and attachment for each button and each of 359 tagged and 12 retained seats, or 947 pairs before occupied choices (`studio/services/ServerScriptService/Residence93.server.luau:83–151`, `Residence93Seats.luau:136–149,180–198`). Room controls drive 537 bulbs and 531 glowing parts across 48 keys, with 2,136 client attribute connections and up to 2,136 server lamp attribute assignments per central action. The daylight scan is quantized and skips unchanged output. This work is event-driven apart from the scan.

**Direction.** Reset only controls leaving reach and refresh only the affected seat choice. Preserve stream cleanup, occupant checks and fresh line of sight for nearby actions. Circuit-level replication is lower priority because the master action is infrequent.

### 5. Low — repeated Edit construction of identical planter stock

`studio/build/Build/Residence93Form.luau:12–16,148–191` specifies hull collision and precise rendering and clones cached dies. In a separate in-memory run I followed each mock Clone to its originating GeometryService result. The 24,063 installed unions trace to 2,773 outputs, with 22,913 instances sharing their source with another. The fixture recorded 2,355 unions and 1,070 subtractions including intermediates. East already makes 2,546 book volumes from 36 source outputs and 964 title bands from 33. Material and height variation make them poor first candidates for more unions.

`ResidenceFurniture.luau:109,122,153,217–239,626` calls `canopy(model, model, nil)` for each of 68 planters. The helper accepts a source, but full assembly regenerates the same two cuts and union per planter. **Direction.** Reuse a detached source within one construction lifetime. This could avoid 201 of 204 operations on a fresh build, leaving the 1,360 installed foliage parts unchanged. This does not establish unique GPU meshes, cache behavior or an in-game benefit.

## Streaming, active work and limits

- `Residence93Doors.luau:188–203` sets Atomic on 50 portals containing 79 moving leaf models. I found no other explicit streaming overrides in the assembly. The most distant part center was 241.8 studs from the apartment origin. `studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau:24` mirrors a 1,024-stud target. Room-by-room unloading cannot be assumed. Actual workspace radii, streamed subsets, transfer time, memory and engine culling remain unverified.
- `ResidenceDoorClient.client.luau:98–141` checks up to 50 portals per streamed player position per client at 0.5 s idle or 0.08 s active, with rendering only while moving. `Residence93Motion.luau:8–13,45–52` and `Residence93Rail.luau:75–125,163–219` make rigid servos temporary. Of 337 rigid pulls only eight shower-door groups had collidable members, one each. The largest drawer has 43 parts. No idle servo per cabinet. Sixteen fabric or screen groups update locally during strokes.
- `Residence93Effects.luau:44–63,195–202,235–263` gates 11 reflectance surfaces near the camera. The 78 devices include one hearth and two woks that can add up to three temporary point lights. Nine showers and 12 jets create effects on activation. `ResidenceMediaClient.client.luau:23–35` scans at 0.2 s. Active screens paint at 12 Hz. Of 18 mirrors, only one nearby visible face can mount, with at most 40 avatar parts and 48 scenery parts, updated on render. No basis to claim all 18 render simultaneously.
- I reviewed existing local views of dining, upper reading and spa. These are visual references only. This scoped review did not use Studio, Play, capture new views, modify source, rerun unrelated base-plan generators, take live snapshot rows or establish whole-place compliance. The geometry fixture does not produce Roblox CSG triangles or hulls. Independent correction verification, actual shadow quality, visible transitions, real frame cost, network savings and physical behavior remain open. No visual or runtime sign-off is implied.
