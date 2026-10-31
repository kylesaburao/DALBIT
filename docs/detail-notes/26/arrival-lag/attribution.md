# Arrival lag: what each client script builds, and how to time it

Read from main (5e93c388) at /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox. Line numbers are main's. The TestPlace3 worktree
(.../k-bbq-roblox-testplace3) was at 1f090c55, 257 commits behind main, when this was written: the runner confirms the place
runs main's scripts first (runbook step 0), or re-reads the lines below against what the place holds.

## 1. The sequence the client lives through

Server side (ServerScriptService.DalbitLifts.Lifts, Dispatch):

1. RideStart: doors shut, `streamRiders` (Lifts.luau:836) makes each rider's `RequestStreamAroundAsync` at the destination
   (the cab position moved by the floor height difference) and sets the car loading.
2. The ride runs (Kit.Lifts.RideNear / RideFar). The destination streams to the client during it.
3. RideEnd (`onEvent` 859, the RideEnd branch 878): `moveTo` (Lifts.luau:755) PivotTos the car and every rider to the destination in
   one step. From this instant the client's character is on the new floor.
4. If loading is still pending, Dispatch holds the car in Landing (doors shut; car attribute `Loading` true, `DoorState`
   still Closed; Dispatch.luau:561) until the requests finish or Kit.Lifts.ArrivalLoadMax passes. If loading finished
   during the ride there is no Landing.
5. DoorsOpening: the car's `DoorState` becomes Opening, then Open (the door slide is client-side, LiftClient).

Consequence for what to look at. Anything that keys on the player's position or floor (TableDetail's scan, Ambient's
camera range, ClubShake and StickColor's club box tests, MusicRooms) starts at step 3, which is while the doors are still
shut when there is a Landing. Anything that keys on instances arriving (the `DescendantAdded` and tag handlers) starts at
step 1 and runs through step 2. The user's perceived spike at "arrival" may be either: the probe therefore measures a
window after RideEnd (A), a window after the doors begin to open (B), and the whole ride (R) for contrast.

## 2. The client scripts that can do work on arrival

