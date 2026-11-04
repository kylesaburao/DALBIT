--!strict
-- A venue plan's crowd geometry in the plan's own shape, turned into VenueRun.geometry's (brief 42 answers 143 and 144:
-- the stadium's Production.Spots, which studio/context/seoul_production.py writes into SeoulPlan), and the DJs' walk
-- values derived from it. Pure: no Roblox API, no Kit, no state; the caller passes the plan's tables and the entry's
-- values, so the offline test (studio/club/tests/venuegeometry.luau) runs it on the real SeoulPlan.
--
--   VenueGeometry.fromPlan(spots, gates) -> ({ [string]: unknown }?, string?)
--       -- spots in the plan's shape, as a raw table in VenueRun.geometry's (its z left as the plan's: VenueRun.geometry
--       -- adds the entry's Base), or nil and the reason when a field is missing or malformed. The plan's shape and
--       -- what each part becomes:
--       --   Counters { Station (a number or string), Stand }, in ring order: Station as a string, Stand as given, and
--       --     Facing (radians from plan +x) the way the counter's Approach ends, from its last point but one to its
--       --     Stand (from its one point when it has one): the DJ faces the way it walks on
--       --   Approach, a list of { Station, Points }: a map from each Station (a string) to its Points
--       --   Floor { Centre, InnerR, OuterR, Z, Exclusions }: as given, each exclusion { C, S, Yaw } (centre, size, yaw in
--       --     degrees) as the plan-aligned box { min, max } holding it (a turned box's bounding box)
--       --   Entrances and Exits, lists of gate keys: each key's gate in gates (records { key, x, y }), at the floor's Z
--       --   Zone { Min, Max }: { min, max }
--   VenueGeometry.walk(djs, geometry) -> (Walk?, string?)
--       -- the DJs' walk round the ring (DjRotation.PathCfg's Lane and Step): djs.Lane and djs.Step when the entry gives
--       -- both, else derived from its shares over geometry (VenueRun.geometry's):
--       --   standR, the counters' Stands' mean distance from the floor's Centre (plan x and y);
--       --   startR, their Approaches' first points' mean distance from it (the stadium's: the deck's centre opening,
--       --     the stair's head, so the lane runs behind the stands, across the deck the DJs reach them by);
--       --   Lane = LaneShare * (startR - standR), the lane's offset from the stands' radius (negative toward the centre);
--       --   Step = StepShare * 2 pi (standR + Lane) / the counters' count, the longest step as a share of the counters'
--       --     spacing round the lane.
--       -- nil and the reason when the entry gives neither, or the geometry gives no counters or an approach is missing
--   VenueGeometry.Reason.<r>   -- the reasons: BadField (with the field's name), NoGate (with the key), NoFacing (with
--                              -- the station), NoWalk, NoCounters, NoApproach (with the station)
-- Plan points are plan points: x east, y north, z the height, a list { x, y, z } or a table { x =, y =, z = }.
-- Mirror of studio/club/VenueGeometry.luau in the project folder.
local VenueRun = require("./VenueRun")

local VenueGeometry = {}

type Point = VenueRun.Point
type Raw = { [string]: unknown }
-- the walk values VenueRun.djs takes (DjRotation.PathCfg's)
export type Walk = { Lane: number, Step: number }
-- the parts of a venue entry's Djs walk reads: its Lane and Step, or the shares that derive them
export type WalkEntry = { Lane: number?, Step: number?, LaneShare: number?, StepShare: number? }

VenueGeometry.Reason = table.freeze({
	BadField = "a plan crowd geometry field is missing or malformed",
	NoGate = "an entrance or exit key names no gate record",
	NoFacing = "a counter's approach gives it no facing",
	NoWalk = "the entry's Djs give neither Lane and Step nor LaneShare and StepShare",
	NoCounters = "the geometry has no counters",
	NoApproach = "a counter has no approach",
})
local REASON = VenueGeometry.Reason

-- the plan shape's fields, each name written once
local FIELD = table.freeze({
	Counters = "Counters",
	Station = "Station",
	Stand = "Stand",
	Facing = "Facing",
	Approach = "Approach",
	Points = "Points",
	Floor = "Floor",
	Centre = "Centre",
	InnerR = "InnerR",
	OuterR = "OuterR",
	Z = "Z",
	Exclusions = "Exclusions",
	Entrances = "Entrances",
	Exits = "Exits",
	Zone = "Zone",
	Min = "Min",
	Max = "Max",
	-- an exclusion's centre, size and yaw
	C = "C",
	S = "S",
	Yaw = "Yaw",
	-- a gate record's key and position
	Key = "key",
	X = "x",
	Y = "y",
})
-- a list point's components, in order
local X, Y, Z = 1, 2, 3
-- a box's half: its size over this
local HALVES = 2

local function bad(field: string): (nil, string)
	return nil, REASON.BadField .. ": " .. field
end

local function num(v: unknown): number?
	return if type(v) == "number" then v else nil
end

-- a plan point as { x, y, z }, or nil when v is not one
local function xyz(v: unknown): Point?
	if type(v) ~= "table" then
		return nil
	end
	local t = v :: { [any]: unknown }
	local x, y, z = num(t.x), num(t.y), num(t.z)
	if x == nil then
		x, y, z = num(t[X]), num(t[Y]), num(t[Z])
	end
	if x == nil or y == nil or z == nil then
		return nil
	end
	return { x = x, y = y, z = z }
end

local function stationOf(v: unknown): string?
	if type(v) == "string" then
		return v
	elseif type(v) == "number" then
		return tostring(v)
	end
	return nil
end

-- each Approach row's Points by its Station
local function approachOf(v: unknown): ({ [string]: { unknown } }?, string?)
	if type(v) ~= "table" then
		return bad(FIELD.Approach)
	end
	local out: { [string]: { unknown } } = {}
	for _, row in v :: { unknown } do
		local t = if type(row) == "table" then row :: { [string]: unknown } else nil
		local station = if t ~= nil then stationOf(t[FIELD.Station]) else nil
		if t == nil or station == nil or type(t[FIELD.Points]) ~= "table" then
			return bad(FIELD.Approach)
		end
		out[station] = t[FIELD.Points] :: { unknown }
	end
	return out, nil
end

-- the yaw (radians from plan +x) from a to b, nil when the two share x and y
local function yawFrom(a: Point, b: Point): number?
	local dx, dy = b.x - a.x, b.y - a.y
	if dx == 0 and dy == 0 then
		return nil
	end
	return math.atan2(dy, dx)
end

-- a counter's facing: the way its approach ends at its stand
local function facingOf(station: string, stand: Point, points: { unknown }): (number?, string?)
	local from = xyz(points[math.max(1, #points - 1)])
	local yaw = if from ~= nil then yawFrom(from, stand) else nil
	if yaw == nil and #points > 1 then
		local last = xyz(points[#points])
		yaw = if last ~= nil then yawFrom(last, stand) else nil
	end
	if yaw == nil then
		return nil, REASON.NoFacing .. ": " .. station
	end
	return yaw, nil
end

local function countersOf(v: unknown, approach: { [string]: { unknown } }): ({ Raw }?, string?)
	if type(v) ~= "table" then
		return bad(FIELD.Counters)
	end
	local out: { Raw } = {}
	for _, row in v :: { unknown } do
		local t = if type(row) == "table" then row :: { [string]: unknown } else nil
		local station = if t ~= nil then stationOf(t[FIELD.Station]) else nil
		local stand = if t ~= nil then xyz(t[FIELD.Stand]) else nil
		if station == nil or stand == nil then
			return bad(FIELD.Counters)
		end
		local points = approach[station]
		if points == nil then
			return nil, REASON.NoApproach .. ": " .. station
		end
		local facing, why = facingOf(station, stand, points)
		if facing == nil then
			return nil, why
		end
		local counter: Raw = { [FIELD.Station] = station, [FIELD.Stand] = stand, [FIELD.Facing] = facing }
		table.insert(out, counter)
	end
	return out, nil
end

-- an exclusion { C, S, Yaw } as the plan-aligned box holding it
local function boxOf(v: unknown): { min: Point, max: Point }?
	local t = if type(v) == "table" then v :: { [string]: unknown } else nil
	local c = if t ~= nil then xyz(t[FIELD.C]) else nil
	local s = if t ~= nil then xyz(t[FIELD.S]) else nil
	local yaw = if t ~= nil then num(t[FIELD.Yaw]) else nil
	if c == nil or s == nil or yaw == nil then
		return nil
	end
	local cos, sin = math.abs(math.cos(math.rad(yaw))), math.abs(math.sin(math.rad(yaw)))
	local hx = (s.x * cos + s.y * sin) / HALVES
	local hy = (s.x * sin + s.y * cos) / HALVES
	local hz = s.z / HALVES
	return {
		min = { x = c.x - hx, y = c.y - hy, z = c.z - hz },
		max = { x = c.x + hx, y = c.y + hy, z = c.z + hz },
	}
end

local function floorOf(v: unknown): (Raw?, string?)
	if type(v) ~= "table" then
		return bad(FIELD.Floor)
	end
	local t = v :: { [string]: unknown }
	if type(t[FIELD.Exclusions]) ~= "table" then
		return bad(FIELD.Exclusions)
	end
	local boxes = {}
	for _, item in t[FIELD.Exclusions] :: { unknown } do
		local b = boxOf(item)
		if b == nil then
			return bad(FIELD.Exclusions)
		end
		table.insert(boxes, b)
	end
	return {
		[FIELD.Centre] = t[FIELD.Centre],
		[FIELD.InnerR] = t[FIELD.InnerR],
		[FIELD.OuterR] = t[FIELD.OuterR],
		[FIELD.Z] = t[FIELD.Z],
		[FIELD.Exclusions] = boxes,
	},
		nil
end

-- each gate record's position by its key
local function gatesByKey(gates: unknown): { [string]: { x: number, y: number } }?
	if type(gates) ~= "table" then
		return nil
	end
	local out: { [string]: { x: number, y: number } } = {}
	for _, row in gates :: { [unknown]: unknown } do
		local t = if type(row) == "table" then row :: { [string]: unknown } else nil
		local key = if t ~= nil then t[FIELD.Key] else nil
		local x = if t ~= nil then num(t[FIELD.X]) else nil
		local y = if t ~= nil then num(t[FIELD.Y]) else nil
		if type(key) ~= "string" or x == nil or y == nil then
			return nil
		end
		out[key] = { x = x, y = y }
	end
	return out
end

-- the gates the keys in v name, at height z
local function gatePoints(
	v: unknown,
	field: string,
	byKey: { [string]: { x: number, y: number } },
	z: number
): ({ Point }?, string?)
	if type(v) ~= "table" then
		return bad(field)
	end
	local out: { Point } = {}
	for _, key in v :: { unknown } do
		if type(key) ~= "string" then
			return bad(field)
		end
		local gate = byKey[key]
		if gate == nil then
			return nil, REASON.NoGate .. ": " .. key
		end
		table.insert(out, { x = gate.x, y = gate.y, z = z })
	end
	return out, nil
end

local function zoneOf(v: unknown): Raw?
	local t = if type(v) == "table" then v :: { [string]: unknown } else nil
	if t == nil or t[FIELD.Min] == nil or t[FIELD.Max] == nil then
		return nil
	end
	return { min = t[FIELD.Min], max = t[FIELD.Max] }
end

function VenueGeometry.fromPlan(spots: unknown, gates: unknown): (Raw?, string?)
	if type(spots) ~= "table" then
		return nil, VenueRun.Reason.NoGeometry
	end
	local t = spots :: { [string]: unknown }
	local approach, why = approachOf(t[FIELD.Approach])
	if approach == nil then
		return nil, why
	end
	local counters, whyCounters = countersOf(t[FIELD.Counters], approach)
	if counters == nil then
		return nil, whyCounters
	end
	local floor, whyFloor = floorOf(t[FIELD.Floor])
	if floor == nil then
		return nil, whyFloor
	end
	local z, byKey = num(floor[FIELD.Z]), gatesByKey(gates)
	if z == nil then
		return bad(FIELD.Z)
	elseif byKey == nil then
		return bad(FIELD.Entrances)
	end
	local entrances, whyIn = gatePoints(t[FIELD.Entrances], FIELD.Entrances, byKey, z)
	if entrances == nil then
		return nil, whyIn
	end
	local exits, whyOut = gatePoints(t[FIELD.Exits], FIELD.Exits, byKey, z)
	if exits == nil then
		return nil, whyOut
	end
	local zone = zoneOf(t[FIELD.Zone])
	if zone == nil then
		return bad(FIELD.Zone)
	end
	local out: Raw = {
		[FIELD.Counters] = counters,
		[FIELD.Approach] = approach,
		[FIELD.Floor] = floor,
		[FIELD.Entrances] = entrances,
		[FIELD.Exits] = exits,
		[FIELD.Zone] = zone,
	}
	return out, nil
end

local function radius(p: Point, centre: Point): number
	return math.sqrt((p.x - centre.x) ^ 2 + (p.y - centre.y) ^ 2)
end

function VenueGeometry.walk(djs: WalkEntry, geometry: VenueRun.Geometry): (Walk?, string?)
	if djs.Lane ~= nil and djs.Step ~= nil then
		return table.freeze({ Lane = djs.Lane, Step = djs.Step }), nil
	end
	local laneShare, stepShare = djs.LaneShare, djs.StepShare
	if laneShare == nil or stepShare == nil then
		return nil, REASON.NoWalk
	end
	local counters, centre = geometry.Counters, geometry.Floor.Centre
	if #counters == 0 then
		return nil, REASON.NoCounters
	end
	local standSum, startSum = 0, 0
	for _, counter in counters do
		local points = geometry.Approach[counter.Station]
		if points == nil or points[1] == nil then
			return nil, REASON.NoApproach .. ": " .. counter.Station
		end
		standSum += radius(counter.Stand, centre)
		startSum += radius(points[1], centre)
	end
	local standR, startR = standSum / #counters, startSum / #counters
	local lane = laneShare * (startR - standR)
	local step = stepShare * 2 * math.pi * (standR + lane) / #counters
	return table.freeze({ Lane = lane, Step = step }), nil
end

return table.freeze(VenueGeometry)
