-- Offline run of the park lift (brief 66 items 21.2 and 21.33; studio/lifts/ParkLift.luau) on the lifts' runtime:
-- studio/lifts/Lifts.luau's Lifts.start on build_mock_test's mock beside Moonlight's banks, as towerrun.luau runs it,
-- with a mock of gust-hall's built lift outside the Building's root (Kit.Lifts.Park.Names: plain named parts, each
-- stop's cab floor, two ParkLiftDoor leaves and a seam strip, its call and display markers, and the cab panel's marker)
-- standing on Kit.Building's turned frame, the 151 door on the cab's east wall and the park door on its north wall.
-- What each check catches: the lift read with no warning (a piece not found by its name, or a search that stops at the
-- Building); Moonlight's floors and Config as before (the park stops leaking into the house's floors or counter map);
-- the park stops published as a bank group with their figures, names and counter numbers (the stop shown by its key, or
-- not the user's PARK / 공원); the car's bank, number, floors and home; each stop's leaves and seam strip tagged to the
-- car and that stop and sliding along their own door's wall, worked here from the frame's yaw, not through the
-- runtime's helpers (one slide axis for the whole bank, which slides the park leaves across their doorway, or a leaf
-- given to the other stop); every marker hidden (a visible marker block in the hall); each fitting standing on its
-- marker facing its way (a fitting built on the wrong wall or facing into it); the Cab on 151's cab floor; a call at
-- each stop locked to the car and answered there, its Cab on that stop's cab floor (a stop the car cannot reach, or a
-- ride that misses the fixed cab); and a rider in the park's cab pressing 151 (the HUD's request) riding the moving
-- car: its Kind, ride time and glide published, the server's car left at the park mid-ride, the rider carried by their
-- client (here, by hand) kept aboard mid-ride and not carried again at the end (a server move during the glide, a void
-- net on a gliding rider, or a double carry); then the read alone, silent with no park part in the place and
-- warned with one part missing among the rest or one found twice (the bank's warnings before the hall build lands, or a
-- part it left out or doubled). Prints one line per check and errors on the first failure. The values (the cab floor,
-- the leaves, the markers) are the tests' own, laid out as docs/detail-notes/66/hall-park-lift.md's geometry. It runs
-- as its own suite, through runtime.py's driver, so each lifts' runtime build on the mock stays short.
-- Run from the repo root:
--     python3 studio/lifts/tests/parkrun.py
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
	return {
		Connect = function(_, f)
			table.insert(fns, f)
			return { Disconnect = function() end }
		end,
		fire = function(...)
			for _, f in fns do
				f(...)
			end
		end,
	}
end
local clock = 0
methods.GetServerTimeNow = function()
	return clock
end
methods.GetPartBoundsInBox = function()
	return {}
end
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
local CS = {
	AddTag = function(_, inst, tag)
		inst.__tags[tag] = true
	end,
}
local players = {}
local PlayersS = {
	GetPlayers = function()
		return table.clone(players)
	end,
	PlayerRemoving = signal(),
}
function PlayersS.GetPlayerFromCharacter(_, model)
	for _, p in players do
		if p.Character == model then
			return p
		end
	end
	return nil
end
local RunServiceS = { Heartbeat = heartbeat }
local gameProxy = {
	GetService = function(_, n)
		if n == "CollectionService" then
			return CS
		elseif n == "Players" then
			return PlayersS
		elseif n == "RunService" then
			return RunServiceS
		end
		return methods.GetService(game, n)
	end,
}
local prompts = {} -- every call prompt made, each { Triggered, Parent = the attachment it stands in }
local remotes = {} -- every RemoteEvent made: Lifts.start's LiftRequest
local realNew = env.Instance.new
local InstanceProxy = {
	new = function(cls, parent)
		if cls == "BindableEvent" then
			local s = signal()
			return {
				Event = s,
				Fire = function(_, ...)
					s.fire(...)
				end,
			}
		elseif cls == "RemoteEvent" then
			local r = { Name = "", OnServerEvent = signal() }
			table.insert(remotes, r)
			return r
		elseif cls == "ProximityPrompt" then
			local p = { Triggered = signal() }
			table.insert(prompts, p)
			return p
		end
		return realNew(cls, parent)
	end,
}
local taskProxy = setmetatable({
	wait = function()
		if coroutine.isyieldable() then
			coroutine.yield()
		end
	end,
}, { __index = env.task })
local warned = {}
local function warnOf(...)
	table.insert(warned, table.concat({ ... }, " "))
