-- Offline run of the lifts' runtime with tower banks (brief 42 answers 6, 10, 19, 26 and 49): studio/lifts/Lifts.luau's
-- Lifts.start on build_mock_test's mock, as runtime.luau runs it, with Kit.Lifts.Towers holding three mock tower
-- banks: NEEDLE (two cars, a ground lobby showing L and a sky deck showing 88, a directory plate), STAGE (one car below
-- the street, three stops, its call panel placed) and GUST (its lobby missing: it warns and stays off), their lobbies
-- mock models under Workspace holding LiftDoor leaves. First beside Moonlight's banks: Moonlight's cars, floors,
-- landings, displays, numbers and Config as without towers; each tower bank's cars on its own floors and numbers, its
-- landings, displays and directory on its floors only, its leaves tagged to its own cars, its Config group and
-- figures; a one-bank plate listing its own floors; a hall call on a tower floor answered by its own car, which rides
-- to the sky deck by that floor's level; an NPC arrival taking a Moonlight car only. Then, run afresh with no
-- Workspace.Dalbit.Building and NEEDLE's plate given a tower's stops (TowerDirectory.stops, as on a tower of several
-- banks): Moonlight's lifts warn and stay off, the tower banks start on their own, and the plate lists every stop over
-- its bank's names. Then, run afresh beside NEEDLE, TURN: NEEDLE's data turned by a frame (brief 64 item 30.3): every
-- part of its landings and cars stands as NEEDLE's turned about the pivot (Kit.yaw's sense checked on the mock's
-- CFrame, which turns as Roblox's does), its car leaves' and lobby leaves' slides turned, each lobby leaf tagged to its
-- own car, a hall call answered with its cab riding straight up, and a player over that cab's floor aboard it.
-- Run from the repo root:
--     python3 studio/lifts/tests/towerrun.py
-- Prints one line per check and errors on the first failure.
local ctx, SRC = ...
local env, methods, requireModule, kit, root = ctx.env, ctx.methods, ctx.requireModule, ctx.kit, ctx.root
local srcs = assert(loadstring(SRC))()
local game, workspace = env.game, env.workspace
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
local clock = 0
methods.GetServerTimeNow = function() return clock end
methods.GetPartBoundsInBox = function() return {} end
function methods.FindFirstAncestorWhichIsA(o, cls)
	local p = o.Parent
	while p and not methods.IsA(p, cls) do
		p = p.Parent
	end
	return p
end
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
local CS = { AddTag = function(_, inst, tag) inst.__tags[tag] = true end }
local PlayersS = { GetPlayers = function() return {} end, GetPlayerFromCharacter = function() return nil end,
	PlayerRemoving = signal() }
local RunServiceS = { Heartbeat = heartbeat }
local gameProxy = { GetService = function(_, n)
	if n == "CollectionService" then return CS elseif n == "Players" then return PlayersS
	elseif n == "RunService" then return RunServiceS end
	return methods.GetService(game, n)
end }
local prompts = {} -- every call prompt made, in build order: Moonlight's landings, then each tower bank's
local realNew = env.Instance.new
local InstanceProxy = { new = function(cls, parent)
	if cls == "BindableEvent" then
		local s = signal()
		return { Event = s, Fire = function(_, ...) s.fire(...) end }
	elseif cls == "RemoteEvent" then
		return { Name = "", OnServerEvent = signal() }
	elseif cls == "ProximityPrompt" then
		local p = { Triggered = signal() }
		table.insert(prompts, p)
		return p
	end
	return realNew(cls, parent)
end }
local taskProxy = setmetatable({ wait = function()
	if coroutine.isyieldable() then
		coroutine.yield()
	end
end }, { __index = env.task })
local warned = {} -- every warning the lifts' modules give
local function warnOf(...)
	table.insert(warned, table.concat({ ... }, " "))
end
local loaded = {}
local folder = { WaitForChild = function(_, name) return { __module = name } end }
local function req(m)
	if type(m) == "string" then
		m = { __module = assert(string.match(m, "^%./(%w+)$"), "towerrun: an unknown require path " .. m) }
	end
	if type(m) == "table" and m.__module then
		local name = m.__module
		if loaded[name] == nil then
			local f = assert(loadstring(assert(srcs[name], "towerrun: no source for " .. name), name))
			setfenv(f, setmetatable({ script = { Parent = folder }, game = gameProxy, Instance = InstanceProxy,
				require = req, OverlapParams = { new = function() return {} end }, task = taskProxy, warn = warnOf,
				os = setmetatable({ clock = function() return clock end }, { __index = os }) }, { __index = env }))
			loaded[name] = f()
		end
		return loaded[name]
	end
	return requireModule(m)
