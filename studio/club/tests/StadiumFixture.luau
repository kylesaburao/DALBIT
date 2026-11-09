--!strict
-- A synthetic stadium venue for the club's offline tests (brief 42 answer 39 item 8), in the venue fields' agreed
-- shapes: `venue`, shaped as a Kit.ShowVenues entry (Id, Zone, Lists, Names, Crowd, Djs, Geometry, Beat), and
-- `plan`, shaped as the venue's plan geometry (Sets, Walk, Floor, Entrances, Exits, Zone). Every value is the
-- fixture's own test value (the stadium's shape, not Kit's or SeoulPlan's numbers), so the expectations of the tests
-- that read it don't move when Kit or the plan is tuned. Points are plan points { x, y, z }: x and y horizontal, z the
-- height.
--   StadiumFixture.venue      the Kit.ShowVenues-shaped entry, id "hanmadang"
--   StadiumFixture.plan       the plan-shaped geometry
--   StadiumFixture.planRoot   a plan module's table holding plan at venue.Geometry.Path
--   StadiumFixture.sound      a Kit.Sound-shaped table: the zone's playlist (its player) and the Lists' playlist
--   StadiumFixture.ROTATION   the rotation names (Kit.ShowVenueRotation's shape) the venue's Djs.Rotation uses
--   StadiumFixture.TRACKS     the two ECLIPSE track keys its Lists play, both with Show/TrackData analyses
--   StadiumFixture.LIST       the Kit.Sound.Playlists key that holds them (its Lists.Club)
-- Not a suite: the tests that require it name their own run commands.
local TrackData = require("../client/Show/TrackData")

export type Point = { x: number, y: number, z: number }
export type Box = { min: Point, max: Point }
export type DjSet = { Id: string, Set: number, Facing: number, Stands: { Point } }
export type Band = { R0: number, R1: number, Via: number }
export type Floor = { Centre: Point, InnerR: number, OuterR: number, Z: number, Exclusions: { Box } }
export type Counts = { Low: number, Night: number, Full: number }
export type Shake = { Club: number, Pit: number, Rim: number }
export type Crowd = {
	Runner: boolean,
	Looks: string,
	Counts: Counts,
	ArriveRate: number,
	LeaveRate: number,
	StartDancing: number,
	Shake: Shake,
}
export type Cast = { Headliner: string, Hype: { string } }
export type Rotation = { Kind: string, Every: number | string }
export type Djs = {
	Cast: Cast,
	OnStage: number?,
	Rotation: Rotation,
	Lane: number,
	Step: number,
	Run: { number },
	DropMove: string,
	Runner: boolean,
}
export type EventNames = { folder: string, event: string, count: string }
export type Names = { Crowd: string, Event: EventNames, InVenue: string, Config: string? }
export type Geometry = { Plan: string, Path: { string } }
export type Beat = {
	Shake: boolean,
	Djs: boolean,
	Dancers: boolean,
	Npcs: boolean,
	EnergyStep: number,
	MaxLate: number,
}
export type Venue = {
	Id: string,
	Zone: string,
	Lists: { Club: string, Hard: string? },
	Names: Names,
	Crowd: Crowd,
	Djs: Djs,
	Geometry: Geometry,
	Beat: Beat,
}
export type Plan = {
	Sets: { DjSet },
	Walk: Band,
	Floor: Floor,
	Entrances: { Point },
	Exits: { Point },
	Zone: Box,
}

local MODULE = "StadiumFixture"

local ID = "hanmadang"
local ZONE = "Hanmadang"
local LIST = "HanmadangClub"
local PLAYER = "MusicHanmadang" -- the zone's player, its playlist's first key
local ROTATION = table.freeze({ Handover = "handover", Set = "set", Track = "track" })
-- the plan module and the path to the crowd geometry in it
local PLAN_MODULE, PLAN_PATH = "StadiumPlan", table.freeze({ "Production", "Spots" })
local TRACKS = table.freeze({ "EclipseDarkTechno", "EclipseTechnoPulse" })
for _, key in TRACKS do
	assert(TrackData[key] ~= nil, MODULE .. ": no TrackData for " .. key)
end

local TURN = 2 * math.pi
-- the floor's centre, off the origin so a reader that forgets it is caught
local CENTRE_X, CENTRE_Y = 40, -12
local FLOOR_Z = 0
-- the DJ sets: two half a turn apart on a 39-stud-diameter stand ring on the stage platform, at its height, the main set
-- (west, bearing pi) first, each with 4 stands STAND_GAP studs apart round the ring; the walk band WALK_HALF either side
-- of the ring
local SET_BEARINGS = table.freeze({ math.pi, 0 })
local STANDS = 4
local STAND_R = 39 / 2
local STAND_Z = 8.3
local STAND_GAP = 4
local WALK_HALF = 3
local WALK_VIA = math.pi / 2 -- radians from plan +x: the walk between the sets passes north
-- the dance floor: an annulus from the platform's edge to the rim, with 8 compound boxes of 27 x 33 studs round it
local INNER_R, OUTER_R = 25, 223
local BOXES, BOX_W, BOX_D, BOX_R = 8, 27, 33, 120
local ENTRANCES, EXITS, GATE_R = 4, 12, 230
-- the in-venue box: the rim's gates and the platform's height inside it
local ZONE_HALF, ZONE_BELOW, ZONE_ABOVE = 240, -10, 60

local function pt(x: number, y: number, z: number): Point
	return table.freeze({ x = x, y = y, z = z })
end

-- n points round the centre at radius r and height z, from plan +x anticlockwise
local function around(n: number, r: number, z: number): { Point }
	local out: { Point } = {}
	for k = 0, n - 1 do
		local a = k * TURN / n
		table.insert(out, pt(CENTRE_X + r * math.cos(a), CENTRE_Y + r * math.sin(a), z))
	end
	return table.freeze(out)
end

-- each set's stands left to right as its DJs face (radially out, Facing the outward direction's yaw in plan, radians
-- from +x): from its left (anticlockwise) end to its right
local sets: { DjSet } = {}
for n, bearing in SET_BEARINGS do
	local stands: { Point } = {}
	for i = 1, STANDS do
		local a = bearing + ((STANDS + 1) / 2 - i) * STAND_GAP / STAND_R
		table.insert(stands, pt(CENTRE_X + STAND_R * math.cos(a), CENTRE_Y + STAND_R * math.sin(a), STAND_Z))
	end
	table.insert(sets, table.freeze({ Id = "dj_set." .. n, Set = n, Facing = bearing, Stands = table.freeze(stands) }))
