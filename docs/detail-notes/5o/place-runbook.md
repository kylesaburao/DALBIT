# 5o place runbook (b1's place work after 6a)

The ordered steps that put phase 5o into the place DALBIT (placeId `104997607967276`) and gate it. Written offline
(step G). The expected numbers are b1's real build in Studio (TestPlace2, from the 5o worktree, 2026-10-30), with
the offline mock's where no Studio number exists ("offline"). Every Studio step names its call: `execute_luau`
(datamodel Edit unless stated), `start_stop_play`, `screen_capture`, `character_navigation`, `user_keyboard_input`.
A gate script runs by passing its file's whole text to `execute_luau`.

The build module is `ServerStorage.DalbitContext.Build5o` (`studio/context/Build5o.luau`, header). Each Studio call
below stays short and nothing runs long without a yield (the user's rule): Build5o yields after every chunk, write
and chunk's worth of counted parts, and the long builds run as spawned jobs that the next calls poll. **The joints
and coplanar gates never run in Studio**: they run offline on the constructors (step 7.2).

## 0. Preconditions (stop if one fails)

1. **6a is on main** (`git log origin/main` shows 6a's commit; `ServerScriptService.DalbitNpcs` is mapped).
2. **main merged into 5o**, then **5o-peds** (b4) and any later `5o-*` branches merged into 5o, conflicts resolved by
   the notes (`5o-notes.md`: take 5o's `Lifts.luau` and `Kit.Lifts`, add 6a's `Kit.Npc` and DalbitNpcs, drop `LiftStub`
   and its project node; keep both sides of `Context.Finish` and `default.project.json`).
3. Offline, on the merged tree (each must print its PASS line or exit 0):
   - `cd studio/context && python3 context_plan.py` (checks PASS), `python3 district_plan.py` (checks PASS, check F's
     fall height), `python3 skygarden_plan.py` (checks PASS); each export re-run to a temp file and `cmp` against
     `ContextPlan.luau`, `DistrictPlan.luau`, `SkyGardenPlan.luau` (identical);
   - the offline tests in TOOLING "5o offline harnesses" (district, carmodel, the lifts' two, the joints tests);
   - the joints and coplanar gate offline on every 5o build (b2's harness, step 7.2): 0 offenders;
   - `luau-compile --null` on every `.luau` under `studio/`.
4. **5o merged into main** (b1, fast-forward where it can), so Rojo writes it into the place.
5. **Rojo synced**: `curl -s localhost:34872/api/rojo` answers, and `ServerStorage.__Rojo_SessionLock.Value` is set
   (`execute_luau`: `return game.ServerStorage.__Rojo_SessionLock.Value ~= nil`). If not: `ROJO CONNECT NEEDED` to the
   director.
6. **Leftovers Rojo does not delete** (it never deletes what it doesn't map), with the user's yes: 6a's stub
   `ReplicatedStorage.DalbitLifts.LiftStub`. Then `ReplicatedStorage.DalbitLifts` holds only `LiftClient`, and
   `ServerScriptService.DalbitLifts` holds `Lifts`, `Dispatch`, `LiftBuild`, `LiftServer`:
   ```lua
   local a, b = {}, {}
   for _, c in game.ReplicatedStorage.DalbitLifts:GetChildren() do table.insert(a, c.Name) end
   for _, c in game.ServerScriptService.DalbitLifts:GetChildren() do table.insert(b, c.Name) end
   return table.concat(a, ",") .. " | " .. table.concat(b, ",")
   ```
7. **A fresh Studio session after the sync.** The constructors require the live `DalbitBuild.Kit` (and `Build.Core`,
   `Walls`, `Surfaces`, `Fitout`, `Furniture`, `Props`), cached for the Edit session, so nothing may have required them
   before the sync. Check:
   ```lua
   _G.B5 = require(game.ServerStorage.DalbitContext:Clone().Build5o)
   return _G.B5.kitFresh()   -- "fresh"; else the user saves, closes and reopens the place
   ```
8. `list_roblox_studios`, pick DALBIT by placeId; `get_studio_state` is Edit. b1 holds the place (no other writer).

## 1. Snapshots and locks at the start

```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.Dalbit.Building, false)   -- must equal main's studio/snapshots/building.sums byte for byte
```
```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.DalbitContext, true)      -- must equal main's studio/snapshots/context.sums
```
Then the locks gate on the defaults (`studio/gates/locks.luau`, no `_G.gateRoots`): note the Building's structural
count (main's last record: 5,745) and the Context's (8,794). `return workspace:FindFirstChild("DalbitDistrict")` is nil.

## 2. The Building rebuild (the lift leaves are no longer structural)

`Build/Core.luau` leaves each lift door leaf out of `Kit.structural`; the LiftDoor leaves' geometry is unchanged.
Snapshot lines carry no `Locked` and no attributes, so the rebuilt rows must equal the live rows exactly; only the
locks count moves: **24 fewer structural parts** (2 lobby walls x 3 doors x 2 leaves on each of 150 and 151). A row
difference means something else changed: stop and diff. By TOOLING "Build the fit-out in place", in
`Build.building`'s order, one call per group, each from a fresh clone:
```lua
local c = game.ServerStorage.DalbitBuild:Clone(); _G.bClone = c
local root = Instance.new("Folder"); root.Name = "Building_Kit"; root.Parent = workspace.Dalbit
local Build = require(c.Build)
for _, name in Build.SYSTEMS do Build.system(root, name); task.wait() end
return #root:GetChildren()
```
```lua
local Build, root = require(_G.bClone.Build), workspace.Dalbit.Building_Kit
for _, z in Build.ZONES do Build.zone(root, z[1], z[2]); task.wait() end
Build.sizzle(root)
return "zones"
```
```lua
local Build, root = require(_G.bClone.Build), workspace.Dalbit.Building_Kit
for _, z in Build.PROPS do Build.props(root, z[1], z[2]); task.wait() end
Build.motion(root)
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.diff(workspace.Dalbit.Building, root, false)   -- "rows changed 0 removed 0 added 0"
```
Swap (two Buildings must never stand together through a gate):
```lua
local old = workspace.Dalbit.Building
old.Name = "Building_Pre5o"; old.Parent = game.ServerStorage
workspace.Dalbit.Building_Kit.Name = "Building"
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.Dalbit.Building, false)   -- equal to building.sums
```
Locks gate (defaults): the Building's structural count is step 1's less 24, all locked and anchored; 0 non-structural
locked.

## 3. The context rebuild (full-height towers, the reach band, the bare JunctionAbove)

```lua
_G.ctx = Instance.new("Folder")
return _G.B5.spawn("context", _G.ctx)
```
Poll until it reads `done` (if it never moves past `running` with 0 parts, spawned threads do not outlive an
`execute_luau` call here: run `return _G.B5.context(_G.ctx)` instead, one call):
```lua
return _G.B5.status("context")
```
Expected: **19,904 parts** (Studio, 1.2 s), 0 lights, all structural but the taxis' 136, 0 unanchored. Then:
```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
_G.ctxRows = S.rows(_G.ctx, true)
return _G.B5.swap("context", _G.ctx)   -- the old context to ServerStorage.DalbitContext_Pre5o, the new one in place
```
```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.DalbitContext, true) == _G.ctxRows   -- true: the swap moved every part
```
The Building's rows stay equal to building.sums (re-run step 2's last rows call).

## 4. The district

```lua
_G.dist = Instance.new("Folder")
return _G.B5.spawn("district", _G.dist)
```
Poll `return _G.B5.status("district")`. Expected: **71,634 parts, 423 lights, 58,817 structural** (Studio, 4.2 s;
world Y -2015 to -1871), 77 seats, 2 scripts (CarMotion and StreetSound, cloned enabled), 63 audio players
(offline), 0 unanchored; no warnings
(District warns when Shophouse, Traffic or DistrictSound fails to load: read `get_console_output`). The walkers are
5o-peds' runtime bodies, not in this count.
```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
_G.distRows = S.rows(_G.dist, true)
return _G.B5.swap("district", _G.dist)   -- Workspace.DalbitDistrict (no backup on the first build)
```
```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.DalbitDistrict, true) == _G.distRows
```

## 5. The Sky Garden (after the context: it goes into the new Workspace.DalbitContext)

```lua
_G.sg = Instance.new("Folder")
return _G.B5.garden(_G.sg)   -- small enough for one call
```
Expected: **7,073 parts, 30 lights** (Studio, 0.4 s), 2,866 structural, 16 seats, 4 audio players (offline), 0
unanchored. The jeongja's roof stands on its posts (it was built at y 13 before 3bcd866).
```lua
return _G.B5.swap("garden", _G.sg)   -- Workspace.DalbitContext.SkyGarden
```
The lift lobbies resolve where Kit.Lifts expects them:
```lua
local Kit = require(game.ServerStorage.DalbitBuild.Kit)
local out = {}
for key, f in Kit.Lifts.Floors do
  local n = workspace.Dalbit.Building
  for _, s in string.split(f.lobby, ".") do n = n and n:FindFirstChild(s) end
  if not n then n = workspace; for _, s in string.split(f.lobby, ".") do n = n and n:FindFirstChild(s) end end
  table.insert(out, key .. " " .. tostring(n ~= nil))
end
return table.concat(out, ", ")   -- G, 150, 151 and 181 all true
```

## 6. Settings

```lua
return _G.B5.settings()   -- "FallenPartsDestroyHeight -2040 (ContextPlan.FALL_Z -2040)"
```
If it reports a refusal, the user sets Workspace.FallenPartsDestroyHeight to -2040 in Properties. The user reads
`Workspace.StreamingTargetRadius` and `StreamingMinRadius` from Properties (execute_luau reads only
StreamingEnabled) for the record: 5o-peds gives a walker a body inside StreamingTargetRadius plus its margin.

## 7. Gates in Edit

1. **Locks** (`studio/gates/locks.luau`) with
   `_G.gateRoots = { workspace.Dalbit.Building, workspace.DalbitContext, workspace.DalbitDistrict }` set in the same
   call before the gate's text (it is fast on all three). Expected (Studio, TestPlace2): Building 5,721 structural and
   44,630 not; Context 22,634 and 4,343 (the garden's included); District 58,817 and 12,817; every structural part
   locked and anchored; 0 non-structural locked. `Workspace.DalbitLifts`
   is left out on purpose: nothing in it is structural (LiftBuild), and the gate fails a root with no structural part;
   it exists only in Play.
2. **Joints and coplanar: offline only, never in Studio** (the user's rule: a long non-yielding run). b2's harness
   builds each 5o family on the mock and runs `studio/gates/joints.luau` on it:
   `python3 <b2's scratchpad>/h/gate5o.py <repo> own|skyline|traffic|lifts|garden|district`, one family per run, on
   the tree merged into main. Expected 0 offenders for each (EXEMPT keeps Person and Giwa out of joint pairing only,
   main e0135d6). The harness lives in b2's session scratchpad
   (`/private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3429d6c0-d70e-4251-a8ca-49ce7756dbf8/scratchpad/h/`)
   until it moves into `studio/gates/tests/` (TOOLING).
3. **Clearances** (`studio/gates/clearances.luau`, default root): the Building's lines as main's last run (nothing
   in the Building's geometry moved). The district has no clearances gate; its widths are district_plan.py's checks.
4. **Snapshot rows to new files**, each the exact return written byte for byte, then `cmp`:
   - `studio/snapshots/district.sums`: `S.rows(workspace.DalbitDistrict, true)` (a row per block, edge, street, node,
     deck span, stair, the podium, Traffic and the sound models);
   - `studio/snapshots/skygarden.sums`: `S.rows(workspace.DalbitContext.SkyGarden, true)` (a row per sub-model);
   - `studio/snapshots/context.sums` retaken: `S.rows(workspace.DalbitContext, true)`; its `SkyGarden` row equals
     skygarden.sums' total row;
   - `building.sums` and `vertical-slice.sums` unchanged.
   `Snapshot.rows` and `Snapshot.diff` do not yield: on the district (about 72k parts) and in step 2's diff of two
   Buildings they are the longest single runs left in Studio. If one runs long against the user's rule (no long
   non-yielding run), take the rows per top-level model with a `task.wait()` between, and leave the whole-root rows
   to the file comparison.
5. **Part total** against the cap (about 250,000): Building + DalbitContext + DalbitDistrict. Studio (TestPlace2):
   50,351 + 26,977 (19,904 and the garden's 7,073) + 71,634 = **148,962**.
   ```lua
   local n = 0
   for _, r in { workspace.Dalbit.Building, workspace.DalbitContext, workspace.DalbitDistrict } do
     for _, d in r:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
   end
   return n
   ```

## 8. Studio-only visual checks (Edit; the step agents' list)

Move the editor camera first, wait, then capture at the same position (TOOLING, phase 5b: local lights render from
the editor camera): `workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, target); task.wait(2.5)`, then
`screen_capture` with the same camera. World = (plan x, GROUND_Z + z, -plan y) on the ground (GROUND_Z -2000);
(plan x, z, -plan y) elsewhere. Each is a look for b1 and the director, kept as a capture only where it shows a fault.
1. **Car wedge slopes**: the six car types' nose and tail wedges slope the right way (Traffic, parked at t = 0).
2. **Awnings**: the shophouse awnings' pitch and their ends against the facades.
3. **Sign legibility**: Korean over English on the brass, painted and fabric signs at street distance; the few
   backlit boxes (about one shop in four) at Kit.Glow.
4. **Glass behind glass in the shops**: Roblox draws no transparent part behind a Glass part (TOOLING): the six
   enterable shops' fridges, cases and goods seen through the shopfront glass.
5. **The noodle steam**: the noodle bar (plan about (450, -84)) steam's look.
6. **The jeongja roof**: the hips, the giwa rows and the apex cap (Sky Garden, plan (136, 56)).
7. **The lobby pavilions against each tower's face**: the six near towers' street lobbies (NW, NE-a, NE-b on their
   south faces, E on its west face, SE and SW on their north faces) meet their tower's face flush.
8. **Dragon Garden's crown posts and spine collars** (SE, plan centre (420, -470)): the posts and collars land on
   their rings.
9. **DistrictPlan's source loads** (about 270 KB):
   `return #game.ServerStorage.DalbitContext.DistrictPlan.Source` equals the file's bytes (`wc -c
   studio/context/DistrictPlan.luau`), and step 4's build ran from it.
10. **The sound and the day-night tags are built** (one call; counts from the offline mock of 5o-atmos2): in
    `DalbitDistrict`, 43 Atomic `Sound_Traffic_<i>_<j>` / `Sound_Walla_<i>_<j>` models, each with one AudioPlayer
    (`StreetTraffic` or `StreetWalla`, Volume 0.3) and 725 carriers in all; 20 `Crossing_<node>` models, each a
    `Crossing` player (Looping and AutoPlay false) and 116 carriers in all tagged `DalbitCrossing` with Node and Phase;
    `Traffic.StreetSound` Enabled with HumAsset1, HumAsset2 and CrossingTag. In `DalbitContext.SkyGarden`: `Sound_Wind`
    (`Wind`), `Sound_Water` (`GardenWater`), `Sound_Garden` (`Birds`, `Insects`, `BirdsFader`, `InsectsFader` at
    Volume 1, tagged `DayNight`, Sound "day" / "night", FadeS 8).
11. **The DayNight tags by group** (`CollectionService:GetTagged("DayNight")`, by part name and OnAt): street, by
    kind: LampLens 382, StallLamp 4, ShelterLight 1; all day, OnAt 0: SignLight 245, ShopGlow 433, CeilingGlow 20,
    LobbyGlow 6, CanopyGlow 2 (Shophouse) and DownlightGlow 10, CoolerGlow 2, Lantern 5, LampHead 1, HoodGlow 1,
    CaseGlow 1 (the shops); garden, by kind: BollardLens 15, StepLight 6, Lantern 4, Uplight 4; and the 2 faders.

## 9. Play, two players

Start a two-player local test: `start_stop_play` if the MCP can start more than one client; otherwise the user starts
Test > Clients and Servers with 2 players and b1 reads the server and clients through `execute_luau`
(datamodel Server or Client). In the server, first:
- `Workspace.DalbitLifts` holds Lift1 to Lift6 and the landings of all four floors;
  `game.ReplicatedStorage.DalbitLifts.Config:GetAttribute("Floors")` is `"G,150,151,181"`.
- **The pathfinding walk** (`studio/gates/pathfinding.luau`, datamodel Server), with every swing door held open first
  (the ECLIPSE flush door, both UMBRA bookcases, the four restroom doors), waiting `SWING_TIME` plus a margin:
  ```lua
  for _, s in workspace.Dalbit.Building:GetDescendants() do
    if s:IsA("Script") and s.Name == "DoorSwing" then s.Parent:SetAttribute("HoldOpen", true) end
  end
  task.wait(require(game.ServerStorage.DalbitBuild:Clone().Kit).Detail.SWING_TIME + 1)
  return "held"
  ```
  The results as main's last run (the lift leaves stand shut and collide while a car is away, as before).

The checks (each: the call, then the server's attributes `ReplicatedStorage.DalbitLifts.Cars.<car>` Floor, DoorState,
Calls and the characters' root Y read back):
1. **A ride from every floor to every floor**: G, 150, 151, 181, each to the other three (12 rides). Walk a player to a
   bank's call panel (`character_navigation`), press its prompt (`user_keyboard_input` E), wait for a car's DoorState
   Open, walk in, choose the floor on the HUD (`user_mouse_input`, or from the client:
   `game.ReplicatedStorage.DalbitLifts.LiftRequest:FireServer(car, "Floor", key)`). Pass: the doors shut, the counter
   runs (RideFar 9 s; RideNear 4 s for 150 and 151), the chime, the doors open at the destination, the rider's root Y
   is the destination's floor plus the same height above it, the HUD's floor reads the destination. TestPlace2:
   151 to 181 lands flush (the root at 696 on the 692.2 floor); 181 to G about 9 s, the root at -1996, doors open.
2. **Shared rides**: both players in one car, one picks a floor; both arrive together. A second call from the other
   bank's panel sends that bank's car.
3. **The door reopen**: a player standing in the door line while it closes: DoorState goes back to Opening, at most
   ReopenLimit times per closing.
4. **The HUD only inside**: the player attribute LiftCar is set only while the root is in a Cab, and the HUD shows
   only then (the client's PlayerGui), on both players (seen in TestPlace2 with one player).
5. **NPC tickets** (6a): house parties ride up from G (arrive with from) and open at their floor; departing parties
   ride down to G and walk out at the street (5o-peds' StreetGuests); no party stuck past its timeout + OpenHold.
6. **The street and the garden**: a player rides to G and walks out of the G hall onto the plaza, crosses at a signal
   and climbs to the +24 deck; another rides to 181 and walks the axis walk to the jeongja's stepping stones and the
   observation deck. On the client, the district's and the garden's models stream in near the player
   (`ModelStreamingMode` Atomic), the skyline stays (Persistent). Nobody is removed at the street
   (FallenPartsDestroyHeight). The cars move and the signals change on the clients; the walkers get bodies near the
   players.
7. **Console**: no errors from DalbitLifts, the district's client scripts, DalbitStreets or DalbitNpcs
   (`get_console_output`); the known `rbxassetid://203785492` lines are Studio's.

**Sound and sky (checks 8 and 9).** The Play agent cannot hear: each check reads the state with `execute_luau`
(datamodel Client, player 1, unless marked Server); its "listen" line is for the user's Play review. They need the
district and the garden built from a tree with 5o-atmos2 merged (step 8, items 10 and 11 pass). Move the player
with `game.Players.LocalPlayer.Character:PivotTo(CFrame.new(x, y + 4, z))` at the world point, then wait 3 s for
streaming. World = (plan x, -2000 + z, -plan y) on the ground, (plan x, 692.2 + z, -plan y) in the garden. Where a
level matters, paste this probe into the call (docs/ops/gates.md "Audio checks", at the head, where the place's
listener is): the mean RmsLevel over 2 s, the client copies of the
players named in `mute` under `root` at Volume 0 meanwhile (nothing replicates):
```lua
local function level(root, mute)
  local saved = {}
  for _, d in root:GetDescendants() do
    if d:IsA("AudioPlayer") and table.find(mute, d.Name) then saved[d] = d.Volume; d.Volume = 0 end
  end
  local head = game.Players.LocalPlayer.Character.Head
  local l, a, w = Instance.new("AudioListener"), Instance.new("AudioAnalyzer"), Instance.new("Wire")
  l.Parent = head; a.Parent = head; w.SourceInstance = l; w.TargetInstance = a; w.Parent = a
  task.wait(0.5)
  local sum = 0
  for _ = 1, 20 do task.wait(0.1); sum += a.RmsLevel end
  l:Destroy(); a:Destroy()
  for p, v in saved do p.Volume = v end
  return sum / 20
end
```
A staff sky jump: `game.ReplicatedStorage.SkySync.Request:FireServer("Cue", cue)` (the sky panel's remote). If
`SkySync:GetAttribute("Cue")` is not `cue` 1 s later (Studio's test players have negative UserIds, so
`LocalPlayer:GetAttribute("SkyStaff")` stays unset), set it on the Server: `SkySync:SetAttribute("Cue", cue)`. Wait
30 s after a jump (the sky eases 20 s, the garden's faders 8 s more).

8. **Sound.**
   1. *Cells stream.* On the boulevard's north sidewalk, plan (200, -154): fewer than 43 `Sound_Traffic_*` /
      `Sound_Walla_*` models are present, each player IsPlaying at its Edit Volume, every Wire in them with both
      SourceInstance and TargetInstance set. Move to plan (900, 700) and recount. Pass: the set changes, no Wire
      lacks an end, no Wire or audio warning in `get_console_output`.
   2. *Traffic and walla by place.* `level(workspace.DalbitDistrict, {"StreetWalla", "Hum1", "Hum2", "Crossing"})`
      (traffic) and `{"StreetTraffic", "Hum1", "Hum2", "Crossing"}` (walla) at the sidewalk and on the stone plaza at
      plan (150, -20), over 120 studs (Traffic's far) from every street's centre line. Pass: traffic at the plaza under
      half the sidewalk's; walla over 0 at both, at the sunken market's floor (170, -87, z -14) and the transit stop
      (38, -149). Listen: the traffic bed along the street fading off it; no seam between cells.
   3. *Crossing beeps.* At plan (120, -160), node BVxSS's north curb: `local T = workspace.DalbitDistrict.Traffic`,
      `SIG = require(T.CarModel).signals(require(T.DistrictPlan))`,
      `ph = SIG.phases[c:GetAttribute("Phase")]` for a carrier `c` of `Crossing_BVxSS`; every 0.05 s from 2 s
      before that phase's start to 2 s after its amber (about 22 s)
      read `require(T.CarModel).phase(SIG, SIG.offsets.BVxSS, ph, workspace:GetServerTimeNow())` and
      `Crossing_BVxSS.Crossing`'s IsPlaying and TimePosition; a start is IsPlaying turning true or TimePosition
      dropping. Pass: no start in "red"; 12 ± 1 in "green" (one a CrossingSteady, 1 s), 12 ± 1 in "amber" (2 x
      TRAFFIC.flash_hz a second for 6 s); player 2 the same in the same cycle. Listen: the stand-in tone, its 0.8 s
      against the flash's 0.5 s beat.
   4. *Car hums.* `Traffic.StreetSound.Hum1` and `Hum2` IsPlaying, Looping, at the HumVolume1 / HumVolume2
      attributes; a `HumEmitter` on the PrimaryPart of each of the 40 car models (those with a Loop attribute), and
      some of their positions move over 1 s. On the sidewalk, `level(workspace.DalbitDistrict, {"StreetTraffic",
      "StreetWalla", "Crossing"})` 10 times. Pass: the largest over twice the smallest, as cars pass. Listen: a hum
      with each car, the two takes, none from far cars.
   5. *Wind and water.* `SkyGarden.Sound_Wind.Wind` and `Sound_Water.GardenWater` IsPlaying (0.4, 0.2). Pass: on the
      deck, plan (20, 120), `level(workspace.DalbitContext.SkyGarden, {"GardenWater", "Birds", "Insects"})` over 0;
      beside the pool, plan (124, 88), `{"Wind", "Birds", "Insects"}` over 0. Listen: wind on the deck, water by the
      pool and the stones.
   6. *Birds by day, insects by night.* On the deck, `Sound_Garden.BirdsFader` and `InsectsFader` Volume against
      `game.Lighting.ClockTime`: Birds 1 and Insects 0 from 6 (Sun.rise) to 18 (Sun.set), the reverse otherwise.
      Jump to "Night" (to "Noon" first if ClockTime is 18 or more or under 6), reading both every 2 s for 30 s, then
      to "Noon" the same. Pass: each eases through values
      between 0 and 1 to Birds 0 and Insects 1 at ClockTime 19.25, then back at 12. Stay at Noon for check 9.
   7. *Lift hum and chime.* Inside a car (check 1), one call: the probe's listener and analyzer, then
      `LiftRequest:FireServer(car, "Floor", key)`, then every 0.1 s for 25 s the Riding attribute of
      `ReplicatedStorage.DalbitLifts.Cars[car]`,
      `workspace.DalbitLifts[car].Cab.Hum.IsPlaying`, `.Chime.IsPlaying` and RmsLevel. Pass: Hum plays while Riding
      (its first 0.2 s aside) and never else; Chime plays within 0.5 s of Riding ending; the level riding is above
      the second before. If the client never sees Hum play, read it on the Server. Listen: the chime against
      LiftDing.
9. **Day and night lights (DayNight, SkyLit).** Each reading is this call, which returns each tagged part's name with
   "ok" when its state matches SkyLit's at this ClockTime (a part with a light: the light's Enabled; one without:
   Neon), else "WRONG":
   ```lua
   local RS = game.ReplicatedStorage
   local v = require(RS.DalbitSky.SkyRead)(RS.SkySync)
   local DN, hours, t = v.DayNight, require(RS.DalbitSky.SkyLit)(v.Sun), game.Lighting.ClockTime
   local n = {}
   for _, p in game:GetService("CollectionService"):GetTagged(DN.tag) do
     if p:IsA("BasePart") then
       local l = p:FindFirstChildWhichIsA("Light")
       local at = p:GetAttribute(DN.attribute) or (l and DN.kinds[l.Name])
       local on = if l then l.Enabled else p.Material == Enum.Material.Neon
       local k = p.Name .. (hours.lit(at, t) == on and " ok" or " WRONG")
       n[k] = (n[k] or 0) + 1
     end
   end
   local s = {}
   for k, c in n do table.insert(s, k .. " " .. c) end
   return string.format("ClockTime %.2f: ", t) .. table.concat(s, ", ")
   ```
   1. *Street at Noon* (the sidewalk, then the plaza). Pass: no WRONG; LampLens, StallLamp and ShelterLight off, a
      LampLens's Material `DN.Off.Material` (Glass) and Color `DN.Off.Color`; the all-day parts (OnAt 0: SignLight,
      ShopGlow, the lobbies, the hall, the canopy, the shops) on. Look: the lenses dark, the shops lit.
   2. *Street at Night* (jump to "Night", 30 s). Pass: no WRONG; everything on, a LampLens Neon in its own colour.
   3. *Garden arriving at Night*: only now move to the deck, plan (20, 120), so its parts stream in after the jump.
      Pass: BollardLens, StepLight, Lantern and Uplight on at once, no WRONG. Then jump to "Noon": all four off.
   4. *Back to the cycle*: jump to "Cycle". Pass: `SkySync` Cue "Cycle", ClockTime differs between two reads 5 s
      apart, and the reading has no WRONG.

After Play, the Edit rows of the Building, the Context and the District are unchanged (step 7.4's returns).

## 10. Showcase captures

Save each by copying the file `screen_capture` names into `docs/context-captures/5o/` (TOOLING "Saving a capture"),
with its camera in the record:
1. **The street**: Dalbit's plaza from the boulevard's north sidewalk toward the G hall and the canopy, at eye height.
2. **A tower base**: E's lobby pavilion on its west face, with the deck bridge to it.
3. **The Sky Garden**: from the observation deck's south end over the pool and the jeongja toward the core, at dusk.
4. **The HUD**: in Play, inside a car on a ride (the panel, the counter running).

## 11. Close

1. Delete the backups once the gates pass (the builder's standing yes for its own backups): `Building_Pre5o`,
   `DalbitContext_Pre5o`, and `DalbitDistrict_Pre5o` / `SkyGarden_Pre5o` if a rebuild made them.
2. Commit the `.sums` files; fill the TBDs in README sections 17, 18, 20 to 26, HANDOFF, DECISIONS (5o) and ROADMAP
   with the place's numbers.
3. Tell the user to save the place.
