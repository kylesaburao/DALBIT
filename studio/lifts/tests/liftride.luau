--!strict
-- python3 studio/gates/luau_bundle.py studio/lifts/tests/liftride.luau studio/build/Plan.luau kit studio/build/BuildingFrame.luau studio/build/FloorLanding.luau studio/lifts/LiftBodies.luau studio/lifts/LiftCars.luau studio/lifts/LiftLoop.luau studio/lifts/client/LiftWorld.luau studio/lifts/client/LiftRide.luau studio/lifts/LiftParts.luau studio/lifts/client/LiftDoors.luau
-- Drive the server's actual landing transform and the local render callback separately. Check the view in the
-- physical Cab frame, including when the rider, car and state attributes arrive on different frames.
local planSrc, kitSrc, plateSrc, landingSrc, bodiesSrc, carsSrc, loopSrc, worldSrc, rideSrc, partsSrc, doorsSrc = ...
local F = require("./LiftFixture").new(planSrc, kitSrc)
local K = F.KIT
local L = K.Lifts
local Names = require("../client/LiftNames")
local A, B = Names.Attr, Names.Bind
local Geometry = require("../LiftGeometry")
local Mock = require("../../context/tests/seoul_mock")
local Plate = Mock.load(plateSrc, "BuildingFrame", {})
local Landing = Mock.load(landingSrc, "FloorLanding", { BuildingFrame = Plate })
local CF = Mock.load("return CFrame", "CFrame", {})
local Vec = Mock.load("return Vector3", "Vector3", {})
CF.identity = CF.new()
-- Two operators the mock does not implement: a world translation and a vector dot product.
local cfMeta = getmetatable(CF.identity)
cfMeta.__add = function(frame: any, delta: any)
	return CF.new(delta) * frame
end
local vecMeta = getmetatable(Vec.new())
local indexVector = vecMeta.__index
vecMeta.__index = function(v: any, key: string)
	if key == "Dot" then
		return function(a: any, b: any)
			return a.X * b.X + a.Y * b.Y + a.Z * b.Z
		end
	end
	return indexVector(v, key)
end
local mock = Mock.load("return {Font = Font, Enum = Enum, typeof = typeof}", "types", {})

-- Stand-ins for services, signals and the camera clock. Each binding holds one live function.
local callbacks: { [string]: () -> () } = {}
local priority = 100 -- the fixture camera's step
local run = {
	BindToRenderStep = function(_: any, name: string, order: number, callback: () -> ())
		assert(callbacks[name] == nil, "duplicate binding " .. name)
		assert(if name == B.Shake then order > priority else order < priority, "camera step order")
		callbacks[name] = callback
	end,
	UnbindFromRenderStep = function(_: any, name: string)
		assert(callbacks[name] ~= nil, "unbound " .. name)
		callbacks[name] = nil
	end,
}
local function signal(): any
	return {
		Connect = function(self: any, fn: () -> ())
			self.fire = fn
			return {
				Disconnect = function()
					self.fire = nil
				end,
			}
		end,
	}
end
local function body(name: string)
	local model, part = Mock.new(Names.Class.Model), Mock.new("Part")
	model.Name, model.PrimaryPart = name, part
	model.GetPivot = function()
		return part.CFrame
	end
	model.PivotTo = function(_: any, cf: CFrame)
		part.CFrame = cf
	end
	return model, part
end
local character, root = body("Rider")
local humanoid = { Health = 1, RootPart = root, Died = signal() }
character.WaitForChild = function()
	return humanoid
end
character.FindFirstChildOfClass = character.WaitForChild
local player = { Character = character, CharacterAdded = signal(), CharacterRemoving = signal() }
local function get(t: any, key: string)
	return assert(t[key], key)
end
local services = {
	CollectionService = Mock.CollectionService,
	TextService = {},
	RunService = run,
	Players = {
		GetPlayerFromCharacter = function(_: any, model: any)
			return if model == character then player else nil
		end,
	},
	ReplicatedStorage = {
		DalbitLifts = { LiftNames = Names.Module.Names, LiftGui = Names.Module.Gui },
		DalbitShared = { SayOnce = Names.Module.SayOnce },
	},
	ServerStorage = {
		WaitForChild = get,
		DalbitBuild = {
			WaitForChild = get,
			Kit = Names.Module.Kit,
			FloorLanding = Names.Module.FloorLanding,
			BuildingFrame = Names.Module.BuildingFrame,
		},
	},
}
local camera = Mock.new("Camera")
camera.CameraSubject = humanoid
Mock.workspace.CurrentCamera = camera
Mock.workspace.GetServerTimeNow = function()
	return L.Rumble.JoltTime / (4 * L.Rumble.JoltCycles)
