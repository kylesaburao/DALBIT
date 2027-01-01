--!strict
-- luau studio/build/tests/residence93_finishes_cut.luau
local Cut = require("../Build/Residence93FinishesCut")
local Floors = require("../Build/ResidenceFloorsPlan")

local function near(a: number, b: number)
	assert(math.abs(a - b) < Floors.joint, `expected {b}, got {a}`)
end

-- Check the area *after* decomposition into blocks and right wedges, and
-- reconstruct the outside edges from the two wedge hands.
local function area(path: Cut.Path, yaw: number): number
	local total = 0
	for _, part in Cut.parts(path, yaw) do
		local w, d = part.w / 2, part.d / 2
		local corners = if part.hand == 0
			then { { -w, -d }, { w, -d }, { w, d }, { -w, d } }
			else { { -w, -part.hand * d }, { w, -part.hand * d }, { w, part.hand * d } }
		for _, p in Cut.turn(corners, part.yaw, 0, 0) do
			for i, a in path do
				local b = path[i % #path + 1]
				local side = (b[1] - a[1]) * (part.v + p[2] - a[2]) - (b[2] - a[2]) * (part.u + p[1] - a[1])
				assert(side > -Floors.joint, "wedge outside polygon")
			end
		end
		total += part.w * part.d / (if part.hand == 0 then 1 else 2)
	end
	return total
end

local sheet = Cut.rect(Floors.rect(-4, -3, 4, 3))
local notch = Cut.rect(Floors.rect(-1, -1, 1, 1))
local diagonal = { { 2, 3 }, { 4, 1 }, { 5, 1 }, { 5, 4 }, { 2, 4 } }
local pieces = Cut.minus(sheet, { Cut.mask(notch), Cut.mask(diagonal) })
local total = 0
for _, p in pieces do
	total += area(p, 0)
end
near(total, 8 * 6 - 2 * 2 - 2)
near(area(Cut.offset(sheet, 1), 90), 6 * 4)
near(area(Cut.turn({ { 0, 0 }, { 4, 0 }, { 3, 1 }, { 1, 1 } }, 45, 3, 2), 45), 3)
near(area({ { 0, 0 }, { 1, 0 }, { 4, 1 }, { 3, 1 } }, 0), 1)
near(area({ { 0, 0 }, { 2, 1 }, { 0, 2 }, { -2, 1 } }, 90), 4)
near(area(Cut.clip(sheet, notch), 0), 4)
assert(#Cut.minus(sheet, { Cut.mask(sheet) }) == 0, "remove entire board")
assert(#Cut.minus(sheet, { Cut.mask(Cut.rect(Floors.rect(4, -3, 8, 3))) }) == 1, "keep adjacent board")
-- A straight course through the two parallel faces of an octagonal
-- collar stays in two unbroken boards. A facet outside the course must
-- not turn the exposed oak into a diagonal fan.
local socket = Cut.mask({ { -1, -2 }, { 1, -2 }, { 2, -1 }, { 2, 1 }, { 1, 2 }, { -1, 2 }, { -2, 1 }, { -2, -1 } })
local strip = Cut.rect(Floors.rect(-8, -0.25, 8, 0.25))
local ends = Cut.minus(strip, { socket })
assert(#ends == 2, "extra socket joints")
for _, endBoard in ends do
	local board = Cut.parts(endBoard, 0)
	assert(#board == 1 and board[1].hand == 0, "grain interrupted")
	near(area(endBoard, 0), (8 - 2) * 0.5)
end
print("PASS residence93_finishes_cut")