"Probe label" is the name the probe reports (the script's Name; module wraps are labelled `TableDetail.modules`).
"Trigger" says what starts the work. Kit values are named, not copied.

| Script (path in the place) | What it builds or does on arrival or floor change | Trigger | Entry points | Probe |
|---|---|---|---|---|
| TableDetailClient (ReplicatedStorage.DalbitFood.TableDetailClient) | The new floor's near tables: every TableItems entry of a table that is on the player's floor and within Kit.Food.Detail.Radius gets its recipe's `full` model (parts) in Workspace.<Kit.Food.Detail.ClientFolder>/<key>; tables left behind go simple (`simple`, or none). Near grill slabs get their meat (`onSlab`). One synchronous pass builds every swapped table. | The loop every Kit.Food.Detail.ScanSeconds (= Kit.Food.Table.Tick) reads the character position, so the pass runs up to one beat after RideEnd | loop `while true` 313-319; `scan` 281; `TableDetail.scan` (TableDetail.luau:82); `build` 78 (calls `TableDetail.recipe` 87, then `def.full` or `def.simple` 91-95); `drop` 70; `slabBuild` 174 (`FoodRecipes.onSlab` 180); `watch` 218; `later` 106 (task.defer) | patched script (thread segments = whole scan, Instance.new counts); module wraps on `TableDetail.recipe`, `TableDetail.scan`, `FoodRecipes.onSlab/follow` give per-recipe full/simple ms and the descendants built |
| TableDetail, TableItems, FoodRecipes, FoodModels, SettingRecipes (ModuleScripts, ReplicatedStorage.DalbitFood) | The builders themselves: `Instance.new` and welds per part. `TableItems.read` 96 (GetAttributes), `TableItems.floorOf` 147 (floor by height). | called by the above | FoodRecipes.onSlab 95, follow 91, register 307 | wrapped from the probe in the game's VM; not patched |
| FoodClient (DalbitFood.FoodClient) | Colours grill slabs and their meat every frame near the camera and every Kit.Food.Detail.ScanSeconds for far ones; smoke and sizzle faders; `colouredParts` walks a model's descendants (102-123). Creates a carrier Part, AudioEmitter, AudioPlayer, Wire for a toast clink (488-503). | RenderStepped 263; cost grows with grills and slabs on the new floor | RenderStepped 263; `colouredParts` 102, `stale` 117 | patched: RenderStepped ms, Instance.new |
| PlaceClient (DalbitFood.PlaceClient) | Sorts the tablets' prompts: `workspace.DescendantAdded` 459 compares each new instance's name; `sortTablets` 432 walks the tablets root's descendants | every instance that streams in, and the player's place changes | 459, 432, `watchTablets` 448 | patched: `DescendantAdded` has no timer here (see section 4) |
| MenuPanel (DalbitFood.MenuPanel) | UI built once at start | start only | 286 | patched: Instance.new (zero expected on arrival) |
| LiftClient (DalbitLifts.LiftClient) | Per frame: door leaves (`doors` 207), every display (`boards` 326: Number/Name/arrow, `record` 286 builds a record per newly seen display), call LEDs (`lamps` 380), held strips (`held` 191), the HUD (`hud` 782: shows or hides, `serve` 549/`fit` 593 re-lay floor buttons for the car's floors), the prompts of every call panel (`prompts` 765 walks descendants of every panel each frame). Camera rumble bound while riding (`startRumble` 728). Tag watchers `watch` 148 add each streamed leaf, display, strip, panel. | RenderStepped 800; displays and leaves of the arrival floor streaming in | 800, 207, 326, 380, 191, 765, 782 | patched: RenderStepped ms, Instance.new |
| Ambient (Building root; build/Build/Ambient.client.luau) | Slow motion of tagged pieces within Range of the camera. The Ember effect makes a `ParticleEmitter` ("Sparks") on each lit grill ember bed the first time it steps near the camera: `sparksOf` 154. A floor change brings every ember of the new floor into range at once. `seatsIn` 101 walks a table model's descendants. | Heartbeat 399 (camera range test per tracked piece); tag signals 388 | `sparksOf` 154, Ember `step` 241, Heartbeat 399 | patched: Heartbeat ms, Instance.new counts the Sparks emitters |
| ClubRig (Rig model in ECLIPSE, lower floor; build/Build/ClubRig.client.luau) | A fresh copy runs its whole init when the Atomic Rig streams in: collects heads, panels, lasers, corona, wash (139-311); makes an AudioAnalyzer and Wire (306-312); on its first frames builds the haze field: Parts and `source:Clone()` emitters (756-766, shape check 740); every frame moves heads, lasers (raycasts), LED; the VIP dance inlay RenderStepped 975 | the Rig streaming in (during the ride when 150 is the destination), then every RenderStepped 379 | init body 1-376, RenderStepped 379, haze `make` 756, inlay 975 | patched: `load` segment = the init, RenderStepped ms, Instance.new (analyzer, wire, haze Parts); `source:Clone()` emitters are not counted by Instance.new, see the added-by-bucket rows |
| RaveRig (club/client/RaveRig.client.luau) | Rave rig on the same club; `take` 248 on every `building.DescendantAdded` (259); emitter `Clone()` 676; RenderStepped 693 | Building descendants streaming in; every frame | 248, 259, 676, 693 | patched |
| ClubShake (club/client/ClubShake.client.luau) | `take` 37 on every `building.DescendantAdded` (48); camera shake bound to render steps 103, 112 (club box test via `inBox`); `playOn` 56 loads a track on the DJ (LoadAnimation) | Building descendants streaming in; camera in the club box | 37, 48, 56, 75, 103, 112 | patched |
| StickColor, StickTone (club/client) | Recolours glowsticks: `scan` 30 finds the stick parts in Workspace.<CrowdFolder> bodies and the players every Kit.ClubLife.StickScan; RenderStepped 61 sets colours (club box test per stick). Creates nothing. The sticks themselves are made by the server (ClubDance.sticks). | polling; the crowd bodies streaming in | scan 30, loop 54, RenderStepped 61 | patched: thread and RenderStepped ms |
| DanceBounce (club/client) | Dancer roots dip on beats: `scan` 76 over the crowd and players every Kit.ClubLife.BounceScan; Stepped 111. Creates nothing. | polling | 76, 104, 111 | patched |
| DjGear (club/client) | `warm` 142 loads every gear animation track on a DJ model when the scan (loop 337) finds it: `trackFor` 119 `LoadAnimation` per name. Heartbeat 368. A DJ streaming in at arrival is a burst of LoadAnimation. `ContentProvider:PreloadAsync` at start (113). | the DJ model in the crowd folder streaming in | warm 142, trackFor 119, loop 337, Heartbeat 368 | patched: thread ms (the loop body), Heartbeat ms |
| DanceHud (club/client) | HUD built at start (125-460); `take` 902 on `building.DescendantAdded` (911); character `DescendantAdded` 889 hides own parts; LoadAnimation 703 | start; Building descendants | 902, 911, 889 | patched |
| MusicRooms (build/Build) | Every beat: listener height and room tests, `TweenService:Create` per zone (`ease` 90) | loop 96 | 96 | patched: thread ms |
| Footsteps (sound/client) | For every NPC streamed in (CollectionService tag Kit-published NpcTag), the first poll makes an AudioPlayer, AudioEmitter and Wire (`npcSound` 34) and each poll raycasts under the NPC (`floorMaterial` 76). Cost: three instances and a ray per NPC, in one pass. | poll loop 110, every Interval | follow 54, npcSound 34, step 87, loop 110 | patched: thread ms, Instance.new (3 per NPC) |
| MusicSync, Mixer (sound/client, player/client) | MusicSync `follow` 92 on tagged players; Mixer `take` 126 on `workspace.DescendantAdded` and SoundService (171): AudioFader/Wire per new Sound/Wire class | instances streaming in | MusicSync 70, 92; Mixer 91-94, 126, 171 | patched: Instance.new; handler cost not timed (section 4) |
| CityLights, DayNight, SkyCycle, SkyCeilingGlow, Weather (sky/client, context) | `CityLights.add` 103 on each Workspace[ContextRoot] descendant added (170); DayNight `add` 105 per tagged part (142); SkyCycle zones 232/260; SkyCeilingGlow `addGardenLight` 246 on garden descendants (256), Heartbeat 272; Weather Heartbeat 178 | context and garden parts streaming in; 181 only for the garden | as listed | patched |
| StreetSound, CarMotion, TaxiMotion (context) | G only: `addCarrier` 63 makes AudioEmitters/Wires per crossing carrier (28-50), CarMotion lamps 89, per-frame traffic | the district streaming in at G | StreetSound 63/91/106, CarMotion 89/110 | patched |
| SeatClient, HouseClient, PhotoCamera, Settings, Sprint, EmoteWheel, EventsHud, Banner, SkyPanel (UI/other) | Built at start; no arrival work (SeatClient `hide` 32 runs per tagged prompt streamed in while seated) | start | | patched (counted, expected idle) |

`ReplicatedFirst.LoadingScreen` is not a client script of the arrival path and is not touched.

## 3. What is not a client script's work

- NPC look builds. NpcLooks, NpcBody, Garments, HouseLooks, ClubLooks and the look data are ModuleScripts under
  ServerScriptService.DalbitNpcs and ServerScriptService.DalbitClub (not replicated). No client script requires them, and
  the project file maps only studio/npc/client (HouseClient, SeatClient) to ReplicatedStorage. The server builds each NPC once
  when it is created. The client receives a streamed Model with Humanoid, accessories and clothing; the engine does the
  mesh/texture/clothing loading and the Animator work, which no script owns. The probe reports the instances that arrive under
  Workspace.DalbitHouse and DalbitCrowd (added-by-bucket rows) and the scripts that react to them (Footsteps, DjGear, StickColor,
  DanceBounce), not the engine's cost.
- The glowsticks are server parts (ClubDance.sticks). On the client only StickColor recolours them.
- The club rig is ClubRig/RaveRig/ClubShake/DanceHud/DjGear above (it starts when its Atomic Rig model streams in).

## 4. How each thing is timed, and the limits

The decisive fact: execute_luau gets its own copy of every ModuleScript (docs/detail-notes/5d/tools/inject_server_call.luau
header; docs/detail-notes/6a/runbook.md), so wrapping a module's functions from an execute_luau call changes nothing the
game's scripts call. The TableDetail functions that matter (`build`, `scan`, `slabBuild`) are `local` anyway. The probe
therefore runs in the game's own VM:

1. **Probe scripts, installed in Edit mode** (E2_install): `ReplicatedStorage.__ArrivalLag` (ModuleScript, the library),
   `ReplicatedStorage.__ArrivalLagClient` (Script, RunContext Client), `ServerScriptService.__ArrivalLagServer`. They start with
   Play. The client probe requires the same ModuleScripts the game's scripts require, in the same VM, so replacing a table
   field there is seen by the game's scripts when they read it through the table. Done for `TableDetail.recipe` (returns a
   timed `full`/`simple`; TableDetailClient asks for it on every build, 87 and 124), `TableDetail.scan`, `FoodRecipes.onSlab`
   and `FoodRecipes.follow`. Each reports ms per recipe and the descendants of what was built.
2. **Script stand-ins** (E3_patch): each client script gets a 5-line block at its top and one call at its end, and the text
   `game:GetService("RunService")` becomes `__ALRS`. The block shadows three names with timed or counting versions:
   `Instance` (`Instance.new` counts per script and class), `task` (`wait`, `spawn`, `defer`, `delay`: a thread's time between
   its resumption and its next `task.wait`, or a callback's whole body, is a segment) and RunService (the callbacks of
   Heartbeat, RenderStepped, Stepped, PreRender, PreSimulation, PostSimulation and BindToRenderStep are timed). The end call
   records the script's load segment (ClubRig's init is one). E9_restore reverses every edit exactly and checks a checksum.
   The text changes are the only edits; no repo file is touched. `game` is never replaced, so scripts that pass `game` as a value
   are unaffected.
