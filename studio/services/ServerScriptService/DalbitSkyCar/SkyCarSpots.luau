--!strict
-- The sky car server glue's pure parts (brief 68; docs/detail-notes/68/runtime.md "The path" and "The rider";
-- docs/detail-notes/68/proposals.md (b)): where a car rests, a Pose as a CFrame's numbers, the seat a press takes, a
-- RIDE prompt's reach, the exit spot a rider is set out on, an NPC guest's board point, and the car's destinations as
-- the Dests attribute.
-- Pure Luau with no Roblox API: the glue (SkyCarFleet, SkyCarRemotes, SkyCarTrips) turns the numbers into CFrames.
--   SkyCarSpots.rest(pad, hover, look) -> Pose  a car parked on the pad: its Root hover studs over the touchdown point,
--                                               facing look (its rest heading, flat and unit: SkyCarPath.restLook of
--                                               the flight that landed it, or the pad's out direction where it was
--                                               built), upright (SkyCarPath's start and end pose at hover =
--                                               Kit.SkyCar.HoverLow)
--   SkyCarSpots.matrix(pose) -> 12 numbers      x, y, z and the rotation's rows, in CFrame.new's order: its columns are
--                                               the right (look x up), up and back (-look) vectors. Multiple returns,
--                                               so a per-frame pivot allocates nothing
--   SkyCarSpots.nearestSeat(seats, taken, at) -> number?
--                                               the index of the free seat (taken[i] not true) nearest at, in 3D; the
--                                               lower index on a tie; nil when every seat is taken
--   SkyCarSpots.nearest(points, at) -> number?  the index of the point nearest at, in 3D (the nearer boarding point:
--                                               SkyCarCar.nearestRideAt); the lower index on a tie; nil for no points
--   SkyCarSpots.reach(seats, rideAts, least, margin) -> number
--                                               a car's RIDE prompt's reach (its MaxActivationDistance): the farthest
--                                               any seat stands from its nearer boarding point, in 3D, plus margin, so
--                                               a seated rider reaches the prompt from every seat; never under least
--                                               (the reach a standing player gets). least with no seat or no point
--   SkyCarSpots.freeExit(spots, bodies, clear) -> number
--                                               the first exit spot (SkyCarPads.exitPoints' Poses) with no body within
--                                               clear of it on the flat; when every spot has one, the spot whose
--                                               nearest body is farthest. spots must not be empty
--   SkyCarSpots.setOutSpots(spots, bodies, clear, count) -> { number }
--                                               the exit spot (an index into spots) for each of count people set out
--                                               at once, in order: each the first spot freeExit finds with no body,
--                                               nor anyone set out before it, within clear; once every spot is crowded,
--                                               the spots again in order (the first crowded one is spot 1)
--   SkyCarSpots.boxOf(centre, x, y, z, half) -> Box
--                                               a turned box's bounds along Root's axes: its centre, its three unit
--                                               axes (a part's XVector, YVector, ZVector) and its half size, all in
--                                               Root's frame
--   SkyCarSpots.cabin(floor, dome) -> Box       the cabin's volume in Root's frame, from the car's own pieces' boxes
--                                               in Root's frame: the floor's footprint (Part.Body.Floor, the cabin
--                                               floor cut to the tub), from the floor's bottom up to the dome's top
--                                               (Part.Body.Dome)
--   SkyCarSpots.standers(cabin, bodies) -> { number }
--                                               the indices of the bodies (each its root's point in Root's frame and
--                                               whether it sits in one of this car's seats) whose point is inside the
--                                               cabin and who are not seated in this car, in their order (item 98: set
--                                               out before lift-off)
--   SkyCarSpots.boardPoint(seat, centre, right, out, deck) -> Pose
--                                               where an NPC guest stands to board a seat: from the seat's centre, out
--                                               studs further along right on the seat's side of the car's centre (a
--                                               seat on the centre line goes right), at the deck's height, facing the
--                                               seat on the flat. right must be flat and unit
--   SkyCarSpots.destsText(dests, sep) -> string the Dests attribute: each Dest as key .. sep.Pair .. name, joined by
--                                               sep.Entry, sorted by key (SkyCarNames.Dests are the separators)
-- Test: tests/skycar_spots.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarSpots. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarSpots.luau.
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pose = SkyCarTypes.Pose
type Pad = SkyCarTypes.Pad

export type Dest = { key: string, name: string }
-- an axis-aligned box in Root's frame
export type Box = { min: Vec, max: Vec }
-- a character for SkyCarSpots.standers: its root's point in Root's frame, and whether it sits in this car
export type Body = { at: Vec, seated: boolean }
export type Separators = { Entry: string, Pair: string }

local UP = SkyCarVec.UP

local SkyCarSpots = {}

function SkyCarSpots.rest(pad: Pad, hover: number, look: Vec): Pose
	return { pos = SkyCarVec.add(pad.pos, SkyCarVec.scale(UP, hover)), look = look, up = UP }
end

function SkyCarSpots.matrix(pose: Pose): (
	number,
	number,
	number,
	number,
	number,
	number,
	number,
	number,
	number,
	number,
	number,
	number
)
	local p, l, u = pose.pos, pose.look, pose.up
	-- right = look x up
	local rx, ry, rz = l.y * u.z - l.z * u.y, l.z * u.x - l.x * u.z, l.x * u.y - l.y * u.x
	return p.x, p.y, p.z, rx, u.x, -l.x, ry, u.y, -l.y, rz, u.z, -l.z
end

function SkyCarSpots.nearestSeat(seats: { Vec }, taken: { [number]: boolean }, at: Vec): number?
	local best: number?, bestD = nil, math.huge
	for i, seat in seats do
		if taken[i] ~= true then
			local d = SkyCarVec.len(SkyCarVec.sub(seat, at))
			if d < bestD then
				best, bestD = i, d
			end
		end
	end
	return best
end

function SkyCarSpots.nearest(points: { Vec }, at: Vec): number?
	return SkyCarSpots.nearestSeat(points, {}, at)
end

function SkyCarSpots.reach(seats: { Vec }, rideAts: { Vec }, least: number, margin: number): number
	local farthest: number? = nil
	for _, seat in seats do
		local nearer = math.huge
		for _, point in rideAts do
			nearer = math.min(nearer, SkyCarVec.len(SkyCarVec.sub(seat, point)))
		end
		if nearer < math.huge then
			farthest = math.max(farthest or 0, nearer)
		end
	end
	if farthest == nil then
		return least
	end
	return math.max(least, farthest + margin)
end

local function flatDistance(a: Vec, b: Vec): number
	return SkyCarVec.len(SkyCarVec.flat(SkyCarVec.sub(a, b)))
end

function SkyCarSpots.freeExit(spots: { Pose }, bodies: { Vec }, clear: number): number
	local best, bestD = 1, -1
	for i, spot in spots do
		local nearest = math.huge
		for _, body in bodies do
			nearest = math.min(nearest, flatDistance(spot.pos, body))
		end
		if nearest >= clear then
			return i
		end
		if nearest > bestD then
			best, bestD = i, nearest
		end
	end
	return best
end

function SkyCarSpots.setOutSpots(spots: { Pose }, bodies: { Vec }, clear: number, count: number): { number }
	local taken, out, again = table.clone(bodies), {}, 0
	for _ = 1, count do
		local i = SkyCarSpots.freeExit(spots, taken, clear)
		local crowded = false
		for _, body in taken do
			crowded = crowded or flatDistance(spots[i].pos, body) < clear
		end
		if crowded then
			again += 1
			i = (again - 1) % #spots + 1
		end
		table.insert(out, i)
		table.insert(taken, spots[i].pos)
	end
	return out
end

function SkyCarSpots.boxOf(centre: Vec, x: Vec, y: Vec, z: Vec, half: Vec): Box
	local function extent(a: number, b: number, c: number): number
		return math.abs(a) * half.x + math.abs(b) * half.y + math.abs(c) * half.z
	end
	local e = SkyCarVec.new(extent(x.x, y.x, z.x), extent(x.y, y.y, z.y), extent(x.z, y.z, z.z))
	return { min = SkyCarVec.sub(centre, e), max = SkyCarVec.add(centre, e) }
end

function SkyCarSpots.cabin(floor: Box, dome: Box): Box
	return {
		min = floor.min,
		max = SkyCarVec.new(floor.max.x, math.max(floor.max.y, dome.max.y), floor.max.z),
	}
end

function SkyCarSpots.standers(cabin: Box, bodies: { Body }): { number }
	local lo, hi = cabin.min, cabin.max
	local out = {}
	for i, body in bodies do
		local p = body.at
		local inside = p.x >= lo.x and p.x <= hi.x and p.y >= lo.y and p.y <= hi.y and p.z >= lo.z and p.z <= hi.z
		if inside and not body.seated then
			table.insert(out, i)
		end
	end
	return out
end

function SkyCarSpots.boardPoint(seat: Vec, centre: Vec, right: Vec, out: number, deck: number): Pose
	local side = if SkyCarVec.dot(SkyCarVec.sub(seat, centre), right) < 0 then -1 else 1
	local at = SkyCarVec.add(seat, SkyCarVec.scale(right, side * out))
	local pos = SkyCarVec.new(at.x, deck, at.z)
	return { pos = pos, look = SkyCarVec.scale(right, -side), up = UP }
end

function SkyCarSpots.destsText(dests: { Dest }, sep: Separators): string
	local sorted = table.clone(dests)
	table.sort(sorted, function(a: Dest, b: Dest): boolean
		return a.key < b.key
	end)
	local parts: { string } = {}
	for _, dest in sorted do
		table.insert(parts, dest.key .. sep.Pair .. dest.name)
	end
	return table.concat(parts, sep.Entry)
end

return table.freeze(SkyCarSpots)
