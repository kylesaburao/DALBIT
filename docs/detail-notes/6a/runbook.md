# Phase 6a Play runbook

Written offline by a helper for b4. It turns the 19-item Play checklist (`README.md`, "Play checklist") into
measurements. Nothing here has been run in Studio: the snippets were read against the code and syntax-checked with
`luau-analyze`, so expect to fix a typo or two on first paste. Every instance path, attribute and Kit key comes from the
code; where the code builds a path from Plan or Kit, the snippet does the same.

## 0. How to use it

- Tools: `list_roblox_studios` (placeId `104997607967276`), `get_studio_state`, `start_stop_play`,
  `execute_luau` (`datamodel_type` "Edit", "Server" or "Client"), `character_navigation` (Client only),
  `screen_capture`, `get_console_output`. Each snippet says which datamodel it runs in.
- A snippet marked "P first" needs the prelude P (section 3) pasted above it in the same call. `execute_luau` calls do not
  share locals. Keep P in a scratch file.
- Every check ends with `return table.concat(out, "\n")`, one line per measure: `PASS <id>: numbers` or
  `FAIL <id>: numbers`. A line starting `INFO` is a number with no verdict.
- Watchers write counters as attributes on `ServerStorage.RunbookLog` (a Folder made in Play only, gone when Play stops).
  Read it back with snippet Z (item 15). Client watchers write attributes on the local player.
- Life keeps its state (parties, servers, the host, the service queue) in locals, so a party's or server's state
  cannot be read. The snippets infer it from what the world shows: the bodies in `Workspace.DalbitHouse`, their
  seats, positions and playing animation tracks, the lift and door attributes, and the console.
- The model name is the look's name (HouseLookData), not the roster name. P rebuilds the roster-to-model map the way
  Life does (the k-th staff member in a uniform wears its k-th look).
- Never require `ServerScriptService.DalbitLifts.Lifts` from a snippet in Play. Its load recreates
  `ReplicatedStorage.DalbitLiftState` and would replace the live one if `execute_luau` has its own module cache. The
  other DalbitNpcs modules the snippets require are pure data or pure rules, safe to load a second time. Claims is
  the one registry among them: R1 tests whether `execute_luau` sees Life's copy (`claims shared` line). Where a
  snippet uses Claims it says what it does when the copy is not shared.
- Test actions on the test player's own character are allowed (teleport, sit, raise WalkSpeed, anchor). The only other
  writes are named where they occur: the swing doors' `HoldOpen` (item 5, restored in the same call), the item 16
  Building swap, and the item 17 lineup models. All vanish when Play stops.
- The 5o contract extension is not assumed: `Kit.Lifts.STREET` is unset today, so parties arrive and leave at the two
  floors of `Kit.Lifts.Floors`. If 5o sets it (a street floor and its attributes), re-read items 3 and 8 before running.
- A call that yields for more than about 90 s (T, G, V, S) may hit the tool's timeout. If it does, cut the loop count on
  its first lines; the verdict lines need no other change.
- Captures: one at a time (a hung `screen_capture` costs 5 minutes). For a lit view, move the Client camera first, wait
  2.5 s, then capture at the same position (TOOLING "Observed 2026-10-28"). Save each capture under
  `docs/detail-captures/6a-<name>.jpg` and send the path to the director as it is taken.

## 1. Running order

One planned Play run, about 50 minutes, with a Rojo-synced place and Studio in Edit mode before and after. The long
part is observation: HWA stays are 6 to 12 minutes and an itinerary of three venues can last about 35 minutes, so the
cross-floor items (8, 11, 15) need the run to be long. The player actions (4, 14, 19) are done while the watchers
run. A fast run (about 30 minutes) is possible: skip the soak in step 12 and report item 15's long-session half as open.

| Step | Mode | Time into run | What | Items |
|---|---|---|---|---|
| 1 | Edit | before Play | E1 scripts exist; E2 geometry; E3 approach points | preflight, 4, 5, 9 |
| 2 | Edit to Play | 0:00 | `start_stop_play(true)`; wait 90 s (staff and customers build at `SpawnGap` apart) | |
| 3 | Server | 1:30 | L (console), R1 (census), R2 (animation ids), Walla | 1, 2, 13, 15 |
| 4 | Server and Client | 3:00 | start the watchers W and WC; they run until Play stops | 3, 4, 7, 8, 9, 11, 15, 18 |
| 5 | Server | 3:30 | T (animation and post tally, 90 s) and Q (hoods and vents) | 6, 9, 10, 12 |
| 6 | Server and Client | 6:00 | H (host: the player leaves the core, twice) | 4 |
| 7 | Server | 8:00 | S (path reach of the seat approaches, about 1 minute); G (club gate, 40 s) | 1, 5 |
| 8 | Server | 10:00 | V (a player sits at a free table: the Visit, 2 minutes) | 14 |
| 9 | Server | 13:00 | EV (eviction: sit in a zone at its floor, 3 minutes) | 14 |
| 10 | Client + captures | 17:00 | camera presets and 3 captures: greeting, lift doors, the pit | 3, 4, 11 |
| 11 | Server | 22:00 | PUSH (push a dancer: a ClubLife dancer, then a house guest), then arm B1 mode A (the lift trap waits for a departure) | 19 |
| 12 | wait | 25:00 to 45:00 | soak, watchers only; when B1 mode A has fired (`trap_A_done`), arm mode B | 15, 19 |
| 13 | Server | 45:00 | Z (readout of every watcher counter with the verdicts), L again, the straggler check | 3, 4, 7, 8, 9, 11, 15, 18, 19 |
| 14 | Server | 48:00 | SW (Building swap) and its readout | 16 |
| 15 | Server + captures | 50:00 | LU (lineup, 8 row captures and 4 close-ups) and the worn-items check | 17 |
| 16 | Play to Edit | 60:00 | `start_stop_play(false)`; confirm Edit mode | |

Total captures: 3 (step 10) plus the item 17 set (8 rows, 4 close-ups).

## 2. Preflight (Edit mode, no Play)

### E1 scripts Rojo maps exist in the place (Edit)

The list is `default.project.json`'s 65 mapped nodes (a Folder for `DalbitAnims`). Regenerate it if the project file
changed: the kind is M ModuleScript, S server Script (RunContext Legacy), C client Script (RunContext Client), a
trailing d means disabled, F a Folder.

```lua
local LIST = [[
ServerStorage.DalbitBuild.Plan M
ServerStorage.DalbitBuild.Kit M
ServerStorage.DalbitBuild.Snapshot M
ServerStorage.DalbitBuild.Build M
ServerStorage.DalbitBuild.Build.Ambient Cd
ServerStorage.DalbitBuild.Build.Club M
ServerStorage.DalbitBuild.Build.Dining M
ServerStorage.DalbitBuild.Build.Hall M
ServerStorage.DalbitBuild.Build.Service M
ServerStorage.DalbitBuild.Build.Circulation M
ServerStorage.DalbitBuild.Build.Architecture M
ServerStorage.DalbitBuild.Build.ClubMuffle Cd
ServerStorage.DalbitBuild.Build.ClubRig Cd
ServerStorage.DalbitBuild.Build.Core M
ServerStorage.DalbitBuild.Build.DoorSwing S
ServerStorage.DalbitBuild.Build.Facade M
ServerStorage.DalbitBuild.Build.Fitout M
ServerStorage.DalbitBuild.Build.Furniture M
ServerStorage.DalbitBuild.Build.Props M
ServerStorage.DalbitBuild.Build.Raft M
ServerStorage.DalbitBuild.Build.SeatResponse S
ServerStorage.DalbitBuild.Build.Stair M
ServerStorage.DalbitBuild.Build.Structure M
ServerStorage.DalbitBuild.Build.Surfaces M
ServerStorage.DalbitBuild.Build.Walls M
ServerStorage.DalbitContext.Context M
ServerStorage.DalbitContext.ContextPlan M
ServerStorage.DalbitContext.TaxiMotion Cd
ServerStorage.DalbitAnims F
Workspace.README Sd
ServerScriptService.DalbitClub.ClubLife S
ServerScriptService.DalbitClub.ClubLooks M
ServerScriptService.DalbitSound.Playlists M
ServerScriptService.DalbitSound.Ambience M
ServerScriptService.DalbitSound.Sound S
ServerScriptService.DalbitSky.Sky S
ServerScriptService.DalbitNpcs.NpcBody M
ServerScriptService.DalbitNpcs.NpcWalk M
ServerScriptService.DalbitNpcs.Claims M
ServerScriptService.DalbitNpcs.SeatGroups M
ServerScriptService.DalbitNpcs.Machine M
ServerScriptService.DalbitNpcs.Service M
ServerScriptService.DalbitNpcs.Seating M
ServerScriptService.DalbitNpcs.Population M
ServerScriptService.DalbitNpcs.Staff M
ServerScriptService.DalbitNpcs.NpcLooks M
ServerScriptService.DalbitNpcs.HouseLooks M
ServerScriptService.DalbitNpcs.HouseLookData M
ServerScriptService.DalbitNpcs.Garments M
ServerScriptService.DalbitNpcs.ClubSpots M
ServerScriptService.DalbitNpcs.HouseRules M
ServerScriptService.DalbitNpcs.Life S
ServerScriptService.DalbitLifts.Lifts M
ReplicatedStorage.DalbitClub.ClubShake C
ReplicatedStorage.DalbitClub.DanceHud C
ReplicatedStorage.DalbitSound.MusicSync C
ReplicatedStorage.DalbitSound.Footsteps C
ReplicatedStorage.DalbitSky.CityLights C
ReplicatedStorage.DalbitSky.RainLevel M
ReplicatedStorage.DalbitSky.SkyCycle C
ReplicatedStorage.DalbitSky.SkyPanel C
ReplicatedStorage.DalbitSky.SkyRead M
ReplicatedStorage.DalbitSky.Weather C
ReplicatedStorage.DalbitNpcs.HouseClient C
ReplicatedStorage.DalbitLifts.LiftStub C
]]
local out, bad, n = {}, {}, 0
for path, kind in LIST:gmatch("(%S+) (%S+)") do
	n += 1
	local inst = game
	for _, s in string.split(path, ".") do
		inst = inst and inst:FindFirstChild(s)
	end
	local ok = inst ~= nil
	if ok and kind == "M" then
		ok = inst:IsA("ModuleScript")
	elseif ok and kind ~= "F" then
		local want = if kind:sub(1, 1) == "C" then Enum.RunContext.Client else Enum.RunContext.Legacy
		ok = inst:IsA("Script") and inst.RunContext == want and inst.Enabled == (#kind == 1)
	end
	if not ok then
		table.insert(bad, path .. " (" .. kind .. ")")
	end
end
table.insert(out, (#bad == 0 and "PASS" or "FAIL") .. " E1 mapped scripts: " .. (n - #bad) .. " of " .. n .. " present and right"
	.. (#bad > 0 and "; missing or wrong: " .. table.concat(bad, ", ") or ""))
local anims = game.ServerStorage:FindFirstChild("DalbitAnims")
local Kit = require(game.ServerStorage.DalbitBuild.Kit)
local ids = 0
for _ in Kit.Npc.Anim do ids += 1 end
table.insert(out, (anims and #anims:GetChildren() == ids and "PASS" or "FAIL") .. " E1 DalbitAnims: "
	.. (anims and #anims:GetChildren() or "missing") .. " children, Kit.Npc.Anim has " .. ids .. " ids")
table.insert(out, "INFO Life.Source length " .. #game.ServerScriptService.DalbitNpcs.Life.Source)
return table.concat(out, "\n")
```

Pass: every node present with the right class and Enabled state; 24 animation children for 24 ids. On a miss the Rojo
connection is down or the project changed: ask the director (b4 never starts or repoints Rojo).

Then, in Play (step 3), `ServerScriptService.DalbitNpcs` and `DalbitLifts` must load without console errors: that is
snippet L, run at 1:30 and again at 45:00.

### E2 geometry that needs no Play: the host's greet spots (item 4) and the servers' stations and pickups (item 9)

Edit mode, Server-side API, no Play. P is not needed.

```lua
local SS, SSS = game.ServerStorage, game.ServerScriptService
local Kit, Plan = require(SS.DalbitBuild.Kit), require(SS.DalbitBuild.Plan)
local HR = require(SSS.DalbitNpcs.HouseRules)
local C = Kit.Npc
local out = {}
local function rectDist(r, x, y)
	local dx, dy = math.max(r[1] - x, 0, x - r[3]), math.max(r[2] - y, 0, y - r[4])
	return math.sqrt(dx * dx + dy * dy)
end
local R = C.NpcScale -- a guest's radius: half an R15's 2 studs, at NpcScale
-- item 4: where an arriving party stands for the bow (Life: HouseRules.greetSpot, rows spread by PartyGap and PartyRow)
local hostAt = HR.post(Plan.HOST_DESK, "S", C.CounterGap).at
local at, dir = HR.greetSpot(Plan, hostAt, C.GreetGap)
local door = { (Plan.CORE_DOOR[1] + Plan.CORE_DOOR[2]) / 2, Plan.CORE[2] }
local worst = { desk = math.huge, host = math.huge, line = math.huge }
for n = 1, C.PartyMax do
	for _, p in HR.spread(at, dir, n, C.PartyGap, C.PartyRow) do
		worst.desk = math.min(worst.desk, rectDist(Plan.HOST_DESK, p[1], p[2]))
		worst.host = math.min(worst.host, math.sqrt((p[1] - hostAt[1]) ^ 2 + (p[2] - hostAt[2]) ^ 2))
		-- the line a player walks from the core door's middle to the host
		local ax, ay, bx, by = door[1], door[2], hostAt[1], hostAt[2]
		local t = math.clamp(((p[1] - ax) * (bx - ax) + (p[2] - ay) * (by - ay)) / ((bx - ax) ^ 2 + (by - ay) ^ 2), 0, 1)
		worst.line = math.min(worst.line, math.sqrt((p[1] - ax - t * (bx - ax)) ^ 2 + (p[2] - ay - t * (by - ay)) ^ 2))
	end
end
for k, v in worst do
	table.insert(out, (v >= 2 * R and "PASS" or "FAIL") .. string.format(" E2/4 greet spots, parties of 1 to %d: nearest to %s %.2f studs (need >= %.2f, two body radii)",
		C.PartyMax, k, v, 2 * R))
end
-- item 9: the stations sit clear of the pickups (the watcher counts a pickup visit by distance to it)
local pickups = {
	Pass = HR.post(Plan.KITCHEN_PASS, "N", C.AisleGap).at,
	ServiceLift = HR.post({ Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }, "N", C.AisleGap).at,
}
local stations = { -- by the roster's post key (Life's POSTS: Station, ServiceLift)
	Station = { rect = Plan.KITCHEN_PASS, side = "N" },
	ServiceLift = { rect = { Plan.SVC_LIFT[1], Plan.CORE[4], Plan.SVC_LIFT[3], Plan.CORE[4] }, side = "N" },
}
local count = {}
for _, e in C.Staff do
	if e.role == "Server" then
		count[e.post] = (count[e.post] or 0) + 1
	end
end
local seen = {}
for _, e in C.Staff do
	if e.role == "Server" then
		seen[e.post] = (seen[e.post] or 0) + 1
		local st = HR.post(stations[e.post].rect, stations[e.post].side, C.AisleGap, HR.slot(seen[e.post], count[e.post])).at
		local pk = pickups[e.pickup]
		local d = math.sqrt((st[1] - pk[1]) ^ 2 + (st[2] - pk[2]) ^ 2)
		table.insert(out, (d > C.SpotReach + 1 and "PASS" or "FAIL") .. string.format(" E2/9 %s station to its %s pickup: %.2f studs (need > SpotReach + 1 = %.2f)",
			e.name, e.pickup, d, C.SpotReach + 1))
	end
end
return table.concat(out, "\n")
```

