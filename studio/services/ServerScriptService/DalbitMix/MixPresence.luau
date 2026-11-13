--!strict
-- MixPresence: which music zone a world point is in, for the DJ lines' presence (brief 61 items 70 to 72, 148.4 and 153.1;
-- docs/detail-notes/61/dj-workflow.md section 5 "Hall presence"). Pure Luau, no Roblox API: MixLineProbe reads the rooms the
-- Building's MusicRooms carries (BuildNames.MusicRooms) and hands them in with RoomAt's room test, so the server answers
-- with the rule each client's MusicRooms hears the music by:
--   the floor: the louder of the two floors' weights, the main floor's running from 0 at FloorLow to 1 at FloorHigh (the
--     listener's height) and the lower floor's the rest;
--   the zone: on that floor, the first zone whose rooms (its Room<i> and RoomSize<i> boxes, on the Building's frame) hold
--     the point, else the floor's Rest zone.
-- A point outside the Building's box is in no zone, since MusicRooms' floors run on without end above and below.
--   MixPresence.building(toPlate, plan) -> Box   the Building's box, a plate region: the plate (x and y 0 to PLATE), from
--       the lower floor's dance pit (Z_LOWER less PIT_DEPTH) to the deck's top (Z_DECK_TOP), as ProfileAreas' HwaLower and
--       HwaMain span it; toPlate takes a world point to its plate x, y and z (BuildingFrame.toPlate in Kit.Building), so
--       the test holds on a turned frame: the point is taken to the plate once and tested there
--   MixPresence.zoneAt(rooms, inside, point) -> string?   the zone's name, nil outside the box or with no zone on the floor
-- Types: Point, Plate, ToPlate, Box, Room, Zone, Rooms, Inside, ReadRooms. ModuleScript at
-- ServerScriptService.DalbitMix.MixPresence. Tested through tests/mix_presence.luau.

export type Point = { X: number, Y: number, Z: number }
-- a plate point (x east, y north, z up) and a world point's plate point
export type Plate = { x: number, y: number, z: number }
export type ToPlate = (p: Vector3) -> (number, number, number)
export type Box = { min: Plate, max: Plate, toPlate: ToPlate }
-- a room: its centre and axes, and its size along them (RoomAt's Box)
export type Room = { cframe: CFrame, size: Vector3 }
-- a music zone: its name (Zone_<name>), its floor (a BuildNames.MusicRooms.Floors value), whether it is that floor's
-- Rest and its rooms
export type Zone = { name: string, floor: string, rest: boolean, rooms: { Room } }
-- the rooms MusicRooms carries: its zones, its FloorLow and FloorHigh heights, the floors' names and the Building's box
export type Rooms = { zones: { Zone }, low: number, high: number, main: string, lower: string, box: Box }
-- RoomAt.inside: whether any of the rooms holds the point
export type Inside = (rooms: { Room }, point: Vector3) -> boolean
-- RoomAt.rooms: a zone's rooms from its attributes (get reads one), by the room and size prefixes
export type ReadRooms = (get: (name: string) -> unknown, roomPrefix: string, sizePrefix: string) -> { Room }
export type Plan = { PLATE: number, Z_LOWER: number, PIT_DEPTH: number, Z_DECK_TOP: number }

local MixPresence = {}

function MixPresence.building(toPlate: ToPlate, plan: Plan): Box
	return {
		min = { x = 0, y = 0, z = plan.Z_LOWER - plan.PIT_DEPTH },
		max = { x = plan.PLATE, y = plan.PLATE, z = plan.Z_DECK_TOP },
		toPlate = toPlate,
	}
end

local function within(box: Box, p: Vector3): boolean
	local x, y, z = box.toPlate(p)
	local lo, hi = box.min, box.max
	return x >= lo.x and x <= hi.x and y >= lo.y and y <= hi.y and z >= lo.z and z <= hi.z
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
