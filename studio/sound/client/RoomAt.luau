--!strict
-- Whether a position is in a music zone's room (brief 61, docs/detail-notes/61/dj-workflow.md section 5 "Hall presence"):
-- the room test MusicRooms makes, over a zone's rooms. Room i is two attributes on its Zone_<zone> ObjectValue under the
-- Building's MusicRooms script (BuildNames.MusicRooms, the index from 1; the Build stamps them with Build/OnFrame.luau's
-- box): RoomPrefix .. i, a CFrame at the room's footprint's centre with its axes, on the Building's frame, so a turned
-- Building's rooms turn with it; and RoomSizePrefix .. i, a Vector3 of the room's width along that CFrame's X and its
-- depth along its Z. A room holds a position whose offset in the room's own axes (cframe:PointToObjectSpace) is within
-- half the width along X and half the depth along Z, edges included; height is not tested. Pure Luau: it only reads the
-- values handed in, so the server's DJ line (DalbitMix's hall presence), MusicRooms and the offline tests
-- (studio/sound/tests/roomat.luau) share one rule.
--   RoomAt.rooms(get, roomPrefix, sizePrefix) -> { Box }   a zone's rooms from its attributes (get(name) reads one), from
--                                                          1 up to the first index missing either attribute
--   RoomAt.inside(rooms, position) -> boolean   whether any of the rooms holds the position
--   RoomAt.room(rooms, position) -> number?     the index of the first room that holds it, nil when none does
-- Types: Box. ModuleScript at ReplicatedStorage.DalbitSound.RoomAt. Mirror of studio/sound/client/RoomAt.luau in the
-- project folder.

-- a room: its centre and axes, and its size along them
export type Box = { cframe: CFrame, size: Vector3 }

local RoomAt = {}

local function holds(r: Box, p: Vector3): boolean
	local q = r.cframe:PointToObjectSpace(p)
	return math.abs(q.X) <= r.size.X / 2 and math.abs(q.Z) <= r.size.Z / 2
end

function RoomAt.rooms(get: (name: string) -> unknown, roomPrefix: string, sizePrefix: string): { Box }
	local rooms: { Box } = {}
	local i = 1
	local cf, size = get(roomPrefix .. i), get(sizePrefix .. i)
	while cf ~= nil and size ~= nil do
		table.insert(rooms, { cframe = cf :: CFrame, size = size :: Vector3 })
		i += 1
		cf, size = get(roomPrefix .. i), get(sizePrefix .. i)
	end
	return rooms
end

function RoomAt.room(rooms: { Box }, position: Vector3): number?
	for i, r in rooms do
		if holds(r, position) then
			return i
		end
	end
	return nil
end

function RoomAt.inside(rooms: { Box }, position: Vector3): boolean
	return RoomAt.room(rooms, position) ~= nil
end

return table.freeze(RoomAt)