Pass: every line PASS. A FAIL on item 4 means the greet spot (Kit.Npc.GreetGap, PartyGap) crowds the desk, the host
or the player's line from the core door: tell the director before changing a Kit value. The "line" test is this
runbook's reading of "clear the door path"; the capture in step 10 settles what a person sees.

### E3 seat approach points and server table points on the floor (Edit): items 5 and 9

```lua
local SS, SSS = game.ServerStorage, game.ServerScriptService
local Kit, Plan = require(SS.DalbitBuild.Kit), require(SS.DalbitBuild.Plan)
local SG, NW = require(SSS.DalbitNpcs.SeatGroups), require(SSS.DalbitNpcs.NpcWalk)
local C = Kit.Npc
local cfg = table.clone(C)
cfg.AgentHeight, cfg.FloorExclude = Plan.AVATAR_H, {}
local groups = SG.scan(workspace.Dalbit.Building, C)
local by, out = {}, {}
for _, g in groups do
	local ty = (string.match(g.key, "[^.]+$") or g.key):match("^%a+")
	local row = by[g.zone .. " " .. ty] or { groups = 0, seats = 0, noApproach = {}, noServe = {} }
	by[g.zone .. " " .. ty] = row
	row.groups += 1
	local reach = 0
	for _, s in g.seats do
		row.seats += 1
		if #NW.approaches(s, cfg) == 0 then
			table.insert(row.noApproach, s:GetFullName())
		end
		-- a server's points behind the seat (Life.serverWant): ServeGap past its back edge
		local back = Vector3.new(s.CFrame.LookVector.X, 0, s.CFrame.LookVector.Z)
		local behind = back.Magnitude > 1e-3 and NW.floorUnder(s.Position - back.Unit * (s.Size.Z / 2 + C.ServeGap), s.Size.Y, cfg)
		if behind or #NW.approaches(s, cfg) > 0 then
			reach += 1
		end
	end
	if reach == 0 then
		table.insert(row.noServe, g.key)
	end
end
local keys = {}
for k in by do
	table.insert(keys, k)
end
table.sort(keys)
for _, k in keys do
	local r = by[k]
	table.insert(out, ((#r.noApproach == 0 and #r.noServe == 0) and "PASS" or "FAIL") .. string.format(" E3 %s: %d groups, %d seats, %d seats with no approach point, %d groups a server cannot reach%s",
		k, r.groups, r.seats, #r.noApproach, #r.noServe, #r.noApproach > 0 and " [" .. table.concat(r.noApproach, ", ", 1, math.min(#r.noApproach, 4)) .. "]" or ""))
end
return #groups .. " groups\n" .. table.concat(out, "\n")
```

Pass: every group type has an approach point on the floor for every seat and a table point for a server. A seat with
no approach is one a walking guest can only reach by the forced sit; list those in the report. The type is the holder's
name before its digits (GrillTable, Chair, BarStools, Stools, Rows, Cluster, Booth, Banquette, Sofa, LoungeGroup,
HighTop, VipRailTable, Soban and so on). The group counts also recount `seat-groups.md`'s totals (UMBRA 81, ECLIPSE 72):
record the real ones.

## 3. Prelude P (Server, Play)

Paste above every snippet marked "P first". It assumes Play is running and Life has started.

```lua
local SSS, SS, RS = game:GetService("ServerScriptService"), game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local Kit, Plan = require(SS.DalbitBuild.Kit), require(SS.DalbitBuild.Plan)
local HL = require(SSS.DalbitNpcs.HouseLooks)
local HR = require(SSS.DalbitNpcs.HouseRules)
local Claims = require(SSS.DalbitNpcs.Claims)
local C, L = Kit.Npc, Kit.Lifts
local house, crowd = workspace:FindFirstChild("DalbitHouse"), workspace:FindFirstChild("DalbitCrowd")
local building = workspace.Dalbit.Building
local O = Kit.world(0, 0, 0)
local EAST, NORTH, UP = Kit.world(1, 0, 0) - O, Kit.world(0, 1, 0) - O, Kit.world(0, 0, 1) - O
local function zOf(p) return (p - O):Dot(UP) end
local function planXY(p) return (p - O):Dot(EAST), (p - O):Dot(NORTH) end
local function inR(r, p) local x, y = planXY(p); return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] end
local function find(root, path) local n = root; for _, s in string.split(path, ".") do n = n and n:FindFirstChild(s) end; return n end
local function bodies(folder)
	local t = {}
	if folder then for _, m in folder:GetChildren() do if m:FindFirstChildOfClass("Humanoid") then table.insert(t, m) end end end
	return t
end
-- roster entry by model name, and roster name -> model (the k-th staff member in a uniform wears its k-th look)
local isStaff, staff, worn, lookOf = {}, {}, {}, {}
for _, e in C.Staff do
	worn[e.look] = (worn[e.look] or 0) + 1
	local pool = HL.STAFF[e.look]
	local lk = pool and #pool > 0 and pool[(worn[e.look] - 1) % #pool + 1]
	local name = lk and lk.name or e.name
	isStaff[name] = e
	staff[e.name] = house and house:FindFirstChild(name)
end
for _, lk in HL.CUSTOMERS do lookOf[lk.name] = lk end
for _, pool in HL.STAFF do for _, lk in pool do lookOf[lk.name] = lk end end
local function rootH(m) return m:FindFirstChildOfClass("Humanoid").HipHeight + m.HumanoidRootPart.Size.Y / 2 end
local function tracks(m) -- AnimationId -> playing track
	local t, a = {}, m:FindFirstChildWhichIsA("Animator", true)
	if a then for _, k in a:GetPlayingAnimationTracks() do t[k.Animation.AnimationId] = k end end
	return t
end
local ID = {} -- animation name -> rbxassetid string
for n, id in C.Anim do ID[n] = "rbxassetid://" .. id end
local function rectDist(r, x, y)
	local dx, dy = math.max(r[1] - x, 0, x - r[3]), math.max(r[2] - y, 0, y - r[4])
	return math.sqrt(dx * dx + dy * dy)
end
local out = {}
local function say(ok, id, msg) table.insert(out, (ok and "PASS " or "FAIL ") .. id .. ": " .. msg) end
local log = SS:FindFirstChild("RunbookLog") or Instance.new("Folder")
log.Name, log.Parent = "RunbookLog", SS
local function A(k) return log:GetAttribute(k) or 0 end
local function bump(k, n) log:SetAttribute(k, A(k) + (n or 1)) end
```

## 4. Items

### Item 1. Life starts with every module mapped and no errors; ClubLife's 6e gate passes again

What to check: Life and ClubLife start with no console errors; the house has 17 staff; the club has its 12 dancers and
Hina; dancers and Hina behave as in 6e (drift, push, sit, DJ loop); pit spots shared without collisions.

**L (Server): console counters.** No P needed. Run at 1:30 and at the end.

```lua
local LogService = game:GetService("LogService")
local pats = { "Life:", "ClubLife:", "NpcBody:", "HouseClient:", "set onto", "never came out", "no lift came", "sent out",
	"could not walk", "could not enter", "could not call a lift", "would not close", "cannot load animation", "skipping",
	"no seat groups", "warm start", "new Building", "BoardPatience", "NoPath", "Stuck" }
local count, shown, errors = {}, 0, 0
local lines = {}
for _, m in LogService:GetLogHistory() do
	local isErr, isWarn = m.messageType == Enum.MessageType.MessageError, m.messageType == Enum.MessageType.MessageWarning
	if (isErr or isWarn) and not string.find(m.message, "203785492", 1, true) then -- the known plugin errors (6e)
		if isErr then errors += 1 end
		for _, p in pats do
			if string.find(m.message, p, 1, true) then count[p] = (count[p] or 0) + 1 end
		end
		if shown < 12 then shown += 1; table.insert(lines, (isErr and "ERR  " or "WARN ") .. string.sub(m.message, 1, 160)) end
	end
end
local parts = {}
for _, p in pats do if count[p] then table.insert(parts, p .. "=" .. count[p]) end end
return (errors == 0 and "PASS" or "FAIL") .. " L console: " .. errors .. " error lines; warnings by kind: " .. (#parts > 0 and table.concat(parts, ", ") or "none")
	.. "\n" .. table.concat(lines, "\n")
```

Pass at 1:30: 0 error lines and no "Life:" warnings at all (a clean start). Later warnings are judged by the items
that expect them (19: "set onto" with a reason; 15: none of "never came out", "no lift came", "sent out").
If `GetLogHistory` returns nothing, read `get_console_output` instead and count the same strings by eye.

**R1 (Server, P first): census at 1:30.** Covers items 1, 2 (scale, tag, names) and 15 (the warm count).

```lua
local CS = game:GetService("CollectionService")
local SG, Pop = require(SSS.DalbitNpcs.SeatGroups), require(SSS.DalbitNpcs.Population)
local cust, plain, nStaff = {}, 0, 0
for _, m in bodies(house) do
	if not isStaff[m.Name] then
		table.insert(cust, m)
		if not lookOf[m.Name] then plain += 1 end
	end
end
for _, m in staff do if m then nStaff += 1 end end
say(nStaff == #C.Staff, "R1 staff", nStaff .. " of " .. #C.Staff .. " roster models in Workspace.DalbitHouse")
local want = Kit.ClubLife.Dancers + 1 -- the dancers and Hina
say(#bodies(crowd) == want, "R1 club crowd", #bodies(crowd) .. " of " .. want .. " in Workspace.DalbitCrowd")
say(RS:FindFirstChild("DalbitHouse") ~= nil and RS.DalbitHouse:FindFirstChild("HostLine") ~= nil
	and RS.DalbitHouse:GetAttribute("HostLine") == C.Client.HostLine, "R1 client config", "ReplicatedStorage.DalbitHouse, HostLine event and line")
say(RS:FindFirstChild("DalbitLiftState") ~= nil and RS:FindFirstChild("ClubLife") ~= nil, "R1 state objects", "DalbitLiftState and ClubLife present")
-- item 2: 1.2x, tag, no names shown
local badScale, badTag, badName = {}, {}, {}
for _, folder in { house, crowd } do
	for _, m in bodies(folder) do
		if math.abs(m:GetScale() - C.NpcScale) > 0.01 then table.insert(badScale, m.Name .. "=" .. m:GetScale()) end
		if folder == house and not CS:HasTag(m, C.Tag) then table.insert(badTag, m.Name) end
		if m:FindFirstChildOfClass("Humanoid").DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None
			or m:FindFirstChildWhichIsA("BillboardGui", true) then table.insert(badName, m.Name) end
	end
end
say(#badScale == 0, "R1/2 scale", #badScale .. " bodies not at NpcScale " .. C.NpcScale .. " " .. table.concat(badScale, ","))
say(#badTag == 0 and #CS:GetTagged(C.Tag) == #bodies(house), "R1/2 tag", #CS:GetTagged(C.Tag) .. " tagged " .. C.Tag .. " for " .. #bodies(house) .. " house bodies; untagged: " .. table.concat(badTag, ","))
say(#badName == 0, "R1/2 names", #badName .. " bodies show a name: " .. table.concat(badName, ","))
-- item 15: the warm start
local players = #game.Players:GetPlayers()
local groups, seats = SG.scan(building, C), 0
for _, g in groups do seats += g.capacity end
local ceiling = Pop.customersMax(players, seats, C)
say(#cust >= 30 and #cust <= C.Cap, "R1/15 warm fill", #cust .. " customers (Cap " .. C.Cap .. ", ceiling now " .. ceiling .. " for " .. players .. " players, " .. seats .. " customer seats)")
say(plain == 0, "R1 looks", plain .. " customers built plain (no look found)")
-- is Claims here Life's copy? Seated NPCs hold claims in Life's copy
local seatedNpc, claimed = 0, 0
for _, g in groups do for _, s in g.seats do
	local o = s.Occupant
	if o and o:IsDescendantOf(house) then seatedNpc += 1; if Claims.owner(s) ~= nil then claimed += 1 end end
end end
table.insert(out, "INFO claims shared: " .. tostring(claimed > 0) .. " (" .. claimed .. " of " .. seatedNpc .. " seated NPC seats claimed). If false, ignore Claims lines in later snippets.")
-- item 1: 6e state, the club NPCs
local sat, hinaOk = 0, false
for _, m in bodies(crowd) do
	if m:FindFirstChildOfClass("Humanoid").SeatPart then sat += 1 end
	if m.HumanoidRootPart.Anchored then hinaOk = true end
end
table.insert(out, "INFO crowd: " .. sat .. " seated, Hina anchored: " .. tostring(hinaOk))
return table.concat(out, "\n")
```

Pass: 17 of 17 staff, 13 of 13 crowd, scale and tag and names clean, warm fill 30 to Cap (a draw that cannot be placed
is simply another try, so a fill a few short of Cap is normal), no plain bodies.

**G (Server, P first): the 6e gate again, 40 s.** Dancers and Hina as in 6e's final record, pit spots shared without
collisions (house club guests included).

