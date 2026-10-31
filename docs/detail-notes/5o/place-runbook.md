# 5o place runbook (b1's place work after 6a)

The ordered steps that put phase 5o into the place DALBIT (placeId `104997607967276`) and gate it. Written offline
(step G) and run in DALBIT on 2026-10-30 (main 5820ad6). The expected numbers are DALBIT's, as measured; b1's
TestPlace2 build (5o-28) is the earlier record, and the offline mock's stand where no Studio number exists
("offline"). Every Studio step names its call: `execute_luau`
(datamodel Edit unless stated), `start_stop_play`, `screen_capture`, `character_navigation`, `user_keyboard_input`.
A gate script runs by passing its file's whole text to `execute_luau`.

The build module is `ServerStorage.DalbitContext.Build5o` (`studio/context/Build5o.luau`, header). Each Studio call
below stays short and nothing runs long without a yield (the user's rule): Build5o yields after every chunk, write
and chunk's worth of counted parts, and the long builds run as spawned jobs that the next calls poll. **The gate is
lean** (brief 15 §5 and the user's later cut): the builds run with no errors, the locks gate, the Building's joints
and coplanar gate offline, one short Play run and three captures. No snapshot rows, `.sums`, row diffs, spot checks
or look lists. **Time box: 30 to 45 minutes in DALBIT; any debugging over 15 minutes stops and goes to the
director.**

## 1. Preconditions (stop if one fails)

1. **6a is on main** (`git log origin/main` shows 6a's commit; `ServerScriptService.DalbitNpcs` is mapped).
2. **main merged into 5o**, then **5o-peds** (b4) and any later `5o-*` branches merged into 5o, conflicts resolved by
   the notes (`5o-notes.md`: take 5o's `Lifts.luau` and `Kit.Lifts`, add 6a's `Kit.Npc` and DalbitNpcs, drop `LiftStub`
   and its project node; keep both sides of `Context.Finish` and `default.project.json`).
3. Offline, on the merged tree (each must print its PASS line or exit 0):
   - `cd studio/context && python3 context_plan.py` (checks PASS), `python3 district_plan.py` (checks PASS, check F's
     fall height), `python3 skygarden_plan.py` (checks PASS); each export re-run to a temp file and `cmp` against
     `ContextPlan.luau`, `DistrictPlan.luau`, `SkyGardenPlan.luau` (identical);
   - the offline tests in TOOLING "5o offline harnesses" (district, carmodel, the lifts' two, the joints tests);
   - `luau-compile --null` on every `.luau` under `studio/`.
4. **5o merged into main** (b1, fast-forward where it can), so Rojo writes it into the place.
5. **Rojo synced**: `curl -s localhost:34872/api/rojo` answers, and `ServerStorage.__Rojo_SessionLock.Value` is set
   (`execute_luau`: `return game.ServerStorage.__Rojo_SessionLock.Value ~= nil`). If not: `ROJO CONNECT NEEDED` to the
   director.
6. **Leftovers Rojo does not delete** (it never deletes what it doesn't map), with the user's yes: 6a's stub
   `ReplicatedStorage.DalbitLifts.LiftStub`. Then `ReplicatedStorage.DalbitLifts` holds only `LiftClient` and `Rumble`, and
   `ServerScriptService.DalbitLifts` holds `Lifts`, `Dispatch`, `LiftBuild`, `LiftServer`:
   ```lua
   local a, b = {}, {}
   for _, c in game.ReplicatedStorage.DalbitLifts:GetChildren() do table.insert(a, c.Name) end
   for _, c in game.ServerScriptService.DalbitLifts:GetChildren() do table.insert(b, c.Name) end
   return table.concat(a, ",") .. " | " .. table.concat(b, ",")
   ```
7. **A fresh tree after the sync.** `require` caches a module per instance for the Edit session, so the build runs
   from clones of `DalbitBuild` and `DalbitContext` held together in one Folder: the constructors build with the
   `DalbitBuild` beside their `DalbitContext` (`BuildRoot`), here the clone. Make it, and make a new one after any
   later sync:
   ```lua
   local tmp = Instance.new("Folder")
   game.ServerStorage.DalbitBuild:Clone().Parent = tmp
   game.ServerStorage.DalbitContext:Clone().Parent = tmp
   _G.B5tree = tmp
   _G.B5 = require(tmp.DalbitContext.Build5o)
   return _G.B5.kit()   -- "fresh clone Folder.DalbitBuild"
   ```
8. `list_roblox_studios`, pick DALBIT by placeId; `get_studio_state` is Edit. b1 holds the place (no other writer).

## 2. Build and swap: the Building, the context, the district and the Sky Garden

In this order, each build from the fresh tree (§1.7), each swap before the next build.

### The Building (the lift leaves are no longer structural)

`Build/Core.luau` leaves each lift door leaf out of `Kit.structural`; the LiftDoor leaves' geometry is unchanged.
5o changes the Building: the 24 LiftDoor leaves (2 lobby walls x 3 doors x 2 leaves on each of 150 and 151) are
unlocked, not Structural, tagged and given attributes. By TOOLING "Build the fit-out in place", in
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
return #root:GetChildren()
```
Swap (two Buildings must never stand together through a gate):
```lua
local old = workspace.Dalbit.Building
old.Name = "Building_Pre5o"; old.Parent = game.ServerStorage
workspace.Dalbit.Building_Kit.Name = "Building"
return workspace.Dalbit.Building:GetFullName()
```

### The context (full-height towers, the reach band, the bare JunctionAbove)

```lua
_G.ctx = Instance.new("Folder")
return _G.B5.spawn("context", _G.ctx)
```
Poll until it reads `done` (if it never moves past `running` with 0 parts, spawned threads do not outlive an
`execute_luau` call here: run `return _G.B5.context(_G.ctx)` instead, one call):
```lua
return _G.B5.status("context")
```
Expected: no errors, 0 lights, all structural but the taxis' 136, 0 unanchored (Studio, 1.2 s). Then:
```lua
return _G.B5.swap("context", _G.ctx)   -- the old context to ServerStorage.DalbitContext_Pre5o, the new one in place
```

### The district

```lua
_G.dist = Instance.new("Folder")
return _G.B5.spawn("district", _G.dist)
```
Poll `return _G.B5.status("district")`. Expected: **about 70k parts** (DALBIT 69,914, 422 lights; world Y -2015 to
-1871), 78 seats, 63 audio players, 2 scripts (CarMotion and StreetSound, cloned enabled), 0 unanchored; no warnings
(District warns when Shophouse, Traffic or DistrictSound fails to load: read `get_console_output`). The walkers are
5o-peds' runtime bodies, not in this count.
```lua
return _G.B5.swap("district", _G.dist)   -- Workspace.DalbitDistrict (no backup on the first build)
```

### The Sky Garden (after the context: it goes into the new Workspace.DalbitContext)

```lua
_G.sg = Instance.new("Folder")
return _G.B5.garden(_G.sg)   -- small enough for one call
```
Expected: no errors, 7,073 parts, 30 lights, 16 seats, 0 unanchored (Studio, 0.4 s); the Context then holds 27,088
parts with the garden, 20,015 without (TestPlace2).
```lua
return _G.B5.swap("garden", _G.sg)   -- Workspace.DalbitContext.SkyGarden
```

## 3. Settings

```lua
return _G.B5.settings()   -- "FallenPartsDestroyHeight -2040 (ContextPlan.FALL_Z -2040)"
```
If it reports a refusal, the user sets Workspace.FallenPartsDestroyHeight to -2040 in Properties. The user reads
`Workspace.StreamingTargetRadius` and `StreamingMinRadius` from Properties (execute_luau reads only
StreamingEnabled) for the record: 5o-peds gives a walker a body inside StreamingTargetRadius plus its margin.

## 4. The locks gate

`studio/gates/locks.luau` with
`_G.gateRoots = { workspace.Dalbit.Building, workspace.DalbitContext, workspace.DalbitDistrict }` set in the same call
before the gate's text (it is fast on all three). Pass: every structural part locked and anchored; 0 non-structural
locked. `Workspace.DalbitLifts` is left out on purpose: nothing in it is structural (LiftBuild), and the gate fails a
root with no structural part; it exists only in Play. Then the part counts per root against the cap (about 250,000;
DALBIT: Building 50,588, Context with the garden 27,088, District 69,914, **147,590** in all):
```lua
local out, n = {}, 0
for _, r in { workspace.Dalbit.Building, workspace.DalbitContext, workspace.DalbitDistrict } do
  local c = 0
  for _, d in r:GetDescendants() do if d:IsA("BasePart") then c += 1 end end
  table.insert(out, r.Name .. " " .. c); n += c
end
return table.concat(out, ", ") .. " = " .. n
```

## 5. The Building's joints and coplanar gate, offline

`studio/gates/joints.luau` on the Building's constructors, never in Studio (the user's rule: no long non-yielding
run), by b2's Building harness: `python3 /private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3429d6c0-d70e-4251-a8ca-49ce7756dbf8/scratchpad/h/gate_mock.py <repo>`
(about 15 s): 0 open. b2 ran it on origin/5o cda5aa6: joints 0 offenders, coplanar 0 overlaps. The district, the
towers and the Sky Garden are not gated.

## 6. Play: one short run on a Sonnet subagent

One local client (`start_stop_play`); the subagent reads the server and the client through `execute_luau`
(datamodel Server or Client). It checks `Workspace.DalbitLifts` holds Lift1 to Lift6 and `game.ReplicatedStorage.
DalbitLifts.Config:GetAttribute("Floors")` is `"G,150,151,181"`, then:
1. **The ride G, 181, 150, 151** with the HUD and the lift camera rumble. At each stop: walk the player to a bank's call
   panel (`character_navigation`), press its prompt (`user_keyboard_input` E), wait for a car's DoorState Open
   (`ReplicatedStorage.DalbitLifts.Cars.<car>`, attributes Floor and DoorState), walk in, choose the floor on the HUD
   (`user_mouse_input`, or from the client: `game.ReplicatedStorage.DalbitLifts.LiftRequest:FireServer(car, "Floor",
   key)`). Pass: the doors shut, the counter runs (RideFar 9 s; RideNear 4 s for 150 and 151) with the camera
   rumbling, the chime, the doors open at the destination, the HUD's floor reads the destination. The player attribute
   LiftCar is set, and the HUD shows, only while the root is in a Cab.
2. **The street at G and the garden at 181.** At G the player walks out of the G hall onto the plaza, crosses at a
   signal and climbs to the +24 deck; at 181 it walks the axis walk to the jeongja's stepping stones and the
   observation deck. Nobody is removed at the street (FallenPartsDestroyHeight); the cars move and the signals
   change.
3. **Console** (`get_console_output`): no errors from DalbitLifts, the district's client scripts, DalbitStreets or
   DalbitNpcs; the known `rbxassetid://203785492` lines are Studio's.

The 12-pair ride matrix, the per-item Studio looks, the two-player rides, the pathfinding walk and the sound and sky
checks are in `docs/ops/release-check.md` section 5.

## 7. Showcase captures

DALBIT's captures (2026-10-30) are in `docs/context-captures/5o/`: `5o-street-E-pavilion.jpg`, `5o-G-entrance-inside.jpg`,
`5o-skygarden-181.jpg` and `hud_dalbit.jpg`.

Save each by copying the file `screen_capture` names into `docs/context-captures/5o/` (TOOLING "Saving a capture"),
with its camera in the record:
1. **The street**: Dalbit's plaza from the boulevard's north sidewalk toward the G hall and the canopy, at eye height,
   a tower's base in frame.
2. **The Sky Garden**: from the observation deck's south end over the pool and the jeongja toward the core, at dusk.
3. **The HUD**: in Play, inside a car on a ride (the panel, the counter running).

## 8. Close

1. Delete the backups once the locks gate passes (the builder's standing yes for its own backups): `Building_Pre5o`,
   `DalbitContext_Pre5o`, and `DalbitDistrict_Pre5o` / `SkyGarden_Pre5o` if a rebuild made them.
2. Fill the TBDs in README sections 17, 18, 20 to 26, STATE, HANDOFF and DECISIONS (5o) with the place's part
   counts (done 2026-10-30, 5o-32); the director marks ROADMAP.
3. Tell the user to save the place.
