--!strict
-- The lifts' cars and the bodies in them (Lifts' split; Lifts' header has the contract): a car's doorway and the bodies
-- in it, its doors' collision, a ride's move and arrival wait (the riders carried, the destination streamed in, the
-- settle), the points a ticket gives out (spots in the car, steps out, exits in front of its doors), the rider keep's
-- setting out, the void net, and the Lift hold LiftBodies.place frees a rider from. Each call that reads or writes the
-- shared state takes the record (S: LiftState.Runtime) as its first argument; this module keeps none of its own.
--   LiftCars.inDoorway(car) -> { [Model]: BasePart }   the roots touching car's doorway where it stands
--   LiftCars.inDoor(car, root) -> boolean   whether a body holds car's doors open (Lifts.holdsDoor)
--   LiftCars.collide(car, floor, on)        car's leaves onto floor and its landing's there collide (shut) or not
--   LiftCars.boardedIn(riders, car) -> { [Model]: CFrame }   the players among riders, placed in car's Cab's frame
--   LiftCars.moveTo(S, car, floor)          car and everyone aboard moved to floor (S.carried notes the players); a
--                                           moving car's ride ends at its glide's end with its players carried by
--                                           their clients (car.glide)
--   LiftCars.exitsAt(car, floor, n) -> { CFrame }   n places in front of car's landing door on floor, facing out
--   LiftCars.stepOutAt(car, floor, k, n) -> { Vector3 }   guest k's (of n) straight step out of car at floor
--   LiftCars.setOut(S, car, floor)          every player in car's Cab set out in front of its doors on floor
--   LiftCars.loadRide(S, car, to, duration, riders)   the ride starting now: its arrival wait, focus and, on a
--                                                    residence ride, the Cab pose the client carries the view to
--   LiftCars.unfocus(car, player?)          the ride's destination focus taken off player, or off every player
--   LiftCars.arrive(S, car)                 car's arrival wait stepped (each Heartbeat and on a Loaded)
--   LiftCars.rescue(S, player)              the void net for a player in no Cab
--   LiftCars.spots(S, car, floor, n, out) -> ({ CFrame }, { Point })   up to n places in car for a ticket's guests
--   LiftCars.carries(S, model) -> boolean, LiftCars.forgetRider(S, model)   the Lift hold (LiftBodies.holdBy)
-- Kit values: Kit.Lifts (ArrivalLoadMax, AboardReach, VoidDepth and the geometry's), Kit.Npc.AgentRadius.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftCars. Mirror of studio/lifts/LiftCars.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local Dispatch = require("./Dispatch")
local LiftBanks = require("./LiftBanks")
local LiftBodies = require("./LiftBodies")
local LiftBuild = require("./LiftBuild")
local LiftGeometry = require("./LiftGeometry")
local LiftState = require("./LiftState")

local L = Kit.Lifts
local localXY, rootsIn, inside = LiftBodies.localXY, LiftBodies.rootsIn, LiftBodies.inside
local rootOf, stand, carry = LiftBodies.rootOf, LiftBodies.stand, LiftBodies.carry
local aboardIn = LiftState.aboardIn

local LiftCars = {}

type Runtime = LiftState.Runtime
type Point = LiftGeometry.Point
type Doorway = LiftBuild.Doorway
type Car = LiftBanks.Car
type Wait = LiftBanks.Wait
type Focus = LiftBanks.Focus

-- car's doorway onto floor's landing (LiftBuild's: { leaves, zone, zoneSize, serves }): a passenger car's one, the
-- service car's in the wall whose door meets floor's
local function doorwayAt(car: Car, floor: string): Doorway
	for _, way in car.doorways do
		local serves = way.serves
		if serves == nil or serves[floor] then
			return way
		end
	end
	error("Lifts: " .. car.name .. " has no doorway onto " .. floor)
end

-- the roots whose bounds touch car's doorway where it stands (the door line's box: model -> root)
local function inDoorway(car: Car): { [Model]: BasePart }
	local way = doorwayAt(car, car.at)
	return rootsIn(car.cab.CFrame * way.zone, way.zoneSize)
end

-- whether a body (its root) holds car's doors open (Lifts.holdsDoor)
local function inDoor(car: Car, root: BasePart): boolean
	local model = root.Parent
	local touches = model ~= nil and inDoorway(car)[model :: Model] == root
	return LiftGeometry.holdsDoor(touches, inside(car.cab, root.Position))
end

-- the car's leaves onto floor and its landing's leaves there collide (doors shut) or not (open, opening or closing)
local function collide(car: Car, floor: string, on: boolean)
	for _, leaf in doorwayAt(car, floor).leaves do
		leaf.CanCollide = on
	end
	local landing = car.landing[floor]
	if landing ~= nil then
		for _, leaf in landing do
			leaf.CanCollide = on
		end
	end
end

-- the players among riders (aboardIn(car)) with their roots' places in car's Cab's frame: model -> offset (RideStart's
-- record)
local function boardedIn(riders: { [Model]: BasePart }, car: Car): { [Model]: CFrame }
	local out = {}
	for model, root in riders do
		if Players:GetPlayerFromCharacter(model) ~= nil then
			out[model] = car.cab.CFrame:ToObjectSpace(root.CFrame)
		end
	end
	return out
