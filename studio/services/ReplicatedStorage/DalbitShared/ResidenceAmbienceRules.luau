--!strict
-- One indoor listener in signed upper GUST metres. Return the local
-- sound zone, Gallery for room tone alone, or nil for a quiet interior.
-- Manual devices and the media rooms keep their own independent mix.
local Plan = require("./Residence93Plan")
local Names = require("./Residence93Names")
local R, rooms = Names.Room, Plan.rooms
local QUIET = table.freeze({
	rooms.Suite01,
	rooms.Suite02,
	rooms.Suite03,
	rooms.Writing,
	rooms.Suite04,
	rooms.Reading,
	rooms.Primary,
	rooms.Sitting,
	rooms.Library,
	rooms.Cinema,
	rooms.Karaoke,
	rooms.Vestibule,
	rooms.Listening,
})

local function inside(room: Plan.Room, u: number, v: number): boolean
	return u >= room.u0 and u <= room.u1 and v >= room.v0 and v <= room.v1
end

local function zone(u: number, v: number): string?
	-- The fern study continues past its rectangular floor into the
	-- northwest chamfer. TowerSound already clips the outer boundary.
	if u <= rooms.Fern.u1 and v >= rooms.Fern.v0 then
		return nil
	end
	-- The window seats extend past the study rectangles. Continue their
	-- room out to the occupied glass, including both levels of the library.
	u = math.clamp(u, rooms.Suite01.u0, rooms.Primary.u1)
	v = math.clamp(v, rooms.Dining.v0, rooms.Library.v1)
	for _, room in QUIET do
		if inside(room, u, v) then
			return nil
		end
	end
	if inside(rooms.Bathhouse, u, v) and not inside(rooms.Sauna, u, v) then
		return R.Spa
	elseif inside(rooms.Garden, u, v) or inside(rooms.Daily, u, v) then
		-- The breakfast side is open to the garden.
		return R.Garden
	elseif v >= rooms.Plant.v0 and v < rooms.Plant.v1 then
		if u < rooms.Plant.u1 then
			return R.Plant -- includes the service aisle behind the filters
		elseif u <= Plan.westWalk then
			return R.West
		end
	end
	return R.Gallery
end

return table.freeze({ zone = zone })
