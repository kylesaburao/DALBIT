--!strict
-- A sky car's cabin cleared of anyone standing in it (brief 68 item 98 for the fleet's departures, brief 69 for a player
-- car's set-downs, sink and fly-offs): the anchored car would shove them. One module for both, so the cabin's volume,
-- who counts as standing in it and where they are set out are decided once.
--   SkyCarCabin.standing(car) -> {Model}?   current unseated bodies, nil if bounds cannot be checked.
--   SkyCarCabin.clear(car, spots)   every character (a player's or an NPC's: a Model with a Humanoid) whose root stands in
--                               the car's cabin and that is not seated in this car is moved (DalbitLifts' LiftBodies.place)
--                               to the exit spots, each the first with no body within EXIT_CLEAR of it (SkyCarSpots.
--                               setOutSpots, reusing the spots in order once all are crowded). spots must not be empty.
--                               The cabin is SkyCarSpots.cabin of the car's own Part.Body.Floor and Part.Body.Dome, each
--                               part's box taken in Root's frame; the roots in it are found by LiftBodies.rootsIn. A car
--                               lacking either part is not cleared, warned
--   SkyCarCabin.bodies() -> { Vec}   the players' roots' positions
--   SkyCarCabin.vec(v) -> Vec        a Vector3 as SkyCarVec's Vec
--   SkyCarCabin.EXIT_CLEAR           the gap an exit spot keeps from a body: half Kit.SkyCar.ExitGap
-- A car is anything with an id, model, root and seats: a fleet car (SkyCarCar.Car) or a player car (SkyCarPilotCars.PilotCar).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarCabin. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarCabin.luau.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarCar = require("./SkyCarCar")
local SkyCarSpots = require("./SkyCarSpots")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type Pose = SkyCarTypes.Pose
type Vec = SkyCarTypes.Vec

export type Cabin = { id: string | number, model: Model, root: BasePart, seats: { Seat } }

local C = Kit.SkyCar
local PART = SkyCarNames.Part
local MODULE = "DalbitSkyCar.SkyCarCabin: "
-- the Roblox class names the cabin reads
local CLASS = table.freeze({ Humanoid = "Humanoid", BasePart = "BasePart" })

local say = SayOnce.new(warn)

local SkyCarCabin = {}
SkyCarCabin.EXIT_CLEAR = C.ExitGap / 2

function SkyCarCabin.vec(v: Vector3): Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end
local vec = SkyCarCabin.vec

function SkyCarCabin.bodies(): { Vec }
	local out: { Vec } = {}
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil then
			table.insert(out, vec(root.Position))
		end
	end
	return out
end

-- the part's bounds in Root's frame (root at rootCf), by SkyCarSpots.boxOf
function SkyCarCabin.boxIn(rootCf: CFrame, part: BasePart): SkyCarSpots.Box
	local rel = rootCf:ToObjectSpace(part.CFrame)
	return SkyCarSpots.boxOf(
		vec(rel.Position),
		vec(rel.XVector),
		vec(rel.YVector),
		vec(rel.ZVector),
		vec(part.Size / 2)
	)
end

-- whether the humanoid sits in one of the car's seats (occupancy is the truth: the seat's Occupant)
local function seatedIn(car: Cabin, humanoid: Humanoid): boolean
	for _, seat in car.seats do
		if seat.Occupant == humanoid then
			return true
		end
	end
	return false
end

-- the car's body part named name, or nil (warned)
local function bodyPart(car: Cabin, name: string): BasePart?
	local found = car.model:FindFirstChild(name, true)
	if found == nil or not found:IsA(CLASS.BasePart) then
		say(
			tostring(car.id) .. name,
			MODULE .. tostring(car.id) .. " has no " .. name .. "; its cabin is not cleared before it moves"
		)
		return nil
	end
	return found :: BasePart
end

function SkyCarCabin.standing(car: Cabin): { Model }?
	local floor, dome = bodyPart(car, PART.Body.Floor), bodyPart(car, PART.Body.Dome)
	if floor == nil or dome == nil then
		return nil
	end
	local rootCf = car.root.CFrame
	local cabin = SkyCarSpots.cabin(SkyCarCabin.boxIn(rootCf, floor), SkyCarCabin.boxIn(rootCf, dome))
	local lo, hi = cabin.min, cabin.max
	local centre = Vector3.new((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)
	local size = Vector3.new(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
	local found = LiftBodies.rootsIn(rootCf * CFrame.new(centre), size)
	local models: { Model } = {}
	for model in found do
		table.insert(models, model)
	end
	-- in a fixed order, so the spots go the same way each time
	table.sort(models, function(a: Model, b: Model): boolean
		return a:GetFullName() < b:GetFullName()
	end)
	local list: { SkyCarSpots.Body } = {}
	for _, model in models do
		local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid) :: Humanoid?
		table.insert(list, {
			at = vec(rootCf:PointToObjectSpace(found[model].Position)),
			seated = humanoid ~= nil and seatedIn(car, humanoid),
		})
	end
	local standing: { Model } = {}
	for _, index in SkyCarSpots.standers(cabin, list) do
		table.insert(standing, models[index])
	end
	return standing
end

function SkyCarCabin.clear(car: Cabin, spots: { Pose })
	local standers = SkyCarCabin.standing(car)
	if standers == nil or #standers == 0 then
		return
	end
	for k, i in SkyCarSpots.setOutSpots(spots, SkyCarCabin.bodies(), SkyCarCabin.EXIT_CLEAR, #standers) do
		LiftBodies.place(standers[k], SkyCarCar.frame(spots[i]))
	end
end

return table.freeze(SkyCarCabin)