end

-- a moving car's move at its ride's end (car.glide): its model set at the glide's end, the bodies aboard that are not
-- players (NPCs) carried with it as moveTo carries them; the players aboard it there (its clients carried them as it
-- glided: LiftGlide) returned
local function glideEnd(car: Car, glide: LiftBanks.Glide, floor: string): { [Model]: BasePart }
	local from, to = car.bank.landings[car.at], car.bank.landings[floor]
	local stayed = aboardIn(car) -- at the start floor: the server never moved the car during the ride
	car.model:PivotTo(glide.to)
	car.glide = nil
	for model in stayed do
		if Players:GetPlayerFromCharacter(model) == nil then
			model:PivotTo(carry(from, to, model:GetPivot()))
		end
	end
	return LiftBodies.aboardIn(car.cab, car.shaft, floor, car.bank.levels[floor], car.bank.frame)
end

-- moves the car to floor by PivotTo and everyone aboard (aboardIn) with it, landing to landing (LiftBodies.carry); a
-- moving car at its ride's end by glideEnd (its players stand at floor already). A player aboard as the ride started
-- (car.boarded) whom the server no longer sees aboard (a lagging client's stale position: the doors were shut all
-- ride) is set at their place in the cab as it started, so they ride with it
local function moveTo(S: Runtime, car: Car, floor: string)
	if car.at == floor then
		return
	end
	local glide = car.glide
	local riders: { [Model]: BasePart }
	if glide ~= nil then
		riders = glideEnd(car, glide, floor)
	else
		local from, to = car.bank.landings[car.at], car.bank.landings[floor]
		riders = aboardIn(car)
		LiftBodies.carryCar(car.model, from, to)
		for model in riders do
			model:PivotTo(carry(from, to, model:GetPivot()))
		end
	end
	local boarded = car.boarded
	if boarded ~= nil then
		for model, offset in boarded do
			local humanoid, root = rootOf(if model.Parent ~= nil then model else nil)
			if (riders[model] :: BasePart?) == nil and humanoid ~= nil and humanoid.Health > 0 and root ~= nil then
				model:PivotTo(car.cab.CFrame * offset * root.CFrame:ToObjectSpace(model:GetPivot()))
				root.AssemblyLinearVelocity = Vector3.zero
				riders[model] = root
			end
		end
	end
	car.boarded = nil
	car.rideCab = nil
	for model, root in riders do
		local player = Players:GetPlayerFromCharacter(model)
		if player ~= nil then
			S.carried[player] = { car = car, floor = floor, offset = car.cab.CFrame:ToObjectSpace(root.CFrame) }
		end
	end
	car.at = floor
end

-- n CFrames on floor in front of car's landing door there (Lifts.front), facing into the hall (its bank's frame's)
local function exitsAt(car: Car, floor: string, n: number): { CFrame }
	local landing = car.bank.landings[floor]
	local door = car.doors[floor]
	local o = LiftGeometry.outward(door)
	local out = {}
	for k, p in LiftGeometry.front(door, n, L) do
		out[k] = LiftBuild.facing(car.bank.frame, p, o, landing)
	end
	return out
end

-- a ticket's step out of car at floor for its k-th of n guests (Lifts' contract: stepOut): the doorway's middle on the
-- cab's door line, the front row's middle (Lifts.through) and the k-th front point (Lifts.front), floor points on
-- floor's landing through its bank's frame
local function stepOutAt(car: Car, floor: string, k: number, n: number): { Vector3 }
	local landing, door, frame = car.bank.landings[floor], car.doors[floor], car.bank.frame
	local o = LiftGeometry.outward(door)
	local points = LiftGeometry.through(door, car.shaft, L)
	table.insert(points, LiftGeometry.front(door, math.max(n, k), L)[k])
	local out = {}
	for i, p in points do
		out[i] = LiftBuild.facing(frame, p, o, landing).Position
	end
	return out
