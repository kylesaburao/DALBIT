--!strict
-- Whether a position is in a music zone's room (brief 61, docs/detail-notes/61/dj-workflow.md section 5 "Hall presence"):
-- the room test MusicRooms makes, over a zone's rooms, the Rect attributes Room<i> (BuildNames.MusicRooms.RoomPrefix and
-- the index from 1) on its Zone_<zone> ObjectValue under the Building's MusicRooms script. A rect holds world X from
-- Min.X to Max.X and world Z from Min.Y to Max.Y, edges included; height is not tested. Pure Luau: it only reads the
-- values handed in, so the server's DJ line (DalbitMix's hall presence), MusicRooms and the offline tests
-- (studio/sound/tests/roomat.luau) share one rule.
--   RoomAt.inside(rects, position) -> boolean   whether any of the rects holds the position
--   RoomAt.room(rects, position) -> number?     the index of the first rect that holds it, nil when none does
-- ModuleScript at ReplicatedStorage.DalbitSound.RoomAt. Mirror of studio/sound/client/RoomAt.luau in the project folder.
local RoomAt = {}

local function holds(r: Rect, p: Vector3): boolean
	return p.X >= r.Min.X and p.X <= r.Max.X and p.Z >= r.Min.Y and p.Z <= r.Max.Y
end

function RoomAt.room(rects: { Rect }, position: Vector3): number?
	for i, r in rects do
		if holds(r, position) then
			return i
		end
	end
	return nil
end

function RoomAt.inside(rects: { Rect }, position: Vector3): boolean
	return RoomAt.room(rects, position) ~= nil
end

return table.freeze(RoomAt)