end
local function check(cond, what) print((cond and "PASS  " or "FAIL  ") .. what); if not cond then error(what) end end
local function step(seconds)
	local t1 = clock + seconds
	while clock < t1 do
		clock += 0.05
		heartbeat.fire()
	end
end

local Kit = requireModule(kit.Kit)
local L = Kit.Lifts
-- ---------------------------------------------------------------- the mock tower banks and their lobbies
local function needle()
	return {
		id = "NEEDLE", group = "Towers", tickets = false, home = "NEEDLE_L",
		cars = { names = { "Needle1", "Needle2" }, numbers = { "1", "2" } },
		floors = {
			NEEDLE_L = { z = 10, lobby = "Seoul.Needle.L", ko = "로비", en = "LOBBY", label = "L", n = 0, framed = false,
				teleport = { 505, 10 } },
			NEEDLE_SKY = { z = 900, lobby = "Seoul.Needle.Sky", ko = "전망대", en = "SKY DECK", label = "88", n = 88,
				framed = true, teleport = { 505, 10 } },
		},
		doors = { axis = "x", face = 500, inward = 1, wall = 1, a0 = 0, pitch = 10.5, size = 10, depth = 12, door = 5,
			height = 8.5 },
		directory = { ko = "바늘", en = "NEEDLE", a0 = 22, a1 = 30, clad = 0.2 },
	}
end
local function stage()
	local function floor(z, label, n, en)
		return { z = z, lobby = "Seoul.Stage." .. en, ko = "무대", en = en, label = label, n = n, framed = false }
	end
	return {
		id = "STAGE", group = "Below", tickets = false, home = "STAGE_B1",
		cars = { names = { "Stage1" }, numbers = { "1" } },
		floors = { STAGE_B3 = floor(-30, "B3", -3, "PLANT"), STAGE_B2 = floor(-20, "B2", -2, "DOCK"),
			STAGE_B1 = floor(-10, "B1", -1, "STAGE") },
		doors = { axis = "x", face = 300, inward = -1, wall = 1, a0 = 0, pitch = 14, size = 14, depth = 16, door = 8,
			height = 9, carH = 12, panel = 16 },
	}
end
local function gust()
	local t = needle()
	t.id, t.group = "GUST", "Towers"
	t.cars = { names = { "Gust1", "Gust2" }, numbers = { "1", "2" } }
	t.home = "GUST_L"
	t.floors = { GUST_L = t.floors.NEEDLE_L, GUST_SKY = t.floors.NEEDLE_SKY }
	t.floors.GUST_L = table.clone(t.floors.GUST_L)
	t.floors.GUST_L.lobby = "Seoul.Gust.L" -- never built: the bank stays off
	t.floors.GUST_SKY = table.clone(t.floors.GUST_SKY)
	t.floors.GUST_SKY.lobby = "Seoul.Gust.Sky"
	return t
end
L.Towers = { needle(), stage(), gust() }

-- a lobby model at path under Workspace holding a pair of LiftDoor leaves at each of tower's doors on floor
local function lobby(tower, key)
	local f = tower.floors[key]
	local node = workspace
	for _, name in string.split(f.lobby, ".") do
		local child = node:FindFirstChild(name)
		if child == nil then
			child = realNew("Model"); child.Name = name; child.Parent = node
		end
		node = child
	end
	local d = tower.doors
	local jamb = (d.size - d.door) / 2
	for k = 0, #tower.cars.names - 1 do
		local a0 = d.a0 + k * d.pitch + jamb
		for _, v in { a0 + d.door / 4, a0 + 3 * d.door / 4 } do
			local leaf = realNew("Part"); leaf.Name = L.DoorName
			leaf.CFrame = env.CFrame.new(Kit.world(d.face - d.inward * d.wall / 2, v, f.z + d.height / 2))
			leaf.Parent = node
		end
	end
end
for _, t in { needle(), stage() } do
	for key in t.floors do
		lobby(t, key)
	end
