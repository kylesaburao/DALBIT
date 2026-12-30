--!strict
-- luau studio/build/tests/residence_rooms.luau
-- R031 schedule. A01–05 are in the central assembly and the B polygons
-- subdivide their room without adding another catalogue entry.
local Rooms = require("../Build/ResidenceRooms")
local seen: { [string]: boolean } = {}
local subspaces = 0
local areas: { [string]: number } = {}
for _, room in Rooms.list do
	assert(not seen[room.id] and Rooms.byId[room.id] == room, room.id)
	seen[room.id] = true
	if room.subspace then
		subspaces += 1
	end
	assert(room.ceiling > Rooms.doorHead and room.u1 > room.u0 and room.v1 > room.v0, room.id)
	local area = 0
	local a = room.poly[#room.poly]
	for _, b in room.poly do
		area += a[1] * b[2] - b[1] * a[2]
		assert(b[1] >= room.u0 and b[1] <= room.u1 and b[2] >= room.v0 and b[2] <= room.v1, room.id)
		a = b
	end
	assert(area > 0, room.id .. " winding")
	if not room.subspace then
		areas[room.group] = (areas[room.group] or 0) + area / 2
	end
end
-- R031 geometry_audit.json allocation areas at the room schedule's precision.
local audit: { [string]: number } =
	{ private = 1199.73, service = 1131.44, guest = 768.87, social = 793.98, circulation = 191.45, wellness = 837.86 }
for group, expected in audit do
	assert(math.round(areas[group] * 100) == math.round(expected * 100), group .. " area")
end
local catalogue: { [string]: number } = { P = 15, S = 7, Q = 5, W = 6, H = 10, A = 7 }
for family, count in catalogue do
	for i = if family == "A" then 6 else 1, count do
		local id = string.format("%s%02d", family, i)
		assert(seen[id], id)
	end
end
assert(seen.A07B and seen.H06B and subspaces == 4, "split and nested rooms")
for i, p in Rooms.glass do
	local inner = Rooms.innerGlass[i]
	assert(math.abs(inner[1]) < math.abs(p[1]) and math.abs(inner[2]) < math.abs(p[2]), "finished reveal")
end
for _, door in Rooms.openings do
	assert(door.width > 0, "door width")
end
print("PASS R031 room winding, schedule, nested spaces and surveyed reveals")
