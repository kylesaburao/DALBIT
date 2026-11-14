--!strict
-- Where a player car goes and who sits where (brief 69 items 9, 11, 13, 23, 27, 29 and 31): the spots a summoned car
-- may settle on, the sky point it drops from and flies off to, the pilot's seat, the seats a passenger may take and
-- where a rider is set out. Pure Luau with no Roblox API: the glue (SkyCarPilotServer, SkyCarPilotApply,
-- SkyCarPilotBoard, SkyCarPilotFlights and SkyCarFleet.replace) tests each spot against the world and turns the Vecs
-- into CFrames.
--   SkyCarPilotPlace.candidates(at, side, gap, pilot) -> { Vec }
--       the flat points a summoned car's centre may settle on round at (the player's root, item 9), nearest first:
--       gap studs to the player's side (side flat and unit), then the other side, then rings round at every
--       pilot.SpotStep studs out to pilot.SpotReach, each ring's points about SpotStep apart along it. Each at at's
--       height; the glue finds the ground under each
--   SkyCarPilotPlace.skyPad(spot, away, cfg) -> Pad
--       the sky point over a spot (items 23, 11 and 31): cfg.Pilot.SkyOut studs along away (flat, unit) and
--       cfg.Pilot.SkyHeight up, facing back toward the spot, its climb cfg.HoverLow so its lift is still. A drop-in is a
--       SkyCarPath flight from it to the spot's pad (SkyCarPilotPlace.spotPad, out along away) and a fly-off one from
--       the spot's pad to it, so the car comes in from, and leaves toward, the same side
--   SkyCarPilotPlace.spotPad(at, away, cfg) -> Pad   a pad at a ground point at, facing out along away, climb
--       cfg.Climb (a sky car pad's own climb when it has none)
--   SkyCarPilotPlace.centres(seats, perBench) -> { number }   each bench's centre seat (item 29: the pilot's), by index
--   SkyCarPilotPlace.pilotSeat(seats, taken, centres, at) -> number?
--       the free centre seat nearest at (the bench the pilot boards, item 29 as clarified); nil when both are taken
--   SkyCarPilotPlace.passengerSeat(taken, centres, i) -> boolean
--       a passenger may take seat i (item 13): it is free and, when it is a centre seat, another centre seat stays free
--       for the pilot (item 11: the pilot's seat stays theirs while they are away)
--   SkyCarPilotPlace.exitSpots(points, centre, out) -> { Vec }
--       where riders are set out (items 27 and 31): each boarding point pushed out studs on the flat away from centre
--   SkyCarPilotPlace.exitPoses(points, centre, out) -> { Pose }
--       the same spots as standing poses, each facing away from the car (SkyCarCabin.clear's spots)
--   SkyCarPilotPlace.padClear(point, cars, size) -> boolean
--       no car's centre (cars: the player cars' Root positions) lies in the volume of the pad at point (item 6): within
--       the car's longer flat side (size: a car's extents) of point on the flat and within its height above or below,
--       so a fleet replacement flies in only to a pad no player car still stands on
--   SkyCarPilotPlace.moveConfig(cfg, seconds) -> Config
--       cfg with its FlightTime seconds (a scripted move's whole time, Kit.SkyCar.Pilot.DropTime, SetDownTime or
--       FlyOffTime), its LiftTime, DescentTime and the rest as they are: the config a scripted move's SkyCarPath flight
--       is planned with, so a fleet flight (cfg itself) keeps its own time. seconds must leave the glide time
-- Types: PilotPlace, Config.
-- Test: tests/skycar_pilot_glue.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotPlace. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau.
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarSpots = require("./SkyCarSpots")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pad = SkyCarTypes.Pad

export type PilotPlace = { SpotStep: number, SpotReach: number, SkyOut: number, SkyHeight: number }
export type Config = { HoverLow: number, Climb: number, Pilot: PilotPlace }
type Pose = SkyCarTypes.Pose

