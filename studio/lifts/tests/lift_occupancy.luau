--!strict
-- Occupancy identities and operation counts through a due LiftLoop scan (MOTION-01 / VP-19).
-- python3 studio/gates/luau_bundle.py studio/lifts/tests/lift_occupancy.luau kit studio/npc/tests/kit.luau studio/lifts/LiftBodies.luau studio/lifts/LiftState.luau studio/lifts/LiftLoop.luau
local kitSrc, hostSrc, bodiesSrc, stateSrc, loopSrc = ...
local KitLoad = require("../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, hostSrc, require("../../build/Plan"))
local L = Kit.Lifts
local N = require("../client/LiftNames")
local Frame = require("../LiftFrame")
local Plate = require("../../build/BuildingFrame")
local Landing = require("../../build/FloorLanding")
local Dispatch = require("../Dispatch")

-- Only count the heartbeat's work. Each box has a distinct identity and a replaceable result.
local roster: { any } = {}
local cabs, ways, lists, projections = 0, 0, 0, 0
local players = {
	GetPlayers = function()
		lists += 1
		return table.clone(roster)
	end,
	GetPlayerFromCharacter = function(_: any, model: any)
		for _, player in roster do
			if player.Character == model then
				return player
			end
		end
		return nil
	end,
}
local filter = {}
local world = {
	GetPartBoundsInBox = function(_: any, box: any, size: any, params: any)
		assert(size == box.size and params == filter and not params.RespectCanCollide, "overlap parameters")
		if box.door then
			ways += 1
		else
			cabs += 1
		end
		return box.parts
	end,
}
local dispatch = {
	state = function(d: any)
		return { doors = Dispatch.Door.Closed, riding = d.riding }
	end,
	occupied = function(d: any, _: string, value: boolean)
		d.occupied = value
	end,
	aboard = function(d: any, _: string, value: boolean)
		d.players = value
	end,
}

-- Offline services resolve the actual named dependencies used during initialization and scan.
local modules: { [string]: any } = {
	Kit = Kit,
	LiftNames = N,
	FloorLanding = Landing,
	LiftGeometry = require("../LiftGeometry"),
	LiftFrame = Frame,
	LiftHolds = require("../LiftHolds"),
	LiftParts = {},
	LiftBanks = {},
	LiftBuild = {},
	LiftTypes = {},
	LiftRules = {},
	Limiter = {},
	Dispatch = dispatch,
	SayOnce = {
		new = function()
			return error
		end,
	},
	BuildingFrame = {
		toPlate = function(frame: Plate.Frame, point: Vector3)
			projections += 1
			return Plate.toPlate(frame, point)
		end,
	},
}
local function child(parent: any, name: string)
	return assert(parent[name], name)
end
local services = {
	Players = players,
	RunService = {},
	ServerStorage = {
		WaitForChild = child,
		DalbitBuild = {
			WaitForChild = child,
			Kit = N.Module.Kit,
			BuildingFrame = N.Module.BuildingFrame,
			FloorLanding = N.Module.FloorLanding,
		},
	},
	ReplicatedStorage = {
		WaitForChild = child,
		DalbitLifts = { LiftNames = "LiftNames" },
		DalbitShared = { WaitForChild = child, SayOnce = N.Module.SayOnce, Limiter = N.Module.Limiter },
	},
}
local function loadModule(source: string): any
	local chunk = assert(loadstring(source))
	setfenv(chunk, {
		game = {
			GetService = function(_: any, name: string)
				return child(services, name)
			end,
		},
		workspace = world,
		OverlapParams = {
			new = function()
				return filter
			end,
		},
		Enum = { RaycastFilterType = { Exclude = {} } },
		require = function(path: string)
			return child(modules, assert(string.match(path, "[^/]+$")))
		end,
		table = table,
		math = math,
		next = next,
		os = os,
		warn = error,
	})
	return chunk()
end
local Bodies = loadModule(bodiesSrc)
modules.LiftBodies = Bodies
local State = loadModule(stateSrc)
modules.LiftState = State
modules.LiftCars = {
	inDoorway = function(car: any)
		return Bodies.rootsIn(car.way, car.way.size)
	end,
	rescue = function(_: any, player: any)
		player.rescued = true
	end,
}
local Loop = loadModule(loopSrc)

-- Synthetic turned bank. Build world points on its actual floor frame.
local floor = L.LOWER
local landing = Landing.of(Kit, floor)
local turn = Frame.new(90, { x = 0, y = 0 })
local function position(height: number, outside: boolean?)
	local x, y, z = Plate.plateToWorld(landing.frame, if outside then 20 else 0, 10, landing.z + height)
	return { X = x, Y = y, Z = z }
end
local function makeCar(index: number): any
	local box = { size = {}, parts = {} }
	return {
		name = tostring(index),
		at = floor,
		bank = { levels = { [floor] = landing.z }, frame = turn, kind = L.Kind.Teleport, d = {} },
		shaft = { inner = { 9, -1, 11, 1 } },
		cab = { CFrame = box, Size = box.size },
		way = { size = {}, door = true, parts = {} },
		doorSince = {},
	}
end
local function node(parent: any): any
	return {
		Parent = parent,
		FindFirstChildOfClass = function(self: any, class: string)
			assert(class == N.Class.Humanoid, "humanoid lookup")
			return self.humanoid
		end,
		FindFirstAncestorWhichIsA = function(self: any, class: string)
			assert(class == N.Class.Model, "ancestor lookup")
			return self.Parent
		end,
	}
end
local function body(height: number, outside: boolean?): any
	local model = node(world)
	local root = node(model)
	root.Position = position(height, outside)
	model.humanoid = { RootPart = root, Health = 1 }
	return model
end
local function addPlayer(model: any): any
	local player = {
		Character = model,
		GetAttribute = function(self: any, key: string)
			assert(key == L.PlayerAttribute, "car attribute read")
			return self.car
		end,
		SetAttribute = function(self: any, key: string, value: string?)
			assert(key == L.PlayerAttribute, "car attribute write")
			self.car = value
		end,
	}
	table.insert(roster, player)
	return player
end
local function same(actual: any, expected: { [any]: any })
	for model, root in expected do
		assert(actual[model] == root, "missing or replaced root")
	end
	for model, root in actual do
		assert(expected[model] == root, "unexpected root")
	end
end

local runtime: any = { nextScan = 0, tickets = {}, banks = {}, cars = {} }
runtime.now = function()
	return runtime.clock
end
local failures: { string } = {}
local function scan(label: string, cars: { any }, expectedCabs: number, expectedProjections: number)
	runtime.cars = {}
	for _, car in cars do
		runtime.cars[car.name] = car
		car.bank.d.occupied, car.bank.d.players, car.npcs = nil, nil, nil
	end
	for _, player in roster do
		player.rescued = false
	end
	runtime.clock = runtime.nextScan
	cabs, ways, lists, projections = 0, 0, 0, 0
	Loop.heartbeat(runtime)
	print(label, "cab", cabs, "door", ways, "roster", lists, "projection", projections)
	if cabs ~= expectedCabs or ways ~= #cars or lists ~= 1 or projections ~= expectedProjections then
		table.insert(failures, label)
	end
	for _, player in roster do
		assert(player.rescued == (player.car == nil), "rescue eligibility")
	end
end
local function occupancy(car: any, hasPlayers: boolean, hasNpcs: boolean)
	assert(
		car.bank.d.occupied == (hasPlayers or hasNpcs) and car.bank.d.players == hasPlayers and car.npcs == hasNpcs,
		"dispatch occupancy"
	)
end
local cars = {}
for i = 1, 6 do
	table.insert(cars, makeCar(i))
end
scan("empty", cars, #cars, 0)
for _, car in cars do
	occupancy(car, false, false)
end
for _ = 1, 20 do
	addPlayer(body(0, true))
end
scan("noncontacts", cars, #cars, #cars * #roster)
for _, car in cars do
	occupancy(car, false, false)
end
table.clear(roster)

local car = cars[1]
local cab = car.cab
local npc, limbOnly = body(0), body(0)
local touching, jump, above, below, missing =
	body(0, true), body(L.AboardReach), body(L.AboardReach + 1), body(-1), body(0)
missing.humanoid.RootPart = nil
local handle = node(node(touching))
local npcRoot = npc.humanoid.RootPart
local touchRoot = touching.humanoid.RootPart
local jumpRoot = jump.humanoid.RootPart
local contact = addPlayer(touching)
local jumper = addPlayer(jump)
addPlayer(above)
addPlayer(below)
addPlayer(missing)
addPlayer(nil)
cab.CFrame.parts = { npcRoot, npcRoot, node(limbOnly), handle, node(missing) }
same(Bodies.rootsIn(cab.CFrame, cab.Size), { [npc] = npcRoot })
same(
	Bodies.bodiesIn(cab.CFrame, cab.Size),
	{ [npc] = npcRoot, [limbOnly] = limbOnly.humanoid.RootPart, [touching] = touchRoot }
)
same(State.aboardIn(car), { [npc] = npcRoot, [touching] = touchRoot, [jump] = jumpRoot })
scan("mixed", { car }, 1, 3)
occupancy(car, true, true)
assert(contact.car == car.name and jumper.car == car.name, "contact and jumper aboard")
for i = 3, #roster do
	assert(roster[i].car == nil, "non-rider attributed")
end

cab.CFrame.parts = {}
same(Bodies.rootsIn(cab.CFrame, cab.Size), {})
same(Bodies.bodiesIn(cab.CFrame, cab.Size), {})
jumpRoot.Position = position(0, true)
local entrant = body(0)
local joined = addPlayer(entrant)
scan("changed", { car }, 1, 5)
occupancy(car, true, false)
assert(contact.car == nil and jumper.car == nil and joined.car == car.name, "roster or position stale")
entrant.humanoid.RootPart.Position = position(-1)
local latest = body(0)
addPlayer(latest)
same(State.aboardIn(car), { [latest] = latest.humanoid.RootPart })

car.bank.kind = L.Kind.Moving
car.bank.d.riding = true
car.boarded = { [jump] = {}, [touching] = {} }
touching.humanoid.Health = 0
same(State.aboardIn(car), { [jump] = jumpRoot })
scan("moving", { car }, 0, 0)
occupancy(car, true, false)
assert(jumper.car == car.name and contact.car == nil and joined.car == nil, "moving rider liveness")
print("PASS rider identities and occupancy")
assert(#failures == 0, "operation counts: " .. table.concat(failures, ", "))
print("PASS occupancy costs")
