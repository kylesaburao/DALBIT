--!strict
-- luau studio/build/tests/residence_walls.luau
-- Test the partition cuts independently of the Roblox finish library.
local Rooms = require("../Build/ResidenceRooms")
local Shell = require("../Build/ResidenceShellPlan")
local Walls = require("../Build/ResidenceWallsPlan")
local R = Rooms.byId
local half = Rooms.wall / 2
-- A half-wall jamb and an eighth-wall shadow gap exercise both cut types.
local jamb, gap = half, Rooms.wall / 8
local lines = Shell.make()
local faces = Walls.make(jamb, gap)
for _, old in Walls.guest(jamb, gap, true) do
	local matches = 0
	for _, face in faces do
		if face.u == old.u and face.v == old.v and face.du == old.du then
			assert(
				old.overdoor and not face.overdoor and face.width == old.width and face.room == R.Q01,
				"incorrect TV bay lining"
			)
			matches += 1
		end
	end
	assert(matches == 1, "guest TV bay needs a full-height lining on each side")
end
local seen: { [string]: number } = {}
local covered: { [Shell.Span]: number } = {}
local guestBath, guestBed = false, false
local salon, dining = false, false
local lintels = 0
local bathHeads, dryHeads = 0, 0
local chamber = Shell.chamber()
local bathMid = (chamber.e[1] + chamber.f[1] + chamber.e[2] + chamber.f[2]) / 2
local bathPlane = chamber.e[2] - chamber.e[1]
local corner = Rooms.innerGlass[4]
local diagonal = corner[1] + corner[2] - math.sqrt(2) * Rooms.wall
for _, face in faces do
	local room = face.room
	if room ~= nil then
		seen[room.id] = (seen[room.id] or 0) + 1
	end
	assert(face.width > 0, "inverted lining")
	if room == R.Q01 then
		if face.guestBath == true then
			guestBath = true
		else
			guestBed = true
		end
	end
	local u, v = face.u + face.du * face.width, face.v + face.dv * face.width
	assert(math.max(math.abs(face.u), math.abs(u)) < Rooms.innerGlass[3][1] - Rooms.wall, "east or west reveal")
	assert(math.max(math.abs(face.v), math.abs(v)) < Rooms.innerGlass[5][2] - Rooms.wall, "north or south reveal")
	assert(math.max(math.abs(face.u) + math.abs(face.v), math.abs(u) + math.abs(v)) < diagonal, "chamfer reveal")
	if face.du ~= 0 and face.dv ~= 0 then
		if face.ensuite ~= nil then
			-- On this diagonal the sum measures distance along the wall,
			-- and the difference identifies its wet side.
			local wet = face.v - face.u > bathPlane
			assert(wet == face.ensuite, "incorrect finish in ensuite")
			local a, b = face.u + face.v, u + v
			local lo, hi = math.min(a, b), math.max(a, b)
			local halfDoor = Rooms.doorMin / math.sqrt(2)
			if face.overdoor then
				assert(lo < bathMid - halfDoor and hi > bathMid + halfDoor, "short transom")
				if wet then
					bathHeads += 1
				else
					dryHeads += 1
				end
			else
				assert(hi < bathMid - halfDoor or lo > bathMid + halfDoor, "blocked ensuite")
			end
		end
		continue
	end
	local horizontal = face.dv == 0
	local found: Shell.Line? = nil
	local group: { [number]: Shell.Line } = if horizontal then lines.h else lines.v
	for _, line in group do
		if
			(horizontal and face.v == line.at + face.du * half)
			or (not horizontal and face.u == line.at - face.dv * half)
		then
			found = line
		end
	end
	local line = assert(found, "detached partition")
	if line == lines.h[R.S01.v0] then
		if room == R.S01 then
			assert(face.du == 1, "salon turned away from shared wall")
			salon = true
		elseif room == R.S02 then
			assert(face.du == -1, "dining turned away from shared wall")
			dining = true
		end
	end
	assert(line ~= lines.h[R.P08.v1] or face.du == -1, "north picture wall")
	assert(line ~= lines.h[R.H07.v0] or face.du == 1, "south picture wall")
	assert(line ~= lines.v[R.Q05.u0] or face.v < R.Q05.v0 or face.dv == -1, "west picture wall")
	local a = if horizontal then face.u else face.v
	local b = a + face.width * (face.du + face.dv)
	local lo, hi = math.min(a, b), math.max(a, b)
	local across = if horizontal then face.v else face.u
	local crossing: { [number]: Shell.Line } = if horizontal then lines.v else lines.h
	for station, cross in crossing do
		if station > lo - half and station < hi + half then
			for _, span in cross.spans do
				assert(across < span.lo or across > span.hi, `crosses tee {line.axis} {line.at} at {station}`)
			end
		end
	end
	local over = false
	for _, door in line.doors do
		if lo < door.hi + jamb and hi > door.lo - jamb then
			assert(face.overdoor and lo <= door.lo and hi >= door.hi, `blocked jamb {line.axis} {line.at}`)
			covered[door] = (covered[door] or 0) + 1
			over = true
			lintels += 1
		end
	end
	assert(over == face.overdoor, "orphan overdoor")
end
assert(guestBath and guestBed, "guest room needs distinct wet and dry linings")
assert(bathHeads == 1 and dryHeads == 1, "ensuite needs tiled and upholstered faces")
assert(salon and dining, "shared partition lost one room")
for _, group in { lines.h, lines.v } do
	for _, line in group do
		for _, door in line.doors do
			assert(covered[door] == 2, `missing transom {line.axis} {line.at} {door.lo}`)
		end
	end
end
for _, room in Rooms.list do
	assert(room.subspace or seen[room.id] ~= nil, "bare room " .. room.id)
end
print("PASS residence_walls", #faces, "faces", lintels, "lined overdoors")