end

local exclusions: { Box } = {}
for _, c in around(BOXES, BOX_R, FLOOR_Z) do
	table.insert(
		exclusions,
		table.freeze({
			min = pt(c.x - BOX_W / 2, c.y - BOX_D / 2, FLOOR_Z),
			max = pt(c.x + BOX_W / 2, c.y + BOX_D / 2, FLOOR_Z),
		})
	)
end

local plan: Plan = table.freeze({
	Sets = table.freeze(sets),
	Walk = table.freeze({ R0 = STAND_R - WALK_HALF, R1 = STAND_R + WALK_HALF, Via = WALK_VIA }),
	Floor = table.freeze({
		Centre = pt(CENTRE_X, CENTRE_Y, FLOOR_Z),
		InnerR = INNER_R,
		OuterR = OUTER_R,
		Z = FLOOR_Z,
		Exclusions = table.freeze(exclusions),
	}),
	Entrances = around(ENTRANCES, GATE_R, FLOOR_Z),
	Exits = around(EXITS, GATE_R, FLOOR_Z),
	Zone = table.freeze({
		min = pt(CENTRE_X - ZONE_HALF, CENTRE_Y - ZONE_HALF, FLOOR_Z + ZONE_BELOW),
		max = pt(CENTRE_X + ZONE_HALF, CENTRE_Y + ZONE_HALF, FLOOR_Z + ZONE_ABOVE),
	}),
})

local venue: Venue = table.freeze({
	Id = ID,
	Zone = ZONE,
	Lists = table.freeze({ Club = LIST }),
	Names = table.freeze({
		Crowd = "HanmadangCrowd",
		Event = table.freeze({ folder = "HanmadangShow", event = "Event", count = "EventDancers" }),
		InVenue = "InHanmadang",
		Config = "HanmadangLife",
	}),
	Crowd = table.freeze({
		Runner = true,
		Looks = "StadiumLooks",
		Counts = table.freeze({ Low = 60, Night = 90, Full = 120 }),
		ArriveRate = 4,
		LeaveRate = 6,
		StartDancing = 1.5,
		Shake = table.freeze({ Club = 0.6, Pit = 0.4, Rim = 0.15 }),
	}),
	Djs = table.freeze({
		Cast = table.freeze({
			Headliner = "Headliner",
			Hype = table.freeze({ "HypeA", "HypeB", "HypeC", "HypeD", "HypeE", "HypeF" }),
		}),
		OnStage = 4,
		Rotation = table.freeze({ Kind = ROTATION.Set, Every = ROTATION.Track }),
		Lane = -3,
		Step = 2,
		Run = table.freeze({ 1, 4 }),
		DropMove = "Jump",
		Runner = true,
	}),
	Geometry = table.freeze({ Plan = PLAN_MODULE, Path = PLAN_PATH }),
	-- the six beat keys, every consumer's switch on for the tests
	Beat = table.freeze({
		Shake = true,
		Djs = true,
		Dancers = true,
		Npcs = true,
		EnergyStep = 0.2,
		MaxLate = 0.5,
	}),
})

local planRoot = table.freeze({ [PLAN_PATH[1]] = table.freeze({ [PLAN_PATH[2]] = plan }) })

local sound: { Playlists: { [string]: { string } }, Party: { [string]: { string } } } = table.freeze({
	Playlists = table.freeze({ [ZONE] = table.freeze({ PLAYER }), [LIST] = TRACKS }),
	Party = table.freeze({}),
})

return table.freeze({
	venue = venue,
	plan = plan,
	planRoot = planRoot,
	sound = sound,
	ROTATION = ROTATION,
	TRACKS = TRACKS,
	LIST = LIST,
})