end
local folder = Mock.new("Folder")
folder.Name, folder.Parent = L.Folder, Mock.workspace
local scriptable = {}
local modules: { [string]: any } = {
	LiftNames = Names,
	Kit = K,
	BuildingFrame = Plate,
	FloorLanding = Landing,
	LiftGeometry = Geometry,
	LiftRules = require("../LiftRules"),
	LiftHolds = require("../LiftHolds"),
	LiftFrame = require("../LiftFrame"),
	LiftRead = require("../client/LiftRead"),
	Interior = require("../../sky/client/Interior"),
	Rumble = require("../client/Rumble"),
	SayOnce = {
		new = function()
			return error
		end,
	},
	Dispatch = { loading = function() end },
	LiftBanks = {},
	LiftBuild = {},
	LiftGui = require("../client/LiftGui"),
	LiftWake = {},
	LiftTypes = {},
	LiftState = {
		aboardIn = function()
			return { [character] = root }
		end,
		stateOf = function(car: any)
			return car.dispatch
		end,
	},
}
local function loadModule(source: string, name: string)
	local chunk = assert(loadstring(source, name))
	setfenv(chunk, {
		math = math,
		string = string,
		typeof = mock.typeof,
		Font = mock.Font,
		pcall = pcall,
		table = table,
		next = next,
		tostring = tostring,
		game = {
			GetService = function(_: any, key: string)
				return get(services, key)
			end,
		},
		workspace = Mock.workspace,
		CFrame = CF,
		Vector3 = Vec,
		Enum = {
			FontWeight = mock.Enum.FontWeight,
			TextXAlignment = mock.Enum.TextXAlignment,
			CameraType = { Scriptable = scriptable },
			RenderPriority = { Camera = { Value = priority } },
			RaycastFilterType = {},
		},
		OverlapParams = {
			new = function()
				return {}
			end,
		},
		task = {
			spawn = function(f: (...any) -> (), ...: any)
				f(...)
			end,
		},
		warn = error,
		require = function(path: string)
			return get(modules, assert(string.match(path, "[^/]+$")))
		end,
	})
	modules[name] = chunk()
	return modules[name]
end
local Parts = loadModule(partsSrc, "LiftParts")
loadModule(bodiesSrc, "LiftBodies")
local Cars = loadModule(carsSrc, "LiftCars")
local Loop = loadModule(loopSrc, "LiftLoop")
loadModule(worldSrc, "LiftWorld")
local Ride = loadModule(rideSrc, "LiftRide")
local Doors = loadModule(doorsSrc, "LiftDoors")

local current: any = nil
local function aboard()
	return current
end
local world = {
	player = player,
	own = function() end,
	attr = function(s: any, key: string)
		return s:GetAttribute(key)
	end,
	cfg = function(name: string)
		return L[name] or L.Rumble[name]
	end,
	aboard = aboard,
	riding = function(): (any, typeof(humanoid)?)
		if current ~= nil and current:GetAttribute(A.Riding) and humanoid.Health > 0 then
			return current, humanoid
		end
		return nil, nil
	end,
}
local client = Ride.new(world)
local function same(actual: any, expected: any, label: string)
	F.near((actual.Position - expected.Position).Magnitude, 0, label .. " position")
	F.near((actual.LookVector - expected.LookVector).Magnitude, 0, label .. " facing")
	F.near((actual.UpVector - expected.UpVector).Magnitude, 0, label .. " roll")
end

