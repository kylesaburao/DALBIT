# gust-sky: MOONLIGHT's move into GUST's junction storey (brief 66)

Started 2026-11-12 by the director (session k-bbq-roblox) on GUST's sky floor fit-out (brief 64 item 32); the user
withdrew that the same day (brief 64 item 35) and asked for the move to be planned. The first gust-sky ran on Fable
and wrote the plan. From here a new gust-sky on Opus orchestrates the move and calls Fable design subagents for fine
physical detail (the user, 2026-11-12: "Fable is reserved for high detail or important physical design work. Opus is
suitable for orchestrator"; `.claude/agents/builder.md`). Implementers and build helpers are Opus; judges are Sonnet.

## The area

- **Owns:** the move of MOONLIGHT (the restaurant's two floors with HWA, UMBRA and ECLIPSE) into GUST's junction
  storey J (2,000 to 2,092) and its planted ring: its design, its order of work and its MOONLIGHT turns.
- **Does not own:** `tools/rs/seoul-facades` (b6's), the facade's near-view detail design (b7's), GUST's ground hall
  fit-out (gust-lobby's), b5's crates, the show fixtures, and the runtime systems whose owners the plan proposes
  (section 8) until the director confirms them.
- **Brief:** `docs/prompts/66-moonlight-move.md` (the user's words, direction and ten answers).
- **The accepted plan:** `docs/detail-notes/66/move-plan.md`, render `move-fit.svg` beside it. Read it whole before
  anything else: sections 4 (the fit), 7 (arrival and lifts), 8 (every system, with owners) and 9 (order and turns).
- **Withdrawn, kept as a record:** `docs/detail-notes/64/fitout/gust-sky/plan.md`.
- **Worktrees:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-sky` (branch `gust-sky-66-frame`, step 1, on
  the branch until turn 1), `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-sky-b` (`gust-sky-66-frame-b`, an
  implementer's step 1 sub-branch, merged into `gust-sky-66-frame`), `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-sky-docs`
  (docs-only landings). Earlier branches (`gust-sky-64-plan`, `gust-sky-66-move`, `gust-sky-66-area`,
  `gust-sky-66-accepted`) all landed.

## Step 1 (the building frame at today's place; the user, answer 11: "Start step 1 now, offline")

- **The director's calls on step 1** (brief 66): step 1 is the frame (`studio/build/BuildingFrame.luau`, plain numbers;
  `Kit.Building` a frozen literal at today's place), the set-on-frame step (`Build/OnFrame.luau`, the last step of
  `docs/ops/build.md`'s swap recipe) with its stamped-attribute table and turned-frame test, Snapshot in the building's
  frame (an optional argument, the Building root only), the three gates (pathfinding, clearances, joints) and about 24
  world-to-plate inverses. gust-sky may edit food, bars, work, mix and club files for conversions only, one commit per
  area, club last, telling g2 (food, bars, work, mix) or g4 (club) of each file. The ECLIPSE/Hanmadang numerics are
  regenerated on gust-sky's branch by its implementer and must come back byte-identical (only hashes and Kit reads
  change), else stop. Everything stays on `gust-sky-66-frame` until turn 1 (a sibling build, empty trial diff), which
  waits for the director's release; that landing carries about 25 files from other areas.
- **Proof:** `studio/gates/mock_snapshot.py --ref origin/main` SAME on all five roots, focused suites, `--check-new`.
- **The section 8 owners** are confirmed as gust-sky proposed them (area map rows in `docs/builders/README.md`).
- **Answer 12:** the cars stay homed at 151 (plan section 8's lifts row).
- **Done (implementer A, on `gust-sky-66-frame`):** d02f5d0b7 the frame (BuildingFrame, Kit.Building), 6cfac5652
  Snapshot in the frame, 42cadafbe the Build's set-on-frame step (`Build.onFrame`, `Build/OnFrame.luau`), f90abdbdf the
  three gates, b578b9687 the turned-frame test reads the whole Building in its frame. 22 focused suites PASS,
  mock_snapshot SAME on all five roots, `--check-new` ALL PASS (3 new files at 0). `which_suites` lists 262 suites for
  the branch (186 from Kit's new block): they run at turn 1's landing.
- **Doc text the director lands with turn 1:** `docs/ops/build.md` swap recipe step 2, after "then Build.motion(root)
  once": "then Build.onFrame(root) once (the order of Build.building)"; every Building Snapshot call in build.md (~:57,
  ~:85, ~:328) and gates.md (~:155, ~:157, ~:172) passes `require(c.Kit).Building` as the last argument; gates.md ~:182
  and ~:200 document the optional trailing frame.
- **gust-sky's call as the sky's owner (tell the user at turn 3):** the drone show turns and moves with the house
  (`sky/SkyDrones.luau` takes its origin and axes from the frame), so the show keeps its place round the restaurant.
- **Open for step 1b or step 3 (from implementer A):** on a turned frame 1,583 of 55,955 snapshot lines read otherwise
  (a yaw of plus or minus 180 written with the other sign, 0.0005 rounding boundaries, the pitch-90 gimbal), to settle in
  `Snapshot.luau` before the move's turn; a lone `Build.zone`, props or sizzle rerun is not set on the frame; the
  identity early return assumes the frame's y0 equals Kit.Y0; the WorldPivot carry is tested only on the mock.

### Step 1b: building conversions left after step 1 (done before step 3)

From a read-only survey of main at 42cbc9263. Kinds: forward (runtime plate-to-world), load-time (a Kit value computed
at load), box (a world axis-aligned box or rect, which a yaw breaks), other. The Build's box stamps (`Room<k>`,
`VipLo`/`VipHi`, `PitMin`/`PitMax`) are re-encoded as a centre CFrame (carried) and a size (placeless).

#### gust-sky: studio/build, music rooms, gates
- `build/Kit.luau` - `:10152-10154` Lifts.Floors teleports (B for 150/151 only; G/181 stay site); `:12371-12386` M.Crowd lift-hall and bar-queue world AABBs; `:12310-12313` Eclipse crowd zone = clubBox; `:1448-1452` clubBox, `:1458-1462` umbraBox, `:1466-1469` worldRect; `:12465` WalkFail.World - load-time
- `build/Build/init.luau` - `:796-806`+`:829` Room<k> rects (re-encode as centre CFrame + size); `:3532-3555`+`:3737-3738` VipLo/VipHi; `:3741-3770` PitMin/PitMax; `:812-813` FloorLow/FloorHigh, `:3770` LaserMinY heights; `:693` MusicRooms.At; `:2252-2253` TabletAt; `:4430-4447` seatlessPlace (Kit.Y0 inverse) - box (stamps) / other
- `build/Build/MusicRooms.client.luau` - `:40, 71-72, 114` point-in-world-rect against Room<k>, heights, door At - box
- `build/Build/DoorSwing.server.luau` - `:33-34` Hinge point, HingeAxis dir - other (stamped reader)
- `build/Build/Ambient.client.luau` - `:135` SizzleAt, `:368/380/418` Motion.Pivot world CFrames - other (stamped reader)
- `build/Build/ClubRig.client.luau` - carries PitMin/PitMax/LaserMinY to club rig - other (reader)
- Build constructors (Walls, Furniture, Fitout, Service, Hall, Club stamps `Motion.Pivot`, `Walls:210-211` Hinge) - stamp world points/CFrames via Kit.world: build-time, kept in Kit.world's frame; stamped attribute values (A.1 #1-9) follow the frame - other

#### gust-sky: npc
- `npc/LifeGeo.luau` - `:39-46` box()/within() world AABB; `:64-71` floorPoint/floorAt - box, forward
- `npc/LifePlaces.luau` - `:102` djAt, `:275`, `:294` face points, `:336` teleport fallback, `:346` coreMin/coreMax - forward, box
- `npc/LifeHost.luau` - `:46` within(root.Position, coreMin, coreMax) - box
- `npc/LifeCelebParty.luau` - `:191` look dir via EAST/NORTH; `:192, 241, 745` MoveTo(Kit.world); `:363, 497` face points - forward
- `npc/HostDesk.luau` - `:236` WorldPosition; `:290` heights; `:598-600` outOf dir - forward
- `npc/HostTrail.luau` - `:269` floor band height Kit.world(...).Y - forward
- `npc/NpcSense.luau` - `:231` z.box(), `:251-255` M.Crowd AABBs as avoid zones - box
- `npc/VipBooths.server.luau` - `:47-48` Kit.clubBox() - box
- `npc/client/VipBooth.luau` - `:74-80` inBox world X/Z AABB - box
- `npc/ClubSpots.luau` - `:67-71, 106` injected `world` mapping (callers pass Kit.world) - forward

#### gust-sky: lifts (house banks 150/151 and service lift only)
- `lifts/LiftBuild.luau` - `:432` slide axis dir, `:436` mid (+14 Kit part-helper calls) - forward
- `lifts/LiftParts.luau` - `:155` rise dir, `:611` doorway, `:682` panel point (+6 helper calls) - forward
- `lifts/LiftBanks.luau` - `:319` axis, `:328`, `:346` door positions - forward
- `lifts/Lifts.luau` - `:425, 789` CFrame.lookAt(Kit.world...) - forward
- `lifts/ServiceLift.luau` - `:187` lookAt(Kit.world...) - forward
- `lifts/ServiceBuild.luau` - `:320` PointToObjectSpace(Kit.world), 14 helper calls - forward
- `lifts/LiftBodies.luau` - forward side if any beyond planXY/planZ: none. Each lifts file needs a frame per bank (house B vs tower S).

#### gust-sky: sky
- `sky/Sky.server.luau` - `:280-281` LowerTop/MainEye heights (B); `:268` SkyStorm.world - forward
- `sky/SkyCarriers.luau` - `:53-56` origin/worldDir, `:118, 127-150, 262, 289` glass drops/streak/portal carriers, `:211` bottomY, `:213` plate-clearing rect (p.X,-p.Z vs PLATE) - forward, box
- `sky/SkyStaff.luau` - `:94` into dir (house floors), `:170-179` spots from teleports (B part) - forward

#### gust-sky: sound
- `sound/WeatherSound.server.luau` - `:69-80, 97-98` area Min/Max world boxes; `:110-111` portal hum points (B part) - box, forward
- `sound/client/RoomAt.luau` - `:14` Rect over world X/Z (Room<k>) - box

#### gust-sky: player/updraft (forward side; inverses in step 1)
- `player/Updraft.server.luau` - `:151` Kit.world(toPlan), `:152` dir (portal edges B) - forward
- `player/client/Updraft.client.luau` - `:90-101` world/worldVec, `:132, 179, 193` - forward

#### gust-sky: food, bars, work, mix, profile
- `DalbitFood/Setting.luau` - `:677-679` pivot, `:1742` plan-east dir - forward
- `DalbitFood/SeatServe.luau` - `:126, 255` Kit.world, `:249, 290` look dir - forward
- `DalbitFood/FoodTablets.luau` - `:93, 110, 150` TabletAt; long axis assumed world X or Z - other (world-axis assumption)
- `DalbitFood/Tables.luau` - `:584, 605` SizzleAt stamped point - other (reader)
- `DalbitFood/TableItems.luau` - `:201` nearestFloor(Y0), `:219` CFrame.new(K.world) * K.yaw - forward
- `DalbitFood/FoodModelKit.luau` - `:113` (+7 helper calls) - forward
- `DalbitFood/FoodMeat.luau` - `:152`; `FoodDishes.luau` `:123, 216, 259`; `FoodPot.luau` `:88-89, 126`; `FoodSides.luau` `:60-61`; `FoodDrinks.luau` 2 helper calls; `FoodDevices.luau` 6 helper calls (`:133`) - forward
- `DalbitFood/SettingModels.luau` - `:57, 109` WorldPivot - forward
- `DalbitBars/Bars.server.luau` - `:177-182, 187, 199, 252, 269` building sites (`:409-419` Sky Garden route stays site) - forward
- `DalbitBars/BarModels.luau` - `:44, 65, 67` (+6 helper calls) - forward
- `DalbitWork/FrontJobs.luau` - `:180, 185` stands - forward
- `DalbitWork/FrontCoats.luau` - `:134, 152, 197, 200`; `WorkClocks.luau` `:62-63, 101` (dir); `WorkProps.luau` `:103, 131, 136`; `JobStations.luau` `:54` - forward
- `DalbitMix/MixPresence.luau` - `:29-41` world AABB of the plate - box
- `DalbitMix/MixLineProbe.luau` - `:98-111` reads Room<k> rects, FloorLow/High - box
- `DalbitMix/MixVenue.luau` - `:216, 417` booth spot/prompt (B booths only) - forward
- `DalbitProfile/ProfileAreas.luau` - `:33-58` boxes from Kit.world/clubBox/umbraBox, world AABB test (Eclipse/Umbra/Terrace/HwaMain/HwaLower B) - box
- `DalbitProfile/Profile.server.luau` - `:131-140` clubBox/umbraBox, world = Kit.world - forward, box

#### g4: club (studio/club)
- `club/ClubLifeGeo.luau` - `:140` clubBox, `:142` vestibule AABB, `:149-151` ClubSpots, `:158-159` pitCenter + pitRadii vs world X/Z, `:103-118` worldDir/djSpot/routeFeet - forward, box
- `club/ClubMoments.luau` - `:34` CLUB_MIN/MAX - box
- `club/ClubLifeExtras.luau` - `:49-50, 285` world(p) - forward
- `club/ClubLifeSetup.luau` - `:100-101` publishes ClubMin/ClubMax world AABB - box
- `club/client/EclipseManifest.luau` (H) - `:112-133, 240, 266` forward + yaw, kit.Y0 read - forward
- `club/client/RoomHaze.luau` (H) - `:188-198` worldRect pit/club/vestibule - box
- `club/client/LaserScan.luau` (H) - `:71` inverse, venue-generic (rootZ) - other
- `club/client/LaserFan.luau` - `:179, 186, 195` forward/dir/inverse with rootZ - other
- `club/client/EngineLaserPass.luau` - `:93-94` inverse with rootZ - other
- `club/client/RigClub.luau` - `:172` rootZ = Kit.Y0 - other
- `club/client/RigCache.luau` - `:300` VipLo, `:154` laserMinY (`:216-218` inverse is step 1) - box
- `club/client/ClubRigFixtures.luau` - `:148-149` VipLo/VipHi, `:212` pitMin (`:211` inverse is step 1) - box
- `club/client/ClubRigConfig.luau` - `:183, 208-209` stamped laserMinY/pitMin/pitMax - other (reader)
- `club/client/ClubBlasts.luau` - `:406` nozzles, `:418-419` box centre + size swizzle - forward
- `club/client/ShakeMath.luau` - `:41` pit ellipse on world X/Z - box
- `club/client/StickColor.client.luau` - `:132, 217`; `ClubRigHaze.luau` `:180`; `VenueHere.luau` `:46-47`; `ClubZone.luau` `:15-16` - ClubMin/ClubMax world AABB - box (generic ones need the frame per venue)
- Numerics: H files (EclipseManifest, RoomHaze, LaserScan) need generate + --check; keep Kit.Y0 value and name.

#### Found while migrating step 1 (implementers B, C, D)
- `sky/SkyCarriers.luau` - the streak check now reads the frame but the carriers are still forward on Kit.world: at a
  turned frame its assert errors Sky at server start - forward (first in 1b)
- `player/Updraft.server.luau`, `player/client/Updraft.client.luau` - the carry and both set-downs - forward
- `lifts/LiftBodies.luau` - `spots`; `rescue`'s car level and `nearest` compare across the two mappings - forward
- `npc/LifeCelebParty.luau` - follow and sidestep `MoveTo` - forward
- `npc/LifeGeo.luau`, `npc/HouseRules.luau` - `floorAt` compares plate z with G's site z - other
- `club/ClubLifeSetup.luau`, `club/VenueStageSetup.luau` - the stadium passes `Kit.Npc.WalkFail`, whose `Frame` is now
  the building frame; the stadium needs a site frame - other
- `DalbitFood/SeatServe.luau:134`, `DalbitBars/Bars.server.luau:187` - heights as `hit.Position.Y - Kit.Y0`, compared with
  heights from the frame's y0 - other
- `DalbitFood/Setting.luau` pivotAt (~:677) and ring (~:1742) take `bearing()`; `TableItems.floorOf` - forward
- `club/client/ConePlaces.luau:55, 60` - `around`/`side` on world X/Z, beside RigCache's and ClubRigFixtures' plate
  angles - other
- `studio/Workspace.README.lua` - the Updraft and weather text still describes the old terms - other
- `club/ClubLifeGeo.luau` (planOf, djSpot, routeFeet, worldDir now on the frame) - clubMin/Max, the vestibule box,
  pitCenter/pitRadii, ClubSpots given Kit.world; and their users `ClubLifeSetup:100-104`, `ClubLifeExit:111`,
  `ClubLifeTrip:210`, `ClubLifeDancer:440` - box, forward
- `club/client/RigCache.luau` pit box, VipLo/VipHi, cfg.pitMin; `ClubMoments:34`; `ClubBlasts:406, 418`; InlayTiles
  ordering - box, forward

#### S files that must stay on the site mapping (Kit.world / own mapping)
Context/* (12 files, District, SkyGarden, Shophouse...), streets/StreetRoute+Streets.server, club/Venue* (VenueStageParts/Swaps/Setup, VenueFloor, VenueConfig), client VenueAt/StadiumRings/StadiumDjStands/StadiumMoments/StadiumBlastsPlan/SeoulManifest/BeamLimit, sky/SkyTeleports, sky/client/DryZone, lifts tower banks (LiftTowers, LiftTowerRows, LiftFields), MixVenues/MixVenueProbe, Bars.server:409-419, Kit ExtraTeleports and G/181 teleports.

## State before step 1 (2026-11-12: the plan accepted by the user)

- **Live:** nothing of gust-sky's. MOONLIGHT 397,491 parts.
- **The accepted design, in short:** the building turns with the storey (yaw -30.928 degrees: J's long axis is 30.928
  clockwise from plan east), plate point (68, 134), the lift lobby's middle, on GUST's axis at plan
  (1460.116, 231.491), Y0 12, so its section fills 2,000 to 2,092 (lower floor 2,012, main floor 2,032). Its fins go;
  J's faces are glazed in GUST's sky-section design. The house's six lifts are GUST's one way up; the existing
  elevator hall and the player spawn are built in GUST's ground hall (a 48 x 36 box, lobby's middle on the axis,
  square to the hall). GUST's two-door bank retires. A garden court at 2,001 and the opened ring come in a later
  phase. The megatall stays as a skyline tower with a plain infill.
- **The build has not been released.** The director asks the user when it starts; it follows brief 64 item 30's turn
  (b6) and the Sky Garden's brief (no owner yet).
- **Judge record:** five rounds on the draft (6, 8, 7, 6, 5 issues; blockers in rounds 1 and 2, fixed), then one
  round on the folded-in answers (3 visible, 2 minor, fixed). Round 5's fixes and the last round's fixes were not
  re-judged.

## Who has been told what

- **b6:** the corrected frame (above); that item 30.3's sky lobby and shell are built now and retire at the move's
  turn with GUST's lift rows; that J's glazing needs a new non-Glass transparent `Kit.SeoulTowers.Finish` entry (b6
  confirmed none exists); that the ground core shell stays, sized to the 48 x 36 hall. b6 agreed: a tower with no bank
  is a simple rule change; if the ring opens, the cut, portals and guard are b6's. b6's caution on a raised floor
  finish no longer applies (no fit-out floor).
- **gust-lobby:** the box its hall must hold (48 x 36, 14 high inside, lobby's middle on the axis, square to the
  hall, core door facing where b6's lobby mouth faces), a 12 x 12 landing and 12-wide routes to the street portal,
  the stadium passage and the Below heads; that the spawn is inside it; that the wordmark and concierge are its to
  place. Exact coordinates in the hall's frame are owed to it when the build is released.
- **b7:** nothing sent yet. It needs section 5's list (the 46 post bays, panes in three tiers, mullions, kerb, head,
  post shoes and caps, brace node plates, the court's ceiling) as its design brief for the near-view detail.
- **The director:** the plan, the nine questions and their answers; the proposed owners (section 8), not yet
  confirmed.

## Open points for the next gust-sky

1. Section 8's owners are confirmed; brief each owner with its row when its step comes (g4: ECLIPSE playback
   through the frame; b6: GUST's rows; gust-lobby: the hall box; b7: section 5's list).
2. Step 1 is in flight on `gust-sky-66-frame` (section "Step 1" above); then step 1b, before step 3.
3. Fine physical design that wants a Fable subagent: the facade's bays seen from inside and outside (with b7), the
   elevator hall's seat in b6's ground core shell, the junction infill at the old megatall, the court's stair, the
   garden court and the ring's walk.
4. Checks the plan promises for the test-place look (step 3): J's glazing both ways through the building's own
   glass, streaming at the storey, the snapshot's rows on the turned frame, an NPC party end to end, the pathfinding
   gate, the stamped attributes (fans, doors, sizzle, sounds), ECLIPSE's show through the frame.
5. Things that wait for Rust rewrites (Python is frozen): the court's stair (`render_plan.py`), the street exit
   route if it comes from `district_plan.py` (to be checked), the old site's finer tidy-up.
6. Facts kept for the ring (b6's reads in MOONLIGHT): its slab is flat at J's floor level on the chamfer faces and
   about 94% of the main faces; planted beds up to 22.6 tall and the posts stand in the strip next to J; a player can
   walk from the slab onto the sloping eave band; the band's guard is continuous, 5 high.
7. README section 33's site figure for GUST is stale ((1512, 142) against the built (1460.116, 231.491)).