3. **Frames**: a render-step marker at RenderPriority.First starts each frame; every segment, created count and added
   instance is booked to the frame it ends in. A frame's gap is the time between markers. The long-frame threshold is
   AL.LONG_FRAME_FACTOR times the median gap over the idle seconds before the first ride; a long frame is attributed to a script when that script's
   timed ms in it are at least half the frame's excess over the median. Otherwise the report says "no single script"
   (the cost is the engine's: streaming, rendering, physics, replication, or a handler the probe cannot time).
4. **Instances by container**: `DescendantAdded` and `DescendantRemoving` counters on Workspace, PlayerGui, SoundService,
   Lighting and ReplicatedStorage, bucketed by the child of the root (one level deeper under Dalbit, DalbitContext, DalbitDistrict,
   DalbitFood and DalbitLifts), per frame. Buckets that scripts own: `W:<ClientFolder>` (TableDetail), `PG:*` (HUDs).
   Everything else added in Workspace is server replication (streaming). The counters are cheap (a parent walk and a table
   increment, bucket names cached) but they run for every streamed instance; a 70k-part stream-in is the
   run's worst case for the counter itself.
5. **Car and door transitions**: the client probe stamps `Riding`, `Loading` and `DoorState` changes with os.clock and
   GetServerTimeNow; the server probe stamps them with GetServerTimeNow (the authoritative landing numbers) and makes a second
   stream request at each ride's destination.

### What the runner cannot measure (be explicit in the results)

- **Handler cost of per-instance signals.** Mixer.take, PlaceClient (workspace.DescendantAdded), CityLights.add, ClubShake/RaveRig/
  DanceHud `take`, SkyCeilingGlow.addGardenLight, FoodClient `stale` and the CollectionService added-signals run once per
  streamed instance and leave nothing to count. The `task` and RunService stand-ins do not reach `Signal:Connect` of instance
  events. Their combined cost shows only as engine-side frame excess ("no single script") during stream-in. Telling them apart
  needs the ablation below.
- **Engine work.** Streaming decode, mesh/texture/clothing loading for NPCs, physics, replication and render time. A frame with no
  attributed script is this, or a handler above.
- **When the server's own stream request completed.** `Lifts.streamRiders` discards it inside a pcall. The server probe's second
  request at the same point returns no earlier than that, and the Landing flag tells the rest: no Landing means complete before
  RideEnd; a Landing shorter than Kit.Lifts.ArrivalLoadMax means complete during it; a Landing of ArrivalLoadMax means the doors
  opened without completion.
- **Waits that do not go through `task.wait`.** `WaitForChild`, `Signal:Wait()` and `event:Wait()` yield without closing the
  thread's segment, so a segment that contains one includes the waiting. Mostly start-up; a load segment can be inflated by it.
- **Frame assignment.** The frame marker is a First-priority render-step bind. Whether plain `RenderStepped:Connect` callbacks
  run before or after it is unverified, so RenderStepped work may be booked to the frame before the gap it caused. If the long
  frames' owners in windows A and B look consistently one frame off, move the marker in `AL.start` to a `RenderStepped:Connect`
  and run again.
- **The probe's own cost.** The `DescendantAdded` and `DescendantRemoving` counters are timed and reported as the script
  `__probe`; subtract that row from a stream-in frame's excess before calling the rest engine work. The frame marker and the
  car-attribute stamps are small and not timed.
- **Frame times above the cap.** Studio caps frames, so gaps clip; a long gap still marks the frame.
- **GPU time** (RenderGPUFrameTime reads 0 in Studio).
- **Probe overhead.** The stand-ins add a clock read per timed call and one table write per created instance. The
  absolute numbers are a little higher than an unpatched run; the ranking is the point.
- **Anything in a script that does not read RunService through game:GetService("RunService")**: those scripts are
  timed through `task` and `Instance` only (E3 prints the substitution count).
- **Ablation (not part of the single run)**: to separate a handler's cost, disable one script in Edit (`Enabled = false`) and
  repeat; not scripted here.