local runtime = {
	carried = {},
	now = function()
		return 0
	end,
}
local doors = Geometry.doors(K.Plan)
local function board(index: number, start: string, finish: string)
	local door = doors[index]
	local shaft = Geometry.shaft(K.Plan, door, L)
	local box = shaft.inner
	local x, y = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
	local name = L.CarName .. index
	local model, cab = body(name)
	model.Parent = folder
	cab.Size = Vec.new(box[3] - box[1], L.CarH, box[4] - box[2])
	local landings = { [start] = Landing.of(K, start), [finish] = Landing.of(K, finish) }
	local function at(key: string)
		local l = landings[key]
		return CF.new(Plate.plateToWorld(l.frame, x, y, l.z + L.CarH / 2)) * CF.Angles(0, math.rad(l.frame.yaw), 0)
	end
	local from, to = at(start), at(finish)
	local rider = CF.new(0.4, -1, 0.3) * CF.Angles(0, 0.7, 0)
	cab.CFrame, root.CFrame = from, from * rider
	local state = Mock.new("Configuration")
	local duration = Geometry.ride(L, start, finish)
	state.Name = name
	state:SetAttribute(A.Kind, L.Kind.Teleport)
	local car: any = {
		at = start,
		name = name,
		model = model,
		cab = cab,
		loads = 0,
		landing = {},
		fixtures = {},
		bank = { landings = landings, kind = L.Kind.Teleport },
		state = state,
		dispatch = { riding = true, calls = {}, from = start, to = finish, t0 = 0, duration = duration },
		shown = { [A.Calls] = "" },
	}
	local requested
	player.RequestStreamAroundAsync = function(_: any, position: Vector3)
		requested = position
	end
	Cars.loadRide(runtime, car, finish, duration, { [character] = root })
	F.near((requested - to.Position).Magnitude, 0, "stream destination")
	car.arrival = nil -- loading can finish long before the move
	Loop.publish(runtime, car)
	current = state
	return car, rider, from, to, shaft
end

local function rendererFor(state: any, leaves: any)
	return Doors.new({
		leaves = leaves,
		cfg = world.cfg,
		attr = world.attr,
		wake = {
			awake = function()
				return true
			end,
		},
		carOf = function()
			return state
		end,
		standsAt = function(s: any, floor: string)
			return not s:GetAttribute(A.Riding) and s:GetAttribute(A.Floor) == floor
		end,
		listed = function(list: string, floor: string)
			return modules.LiftRead.listed(list, floor, Names.Separator)
		end,
		doorFrac = function(s: any, t: number)
			return modules.LiftRead.doorFrac(s:GetAttribute(A.DoorState), 0, 0, L.SlideTime, t, Names.Door)
		end,
	})
end

-- Tag the car's two leaves and the seam that travels with the first one. Keep the arrival's slide attributes in a
-- separate delivery so an early opening must still follow the door rail at the destination.
local function opening(car: any, index: number, shaft: any, to: any): () -> ()
	local state, cab = car.state, car.cab
	local x, y = (shaft.inner[1] + shaft.inner[3]) / 2, (shaft.inner[2] + shaft.inner[4]) / 2
	local dx, dy = (shaft.front + shaft.frontIn) / 2 - x, (K.Plan.LIFT_DOOR_H - L.CarH) / 2
	local mid = cab.CFrame * Vec.new(dx, dy, y - doors[index].mid)
	local leaves, parts = {}, {}
	local function tag(a: number, b: number, width: number, direction: number, name: string)
		local leaf = Mock.new("Part")
		local localShut = CF.new(dx, dy, y - (a + b) / 2)
		leaf.Name, leaf.CFrame, leaf.Parent = name, cab.CFrame * localShut, car.model
		Parts.tagLeaf(leaf, car.name, cab, Parts.slide(leaf, mid, cab.CFrame.LookVector, width))
		assert(leaf:HasTag(L.LeafTag), "missing leaf tag")
		leaves[leaf] = leaf.CFrame
		table.insert(parts, {
			leaf = leaf,
			initial = leaf:GetAttribute(A.LiftSlide),
			shut = localShut,
			travel = Vec.new(0, 0, direction * (width + K.Detail.COPLANAR_SET)),
		})
	end
	for k, span in shaft.leaves do
		local a, b = span[1], span[2]
		if k == 1 then
			tag(a, b - L.Seam.w, b - a, 1, Names.Part.CarDoor)
			tag(b - L.Seam.w, b, b - a, 1, L.Seam.name)
		else
			tag(a, b, b - a, -1, Names.Part.CarDoor)
		end
	end
	local renderer = rendererFor(state, leaves)
	return function()
		state:SetAttribute(A.DoorState, Names.Door.Opening)
		for _, p in parts do
			p.delivered = p.leaf:GetAttribute(A.LiftSlide)
			p.leaf:SetAttribute(A.LiftSlide, p.initial)
		end
		local function verify(f: number, label: string)
			F.eq(renderer.step(f * L.SlideTime), 0, "all leaves resolved")
			for _, p in parts do
				same(p.leaf.CFrame, to * (p.shut + p.travel * f), p.leaf.Name .. label)
			end
		end
		verify(0, " closed")
		verify(0.5, " before slide delivery")
		for _, p in parts do
			p.leaf:SetAttribute(A.LiftSlide, p.delivered)
		end
		verify(0.5, " after slide delivery")
		verify(1, " open")
	end