local V = SkyCarVec
-- a player car's pads belong to no bay: their bay, name and id are empty
local NO_BAY = ""
local UP = V.new(0, 1, 0)
-- the way a pose faces when its point has no direction away from the centre
local FORWARD = V.new(0, 0, 1)

local SkyCarPilotPlace = {}

function SkyCarPilotPlace.candidates(at: Vec, side: Vec, gap: number, pilot: PilotPlace): { Vec }
	local out = { V.add(at, V.scale(side, gap)), V.add(at, V.scale(side, -gap)) }
	local r = pilot.SpotStep
	while r <= pilot.SpotReach do
		local n = math.max(1, math.floor(2 * math.pi * r / pilot.SpotStep))
		for k = 0, n - 1 do
			local a = 2 * math.pi * k / n
			table.insert(out, V.new(at.x + r * math.cos(a), at.y, at.z + r * math.sin(a)))
		end
		r += pilot.SpotStep
	end
	return out
end

local function pad(at: Vec, out: Vec, climb: number): Pad
	return {
		id = NO_BAY,
		bay = NO_BAY,
		bayName = NO_BAY,
		role = SkyCarNames.Role.Arrival,
		pos = at,
		out = out,
		climb = climb,
	}
end

function SkyCarPilotPlace.spotPad(at: Vec, away: Vec, cfg: Config): Pad
	return pad(at, away, cfg.Climb)
end

function SkyCarPilotPlace.skyPad(spot: Vec, away: Vec, cfg: Config): Pad
	local at = V.add(V.add(spot, V.scale(away, cfg.Pilot.SkyOut)), V.scale(UP, cfg.Pilot.SkyHeight))
	return pad(at, V.scale(away, -1), cfg.HoverLow)
end

function SkyCarPilotPlace.centres(seats: number, perBench: number): { number }
	local out: { number } = {}
	local mid = math.ceil(perBench / 2)
	for first = 0, seats - 1, perBench do
		table.insert(out, first + mid)
	end
	return out
end

function SkyCarPilotPlace.pilotSeat(seats: { Vec }, taken: { [number]: boolean }, centres: { number }, at: Vec): number?
	local closed: { [number]: boolean } = {}
	for i in seats do
		closed[i] = true
	end
	for _, i in centres do
		closed[i] = taken[i] == true
	end
	return SkyCarSpots.nearestSeat(seats, closed, at)
end

function SkyCarPilotPlace.passengerSeat(taken: { [number]: boolean }, centres: { number }, i: number): boolean
	if taken[i] == true then
		return false
	end
	if table.find(centres, i) == nil then
		return true
	end
	for _, c in centres do
		if c ~= i and taken[c] ~= true then
			return true
		end
	end
	return false
end

function SkyCarPilotPlace.exitPoses(points: { Vec }, centre: Vec, out: number): { Pose }
	local poses: { Pose } = {}
	for _, p in points do
		local away = V.unit(V.flat(V.sub(p, centre)))
		local look = if away ~= nil then away else FORWARD
		table.insert(poses, { pos = V.add(p, V.scale(look, if away ~= nil then out else 0)), look = look, up = UP })
	end
	return poses
end

function SkyCarPilotPlace.exitSpots(points: { Vec }, centre: Vec, out: number): { Vec }
	local spots: { Vec } = {}
	for _, pose in SkyCarPilotPlace.exitPoses(points, centre, out) do
		table.insert(spots, pose.pos)
	end
	return spots
end

function SkyCarPilotPlace.padClear(point: Vec, cars: { Vec }, size: Vec): boolean
	local across = math.max(size.x, size.z)
	for _, at in cars do
		if V.len(V.flat(V.sub(at, point))) < across and math.abs(at.y - point.y) < size.y then
			return false
		end
	end
	return true
end

function SkyCarPilotPlace.moveConfig(cfg: SkyCarTypes.Config, seconds: number): SkyCarTypes.Config
	local timed = table.clone(cfg)
	timed.FlightTime = seconds
	return table.freeze(timed)
end

return table.freeze(SkyCarPilotPlace)