```lua
local KC = Kit.ClubLife
local ClubSpots = require(SSS.DalbitNpcs.ClubSpots)
local pit = ClubSpots.pit(Plan)
local dancing = function(m)
	local t = tracks(m)
	for _, n in KC.Dances do if t[ID[n]] then return true end end
	return false
end
local ClubSpots = require(SSS.DalbitNpcs.ClubSpots)
local spots = ClubSpots.spots(Plan, Kit.world, C)
local function nearestSpot(p) -- index and flat distance of the pit spot nearest p
	local best, bd = nil, math.huge
	for i, sp in spots do
		local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(sp.X, 0, sp.Z)).Magnitude
		if d < bd then best, bd = i, d end
	end
	return best, bd
end
local first, range, danced, minPair = {}, {}, {}, math.huge
local still, offSpot, shared = 0, 0, 0
local samples = 40
for _ = 1, samples do
	local standing = {}
	for _, folder in { crowd, house } do
		for _, m in bodies(folder) do
			local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
			if folder == crowd then
				first[m] = first[m] or r.Position
				range[m] = math.max(range[m] or 0, (r.Position - first[m]).Magnitude)
				if dancing(m) then danced[m] = true end
			end
			local inPit = not h.SeatPart and inR(pit.floor, r.Position) and math.abs(zOf(r.Position) - rootH(m) - pit.z) < Plan.AVATAR_H / 2
			if inPit and Vector3.new(r.AssemblyLinearVelocity.X, 0, r.AssemblyLinearVelocity.Z).Magnitude <= C.MovingSpeed then
				table.insert(standing, r)
			end
		end
	end
	local byspot = {}
	for _, r in standing do
		local i, d = nearestSpot(r.Position)
		still += 1
		if d > KC.SpotReach then offSpot += 1 end
		if byspot[i] and d <= KC.SpotReach and byspot[i].d <= KC.SpotReach then shared += 1 end
		if not byspot[i] or d < byspot[i].d then byspot[i] = { d = d } end
	end
	for a = 1, #standing do for b = a + 1, #standing do
		minPair = math.min(minPair, (Vector3.new(standing[a].Position.X, 0, standing[a].Position.Z) - Vector3.new(standing[b].Position.X, 0, standing[b].Position.Z)).Magnitude)
	end end
	task.wait(1)
end
local nDance, moved = 0, 0
for m in danced do nDance += 1; if range[m] >= KC.DriftReach[1] - KC.SpotReach then moved += 1 end end
say(nDance > 0 and moved * 2 >= nDance, "G dancers drift", moved .. " of " .. nDance .. " dancing dancers moved >= " .. (KC.DriftReach[1] - KC.SpotReach) .. " studs in " .. samples .. " s (6e: 3 to 10)")
say(shared == 0 and offSpot * 20 <= still, "G pit spots shared without collisions", string.format("%d standing pit-body samples: %d with two bodies on one spot, %d farther than SpotReach from every spot; closest two bodies %.2f studs", still, shared, offSpot, minPair == math.huge and -1 or minPair))
local hina = crowd:FindFirstChild("Hina")
local djPlaying = false
if hina then for _, n in KC.DjLoops do if tracks(hina)[ID[n]] then djPlaying = true end end end
say(hina ~= nil and hina.HumanoidRootPart.Anchored and djPlaying, "G Hina", "present " .. tostring(hina ~= nil) .. ", anchored, a DJ loop playing: " .. tostring(djPlaying))
return table.concat(out, "\n")
```

Pass: at least half the dancing dancers move at least `DriftReach[1] - SpotReach` studs in 40 s (their drift gap is 6 to
14 s; the 6e record says 3 to 10 studs in 20 s); standing pit bodies (the club's dancers and the house's guests together)
each within `SpotReach` of a spot, never two on the same spot, and at most 5 percent of the samples off every spot
(a body in a drift or a shuffle is skipped: it is moving); Hina anchored with a DJ loop playing. The dance, sit, dance
cycle (2 to 4 minutes, then 1 to 2) shows in the watcher's `crowd_sit` and `crowd_dance` counters, read in Z; the push
and walk-back parts of the gate are item 19's PUSH.

The sit-stops-the-dance change (6e open item) is covered by Z's `crowd_sit` (a seated dancer must not be playing a dance:
the watcher counts `crowd_sit_dancing`, which must be 0).

Capture: none.

### Item 2. Every animation id loads in DALBIT; NPCs are 1.2x, tagged, no names

What to check: all 24 ids in `Kit.Npc.Anim` plus the three defaults load (Length above 0); scale, tag and names are R1's
lines.

**R2 (Server, P first): animation ids.** They load on the test player's own Animator and are never played.

```lua
local plr = game.Players:GetPlayers()[1]
local animator = plr.Character:FindFirstChildWhichIsA("Animator", true)
local ids, bad = {}, {}
for n, id in C.Anim do ids[n] = id end
for n, id in C.Default do ids["Default." .. n] = id end
local nIds = 0
for name, id in ids do
	nIds += 1
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(animator.LoadAnimation, animator, a)
	local len = 0
	if ok then
		local t0 = os.clock()
		while track.Length == 0 and os.clock() - t0 < 5 do task.wait(0.1) end
		len = track.Length
		track:Destroy()
	end
	if len <= 0 then table.insert(bad, name .. "=" .. id .. (ok and "" or " (" .. tostring(track) .. ")")) end
end
say(#bad == 0, "R2 animation ids", (nIds - #bad) .. " of " .. nIds .. " load with Length > 0; failed: " .. table.concat(bad, ", "))
return table.concat(out, "\n")
```

Pass: all ids load. A failure is an upload not owned by or shared with group 802018614 (6e's lesson): the id and its
name tell the user which upload to re-share. Also run L: no "cannot load animation" lines.

Pass for the rest of item 2: R1's three lines (`scale`, `tag`, `names`) all PASS.

Capture: none.

### Item 3. Lifts on both floors

What to check: the stub pairs two leaves per door and each leaf slides its own width; arrivals appear once the doors
are open; the doors close after done or close; a leaving party gathers in the lobby first.

**WL (Server, P first): the pairing, read-only.**

```lua
local state = RS:WaitForChild("DalbitLiftState")
local axis, doorName = state:GetAttribute("LiftAxis"), state:GetAttribute("DoorName")
for f, fl in L.Floors do
	local lobby = find(building, fl.lobby)
	local mids, leaves = {}, {}
	for name, v in state:GetAttributes() do
		local ff, i = name:match("^LiftDoor_(%w+)_(%d+)$")
		if ff == f then mids[tonumber(i)] = v end
	end
	local nDoors = 0
	for i in mids do nDoors += 1 end
	for _, leaf in lobby and lobby:GetChildren() or {} do
		if leaf.Name == doorName and leaf:IsA("BasePart") then
			local best, bd = nil, math.huge
			for i, m in mids do
				local d = (leaf.Position - m).Magnitude
				if d < bd then best, bd = i, d end
			end
			leaves[best] = (leaves[best] or 0) + 1
		end
	end
	local wrong = {}
	for i = 1, nDoors do if leaves[i] ~= 2 then table.insert(wrong, i .. "=" .. tostring(leaves[i])) end end
	say(nDoors == 2 * Plan.LIFTS_PER_BANK and #wrong == 0, "WL floor " .. f, nDoors .. " doors (Plan: " .. 2 * Plan.LIFTS_PER_BANK .. "), leaves per door not 2: " .. table.concat(wrong, ","))
end
return table.concat(out, "\n")
```

Pass: 6 doors per floor (`2 * Plan.LIFTS_PER_BANK`), two leaves each, on both floors.

**W (Server, P first): the watcher, started at 3:00 and left running.** It samples every 0.5 s for lifts, doors, the host,
the servers, the customers and the crowd, and watches the house folder for arrivals and removals. It writes counters
to `RunbookLog`. Each counter is named in the item that reads it.

```lua
if log:GetAttribute("w_running") then return "already running" end
log:SetAttribute("w_running", true)
log:SetAttribute("w_start", os.clock())
local state = RS:WaitForChild("DalbitLiftState")
local SG = require(SSS.DalbitNpcs.SeatGroups)
local DT = 0.5
local JUMP = 2 * C.WalkSpeed * DT -- twice the farthest a walker goes in one sample: more is a teleport
local MID = Plan.AVATAR_H / 2 -- feet this far from both floors are on the stair or its landing
local NEAR = C.PlayerNear + C.ServeGap -- a server at a table: the table's reach plus the stand-off
local hostAt = HR.post(Plan.HOST_DESK, "S", C.CounterGap).at
local greetAt = HR.greetSpot(Plan, hostAt, C.GreetGap)
local regroupAt = HR.regroupSpot(Plan, C.AisleGap)
local dj = Plan.DJ_CLUB
local djAt = Kit.world((dj[1] + dj[3]) / 2, (dj[2] + dj[4]) / 2, Plan.Z_LOWER)
local pickups = {
	Pass = { at = HR.post(Plan.KITCHEN_PASS, "N", C.AisleGap).at, z = Plan.Z_MAIN },
	ServiceLift = { at = HR.post({ Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }, "N", C.AisleGap).at, z = Plan.Z_LOWER },
}
local umbra, eclipse = find(building, "Lower.Umbra"), find(building, "Lower.Eclipse")
local umbraGroups = {}
for _, g in SG.scan(building, C) do if g.venue == "Umbra" then table.insert(umbraGroups, g) end end
local servers = {}
for _, e in C.Staff do if e.role == "Server" then servers[e.name] = e end end
local st = setmetatable({}, { __mode = "k" }) -- model -> its record
local lifts, doors, prev = {}, {}, {}
local function dist2(x, y, a) return math.sqrt((x - a[1]) ^ 2 + (y - a[2]) ^ 2) end

local function arrivalOpenFor(pos) -- seconds the lift door nearest pos has been open, or nil when it is shut
	local f = HR.floorAt(zOf(pos), L.Floors)
	local now, best, bd = workspace:GetServerTimeNow(), nil, math.huge
	for name, mid in state:GetAttributes() do
		local ff, i = name:match("^LiftDoor_(%w+)_(%d+)$")
		if ff == f and (mid - pos).Magnitude < bd then best, bd = i, (mid - pos).Magnitude end
	end
	local v = best and state:GetAttribute("Lift_" .. f .. "_" .. best)
	return v and v > now and now - (v - L.OpenHold) or nil
end

house.ChildAdded:Connect(function(m)
	task.defer(function()
		if isStaff[m.Name] or not m:IsA("Model") then return end
		local pos = m:GetPivot().Position
		log:SetAttribute("arr_last", os.clock())
		if inR(Plan.LOBBY, pos) then
			bump("arr_lobby")
			local openFor = arrivalOpenFor(pos)
			if openFor then
				bump("arr_open")
				if openFor >= L.SlideTime - 0.2 then bump("arr_slid") else bump("arr_early"); log:SetAttribute("arr_early_last", string.format("%s after %.2f s", m.Name, openFor)) end
			else
				bump("arr_closed")
			end
		else
			bump("enter_seat")
		end
	end)
end)
house.ChildRemoved:Connect(function(m)
	local s = st[m]
	if not s then return end
	if inR(Plan.LOBBY, s.last) then bump("left_lobby") else
		bump("left_other")
		local x, y = planXY(s.last)
		log:SetAttribute("vanish_last", string.format("%s at %.0f,%.0f,%.0f", m.Name, x, y, zOf(s.last)))
	end
end)

local function sample()
	local now, clock = workspace:GetServerTimeNow(), os.clock()
	-- lifts: each door's open spell
	for name, v in state:GetAttributes() do
		local f = name:match("^Lift_(%w+)_%d+$")
		if f then
			local open = v > now
			if open and not lifts[name] then lifts[name] = clock; bump("lift_open_" .. f)
			elseif not open and lifts[name] then
				local d = clock - lifts[name]
				lifts[name] = nil
				log:SetAttribute("lift_maxopen", math.max(A("lift_maxopen"), d))
				if d >= L.OpenHold - 1 then bump("lift_timeout") end
			end
		end
	end
	-- swing doors
	for name in C.Doors do
		local d = doors[name] or building:FindFirstChild(name, true)
		doors[name] = d
		if d then
			local open, hold = d:GetAttribute("Open") == true, d:GetAttribute("HoldOpen") == true
			local p = prev[name] or {}
			prev[name] = p
			if open and not p.open then bump("door_open_" .. name) end
			if hold and not p.hold then bump("door_hold_" .. name) end
			p.open, p.hold = open, hold
		end
	end
	local houseBodies = bodies(house)
	-- the host's bows
	local host = staff.Host
	if host then
		local playing = tracks(host)[ID.Bow] ~= nil
		if playing and not prev.bow then
			bump("bows")
			local party = false
			for _, m in houseBodies do
				if not isStaff[m.Name] then
					local x, y = planXY(m.HumanoidRootPart.Position)
					if dist2(x, y, greetAt) <= C.PartyGap * C.PartyRow then party = true end
				end
			end
			bump(party and "bows_party" or "bows_other")
		end
		prev.bow = playing
	end
	-- the servers: tablet and tray, and the pickups they pass on the way to a tray
	for name, e in servers do
		local m = staff[name]
		if m then
			local t = tracks(m)
			local p = prev[name] or {}
			prev[name] = p
			local x, y = planXY(m.HumanoidRootPart.Position)
			local pk = pickups[e.pickup]
			if dist2(x, y, pk.at) <= C.SpotReach + 0.5 and math.abs(zOf(m.HumanoidRootPart.Position) - pk.z) < Plan.AVATAR_H then p.nearPickup = clock end
			local tab, carry = t[ID.Tablet] ~= nil, t[ID.CarryTray] ~= nil
			if tab and not p.tab then
				bump("tablet")
				for _, g in umbraGroups do
					if dist2(x, y, { planXY(g.centre) }) <= NEAR then
						bump("umbra_visit")
						if string.find(g.key, "Booth") or string.find(g.key, "Banquette") then bump("umbra_wall_visit") end
					end
				end
			end
			if carry and not p.carry then
				bump("carry")
				if p.nearPickup and clock - p.nearPickup <= 30 then bump("pickup_" .. e.pickup) else bump("carry_nopickup") end
			end
			p.tab, p.carry = tab, carry
		end
	end
	-- the customers
	local nCust, regroup = 0, 0
	for _, m in houseBodies do
		if not isStaff[m.Name] then
			local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
			if h and r then
				nCust += 1
				local s = st[m]
				if not s then s = { born = clock, last = r.Position, still = clock, seated = h.SeatPart ~= nil, mid = 0 }; st[m] = s end
				local moved = (r.Position - s.last).Magnitude
				local seat = h.SeatPart
				if (seat ~= nil) ~= s.seated then s.seated = seat ~= nil elseif moved > JUMP then
					bump("jumps")
					local jx, jy = planXY(r.Position)
					log:SetAttribute("jump_last", string.format("%s %.1f studs at %.0f,%.0f,%.0f", m.Name, moved, jx, jy, zOf(r.Position)))
				end
				local zf = zOf(r.Position) - rootH(m)
				local cls = if zf > Plan.Z_MAIN - MID then "main" elseif zf < Plan.Z_LOWER + MID then "lower" else "mid"
				s.first = s.first or cls
				if cls == "mid" then s.mid += 1 end
				if s.first == "main" and cls == "lower" and not s.crossed then
					s.crossed = true
					bump("cross_main_lower")
					bump(s.mid >= 3 and "cross_ok" or "cross_teleport")
				end
				if seat and umbra and seat:IsDescendantOf(umbra) and not s.umbra then s.umbra = true; if s.first == "main" then bump("reach_umbra") end end
				local inClub = (seat and eclipse and seat:IsDescendantOf(eclipse)) or (not seat and cls == "lower" and inR(Plan.DANCE, r.Position))
				if inClub and not s.eclipse then s.eclipse = true; if s.first == "main" then bump("reach_eclipse") end end
				if seat and eclipse and seat:IsDescendantOf(eclipse) and not s.clubSat then s.clubSat = true; bump("club_sit") end
				local t = tracks(m)
				local acting, dancing = false, false
				for _, k in t do if k.Priority == Enum.AnimationPriority.Action then acting = true end end
				for _, n in C.Dances do if t[ID[n]] then dancing = true end end
				if dancing and not seat and cls == "lower" and inR(Plan.DANCE, r.Position) then
					bump("club_dance")
					local look, to = r.CFrame.LookVector, djAt - r.Position
					local a = math.deg(math.acos(math.clamp(Vector3.new(look.X, 0, look.Z).Unit:Dot(Vector3.new(to.X, 0, to.Z).Unit), -1, 1)))
					if a > 2 * C.FaceJitter then bump("club_dance_bad") end -- the jitter either way, plus the turn still in progress
				end
				if not seat and not dancing and cls == "lower" then
					local x, y = planXY(r.Position)
					if dist2(x, y, regroupAt) <= 2 * C.PartyGap then regroup += 1 end
				end
				if seat or moved > C.MovingSpeed * DT or acting then s.still = clock end
				if clock - s.still > A("idle_max") then log:SetAttribute("idle_max", clock - s.still); log:SetAttribute("idle_name", m.Name) end
				if clock - s.born > A("age_max") then log:SetAttribute("age_max", clock - s.born); log:SetAttribute("age_name", m.Name) end
				s.last = r.Position
			end
		end
	end
	if regroup >= 2 then bump("club_regroup") end
	log:SetAttribute("cust_now", nCust)
	log:SetAttribute("cust_max", math.max(A("cust_max"), nCust))
	-- the club's dancers against the house's bodies, and a seated dancer must not be dancing
	for _, m in bodies(crowd) do
		local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
		if h.SeatPart then
			bump("crowd_sit")
			local t = tracks(m)
			for _, n in C.Dances do if t[ID[n]] then bump("crowd_sit_dancing") end end
		else bump("crowd_stand") end
		for _, o in houseBodies do
			local d = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(o.HumanoidRootPart.Position.X, 0, o.HumanoidRootPart.Position.Z)).Magnitude
			if d < C.NpcScale and math.abs(r.Position.Y - o.HumanoidRootPart.Position.Y) < Plan.AVATAR_H / 2 then
				bump("overlap")
				log:SetAttribute("overlap_last", m.Name .. " on " .. o.Name)
			end
		end
	end
end

task.spawn(function()
	while log:GetAttribute("w_running") do
		local ok, err = pcall(sample)
		if not ok then bump("w_errors"); log:SetAttribute("w_error_last", tostring(err)) end
		task.wait(DT)
	end
end)
return "watcher started"
```

If `return` shows `w_errors` above 0 later, read `w_error_last` and fix the sample line it names.

**WC (Client): leaves and the host's line.** Run once the player is in the main lift lobby (the spawn is
`Plan.ARRIVAL_MAIN`, inside `Plan.LOBBY`). StreamingEnabled loads the leaves only near the player. Run it again after
teleporting the player to the lower lobby for floor "150" (Server, P first: `game.Players:GetPlayers()[1].Character.HumanoidRootPart.CFrame = CFrame.new(Kit.world((Plan.LOBBY[1] + Plan.LOBBY[3]) / 2, (Plan.LOBBY[2] + Plan.LOBBY[4]) / 2, Plan.Z_LOWER) + Vector3.new(0, 4, 0))`).