end

local function attrsOf(o)
	return o:GetAttribute("Floors"), o:GetAttribute("Number"), o:GetAttribute("Bank")
end
local function tagged(o, tag)
	return o.__tags ~= nil and o.__tags[tag] == true
end
-- the display screens (DisplayTag) under a landing model
local function displays(m)
	local out = {}
	for _, d in methods.GetDescendants(m) do
		if d.Name == "Display" and tagged(d, L.DisplayTag) then
			table.insert(out, d)
		end
	end
	return out
end
local function textOf(screen, name)
	for _, d in methods.GetDescendants(screen) do
		if d.Name == name and d.ClassName == "TextLabel" then
			return d.Text
		end
	end
	return nil
end

-- ---------------------------------------------------------------- run 1: Moonlight's banks and the tower banks
local dalbit = realNew("Folder"); dalbit.Name = "Dalbit"; dalbit.Parent = workspace
root.Parent = dalbit
local Lifts = req({ __module = "Lifts" })
Lifts.start()
step(0.1)
local rs = methods.GetService(game, "ReplicatedStorage")
local cars = rs.DalbitLifts.Cars
local config = rs.DalbitLifts.Config
local built = workspace.DalbitLifts

-- Moonlight's outputs as without towers
for i = 1, 6 do
	local floors, number, bank = attrsOf(cars["Lift" .. i])
	check(floors == "150,151" and number == tostring(i) and bank == L.Banks[(i - 1) // 3 + 1],
		"Lift" .. i .. ": Moonlight's floors, number and bank")
end
check(cars.ServiceLift:GetAttribute("Floors") == "150,151" and cars.ServiceLift:GetAttribute("Number") == "S",
	"the service car as before")
check(config:GetAttribute("Floors") == "150,151" and config:GetAttribute("N_151") == 151
	and config:GetAttribute("Fig_151") == nil, "Config's Moonlight floors as before, with no figure")
for _, key in { "150", "151" } do
	check(#displays(built["Landing_" .. key]) == 6, "Landing_" .. key .. ": six displays, Moonlight's doors only")
end

-- the tower banks: their own cars, floors and numbers
local n1f, n1n, n1b = attrsOf(cars.Needle1)
check(n1f == "NEEDLE_L,NEEDLE_SKY" and n1n == "1" and n1b == "NEEDLE", "Needle1: its bank's two floors, number 1")
check(cars.Needle2:GetAttribute("Number") == "2", "Needle2: number 2")
local s1f, s1n = attrsOf(cars.Stage1)
check(s1f == "STAGE_B3,STAGE_B2,STAGE_B1" and s1n == "1", "Stage1: its three stops, lowest first, number 1")
check(cars:FindFirstChild("Gust1") == nil and built:FindFirstChild("Landing_GUST_L") == nil, "GUST (its lobby missing) stays off")
local gustWarned = false
for _, w in warned do
	gustWarned = gustWarned or (string.find(w, "GUST", 1, true) ~= nil and string.find(w, "missing", 1, true) ~= nil)
end
check(gustWarned, "GUST's missing lobby warned")
check(cars.Needle1:GetAttribute("Floor") == "NEEDLE_L" and cars.Stage1:GetAttribute("Floor") == "STAGE_B1",
	"each tower car stands at its home")

-- landings, displays and directories on a tower bank's own floors only
local nl = built:FindFirstChild("Landing_NEEDLE_L")
check(nl ~= nil and built:FindFirstChild("Landing_NEEDLE_SKY") ~= nil, "NEEDLE's two landings")
local nd = displays(nl)
check(#nd == 2, "Landing_NEEDLE_L: a display per NEEDLE door")
check(nd[1]:GetAttribute("LiftCar") == "Needle1" or nd[1]:GetAttribute("LiftCar") == "Needle2",
	"its displays show NEEDLE's cars")
check(textOf(nd[1], "Number") == "L" and textOf(nd[1], "Car") ~= nil, "the ground's display shows L")
check(textOf(displays(built.Landing_NEEDLE_SKY)[1], "Number") == "L", "the sky deck's display shows the cars' home")
local marks = {}
for _, d in methods.GetDescendants(built.Needle1) do
	if d.ClassName == "TextLabel" and d.Text ~= "" then
		marks[d.Text] = true
	end
end
check(marks.L and marks["88"] and not marks.NEEDLE_L and not marks["151"],
	"Needle1's panel marks its floors' figures (L, 88), no key and no Moonlight floor")
check(nl:FindFirstChild("Directory") ~= nil, "NEEDLE's directory plate (two doors)")
local dirTitle = textOf(nl:FindFirstChild("Directory"), "Title")
check(dirTitle == "바늘 NEEDLE", "the plate's title is the tower's: " .. tostring(dirTitle))
-- a one-bank tower's plate: its own floors' rows, the highest first, each its figure and names and no second line
local function plateRows(landing)
	local out = {}
	for _, d in methods.GetChildren(methods.FindFirstChildWhichIsA(landing:FindFirstChild("Directory"), "SurfaceGui")) do
		if string.sub(d.Name, 1, 4) == "Row_" then
			table.insert(out, { name = d.Name, key = textOf(d, "Key"), names = textOf(d, "Name"), line = textOf(d, "Venues") })
		end
	end
	return out
end
local nRows = plateRows(nl)
check(#nRows == 2 and nRows[1].name == "Row_NEEDLE_SKY" and nRows[1].key == "88" and nRows[1].names == "전망대 SKY DECK"
	and nRows[2].name == "Row_NEEDLE_L" and nRows[2].key == "L" and nRows[1].line == nil and nRows[2].line == nil,
	"a one-bank plate lists its own floors, the highest first, with no bank line")
check(#displays(built.Landing_STAGE_B2) == 1 and built.Landing_STAGE_B2:FindFirstChild("Directory") == nil,
	"STAGE: one display a stop, no directory")
check(built:FindFirstChild("Landing_NEEDLE_L") ~= nil and #displays(built.Landing_150) == 6,
	"no tower floor on Moonlight's landings")

-- the leaves: each tower lobby's tagged to its own bank's cars
local ownLeaves = true
for _, pair in { { "Seoul.Needle.L", "Needle" }, { "Seoul.Needle.Sky", "Needle" }, { "Seoul.Stage.DOCK", "Stage" } } do
	local node = workspace
	for _, name in string.split(pair[1], ".") do
		node = node[name]
	end
	for _, leaf in methods.GetChildren(node) do
		local car = leaf:GetAttribute("LiftCar")
		ownLeaves = ownLeaves and tagged(leaf, L.LeafTag) and type(car) == "string"
			and string.sub(car, 1, #pair[2]) == pair[2]
	end
end
check(ownLeaves, "every tower leaf tagged to a car of its own bank")
local leafCars = {}
for _, leaf in methods.GetChildren(workspace.Seoul.Needle.L) do
	leafCars[leaf:GetAttribute("LiftCar")] = (leafCars[leaf:GetAttribute("LiftCar")] or 0) + 1
end
check(leafCars.Needle1 == 2 and leafCars.Needle2 == 2, "two leaves to each NEEDLE car")

-- Config: the tower groups and figures
check(config:GetAttribute("Towers") == "NEEDLE,STAGE", "Config's Towers")
check(config:GetAttribute("Tower_NEEDLE") == "NEEDLE_L,NEEDLE_SKY", "NEEDLE's floor list")
check(config:GetAttribute("Fig_NEEDLE_L") == "L" and config:GetAttribute("N_NEEDLE_SKY") == 88
	and config:GetAttribute("En_NEEDLE_SKY") == "SKY DECK", "a tower floor's figure, number and names")

-- a hall call on NEEDLE's sky deck: answered by a NEEDLE car, which rides there by the floor's level
local towerPrompts = 2 + 4 -- NEEDLE's two floors (one way each), STAGE's three (1 + 2 + 1)
local skyDown = prompts[#prompts - towerPrompts + 2] -- NEEDLE_SKY's down prompt, after NEEDLE_L's up
local halls = rs.DalbitLifts[L.HallsName]
local cab0 = { Needle1 = built.Needle1.Cab.Position.Y, Needle2 = built.Needle2.Cab.Position.Y }
skyDown.Triggered.fire({ GetAttribute = function() return nil end })
step(L.Scan)
local locked = halls:GetAttribute(L.hallName("NEEDLE", "NEEDLE_SKY", -1))
check(locked == "Needle1" or locked == "Needle2", "the NEEDLE sky deck's down lamp names a NEEDLE car: " .. tostring(locked))
step(L.RideFar + 4 * L.SlideTime + L.ArrivalLoadMax)
local rode = cars[locked]
check(rode:GetAttribute("Floor") == "NEEDLE_SKY", "the car stands at the sky deck")
check(math.abs(built[locked].Cab.Position.Y - cab0[locked] - (900 - 10)) < 1e-6,
	"the cab moved by the sky deck's level")

-- NPC tickets ride Moonlight's banks only
local ticket = Lifts.arrive("151", 2, 5)
check(ticket ~= nil and string.match(ticket.car, "^Lift%d$") ~= nil, "an NPC arrival takes a Moonlight car")
ticket.done()

-- ---------------------------------------------------------------- run 2: the tower banks alone
root.Parent = nil
dalbit.Parent = nil
heartbeat = signal()
RunServiceS.Heartbeat = heartbeat
table.clear(loaded)
table.clear(warned)
table.clear(prompts)
-- NEEDLE's plate as on a tower of several banks: every stop of the tower, each over the names of its bank (Kit's
-- Lifts.TowerBanks Core and LegA; a stop of another bank between its two)
local CORE, OTHER = L.TowerBanks.Core, L.TowerBanks.LegA
local function stop(key, label, ko, en, bank)
	return { key = key, label = label, ko = ko, en = en, bankKo = bank.ko, bankEn = bank.en }
end
L.Towers[1].directory.stops = { stop("NEEDLE_L", "L", "로비", "LOBBY", CORE), stop("NEEDLE_PARK", "40", "공원", "PARK", OTHER),
	stop("NEEDLE_SKY", "88", "전망대", "SKY DECK", CORE) }
local Alone = req({ __module = "Lifts" })
Alone.start()
step(0.1)
cars = rs.DalbitLifts.Cars
config = rs.DalbitLifts.Config
local offWarned = false
for _, w in warned do
	offWarned = offWarned or string.find(w, "Moonlight's lifts stay off", 1, true) ~= nil
end
check(offWarned, "no Workspace.Dalbit.Building: Moonlight's lifts warn and stay off")
check(cars:FindFirstChild("Lift1") == nil and cars:FindFirstChild("ServiceLift") == nil, "no Moonlight car")
check(cars.Needle1 ~= nil and cars.Stage1 ~= nil, "the tower banks start on their own")
check(config:GetAttribute("Floors") == "" and config:GetAttribute("Towers") == "NEEDLE,STAGE",
	"Config: no Moonlight floor, the tower groups")
local up = prompts[#prompts - towerPrompts + 1] -- NEEDLE_L's up
up.Triggered.fire({ GetAttribute = function() return nil end })
step(L.Scan)
local lamp = rs.DalbitLifts[L.HallsName]:GetAttribute(L.hallName("NEEDLE", "NEEDLE_L", 1))
check(lamp == "Needle1" or lamp == "Needle2", "a NEEDLE hall call answered with no Moonlight: " .. tostring(lamp))
local mRows = plateRows(workspace.DalbitLifts.Landing_NEEDLE_L)
check(#mRows == 3 and mRows[1].name == "Row_NEEDLE_SKY" and mRows[2].name == "Row_NEEDLE_PARK"
	and mRows[3].name == "Row_NEEDLE_L" and mRows[2].key == "40" and mRows[2].names == "공원 PARK"
	and mRows[2].line == OTHER.ko .. " " .. OTHER.en and mRows[1].line == CORE.ko .. " " .. CORE.en
	and mRows[3].line == CORE.ko .. " " .. CORE.en,
	"a several-bank plate lists every stop of the tower, the highest first, each over its bank's names")
-- ---------------------------------------------------------------- run 3: a turned bank (brief 64 item 30.3)
-- TURN is NEEDLE's data (the same local numbers) with a frame: GUST's tower turn about a pivot off the bank (the tests'
-- own). Every part it builds stands where NEEDLE's does, turned about the pivot: worked here from cos and sin on the
-- world's axes (plan x is world X, plan y world -Z), not through LiftFrame
heartbeat = signal()
RunServiceS.Heartbeat = heartbeat
table.clear(loaded)
table.clear(warned)
table.clear(prompts)
local TURN, PIVOT = 29.072, { x = 520, y = -40 }
local function turnedBank()
	local t = needle()
	t.id = "TURN"
	t.cars = { names = { "Turn1", "Turn2" }, numbers = { "1", "2" } }
	t.home = "TURN_L"
	t.floors = { TURN_L = table.clone(t.floors.NEEDLE_L), TURN_SKY = table.clone(t.floors.NEEDLE_SKY) }
	t.floors.TURN_L.lobby = "Seoul.Turn.L"
	t.floors.TURN_SKY.lobby = "Seoul.Turn.Sky"
	t.frame = { turn = TURN, pivot = PIVOT }
	return t
end
local C, S = math.cos(math.rad(TURN)), math.sin(math.rad(TURN))
-- a world direction turned by TURN counter-clockwise seen from above, and a world point about the pivot
local function turnDir(v)
	local x, y = v.X, -v.Z
	return env.Vector3.new(C * x - S * y, v.Y, -(S * x + C * y))
end
local function turnAt(v)
	local o = env.Vector3.new(PIVOT.x, 0, -PIVOT.y)
	return o + turnDir(v - o)
end
local function close(a, b)
	return (a - b).Magnitude < 1e-6
end
check(close(Kit.yaw(TURN) * env.Vector3.new(1, 0, 0), turnDir(env.Vector3.new(1, 0, 0))),
	"Kit.yaw turns world X toward plan +y (world -Z) by a counter-clockwise plan turn")
-- TURN's lobbies: NEEDLE's leaves, each turned about the pivot
for key, src in { TURN_L = "Seoul.Needle.L", TURN_SKY = "Seoul.Needle.Sky" } do
	local node = workspace
	for _, name in string.split(src, ".") do
		node = node[name]
	end
	local parent = workspace.Seoul:FindFirstChild("Turn") or realNew("Model")
	parent.Name = "Turn"
	parent.Parent = workspace.Seoul
	local lobbyModel = realNew("Model")
	lobbyModel.Name = if key == "TURN_L" then "L" else "Sky"
	lobbyModel.Parent = parent
	for _, leaf in methods.GetChildren(node) do
		local copy = realNew("Part"); copy.Name = L.DoorName
		copy.CFrame = env.CFrame.new(turnAt(leaf.Position))
		copy:SetAttribute("Source", leaf)
		copy.Parent = lobbyModel
	end
end
L.Towers = { needle(), turnedBank() }
local Turned = req({ __module = "Lifts" })
Turned.start()
step(0.1)
built = workspace.DalbitLifts
check(rs.DalbitLifts.Cars:FindFirstChild("Turn1") ~= nil, "the turned bank starts")
-- every part of model b stands as model a's turned about the pivot, its faces turned with it
local function turnedLike(a, b, what)
	local pa, pb = {}, {}
	for _, d in methods.GetDescendants(a) do
		if methods.IsA(d, "BasePart") then table.insert(pa, d) end
	end
	for _, d in methods.GetDescendants(b) do
		if methods.IsA(d, "BasePart") then table.insert(pb, d) end
	end
	check(#pa > 0 and #pa == #pb, what .. ": as many parts as the unturned bank's (" .. #pa .. ")")
	local ok, bad = true, nil
	for k, x in pa do
		local y = pb[k]
		local same = y.Name == x.Name and close(y.Position, turnAt(x.Position))
			and close(y.CFrame.RightVector, turnDir(x.CFrame.RightVector))
			and close(y.CFrame.LookVector, turnDir(x.CFrame.LookVector))
		if not same and ok then
			ok, bad = false, x.Name
		end
	end
	check(ok, what .. ": every part turned about the pivot (first apart: " .. tostring(bad) .. ")")
end
for _, pair in { { "Landing_NEEDLE_L", "Landing_TURN_L" }, { "Landing_NEEDLE_SKY", "Landing_TURN_SKY" },
	{ "Needle1", "Turn1" }, { "Needle2", "Turn2" } } do
	turnedLike(built[pair[1]], built[pair[2]], pair[2])
end
check(built.Landing_TURN_L:FindFirstChild("CallPanel") ~= nil and built.Landing_TURN_L:FindFirstChild("Directory") ~= nil,
	"TURN's call panel and directory plate are among them")
-- each moving part's slide turned with it: the car leaves' (by their order) and the lobby leaves' (by their source)
local slidesOk, carSlides = true, 0
for _, pair in { { "Needle1", "Turn1" }, { "Needle2", "Turn2" } } do
	local xs, ys = {}, {}
	for _, d in methods.GetDescendants(built[pair[1]]) do
		if d:GetAttribute("LiftSlide") ~= nil then table.insert(xs, d) end
	end
	for _, d in methods.GetDescendants(built[pair[2]]) do
		if d:GetAttribute("LiftSlide") ~= nil then table.insert(ys, d) end
	end
	slidesOk = slidesOk and #xs == #ys
	for k, x in xs do
		carSlides += 1
		slidesOk = slidesOk and close(ys[k]:GetAttribute("LiftSlide"), turnDir(x:GetAttribute("LiftSlide")))
	end
end
check(slidesOk and carSlides > 0, "the car leaves' slides turned (" .. carSlides .. ")")
local lobbyOk, lobbyLeaves = true, 0
for _, name in { "L", "Sky" } do
	for _, leaf in methods.GetChildren(workspace.Seoul.Turn[name]) do
		local src = leaf:GetAttribute("Source")
		lobbyLeaves += 1
		lobbyOk = lobbyOk and tagged(leaf, L.LeafTag)
			and leaf:GetAttribute("LiftCar") == string.gsub(src:GetAttribute("LiftCar"), "Needle", "Turn")
			and close(leaf:GetAttribute("LiftSlide"), turnDir(src:GetAttribute("LiftSlide")))
	end
end
check(lobbyOk and lobbyLeaves == 8, "each turned lobby leaf tagged to its own car, its slide turned (" .. lobbyLeaves .. ")")
-- a hall call on the turned sky deck: its car rides up its turned shaft, by the floor's level alone
local turnPrompts = 2 -- TURN's two floors, one way each, built after NEEDLE's two
local turnSkyDown = prompts[#prompts - turnPrompts + 2]
local before = { Turn1 = built.Turn1.Cab.Position, Turn2 = built.Turn2.Cab.Position }
turnSkyDown.Triggered.fire({ GetAttribute = function() return nil end })
step(L.Scan)
local turnCar = rs.DalbitLifts[L.HallsName]:GetAttribute(L.hallName("TURN", "TURN_SKY", -1))
check(turnCar == "Turn1" or turnCar == "Turn2", "the turned sky deck's down lamp names a TURN car: " .. tostring(turnCar))
step(L.RideFar + 4 * L.SlideTime + L.ArrivalLoadMax)
check(rs.DalbitLifts.Cars[turnCar]:GetAttribute("Floor") == "TURN_SKY", "the turned car stands at the sky deck")
check(close(built[turnCar].Cab.Position, before[turnCar] + env.Vector3.new(0, 900 - 10, 0)),
	"the turned cab moved straight up by the sky deck's level")
-- a stand-in player over the turned cab's floor (its root's place alone, mid-jump: no part touches the Cab) is aboard
-- that car: the lifts read its world point back into the bank's frame (NEEDLE's car, the same local numbers unturned,
-- would not take it)
local standIn = realNew("Model"); standIn.Name = "Player"
local standRoot = realNew("Part"); standRoot.Name = "HumanoidRootPart"
local cabAt = built[turnCar].Cab.Position
standRoot.CFrame = env.CFrame.new(cabAt.X, Kit.world(0, 0, 900).Y + 1, cabAt.Z)
standRoot.Parent = standIn
local standHum = realNew("Humanoid"); standHum.Name = "Humanoid"
standHum.RootPart, standHum.Health = standRoot, 100
standHum.Parent = standIn
standIn.Parent = workspace
local standAttrs = {}
local standPlayer = { Character = standIn, Name = "Rider", Parent = PlayersS,
	GetAttribute = function(_, k) return standAttrs[k] end, SetAttribute = function(_, k, v) standAttrs[k] = v end }
PlayersS.GetPlayers = function() return { standPlayer } end
PlayersS.GetPlayerFromCharacter = function(_, m) return if m == standIn then standPlayer else nil end
step(L.Scan)
check(standAttrs[L.PlayerAttribute] == turnCar, "a player over the turned cab's floor is aboard it: "
	.. tostring(standAttrs[L.PlayerAttribute]))
PlayersS.GetPlayers = function() return {} end
PlayersS.GetPlayerFromCharacter = function() return nil end
print("towerrun: every check passed")
