--!strict
-- A show venue's crowd and DJ runners' data (brief 42 answer 39 item 8): what VenueCrowd.new and VenueDjs.new need for
-- one venue, made from its Kit.ShowVenues entry and its plan's crowd geometry, less the runtime's signals and
-- adapters. Pure: no Roblox API, no Kit, no state; the caller passes the entry, the geometry table found in the
-- venue's plan, the spots' grid values and KeyedRandom, so the offline test (studio/club/tests/venuerun.luau) builds
-- both runners' data from the synthetic stadium (StadiumFixture).
--
--   VenueRun.crowdSeed(id, keyed) -> number
--       -- the venue's crowd seed: keyed.hash({ id }), so every venue's arrivals draw their entrances from its id alone
--       -- (VenueDjs seeds its rotation with the id itself)
--   VenueRun.extraCounts(counts, fixed) -> Counts
--       -- counts with the fixed cast taken out at each level (at least 0): what a crowd runner adds to a fixed cast
--       -- (ECLIPSE's 16 stay its own; the runner holds the event dancers at Night and Full)
--   VenueRun.castOn(runnerOn, level, off) -> boolean
--       -- whether a fixed cast is in the club: always while the venue's Crowd.Runner is off (today's cast at every
--       -- level); with it on, at every level but off (Kit.ShowCrowd.Level.Off; an unset level is Low)
--   VenueRun.find(root, path) -> unknown
--       -- the value at path (a list of keys) in root, or nil where a key is missing or a step is not a table
--   VenueRun.geometry(raw, base) -> (Geometry?, string?)
--       -- the venue's crowd geometry read from the plan's table raw (the venue fields' shape: Sets { Id, Set, Facing
--       -- (radians), Stands }, Walk { R0, R1 }, Floor, Entrances, Exits, Zone; a point is { x = , y = , z = } or a list
--       -- of three numbers), every z raised by base (the plan's own height, 0 when its z are absolute); nil and the
--       -- reason when a field is missing or malformed
--   VenueRun.cast(names, looks, nameOf) -> (Cast?, { string })
--       -- the DJs' cast from the entry's Djs.Cast of look names ({ Headliner, Hype }) resolved in looks (the venue's
--       -- look data module's DJ_LOOKS) by nameOf(look); the names not found (each to warn once); nil with no headliner
--       -- (a hype DJ not found is left out)
--   VenueRun.crowd(o) -> (CrowdData?, string?)
--       -- VenueCrowd.new's venue data: id, counts (the entry's Crowd.Counts), flow (its ArriveRate and LeaveRate),
--       -- spots (VenueCrowd.spots over the geometry's Floor, by the entry's Crowd.Spread for its Full count when it has
--       -- one, or o.spots when given), entrances, exits and seed (crowdSeed); nil and the reason when it has no spots,
--       -- entrances or exits
--   VenueRun.djs(o) -> (DjData?, string?)
--       -- VenueDjs.new's venue data: id, sets (the geometry's, in order), centre (its Floor.Centre), djs (the entry's
--       -- Djs with the cast, its WalkVia in radians), lists, dropMove (Djs.DropMove), rotation (Kit.ShowVenueRotation);
--       -- nil and the reason when the entry's Djs lack Lane, Step, DropMove, Run or WalkVia
--   VenueRun.Reason.<r>   -- the reasons: NoGeometry, BadField (with the field's name), NoSpots, NoEntrance,
--                         -- NoExit, NoDjValues
-- Mirror of studio/club/VenueRun.luau in the project folder.

local VenueCrowd = require("./VenueCrowd")
local VenueDjs = require("./VenueDjs")

local VenueRun = {}

export type Point = VenueCrowd.Point
export type Counts = VenueCrowd.Counts
export type Box = { min: Point, max: Point }
export type Floor = VenueCrowd.Floor
export type DjSet = VenueDjs.DjSet
export type Band = VenueDjs.Band
export type Geometry = {
	Sets: { DjSet },
	Walk: Band,
	Floor: Floor,
	Entrances: { Point },
	Exits: { Point },
	Zone: Box,
}
export type Cast<Look> = VenueDjs.Cast<Look>
-- the entry's cast: look names, the headliner first
export type CastNames = { Headliner: string, Hype: { string } }
-- the parts of a Kit.ShowVenues entry the runners read
export type CrowdEntry = {
	Counts: Counts,
	ArriveRate: number,
	LeaveRate: number,
	Spread: VenueCrowd.Spread?,
}
export type DjsEntry = {
	Rotation: VenueDjs.Rotation,
	OnStage: number?,
	Lane: number?,
	Step: number?,
	DropMove: string?,
	Run: { number }?,
	WalkVia: number?, -- plan yaw degrees
}
export type Keyed = { hash: (fields: { string }) -> number, unit: (fields: { string }) -> number }
export type CrowdOpts = {
	id: string,
	crowd: CrowdEntry,
	geometry: Geometry?,
	spots: { Point }?,
	entrances: { Point }?,
	exits: { Point }?,
	spacing: number,
	inset: number,
	keyed: Keyed,
	warn: VenueCrowd.Warner,
}
export type CrowdData = {
	id: string,
	counts: Counts,
	flow: { ArriveRate: number, LeaveRate: number },
	spots: { Point },
	entrances: { Point },
	exits: { Point },
	seed: number,
}
export type DjOpts<Look> = {
	id: string,
	djs: DjsEntry,
	geometry: Geometry,
	cast: Cast<Look>,
	lists: { { string } },
	rotation: VenueDjs.RotationNames,
}
export type DjData<Look> = {
	id: string,
	sets: { DjSet },
	centre: Point,
	djs: VenueDjs.Djs<Look>,
	lists: { { string } },
	dropMove: string,
	rotation: VenueDjs.RotationNames,
}

VenueRun.Reason = table.freeze({
	NoGeometry = "the venue's plan has no crowd geometry at the entry's path",
	BadField = "a crowd geometry field is missing or malformed",
	NoSpots = "no dancing spots",
	NoEntrance = "no entrances",
	NoExit = "no exits",
	NoDjValues = "the entry's Djs lack Lane, Step, DropMove, Run or WalkVia",
})
local REASON = VenueRun.Reason

-- the geometry's fields, each name written once
local FIELD = table.freeze({
	Sets = "Sets",
	Walk = "Walk",
	Floor = "Floor",
	Entrances = "Entrances",
	Exits = "Exits",
	Zone = "Zone",
	Centre = "Centre",
	Exclusions = "Exclusions",
})

-- a list point's components, in order
local X, Y, Z = 1, 2, 3

function VenueRun.crowdSeed(id: string, keyed: Keyed): number
	return keyed.hash({ id })
end

function VenueRun.extraCounts(counts: Counts, fixed: number): Counts
	return table.freeze({
		Low = math.max(0, counts.Low - fixed),
		Night = math.max(0, counts.Night - fixed),
		Full = math.max(0, counts.Full - fixed),
	})
end

function VenueRun.castOn(runnerOn: boolean, level: string?, off: string): boolean
	return not runnerOn or level ~= off
end

function VenueRun.find(root: unknown, path: { string }): unknown
	local at = root
	for _, key in path do
		if type(at) ~= "table" then
			return nil
		end
		at = (at :: { [string]: unknown })[key]
	end
	return at
end

local function num(v: unknown): number?
	return if type(v) == "number" then v else nil
end

local function point(v: unknown, base: number): Point?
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
	return table.freeze({ x = x, y = y, z = z + base })
end

local function points(v: unknown, base: number): { Point }?
	if type(v) ~= "table" then
		return nil
	end
	local out: { Point } = {}
	for _, item in v :: { unknown } do
		local p = point(item, base)
		if p == nil then
			return nil
		end
		table.insert(out, p)
	end
	return table.freeze(out)
end

local function box(v: unknown, base: number): Box?
	if type(v) ~= "table" then
		return nil
	end
	local t = v :: { [string]: unknown }
	local lo, hi = point(t.min, base), point(t.max, base)
	if lo == nil or hi == nil then
		return nil
	end
	return table.freeze({ min = lo, max = hi })
end

local function sets(v: unknown, base: number): { DjSet }?
	if type(v) ~= "table" then
		return nil
	end
	local out: { DjSet } = {}
	for _, item in v :: { unknown } do
		if type(item) ~= "table" then
			return nil
		end
		local t = item :: { [string]: unknown }
		local set, facing, stands = num(t.Set), num(t.Facing), points(t.Stands, base)
		if type(t.Id) ~= "string" or set == nil or facing == nil or stands == nil then
			return nil
		end
		table.insert(out, table.freeze({ Id = t.Id :: string, Set = set, Facing = facing, Stands = stands }))
	end
	return table.freeze(out)
end

local function band(v: unknown): Band?
	if type(v) ~= "table" then
		return nil
	end
	local t = v :: { [string]: unknown }
	local r0, r1 = num(t.R0), num(t.R1)
	if r0 == nil or r1 == nil then
		return nil
	end
	return table.freeze({ R0 = r0, R1 = r1 })
end

local function floor(v: unknown, base: number): (Floor?, string?)
	if type(v) ~= "table" then
		return nil, FIELD.Floor
	end
	local t = v :: { [string]: unknown }
	local centre = point(t.Centre, base)
	if centre == nil then
		return nil, FIELD.Centre
	end
	local inner, outer, z = num(t.InnerR), num(t.OuterR), num(t.Z)
	if inner == nil or outer == nil or z == nil or type(t.Exclusions) ~= "table" then
		return nil, FIELD.Floor
	end
	local boxes: { Box } = {}
	for _, item in t.Exclusions :: { unknown } do
		local b = box(item, base)
		if b == nil then
			return nil, FIELD.Exclusions
		end
		table.insert(boxes, b)
	end
	return table.freeze({
		Centre = centre,
		InnerR = inner,
		OuterR = outer,
		Z = z + base,
		Exclusions = table.freeze(boxes),
	}),
		nil
end

local function bad(field: string): (nil, string)
	return nil, REASON.BadField .. ": " .. field
end

function VenueRun.geometry(raw: unknown, base: number): (Geometry?, string?)
	if type(raw) ~= "table" then
		return nil, REASON.NoGeometry
	end
	local t = raw :: { [string]: unknown }
	local ss = sets(t.Sets, base)
	if ss == nil then
		return bad(FIELD.Sets)
	end
	local walk = band(t.Walk)
	if walk == nil then
		return bad(FIELD.Walk)
	end
	local fl, which = floor(t.Floor, base)
	if fl == nil then
		return bad(tostring(which))
	end
	local ins, outs, zone = points(t.Entrances, base), points(t.Exits, base), box(t.Zone, base)
	if ins == nil then
		return bad(FIELD.Entrances)
	elseif outs == nil then
		return bad(FIELD.Exits)
	elseif zone == nil then
		return bad(FIELD.Zone)
	end
	return table.freeze({
		Sets = ss,
		Walk = walk,
		Floor = fl,
		Entrances = ins,
		Exits = outs,
		Zone = zone,
	}),
		nil
end

function VenueRun.cast<Look>(names: CastNames, looks: { Look }, nameOf: (Look) -> string): (Cast<Look>?, { string })
	local byName: { [string]: Look } = {}
	for _, look in looks do
		byName[nameOf(look)] = look
	end
	local missing: { string } = {}
	local headliner = byName[names.Headliner]
	if headliner == nil then
		table.insert(missing, names.Headliner)
	end
	local hype: { Look } = {}
	for _, name in names.Hype do
		local look = byName[name]
		if look == nil then
			table.insert(missing, name)
		else
			table.insert(hype, look)
		end
	end
	if headliner == nil then
		return nil, missing
	end
	return table.freeze({ Headliner = headliner, Hype = table.freeze(hype) }), missing
end

function VenueRun.crowd(o: CrowdOpts): (CrowdData?, string?)
	local geo = o.geometry
	local values = o.crowd.Spread
	local spots = VenueCrowd.spots({
		spots = o.spots,
		floor = if geo ~= nil then geo.Floor else nil,
		spacing = o.spacing,
		inset = o.inset,
		spread = if values ~= nil
			then { values = values, count = o.crowd.Counts.Full, inset = o.inset, key = o.id, unit = o.keyed.unit }
			else nil,
	}, o.warn)
	local entrances = if o.entrances ~= nil then o.entrances elseif geo ~= nil then geo.Entrances else {}
	local exits = if o.exits ~= nil then o.exits elseif geo ~= nil then geo.Exits else {}
	if #spots == 0 then
		return nil, REASON.NoSpots
	elseif #entrances == 0 then
		return nil, REASON.NoEntrance
	elseif #exits == 0 then
		return nil, REASON.NoExit
	end
	return table.freeze({
		id = o.id,
		counts = o.crowd.Counts,
		flow = table.freeze({ ArriveRate = o.crowd.ArriveRate, LeaveRate = o.crowd.LeaveRate }),
		spots = spots,
		entrances = entrances,
		exits = exits,
		seed = VenueRun.crowdSeed(o.id, o.keyed),
	}),
		nil
end

function VenueRun.djs<Look>(o: DjOpts<Look>): (DjData<Look>?, string?)
	local d = o.djs
	local lane, step, dropMove, run, via = d.Lane, d.Step, d.DropMove, d.Run, d.WalkVia
	if lane == nil or step == nil or dropMove == nil or run == nil or via == nil then
		return nil, REASON.NoDjValues
	end
	return table.freeze({
		id = o.id,
		sets = o.geometry.Sets,
		centre = o.geometry.Floor.Centre,
		djs = table.freeze({
			Cast = o.cast,
			OnStage = d.OnStage,
			Rotation = d.Rotation,
			Lane = lane,
			Step = step,
			Run = run,
			WalkVia = math.rad(via),
		}),
		lists = o.lists,
		dropMove = dropMove,
		rotation = o.rotation,
	}),
		nil
end

return table.freeze(VenueRun)