end
local loaded = {}
local folder = {
	WaitForChild = function(_, name)
		return { __module = name }
	end,
}
local function req(m)
	if type(m) == "string" then
		m = { __module = assert(string.match(m, "^%./(%w+)$"), "parkrun: an unknown require path " .. m) }
	end
	if type(m) == "table" and m.__module then
		local name = m.__module
		if loaded[name] == nil then
			local f = assert(loadstring(assert(srcs[name], "parkrun: no source for " .. name), name))
			setfenv(
				f,
				setmetatable({
					script = { Parent = folder },
					game = gameProxy,
					Instance = InstanceProxy,
					require = req,
					OverlapParams = {
						new = function()
							return {}
						end,
					},
					task = taskProxy,
					warn = warnOf,
					os = setmetatable({
						clock = function()
							return clock
						end,
					}, { __index = os }),
				}, { __index = env })
			)
			loaded[name] = f()
		end
		return loaded[name]
	end
	return requireModule(m)
end
local function check(cond, what)
	print((cond and "PASS  " or "FAIL  ") .. what)
	if not cond then
		error(what)
	end
end
local function step(seconds)
	local t1 = clock + seconds
	while clock < t1 do
		clock += 0.05
		heartbeat.fire()
	end
end
local function close(a, b)
	return (a - b).Magnitude < 1e-6
end
local function tagged(o, tag)
	return o.__tags ~= nil and o.__tags[tag] == true
end

local Kit = requireModule(kit.Kit)
local BuildingFrame = requireModule(kit.BuildingFrame)
local L = Kit.Lifts
local P = L.Park
local Vector3, CFrame = env.Vector3, env.CFrame

-- ---------------------------------------------------------------- the mock of gust-hall's built lift
-- plate terms on Kit.Building (P.Frame), turned by its yaw: a plate box's part, and a plate direction's world one
local FRAME = Kit.Frames[P.Frame]
local YAW = math.rad(FRAME.yaw)
local function worldDir(x, y)
	-- plate x, y turned by the yaw counter-clockwise seen from above; plan y is world -Z
	local c, s = math.cos(YAW), math.sin(YAW)
	return Vector3.new(c * x - s * y, 0, -(s * x + c * y))