end

local function trip(index: number, start: string, finish: string, first: string, pan: boolean, still: boolean)
	local car, rider, from, to, shaft = board(index, start, finish)
	local state, cab, door = car.state, car.cab, doors[index]
	local checkOpening = opening(car, index, shaft, to)
	local x, y = (shaft.inner[1] + shaft.inner[3]) / 2, (shaft.inner[2] + shaft.inner[4]) / 2
	same(state:GetAttribute(A.RideCab), to, "published Cab")
	-- Aim at the door seam, then optionally turn toward the button panel and zoom.
	local function look(point: any, zoom: number)
		local delta = point - rider.Position
		local yaw = math.atan2(-delta.X, -delta.Z)
		local pitch = math.asin(delta.Y / delta.Magnitude)
		local focus = CF.new(rider.Position)
		local view = focus * CF.Angles(0, yaw, 0) * CF.Angles(pitch, 0, 0) * CF.new(0, 0, zoom)
		camera.CFrame, camera.Focus = from * view, from * focus
		return view, focus
	end
	local view, focus = look(Vec.new((shaft.front + shaft.frontIn) / 2 - x, 0, y - door.mid + L.Seam.w / 2), 0)
	client.step(still)
	assert(callbacks[B.Carry] and not callbacks[B.Shake], "residence ride must keep the view still")
	callbacks[B.Carry]()
	same(camera.CFrame, from * view, "departure")
	if pan then
		view, focus = look(Vec.new(shaft.frontIn - x, L.CarPanel.z - L.CarH / 2, y - (door.a1 + shaft.yIn1) / 2), 1)
	end
	client.step(not still)
	callbacks[B.Carry]()
	same(camera.CFrame, from * view, "chosen view in travel")
	Cars.moveTo(runtime, car, finish)
	same(cab.CFrame, to, "landed Cab")
	same(root.CFrame, to * rider, "server rider")
	car.dispatch.riding, car.dispatch.floor = false, finish
	Loop.publish(runtime, car)
	assert(state:GetAttribute(A.RideCab) == nil, "stale Cab")
	-- Deliver attributes first and re-create both possible cross-frame orders locally.
	cab.CFrame, root.CFrame = from, from * rider
	client.step(still)
	callbacks[B.Carry]()
	same(camera.CFrame, from * view, "state changed before move")
	if first ~= "rider" then
		cab.CFrame = to
	end
	if first ~= "car" then
		root.CFrame = to * rider
	end
	callbacks[B.Carry]()
	assert(next(callbacks) == nil, "handoff ran more than once")
	same(cab.CFrame, to, "local Cab")
	same(root.CFrame, to * rider, "local rider")
	same(camera.CFrame, to * view, "view after transfer")
	same(camera.Focus, to * focus, "focus after transfer")
	camera.CFrame *= CF.Angles(0, 0.2, 0)
	local chosen = camera.CFrame
	checkOpening()
	client.step(still)
	current = nil
	client.step(still)
	same(camera.CFrame, chosen, "view on exit")
	assert(next(callbacks) == nil, "binding survived exit")
	car.model:Destroy()
end

for index in doors do
	F.test("house car " .. index .. ": seam, panel, staggered delivery, door opening and return", function()
		trip(index, L.MAIN, L.Residence, "both", false, false)
		trip(index, L.MAIN, L.Residence, "car", true, true)
		trip(index, L.MAIN, L.Residence, "rider", false, false)
		trip(index, L.Residence, L.MAIN, "rider", true, false)
	end)
