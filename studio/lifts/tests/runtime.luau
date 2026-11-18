-- Offline run of the lifts' runtime (studio/lifts/Lifts.luau's Lifts.start, Dispatch and LiftBuild) and of
-- studio/lifts/ServiceLift.luau on build_mock_test's mock: the Building built with the real Kit and Plan under
-- Workspace.Dalbit, the services the runtime touches stubbed (a Heartbeat stepped on a simulated server clock;
-- BindableEvent, RemoteEvent and ProximityPrompt as plain signals; GetPartBoundsInBox finding the stand-in characters'
-- roots alone; a Model's PivotTo moving its parts; players none but a stand-in rider), then the service
-- lift's round trip: its state attributes and landing leaves, ServiceLift.stand, a load refused while the car is shut
-- (it calls the car), the load at 151, the ride, Arrived at 150, the unload; the cars' numbers; a passenger hall
-- call up from 150 (its panel's prompt for that way), locked to a car on the Halls lamps and answered by it; and an NPC
-- rider's ticket on the service car (Lifts.depart with its bank, driven in a coroutine on the simulated clock: the
-- module's task.wait yields and its os.clock is that clock) from 151 to 150, a tray loaded at the same stop riding
-- with it. Then the riders' order (brief 26 item 11): an arrival from 150 lands shut at 151 and stays shut till
-- ticket.open, which holds SettleHold before the doors open; an arrival never opened opens anyway its timeout and
-- SettleHold after ready; a depart carrying stand-in NPC bodies (a passenger party, a party calling again after its
-- first ticket let go, the service rider) lands with every body in the cab and the doors shut SettleHold past the move.
-- Then the arrival's load (brief 26 item 12) with a stand-in player: the car state's Ride while riding, the
-- destination's landing an added focus during the ride and not after it, the doors shut till the player's Loaded for
-- that ride, a stale Loaded ignored, ArrivalLoadMax with none, an NPC aboard too still holding SettleHold (and the
-- doors waiting for a Loaded after it), a player dying mid-ride holding nothing.
-- Run from the repo root:
--     python3 studio/lifts/tests/runtime.py
-- Then studio/lifts/client/LiftClient and its parts (LiftWorld, LiftDoors, LiftDisplays, LiftHud, ...) on the same world
-- (the client below): the service doors rising where the
-- car stands open, the HUD's floor buttons from the car's Floors (after a failed first measure, measured again; re-laid
-- from cached widths), the call panels' prompts (off while aboard, a prompt or panel arriving taking the state, one
-- leaving no longer set), the displays' car numbers, floor readout and arrow (its glide and fade, still with reduce
-- motion; a display's record dropped as it leaves), the call LEDs from the Halls attributes, and a landing display's
-- car number pulsing while its car comes to a hall call there; and its Loaded: none till the car's landing at the
-- destination is in, none while the stream arrives, once LoadQuiet after it (a background trickling on), once a ride.
-- Prints one line per check and errors on the first failure. It does not cover real players (the void net, a lagging
-- client), streaming's timing, the rumble or the HUD's layout: that is the Play run's.
local ctx, SRC = ...
local env, methods, requireModule, kit, root = ctx.env, ctx.methods, ctx.requireModule, ctx.kit, ctx.root
local srcs = assert(loadstring(SRC))()
local game, workspace = env.game, env.workspace
-- the mock's Enum has no FromName: LiftParts looks its font weights and prompt keys up by name, as Roblox's
-- Enum.FontWeight:FromName and Enum.KeyCode:FromName
local function fromName(enum, name)
	return enum[name]
end
rawset(env.Enum.FontWeight, "FromName", fromName)
rawset(env.Enum.KeyCode, "FromName", fromName)
local function signal()
	local fns = {}
	return { Connect = function(_, f) table.insert(fns, f); return { Disconnect = function() end } end,
		fire = function(...) for _, f in fns do f(...) end end }
end
local clock = 0 -- the simulated server clock (GetServerTimeNow)
methods.GetServerTimeNow = function() return clock end
-- the stand-in characters' root parts (body, below): GetPartBoundsInBox finds those whose centre is in the box, and
-- nothing of the building
local bodies = {}
local function inBox(cf, size, p)
	local q = cf:PointToObjectSpace(p)
	return math.abs(q.X) <= size.X / 2 and math.abs(q.Y) <= size.Y / 2 and math.abs(q.Z) <= size.Z / 2
end
methods.GetPartBoundsInBox = function(_, cf, size)
	local out = {}
	for _, r in bodies do
		if r.Parent and r.Parent.Parent and inBox(cf, size, r.Position) then
			table.insert(out, r)
		end
	end
	return out
end
function methods.FindFirstAncestorWhichIsA(o, cls)
	local p = o.Parent
	while p and not methods.IsA(p, cls) do
		p = p.Parent
	end
	return p
end
-- a Model's pivot is its PrimaryPart's CFrame, and PivotTo moves every part under it (as in Roblox), so a car's ride
-- carries its Cab, gates and trays and a body moves with its root
local mockGetPivot, mockPivotTo = methods.GetPivot, methods.PivotTo
methods.GetPivot = function(o)
	local primary = o.ClassName == "Model" and rawget(o, "__props").PrimaryPart
	return if primary then primary.CFrame else mockGetPivot(o)
end
methods.PivotTo = function(o, c)
	if o.ClassName == "Model" then
		local delta = c * methods.GetPivot(o):Inverse()
		for _, d in methods.GetDescendants(o) do
			if methods.IsA(d, "BasePart") then
				d.CFrame = delta * d.CFrame
			end
		end
	end
	mockPivotTo(o, c)
end
methods.Play = function() end
methods.Stop = function() end
local heartbeat = signal()
local tags = {}
local CS = { AddTag = function(_, inst, tag) inst.__tags[tag] = true; tags[tag] = (tags[tag] or 0) + 1 end }
-- the server's players: none but the stand-in rider a check adds (players)
local players = {}
local PlayersS = { GetPlayers = function() return table.clone(players) end, GetPlayerFromCharacter = function(_, model)
	for _, p in players do
		if p.Character == model then return p end
	end
	return nil
end, PlayerRemoving = signal() }
local RunServiceS = { Heartbeat = heartbeat }
local gameProxy = { GetService = function(_, n)
	if n == "CollectionService" then return CS elseif n == "Players" then return PlayersS
	elseif n == "RunService" then return RunServiceS end
	return methods.GetService(game, n)
end }
local prompts = {}
local remote = nil -- LiftRequest (the HUD's requests)
local realNew = env.Instance.new
local InstanceProxy = { new = function(cls, parent)
	if cls == "BindableEvent" then
		local s = signal()
		return { Event = s, Fire = function(_, ...) s.fire(...) end }
	elseif cls == "RemoteEvent" then
		remote = { Name = "", OnServerEvent = signal() }
		return remote
	elseif cls == "ProximityPrompt" then
		local p = { Triggered = signal() }
		table.insert(prompts, p)
		return p
	end
	return realNew(cls, parent)
end }
-- task.wait yields a coroutine the test drives (drive, below); elsewhere it returns at once, as the mock's
local taskProxy = setmetatable({ wait = function()
	if coroutine.isyieldable() then
		coroutine.yield()
	end
end }, { __index = env.task })
-- the scripts' folder: script.Parent:WaitForChild(name) -> a marker the custom require loads
local loaded = {}
local folder = { WaitForChild = function(_, name) return { __module = name } end }
local function req(m)
	if type(m) == "string" then -- a sibling by its string path ("./Dispatch"), as Roblox requires it
		m = { __module = assert(string.match(m, "^%./(%w+)$"), "runtime: an unknown require path " .. m) }
	end
	if type(m) == "table" and m.__module then
		local name = m.__module
		if loaded[name] == nil then
			local f = assert(loadstring(srcs[name], name))
			setfenv(f, setmetatable({ script = { Parent = folder }, game = gameProxy, Instance = InstanceProxy,
				require = req, OverlapParams = { new = function() return {} end }, task = taskProxy,
				os = setmetatable({ clock = function() return clock end }, { __index = os }) }, { __index = env }))
			loaded[name] = f()
		end
		return loaded[name]
	end
	return requireModule(m)
end
-- the Building at Workspace.Dalbit.Building
local dalbit = realNew("Folder"); dalbit.Name = "Dalbit"; dalbit.Parent = workspace
root.Parent = dalbit
local Kit = requireModule(kit.Kit)
local L, S = Kit.Lifts, Kit.Lifts.Service
local Lifts = req({ __module = "Lifts" })
Lifts.start()
local hooks = {} -- key -> fn, each called after every Heartbeat (a check's watcher)
local function step(seconds)
	local t1 = clock + seconds
	while clock < t1 do
		clock += L.Scan / 2
		heartbeat.fire()
		for _, fn in hooks do
			fn()
		end
	end
end
local function check(cond, what) print((cond and "PASS  " or "FAIL  ") .. what); if not cond then error(what) end end
local rs = methods.GetService(game, "ReplicatedStorage")
local cars = rs.DalbitLifts.Cars
local st = cars.ServiceLift
check(st:GetAttribute("Bank") == "Service" and st:GetAttribute("Floors") == "150,151", "service car state: Bank, Floors")
check(cars.Lift1:GetAttribute("Floors") == "150,151", "passenger car Floors: every live floor")
local numbered = st:GetAttribute("Number") == L.Numbers[S.CarName]
for _, c in methods.GetChildren(cars) do
	numbered = numbered and c:GetAttribute("Number") == L.Numbers[c.Name]
end
check(numbered and cars.Lift4:GetAttribute("Number") == "4" and st:GetAttribute("Number") == "S",
	"each car state's Number (Kit.Lifts.Numbers)")
step(0.1)
check(st:GetAttribute("Floor") == "151" and st:GetAttribute("DoorState") == "Closed", "starts shut at 151")
-- the landing leaves
local function leaves(core)
	local out = {}
	for _, p in methods.GetChildren(root.Core[core].Doors) do
		if p.Name == S.DoorName then table.insert(out, p) end
	end
	return out
end
for _, pair in { { "CoreLower", "150" }, { "CoreMain", "151" } } do
	local ls = leaves(pair[1])
	local ok = #ls == 2
	for _, leaf in ls do
		local sl = leaf:GetAttribute("LiftSlide")
		ok = ok and leaf:GetAttribute("LiftCar") == "ServiceLift" and leaf:GetAttribute("LiftFloor") == pair[2]
			and leaf.__tags[L.LeafTag] and math.abs(sl.Y - (S.DoorH + Kit.Detail.COPLANAR_SET)) < 1e-9 and sl.X == 0
	end
	check(ok, pair[2] .. ": its two landing leaves tagged, rising")
end
-- the rack slots' world CFrames (the mock's Attachment has none)
local svcModel = workspace.DalbitLifts.ServiceLift
for _, d in methods.GetDescendants(svcModel) do
	if d.Name == "RackSlot" then d.__props.WorldCFrame = d.Parent.CFrame * env.CFrame.new(d.Position) end
end
local SL = req({ __module = "ServiceLift" })
local s150, s151 = SL.stand("150"), SL.stand("151")
-- a CFrame's point and facing (x, y, look x, look y) in its floor's plan terms, through the frame Kit names for the
-- floor (Kit.Frames)
local BuildingFrame = requireModule(kit.BuildingFrame)
local function planOf(c, floor)
	local frame = Kit.Frames[L.Floors[floor].frame]
	local x, y = BuildingFrame.toPlate(frame, c.Position)
	local look = c.LookVector
	local lx, ly = BuildingFrame.worldVectorToPlate(frame, look.X, look.Y, look.Z)
	return x, y, lx, ly
end
-- a floor's world height, on the frame Kit names for it
local function floorY(floor)
	local f = L.Floors[floor]
	local _, y = BuildingFrame.plateToWorld(Kit.Frames[f.frame], 0, 0, f.level)
	return y
end
local lower = Kit.Plan.SVC_DOOR_LOWER
local x150, y150, _, ly150 = planOf(s150, "150")
check(
	math.abs(x150 - (lower[1] + lower[2]) / 2) < 1e-9
		and math.abs(y150 - Kit.Plan.CORE[4] - Kit.Npc.AisleGap) < 1e-9
		and ly150 < 0,
	"stand 150: the lower servers' pickup, AisleGap out of the door's middle, facing it"
)
local main = Kit.Plan.SVC_DOOR_MAIN
local x151, y151, lx151 = planOf(s151, "151")
check(
	math.abs(y151 - (main[1] + main[2]) / 2) < 1e-9
		and math.abs(x151 - Kit.Plan.CORE[1] + Kit.Npc.AisleGap) < 1e-9
		and lx151 > 0,
	"stand 151: AisleGap out of the west door's middle, facing it"
)
local function tray(name)
	local m = realNew("Model"); m.Name = name
	local p = realNew("Part"); p.Name = "Base"; p.Size = env.Vector3.new(2, 0.2, 1.4); p.CFrame = env.CFrame.new(0, 50, 0); p.Parent = m
	m.PrimaryPart = p
	return m
end
local arrivedLog = {}
SL.Arrived:Connect(function(t, f) table.insert(arrivedLog, t .. "@" .. f) end)
check(SL.rackFree("151") == 0, "rackFree 0 while shut")
local t1 = tray("T1")
check(SL.load("151", "150", t1, "t1") == false, "load refused while shut (calls the car)")
-- the car comes to 151 and opens
step(2 * L.SlideTime)
check(SL.rackFree("151") == S.RackSlots, "rackFree 4 with the doors open at 151")
local mainLeaf = leaves("CoreMain")[1]
check(mainLeaf.CanCollide == false and leaves("CoreLower")[1].CanCollide ~= false, "151's leaves stop colliding, 150's do not")
check(SL.load("151", "150", t1, "t1") == true, "load t1")
check(t1.Parent == svcModel, "the tray rides under the car")
check(SL.load("151", "150", tray("T1b"), "t1") == false, "a ticket loads once")
check(SL.unload("t1") == nil, "no unload at 151: the tray rides to 150")
-- the doors close after their dwell, the car rides to 150 and opens, the doors close again
step(2 * L.Dwell + L.RideNear + 4 * L.SlideTime)
check(table.find(arrivedLog, "t1@150") ~= nil, "Arrived t1 at 150")
local got = SL.unload("t1")
-- shut again by now: the failed unload calls the doors open again
if got == nil then
	step(2 * L.SlideTime)
	got = SL.unload("t1")
end
check(got == t1 and t1.Parent == nil, "unload t1 at 150")
check(SL.rackFree("150") == S.RackSlots or st:GetAttribute("DoorState") ~= "Open", "the rack free again")
-- a passenger hall call still works: the first prompt is the West bank's at 150, up (the lowest floor's one way)
local halls = rs.DalbitLifts[L.HallsName]
local lamp = "West_150_" .. L.Ways[1]
check(halls:GetAttribute(lamp) == nil, "no West 150 up lamp before the call")
prompts[1].Triggered.fire({ GetAttribute = function() return nil end })
step(L.Scan)
local locked = halls:GetAttribute(lamp)
check(type(locked) == "string" and cars[locked] ~= nil and cars[locked]:GetAttribute("Bank") == "West",
	"the West 150 up lamp names the West car it is locked to: " .. tostring(locked))
check(halls:GetAttribute("East_150_" .. L.Ways[1]) == nil, "the East bank's lamp stays out")
-- steps a Scan at a time till ok() holds (limit simulated seconds at most); whether it did
local function until_(ok, limit: number): boolean
	local t1 = clock + limit
	while not ok() and clock < t1 do
		step(L.Scan)
	end
	return ok()
end
local round = L.Dwell + L.RideNear + 2 * L.SlideTime -- the test's own bound: a ride, the doors, a dwell
check(until_(function()
	return cars[locked]:GetAttribute("Floor") == "150" and cars[locked]:GetAttribute("DoorState") == "Open"
end, round), "that car answered the 150 call and stands open")
check(halls:GetAttribute(lamp) == locked, "the call still names its car while it stands open for it")
check(until_(function()
	return cars[locked]:GetAttribute("DoorState") == "Closing"
end, round), "its doors begin to close")
check(halls:GetAttribute(lamp) == nil, "the call's display clears as the doors begin to close")
-- a call where a car stands open is taken at once: Halls names that car at once (brief 26 item 10)
prompts[1].Triggered.fire({ GetAttribute = function() return nil end })
step(L.Scan)
local took = halls:GetAttribute(lamp)
check(type(took) == "string" and cars[took] ~= nil and cars[took]:GetAttribute("Floor") == "150"
	and cars[took]:GetAttribute("DoorState") ~= "Closed",
	"a call taken at once names the car standing at 150: " .. tostring(took))
check(until_(function()
	return cars[took]:GetAttribute("DoorState") == "Closing"
end, round), "that car's doors close again")
check(halls:GetAttribute(lamp) == nil, "and its call's display clears")

-- ---------------------------------------------------------------- a service rider
-- 6b2's server riding to 181 (6b design decision 27) on the service car's floors here: Lifts.depart with the service
-- bank from 151 to 150, a tray loaded during the boarding hold
-- runs fn(...) (what: its name) in a coroutine, stepping the world a Scan between resumes, till it returns (limit
-- simulated seconds at most); its results
local function drive(what, limit, fn, ...)
	local co = coroutine.create(fn)
	local res = table.pack(coroutine.resume(co, ...))
	local t1 = clock + limit
	while res[1] and coroutine.status(co) == "suspended" and clock < t1 do
		step(L.Scan)
		res = table.pack(coroutine.resume(co))
	end
	check(res[1] and coroutine.status(co) == "dead", what .. " returned within " .. limit .. " s")
	return table.unpack(res, 2, res.n)
end
local limit = 2 * (L.Dwell + L.RideNear + 2 * L.SlideTime) -- the test's own: a car's whole round trip
local svcDoors = Lifts.serviceDoors(Kit.Plan, L)
local svcCab = Lifts.serviceShaft(Kit.Plan, L).inner
step(limit) -- the service car shut and idle after the trays' round trip
check(st:GetAttribute("Floor") == "150" and st:GetAttribute("DoorState") == "Closed", "the service car shut at 150")
local riderLamp = L.hallName(S.Bank, "151", -1)
local departing = coroutine.create(Lifts.depart)
local ok, ticket = coroutine.resume(departing, "151", 1, limit, "150", S.Bank)
check(ok and coroutine.status(departing) == "suspended", "depart waits for the service car")
step(L.Scan)
check(halls:GetAttribute(riderLamp) == S.CarName, "its call down at 151 lit on the service bank, locked to the car")
check(Lifts.assignedCar("151", -1) == nil, "assignedCar never answers for the service bank")
local t1 = clock + limit
while ok and coroutine.status(departing) == "suspended" and clock < t1 do
	step(L.Scan)
	ok, ticket = coroutine.resume(departing)
end
check(ok and type(ticket) == "table" and ticket.car == S.CarName and #ticket.spots == 1,
	"the ticket: the service car, one spot")
check(st:GetAttribute("Floor") == "151" and st:GetAttribute("DoorState") == "Open" and ticket.holding(),
	"the car open at 151, its doors held for the step in")
local spot = ticket.spots[1]
local spotX, spotY, spotLX = planOf(spot, "151")
check(
	math.abs(spotX - (svcCab[1] + L.Step)) < 1e-6 and math.abs(spotY - svcDoors["151"].mid) < 1e-6 and spotLX > 0.99,
	"the spot inside the cab, Step past the west door line, on the door's middle, facing in (east)"
)
check(ticket.aboard(spot.Position) and not ticket.gone(), "the spot is aboard; the car not gone")
local t2 = tray("T2")
check(SL.load("151", "150", t2, "t2") == true, "a tray loaded at the same stop")
step(L.Scan)
check(ticket.holding() and st:GetAttribute("Calls") == "150", "the hold kept; the tray's car call to 150 lit")
step(L.Dwell + L.SlideTime)
check(st:GetAttribute("DoorState") == "Open" and ticket.holding(), "the doors held past their dwell")
drive("close", limit, ticket.close)
check(ticket.gone() and not ticket.holding(), "close: the hold ended, the doors shut or the car riding")
check(drive("landed", limit, ticket.landed, limit) == true, "landed at 150")
check(st:GetAttribute("Floor") == "150" and ticket.exiting(), "the car standing open at 150")
local exit = ticket.exits[1]
local exitX, exitY, _, exitLY = planOf(exit, "150")
check(
	#ticket.exits == 1
		and math.abs(exitX - svcDoors["150"].mid) < 1e-6
		and math.abs(exitY - (Kit.Plan.CORE[4] + L.FrontStep)) < 1e-6
		and exitLY > 0.99,
	"the exit in front of 150's north door, FrontStep out, facing the hall (north)"
)
step(L.SlideTime + L.Scan)
check(table.find(arrivedLog, "t2@150") ~= nil, "Arrived t2 at 150")
check(SL.unload("t2") == t2 and t2.Parent == nil, "unload t2 at 150")
step(limit)
check(halls:GetAttribute(riderLamp) == nil and st:GetAttribute("DoorState") == "Closed", "the call out; the car shut")

-- ---------------------------------------------------------------- riders stand in the car before its doors open
-- (brief 26 item 11): an arrival's car lands shut and stays shut till ticket.open, then SettleHold more; a ride carrying
-- an NPC body lands shut SettleHold past its move (a passenger party, a party calling again, the service rider); a
-- player alone opens as before
local workspaceLifts = workspace.DalbitLifts
local function cabOf(name) return workspaceLifts[name].PrimaryPart end
local HIP, ROOT_H = 2, 2 -- the stand-in's HipHeight and root height (studs)
-- a stand-in character standing on spot (a CFrame on a floor, as Lifts gives): its model and root
local function body(name, spot)
	local m = realNew("Model"); m.Name = name
	local root = realNew("Part"); root.Name = "HumanoidRootPart"; root.Size = env.Vector3.new(2, ROOT_H, 1)
	root.CFrame = spot + env.Vector3.new(0, HIP + ROOT_H / 2, 0)
	root.Parent = m
	local hum = realNew("Humanoid"); hum.Name = "Humanoid"
	hum.RootPart, hum.Health, hum.HipHeight = root, 100, HIP
	hum.Parent = m
	m.PrimaryPart = root
	m.Parent = workspace
	table.insert(bodies, root)
	return m, root
end
-- whether a stand-in's root is in the car's Cab with its feet on floor's level (floorY)
local function standsIn(carName, root, floor)
	local feet = root.Position.Y - HIP - ROOT_H / 2
	return inBox(cabOf(carName).CFrame, cabOf(carName).Size, root.Position) and math.abs(feet - floorY(floor)) < 1e-6
end
-- watches car carName every Heartbeat: endAt (the clock as a ride ends: Riding goes false), and then whether every root
-- given stands in the cab at to and the doors are Closed, the car Loading; openAt (the doors first not Closed after it)
local function watch(carName, roots, to)
	local w = { riding = false }
	hooks[w] = function()
		local c = cars[carName]
		local riding = c:GetAttribute("Riding") == true
		if w.riding and not riding and not w.endAt then
			w.endAt = clock
			w.shutAtEnd = c:GetAttribute("DoorState") == "Closed" and c:GetAttribute("Loading") == true
			w.inCab = true
			for _, r in roots do
				w.inCab = w.inCab and standsIn(carName, r, to)
			end
		end
		if w.endAt and not w.openAt and c:GetAttribute("DoorState") ~= "Closed" then
			w.openAt = clock
		end
		w.riding = riding
	end
	return w
end
local function shutFor(w) return if w.endAt and w.openAt then w.openAt - w.endAt else -1 end

-- (a) an arrival from 150 to 151: rides up shut, lands shut, held shut without open; open holds SettleHold, then opens
local arrival = drive("arrive", limit, Lifts.arrive, "151", 1, limit, "150")
check(type(arrival) == "table" and type(arrival.ready) == "function", "arrive: a ticket with ready")
local aCar = cars[arrival.car]
local everOpen = false
hooks.arrival = function()
	everOpen = everOpen or aCar:GetAttribute("DoorState") ~= "Closed"
end
check(drive("ready", limit, arrival.ready) == true, "ready: the car stands at 151")
check(aCar:GetAttribute("Floor") == "151" and aCar:GetAttribute("DoorState") == "Closed"
	and aCar:GetAttribute("Riding") ~= true and not everOpen, "arrival: rode up and landed at 151 shut")
step(L.ArrivalLoadMax + L.Dwell) -- past every timer that opens a car by itself, short of the ticket's timeout
check(aCar:GetAttribute("DoorState") == "Closed" and not everOpen, "arrival: held shut while open is not called")
hooks.arrival = nil
check(#arrival.spots == 1, "arrival: its spot")
local guest, guestRoot = body("Guest", arrival.spots[1])
check(arrival.aboard(guestRoot.Position) and standsIn(arrival.car, guestRoot, "151"), "arrival: the guest stands in the car")
local opening = coroutine.create(arrival.open)
local openCalled, openedAt = clock, nil
local okOpen, opened = coroutine.resume(opening)
while okOpen and coroutine.status(opening) == "suspended" and clock < openCalled + limit do
	step(L.Scan)
	if not openedAt and aCar:GetAttribute("DoorState") ~= "Closed" then
		openedAt = clock
	end
	okOpen, opened = coroutine.resume(opening)
end
check(okOpen and opened == true and aCar:GetAttribute("DoorState") == "Open", "open: the doors open at 151")
check(openedAt ~= nil and openedAt - openCalled >= L.SettleHold,
	"open: the doors stay shut SettleHold from the call (" .. tostring(openedAt and openedAt - openCalled) .. " s)")
arrival.done()
guest:Destroy()
step(limit)

-- the never-stuck rule: an arrival whose open never comes opens anyway its timeout and SettleHold after it stood ready
local shortWait = L.Dwell -- the test's own ticket timeout
local stuck = drive("arrive (no open)", limit, Lifts.arrive, "150", 1, shortWait)
check(drive("ready (no open)", limit, stuck.ready) == true, "ready (no open): the car stands at 150")
local readyAt, sCar = clock, cars[stuck.car]
check(until_(function() return sCar:GetAttribute("DoorState") ~= "Closed" end, shortWait + L.SettleHold + 2 * L.Scan),
	"no open: the car opens anyway")
check(clock - readyAt >= shortWait + L.SettleHold and clock - readyAt <= shortWait + L.SettleHold + 2 * L.Scan,
	"no open: it opened the ticket's timeout and SettleHold after ready (" .. (clock - readyAt) .. " s)")
stuck.done()
step(limit)

-- a party of n stand-ins riding a depart ticket from floor to to (bankName: the service bank or nil): checks its ride
-- lands shut SettleHold past the move with every body in the cab, then landed
local function carriedRide(what, floor, to, n, bankName)
	local tk = drive(what .. ": depart", limit, Lifts.depart, floor, n, limit, to, bankName)
	check(type(tk) == "table" and #tk.spots == n, what .. ": the ticket, " .. n .. " spots")
	local models, roots = {}, {}
	for k, spot in tk.spots do
		models[k], roots[k] = body(what .. k, spot)
	end
	local w = watch(tk.car, roots, to)
	drive(what .. ": close", limit, tk.close)
	local landed = drive(what .. ": landed", limit, tk.landed, limit)
	hooks[w] = nil
	check(w.endAt ~= nil and w.inCab, what .. ": at the ride's end every body stands in the cab at " .. to)
	check(w.shutAtEnd, what .. ": the car lands shut, loading")
	check(shutFor(w) >= L.SettleHold and shutFor(w) < L.ArrivalLoadMax,
		what .. ": its doors stay shut SettleHold past the move (" .. shutFor(w) .. " s), then open")
	check(landed == true and tk.exiting(), what .. ": landed() true, the car open at " .. to)
	for _, m in models do
		m:Destroy()
	end
	step(limit)
	return tk
end
-- (b) a passenger party down from 151 to 150
carriedRide("party", "151", "150", 2)
-- a party that missed its car calls again through depart: the first ticket let go with nobody aboard, the second rides
local missed = drive("missed: depart", limit, Lifts.depart, "150", 1, limit, "151")
check(type(missed) == "table", "missed: a first ticket")
missed.release()
check(until_(function() return missed.gone() end, limit), "missed: its car shuts and goes on without the party")
carriedRide("again", "150", "151", 1)
-- (c) the service rider from 150 to 151
carriedRide("rider", "150", "151", 1, S.Bank)

-- ---------------------------------------------------------------- the arrival's load (brief 26 item 12)
-- a player's ride waits, doors shut, for their client's Loaded for that ride (ArrivalLoadMax from the ride's end at
-- most); the destination is their added replication focus till the ride's end; a stale Loaded is ignored; a player who
-- dies mid-ride holds nothing; with an NPC aboard too, either keeps the car loading
local riderCar = cars.Lift1
check(until_(function()
	return riderCar:GetAttribute("DoorState") == "Closed" and riderCar:GetAttribute("Riding") ~= true
end, limit), "player: Lift1 stands shut")
local home = riderCar:GetAttribute("Floor")
local away = if home == "150" then "151" else "150"
local streamed = 0
local character, charRoot = body("Player", env.CFrame.new(cabOf("Lift1").Position - env.Vector3.new(0,
	cabOf("Lift1").Position.Y - floorY(home), 0)))
local attrs, foci = {}, {}
local fake = { Character = character, Name = "Rider", Parent = PlayersS,
	GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end,
	RequestStreamAroundAsync = function() streamed += 1 end,
	AddReplicationFocus = function(_, part) foci[part] = true end,
	RemoveReplicationFocus = function(_, part) foci[part] = nil end }
table.insert(players, fake)
step(L.Scan)
check(attrs[L.PlayerAttribute] == "Lift1", "player: aboard Lift1 (LiftCar)")
-- the focus parts on now: each Lift1's landing leaf at floor
local function focusedOn(floor)
	local n, ok = 0, true
	for part in foci do
		n += 1
		ok = ok and part:GetAttribute("LiftCar") == "Lift1" and part:GetAttribute("LiftFloor") == floor
	end
	return n > 0 and ok
end
-- a ride of Lift1 to `to` on the rider's request: its watch, the Ride number seen while riding, and whether the focus
-- was on the destination's landing then
local function ride(to)
	local w = watch("Lift1", { charRoot }, to)
	local seen = {}
	hooks[seen] = function()
		if riderCar:GetAttribute("Riding") == true then
			seen.id = seen.id or riderCar:GetAttribute("Ride")
			seen.focused = seen.focused or focusedOn(to)
		end
	end
	remote.OnServerEvent.fire(fake, "Lift1", "Floor", to)
	check(until_(function() return w.endAt ~= nil end, limit), "player: the ride to " .. to .. " ends")
	hooks[seen] = nil
	seen.focusAfter = next(foci) ~= nil -- RideEnd takes it off in the Heartbeat the ride ends in
	return w, seen
end
-- (a) lands shut, stays shut without Loaded, opens on Loaded for its ride
local wa, sa = ride(away)
check(streamed >= 1 and wa.inCab, "player: streamed and carried to " .. away)
check(type(sa.id) == "number", "player: the car state's Ride while riding (" .. tostring(sa.id) .. ")")
check(sa.focused and sa.focusAfter == false,
	"player: the destination's landing an added focus during the ride, taken off at its end")
check(wa.shutAtEnd, "player: the car lands shut, loading")
step(L.ArrivalLoadMax / 2)
check(wa.openAt == nil, "player: shut while their client has not reported Loaded")
local loadedAt = clock
remote.OnServerEvent.fire(fake, "Lift1", "Loaded", sa.id)
check(until_(function() return wa.openAt ~= nil end, 2 * L.Scan) and wa.openAt - loadedAt <= L.Scan,
	"player: the doors open on Loaded for this ride (" .. tostring(wa.openAt and wa.openAt - loadedAt) .. " s)")
hooks[wa] = nil
-- (b) a stale Loaded (the last ride's number) is ignored; this ride's opens
local wb, sb = ride(home)
check(type(sb.id) == "number" and sb.id ~= sa.id, "stale: a new Ride number (" .. tostring(sb.id) .. ")")
remote.OnServerEvent.fire(fake, "Lift1", "Loaded", sa.id)
step(L.ArrivalLoadMax / 2)
check(wb.openAt == nil, "stale: the last ride's Loaded leaves the doors shut")
remote.OnServerEvent.fire(fake, "Lift1", "Loaded", sb.id)
check(until_(function() return wb.openAt ~= nil end, 2 * L.Scan), "stale: this ride's Loaded opens them")
hooks[wb] = nil
-- (c) no Loaded: the doors open ArrivalLoadMax after the ride's end
local wc = ride(away)
check(until_(function() return wc.openAt ~= nil end, L.ArrivalLoadMax + limit), "cap: the doors open with no Loaded")
hooks[wc] = nil
check(shutFor(wc) >= L.ArrivalLoadMax and shutFor(wc) <= L.ArrivalLoadMax + 2 * L.Scan,
	"cap: shut ArrivalLoadMax past the ride's end (" .. shutFor(wc) .. " s)")
-- (d) an NPC aboard too: Loaded during the ride, the doors still wait SettleHold past the move
local npc = body("Companion", charRoot.CFrame - env.Vector3.new(0, HIP + ROOT_H / 2, 0) + env.Vector3.new(0, 0, 0.5))
local wd = watch("Lift1", { charRoot }, home)
remote.OnServerEvent.fire(fake, "Lift1", "Floor", home)
check(until_(function() return riderCar:GetAttribute("Riding") == true end, limit), "both: riding")
remote.OnServerEvent.fire(fake, "Lift1", "Loaded", riderCar:GetAttribute("Ride"))
check(until_(function() return wd.openAt ~= nil end, limit), "both: the doors open")
hooks[wd] = nil
check(wd.shutAtEnd and shutFor(wd) >= L.SettleHold and shutFor(wd) < L.SettleHold + 2 * L.Scan,
	"both: loaded in the ride, still shut SettleHold past the move for the NPC (" .. shutFor(wd) .. " s)")
-- and Loaded after the settle: the doors wait for it
local we, se = ride(away)
step(L.SettleHold + L.Scan)
check(we.openAt == nil, "both: the settle over, still shut for the player's Loaded")
remote.OnServerEvent.fire(fake, "Lift1", "Loaded", se.id)
check(until_(function() return we.openAt ~= nil end, 2 * L.Scan), "both: Loaded opens them")
hooks[we] = nil
npc:Destroy()
-- a player who dies mid-ride holds nothing: the doors open at the ride's end, their focus off
local wf = watch("Lift1", { charRoot }, home)
remote.OnServerEvent.fire(fake, "Lift1", "Floor", home)
check(until_(function() return riderCar:GetAttribute("Riding") == true end, limit), "dies: riding")
step(L.Scan)
check(next(foci) ~= nil, "dies: the focus on during the ride")
methods.FindFirstChildOfClass(character, "Humanoid").Health = 0
step(L.Scan)
check(next(foci) == nil, "dies: the focus off at once")
check(until_(function() return wf.openAt ~= nil end, limit), "dies: the doors open")
hooks[wf] = nil
check(shutFor(wf) >= 0 and shutFor(wf) < L.SettleHold, "dies: at the ride's end, not held (" .. shutFor(wf) .. " s)")
table.remove(players, table.find(players, fake))
character:Destroy()
step(limit)

-- ---------------------------------------------------------------- the client
-- LiftClient (studio/lifts/client) on the same mock, over the server's built world and state: one local player, a
-- RenderStepped fired by hand on the same clock, CollectionService's tags as AddTag set them, and stand-ins for what
-- is not the lifts' (HudText: the words as given, a width of one unit a character; DalbitDisplay: Kit.Display's values
-- by name). The car state's attributes are set here as the server sets them, so each case is exact.
local renderStepped = signal()
local function noop() end
local function getTagged(tag)
	local out = {}
	for _, d in methods.GetDescendants(workspace) do
		if rawget(d, "__tags")[tag] then
			table.insert(out, d)
		end
	end
	return out
end
local player = realNew("Player")
player.Name = "Rider"
local playerGui = realNew("Folder"); playerGui.Name = "PlayerGui"; playerGui.Parent = player
player.__props.CharacterAdded = signal()
player.__props.CharacterRemoving = signal()
local look = { GetAttribute = function(_, name) return Kit.Display[name] end }
-- each tag's added and removed signals, which a check fires as streaming would
local tagAdded, tagRemoved = {}, {}
local function tagSignal(set, tag)
	set[tag] = set[tag] or signal()
	return set[tag]
end
local clientServices = {
	CollectionService = { GetTagged = function(_, tag) return getTagged(tag) end,
		GetInstanceAddedSignal = function(_, tag) return tagSignal(tagAdded, tag) end,
		GetInstanceRemovedSignal = function(_, tag) return tagSignal(tagRemoved, tag) end },
	Players = { LocalPlayer = player },
	RunService = { RenderStepped = renderStepped, PreSimulation = signal(), BindToRenderStep = noop, UnbindFromRenderStep = noop },
	TweenService = { Create = function() return { Play = noop, Cancel = noop } end },
	ReplicatedStorage = { WaitForChild = function(_, name)
		if name == "DalbitPlayer" then
			return { WaitForChild = function(_, n) return { __module = n } end } -- the shared HUD modules' stand-ins
		elseif name == "DalbitDisplay" then
			return look
		elseif name == "DalbitShared" then -- DalbitShared's modules the client requires (Scope), from the bundle
			return { WaitForChild = function(_, n) return { __module = n } end }
		end
		return methods.WaitForChild(rs, name)
	end },
}
local clientGame = { GetService = function(_, n) return clientServices[n] or methods.GetService(game, n) end }
local function clientNew(cls, parent)
	local o = realNew(cls, parent)
	if cls == "TextButton" then
		o.__props.Activated = signal()
	elseif cls == "ScreenGui" then
		o.__props.AbsoluteSize = env.Vector2.new(1280, 720) -- a laptop screen: any size lays out
	end
	return o
end
-- HudText.width's calls, all and by text; whether floor 150's texts throw; the client modules' warnings
local measures, measuredText, fail150, warned = 0, {}, true, {}
local function warnedOf(part)
	for _, m in warned do
		if string.find(m, part, 1, true) then return true end
	end
	return false
end
local HudText = {
	new = function(cls, parent, opts)
		local o = clientNew(cls, parent)
		o.Text = opts and opts.text or ""
		return o
	end,
	text = function(label, text) label.Text = text end,
	-- the first measure throws (as TextService can), so the HUD's build warns and measures again; floor 150's texts
	-- (its chip's words and its figure) throw while fail150 is set, so the HUD gives them up after MeasureTries
	width = function(text)
		measures += 1
		measuredText[text] = (measuredText[text] or 0) + 1
		if measures == 1 then error("TextService unavailable") end
		if fail150 and string.sub(text, 1, 3) == "150" then error("TextService unavailable") end
		return #text
	end,
	role = noop,
}
HudText.Size = { Chip = "Chip", Title = "Title", Control = "Control" }
HudText.Role = { Primary = "Primary", Secondary = "Secondary" }
HudText.RingRole = { Rest = "Rest" }
HudText.PlateRole = { Panel = "Panel" }
HudText.plate = noop
HudText.ring = noop
-- the shared HUD components (DalbitPlayer's HudChips, HudLines, HudIcons, HudNames, HudViewport): a chip is a TextButton in its
-- cell, a rule and an icon a Frame
local hudShared = {
	HudText = HudText,
	HudChips = { chip = function(parent, opts)
		local b = clientNew("TextButton", parent)
		b.Text = opts.text or ""
		return { root = b }
	end, state = noop },
	HudLines = { rule = function(parent)
		local f = clientNew("Frame", parent)
		f.Size = env.UDim2.new(1, 0, 0, Kit.Display.Hairline)
		return f
	end },
	HudIcons = { Name = { dooropen = "dooropen", doorclose = "doorclose" }, new = function(parent)
		return clientNew("Frame", parent)
	end },
	HudNames = { State = { Rest = "Rest", Lit = "Lit" }, ChipKind = { Footer = "Footer" }, IconSize = { Default = "Default" } },
	-- the real screen: no override
	HudViewport = { height = function(fallback) return fallback end, area = function(gui) return gui.AbsoluteSize end,
		confine = noop },
}
local fired = {} -- the client's LiftRequest sends, each packed
local clientFolder = { WaitForChild = function(_, name)
	if srcs[name] ~= nil and name ~= "LiftClient" then -- a sibling module (LiftGui, LiftNames, LiftWorld, ...)
		return { __module = name }
	elseif name == "LiftRequest" then -- the server's is a plain signal here (InstanceProxy): its sends recorded
		return { FireServer = function(_, ...) table.insert(fired, table.pack(...)) end }
	end
	return methods.WaitForChild(rs.DalbitLifts, name)
end, FindFirstChild = function(_, name)
	return methods.FindFirstChild(rs.DalbitLifts, name)
end, ChildAdded = signal() }
local clientLoaded = {}
-- the client's Workspace: the shared clock, and DescendantAdded fired by a check as instances stream in
local descendantAdded = signal()
local clientWorkspace = setmetatable({ DescendantAdded = descendantAdded,
	GetServerTimeNow = function() return clock end }, { __index = function(_, k) return workspace[k] end })
local function clientReq(m)
	if type(m) == "string" then -- a sibling by its string path ("./LiftGui")
		m = { __module = assert(string.match(m, "^%./(%w+)$"), "runtime: an unknown client require path " .. m) }
	end
	if hudShared[m.__module] ~= nil then
		return hudShared[m.__module]
	end
	local name = m.__module
	if clientLoaded[name] == nil then
		local f = assert(loadstring(srcs[name], name))
		setfenv(f, setmetatable({ script = { Parent = clientFolder }, game = clientGame, Instance = { new = clientNew },
			require = clientReq, workspace = clientWorkspace, warn = function(m) table.insert(warned, m) end },
			{ __index = env }))
		clientLoaded[name] = f()
	end
	return clientLoaded[name]
end
-- what Lifts publishes for the displays and LEDs (Kit.Lifts: CallLedTag and HallsName in Config, the Halls
-- Configuration, each car state's Number), set here where the server has not, so the client's half stands alone
local config = rs.DalbitLifts.Config
for _, name in { "CallLedTag", "HallsName" } do
	if config:GetAttribute(name) == nil then
		config:SetAttribute(name, L[name])
	end
end
local hallsConfig = methods.FindFirstChild(rs.DalbitLifts, L.HallsName)
if not hallsConfig then
	hallsConfig = realNew("Configuration")
	hallsConfig.Name = L.HallsName
	hallsConfig.Parent = rs.DalbitLifts
end
for _, c in methods.GetChildren(cars) do
	if c:GetAttribute("Number") == nil then
		c:SetAttribute("Number", L.Numbers[c.Name])
	end
end
-- a call panel's DescendantAdded and DescendantRemoving (the mock's parts have none), which a check fires as a prompt
-- comes or goes under it; each panel gets a mock ProximityPrompt (the server's are plain tables, never parented), on
local function panelSignals(panel)
	panel.__props.DescendantAdded = signal()
	panel.__props.DescendantRemoving = signal()
end
local panelPrompts = {}
for _, panel in getTagged(L.CallTag) do
	panelSignals(panel)
	local prompt = realNew("ProximityPrompt")
	prompt.Enabled = true
	prompt.Parent = panel
	table.insert(panelPrompts, prompt)
end
check(#panelPrompts > 0, "client: the call panels carry CallTag")
-- the mock's instances have no attribute signals: a car state, the Halls and the player get AttributeChanged (the player
-- also one a name, GetAttributeChangedSignal), fired by SetAttribute as the engine does; Cars gets ChildAdded
local attributeSignals = {}
local function attributeSignal(o, name)
	attributeSignals[o] = attributeSignals[o] or {}
	attributeSignals[o][name] = attributeSignals[o][name] or signal()
	return attributeSignals[o][name]
end
for _, o in methods.GetChildren(cars) do
	o.__props.AttributeChanged = signal()
end
hallsConfig.__props.AttributeChanged = signal()
player.__props.AttributeChanged = signal()
cars.__props.ChildAdded = signal()
methods.GetAttributeChangedSignal = function(o, name) return attributeSignal(o, name) end
local setAttribute = methods.SetAttribute
methods.SetAttribute = function(o, k, v)
	local changed = o.__attr[k] ~= v
	setAttribute(o, k, v)
	if changed then
		local any = rawget(o, "__props").AttributeChanged
		if any ~= nil then any.fire(k) end
		if attributeSignals[o] ~= nil and attributeSignals[o][k] ~= nil then attributeSignals[o][k].fire() end
	end
end
local client = assert(loadstring(srcs.LiftClient, "LiftClient"))
setfenv(client, setmetatable({ script = { Parent = clientFolder }, game = clientGame,
	Instance = { new = clientNew }, require = clientReq, workspace = clientWorkspace }, { __index = env }))
client()
local function frame()
	renderStepped.fire()
end
local function near(a, b) return (a - b).Magnitude < 1e-6 end

-- the service doors: every landing leaf from where it was first seen, every car gate from its Cab's CFrame times
-- LiftShut, each raised by LiftSlide times the open fraction where its floor is the car's
local landing = { ["150"] = leaves("CoreLower"), ["151"] = leaves("CoreMain") }
local firstSeen = {}
for _, ls in landing do
	for _, leaf in ls do firstSeen[leaf] = leaf.CFrame.p end
end
local gates = {}
for _, d in methods.GetDescendants(svcModel) do
	if d:GetAttribute("LiftServes") then table.insert(gates, d) end
end
check(#gates > 0, "the service car's gates carry LiftServes")
local cab = svcModel.PrimaryPart
local function gateAt(g, f)
	return near(g.CFrame.p, (cab.CFrame * g:GetAttribute("LiftShut")).p + g:GetAttribute("LiftSlide") * f)
end
local function doorsAt(floor, fLanding, fGates, what)
	local ok = true
	for key, ls in landing do
		for _, leaf in ls do
			local f = if key == floor then fLanding else 0
			ok = ok and near(leaf.CFrame.p, firstSeen[leaf] + leaf:GetAttribute("LiftSlide") * f)
		end
	end
	for _, g in gates do
		local f = if string.find("," .. g:GetAttribute("LiftServes") .. ",", "," .. floor .. ",", 1, true) then fGates else 0
		ok = ok and gateAt(g, f)
	end
	check(ok, what)
end
local function stateAt(floor, doorState, riding)
	st:SetAttribute("Floor", floor)
	st:SetAttribute("DoorState", doorState)
	st:SetAttribute("Riding", riding)
	st:SetAttribute("Dir", 0)
	frame()
end
for _, floor in S.Floors do
	stateAt(floor, "Open", nil)
	doorsAt(floor, 1, 1, "client: open at " .. floor .. ", its landing leaves and its gate risen, the rest shut")
end
stateAt("150", "Closed", nil)
doorsAt("150", 0, 0, "client: every service door shut while the car stands shut")
st:SetAttribute("DoorFrom", 0)
st:SetAttribute("DoorT0", clock)
st:SetAttribute("DoorDuration", L.SlideTime)
clock += L.SlideTime / 2
stateAt("150", "Opening", nil)
doorsAt("150", 0.5, 0.5, "client: halfway up halfway through the opening")
stateAt("150", "Open", true)
doorsAt("150", 0, 0, "client: none open while the car rides")
-- the HUD: hidden off the cars; in one, a button per floor the car serves (its state's Floors), highest first
local hudGui = playerGui.LiftHud
local floorsFrame = hudGui.Panel.Floors
local function shownFloors()
	local out = {}
	for _, key in string.split(rs.DalbitLifts.Config:GetAttribute("Floors"), ",") do
		if floorsFrame["Floor_" .. key].Visible then table.insert(out, key) end
	end
	return table.concat(out, ",")
end
stateAt("151", "Open", nil)
check(hudGui.Enabled == false, "client: no HUD off the cars")
player:SetAttribute(L.PlayerAttribute, "ServiceLift")
frame()
local tries = L.Hud.MeasureTries
check(hudGui.Enabled == true and shownFloors() == "", "client: the HUD shows no floors while 150's widths are missing")
check(measuredText["150"] == tries and warnedOf("given up"),
	"client: 150's figure tried MeasureTries times (" .. tostring(measuredText["150"]) .. "), then given up with a warning")
check(warnedOf("keep the last floors"), "client: the held list warned")
frame()
check(measuredText["150"] == tries, "client: nothing measured again once given up, while the list stays")
st:SetAttribute("Floors", "151")
frame()
check(shownFloors() == "151", "client: re-laid when the car's floors change (only 151)")
check(measuredText["151"] ~= nil and measuredText["151"] >= 1, "client: the first failed measure (" .. tostring(measures)
	.. " calls) was measured again, 151's widths in")
fail150 = false
st:SetAttribute("Floors", "150,151")
frame()
frame()
check(shownFloors() == "150,151" and measuredText["150"] == tries + 1,
	"client: a later change of the list tries 150's texts afresh, and the floors are served")
local measured = measures
st:SetAttribute("Floors", "151")
frame()
check(shownFloors() == "151" and measures == measured, "client: re-laid from the cached widths, nothing measured in the frame")
st:SetAttribute("Floors", table.concat(S.Floors, ","))
player:SetAttribute(L.PlayerAttribute, nil)
frame()
check(hudGui.Enabled == false, "client: the HUD hides when the player leaves the car")

-- the call panels' prompts: off while the player is aboard, on again after; a prompt added under a panel, and a fresh
-- panel streamed in, take the current state at once; a panel that left is no longer set
local function allPrompts(on)
	for _, prompt in panelPrompts do
		if prompt.Enabled ~= on then return false end
	end
	return true
end
check(allPrompts(true), "client prompts: on while the player is in no car")
player:SetAttribute(L.PlayerAttribute, "ServiceLift")
frame()
check(allPrompts(false), "client prompts: every call panel's prompts off while aboard")
local onePanel = getTagged(L.CallTag)[1]
local late = realNew("ProximityPrompt")
late.Enabled = true
late.Parent = onePanel
onePanel.DescendantAdded.fire(late)
check(late.Enabled == false, "client prompts: a prompt added under a panel while aboard is off at once")
local fresh = realNew("Part")
panelSignals(fresh)
local freshPrompt = realNew("ProximityPrompt")
freshPrompt.Enabled = true
freshPrompt.Parent = fresh
fresh.Parent = workspace
fresh.__tags[L.CallTag] = true
tagSignal(tagAdded, L.CallTag).fire(fresh)
check(freshPrompt.Enabled == false, "client prompts: a panel streamed in while aboard takes the state at once")
fresh.__tags[L.CallTag] = nil
fresh.Parent = nil
tagSignal(tagRemoved, L.CallTag).fire(fresh)
player:SetAttribute(L.PlayerAttribute, nil)
frame()
check(allPrompts(true) and late.Enabled == true, "client prompts: on again once the player leaves the car")
check(freshPrompt.Enabled == false, "client prompts: a panel that left is no longer set")
onePanel.DescendantRemoving.fire(late)
late.Parent = nil
player:SetAttribute(L.PlayerAttribute, "ServiceLift")
frame()
check(late.Enabled == true, "client prompts: a prompt removed from its panel is no longer set")
player:SetAttribute(L.PlayerAttribute, nil)
frame()

-- the displays: a landing display of car `name` at floor (or its car's own, floor nil), and its SurfaceGui's parts
local function displayOf(name, floor)
	for _, d in getTagged(L.DisplayTag) do
		if d:GetAttribute("LiftCar") == name and d:GetAttribute("LiftFloor") == floor then
			return d, methods.FindFirstChildOfClass(d, "SurfaceGui")
		end
	end
	error("no display of " .. name .. " at " .. tostring(floor))
end
local function same(a, b) return a:ToHex() == b:ToHex() end
local D = Kit.Display
-- car state c standing shut at floor, not riding
local function standAt(c, floor)
	c:SetAttribute("Floor", floor)
	c:SetAttribute("DoorState", "Closed")
	c:SetAttribute("Riding", nil)
	c:SetAttribute("Dir", 0)
end
local lift1, lift2 = cars.Lift1, cars.Lift2
standAt(lift1, "150")
standAt(lift2, "151")
frame()
local plate1, gui1 = displayOf("Lift1", "150")
check(gui1.Car.Text == L.Numbers.Lift1 and gui1.Number.Text == "150" and gui1.Unit.Text == L.Display.FloorUnit,
	"client: Lift1's display at 150 reads its number and 150 with its unit")
lift1:SetAttribute("Number", "X")
frame()
check(gui1.Car.Text == "X", "client: the car's number is its state's Number")
lift1:SetAttribute("Number", L.Numbers.Lift1)
frame()
check(same(gui1.Car.TextColor3, D.Led) and same(gui1.Number.TextColor3, D.Led) and gui1.Field.BackgroundTransparency == 1,
	"client: at rest, Led on black glass")
-- the arrow: Lift1 riding up from 150 to 151
local up, down = gui1.ArrowBox.Up, gui1.ArrowBox.Down
local function frames(a)
	local out = {}
	for _, f in methods.GetChildren(a) do if f.ClassName == "Frame" then table.insert(out, f) end end
	return out
end
check(up.Visible == false and down.Visible == false, "client: no arrow while the car stands with no way")
-- the row's boxes before the ride: the counter's numbers and the destination's names fill them, never move them
local function boxes(gui)
	local out = {}
	for _, name in { "Car", "CarUnit", "Rule", "ArrowBox", "Number", "Unit", "Name" } do
		local o = methods.FindFirstChild(gui, name) -- not gui[name]: "Name" is the gui's own property
		out[name] = { o.Position[1], o.Position[2], o.Size[1], o.Size[2], o.TextSize }
	end
	return out
end
local rowBefore = boxes(gui1)
lift1:SetAttribute("Riding", true)
lift1:SetAttribute("Dir", 1)
lift1:SetAttribute("RideFrom", "150")
lift1:SetAttribute("RideTo", "151")
lift1:SetAttribute("RideT0", clock)
lift1:SetAttribute("RideDuration", L.RideNear)
local cycle = math.ceil(clock / D.ArrowPeriod + 1) * D.ArrowPeriod -- a cycle's start, ahead on the clock
clock = cycle
frame()
local tall = 1 + D.ArrowGlide
local rest = (1 - 1 / tall) / 2 -- the arrow's top at rest, a share of its box (the mock's UDim2.fromScale keeps its
-- arguments in order: [2] is the Y scale)
check(up.Visible == true and down.Visible == false, "client: riding up, the up arrow")
check(math.abs(up.Position[2] - (rest + D.ArrowGlide / 2 / tall)) < 1e-9 and same(frames(up)[1].BackgroundColor3,
	plate1.Color), "client: at a cycle's start the arrow trails its rest by half its glide, faded to the field")
clock = cycle + D.ArrowPeriod / 2
frame()
check(math.abs(up.Position[2] - rest) < 1e-9 and same(frames(up)[1].BackgroundColor3, D.Led),
	"client: mid-cycle at its rest, full Led")
local rowRiding, still = boxes(gui1), true
for name, b in rowBefore do
	for k = 1, 5 do
		still = still and rowRiding[name][k] == b[k]
	end
end
check(still and methods.FindFirstChild(gui1, "Name").Text == L.Floors["151"].ko .. " " .. L.Floors["151"].en,
	"client: riding, the row holds its layout, the destination's names in it")
clock = cycle + D.ArrowPeriod * 0.9
frame()
check(up.Position[2] < rest - 1e-9, "client: late in the cycle ahead of its rest (up)")
player:SetAttribute(rs.DalbitLifts.Config:GetAttribute("ReduceMotion"), true)
frame()
check(math.abs(up.Position[2] - rest) < 1e-9 and same(frames(up)[1].BackgroundColor3, D.Led),
	"client: reduce motion: the arrow still at its rest, full")
player:SetAttribute(rs.DalbitLifts.Config:GetAttribute("ReduceMotion"), nil)
lift1:SetAttribute("Dir", -1)
frame()
check(up.Visible == false and gui1.ArrowBox.Down.Visible == true, "client: riding down, the down arrow")
for _, k in { "Riding", "RideFrom", "RideTo", "RideT0", "RideDuration" } do lift1:SetAttribute(k, nil) end
standAt(lift1, "150")
-- the inverted look: Lift1 open at 150, faded on the clock over InvertFade
lift1:SetAttribute("DoorState", "Open")
frame()
clock += D.InvertFade
frame()
check(gui1.Field.BackgroundTransparency == 0 and same(gui1.Number.TextColor3, D.InvertInk)
	and same(gui1.Car.TextColor3, D.InvertInk), "client: open at its floor, the inverted look after InvertFade")
standAt(lift1, "150")
frame()
clock += D.InvertFade
frame()
check(gui1.Field.BackgroundTransparency == 1 and same(gui1.Number.TextColor3, D.Led), "client: shut, back to Led")
-- a display that leaves (its tag removed) drops its record, fade and all: back mid-fade, it takes the look at once
lift1:SetAttribute("DoorState", "Open")
frame()
clock += D.InvertFade / 2
frame()
check(math.abs(gui1.Field.BackgroundTransparency - 0.5) < 1e-6, "client: halfway through the fade to the inverted look")
tagSignal(tagRemoved, L.DisplayTag).fire(plate1)
tagSignal(tagAdded, L.DisplayTag).fire(plate1)
frame()
check(gui1.Field.BackgroundTransparency == 0, "client: a display back after leaving starts anew, the look at once")
standAt(lift1, "150")
frame()
clock += D.InvertFade
frame()
check(gui1.Field.BackgroundTransparency == 1, "client: and fades back to Led as before")

-- the call LEDs: the West bank's at 150 (up only: the lowest floor)
local function ledOf(bank, floor)
	for _, led in getTagged(L.CallLedTag) do
		if led:GetAttribute("LiftBank") == bank and led:GetAttribute("LiftFloor") == floor then
			return methods.FindFirstChildOfClass(led, "SurfaceGui")
		end
	end
	error("no LED of " .. bank .. " at " .. floor)
end
local led = ledOf("West", "150")
local row = led.Up
local hall = L.hallName("West", "150", 1)
check(row:GetAttribute("Hall") == hall and row.Arrow.Visible == false and row.Number.Text == "",
	"client: the LED dark while its call is not lit")
hallsConfig:SetAttribute(hall, "")
frame()
check(row.Arrow.Visible == true and row.Number.Text == "", "client: lit, no car yet: the arrow alone")
hallsConfig:SetAttribute(hall, "Lift2")
frame()
check(row.Arrow.Visible == true and row.Number.Text == L.Numbers.Lift2, "client: assigned: the arrow and Lift2's number")
-- the line centred across for that number: the arrow and the number where the row's places for it put them
local function placed(text)
	local arrowAt, numberAt = clientReq({ __module = "LiftGui" }).ledAt(text)
	local a, n = row:GetAttribute(arrowAt), row:GetAttribute(numberAt)
	return a ~= nil and row.Arrow.Position[1] == a.X and row.Arrow.Position[2] == a.Y and row.Number.Position[1] == n.X
		and row.Number.Position[2] == n.Y
end
check(placed(L.Numbers.Lift2), "client: assigned: the line centred for Lift2's number")
local svc = ledOf(S.Bank, "151")
local svcHall = L.hallName(S.Bank, "151", -1)
hallsConfig:SetAttribute(svcHall, S.CarName)
frame()
check(svc.Down.Arrow.Visible == true and svc.Down.Number.Text == S.Number, "client: the service LED shows S")
hallsConfig:SetAttribute(svcHall, nil)

-- the pulse: Lift2's display at 150 while it comes to that call; Lift1's beside it steady
local plate2, gui2 = displayOf("Lift2", "150")
clock = math.ceil(clock / D.CarPulse + 1) * D.CarPulse + D.CarPulse / 2 -- a pulse's dim middle
frame()
check(same(gui2.Car.TextColor3, plate2.Color:Lerp(D.Led, 1 - D.CarPulseDim)),
	"client: the coming car's number dimmed at its pulse's middle")
check(same(gui1.Car.TextColor3, D.Led), "client: another car's number steady")
player:SetAttribute(rs.DalbitLifts.Config:GetAttribute("ReduceMotion"), true)
frame()
check(same(gui2.Car.TextColor3, D.Led), "client: reduce motion: the coming car's number steady")
player:SetAttribute(rs.DalbitLifts.Config:GetAttribute("ReduceMotion"), nil)
hallsConfig:SetAttribute(hall, nil)
frame()
check(same(gui2.Car.TextColor3, D.Led) and row.Arrow.Visible == false and row.Number.Text == "",
	"client: the call served: the LED clear, the number steady")

-- the arrival's load (brief 26 item 12): riding Lift3 to 150, the client fires Loaded for its ride once Lift3's landing
-- at 150 has streamed in and Workspace has stayed quiet (at most LoadQuietMost arrivals) for LoadQuiet; once a ride
local lift3 = cars.Lift3
standAt(lift3, "151")
local function loadedSends()
	local out = {}
	for _, f in fired do
		if f[2] == "Loaded" then table.insert(out, f) end
	end
	return out
end
local sentinels = {}
for _, leaf in getTagged(L.LeafTag) do
	if leaf:GetAttribute("LiftCar") == "Lift3" and leaf:GetAttribute("LiftFloor") == "150" then
		table.insert(sentinels, leaf)
		tagRemoved[L.LeafTag].fire(leaf) -- not streamed in yet
	end
end
check(#sentinels > 0, "client load: Lift3's landing leaves at 150 (the sentinels)")
local dt = 1 / 60
local function frames(seconds, perFrame)
	local t1 = clock + seconds
	while clock < t1 do
		clock += dt
		for _ = 1, perFrame do
			descendantAdded.fire()
		end
		frame()
	end
end
player:SetAttribute(L.PlayerAttribute, "Lift3")
lift3:SetAttribute("Riding", true)
lift3:SetAttribute("Dir", 0) -- no HUD arrow: the mock's UDim2 has no Y to glide it by
lift3:SetAttribute("RideFrom", "151")
lift3:SetAttribute("RideTo", "150")
lift3:SetAttribute("RideT0", clock)
lift3:SetAttribute("RideDuration", L.RideNear)
lift3:SetAttribute("Ride", 7)
frames(2 * L.LoadQuiet, 0)
check(#loadedSends() == 0, "client load: quiet, but the destination's landing not streamed in: no Loaded")
for _, leaf in sentinels do
	tagAdded[L.LeafTag].fire(leaf)
end
-- the stream-in: LoadQuietMost arrivals a frame (builder3's arrivals brought some 300 a frame for 2 s), then the
-- house's background, half of LoadQuietMost in each LoadQuiet
local trickle = math.floor(L.LoadQuietMost / 2 / (L.LoadQuiet / dt))
frames(2 * L.LoadQuiet, L.LoadQuietMost)
check(#loadedSends() == 0, "client load: the landing in, the stream still arriving: no Loaded")
local lastBusy = clock
local sentAt = nil
while clock < lastBusy + 2 * L.LoadQuiet and not sentAt do
	frames(dt, trickle)
	if #loadedSends() > 0 then sentAt = clock end
end
check(sentAt ~= nil and sentAt - lastBusy >= L.LoadQuiet - 2 * dt and sentAt - lastBusy <= L.LoadQuiet + dt,
	"client load: Loaded once the stream has left the last LoadQuiet, the background trickling on ("
		.. tostring(sentAt and sentAt - lastBusy) .. " s)")
local sent = loadedSends()[1]
check(sent[1] == "Lift3" and sent[3] == 7, "client load: Loaded names the car and its ride (Lift3, 7)")
frames(L.LoadQuiet, 0)
check(#loadedSends() == 1, "client load: once a ride")
-- the car landed (no RideTo now, Floor the destination) on a new ride: Loaded for it once the window has passed
for _, k in { "Riding", "RideFrom", "RideTo", "RideT0", "RideDuration" } do lift3:SetAttribute(k, nil) end
lift3:SetAttribute("Floor", "150")
lift3:SetAttribute("Loading", true)
lift3:SetAttribute("Ride", 8)
frames(L.LoadQuiet / 2, 0)
check(#loadedSends() == 1, "client load: a new ride seen, not before LoadQuiet")
frames(L.LoadQuiet, 0)
check(#loadedSends() == 2 and loadedSends()[2][3] == 8, "client load: then Loaded for the new ride (8)")
lift3:SetAttribute("Ride", nil)
lift3:SetAttribute("Loading", nil)
player:SetAttribute(L.PlayerAttribute, nil)
standAt(lift3, "150")
frame()
print("ALL PASS")