end
local function plateBox(parent, name, x0, y0, x1, y1, z0, z1)
	local part = realNew("Part")
	part.Name = name
	part.Size = Vector3.new(x1 - x0, z1 - z0, y1 - y0)
	local p = BuildingFrame.toWorld(FRAME, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	part.CFrame = CFrame.fromMatrix(p, worldDir(1, 0), Vector3.new(0, 1, 0), -worldDir(0, 1))
	part.Parent = parent
	return part
end
-- a marker (the hall build's: collision off, visible) at plate point (x, y, z), its LookVector out along plate direction
-- (fx, fy) and its UpVector up
local function marker(parent, name, x, y, z, fx, fy)
	local out = worldDir(fx, fy)
	local up = Vector3.new(0, 1, 0)
	local part = realNew("Part")
	part.Name = name
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.fromMatrix(BuildingFrame.toWorld(FRAME, x, y, z), up:Cross(-out), up, -out)
	part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = false, true, true, 0
	part.Parent = parent
	return part
end
local MAIN_Z, COURT_Z, DOOR_H, LEAF_T = Kit.Plan.Z_MAIN, -10.8, 8.5, 0.2
local CAB = { 172.5, 248.8, 179.9, 256.2 } -- both cab floors' footprint
local SEAM_W = L.Seam.w
-- gust-hall's element: plain named parts in one Model, as its rows emit them, outside the Building's root (which holds
-- none of them): the runtime looks there first, then under Workspace
local hall = realNew("Model")
hall.Name = "HallTower"
hall.Parent = workspace
local stops = {}
-- a stop: its cab floor at level z, two leaves (leaf(k) gives leaf k's plate box; the first stops SEAM_W short of the
-- door's middle, a seam strip filling the gap) and its call and display markers
local function stop(key, z, leaf, call, display)
	local st = P.Stops[key]
	local floor = plateBox(hall, st.cabFloor, CAB[1], CAB[2], CAB[3], CAB[4], z - 0.3, z)
	local leaves = {}
	for k = 1, 2 do
		local b = leaf(k)
		leaves[k] = plateBox(hall, P.Names.Door, b[1], b[2], b[3], b[4], z, z + DOOR_H)
	end
	local seam = leaf(3)
	stops[key] = {
		floor = floor,
		leaves = leaves,
		seam = plateBox(hall, P.Names.Seam, seam[1], seam[2], seam[3], seam[4], z, z + DOOR_H),
		call = marker(hall, st.call, call[1], call[2], z + 4, call[3], call[4]),
		display = marker(hall, st.display, display[1], display[2], z + DOOR_H + 1, display[3], display[4]),
	}
end
-- 151: the door on the east wall at x 180.2, y 250 to 255; its call panel south of it, its display over it
stop(P.MAIN, MAIN_Z, function(k)
	local y0 = ({ 250, 252.5, 252.5 - SEAM_W })[k]
	local y1 = ({ 252.5 - SEAM_W, 255, 252.5 })[k]
	return { 180.2 - LEAF_T / 2, y0, 180.2 + LEAF_T / 2, y1 }
end, { 180.7, 249, 1, 0 }, { 180.7, 252.5, 1, 0 })
-- the park: the door on the north wall at y 256.7, x 173.7 to 178.7; its call panel east of it, its display over it
stop(P.COURT, COURT_Z, function(k)
	local x0 = ({ 173.7, 176.2, 176.2 - SEAM_W })[k]
	local x1 = ({ 176.2 - SEAM_W, 178.7, 176.2 })[k]
	return { x0, 256.7 - LEAF_T / 2, x1, 256.7 + LEAF_T / 2 }
end, { 179.6, 257, 0, 1 }, { 176.2, 257, 0, 1 })
-- the cab's operating panel, inside the 151 cab on its east wall north of the door: the corner by the park door
local panelMarker = marker(hall, P.Names.Panel, 179.9, 255.6, MAIN_Z + 4, -1, 0)

-- ---------------------------------------------------------------- the run, beside Moonlight's banks
local dalbit = realNew("Folder")
dalbit.Name = "Dalbit"
dalbit.Parent = workspace
root.Parent = dalbit
local Lifts = req({ __module = "Lifts" })
Lifts.start()
step(0.1)
local rs = methods.GetService(game, "ReplicatedStorage")
local cars = rs.DalbitLifts.Cars
local config = rs.DalbitLifts.Config
local built = workspace.DalbitLifts

-- the built lift found and read: no park lift warning (a missing cab floor, leaf or marker)
local parkWarned = false
for _, w in warned do
	parkWarned = parkWarned or string.find(w, "ParkLift", 1, true) ~= nil
end
check(not parkWarned, "the park lift read with no warning")
check(
	config:GetAttribute("Floors") == "150,151"
		and config:GetAttribute("Fig_151") == nil
		and cars.Lift1:GetAttribute("Floors") == "150,151",
	"Moonlight's floors and Config as before"
)
check(
	config:GetAttribute("Towers") == P.Bank and config:GetAttribute("Tower_" .. P.Bank) == P.COURT .. "," .. P.MAIN,
	"the park stops published as a bank group, the park first"
)
check(
	config:GetAttribute("Fig_" .. P.COURT) == "PARK"
		and config:GetAttribute("Ko_" .. P.COURT) == "공원"
		and config:GetAttribute("En_" .. P.COURT) == "",
	"the park stop shows PARK / 공원 (the user's 21.33)"
)
check(
	config:GetAttribute("Fig_" .. P.MAIN) == L.MAIN
		and config:GetAttribute("Ko_" .. P.MAIN) == L.Floors[L.MAIN].ko
		and config:GetAttribute("En_" .. P.MAIN) == L.Floors[L.MAIN].en,
	"the 151 stop shows 151 with Moonlight's names"
)
check(
	config:GetAttribute("N_" .. P.COURT) == L.Floors[L.MAIN].n - L.NearFloors
		and config:GetAttribute("N_" .. P.MAIN) == L.Floors[L.MAIN].n,
	"the stops' counters: a near ride"
)
local carState = cars[P.CarName]
check(
	carState ~= nil
		and carState:GetAttribute("Bank") == P.Bank
		and carState:GetAttribute("Number") == "7"
		and carState:GetAttribute("Floors") == P.COURT .. "," .. P.MAIN
		and carState:GetAttribute("Floor") == P.MAIN,
	"the car: its bank, the seventh lift's number, both stops, home at 151"
)

-- the leaves: each stop's to the car, sliding along its own wall away from its door's middle
local OPEN = 2.5 + Kit.Detail.COPLANAR_SET
for key, s in stops do
	local along = if key == P.MAIN then worldDir(0, 1) else worldDir(1, 0)
	local mid = (s.leaves[1].Position + s.leaves[2].Position) / 2
	local ok = true
	for _, leaf in { s.leaves[1], s.leaves[2], s.seam } do
		local side = if (leaf.Position - mid):Dot(along) >= 0 then 1 else -1
		ok = ok
			and tagged(leaf, L.LeafTag)
			and leaf:GetAttribute("LiftCar") == P.CarName
			and leaf:GetAttribute("LiftFloor") == key
			and close(leaf:GetAttribute("LiftSlide"), along * side * OPEN)
	end
	check(ok, key .. ": its leaves and seam strip tagged to the car and its stop, sliding along its own wall")
end

-- the markers hidden (the hall build sets only their collision); the fittings on them: each landing's call panel and
-- display facing the marker's way, centred on it along the wall
local hidden = true
for _, m in { stops[P.MAIN].call, stops[P.MAIN].display, stops[P.COURT].call, stops[P.COURT].display, panelMarker } do
	hidden = hidden and m.Transparency == 1 and m.CanQuery == false and m.CanTouch == false
end
check(hidden, "every marker hidden: Transparency 1, CanQuery and CanTouch off")
local function facesAs(part, m, what)
	check(close(part.CFrame.RightVector, m.CFrame.LookVector), what .. " faces its marker's way")
end
for key, s in stops do
	local landing = built:FindFirstChild("Landing_" .. key)
	check(landing ~= nil, key .. ": its landing built")
	local screen, panel = landing:FindFirstChild("Display"), landing:FindFirstChild("CallPanel")
	check(
		screen ~= nil
			and tagged(screen, L.DisplayTag)
			and screen:GetAttribute("LiftFloor") == key
			and screen:GetAttribute("LiftCar") == P.CarName,
		key .. ": its display shows the car at its stop"
	)
	facesAs(screen, s.display, key .. "'s display")
	facesAs(panel, s.call, key .. "'s call panel")
	local d = panel.Position - s.call.Position
	check(
		math.abs(d:Dot(s.call.CFrame.RightVector)) < 1e-6,
		key .. "'s call panel centred on its marker along the wall"
	)
end
local carPanel = built[P.CarName].CarPanel:FindFirstChild("CarPanel")
check(
	carPanel ~= nil and close(carPanel.CFrame.RightVector, panelMarker.CFrame.LookVector),
	"the cab's operating panel faces into the cab from its marker"
)
local marks = {}
for _, d in methods.GetDescendants(built[P.CarName]) do
	if d.ClassName == "TextLabel" and d.Text ~= "" then
		marks[d.Text] = true
	end
end
check(marks.PARK and marks["151"] and not marks[P.COURT], "the cab panel marks PARK and 151, never a key")

-- a call at the park brings the car down to the park's cab
local function promptAt(key, way)
	for _, p in prompts do
		local a = p.Parent
		if a ~= nil and a.Name == "Prompt_" .. L.Ways[way] and a.Parent:GetAttribute("LiftFloor") == key then
			return p
		end
	end
	error("parkrun: no " .. key .. " prompt")
end
local nobody = {
	GetAttribute = function()
		return nil
	end,
}
local cab = built[P.CarName].Cab
local cab0 = cab.Position
-- the moving car is one assembly: only its Cab anchored, every other part welded to it, its leaves (LiftShut) anchored
-- apart and unwelded (a car whose parts move one by one, or a leaf the weld drags off its slide)
local function weldedToCab(part)
	for _, c in methods.GetChildren(part) do
		if c.ClassName == "WeldConstraint" and c.Part0 == cab and c.Part1 == part then
			return true
		end
	end
	return false
end
local loose, leafWelds, leafCount, welded = {}, 0, 0, 0
for _, d in methods.GetDescendants(built[P.CarName]) do
	if methods.IsA(d, "BasePart") and d ~= cab then
		if d:GetAttribute("LiftShut") ~= nil then
			leafCount += 1
			if not d.Anchored or weldedToCab(d) then
				leafWelds += 1
			end
		elseif d.Anchored or not weldedToCab(d) then
			table.insert(loose, d.Name)
		else
			welded += 1
		end
	end
end
check(
	cab.Anchored and welded > 0 and #loose == 0,
	"the car is one assembly on its anchored Cab (" .. welded .. " welded; loose: " .. table.concat(loose, ", ") .. ")"
)
check(leafCount > 0 and leafWelds == 0, "its " .. leafCount .. " leaves stay anchored and unwelded")
local DROP = Vector3.new(0, MAIN_Z - COURT_Z, 0)
check(
	close(cab0 - Vector3.new(0, cab.Size.Y / 2, 0), stops[P.MAIN].floor.Position + Vector3.new(0, 0.15, 0)),
	"the Cab stands on 151's cab floor"
)
-- the doors open at a stop within the ride, the doors' times and the arrival's longest wait (from a call or a request)
local function openAt(key)
	return carState:GetAttribute("Floor") == key and carState:GetAttribute("DoorState") == "Open"
end
local function until_(done, seconds)
	local t1 = clock + seconds
	while clock < t1 and not done() do
		step(0.05)
	end
	return done()
end
local WAIT = L.Dwell + 2 * L.SlideTime + P.Ride + L.ArrivalLoadMax
-- a call at stop key way way, locked to the car and answered by it there, its Cab on that stop's cab floor
local function callAt(key, way, cabAt, what)
	promptAt(key, way).Triggered.fire(nobody)
	step(L.Scan)
	check(
		rs.DalbitLifts[L.HallsName]:GetAttribute(L.hallName(P.Bank, key, way)) == P.CarName,
		what .. ": the call is locked to the car"
	)
	check(
		until_(function()
			return openAt(key)
		end, WAIT),
		what .. ": the car stands open there"
	)
	check(close(cab.Position, cabAt), what .. ": its Cab stands on that stop's cab floor")
end
callAt(P.COURT, 1, cab0 - DROP, "a call at the park")
callAt(P.MAIN, -1, cab0, "a call at 151")
callAt(P.COURT, 1, cab0 - DROP, "a call at the park again")

-- a rider in the park's cab presses 151 (the HUD's request): the car carries them up to 151's cab
local rider = realNew("Model")
rider.Name = "Rider"
local riderRoot = realNew("Part")
riderRoot.Name = "HumanoidRootPart"
riderRoot.Size = Vector3.new(2, 2, 1)
riderRoot.CFrame = CFrame.new(cab.Position.X, cab.Position.Y - cab.Size.Y / 2 + 3, cab.Position.Z)
riderRoot.Parent = rider
local hum = realNew("Humanoid")
hum.Name = "Humanoid"
hum.RootPart, hum.Health = riderRoot, 100
hum.Parent = rider
rider.PrimaryPart = riderRoot
rider.Parent = workspace
local attrs = {}
local player = {
	Character = rider,
	Name = "Rider",
	Parent = PlayersS,
	GetAttribute = function(_, k)
		return attrs[k]
	end,
	SetAttribute = function(_, k, v)
		attrs[k] = v
	end,
}
table.insert(players, player)
step(L.Scan)
check(attrs[L.PlayerAttribute] == P.CarName, "the rider in the park's cab is aboard the car")
local from = riderRoot.Position
check(#remotes == 1, "one request remote")
remotes[1].OnServerEvent.fire(player, P.CarName, "Floor", P.MAIN)
-- mid-ride, the car glides on its clients alone: the server's car stays at the park with its glide published, and the
-- rider, whom their client carries up with the glide, stays aboard (no void net) and is not carried again at the end
check(
	until_(function()
		return carState:GetAttribute("Riding") == true
	end, WAIT),
	"the car rides"
)
check(carState:GetAttribute("Kind") == L.Kind.Moving, "the car state's Kind is Moving")
check(carState:GetAttribute("GlideSoft") == P.Soft, "the car state's GlideSoft is the park's")
check(carState:GetAttribute("RideDuration") == P.Ride, "the ride takes the park's ride time")
local glideFrom, glideTo = carState:GetAttribute("GlideFrom"), carState:GetAttribute("GlideTo")
check(glideFrom ~= nil and glideTo ~= nil, "the glide's ends published")
check(close(glideTo.Position, glideFrom.Position + DROP), "the glide ends one stop up")
step(P.Ride / 2)
check(close(cab.Position, cab0 - DROP), "the server's car stays at the park mid-ride")
riderRoot.CFrame += DROP / 2
step(L.Scan)
check(attrs[L.PlayerAttribute] == P.CarName, "the rider is aboard mid-ride, carried by their client")
riderRoot.CFrame += DROP / 2
check(
	until_(function()
		return carState:GetAttribute("Floor") == P.MAIN and carState:GetAttribute("Riding") ~= true
	end, WAIT),
	"the car rode to 151"
)
check(close(cab.Position, cab0), "its Cab is back on 151's cab floor")
check(close(riderRoot.Position, from + DROP), "the rider rode with it, from the park's cab to 151's, carried once")
check(carState:GetAttribute("GlideFrom") == nil and carState:GetAttribute("GlideTo") == nil, "the glide cleared")
check(attrs[L.PlayerAttribute] == P.CarName, "the rider is still aboard at 151")
-- the read alone, after the run: silent with no park part in the place (before the hall build lands); warned with
-- one missing among the rest, or one name found twice (a part the hall build left out or doubled)
local ParkLift = req({ __module = "ParkLift" })
local function parkWarnings()
	local n = 0
	for _, w in warned do
		if string.find(w, "ParkLift", 1, true) ~= nil then
			n += 1
		end
	end
	return n
end
hall.Parent = nil
local before = parkWarnings()
check(ParkLift.read() == nil and parkWarnings() == before, "no park part in the place: off, with no warning")
hall.Parent = workspace
panelMarker.Parent = nil
check(ParkLift.read() == nil and parkWarnings() == before + 1, "the panel's marker missing among the rest: off, warned")
panelMarker.Parent = hall
local twin = marker(hall, P.Names.Panel, 179.9, 255.6, MAIN_Z + 4, -1, 0)
check(ParkLift.read() == nil and parkWarnings() == before + 2, "the panel's marker found twice: off, warned")
twin.Parent = nil
check(ParkLift.read() ~= nil and parkWarnings() == before + 2, "the whole lift again: read, with no warning")
print("parkrun: every check passed")
