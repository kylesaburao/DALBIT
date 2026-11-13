# Brief 66: MOONLIGHT's move into GUST's sky storey (planning)

## The user's words

- 2026-11-10 (brief 60 item 18): "Long term I'm thinking of moving the MOONLIGHT bbq, club, etc into one of these new
  towers".
- 2026-11-12, on gust-sky's fit-out plan for GUST's junction storey J: "gust sky section takes moonlight move, not a new
  area that would be replaced later on by the move". Then, asked what gust-sky does now: "Plan the move now".
- Brief 64 item 12: the junction storey at 2,000 to 2,045 is "the moonlight bbq transfer point", roofed over its whole
  footprint.

- 2026-11-12, the user's idea for the move: "the internal structure is preserved but the facade is allowed to take the
  design of gust sky section (with more detail applied because the players are directly in view of it)".

## Scope

1. GUST's sky storey (J, the junction storey at 2,001, and its planted ring) is MOONLIGHT's new home. No other fit-out goes
   there: gust-sky's sky-lounge plan (brief 64 item 32) is withdrawn.
2. **This brief is planning only.** gust-sky drafts the move plan, runs it through brief 64 item 33's Sonnet judge loop
   (at most 5 rounds), and the director brings it to the user. Nothing is built or moved until the user accepts a plan.
3. **The user's direction:** MOONLIGHT's interior keeps its structure as it is (its floors, rooms, layout and fit-out);
   its outside takes GUST's sky-section design from the accepted study, at a finer level of detail than the study's,
   because players see it up close.