```lua
local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer
local state = RS:WaitForChild("DalbitLiftState")
local dalbit = workspace:WaitForChild("Dalbit")
local function find(root, path) local n = root; for _, s in string.split(path, ".") do n = n and n:FindFirstChild(s) end; return n end
local function bump(k) lp:SetAttribute(k, (lp:GetAttribute(k) or 0) + 1) end
if not lp:GetAttribute("rb_wc") then
	lp:SetAttribute("rb_wc", true)
	RS:WaitForChild("DalbitHouse"):WaitForChild("HostLine").OnClientEvent:Connect(function(head)
		bump("hostline_events")
		if head and head:IsDescendantOf(workspace) then bump("hostline_head") end
	end)
end
local axis, doorName, slide = state:GetAttribute("LiftAxis"), state:GetAttribute("DoorName"), state:GetAttribute("SlideTime")
local since = {}
local function width(leaf)
	local a = leaf.CFrame:VectorToObjectSpace(axis)
	return math.abs(a.X) * leaf.Size.X + math.abs(a.Y) * leaf.Size.Y + math.abs(a.Z) * leaf.Size.Z
end
local function sweep()
	local b = dalbit:FindFirstChild("Building")
	local now = workspace:GetServerTimeNow()
	for name, v in state:GetAttributes() do
		local f, i = name:match("^Lift_(%w+)_(%d+)$")
		local lobby = f and b and find(b, state:GetAttribute("LiftLobby_" .. f))
		if lobby then
			local open = v > now
			if not since[name] or since[name].open ~= open then since[name] = { open = open, t = os.clock() } end
			if os.clock() - since[name].t >= slide + 0.5 then
				local mids = {}
				for k, val in state:GetAttributes() do
					local ff, j = k:match("^LiftDoor_(%w+)_(%d+)$")
					if ff == f then mids[tonumber(j)] = val end
				end
				local mine = {}
				for _, leaf in lobby:GetChildren() do
					if leaf.Name == doorName and leaf:IsA("BasePart") then
						local best, bd = nil, math.huge
						for j, m in mids do
							local d = (leaf.Position - m).Magnitude
							if d < bd then best, bd = j, d end
						end
						if best == tonumber(i) then table.insert(mine, leaf) end
					end
				end
				if #mine == 2 then
					local w = (width(mine[1]) + width(mine[2])) / 2
					local sep = math.abs((mine[1].Position - mine[2].Position):Dot(axis))
					-- two leaves meeting in the middle sit w apart; each slid its own width away from it, 3w apart
					local want = if open then 3 * w else w
					bump(math.abs(sep - want) <= 0.25 * w and (open and "leaf_open_ok" or "leaf_shut_ok") or (open and "leaf_open_bad" or "leaf_shut_bad"))
				end
			end
		end
	end
end
for _ = 1, 160 do -- 40 s
	pcall(sweep)
	task.wait(0.25)
end
local a = function(k) return lp:GetAttribute(k) or 0 end
return string.format("%s WC leaves: open ok %d bad %d, shut ok %d bad %d; host line events %d (head ok %d)",
	(a("leaf_open_ok") > 0 and a("leaf_open_bad") == 0 and a("leaf_shut_bad") == 0) and "PASS" or "FAIL",
	a("leaf_open_ok"), a("leaf_open_bad"), a("leaf_shut_ok"), a("leaf_shut_bad"), a("hostline_events"), a("hostline_head"))
```

Pass for WC: at least one sample with a door open and its leaves 3 widths apart, none bad in either state. If no door
opened during the 40 s, run it again; arrivals come every 15 to 35 s once there is room. The leaf measure assumes
two leaves that meet at the door's middle (Core.luau builds them as `{ leaves = 2 }`).

**What Z reads for item 3** (from W): `arr_lobby` above 0, `arr_open` equal to `arr_lobby` (every arrival appeared while
a door of its floor was open), `arr_early` 0 (none before the slide finished, `Kit.Lifts.SlideTime`), `lift_open_151` and
`lift_open_150` above 0, `lift_timeout` 0 (no door stayed open to its `OpenHold` limit: closed by done or close), the
longest open spell `lift_maxopen`, `left_lobby` above 0 and `left_other` 0 (guests vanish only in a lobby, after the
doors shut; in the stub, departing guests vanish in the lobby once the doors close).

Departures gathering first: on a departure the lobby already holds the party when the door opens. B1 (item 19)
counts the customers inside the lobby box when it fires.

Capture 1 (step 10): the main lift lobby with a door open and guests in the lobby. Camera from the CAMS snippet, name
`lobby`. It should show the two leaves of one door slid apart into the wall and the party on the spots just inside.

### Item 4. The host's greeting

What to check: the greet spots clear the door path and the desk (E2, Edit); the bow and the two-line bubble show; a
player leaving the core is greeted once.

**H (Server then Client, P first): the player leaves the core twice.** The test player spawns inside the core, so
the first exit is the first leave.

Step H1 (Server, P first): put the player in the core and print the two walk targets.

```lua
local plr = game.Players:GetPlayers()[1]
local root = plr.Character.HumanoidRootPart
local doorX = (Plan.CORE_DOOR[1] + Plan.CORE_DOOR[2]) / 2
local inside = Kit.world(doorX, Plan.CORE[2] + 8, Plan.Z_MAIN)
local outside = Kit.world(doorX, Plan.CORE[2] - 10, Plan.Z_MAIN)
root.CFrame = CFrame.new(inside + Vector3.new(0, 4, 0))
log:SetAttribute("h_base_other", A("bows_other"))
log:SetAttribute("h_base_all", A("bows"))
return string.format("INFO H1 player set inside the core. Bows so far: %d (other than for a party: %d). character_navigation out to x=%.2f y=%.2f z=%.2f, later back in to x=%.2f y=%.2f z=%.2f",
	A("bows"), A("bows_other"), outside.X, outside.Y, outside.Z, inside.X, inside.Y, inside.Z)
```

Step H2: `character_navigation` (Client) to the printed "out" point, wait 12 s. Step H3 (Server, P first):

```lua
local d = A("bows_other") - A("h_base_other")
local a = A("bows") - A("h_base_all")
return string.format("%s H3 first exit: %d bows for the player (any bow since: %d; a party may have arrived)", d == 1 and "PASS" or "FAIL", d, a)
```

Step H4: stay out 15 s and run H3 again: still 1 (greeted once, not repeatedly). Step H5: `character_navigation` back to
the "in" point, then out again to the "out" point, 12 s, H3: now 2.

Client side: after H2 run in Client

```lua
local lp = game:GetService("Players").LocalPlayer
return "INFO host line events " .. (lp:GetAttribute("hostline_events") or 0) .. ", with a head " .. (lp:GetAttribute("hostline_head") or 0)
	.. ", line " .. game:GetService("ReplicatedStorage").DalbitHouse:GetAttribute("HostLine")
```

Pass: H3 reads exactly 1 after the first exit (and still 1 after the wait), 2 after the second; the client's
`hostline_events` grows by one per bow (WC must be running first) and the line is the two-line text of
`Kit.Npc.Client.HostLine` (a newline in it). Z also reads `bows_party` above 0: a party's greeting happened at its spot.

Capture 2 (step 10): the greeting. Camera preset `greet`: set the Client camera, wait 2.5 s, then trigger an exit
(H2 again) and capture within 3 s of the bow. It should show the host bowing, the bubble over the host's head (two
lines), and a party or the player standing on the spots clear of the desk and the core door. The bubble is shown by
`TextChatService:DisplayBubble`; if Studio's capture does not draw it, the `hostline_head` counter is the measurable
proxy and the user confirms the bubble by eye.

### Item 5. Seat approaches at every group type; UMBRA at radius 1.5; the forced sit

What to check: a path from the floor's arrival point reaches an approach point of every group type, with the agent
radius Life uses (`AgentRadius` on the aisles, `AgentRadiusUmbra` into UMBRA); the communal counter reaches; the forced
sit sets a failed walker onto its first approach.

E3 (Edit) covers the approach points on the floor. **S (Server, P first), step 7:** the paths.