end

-- the players' characters aboard car (aboardIn): model -> root
local function playersIn(car: Car): { [Model]: BasePart }
	local out = {}
	for model, root in aboardIn(car) do
		if Players:GetPlayerFromCharacter(model) ~= nil then
			out[model] = root
		end
	end
	return out
end

-- every player in car's Cab set out in front of its doors on floor (the rider keep ran out)
local function setOut(S: Runtime, car: Car, floor: string)
	local list: { { model: Model, root: BasePart } } = {}
	for model, root in playersIn(car) do
		table.insert(list, { model = model, root = root })
	end
	local exits = exitsAt(car, floor, #list)
	for k, body in list do
		S.carried[Players:GetPlayerFromCharacter(body.model) :: Player] = nil
		stand(body.model, body.root, exits[k])
	end
end

-- whether car carries cargo: anything parented under its model that LiftBuild did not build (the service car's trays)
local function carriesCargo(car: Car): boolean
	for _, child in car.model:GetChildren() do
		if car.fixtures[child] == nil then
			return true
		end
	end
	return false
end

-- The ride starting now (RideStart, riders = aboardIn(car)): the car is loading (Dispatch.loading: it lands with its
-- doors shut, ArrivalLoadMax at most from the ride's end) until its arrival is ready (car.arrival, this ride's wait,
-- ride = car.loads, published as the car state's Ride). That waits on each player aboard until their client reports
-- the destination streamed in (LiftRequest's Loaded with this ride's number: LiftClient) and, when the car carries an
-- NPC rider or cargo, on the settle: SettleHold from the ride's move (RideEnd arms it), so every carried body and tray
-- stands in the cab before the doors open. The destination streams in while the ride runs: each player gets the car's
-- landing at the destination as an added replication focus (Player:AddReplicationFocus; their character stays one)
-- till RideEnd's move, and a RequestStreamAroundAsync there. A player who leaves, dies or respawns meanwhile is waited
-- on no more (arrive). A later ride's wait replaces an earlier one's
local function loadRide(S: Runtime, car: Car, to: string, duration: number, riders: { [Model]: BasePart })
	local landings = car.bank.landings
	local destination = carry(landings[car.at], landings[to], car.cab.CFrame)
	car.rideCab = if car.at == L.Residence or to == L.Residence then destination else nil
	car.loads += 1
	local wait: Wait = { ride = car.loads, players = {}, settling = carriesCargo(car), settleAt = nil }
	local landing = car.landing[to]
	local focus = if landing ~= nil then landing[1] else nil
	local carFocus: Focus? = if focus ~= nil then { part = focus, players = {} } else nil
	car.focus = carFocus
	for model in riders do
		local player = Players:GetPlayerFromCharacter(model)
		if player ~= nil then
			wait.players[player] = model
			if carFocus ~= nil and focus ~= nil then
				carFocus.players[player] = true
				local ok, err = pcall(player.AddReplicationFocus, player, focus)
				if not ok then
					warn("Lifts: AddReplicationFocus failed for " .. player.Name .. ": " .. tostring(err))
				end
			end
			task.spawn(
				pcall,
				player.RequestStreamAroundAsync,
				player,
				destination.Position,
				duration + L.ArrivalLoadMax
			)
		else
			wait.settling = true
		end
	end
	car.arrival = wait
	Dispatch.loading(car.bank.d, car.name, next(wait.players) ~= nil or wait.settling, S.now())
end

-- the ride's destination focus taken off player, or off every player it was added for (player nil)
local function unfocus(car: Car, player: Player?)
	local f = car.focus
	if f == nil then
		return
	end
	local from: { [Player]: boolean } = if player ~= nil then { [player] = true } else table.clone(f.players)
	for p in from do
		if f.players[p] then
			f.players[p] = nil
			pcall(p.RemoveReplicationFocus, p, f.part)
		end
	end
end

-- car's arrival wait (loadRide), each Heartbeat and on a Loaded: the settle released SettleHold after the ride's move
-- (server clock); a player gone, dead or on a new character waited on no more; the car loaded once nothing is left
local function arrive(S: Runtime, car: Car)
	local w = car.arrival
	if w == nil then
		return
	end
	local settleAt = w.settleAt
	if settleAt ~= nil and S.now() >= settleAt then
		w.settling = false
	end
	for player, model in w.players do
		local humanoid = if player.Character == model then rootOf(model) else nil
		if player.Parent == nil or humanoid == nil or humanoid.Health <= 0 then
			w.players[player] = nil
			unfocus(car, player)
		end
	end
	if next(w.players) == nil and not w.settling then
		car.arrival = nil
		Dispatch.loading(car.bank.d, car.name, false, S.now())
	end
end

-- the void net for a player in no Cab: a root in a shaft's void (Lifts.void, at its bank's floors, each floor's in
-- its own plan terms in its bank's frame: LiftBodies.sample) is set back in the cab that carried it while
-- that car stands at the floor it carried them to, else in front of the shaft's door on the nearest of its bank's floors
local function rescue(S: Runtime, player: Player)
	local model = player.Character
	local _, root = rootOf(model)
	if model == nil or root == nil then
		S.carried[player] = nil
		return
	end
	local samples = {}
	local position = root.Position
	for _, car in S.cars do
		local bank = car.bank
		for plate, levels in bank.levelsByPlate do
			local p, z = LiftBodies.sample(samples, plate, bank.frame, position)
			local carZ = bank.heights[car.at] - plate.y0
			if LiftGeometry.void(car.shaft, p, z, carZ, L.AboardReach, levels, L.VoidDepth) then
				local rec = S.carried[player]
				if rec ~= nil and rec.car.at == rec.floor then
					local cf = rec.car.cab.CFrame * rec.offset
					model:PivotTo(cf * root.CFrame:ToObjectSpace(model:GetPivot()))
					root.AssemblyLinearVelocity = Vector3.zero
				else
					S.carried[player] = nil
					local floor = LiftGeometry.nearest(bank.heights, root.Position.Y) :: string
					stand(model, root, exitsAt(car, floor, 1)[1])
				end
				return
			end
		end
	end
	S.carried[player] = nil -- out of every cab and every shaft: stepped out
end

-- up to n CFrames inside car on floor, behind its landing door there (Lifts.board: clear of every body in its cab and
-- of the spots other live tickets gave out there), facing that door (out) or into the car; and the plan points they
-- stand on
local function spots(S: Runtime, car: Car, floor: string, n: number, out: boolean): ({ CFrame }, { Point })
	local taken: { Point } = {}
	for _, root in rootsIn(car.cab.CFrame, car.cab.Size) do
		table.insert(taken, localXY(root.Position, car.bank.frame, floor))
	end
	for rec in S.tickets do
		local given = rec.spots
		if rec.car == car and rec.floor == floor and given ~= nil then
			table.move(given, 1, #given, #taken + 1, taken)
		end
	end
	local landing = car.bank.landings[floor]
	local door = car.doors[floor]
	local o = LiftGeometry.outward(door)
	local toward = if out then 1 else -1
	local points = LiftGeometry.board(door, car.shaft, n, taken, L, Kit.Npc.AgentRadius)
	local list: { CFrame } = {}
	for k, p in points do
		list[k] = LiftBuild.facing(car.bank.frame, p, { toward * o[1], toward * o[2] }, landing)
	end
	return list, points
end

-- the Lift hold LiftBodies.place frees a rider from (LiftBodies.holdBy, in Lifts.start): a player the lifts carry (a
-- ride's move carried them: carried; or aboard as a ride started: a car's boarded), let go by forgetting them in both,
-- so no ride's end or void net sets them back in a cab (g2, brief 61 item 174)
local function carries(S: Runtime, model: Model): boolean
	local player = Players:GetPlayerFromCharacter(model)
	if player ~= nil and S.carried[player] ~= nil then
		return true
	end
	for _, car in S.cars do
		local boarded = car.boarded
		if boarded ~= nil and (boarded[model] :: CFrame?) ~= nil then
			return true
		end
	end
	return false
end
local function forgetRider(S: Runtime, model: Model)
	local player = Players:GetPlayerFromCharacter(model)
	if player ~= nil then
		S.carried[player] = nil
	end
	for _, car in S.cars do
		local boarded = car.boarded
		if boarded ~= nil then
			boarded[model] = nil
		end
	end
end

LiftCars.inDoorway = inDoorway
LiftCars.inDoor = inDoor
LiftCars.collide = collide
LiftCars.boardedIn = boardedIn
LiftCars.moveTo = moveTo
LiftCars.exitsAt = exitsAt
LiftCars.stepOutAt = stepOutAt
LiftCars.setOut = setOut
LiftCars.loadRide = loadRide
LiftCars.unfocus = unfocus
LiftCars.arrive = arrive
LiftCars.rescue = rescue
LiftCars.spots = spots
LiftCars.carries = carries
LiftCars.forgetRider = forgetRider

return table.freeze(LiftCars)