4. The plan answers, with one proposed answer each for anything the user decides:
   - what moves (the restaurant's two floors, ECLIPSE, the Sky Garden, the hall DJ, staff and NPC service, the lifts'
     landing, MOONLIGHT's runtime systems) and what stays;
   - how it fits J and the ring: the storey's size and clear height against the two restaurant floors, levels, the
     arrival from GUST's lifts, the ring's doorways;
   - what happens to the old site in the megatall at about 600 m;
   - every system and data set the move touches (the Plan and `plans/render_plan.py`, Kit, Build, the context, NPC paths,
     the lifts, show data and the movement-data procedure for ECLIPSE, the README sections) and who owns each;
   - the order of work and its MOONLIGHT turns.

## The user's answers on gust-sky's move plan (2026-11-12; `docs/detail-notes/66/move-plan.md` section 10)

1. **Placement:** "Turn with the storey": the building turns about 31 degrees to sit square in J, its lift lobby's
   middle on GUST's axis; everything inside moves as built.
2. **Height:** "Raise 12, fill the storey": lower floor at 2,012, main floor at 2,032.
3. **Facade:** "Yes, as described": the building's fins go; J's faces are glazed in GUST's sky-section design with
   near-view detail (about 2,400 parts, Rust towers), one new clear tower finish that is not plain glass; the
   building's own glass and the study's mid ring stay.
4. **The Sky Garden:** "Move to SKY GATE's park": its runtime moves to SKY GATE's park first, in its own brief; floor
   181 retires.
5. **Lifts and arrival:** the user: "I want the 6 lift, player spawn, and existing elevator hall moved into gust": the
   house's six lifts, the player spawn and the existing elevator hall all move into GUST (the hall and spawn to GUST's
   ground hall, the lifts as GUST's core lifts up to the building).
6. **Court:** "Garden court, later": a garden court on the slab at 2,001 in a later phase, one stair from the portal's
   north end.
7. **Ring:** "Open it": four level doorways on the chamfer faces, a walk among the planting, updraft edges on the band;
   the band's guard is the fall edge.
8. **ECLIPSE's saved show data:** "Keep it in the building's frame": the data stays relative to the building and playback
   applies the building's new frame, so no saved number changes. This departs from the standing movement-data
   procedure for this move only, by the user's word.
9. **The old site:** "Skyline tower, gap closed": the megatall stays in the skyline, its junction closed with a plain
   infill at the move; a finer tidy-up later.
10. **GUST's own sky-storey lift:** "Retire it": the house's six lifts are GUST's one way up.

**The director's calls** (2026-11-12): gust-sky owns the move's design (Fable); every implementer and build helper is
Opus (`.claude/agents/builder.md` "Fable designs, Opus builds"). The facade's near-view detail is designed by b7, who
owns the towers' detail pass, and built on Opus. gust-lobby's ground hall makes room for the house's elevator hall and
the player spawn.

**The user's answers, 2026-11-12 (later):**
11. **Start:** "Start step 1 now, offline": an Opus gust-sky starts step 1 (the building frame at today's place)
    during the usage cut, code and offline tests only; turn 1 waits for the reset and the director's release.
12. **The cars' home floor:** "Keep home at 151": the six lifts' idle cars stay homed at 151, not G (overrides the
    plan's section 8 lifts row on this point).

**The director's calls on step 1** (2026-11-12, from gust-sky's survey: 124 runtime and gate files convert between
plate and world, not about 25):
1. **Step 1** is the frame in Kit, the Build's set-on-frame last step with the stamped-attribute table and its
   turned-frame test, the Snapshot in the building's frame, the joints, pathfinding and clearances gates, and the ~24
   hand-written or axis-derived inverses. **Step 1b**, listed by owner and done before step 3's look: the forward
   plate-to-world calls (about 60 files), Kit's load-time world values and the runtime world boxes. Step 1 is not
   reported complete without the 1b list.
2. **World box stamps** (VipLo/VipHi, PitMin/PitMax, the music rooms' Room rects) are re-encoded in step 1b as a centre
   CFrame plus a size, read against the box's own CFrame; step 1's test lists them as such.
3. **Owners:** gust-sky's section 8 list is accepted (gust-sky owns the frame, Build, Snapshot, gates, house lifts,
   spawn, elevator hall, stamped attributes and the frame conversions in other areas' files; b6 the tower banks and
   tower finishes; g4 the ECLIPSE runtime and playback; gust-lobby the hall; b7 the near-view detail design). The bars'
   tray route goes with the Sky Garden's brief, whose owner is named after the reset. gust-sky edits food, bars, work,
   mix and club files for conversions only, one commit per area, telling g2 or g4 of each file.
4. **The numerics regenerate** for a club client file's hash: an Opus implementer of gust-sky runs it on gust-sky's
   branch (the movement-data procedure); numerics must come out byte-identical with only hashes and Kit reads
   changing, or it stops and reports.
13. **Turn 1 now** (the user, 2026-11-12, after item 30 went live: "GUST move, turn 1 now"): step 1's building frame
    lands and goes into MOONLIGHT before the 11pm reset; nothing else starts.
14. **Proceed** (the user, 2026-11-12, about 17:00, after turn 1 went live: "Proceed with the moonlight building swap"):
    the move's work continues now, ahead of the 11pm reset: steps 1b, 2, 3 and the offline work for step 4.

**The director's calls on answer 14** (2026-11-12):
1. **gust-sky:** step 1b, as listed by owner in `docs/builders/gust-sky.md` "Step 1b", with the BuildingFrame symlink
   replaced by a regular forwarder file; then the elevator hall, the six lifts' G landing and the spawn in GUST's
   ground hall, built for step 3's look.
2. **The Sky Garden's move (step 2)** is brief 67, owned by skygate-sky (an Opus builder; the park is its area): it
   surveys the Sky Garden's runtime on floor 181, plans its move to SKY GATE's park, and brings the questions to the
   director. The house lifts losing floor 181 and the service lift its GARDEN stop are gust-sky's.
3. **gust-lobby** (Opus) reserves the elevator hall and spawn's room in GUST's ground hall from gust-sky's plan.
4. **Step 4's offline work:** b6 for GUST's sky lobby, shell and rows out and the house G lobby; b7 (Opus) lands
   `b7-64-detail` and designs the facade's near-view detail (Fable subagent), built on Opus.
5. Rojo stays connected throughout: every landing passes the folder check from the merge base.
15. **The ground hall's walk** (the user, 2026-11-12): "Straight walk": a 12-wide walk runs straight from GUST's street
    entrance to the house lifts' doors and on to the stair down (gust-lobby's plan section 4, 5cbd2dac9).
16. **First sight on spawning** (the user, 2026-11-12): "Concierge + sign": the concierge desk faces the lift doors
    across the walk, with the 달빛 MOONLIGHT sign (20 by 4) on the wall behind it.
17. **The hall's sign metal** (the user, 2026-11-12): "GUST titanium, MOONLIGHT brass": 바람 GUST in GUST's titanium
    accent (TowerAccentMetalGust); 달빛 MOONLIGHT on the concierge wall in the house's own brass, as its brand mark.
18. **Priority** (the user, 2026-11-12, evening): "I want to prioritize getting the MOONLIGHT 15x floors into the Gust
    tower first, then the Gust lobby can follow up". Then, asked:
    - **The ground hall:** "Arrival only": turn 3 brings only the spawn, the elevator hall and the six lifts' landing
      inside GUST's otherwise empty ground hall; gust-lobby's fit-out (about 92,400 parts) follows in a later turn.
    - **The Sky Garden:** "Floors don't wait": if the floors are ready first they move, and the garden's lift stop closes
      until brief 67's move lands in its own turn.
    - **The facade:** "Full facade with it": turn 3 waits for b7's near-view facade design, the user's acceptance and b6's
      build of it.
    The critical path is therefore: gust-sky's step 1b and G arrival, b7's facade design, b6's step 4 with the facade,
    step 3's test-place look, turn 3.
19. **Step 3** (the user, 2026-11-12): asked "is it just screenshots? if so, skip. not critical", then chose "Test only,
    no screenshots": the TestPlace2 build and Play test stay, the look's captures are dropped.
20. **The J facade** (the user, 2026-11-12, on b7's design https://claude.ai/artifact/AJ4eMPEzH2QtwDqrE4R8SC,
    `docs/detail-notes/66/facade-detail.md` on b7-66-facade bb94d9417): "I like the exterior facade"; the finish "Clear"
    (TowerClearGlass: SmoothPlastic 169 196 204, transparency 0.85, reflectance 0.1, no test-place look); "Detailed, 2,476
    parts"; "Accept": the design is the spec. Then: "however the original MOONLIGHT facade should be transitioned into
    something else like its own room, rather than a building inside a building. The rest of the GUST sky floor needs an
    interior because it reads like a large storage warehouse with a building segment inside - it should be an integrated
    building".
21. **The storey's interior** (the user, 2026-11-12): "One tall interior hall, with a nice park in the remaining court
    area of the Gust sky floor. Follow up work in 2nd pass would be converting the moonlight walls into something more
    integrated to the rest of Gust". **Timing:** "Move waits for it": turn 3 ships the interior hall and the park with
    the facade. The MOONLIGHT walls' conversion is a second pass after the move.

**The director's calls on answers 20 and 21** (2026-11-12): b7 designs the interior hall and its park (a Fable design
subagent), as one design artifact for the user, then b6 builds it in seoul-facades with the facade (gust-lobby assists
on separable classes). The court (answer 6, "Garden court, later") becomes this park now. The ring's doorways (answer 7)
stay as designed.
**The hall, park and walls interview** (the user to dir1, 2026-11-13: "Interview me on the gust floor hall and moonlight
walls"; their opening thoughts: "open up the facade window in gust for the moonlight outdoor bbq corridor, to add an
indoor park around the moonlight section, and to add an elevator from floor 151 to the gust indoor park"). Owners: the
new builders gust-hall (the hall, the park, the bridges, the park lift and stair) and gust-room (MOONLIGHT's walls), under
dir1, which works under the main director dir-1 (the user: "The other director is the main director, so work with it").
- 21.1 **The corridor** (the portal, open-air on 151): "Bridge out to a balcony": the corridor runs on from each end
  across the court to a small open-air balcony cut through GUST's glass, so a player walks from the corridor into the
  open air. (Not chosen: taking out the glass in line with the ends.)
- 21.2 **The park lift**: "Glass lift at corridor end": a two-stop glass lift beside the corridor's end, 151 to the park
  on the court at 2,001, a teleport ride as the house lifts are, open to view from the hall.
- 21.3 **The park stair**: "Keep stair and lift": answer 6's stair from the corridor down to the park stays beside the lift.
- 21.4 **MOONLIGHT's walls**: "Clad in GUST's finish": the outside of MOONLIGHT's walls is dressed in GUST's hall
  materials so they read as GUST's own structure; the bronze fins go (answer 3). The director's call, from answer 23
  (stated in the question): the cladding is on the solid parts only (deck edges, spandrels, posts and frames);
  MOONLIGHT's glass stays clear and nothing opaque comes between MOONLIGHT and the outside.
- 21.5 **Rain indoors** (the user, the same message, with a capture of rain falling inside J's hall beside MOONLIGHT and
  none inside MOONLIGHT): "This is a general class of issue where rain has to be manually configured I believe which is
  a bad architectural design - the rain system should simply not permit rain if there is some block in the sky (e.g.
  raycast upwards that prevents the sky from being seen directly above). The rain system should not do runtime check
  but rather determine at build time". Today the rain carriers are placed by hand round the Building's plate and the
  portal's ends (`studio/sky/SkyCarriers.luau`), and the stadium has its own hand-made dry zone (`DryZone.luau`).
  Owner: the new builder sky-rain under dir1 (dir-1: none of its builders owns studio/sky).
- **Second round** (the user, 2026-11-13: "Interview me further on the moonlight walls and gust integration. I also want
  concrete columns in the gust skyfloor because there currently are none and therefore are no load bearing supports").
  J's only supports are the 32 roof posts 25 outside its glass (`docs/detail-notes/66/facade-detail.md`).
- 21.6 **Columns**: "Grid across the park": a regular grid of concrete columns across the court and park, clear of
  MOONLIGHT, the bridges, the park lift and the stair. gust-hall's.
- 21.7 **Column look**: "Round, plain": plain round board-formed concrete, straight up to the ceiling.
- 21.8 **MOONLIGHT's base** (the 11-stud band between the park at 2,001 and the lower floor): "Stepped seating": wide
  stone steps along the base, sittable, facing the park. gust-room's, with gust-hall for the park side.
- 21.9 **The lower floor's tinted glass**: "Keep it tinted": only the solid parts take GUST's finish (21.4).
- 21.10 **Park entry**: "Lift and stair only": no doorway from the park into MOONLIGHT; its rooms, routes and NPC paths
  stay as they are.
- 21.11 **Name sign**: "No sign": MOONLIGHT's outside carries no wordmark.
- 21.12 **The hall's ceiling**: "Beams on column lines": oak beams along the column grid with hidden light between
  them. gust-hall's.
- 21.13 **The misty dawn** (the user, 2026-11-13: "when a storm or rain ends and day time starts, there is this extreme
  haze/fog everywhere that is super hard to see through. It looks like a bug than intentional design"). It is brief
  34's misty dawn (`studio/sky/client/WeatherConfig.luau` `Mist`, after every rain night). Answer: "Light mist, no
  stacking": about a third of today's strength, and it no longer adds on top of rain staff hold past dawn. "The haze fix
  still goes to a sonnet agent".
- 21.14 **No haze indoors** (the user, the same day): "There should be no haze inside a building, in addition. It doesn't
  make sense for atmospheric haze to penetrate into an interior". Atmosphere is one global look, so the client eases the
  haze out while the camera is inside, read from 21.5's build-time cover data (no runtime raycasts).
- 21.15 **Rain on glass** (sky-rain's plan, `docs/builders/sky-rain.md`): "Yes, on exposed glass": drops streak down any
  glass whose outside faces open sky, so the view out reads as rainy (J's glass from inside the hall); sky-rain measures
  the cost and reports it before building.
- **gust-room's first-look draft** (https://claude.ai/artifact/TZoY6q1SWzLpwyCWxnZL5T, `gust-room-design` a451daa7f; the
  user asked to see it "before committing build effort"): MOONLIGHT's outside as the hall's inner wall in GUST's court-side
  finishes: a TowerConcrete stone base stepping into the park, a TowerSteel band at 2,032, a TowerOak upper band with a
  warm line under the ceiling.
- 21.16 **Direction**: "Yes, go on with it": judge rounds, then the final design for the user's yes; nothing built before.
- 21.17 **Blank panes**: "Oak panels there": lower-floor panes standing on blank inside walls become TowerOak panels (no
  parts added); every other pane stays clear glass.
- 21.18 **Steps**: "West and north-west corner": five tiers on the west face wrapping onto the north face to the corridor;
  south and east get the plain stone base.
- 21.19 **Corridor ends**: "Yes, drop and shorten": one coin telescope per end goes and the lean rail is cut back for the
  12-wide bridge opening (a frozen-Plan change, on the user's word).
  The director's call: the draft's other recommendations (TowerConcrete stone, the oak upper band, rise 2 / tread 4,
  player-only seat pads, Detailed, MOONLIGHT's glass material unchanged) stand unless the user says otherwise.
- **gust-hall's hall and park design** (https://claude.ai/artifact/CANDUs7E5Z9PX8DyqSHAxo, `gust-hall-66-design`
  5b414f6ce): J's whole volume as one hall, a column grid, a paved walk round MOONLIGHT, a park with a wading pond and
  island, lawns, wooden platforms and planting, two hung bridges to the balconies, the glass lift at the north end with
  the stair wound round it; about 3,830 parts.
- 21.20 **Direction**: "Yes, go on with it"; the page's recommended answers stand on the choices not asked.
- 21.21 **Columns** (asked whether the 48 columns on J's mullion grid may meet the accepted oak): "There are way too many
  columns. Use fewer thick columns like in MOONLIGHT". The grid is redrawn with fewer, thicker columns sized like
  MOONLIGHT's own; 21.6's "Grid across the park" and 21.7's "Round, plain" stand. The 8 in front of the tinted glass:
  "See my column answer" (settled by the redraw).
- 21.22 **Facade cut**: "Yes, cut the openings": a 14.5 by 12.4 opening per balcony in the accepted J facade (two panes and
  one sub-mullion), each bridge head widening 4.5 past the corridor's glass line.
- 21.23 **MOONLIGHT's walls, final** (https://claude.ai/artifact/TZoY6q1SWzLpwyCWxnZL5T version 2, landed docs-only at
  6060e3460; +861 net, the Building 55,964 to 56,825): "Accept, build it": the page is the spec. The seat height: "5
  tiers, 2 high".
- 21.24 **The sky mask's method** (the user: "Other short ideas for the algorithm for sky/rain detection: a plane which
  works downwards from the highest part to determine intersection points and cast shadow"; "the mention of the game
  stalling is suspect to me of an inefficient process"; "Ask a fable agent to elaborate the most efficient algorithm
  (include yielding, etc to prevent total long stall)"). The Fable design is `docs/detail-notes/66/skymask-algorithm.md`:
  top-down painting per 128-stud tile in height bands, exact closed forms for blocks, wedges, balls and cylinders, rays
  only under meshes and unions, dirty-tile rebuilds, a 10 ms clock budget per slice, swap stamps for an instant stale
  check plus a deep check. Answer: "Switch to it".
- **gust-hall's column redraw** (version 2 of the hall page, `gust-hall-66-design` 91c904954): 5 columns 16 across
  (MOONLIGHT's `Plan.COL_R` 8, `Structure.megaColumn`), all in the west court.
- 21.25 **Column count**: "5 plus 3 on the east side": 8 in all, the three in the east court at plate x 199.4 (22 more
  parts), so a support is in sight from the east side too.
- 21.26 **Column top**: "Up to roof, oak collar": each column runs to the roof slab with an oak collar near the top,
  hiding a short stretch of the accepted beams, rafters and glow strips it passes (nothing moves or is re-cut).
- 21.27 **Column dress**: "MOONLIGHT's dress": bands and brass rings like MOONLIGHT's columns (about 235 parts). The
  question stated it needs two new finishes, a palette change, and the user chose it: that is the user's yes to those two
  finishes, and to no other palette change.
- 21.28 **Joins and the balconies** (the user, 2026-11-13, on gust-hall's page renders: the floor's stone courses crossing
  and meeting the paving with overlaps and unmet ends; the bridge heads and balconies with glass guards and stub rails
  passing GUST's mullions): "Make corrections to joined floor parts which are currently not handled to connect", "and
  the balcony interfaces to the outside which are currently convoluted and look like forced additions rather than
  natural integration to the gust facade". gust-hall redesigns both: every floor join resolved (mitres, crossings and
  ends that meet), and each balcony made part of the facade's own grid and language, not an added box.
- 21.29 **The hall and park, final** (https://claude.ai/artifact/CANDUs7E5Z9PX8DyqSHAxo version 3, `gust-hall-66-design`
  34337d6a7; about 4,065 parts): "Accept, build it": the page is the spec. It holds 8 columns in MOONLIGHT's dress up to
  the roof with an oak collar, every floor join ending on a stone, border or kerb, the balconies on GUST's bay lines, and
  bridges 12 clear on `Kit.Room.GateClear`. The finishes: "Two concretes, existing brass": the two new finishes from 21.27
  are TowerBoardConcreteLight and TowerBoardConcreteDark (toned from `Kit.Palette.Concrete`), and the rings take the
  existing TowerAccentMetalSkyGate brass. The three accepted Soffit lights inside the east columns: "Remove the three".
  The director's call (v3.1, on judge round 5; the page's version 4, on main at 117cd1a73, 4,069 parts): its join
  defects are fixed as 21.28 corrections, with layout and proportions unchanged. The two east-court benches facing a
  column turn away from it, the 8 corner-stone discs sit on the paving, a 0.4 steel post takes both rails where each
  bridge meets its balcony head (4 parts), and the front guard runs through at the balcony corners.
  Version 5 (ac9dc1f03, the director's call): two rocks, plants[267] and [282], move 0.8 into their beds so their moss
  pads are placed and show (each pad otherwise lay wholly hidden under its rock); nothing else changes.
  Version 3.2 (the director's call, a join correction): the 16 floor courses ending on MOONLIGHT's kerb stop 0.02 short
  of its face, so gust-room's near-view kerb joints (0.02 proud) meet them cleanly; and the table emits stacked and butted
  pieces from rounded edges (moves at the 4th to 5th decimal) so the column bands meet exactly; no count, layout or
  proportion change.
- 21.30 **The walls' near-view detail** (gust-room-design 616aff816, note section 15; the user's rule, 2026-11-13: "the
  plan/design is the high level, the actual roblox build should have high detail"): built detailed, 1,657 parts (the
  Building about 58,558). The 316 band fixing plates on the accepted steel band: "GUST's titanium" (TowerAccentMetalGust
  through `Kit.Room.Finish.Fixing`; no new finish).
- 21.32 **The walls turn, released** (2026-11-13; gust-room-turn f22695bec: the walls as a room with the steps, the fins
  off, F6 as fef92be4c; Building 56,019 to 58,558 rows, seats 678 to 870): "Release it". F6's W-court coverage and carry
  velocity follow in gust-sky's own turn (rules.md "Building in the place": "we shouldn't be holding back the actual
  physical build on the player safety mechanism"). Order in MOONLIGHT: after g2's read-only capture Play, before turn B.
- 21.33 **The park lift's stop label** (gust-sky's runtime on DalbitLifts, 2026-11-13): the park stop shows "PARK" with
  the Korean "공원" on the lift's display and HUD; 151 shows "151". The user: "PARK / 공원".
- 21.34 **The court catch until the park lift and stair exist** (F6b live at eb6e500dc caught anyone standing on the court,
  the park benches included; the user asked, 2026-11-13): "Catch falls only": players walk the park freely and only a fall
  from above is caught; a player who walks off the W steps onto the court stays there until the lift and stair go live.
- 21.35 **MOONLIGHT turn order** (2026-11-13, after asking why the park isn't in the game yet): the user: "rain mask can
  happen last". The order is turn B, then the hall and park, then the rain mask. The mask is built from the geometry, so
  running it last means it is computed with the hall's glass in place.
- 21.36 **Spawn back on 151** (the user, 2026-11-13): "Move the player spawn back into Moonlight 151 elevator lobby, just
  like how it was before moonlight itself was moved to Gust. I don't want the player to spawn at Gust ground lobby."
  The only spawn is MOONLIGHT's 151 lift lobby; the G arrival hall keeps no spawn. Owner gust-sky.
  Its turn has no Play (the user: "Spawn move doesn't need a playtest"); the writer's gates still run.
  Released (the user, shown gust-sky-spawn 63efa389e: Building +1 SpawnLocation in the 151 lobby, GroundHall -1): "Release it".
- 21.37 **No safety lift inside GUST's sky floor** (the user, 2026-11-13, after gust-hall's TestPlace Play saw the PortalNorth
  band carry walkers on the hall's stair): "just disable the safety lift inside gust skyfloor entirely. Keep it so a player
  cannot jump off gust tower". Inside GUST's junction storey (the court, the hall, the park, round MOONLIGHT) no updraft
  catch fires: the portal bands, the court net and the steps' catches go; supersedes 21.34 there. At GUST's outer edge a
  player still cannot leave the tower. Owner gust-sky.
- 21.38 **The hall and park in TestPlace** (the user, 2026-11-13, looking at gust-hall's graft bbc274f05 with the zelkova
  and azalea fixes): "TestPlace is GOOD".
- 21.39 **The hall and park turn released** (the user, 2026-11-13, first to dir1, then confirmed to the main director,
  shown gust-hall-turn e7c9e9a7b: GUST 39,425 to 44,465 parts, the Building untouched, one azalea disc floating 0.4 with
  its fix to follow): "Release it". It lands after F6e. If F6e isn't on main by the turn's Play, the two updraft items
  ("never carried", "turned back at the outer edge") move to F6e's own check.
- 21.40 **The floating azalea** (the user, 2026-11-13, shown b6's review of gust-hall's layers-stands-on.patch: the
  stacked cap rides its bearer, so azalea 402's middle disc ends 0.42 shorter and its cap 0.42 taller than the accepted
  table; the cause, place_ranked reading round parts as boxes, needs a turn of its own): "Patch now, cause later". The
  patch ships in the hall's next pass with b6's one change; the cause fix (round parts tested as discs and balls) is
  b6's next pass, with its own turn diff, and restores the design heights.
- 21.41 **The floating shrub** (the user, 2026-11-13, shown b6's finding: garden_fit-2-3-5's understorey shrub row 19101
  shares the slab with a 3 x 3 column's foot, so place_ranked stepped its foot 0.28): "Seat plants on the floor". b6's
  next pass declares the floor tops as seats for garden_fit (place_seated, as the junction and hall do); the column stays
  inside the shrub. It changes the Towers page, so it rides a MOONLIGHT turn.
- 21.42 **The rain mask turn released** (the user, 2026-11-13, asked by dir1 with the package sky-rain-mask-turn
  2e7380d55: the mask squash 2155129ed and gust-sky's stale gate; 213 suites pass, the gate ALL PASS, ECLIPSE proofs and
  rave golden SAME): "Release it". dir-1 lands it, the writer stamps and swaps the mask built from the live Workspace,
  and a new playtest checks for rain on the street and none inside MOONLIGHT, J's hall or the GUST park. Owner: sky-rain.
- 21.43 **The sky mask's slice budget** (the user, 2026-11-13, shown the writer's stop: MOONLIGHT's first mask build,
  every count as planned, paused before the swap on `maxSliceMs 23.7 in walk` against twice the 10 ms budget peak):
  "The 10ms budget is way too small and this rule is over optimizing for one tiny detail and missing the bigger
  picture. Raise the budget to 50ms". SkyMaskPlan.Budget is 50 ms; the held build swaps in under the raised budget (its
  slice is inside twice 50 ms). Owner: sky-rain.
- 21.44 **The plant turn on the fast path** (the user, 2026-11-13, "why is this plant work taking over an hour, this is
  getting insane"; shown why: the patch grew into two tooling changes and two page regenerations, five hand-offs, the
  full Rust tests run twice, and a busy landing lock): "Fast path, released". The plant turn (21.40 + 21.41, b6's OK in)
  is released now: it lands as soon as gust-hall's towers --check passes, ahead of the sky-rain budget change, with
  land.sh's suites, gate and check.sh as the only full check (no separate check.sh before packaging); then the writer
  and a short Play. Owner: gust-hall.
- 21.31 **Rain on J's glass** (sky-rain's TestPlace2 measure: GUST's storeys overhang J's facade 70 to 90 studs, so the
  vertical rule leaves J's glass dry against 21.15): "Slant with the wind": wet glass tests a ray slanted with the
  wind's lean, so glass under an overhang facing the weather gets drops; falling rain stays vertical, decided at build
  time. Corrected the same day (the implementer: at Kit's 10 degree lean no slanted ray reaches panes under a 70 to 90
  stud overhang on a ~91-tall hall; the director's framing was wrong): "Windward and near open sky": a pane is wet when
  it faces into the wind and open sky lies within about the overhang's depth outward; the lee side stays dry; decided at
  build time. The director's calls the same day: the mask's oracle test (spec section 9) allows one code at a Quantum step and
  0.002 at an edge, with short rays from 60 above (f32 hit rounding; the build is unchanged); the size budget is met by
  encoding first, with 4-stud cells only if encoding can't reach it.
  Round 2's calls (the director, 2026-11-13): 1.06 MB is "about 1 MB" (no 4-stud cells); wet glass counts Material
  Glass or a finish on Kit's glazing list (TowerClearGlass, TowerGuardGlass). The slice time (round 2 measured 25.7 ms,
  the overrun being engine heap events): the user, "please dont overengineer the slice time, it's fine"; it stands as
  measured, with no further slice work or bar.
22. **Swap first** (the user, 2026-11-12, later): "Please just focus on the moonlight swap, and make the facade and park
    corrections later". Then, clarifying: "b7 gust facade is accepted. pause the interior hall for now". So turn 3 keeps b7's accepted J
    facade (answers 18 and 20) with gust-sky's building on the move's frame, the G arrival, b6's step 4 and the Sky Garden
    stop closed; the interior hall and park (answer 21) are paused, and the "facade corrections" (MOONLIGHT's own walls
    made into a room, answer 21's second pass) come later. The move no longer waits for the hall.
    The accepted facade spec is on main at ab0e278c6 (`docs/detail-notes/66/facade-detail.md` and `.html`, question 8
    as option (c), 2,475 parts).
    Director's calls at step 3 (2026-11-12): TestPlace2's build of b5r-66-look cb38cbf17 failed only the joints
    coplanar check (6 Glass|Mullion pairs, turned frame only): designed values sit exactly on Kit.Joint thresholds and
    the turn's float32 rounding flips the exact comparisons. The fix is one derived float32 rounding value in Kit.Joint
    ("No invented checks": below anything the game shows), with COPLANAR_TOL, JOINT_REACH and ACCEPT untouched and
    identity verdicts byte-identical. Turn 3's whole stack (the facade on GLAZING On included) gets a Towers pass in
    TestPlace2 before release.
23. **MOONLIGHT's view out** (the user, 2026-11-12, on TestPlace2's step 3 build: "TestPlace2 looks washed out because
    the gust windows are still solid yellow"; "the yellow facade glass which I had previously said yes to them being
    transparent"; "I'm not talking about the windows in general, I was talking about MOONLIGHT being blocked from seeing
    the outside world"): with turn 3, nothing opaque stands between MOONLIGHT and the outside on J's faces. No blinds
    (answered "Remove the blinds" there), lit-room panels or backings sit behind J's clear glass (answer 20's
    TowerClearGlass). GUST's other storeys keep brief 64's windows.
24. **NPC paths on the turned building** (the user, 2026-11-12, on step 3's Play: the navmesh's world-axis grid costs
    a passage turned 30.9 degrees about 2 studs, so 103 of 334 targets fail the gate's width/2 radius against 21 at
    identity, and all but 5 pass at the NPCs' radius): "Judge at NPCs' real size": the route gate probes the turned
    building at the NPCs' radius (Kit.Npc.AgentRadius; UMBRA's own) against a turned baseline, and the few places NPCs
    still can't reach are fixed before turn 3, so no table that works today stops working. The director's calls:
    NpcWalk's 1.5 retry on NoPath (as UMBRA's walks) is allowed; a failing table is fixed through its NPC approach,
    not by skipping it in NPC seating and not by moving the preserved interior unless the user says so.
25. **The post-move pass** (the user, 2026-11-13, asked whether to start the post-move fix list now: "Start the fix
    list"). The director's calls on owners: gust-sky takes the NPC walks (Gather NoPath toward UMBRA on 150 and 151,
    the Stuck at plan (63, 127) on 150, the club dancers' NoPath on 150), then the `Lifts.luau` and
    `Streets.server.luau` splits; g2 takes HallPulse's missing hall fixtures, FoodClient's Communal.Grills smoke and
    sizzle, WorkPropsParts' missing MENU models, the player's grill pieces gone after about 50 s, then brief 61 item
    194.2 (the venue-wide audio level), asking gust-sky about anything on the Building's frame; b5 the kit crate's
    general loop case; b6 set_back's one-pass fix and the ridge rolls. Rojo stays connected throughout (no file
    becomes a folder, the folder check prints nothing before any landing).
26. **The communal trench sizzles** (the user, 2026-11-13, asked whether the communal grill trench, which has never
    had smoke or a sizzle, should stay silent or sizzle like the table grills: "Add a sizzle"). Each trench section
    (Lower.Communal) sizzles as a table grill does; still no smoke (DECISIONS F19, downdraft extraction). It changes
    the Building's built output (studio/build), so it lands only at a released MOONLIGHT turn. Owner: g2, with
    gust-sky told of the snapshot change.
27. **U booths slide in from the ends** (the user, 2026-11-13, told that NPC guests get stuck in UMBRA's three
    U booths and ECLIPSE's two VIP booths because the gap between bench and table is too tight on the turned
    building, and asked whether each U should work as one continuous bench entered at its open ends: "Slide in from
    the ends"). Booth_152/168/184 and VipBooth_174/190 (Fitout.booth): the U's three runs join into one bench; only
    the two open-end seats are approached from the aisle; every inner seat is taken and left by the seated slide
    from its own party's end, paced per seat passed, never through another party's seats; a player's Sit on an inner
    seat slides in the same way. No built output changes. Owner: gust-sky.
