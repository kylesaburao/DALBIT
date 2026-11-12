--!strict
-- MixPresence: which music zone a world point is in, for the DJ lines' presence (brief 61 items 70 to 72, 148.4 and 153.1;
-- docs/detail-notes/61/dj-workflow.md section 5 "Hall presence"). Pure Luau, no Roblox API: MixLineProbe reads the rooms the
-- Building's MusicRooms carries (BuildNames.MusicRooms) and hands them in with RoomAt's room test, so the server answers
-- with the rule each client's MusicRooms hears the music by:
--   the floor: the louder of the two floors' weights, the main floor's running from 0 at FloorLow to 1 at FloorHigh (the
--     listener's height) and the lower floor's the rest;
--   the zone: on that floor, the first zone whose rooms (its Room<i> rects) hold the point, else the floor's Rest zone.
-- A point outside the Building's box is in no zone, since MusicRooms' floors run on without end above and below.
--   MixPresence.building(world, plan) -> Box   the Building's box: the plate, from the lower floor's dance pit (Z_LOWER less
--       PIT_DEPTH) to the deck's top (Z_DECK_TOP), as ProfileAreas' HwaLower and HwaMain span it; world is Kit.world
--   MixPresence.zoneAt(rooms, inside, point) -> string?   the zone's name, nil outside the box or with no zone on the floor
-- Types: Point, Box, Zone, Rooms, Inside. ModuleScript at ServerScriptService.DalbitMix.MixPresence. Tested through
-- tests/mix_presence.luau.

export type Point = { X: number, Y: number, Z: number }
export type Box = { min: Point, max: Point }
-- a music zone: its name (Zone_<name>), its floor (a BuildNames.MusicRooms.Floors value), whether it is that floor's
-- Rest and its rooms
export type Zone = { name: string, floor: string, rest: boolean, rooms: { Rect } }
-- the rooms MusicRooms carries: its zones, its FloorLow and FloorHigh heights, the floors' names and the Building's box
export type Rooms = { zones: { Zone }, low: number, high: number, main: string, lower: string, box: Box }
-- RoomAt.inside: whether any of the rects holds the point
export type Inside = (rects: { Rect }, point: Vector3) -> boolean
export type Plan = { PLATE: number, Z_LOWER: number, PIT_DEPTH: number, Z_DECK_TOP: number }

local MixPresence = {}

function MixPresence.building(world: (x: number, y: number, z: number) -> Point, plan: Plan): Box
	local a = world(0, 0, plan.Z_LOWER - plan.PIT_DEPTH)
	local b = world(plan.PLATE, plan.PLATE, plan.Z_DECK_TOP)
	return {
		min = { X = math.min(a.X, b.X), Y = math.min(a.Y, b.Y), Z = math.min(a.Z, b.Z) },
		max = { X = math.max(a.X, b.X), Y = math.max(a.Y, b.Y), Z = math.max(a.Z, b.Z) },
	}
end

local function within(box: Box, p: Vector3): boolean
	local lo, hi = box.min, box.max
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

function MixPresence.zoneAt(rooms: Rooms, inside: Inside, point: Vector3): string?
	if not within(rooms.box, point) then
		return nil
	end
	local main = math.clamp((point.Y - rooms.low) / (rooms.high - rooms.low), 0, 1)
	local floor = if main >= 1 - main then rooms.main else rooms.lower
	local rest: string? = nil
	for _, zone in rooms.zones do
		if zone.floor == floor then
			if inside(zone.rooms, point) then
				return zone.name
			end
			if zone.rest then
				rest = zone.name
			end
		end
	end
	return rest
end

return table.freeze(MixPresence)