end
F.test("landing leaves keep world travel and a service gate rises only at its own floor", function()
	local car, _, from = board(1, L.MAIN, L.LOWER)
	local state = car.state
	local landing, gate = Mock.new("Part"), Mock.new("Part")
	local slide = from.LookVector * ((doors[1].a1 - doors[1].a0) / 2 + K.Detail.COPLANAR_SET)
	landing.CFrame = from
	landing:SetAttribute(A.LiftFloor, L.MAIN)
	landing:SetAttribute(A.LiftSlide, slide)
	local rise = Vec.new(0, L.Service.DoorH + K.Detail.COPLANAR_SET, 0)
	gate.CFrame, gate.Parent = from, car.model
	Parts.tagLeaf(gate, car.name, car.cab, rise, L.MAIN)
	local renderer = rendererFor(state, { [landing] = from, [gate] = from })
	state:SetAttribute(A.Riding, false)
	state:SetAttribute(A.Floor, L.MAIN)
	state:SetAttribute(A.DoorState, Names.Door.Open)
	F.eq(renderer.step(0), 0, "doors resolved")
	same(landing.CFrame, from + slide, "landing")
	same(gate.CFrame, from + rise, "gate")
	state:SetAttribute(A.Floor, L.LOWER)
	F.eq(renderer.step(0), 0, "doors resolved on other floor")
	same(landing.CFrame, from, "other landing")
	same(gate.CFrame, from, "other gate")
	car.model:Destroy()
end)
F.test("an interrupted transfer releases on exit, death or character removal", function()
	local car = board(1, L.MAIN, L.Residence)
	local old = camera.CFrame
	client.step(false)
	current = nil
	callbacks[B.Carry]()
	assert(next(callbacks) == nil, "exit retained carry")
	current = car.state
	client.step(false)
	humanoid.Died.fire()
	assert(next(callbacks) == nil, "death retained carry")
	client.step(false)
	player.CharacterRemoving.fire()
	assert(next(callbacks) == nil and humanoid.Died.fire == nil, "character retained carry")
	same(camera.CFrame, old, "cancelled view")
	car.model:Destroy()
end)
F.test("a scriptable camera keeps its own view", function()
	local car = board(1, L.MAIN, L.Residence)
	local old, focus = camera.CFrame, camera.Focus
	camera.CameraType = scriptable
	client.step(false)
	Cars.moveTo(runtime, car, L.Residence)
	callbacks[B.Carry]()
	client.step(false)
	assert(next(callbacks) == nil, "late Riding flag repeated the move")
	same(camera.CFrame, old, "photo view")
	same(camera.Focus, focus, "photo focus")
	camera.CameraType = nil
	car.model:Destroy()
end)
F.test("independent departure flags never shake a residence ride", function()
	for _, delayed in { A.RideCab, A.Riding } do
		local car = board(1, L.MAIN, L.Residence)
		local state = car.state
		local value = state:GetAttribute(delayed)
		local original, focus = camera.CFrame, camera.Focus
		state:SetAttribute(delayed, nil)
		client.step(false)
		if callbacks[B.Shake] ~= nil then
			callbacks[B.Shake]()
		end
		same(camera.CFrame, original, "waiting for " .. delayed)
		assert(next(callbacks) == nil, "armed before " .. delayed)
		state:SetAttribute(delayed, value)
		client.step(false)
		assert(callbacks[B.Carry] and not callbacks[B.Shake], "confirmed residence ride")
		callbacks[B.Carry]()
		same(camera.CFrame, original, "departure after " .. delayed)
		same(camera.Focus, focus, "focus after " .. delayed)
		current = nil
		client.step(false)
		car.model:Destroy()
	end
end)
F.test("a different route still rumbles only for stationary cars with motion enabled", function()
	local car = board(1, L.MAIN, L.STREET)
	local original = camera.CFrame
	F.eq(car.state:GetAttribute(A.RideCab), false, "ordinary ride confirmed")
	client.step(false)
	assert(callbacks[B.Shake] ~= nil and callbacks[B.Undo] ~= nil and callbacks[B.Carry] == nil, "ride rumble")
	callbacks[B.Shake]()
	assert((camera.CFrame.Position - original.Position).Magnitude > 0, "ordinary jolt")
	client.step(true)
	same(camera.CFrame, original, "rumble removed")
	assert(next(callbacks) == nil, "reduce motion")
	car.bank.kind = L.Kind.Moving
	car.state:SetAttribute(A.Kind, L.Kind.Moving)
	Loop.publish(runtime, car)
	F.eq(car.state:GetAttribute(A.RideCab), nil, "moving lift has no stationary effect")
	client.step(false)
	assert(next(callbacks) == nil, "moving lift")
	car.model:Destroy()
end)
client.destroy()
assert(next(callbacks) == nil and humanoid.Died.fire == nil, "ride teardown")
F.finish()
