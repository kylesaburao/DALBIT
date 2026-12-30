--!strict
-- luau studio/build/tests/residence_suites.luau
-- Verify the installed seats, the outward sight line and the picture hood
-- as keep-outs before applying the detail in the construction frame.
local Plan = require("../Build/ResidenceSuitesPlan")
local Home = require("../Build/ResidencePrivatePlan")
local Rooms = require("../Build/ResidenceRooms")
local doors = require("../Build/ResidenceDoorsPlan").make()
local Door = require("../../services/ReplicatedStorage/DalbitShared/ResidenceDoor")
local scale = Rooms.doorMin / require("../Plan").CLEAR_AISLE
local a = Home.living
local sofas = Plan.settees()
assert(
	sofas[1].width == a.width and sofas[1].places == a.places and sofas[1].u == a.u and sofas[1].v == a.v,
	"living sofa datum"
)
for _, s in sofas do
	local w, d = s.width / 2, s.depth / 2
	if s.yaw % 180 ~= 0 then
		w, d = d, w
	end
	assert(s.u - w > s.room.u0 and s.u + w < s.room.u1 and s.v - d > s.room.v0 and s.v + d < s.room.v1, s.room.id)
	for _, door in doors do
		local du, dv = s.u - door.u, s.v - door.v
		local along = math.abs(du * door.du + dv * door.dv) - math.abs(door.du) * w - math.abs(door.dv) * d
		local across = math.abs(du * door.dv - dv * door.du) - math.abs(door.dv) * w - math.abs(door.du) * d
		assert(along > door.width / 2 or across > Door.Depth * scale / 2, s.room.id .. " approach")
	end
end
local bed, n, head, throw = Home.bed, Plan.night, Plan.head, Plan.throw
assert(n.t - n.width / 2 > bed.width / 2 and n.t + n.width / 2 < bed.wing - head.wingDepth, "night consoles")
assert(bed.head - n.depth > bed.foot and head.face > bed.head and head.back < bed.consoleD, "outward view")
assert(throw.start > bed.foot and throw.stop < bed.head and throw.top > bed.top, "throw support")

-- Synthetic stock tests both a low and a tall case independent of Kit.
local stock = { seam = 0.01, board = 0.04, brass = 0.023, inset = 0.05 }
for _, height in { 0.49, 2.17 } do
	local top = height - stock.board
	local grip = math.min(0.94, top - stock.inset)
	local kick, count, bay = 0.08, 3, 0.47
	local fields = Plan.fields(stock, height, count, bay, kick, grip)
	assert(#fields == (if height > 1 then count * 2 else count), "door fields")
	for _, f in fields do
		assert(math.abs(f.x) + f.width / 2 < count * bay / 2 and f.width < bay - stock.seam, "overlapping doors")
		assert(kick < f.low and f.low < f.high and f.high < top, "field outside veneer")
		assert(f.high < grip - stock.brass or f.low > grip, "pull obstructed")
	end
end
local counts: { string } = {}
for _, p in Plan.pictures do
	local marks = Plan.marks(p)
	assert(#marks > 0, p.title)
	for _, mark in marks do
		local c, s = math.abs(math.cos(mark.angle)), math.abs(math.sin(mark.angle))
		local dx, dy = (mark.w * c + mark.h * s) / 2, (mark.w * s + mark.h * c) / 2
		assert(
			math.abs(mark.x) + dx < p.width / 2 and math.abs(mark.y) + dy < p.height / 2,
			p.title .. " " .. mark.name
		)
		assert(mark.w > 0 and mark.h > 0 and mark.layer > 0, mark.name)
	end
	table.insert(counts, p.id .. " " .. #marks)
end
local names = table.create(10, "Ridge")
table.insert(names, "Ground")
assert(#Plan.selection(Rooms.byId.P01.id, names) == 10, "Valley ground")
table.insert(names, "Ridge")
assert(not pcall(Plan.selection, Rooms.byId.P01.id, names), "duplicate ridge")
assert(not pcall(Plan.selection, Rooms.byId.P13.id, {}), "missing panel")
print("PASS residence suites", #sofas, "sofas, openings, headboard, cabinet fronts", table.concat(counts, ", "))