```lua
local PFS = game:GetService("PathfindingService")
local SG = require(SSS.DalbitNpcs.SeatGroups)
local NW = require(SSS.DalbitNpcs.NpcWalk)
local SAMPLE = 6 -- seats per zone and type; set math.huge for every seat (several minutes)
local cfg = table.clone(C)
cfg.AgentHeight, cfg.FloorExclude = Plan.AVATAR_H, { house, crowd }
-- the one write: hold the three swing doors open for the test (Life does the same for its walks); restored below
-- (door_* counters and 'set onto' warnings during this minute may be S's doing, not Life's)
local held = {}
for name in C.Doors do
	local d = building:FindFirstChild(name, true)
	if d then held[d] = d:GetAttribute("HoldOpen"); d:SetAttribute("HoldOpen", true) end
end
task.wait(Kit.Detail.SWING_TIME + C.DoorSettle)
local arrivals = { [L.MAIN] = Plan.ARRIVAL_MAIN, [L.LOWER] = Plan.ARRIVAL_LOWER }
local function floorPt(p, z)
	local hit = workspace:Raycast(Kit.world(p[1], p[2], z + Plan.AVATAR_H), Vector3.new(0, -2 * Plan.AVATAR_H, 0))
	return hit and hit.Position or Kit.world(p[1], p[2], z)
end
local stat, fails = {}, {}
local picked = {}
for _, g in SG.scan(building, C) do
	local ty = (string.match(g.key, "[^.]+$") or g.key):match("^%a+")
	local k = g.zone .. " " .. ty
	picked[k] = picked[k] or {}
	for _, s in g.seats do
		if #picked[k] < SAMPLE then table.insert(picked[k], { s = s, venue = g.venue }) end
	end
end
for k, list in picked do
	local ok, n = 0, 0
	for _, e in list do
		local s = e.s
		local f = HR.floorAt(zOf(s.Position), L.Floors)
		local from = floorPt(arrivals[f], L.Floors[f].z) + Vector3.new(0, Plan.AVATAR_H / 2, 0)
		local radius = if C.NarrowVenues[e.venue] then C.AgentRadiusUmbra else C.AgentRadius
		local reached = false
		for i, goal in NW.approaches(s, cfg) do
			if i > C.TargetTries then break end
			local path = PFS:CreatePath({ AgentRadius = radius, AgentHeight = Plan.AVATAR_H, AgentCanJump = false, AgentCanClimb = false })
			pcall(path.ComputeAsync, path, from, goal + Vector3.new(0, Plan.AVATAR_H / 2, 0))
			if path.Status == Enum.PathStatus.Success then
				local w = path:GetWaypoints()
				local e2 = w[#w].Position
				if Vector2.new(e2.X - goal.X, e2.Z - goal.Z).Magnitude <= 1 then reached = true break end -- the gate's end tolerance
			end
		end
		n += 1
		if reached then ok += 1 else table.insert(fails, s:GetFullName()) end
		if n % 4 == 0 then task.wait() end
	end
	stat[k] = ok .. "/" .. n
end
for d, was in held do
	-- not while a house body is at the door: Life may be walking it through (DoorSwing would start closing it)
	local reach = d:GetAttribute("Reach") or C.PlayerNear
	local t0 = os.clock()
	local function near()
		for _, m in bodies(house) do if (m.HumanoidRootPart.Position - d:GetPivot().Position).Magnitude < reach then return true end end
		return false
	end
	while os.clock() - t0 < 20 and near() do task.wait(0.5) end
	d:SetAttribute("HoldOpen", was)
end
local keys = {}
for k in stat do table.insert(keys, k) end
table.sort(keys)
local lines = {}
for _, k in keys do table.insert(lines, k .. " " .. stat[k]) end
say(#fails == 0, "S approach paths", (#fails == 0 and "every sampled seat reached" or #fails .. " seats not reached: " .. table.concat(fails, ", ", 1, math.min(#fails, 8))) .. "\n" .. table.concat(lines, "\n"))
return table.concat(out, "\n")
```

The wait is one swing (`Kit.Detail.SWING_TIME`) plus `DoorSettle`, as the pathfinding gate does. Pass: every sampled seat of every type is reached by
one of its first `TargetTries` approaches (ending within 1 stud of it, the walkability gate's rule), UMBRA's at radius
1.5, ECLIPSE's seats (the club's `Eclipse` venue) and the communal `Rows` at the aisle radius. A zone or type that
fails: re-run it at radius 1.5 down to 1 to tell a navmesh limit (the 4-stud voxels, README section 19) from a missing
approach before reporting.

The forced sit (a failed walker is set onto its seat's first approach, then sits): it cannot be forced without moving the
building. It is observed when it happens: L shows `set onto its place` warnings with a reason (`NoPath` or `Stuck`)
and the watcher shows no guest ending a table walk unseated; if L shows none, the rule is covered only by the offline
test `studio/npc/tests/life.luau`. Report it that way.

Capture: none.

### Item 6. Hoods and vents respond at NPC tables

What to check: at a table where an NPC sits, the hood lowers by `HOOD_DROP` and its light warms to
`LightColorSeated`; a terrace vent rises by `VENT_RISE`; both against a free table of the same kind.

**Q (Server, P first), step 5.**

```lua
local D = Kit.Detail
local rows = { hood = { occ = {}, free = {} }, vent = { occ = {}, free = {} } }
local lightSeated, lightFree, lightBad = 0, 0, {}
for _, sc in building:GetDescendants() do
	if sc:IsA("Script") and sc.Name == "SeatResponse" then
		local tbl = sc.Parent
		local hood, vent = tbl:FindFirstChild("HoodAssembly"), tbl:FindFirstChild("VentAssembly")
		local seats, npcSits = {}, false
		for _, d in tbl:GetDescendants() do if d:IsA("Seat") then table.insert(seats, d) end end
		local occupied = false
		for _, s in seats do
			if s.Occupant then
				occupied = true
				if s.Occupant:IsDescendantOf(house) then npcSits = true end
			end
		end
		local ref = hood and hood:FindFirstChild("Hood")
		if vent then -- a part that moves whole, not a stretching post
			for _, d in vent:GetDescendants() do
				if d:IsA("BasePart") and d.Name ~= "Rod" and not string.match(d.Name, "^Post_") then ref = d break end
			end
		end
		if ref and #seats > 0 and (not occupied or npcSits) then
			local rel = ref.Position.Y - seats[1].Position.Y
			table.insert(rows[hood and "hood" or "vent"][occupied and "occ" or "free"], rel)
			local light = hood and hood:FindFirstChild("Hood") and hood.Hood:FindFirstChild("HoodLight")
			if light then
				if occupied then
					lightSeated += 1
					if light.Color ~= Kit.LightColorSeated then table.insert(lightBad, tbl:GetFullName()) end
				else lightFree += 1 end
			end
		end
	end
end
local function mean(t) local s = 0 for _, v in t do s += v end return #t > 0 and s / #t or nil end
for kind, expect in { hood = -D.HOOD_DROP, vent = D.VENT_RISE } do
	local o, f = mean(rows[kind].occ), mean(rows[kind].free)
	local delta = o and f and o - f
	say(delta ~= nil and math.abs(delta - expect) <= 0.15, "Q " .. kind, string.format("%d NPC-occupied tables, %d free: mean height over the seat differs by %s (expected %.2f)",
		#rows[kind].occ, #rows[kind].free, delta and string.format("%.2f", delta) or "n/a (no NPC table of this kind or no free one)", expect))
end
say(lightSeated > 0 and #lightBad == 0, "Q hood light", lightSeated .. " occupied hoods, " .. #lightBad .. " not at LightColorSeated; " .. lightFree .. " free hoods compared")
return table.concat(out, "\n")
```

Pass: the occupied-minus-free mean height over the seat equals `-HOOD_DROP` for hoods and `+VENT_RISE` for vents within
0.15 studs, and every occupied hood's light is `Kit.LightColorSeated`. The tween takes `Kit.Detail.TWEEN_TIME`; a
table that was seated less than that long reads in between. At 3:30 the warm-start tables have been seated for
minutes. If no NPC sits at a terrace vent table (Portal.Terrace), re-run Q later; the terrace tables fill from arrivals.

Capture: none.

### Item 7. The swing doors open for NPC walks and close after

What to check: each of `Kit.Npc.Doors` (FlushDoorLeaf, Bookcase_Hwa, Bookcase_Eclipse) opens during an NPC walk through
it (`HoldOpen` set by Life, then `Open` true) and is shut and unheld again when no walker needs it.

Measured by W (`door_open_<name>` and `door_hold_<name>` counted at each rising edge) and by Z, which reads the doors'
current state. Pass: every door has at least one open cycle in the run; at the readout each door is `Open` false and
`HoldOpen` nil unless an NPC is walking through it at that moment. Z prints which.

Doors open for a player's prompt too: the player did not touch any in this run. The Umbra bookcases cycle when a
lower server serves UMBRA or a party goes to UMBRA; ECLIPSE's flush door when a party goes to or leaves the club.

Capture: none.

### Item 8. Cross-floor parties use the stair; HWA parties reach UMBRA and ECLIPSE

What to check: customers first seen on the main floor that later stand or sit on the lower floor passed through
heights between the floors (the stair), and some of them sat in UMBRA and some reached ECLIPSE's pit or seats.

Measured by W: `cross_main_lower` (main-first customers seen on the lower floor), `cross_ok` (of them, at least 3
samples between the floors, 0.5 s apart: they walked the stair), `cross_teleport` (none), `reach_umbra` and
`reach_eclipse` (main-first customers that sat in `Lower.Umbra`, or sat in `Lower.Eclipse` or stood in the pit).
Pass (Z): `cross_ok` above 0, `cross_teleport` 0, `reach_umbra` above 0, `reach_eclipse` above 0. A 25-minute run sees
several: 5 of the 13 itinerary weights go on from HWA, and a warm party leaves its first leg 10 s to 12 minutes in.
`jumps` and `jump_last` (Z) catch any other teleport.

Capture: none.

### Item 9. Servers: table points, pickups, CarryTray and Tablet; counter gaps at every post

What to check: the servers' table points and pickups are on the floor (E3 and E2, Edit); during service the pickups
at the pass and the service lift are visited and the tray and tablet animations play; posted staff stand
`CounterGap` from their counter.

Measured by W and by T.

**T (Server, P first): posts and the animation tally, 90 s, step 5.** Covers items 9, 10 and 12.

```lua
-- counter rect of each posted staff's post, as Life's POSTS table (Life.server.luau); the stations and pickups are not counters
local RECT = { HostDesk = Plan.HOST_DESK, KitchenLine = Plan.KITCHEN_WEST, Pass = Plan.KITCHEN_PASS, GlassBar = Plan.BAR_COUNTER,
	UmbraBar = Plan.UMBRA_BAR, ServiceBar = Plan.SERVICE_BAR, CoatCheck = Plan.COAT_CHECK, Podium = Plan.SECURITY_PODIUM,
	VipStand = Plan.VIP_HOST_STAND }
local seatedBy, overlayOver, brokeSit, seatedN, off = {}, 0, 0, 0, {}
local playedBy = {} -- roster name -> set of animation names seen
local firstOff, lastSeat = {}, {}
for _ = 1, 180 do -- 90 s at 0.5 s
	for name, m in staff do
		if m then
			local t = tracks(m)
			playedBy[name] = playedBy[name] or {}
			for n, id in ID do if t[id] then playedBy[name][n] = true end end
		end
	end
	for _, m in bodies(house) do
		if not isStaff[m.Name] then
			local h = m:FindFirstChildOfClass("Humanoid")
			local seat = h.SeatPart
			if seat then
				local t = tracks(m)
				local over, base = nil, t["rbxassetid://" .. C.Default.Sit]
				for _, n in { "Eat", "Drink", "Chat", "Laugh", "Toast", "Grill" } do if t[ID[n]] then over = n end end
				if lastSeat[m] ~= seat then -- a new seat (a party moved on, a club guest sat again): measure from its own start
					lastSeat[m] = seat
					firstOff[m] = m.HumanoidRootPart.Position - seat.Position
				end
				if over then
					seatedBy[over] = (seatedBy[over] or 0) + 1
					overlayOver += 1
					if not base then brokeSit += 1 end
				end
				off[m] = math.max(off[m] or 0, (m.HumanoidRootPart.Position - seat.Position - firstOff[m]).Magnitude)
				seatedN += 1
			end
		end
	end
	task.wait(0.5)
end
-- item 12: overlays play over the Sit track and the guest stays put
local moved = 0
for _, v in off do if v > 0.25 then moved += 1 end end
local kinds = 0
for _ in seatedBy do kinds += 1 end
say(overlayOver > 0 and brokeSit == 0 and moved == 0 and kinds >= 3, "T/12 seated activities",
	string.format("%d guest-samples with an overlay (%d kinds), %d without the Sit track under them, %d guests shifted > 0.25 studs on their seat", overlayOver, kinds, brokeSit, moved))
-- item 9: posted staff at the counter gap
local bad, lines = {}, {}
for _, e in C.Staff do
	local m, r = staff[e.name], RECT[e.post]
	if m and r then
		local x, y = planXY(m.HumanoidRootPart.Position)
		local g = rectDist(r, x, y)
		table.insert(lines, string.format("%s %.2f", e.name, g))
		if math.abs(g - C.CounterGap) > 0.25 then table.insert(bad, e.name) end
	end
end
say(#bad == 0, "T/9 counter gaps", "CounterGap " .. string.format("%.2f", C.CounterGap) .. "; off by more than 0.25: " .. table.concat(bad, ",") .. "\n" .. table.concat(lines, ", "))
-- items 9 and 10: the work loops
local function played(name, an) return playedBy[name] and playedBy[name][an] end
local work = {}
for _, e in C.Staff do
	local w = e.work and C.Work[e.work]
	if w and e.role ~= "Dj" then
		local any = false
		for an in w.anims do if ID[an] and played(e.name, an) then any = true end end
		if not any then table.insert(work, e.name) end
	end
end
say(#work == 0, "T/9 work loops", "posted staff with none of their work animations seen in 90 s: " .. table.concat(work, ","))
local tablet = 0
for _, e in C.Staff do if e.work == "Watch" and played(e.name, "Tablet") then tablet += 1 end end
say(tablet >= 1, "T/10 door staff Tablet", tablet .. " of the door staff (coat check, security, VIP host) played Tablet in 90 s")
-- item 10: the hall DJ at the console
local dj = staff.HallDj
if dj then
	local x, y = planXY(dj.HumanoidRootPart.Position)
	local ahead = Kit.world(Plan.DJ_FRONT[1], Plan.DJ_FRONT[2], 0) - Kit.world(Plan.DJ_SPOT[1], Plan.DJ_SPOT[2], 0)
	local look = dj.HumanoidRootPart.CFrame.LookVector
	local face = Vector3.new(look.X, 0, look.Z).Unit:Dot(Vector3.new(ahead.X, 0, ahead.Z).Unit)
	local loops = {}
	for an in C.Work.Dj.anims do if played("HallDj", an) then table.insert(loops, an) end end
	say(math.sqrt((x - Plan.DJ_SPOT[1]) ^ 2 + (y - Plan.DJ_SPOT[2]) ^ 2) <= C.SpotReach and face > 0.9 and #loops >= 1, "T/10 hall DJ",
		string.format("%.2f studs from DJ_SPOT, facing DJ_FRONT dot %.2f, DJ loops seen: %s (a rotation of 10 to 25 s each: expect 3 in 90 s)", math.sqrt((x - Plan.DJ_SPOT[1]) ^ 2 + (y - Plan.DJ_SPOT[2]) ^ 2), face, table.concat(loops, ",")))
end
return table.concat(out, "\n")
```

Pass for T: lines `T/9 counter gaps`, `T/9 work loops`, `T/10 door staff Tablet`, `T/10 hall DJ` and `T/12 seated activities` all PASS. The
DJ lines need the hall DJ to have been standing there 90 s: at least one DJ loop playing, more if the rotation fell
in the window. Posted staff's gap is a position check; whether the hands reach the counter (`CounterGap` was tuned in
Play) is a look: Capture 3 below, or any capture that has a counter in it.

