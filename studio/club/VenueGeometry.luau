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
--       --   Sets, the DJ sets in order (the main set first) { Id, Set, Facing, Stands }: Id and Set as given, Facing
--       --     (plan yaw degrees, the way its DJs face) in radians from plan +x, Stands (left to right as the DJs face)
--       --     as given
--       --   Walk { R0, R1, Via }: the DJs' walk band, radii about the floor's Centre, as given, and Via (plan yaw
--       --     degrees, the side the walk between two sets passes) in radians from plan +x
--       --   Floor { Centre, InnerR, OuterR, Z, Exclusions }: as given, each exclusion { C, S, Yaw } (centre, size, yaw in
--       --     degrees) as the plan-aligned box { min, max } holding it (a turned box's bounding box)
--       --   Entrances and Exits, lists of gate keys: each key's gate in gates (records { key, x, y }), at the floor's Z
--       --   Zone { Min, Max }: { min, max }
--   VenueGeometry.walk(djs, geometry) -> (Walk?, string?)
--       -- the DJs' walk (DjRotation.PathCfg's Lane and Step): djs.Lane and djs.Step when the entry gives both, else
--       -- derived from its shares over geometry (VenueRun.geometry's):
--       --   standR, the sets' Stands' mean distance from the floor's Centre (plan x and y);
--       --   Lane = Walk.R0 + LaneShare * (Walk.R1 - Walk.R0) - standR, the lane's offset from the stands' radius
--       --     (negative toward the centre): LaneShare across the walk band;
--       --   Step = StepShare * the mean flat gap between a set's neighbouring Stands.
--       -- nil and the reason when the entry gives neither, or the geometry gives no set with two stands
--   VenueGeometry.Reason.<r>   -- the reasons: BadField (with the field's name), NoGate (with the key), NoWalk, NoStands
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
	NoWalk = "the entry's Djs give neither Lane and Step nor LaneShare and StepShare",
	NoStands = "no DJ set has two stands",
})
local REASON = VenueGeometry.Reason

-- the plan shape's fields, each name written once
local FIELD = table.freeze({
	Sets = "Sets",
	Id = "Id",
	Set = "Set",
	Facing = "Facing",
	Stands = "Stands",
	Walk = "Walk",
	R0 = "R0",
	R1 = "R1",
	Via = "Via",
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

-- one set's Stands as plan points, nil when any is not one
local function standsOf(v: unknown): { Point }?
	if type(v) ~= "table" then
		return nil
	end
	local out: { Point } = {}
	for _, item in v :: { unknown } do
		local p = xyz(item)
		if p == nil then
			return nil
		end
		table.insert(out, p)
	end
	return out
end

-- the sets in order, each Facing in radians
local function setsOf(v: unknown): ({ Raw }?, string?)
	if type(v) ~= "table" then
		return bad(FIELD.Sets)
	end
	local out: { Raw } = {}
	for _, row in v :: { unknown } do
		local t = if type(row) == "table" then row :: { [string]: unknown } else nil
		local id = if t ~= nil then t[FIELD.Id] else nil
		local set = if t ~= nil then num(t[FIELD.Set]) else nil
		local facing = if t ~= nil then num(t[FIELD.Facing]) else nil
		local stands = if t ~= nil then standsOf(t[FIELD.Stands]) else nil
		if type(id) ~= "string" or set == nil or facing == nil or stands == nil then
			return bad(FIELD.Sets)
		end
		local entry: Raw = {
			[FIELD.Id] = id,
			[FIELD.Set] = set,
			[FIELD.Facing] = math.rad(facing),
			[FIELD.Stands] = stands,
		}
		table.insert(out, entry)
	end
	return out, nil
end

-- the walk band { R0, R1, Via }, Via in radians
local function walkOf(v: unknown): Raw?
	local t = if type(v) == "table" then v :: { [string]: unknown } else nil
	local r0 = if t ~= nil then num(t[FIELD.R0]) else nil
	local r1 = if t ~= nil then num(t[FIELD.R1]) else nil
	local via = if t ~= nil then num(t[FIELD.Via]) else nil
	if r0 == nil or r1 == nil or via == nil then
		return nil
	end
	local band: Raw = { [FIELD.R0] = r0, [FIELD.R1] = r1, [FIELD.Via] = math.rad(via) }
	return band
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
	local sets, whySets = setsOf(t[FIELD.Sets])
	if sets == nil then
		return nil, whySets
	end
	local walk = walkOf(t[FIELD.Walk])
	if walk == nil then
		return bad(FIELD.Walk)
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
		[FIELD.Sets] = sets,
		[FIELD.Walk] = walk,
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

-- the mean flat gap between each set's neighbouring Stands, nil when no set has two
local function standGap(sets: { VenueRun.DjSet }): number?
	local sum, pairs = 0, 0
	for _, set in sets do
		for i = 2, #set.Stands do
			local a, b = set.Stands[i - 1], set.Stands[i]
			sum += math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
			pairs += 1
		end
	end
	return if pairs > 0 then sum / pairs else nil
end

function VenueGeometry.walk(djs: WalkEntry, geometry: VenueRun.Geometry): (Walk?, string?)
	if djs.Lane ~= nil and djs.Step ~= nil then
		return table.freeze({ Lane = djs.Lane, Step = djs.Step }), nil
	end
	local laneShare, stepShare = djs.LaneShare, djs.StepShare
	if laneShare == nil or stepShare == nil then
		return nil, REASON.NoWalk
	end
	local gap = standGap(geometry.Sets)
	if gap == nil then
		return nil, REASON.NoStands
	end
	local centre, band = geometry.Floor.Centre, geometry.Walk
	local standSum, stands = 0, 0
	for _, set in geometry.Sets do
		for _, p in set.Stands do
			standSum += radius(p, centre)
			stands += 1
		end
	end
	local lane = band.R0 + laneShare * (band.R1 - band.R0) - standSum / stands
	return table.freeze({ Lane = lane, Step = stepShare * gap }), nil
end

return table.freeze(VenueGeometry)