Server tally from W, read by Z: `tablet` and `carry` above 0, `pickup_Pass` above 0 and `pickup_ServiceLift` above 0
(a Serve trip that went by its pickup before the tray was carried), `carry_nopickup` 0, and `umbra_visit` above 0
(item 18's servers reaching UMBRA).

Capture: none.

### Item 10. The hall DJ at the console; door staff's occasional Tablet

Covered by T (`T/10` lines). Pass as stated there. Capture: none.

### Item 11. Club guests dance facing the console, sit, regroup in the vestibule and leave

What to check: customers in the pit face the DJ console within the jitter; guests sit in ECLIPSE seats; a leaving
club party gathers in the vestibule inside the flush door; guests leave by lift.

Measured by W: `club_dance` (customer dance samples in the pit) with `club_dance_bad` (facing more than
`2 * FaceJitter` degrees off the console), `club_sit` (customers seated in `Lower.Eclipse`), `club_regroup` (samples with at
least two unseated guests within `2 * PartyGap` of the regroup spot inside the flush door,
`HouseRules.regroupSpot(Plan, AisleGap)`). Leaving is the lift counters of item 3. Pass (Z): `club_dance` above 0 and
`club_dance_bad` below 5 percent of it, `club_sit` above 0, `club_regroup` above 0, no `left_other`.

A house club guest exists only when an itinerary reaches ECLIPSE (4 of the 13 itinerary weights, by a warm start, or
after an HWA leg ends). Expect the counters to start rising after about 10 minutes.

Capture 3 (step 10): the pit. Camera preset `pit`. It should show the dancers and the house guests mixed on the
floor, all facing the DJ console, no two bodies overlapping, someone seated at the rim.

### Item 12. Seated activities play over the sit pose without breaking it

Covered by T (`T/12 seated activities`). Pass as stated there: overlays of at least 3 kinds seen on seated guests, each
with the Sit track still playing under it, no seated guest shifting more than 0.25 studs on its seat during the
window. Capture: none (T's numbers are the check; a still frame cannot show the pose staying unbroken).

### Item 13. WallaLevel once 5d's Sound_Dining, Sound_Hwa and Sound_Umbra exist

**Walla (Server, P first)**, any time after 3:00 (the level follows the seated count every `ControlTick`).

```lua
local SG = require(SSS.DalbitNpcs.SeatGroups)
local groups = SG.scan(building, C)
local seatedBy, capBy = {}, {}
for _, g in groups do
	capBy[g.zone] = (capBy[g.zone] or 0) + g.capacity
	for _, s in g.seats do if s.Occupant then seatedBy[g.zone] = (seatedBy[g.zone] or 0) + 1 end end
end
local expectedBy = HR.walla(seatedBy, capBy, C)
local any = false
for name, expected in expectedBy do
	local model = find(building, string.format(C.WallaModel, name))
	if not model then
		table.insert(out, "INFO Walla " .. name .. ": no " .. string.format(C.WallaModel, name) .. " in the Building (5d's round 3 has not landed): not checkable yet")
	else
		any = true
		local level = model:GetAttribute(C.WallaAttribute)
		say(level ~= nil and math.abs(level - expected) <= 0.1, "Walla " .. name, string.format("%s = %s, expected %.2f from the seated count", C.WallaAttribute, tostring(level), expected))
	end
end
return table.concat(out, "\n")
```

Pass: for each zone whose model exists, the attribute is within 0.1 of the seated count over `WallaFull` of the
zone's seats. If no model exists, the item stays open (not failed): the zones are provisional until 5d's round 3, and 6a
sets nothing on a missing model.

Capture: none.

### Item 14. A seated player gets one Visit; player tables evict NPC parties, which pay and walk out

What to check: a player sitting at a free table in a zone a server covers gets one server visit with the tablet and no
second one during the sitting; when a player takes a free table and a zone drops under `FreeTablesFloor` free
tables, NPC parties there leave early (pay, walk to the lift, vanish in the lobby).

**V (Server, P first), step 8 (2 minutes):** the Visit.

```lua
local SG = require(SSS.DalbitNpcs.SeatGroups)
local plr = game.Players:GetPlayers()[1]
local char = plr.Character
local hum = char.Humanoid
local ZONE = next(C.Areas) -- the zone Kit splits into two service areas: the main dining room
local best
for _, g in SG.scan(building, C) do
	if g.zone == ZONE then
		local free = true
		for _, s in g.seats do if s.Occupant or not Claims.isFree(s) then free = false end end
		if free then
			local x, y = planXY(g.centre)
			-- clear of NPCs
			local near = false
			for _, m in bodies(house) do
				local px, py = planXY(m.HumanoidRootPart.Position)
				if math.sqrt((px - x) ^ 2 + (py - y) ^ 2) < C.PlayerNear + 4 then near = true end
			end
			if not near then best = g break end
		end
	end
end
if not best then return "FAIL V no free table in " .. ZONE .. " clear of NPCs; try again in a minute" end
local seat = best.seats[1]
char:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
task.wait(0.3)
seat:Sit(hum)
task.wait(1)
if hum.SeatPart ~= seat then return "FAIL V the player did not sit at " .. best.key end
log:SetAttribute("v_table", best.key)
log:SetAttribute("v_visits", 0)
local cx, cy = planXY(best.centre)
task.spawn(function()
	local was = {}
	for _ = 1, 240 do -- 120 s
		for _, e in C.Staff do
			if e.role == "Server" then
				local m = staff[e.name]
				if m then
					local x, y = planXY(m.HumanoidRootPart.Position)
					local acting = tracks(m)[ID.Tablet] ~= nil and math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) <= C.PlayerNear + C.ServeGap
					if acting and not was[e.name] then bump("v_visits") end
					was[e.name] = acting
				end
			end
		end
		task.wait(0.5)
	end
	log:SetAttribute("v_done", true)
end)
return "INFO V sat at " .. best.key .. "; read v_visits after 120 s (Z, or the one-liner below)"
```

Read after 2 minutes (Server, P first): `return (A("v_visits") == 1 and "PASS" or "FAIL") .. " V visits at the player's table in 120 s: " .. A("v_visits") .. " (done: " .. tostring(log:GetAttribute("v_done")) .. ")"`. Then stand the player up: `game.Players:GetPlayers()[1].Character.Humanoid.Sit = false`.

Pass: exactly 1 Visit (a server with the Tablet playing at the table within about a minute, `ActTime.Visit` seconds long) and
no second one while the player stays seated. The visit is posted only in a zone some server covers; the zone V uses (`next(Kit.Npc.Areas)`, Main.Dining today) is
covered. If 0 after 120 s the queue was long or the zone not covered: check which servers the table's area names.

**EV (Server, P first), step 9:** the eviction. Run it as a census first; it sits the player only when a zone qualifies.

```lua
local SG = require(SSS.DalbitNpcs.SeatGroups)
local zones = {}
for _, g in SG.scan(building, C) do
	local z = zones[g.zone] or { tables = 0, free = 0, npc = 0, groups = {} }
	zones[g.zone] = z
	z.tables += 1
	local anyOcc, npc = false, false
	for _, s in g.seats do
		local o = s.Occupant
		if o then anyOcc = true; if o:IsDescendantOf(house) then npc = true end end
		if not Claims.isFree(s) then anyOcc = true end
	end
	if not anyOcc then z.free += 1; table.insert(z.groups, g) end
	if npc then z.npc += 1 end
end
local pick, lines = nil, {}
for name, z in zones do
	local required = math.min(z.tables, C.FreeTablesFloor)
	local qualifies = z.npc >= 1 and z.free == required and #z.groups > 0
	table.insert(lines, string.format("%s: %d tables, %d free, %d NPC, must keep %d free%s", name, z.tables, z.free, z.npc, required, qualifies and "  <- qualifies" or ""))
	if qualifies and (not pick or z.tables < zones[pick].tables) then pick = name end
end
table.sort(lines)
if not pick then
	return "INFO EV no zone is exactly at its floor with an NPC table; run again in a minute (Lower.Bar usually qualifies when NPCs hold two of its four tables)\n" .. table.concat(lines, "\n")
end
local g = zones[pick].groups[1]
local plr = game.Players:GetPlayers()[1]
local seat = g.seats[1]
plr.Character:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
task.wait(0.3)
seat:Sit(plr.Character.Humanoid)
task.wait(1)
log:SetAttribute("ev_zone", pick)
log:SetAttribute("ev_npc_before", zones[pick].npc)
log:SetAttribute("ev_left_before", A("left_lobby"))
log:SetAttribute("ev_t", os.clock())
return "INFO EV sat at " .. g.key .. " in " .. pick .. " with " .. zones[pick].npc .. " NPC tables; read again in 3 minutes\n" .. table.concat(lines, "\n")
```

Read after 3 minutes (Server, P first):

```lua
local SG = require(SSS.DalbitNpcs.SeatGroups)
local zone, n = log:GetAttribute("ev_zone"), 0
local playerSeat = game.Players:GetPlayers()[1].Character.Humanoid.SeatPart
for _, g in SG.scan(building, C) do
	if g.zone == zone then for _, s in g.seats do if s.Occupant and s.Occupant:IsDescendantOf(house) then n += 1 break end end end
end
return string.format("%s EV %s: NPC tables %d before, now about %d (counted by seated tables); %d guests left through a lobby meanwhile; the player still seated: %s",
	(n < A("ev_npc_before")) and "PASS" or "FAIL", tostring(zone), A("ev_npc_before"), n, A("left_lobby") - A("ev_left_before"), tostring(playerSeat ~= nil))
```

Then stand the player up. Pass: the NPC tables in that zone dropped by at least one within 3 minutes and guests left by
lift meanwhile (they pay first, so allow `PayWait` 40 s plus the walk). Players standing near a table never evict (the
code counts only seated players): not tested. If no zone qualifies for the whole active window, report the eviction
rule as covered only by the offline seating test and the simulated evening in `studio/npc/tests/run.luau`, with the
census lines as evidence, and ask the user to sit at tables in Lower.Bar by hand if they want it seen.

Capture: none.

### Item 15. The warm start fills about 36 customers; a long session keeps every party within its bounds

Warm fill: R1's `R1/15 warm fill` line at 1:30 (30 to Cap customers).

The long session: watchers W (left running) and snippet **Z (Server, P first), step 13**, the readout of everything
the watchers counted. Run Z once at about 25:00 to see progress and once at 45:00.

```lua
local run = os.clock() - A("w_start")
local WALK = 120 -- s, the runbook's tolerance for one walk: the longest walk in the building (about 250 studs) at C.WalkSpeed is about 30 s, allowed four times over
local function legMax(v)
	local p = C.Venues[v]
	return (p.host and C.GreetWait or 0) + C.SeekTries * WALK + (p.order and C.OrderWait + C.FoodWait + C.PayWait or 0) + p.stay[2]
end
local bound = 0
for key in C.Itineraries do
	local legs = string.split(key, ">")
	local total = C.ArriveLimit + (#legs - 1) * (WALK + C.RegroupWait) + C.LiftTries * C.LiftWait + WALK + C.BoardPatience
	for _, v in legs do total += legMax(v) end
	bound = math.max(bound, total)
end
local idleLimit = C.LiftWait * C.LiftTries + C.ArriveLimit
local function line(ok, id, msg) say(ok, id, msg) end
-- 15: stability
line(A("age_max") <= bound, "Z/15 party age", string.format("oldest customer %.0f s (%s); longest itinerary bound %.0f s; run %.0f s", A("age_max"), tostring(log:GetAttribute("age_name")), bound, run))
if run < bound then table.insert(out, string.format("INFO Z/15 the run (%.0f s) is shorter than the longest itinerary (%.0f s): the long-session half of item 15 stays open until it is", run, bound)) end
line(A("idle_max") <= idleLimit, "Z/15 stuck standing", string.format("longest time a customer stood unseated, still and not acting: %.0f s (%s); limit %.0f s (a lift wait plus the arrival limit)", A("idle_max"), tostring(log:GetAttribute("idle_name")), idleLimit))
line(A("cust_max") <= C.Cap, "Z/15 cap", "customers at most " .. A("cust_max") .. " (Cap " .. C.Cap .. "), now " .. A("cust_now"))
line(A("jumps") == 0, "Z/15 teleports", A("jumps") .. " jumps over " .. 2 * C.WalkSpeed * 0.5 .. " studs in 0.5 s; last: " .. tostring(log:GetAttribute("jump_last")) .. " (each must match a 'set onto' warning from L)")
line(A("w_errors") == 0, "Z/watcher", A("w_errors") .. " sample errors " .. tostring(log:GetAttribute("w_error_last")))
-- 3: lifts
line(A("arr_lobby") > 0 and A("arr_open") == A("arr_lobby") and A("arr_early") == 0, "Z/3 arrivals", string.format("%d arrivals in a lobby, %d with a door open, %d after the slide, %d early (%s)", A("arr_lobby"), A("arr_open"), A("arr_slid"), A("arr_early"), tostring(log:GetAttribute("arr_early_last"))))
line(A("lift_open_" .. L.MAIN) > 0 and A("lift_open_" .. L.LOWER) > 0, "Z/3 both floors", string.format("door openings main %d, lower %d", A("lift_open_" .. L.MAIN), A("lift_open_" .. L.LOWER)))
line(A("lift_timeout") == 0, "Z/3 doors close", string.format("%d doors stayed open to the OpenHold limit (%d s); the longest open spell %.1f s", A("lift_timeout"), L.OpenHold, A("lift_maxopen")))
line(A("left_lobby") > 0 and A("left_other") == 0, "Z/3 departures", string.format("%d guests removed in a lobby, %d elsewhere (%s)", A("left_lobby"), A("left_other"), tostring(log:GetAttribute("vanish_last"))))
-- 4: the host
line(A("bows_party") > 0, "Z/4 party bows", A("bows_party") .. " bows with a party at the greet spots, " .. A("bows_other") .. " for the player (H counts those)")
-- 7: doors
for name in C.Doors do
	local d = building:FindFirstChild(name, true)
	line(A("door_open_" .. name) > 0, "Z/7 " .. name, string.format("opened %d times (held %d); now Open=%s HoldOpen=%s", A("door_open_" .. name), A("door_hold_" .. name), tostring(d and d:GetAttribute("Open")), tostring(d and d:GetAttribute("HoldOpen"))))
end
-- 8: cross-floor
line(A("cross_ok") > 0 and A("cross_teleport") == 0, "Z/8 stair", string.format("%d main-first customers reached the lower floor: %d on the stair, %d without it", A("cross_main_lower"), A("cross_ok"), A("cross_teleport")))
line(A("reach_umbra") > 0 and A("reach_eclipse") > 0, "Z/8 venues", string.format("HWA parties reached UMBRA %d, ECLIPSE %d", A("reach_umbra"), A("reach_eclipse")))
-- 9: servers
line(A("tablet") > 0 and A("carry") > 0, "Z/9 animations", string.format("Tablet %d, CarryTray %d", A("tablet"), A("carry")))
line(A("pickup_Pass") > 0 and A("pickup_ServiceLift") > 0 and A("carry_nopickup") == 0, "Z/9 pickups", string.format("tray trips via the pass %d, via the service lift %d, with no pickup %d", A("pickup_Pass"), A("pickup_ServiceLift"), A("carry_nopickup")))
-- 11: the club
line(A("club_dance") > 0 and A("club_dance_bad") * 20 <= A("club_dance"), "Z/11 facing", string.format("%d dance samples in the pit, %d facing wrong", A("club_dance"), A("club_dance_bad")))
line(A("club_sit") > 0, "Z/11 sit", A("club_sit") .. " house guests sat in ECLIPSE")
line(A("club_regroup") > 0, "Z/11 regroup", A("club_regroup") .. " samples with two or more guests gathered inside the flush door")
-- 18: the club crowd and the house
line(A("overlap") == 0, "Z/18 dancers on guests", A("overlap") .. " samples of a club dancer within " .. C.NpcScale .. " studs of a house guest (" .. tostring(log:GetAttribute("overlap_last")) .. ")")
line(A("crowd_sit") > 0 and A("crowd_sit_dancing") == 0, "Z/1 crowd cycle", string.format("dancers seated in %d samples (%d of them playing a dance), standing in %d", A("crowd_sit"), A("crowd_sit_dancing"), A("crowd_stand")))
line(A("umbra_visit") > 0 and A("umbra_wall_visit") > 0, "Z/18 UMBRA servers", string.format("server Tablet visits to UMBRA tables %d, to booths or banquettes %d", A("umbra_visit"), A("umbra_wall_visit")))
-- 19
table.insert(out, string.format("INFO Z/19 PUSH and trap B1 results are read from their own snippets; trap counters: %s", tostring(log:GetAttribute("trap_last"))))
return table.concat(out, "\n")
```

Pass for item 15: `Z/15` lines all PASS, and L shows none of "never came out", "no lift came", "sent out", "could not walk" (no
party stuck in Arrive, no lift failing, no thread erroring), over a run at least as long as the longest itinerary
(printed in the `INFO` line: with the walk tolerance it is about an hour, against about 35 minutes for the longest evening a party really has). A 50-minute run is shorter than that bound, so the `age` line cannot fail in it; the `stuck standing` line, the cap, the teleport count and the warnings are what discriminate. To close the long-session half, let the soak run past the printed bound. The ROADMAP gate ("a full evening without getting stuck") is a
longer run than this: report the minutes observed.

### Item 16. A Building swap re-warms the house

What to check: when `Workspace.Dalbit.Building` is replaced by another instance, Life sends everyone out, finds the
tables again and fills the house again within a few passes.

**SW (Server, P first), step 14.** This is the only way to swap a Building in Play and it is heavy: one `Clone()` of the
whole Building (about 13,500 parts) and one parenting. Do it last; it disturbs ClubLife (its seats were scanned once,
so its dancers stop finding a seat after the old Building is destroyed: expected, not a 6a failure) and the run is
over afterwards. If Studio stalls on the clone, report item 16 as not run in Play and cover it by the code reading
(`newBuilding`, `pass`).

```lua
local dalbit = workspace.Dalbit
local before = #bodies(house)
local custBefore = 0
for _, m in bodies(house) do if not isStaff[m.Name] then custBefore += 1 end end
local old = dalbit.Building
local new = old:Clone()
old.Name = "Building_Old"
new.Name = "Building"
new.Parent = dalbit -- Life's next pass sees a Building that is not the one it holds
local t0 = os.clock()
task.wait(C.ControlTick * 3)
old:Destroy()
local gone = 0
for _, m in bodies(house) do if not isStaff[m.Name] then gone += 1 end end
log:SetAttribute("sw_t", t0)
log:SetAttribute("sw_before", custBefore)
return string.format("INFO SW customers before %d, %.1f s after the swap %d (everyone out, then the warm fill); read again in 60 s", custBefore, os.clock() - t0, gone)
```

Read after 60 s (Server, P first):

```lua
local n, plain = 0, 0
for _, m in bodies(house) do if not isStaff[m.Name] then n += 1; if not lookOf[m.Name] then plain += 1 end end end
local nStaff = 0
for _, m in staff do if m and m.Parent then nStaff += 1 end end
say(n >= 30 and n <= C.Cap, "SW re-warmed", string.format("%d customers (before the swap %d, Cap %d), %d plain bodies; staff %d of %d", n, A("sw_before"), C.Cap, plain, nStaff, #C.Staff))
return table.concat(out, "\n")
```

Pass: within about a minute the customer count is back between 30 and `Cap`, with new bodies seated on the new
Building's seats (read a `Seat.Occupant` check with R1's claims lines), no "Life:" warning in L except the one the swap
may log ("the new Building's seat groups") if the clone had not finished parenting. The staff stay at their posts.

Capture: none.

### Item 17. Looks: every outfit judged from captures against its intent

What to check: every customer and staff look (40 and 17) wears the items its data lists; the garments are present; each
outfit is judged by a Sonnet subagent from captures against its intent (the clothing rule); the garments' fit and
standoff, the waistcoat's V, the apron ties at the hands, layered shoes on the Woman body, the white shirt's chest patch.

**Structure (Server, P first), step 3 or step 15:** applied items against described items for every NPC in the house.

```lua
local NpcLooks = require(SSS.DalbitNpcs.NpcLooks)
local bad, checked, noGarment = {}, 0, {}
for _, m in bodies(house) do
	local look = lookOf[m.Name]
	if look then
		checked += 1
		local want = NpcLooks.describe(look, HL.TORSO)
		local applied = m:FindFirstChildOfClass("Humanoid"):GetAppliedDescription()
		local have = {}
		for _, a in applied:GetAccessories(true) do have[a.AssetId] = true end
		local missing = {}
		for _, a in want:GetAccessories(true) do if not have[a.AssetId] then table.insert(missing, a.AssetId) end end
		if #missing > 0 then table.insert(bad, m.Name .. " lacks " .. table.concat(missing, ",")) end
		for _, kind in look.garments or {} do
			if not m:FindFirstChild("Garment_" .. kind) then table.insert(noGarment, m.Name .. ":" .. kind) end
		end
	end
end
say(#bad == 0 and #noGarment == 0, "17 items worn", checked .. " bodies checked; with a described item missing: " .. #bad .. " " .. table.concat(bad, "; ") .. "; garments missing: " .. table.concat(noGarment, ","))
return table.concat(out, "\n")
```

Pass: every body's applied accessories include every described one (shoes, layered clothes, hair) and every look with
`garments` has its `Garment_<kind>` folder. A missing id is an item that did not load (off sale, wrong kind): the name
and id tell which look to fix.

The judgement itself is b4's: it needs captures. 57 looks do not fit in a few showcase shots, so use a lineup,
the one extra write of this runbook (models in `Workspace.RunbookLineup`, removed with Play, never in the house's
folders; do it after Z and SW so nothing else is running).

**LU (Server, P first): place row `ROW` of the lineup, then capture it.** Rows of up to 8: staff first (17), then the
customers (40), 8 rows in all. Run it once per row, changing `ROW`; it clears the previous row first.

```lua
local ROW = 1
local looks = {}
for _, pool in HL.STAFF do for _, lk in pool do table.insert(looks, lk) end end
table.sort(looks, function(a, b) return a.role .. a.name < b.role .. b.name end)
for _, lk in HL.CUSTOMERS do table.insert(looks, lk) end
local lineup = workspace:FindFirstChild("RunbookLineup") or Instance.new("Folder")
lineup.Name, lineup.Parent = "RunbookLineup", workspace
lineup:ClearAllChildren()
-- a clear patch of main-floor hall for one row, found once and kept in the log
local at = log:GetAttribute("lineup_at")
if not at then
	local params = OverlapParams.new()
	local floorY = Kit.world(0, 0, Plan.Z_MAIN).Y
	local spacing = 4
	for y = 20, 230, 8 do
		for x = 20, 230, 8 do
			local c = Kit.world(x, y, Plan.Z_MAIN) + Vector3.new(0, 5, 0)
			local hit = workspace:Raycast(c, Vector3.new(0, -8, 0))
			if hit and math.abs(hit.Position.Y - floorY) < 0.5 and #workspace:GetPartBoundsInBox(CFrame.new(c + Vector3.new(0, 1, 6)), Vector3.new(8 * spacing + 2, 9, 30), params) == 0 then
				at = hit.Position
				break
			end
		end
		if at then break end
	end
	if not at then return "FAIL LU no clear patch of main floor found; pick one by hand and set `at`" end
	log:SetAttribute("lineup_at", at)
end
local spacing = 4
local rows = {}
for i, lk in looks do
	local r = (i - 1) // 8 + 1
	rows[r] = rows[r] or {}
	table.insert(rows[r], lk)
end
local names = {}
for k, lk in rows[ROW] or {} do
	local m = HL.build(lk)
	m:ScaleTo(C.NpcScale)
	local feet = at + Vector3.new((k - 4.5) * spacing, 0, 0)
	m:PivotTo(CFrame.lookAt(feet + Vector3.new(0, m.HumanoidRootPart.Size.Y / 2 + m.Humanoid.HipHeight, 0), feet + Vector3.new(0, m.HumanoidRootPart.Size.Y / 2 + m.Humanoid.HipHeight, 10)))
	m.HumanoidRootPart.Anchored = true
	m.Parent = lineup
	table.insert(names, string.format("%d %s (%s): %s", k, lk.name, tostring(lk.role), tostring(lk.intent)))
end
return string.format("INFO LU row %d of %d at %.1f,%.1f,%.1f: camera_position %.1f,%.1f,%.1f look_at %.1f,%.1f,%.1f\n%s", ROW, #rows, at.X, at.Y, at.Z,
	at.X, at.Y + 5, at.Z + 22, at.X, at.Y + 3.5, at.Z, table.concat(names, "\n"))
```

For each row: run LU with the next `ROW`; set the Client camera to the printed position and look_at, wait 2.5 s, then
`screen_capture` at the same position; hand the capture and the printed intents to the Sonnet judge. The row's guests
face the camera (+Z of the patch is the camera side, 22 studs out); the first guest is at the camera's left.

Close-ups (4 captures), by the same snippet with `ROW` replaced by a one-look list: set `looks = { <the look> }`, `k`
at 4.5, and a camera 5 studs from the torso:
- the apron: a HwaFront look, once from the back (turn the model round with `m:PivotTo(m:GetPivot() * CFrame.Angles(0, math.pi, 0))`) for the ties and knot, and once from the side for the standoff and hem;
- the chef coat's front (a Kitchen look), from the front: buttons, the flap, the white base shirt's chest patch hidden;
- the waistcoat (the UmbraBar look): from the front for the V (the WedgePart lapels' slope must open upward and outward),
  with the chest patch hidden under it;
- layered shoes on a Woman-body look (any female customer in `HL.CUSTOMERS` with `shoes`): camera low at the feet from the
  front three-quarter, the trousers falling over the shoes.

Pass: the Sonnet judge finds no outfit against its intent; the garments sit proud of the body without clipping, the
ties meet at the back near the hands' height, the V is right, shoes show under the trouser hems, no white chest patch
shows through the waistcoat or the chef front. Whatever the judge finds is b4's to fix in
`studio/npc/HouseLookData.luau` or `Garments.luau`; this runbook only supplies the captures. This item is judgment, not
measurement: only the structure snippet is a number.

### Item 18. Stragglers set onto their seats; servers reach UMBRA's wall-backed seats; club dancers never stand or sit on house guests

What to check: a guest who could not walk to its seat is set onto it (the party sits together); the lower servers
serve UMBRA's booths and banquettes (the seats against a wall, reached through the approach points); ClubLife's dancers
never stand on or sit in a house guest's place.

- Stragglers: no direct counter exists (the party state is Life's local). L's `set onto its place: NoPath` or `Stuck`
  warnings mark every straggler; for each, a customer seated at that table afterward is what the watcher cannot see
  by name. Use Claims only if R1 said claims are shared:

```lua
-- P first. Parties seated in Order, Wait, Stay or Pay whose seats are not all occupied: a straggler not yet set onto its seat
local seen, short = {}, {}
local SG = require(SSS.DalbitNpcs.SeatGroups)
for _, g in SG.scan(building, C) do
	local owner = Claims.owner(g.seats[1])
	if owner and type(owner) == "table" and owner.size and not seen[owner] and owner.state ~= "Seek" and owner.state ~= "ToSeats" and owner.state ~= "Leave" and owner.state ~= "Arrive" then
		seen[owner] = true
		local n = 0
		for _, s in g.seats do if s.Occupant and s.Occupant:IsDescendantOf(house) then n += 1 end end
		if n < owner.size then table.insert(short, string.format("party %s %s size %d seated %d at %s", tostring(owner.id), owner.state, owner.size, n, g.key)) end
	end
end
local np = 0
for _ in seen do np += 1 end
return (#short == 0 and "PASS" or "FAIL") .. " 18 stragglers: " .. np .. " seated parties checked, " .. #short .. " with a guest not in a seat (a guest may still be walking; run twice, 20 s apart): " .. table.concat(short, "; ")
```

  Pass: no party appears short on two runs 20 s apart (a guest that long in a seated party's state is a straggler that
  was not set onto its seat). If Claims is not shared, this reads nothing; report that.
- Servers to UMBRA's wall-backed seats: W's `umbra_visit` and `umbra_wall_visit` (Z lines `Z/18 UMBRA servers`).
  Pass: both above 0 over the run.
- Dancers never on house guests: W's `overlap` counter (Z line `Z/18 dancers on guests`), 0. The seats are separate by Claims,
  so a dancer cannot be in a seat a guest holds; the counter confirms no body overlaps another's place on the floor
  or at a seat.

Capture: none.

### Item 19. Walk back, the stuck rule and the leaving party

What to check: a dancer pushed a little off its spot shuffles back dancing; pushed off the pit, it stops, walks back on
the navmesh facing its way and dances again, with no teleport; a walker held up by a player waits and re-plans and is
not set anywhere before `StuckTime`; a truly stuck walker is set onto its goal with a warning naming `NoPath` or `Stuck`;
a leaving party gathers in the lift lobby before it calls; a guest held off its door spot past `BoardPatience` is set
onto it with a warning naming BoardPatience; ClubLife's 6e gate with this (item 1's G).

**PUSH (Server, P first), step 11: push a dancer with the test character.** Pushing is a test action on the player's
own character: it raises its WalkSpeed and runs it into the dancer, then restores both. It tries a ClubLife dancer
(`WHO = "crowd"`) and a house club guest (`"house"`); run it once for each that is dancing.

```lua
local WHO = "crowd" -- or "house"
local RAM = 60 -- the test character's WalkSpeed while it pushes: the 6e record: 2x moved a dancer 3.8 studs, so go well above
local ClubSpots = require(SSS.DalbitNpcs.ClubSpots)
local pit = ClubSpots.pit(Plan)
local centre = Kit.world(pit.x, pit.y, pit.z)
local spots = ClubSpots.spots(Plan, Kit.world, C)
local function dancingNow(m)
	local t = tracks(m)
	for _, n in C.Dances do if t[ID[n]] then return true end end
	return false
end
local function nearestSpot(p)
	local best, bd = nil, math.huge
	for _, s in spots do local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(s.X, 0, s.Z)).Magnitude if d < bd then best, bd = s, d end end
	return best
end
local target
for _, m in bodies(WHO == "crowd" and crowd or house) do
	local r = m.HumanoidRootPart
	if (WHO == "crowd" or not isStaff[m.Name]) and not m.Humanoid.SeatPart and dancingNow(m) and inR(Plan.DANCE, r.Position)
		and math.abs(zOf(r.Position) - rootH(m) - pit.z) < Plan.AVATAR_H / 2 then
		local out_ = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(centre.X, 0, centre.Z)).Magnitude
		if not target or out_ > target.out_ then target = { m = m, out_ = out_ } end
	end
end
if not target then return "INFO PUSH no " .. WHO .. " dancer in the pit now; try later" end
local m = target.m
local spot = nearestSpot(m.HumanoidRootPart.Position)
local dir = Vector3.new(m.HumanoidRootPart.Position.X - centre.X, 0, m.HumanoidRootPart.Position.Z - centre.Z).Unit
local plr = game.Players:GetPlayers()[1]
local char = plr.Character
local hum, hrp = char.Humanoid, char.HumanoidRootPart
local speed = hum.WalkSpeed
hum.WalkSpeed = RAM
local function off() return (Vector3.new(m.HumanoidRootPart.Position.X, 0, m.HumanoidRootPart.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude end
local peak, stoppedFar, maxStep, last = 0, false, 0, m.HumanoidRootPart.Position
local danceLost, samples, measureSteps = 0, 0, false
local function watch(seconds)
	for _ = 1, seconds * 4 do
		local o = off()
		peak = math.max(peak, o)
		samples += 1
		local d = dancingNow(m)
		if not d then danceLost += 1; if o > C.WalkBackReach then stoppedFar = true end end
		if measureSteps then maxStep = math.max(maxStep, (m.HumanoidRootPart.Position - last).Magnitude) end
		last = m.HumanoidRootPart.Position
		task.wait(0.25)
	end
end
for attempt = 1, 6 do
	hrp.CFrame = CFrame.lookAt(m.HumanoidRootPart.Position - dir * 8 + Vector3.new(0, 2, 0), m.HumanoidRootPart.Position)
	for _ = 1, 12 do
		hum:MoveTo(m.HumanoidRootPart.Position + dir * 40)
		watch(0.25)
	end
	if peak > C.WalkBackReach then break end
end
hum.WalkSpeed = speed
hum:MoveTo(hrp.Position)
measureSteps = true -- from here the dancer is on its own: a walk back is a stride a sample, a teleport is far more
watch(25)
local back = off() <= C.SpotReach
local stepLimit = 2 * C.WalkSpeed * 0.25 -- twice the farthest a walker goes in one 0.25 s sample
local shuffle = peak > C.SpotReach and peak <= C.WalkBackReach
local far = peak > C.WalkBackReach
local verdict, why
if peak <= C.SpotReach then verdict, why = false, "no push registered: the dancer never left its spot by more than SpotReach; raise RAM or ask the user to shove it"
elseif shuffle then verdict, why = back and danceLost * 10 <= samples, "a small push: back dancing, lost the dance in " .. danceLost .. " of " .. samples .. " samples"
else verdict, why = back and stoppedFar and danceLost > 0, "pushed off the floor's reach: stopped dancing while far " .. tostring(stoppedFar) .. ", back " .. tostring(back) end
say(verdict, "PUSH/19 " .. WHO .. " " .. m.Name, string.format("peak %.1f studs off its spot (SpotReach %.1f, WalkBackReach %.1f); %s; biggest step after the push, in one 0.25 s sample, %.1f studs", peak, C.SpotReach, C.WalkBackReach, why, maxStep))
say(maxStep <= stepLimit, "PUSH/19 no teleport", string.format("biggest step %.1f studs (limit %.1f)", maxStep, stepLimit))
return table.concat(out, "\n")
```

Then run L: for the pushed dancer there must be no `set onto its spot` or `set onto a pit spot` warning naming it
(a set-onto means it was truly stuck, with its reason). Pass: a small push (peak between `SpotReach` and
`WalkBackReach`): back within `SettleTime + DriftTimeout` while still dancing; a large push (peak above `WalkBackReach`): the
dance stopped while it was far, it walked back (no step bigger than a stride) and danced again. If `peak` stays under
`WalkBackReach` after 6 attempts at `RAM`, the walk-back cannot be reached by this push: raise `RAM`, then ask the user
to shove one dancer off the pit by hand (with the live client) and watch with the same watcher. Run it for a ClubLife
dancer and for a house guest: both use `NpcWalk.walkBack`.

**B1 (Server, P first), steps 11 and 12: the armed lift trap, run twice.** The test character waits for the next lift
departure (a door that opens with no arrival after it) and stands on the door's first spot, anchored, for `HOLD`
seconds. Mode A holds under `StuckTime`: the guest must wait and re-plan and not be set onto anything. Mode B holds past it:
the guest must be set onto its spot with a warning naming `Stuck`. A fully blocked guest gives up at `StuckTime`, before
`BoardPatience` can apply (that deadline only acts on a walk still making progress), so this trap provokes the `Stuck`
reset and cannot reach the BoardPatience branch. Start it, then do other work: it
waits up to 10 minutes.

```lua
local HOLD = C.StuckTime - 3 -- mode A; for mode B use C.StuckTime + 6
local MODE = "A"
local LogService = game:GetService("LogService")
local state = RS:WaitForChild("DalbitLiftState")
local function setOntos()
	local n = 0
	for _, m in LogService:GetLogHistory() do
		if string.find(m.message, "set onto its place", 1, true) then n += 1 end
	end
	return n
end
local plr = game.Players:GetPlayers()[1]
local hrp = plr.Character.HumanoidRootPart
local wasOpen = {}
task.spawn(function()
	local deadline = os.clock() + 600
	while os.clock() < deadline do
		local now = workspace:GetServerTimeNow()
		for name, v in state:GetAttributes() do
			local f, i = name:match("^Lift_(%w+)_(%d+)$")
			if f then
				local open = v > now
				if open and not wasOpen[name] then
					local t0 = os.clock()
					task.wait(3)
					if A("arr_last") < t0 then -- no guest appeared: a departure
						local mid = state:GetAttribute("LiftDoor_" .. f .. "_" .. i)
						local _, my = planXY(mid)
						local lobbyMid = Kit.world((Plan.LOBBY[1] + Plan.LOBBY[3]) / 2, my, L.Floors[f].z)
						local inward = (lobbyMid - mid)
						inward = Vector3.new(inward.X, 0, inward.Z).Unit
						local spot = mid + inward * (Plan.LOBBY_WALL / 2 + L.Step)
						local before = setOntos()
						hrp.CFrame = CFrame.new(spot + Vector3.new(0, 3, 0))
						hrp.Anchored = true
						task.wait(HOLD)
						hrp.Anchored = false
						hrp.CFrame = CFrame.new(lobbyMid + Vector3.new(0, 3, 0))
						task.wait(6)
						local after = setOntos()
						log:SetAttribute("trap_last", string.format("mode %s: stood on door %s_%s's first spot %d s; 'set onto its place' warnings %d -> %d", MODE, f, i, HOLD, before, after))
						log:SetAttribute("trap_" .. MODE .. "_before", before)
						log:SetAttribute("trap_" .. MODE .. "_after", after)
						log:SetAttribute("trap_" .. MODE .. "_done", true)
						return
					end
				end
				wasOpen[name] = open
			end
		end
		task.wait(0.25)
	end
	log:SetAttribute("trap_" .. MODE .. "_timeout", true)
end)
return "armed: mode " .. MODE .. ", hold " .. HOLD .. " s"
```

Read each mode afterwards (Server, P first): `return log:GetAttribute("trap_last")` plus L for the warning text.
Pass A: after the hold, no new `set onto its place` line (before equals after) and the party left by the lift (it
leaves `left_lobby` growing). Pass B: one new `set onto its place: Stuck` line, and the party still left. If the trap never fires (no departure in 10 minutes), re-arm it, or report it open. If the first spot is
not the one a guest was heading for (a party of one or more always has a first spot), a single guest still tests the rule.

The leaving-party gathering: the party is in the lobby when the door opens, which is why B1 waits 3 s after the door
opens and checks no arrival followed; to measure it directly, in the same trap, count customers inside `Plan.LOBBY` at the
open edge (add `local n = 0; for _, m in bodies(house) do if not isStaff[m.Name] and inR(Plan.LOBBY, m.HumanoidRootPart.Position) then n += 1 end end` and print it in
`trap_last`): at least 1, and equal to the party's size when the whole party is visible.

Capture: none.

## 5. Camera presets and capture list (step 10)

**CAMS (Server or Edit, P not needed; Edit needs the Kit lines only):** prints the camera and look-at positions.

```lua
local SS = game:GetService("ServerStorage")
local Kit, Plan = require(SS.DalbitBuild.Kit), require(SS.DalbitBuild.Plan)
local HR = require(game.ServerScriptService.DalbitNpcs.HouseRules)
local C = Kit.Npc
local hostAt = HR.post(Plan.HOST_DESK, "S", C.CounterGap).at
local greetAt = HR.greetSpot(Plan, hostAt, C.GreetGap)
local function s(name, cam, look) return string.format("%s camera %.1f, %.1f, %.1f   look_at %.1f, %.1f, %.1f", name, cam.X, cam.Y, cam.Z, look.X, look.Y, look.Z) end
local lobbyMid = { (Plan.LOBBY[1] + Plan.LOBBY[3]) / 2, (Plan.LOBBY[2] + Plan.LOBBY[4]) / 2 }
local pit = { (Plan.DANCE[1] + Plan.DANCE[3]) / 2, (Plan.DANCE[2] + Plan.DANCE[4]) / 2 }
return table.concat({
	s("greet", Kit.world(greetAt[1], greetAt[2] - 16, Plan.Z_MAIN + 7), Kit.world(hostAt[1], hostAt[2], Plan.Z_MAIN + 3.5)),
	s("lobby", Kit.world(lobbyMid[1], Plan.LOBBY[2] + 3, Plan.Z_MAIN + 6), Kit.world(lobbyMid[1], Plan.LOBBY[4] - 2, Plan.Z_MAIN + 4)),
	s("pit", Kit.world(pit[1], Plan.DANCE[2] - 14, Plan.Z_LOWER + 14), Kit.world(pit[1], pit[2], Plan.Z_LOWER)),
}, "\n")
```

For each: in Client set `workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable; workspace.CurrentCamera.CFrame =
CFrame.lookAt(Vector3.new(cx, cy, cz), Vector3.new(lx, ly, lz)); task.wait(2.5)` in one call (the MCP resets the camera
type after the call), then `screen_capture` with the same `camera_position` and `look_at_position`. The lower floor
cameras need the player nearby so the area streams in: teleport the test character first (`root.CFrame = CFrame.new(point + Vector3.new(0, 4, 0))`).
The three captures: `6a-greet`, `6a-lift-lobby`, `6a-pit`. What each should show is under items 4, 3 and 11.

## 6. After the run

- `start_stop_play(false)`; `get_studio_state` shows Edit mode. Nothing was written to the place except what Play
  discards: no cleanup is needed. If a snippet was run in Edit mode that changed anything, say so (E1, E2 and E3 change
  nothing).
- Record per item: the PASS or FAIL line, the numbers, and the captures' paths, in the phase record
  (`docs/detail-notes/6a/README.md` Play checklist), and send the failures to the director.

## 7. Items that stay a judgment or are partly open

- Item 17: the outfit judgment, the garments' fit, the V, the ties and the chest patch are visual (Sonnet judge on
  captures); only the worn-items check is a number.
- Item 4: the bubble's look is visual; the measurable proxy is the client's `hostline_events` and `hostline_head`.
- Item 5: the forced sit after a failed walk cannot be provoked without changing the building; it is observed only if a
  natural failure logs `set onto its place`.
- Item 14: the eviction needs a zone sitting exactly at its free-table floor with an NPC table in it, which depends on
  where the parties happened to sit; EV reports whether one existed and sits the player only then.
- Item 15: Life's party states are local. The run proves "within bounds" by customer age, standing-still time and the
  warnings, not by reading the machine; the ROADMAP's full evening is longer than one run.
- Item 16: needs a clone-and-swap of the whole Building in Play: heavy; ClubLife's own seats are not re-scanned by its
  script, so its dancers stop sitting after the swap (not a 6a fault).
- Item 19: the push reaching `WalkBackReach` may need the user's hand; the trap waits for traffic. The BoardPatience
  branch (a guest still stepping to its door spot 15 s after the lift came, while making progress) cannot be provoked
  by standing on the spot (a blocked guest hits `StuckTime` first); it is read from the logs if it ever occurs. The `NoPath` branch
  (no path at all) cannot be provoked without closing a door, and is read from the logs only if it occurs.
