--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_partition_inner.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentrePartitionInner.luau
-- Check the built arm ends against the lift shell in its own frame, and
-- the installed floor and stair clearances in the upper GUST frame.
local kitSrc, nativeSrc, innerSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local L = require("../Build/DataCentrePartitionLayout")
local A = require("../Build/DataCentreLayout")
local W = require("../Build/DataCentrePartitionWallLayout")
local C = require("../Build/DataCentrePartitionCrossings")
local Deck = require("../Build/DataCentreDeckLayout")
local D = require("../Build/DataCentreKitDecks")
local S = require("../Build/DataCentrePartitionServiceLayout")
local K = Mock.kit(kitSrc)
local N = Mock.load(nativeSrc, "Native", {
	["../Kit"] = K,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = A,
})
local inner = Mock.load(innerSrc, "Inner", {
	DataCentreNative = N,
	DataCentreKitDecks = D,
	DataCentreDeckLayout = Deck,
	DataCentrePartitionLayout = L,
	DataCentrePartitionWallLayout = W,
	DataCentrePartitionCrossings = C,
	DataCentrePartitionServiceLayout = S,
})
local root = Mock.new("Folder")
inner.build(root)
local frame = N.cf(0, 0, 0)
local scale = N.MetresPerStud
local eps = scale * K.Detail.JOINT_TOL
local primary = scale * K.Plan.CLEAR_PRIMARY
type Box = { u: number, v: number, x: number, y: number, low: number, high: number, name: string }
local boxes: { Box } = {}
local solids: { Box } = {}
for _, piece in root:GetDescendants() do
	if piece:IsA("BasePart") then
		local size = piece.Size * scale
		local center = frame:PointToObjectSpace(piece.Position) * scale
		assert(piece.Anchored and piece.Locked and piece:GetAttribute(K.STRUCTURAL), piece.Name)
		assert(math.min(size.X, size.Y, size.Z) + eps >= W.Minimum, "thin " .. piece.Name)
		local box = {
			u = center.X - size.X / 2,
			x = center.X + size.X / 2,
			v = -center.Z - size.Z / 2,
			y = -center.Z + size.Z / 2,
			low = center.Y - size.Y / 2,
			high = center.Y + size.Y / 2,
			name = piece.Name,
		}
		assert(box.low >= -eps and box.high <= L.Top + eps, "screen profile")
		table.insert(boxes, box)
		if piece.CanCollide then
			table.insert(solids, box)
		end
	end
end

local function overlaps(a: number, b: number, c: number, d: number): boolean
	return math.min(b, d) - math.max(a, c) > eps
end
local function clear(b: Box, area: { number }, low: number, high: number): boolean
	return not (
		overlaps(b.u, b.x, area[1], area[3])
		and overlaps(b.v, b.y, area[2], area[4])
		and overlaps(b.low, b.high, low, high)
	)
end
local sleeves = S.cuts(C.north)
assert(#sleeves > 0, "missing transverse service case")
local n = C.north.line
for _, b in boxes do
	for _, hole in sleeves do
		assert(
			clear(b, { n - L.HalfDepth, hole.lo, n + L.HalfDepth, hole.hi }, hole.bottom, hole.top),
			"sleeve " .. b.name
		)
	end
	for _, run in { C.north, C.south } do
		for _, gate in run.gates do
			local function check(half: number, low: number, high: number)
				assert(
					clear(
						b,
						{ run.line - L.Drive, gate.station - half, run.line + L.Drive, gate.station + half },
						low,
						high
					),
					gate.code .. b.name
				)
			end
			check(L.HalfPortal, gate.floor, gate.head)
			check(L.HalfHeader, gate.head, gate.head + L.Drive)
			if gate.floor > 0 then
				check(L.HalfOpening, W.Deck, gate.floor)
			end
		end
	end
	for _, desk in A.engineeringInstalled do
		assert(clear(b, desk.bounds, 0, desk.maxHeight), "desk " .. b.name)
	end
	for _, row in A.rows do
		assert(clear(b, row, 0, A.heights.rows[2]), "cabinet " .. b.name)
	end
end
assert(C.south.line - L.Drive - A.engineeringInstalled[1].bounds[3] >= primary, "longitudinal route")
print("PASS inner doors, sleeve and desk and rack keep-outs", #boxes)

-- Every solid centreline segment must reach the next one, starting at
-- the outer arm and ending inside the shaft wall, never inside the bank.
local function joined(alongU: boolean, line: number, h: number, lo: number, hi: number)
	local covered = {}
	for _, b in solids do
		local a, z = if alongU then b.v else b.u, if alongU then b.y else b.x
		if a - eps <= line and line <= z + eps and b.low - eps <= h and h <= b.high + eps then
			local start = if alongU then b.u else b.v
			local stop = if alongU then b.x else b.y
			table.insert(covered, W.rect(start, stop, 0, L.Top))
		end
	end
	for _, gap in W.outside(W.rect(lo, hi, 0, L.Top), covered) do
		assert(gap.hi - gap.lo < eps, `Gap at {line} h{h} from {gap.lo} to {gap.hi}`)
	end
end
local function reaches(alongU: boolean, line: number, station: number, h: number)
	for _, b in solids do
		local lo, hi = if alongU then b.v else b.u, if alongU then b.y else b.x
		local a, z = if alongU then b.u else b.v, if alongU then b.x else b.y
		if lo <= line and hi >= line and h <= b.high + eps and h >= b.low - eps then
			local tip = if station > 0 then a else z
			local u, v = if alongU then tip else line, if alongU then line else tip
			local x, y = N.xyz(u, v, 0)
			local r = K.Plan.CORE
			local entry = math.min(x - r[1], r[3] - x, y - r[2], r[4] - y)
			if entry >= 0 then
				assert(entry < K.Plan.CORE_WALL, "return enters shaft")
				joined(alongU, line, h, math.min(station, tip), math.max(station, tip))
				return
			end
		end
	end
	error(`Unseated return {line} {station}`)
end
for _, arm in L.runs do
	if arm.alongU then
		local tip = if arm.lo > 0 then arm.lo else arm.hi
		reaches(true, arm.line + L.HalfDepth, tip, 0)
		reaches(true, arm.line, tip, L.Top)
	elseif arm.lo > 0 then
		local gate = C.north.gates[1]
		reaches(false, arm.line, gate.station - L.HalfPortal, 0)
		reaches(false, arm.line, arm.lo, L.Soffit)
	else
		local gate = C.south.gates[1]
		reaches(false, C.south.line, gate.station + L.HalfPortal, 0)
		local corner: Box? = nil
		for _, b in solids do
			if b.name == "Return" then
				corner = b
			end
		end
		assert(corner ~= nil and corner.u <= C.south.line and corner.x >= arm.line, "missing return")
		joined(false, arm.line, 0, arm.hi, corner.v)
		joined(false, C.south.line, 0, corner.y, gate.station - L.HalfPortal)
	end
end
print("PASS continuous returns to rotated core and stair")

local flights =
	Deck.flights(A.landing, A.stairs, A.walkwayLevels.top, K.Plan.STAIR_RISER * scale, K.Plan.CLEAR_AISLE * scale)
local f = flights[3]
local t = C.stair.gates[1]
local treadBottom = f.top - (f.top - f.bottom) / f.steps * 1.5
local seats = {}
for _, b in boxes do
	if b.name == "TreadSeat" then
		assert(
			math.abs(b.high - treadBottom) < eps and b.u >= f.start and b.x <= f.start + (f.finish - f.start) / f.steps,
			"first tread"
		)
		seats[b.name] = true
	elseif b.name == "PocketSeat" then
		assert(math.abs(b.high - t.floor) < eps and b.u <= C.stair.line and b.x >= C.stair.line, "pocket bearing")
		assert(b.v >= A.stairs[4] - eps and b.y >= t.station + L.HalfPortal + L.HalfClear - eps, "pocket end")
		seats[b.name] = true
	end
	assert(clear(b, A.stairs, treadBottom, L.Top), "stair fouled " .. b.name)
end
assert(seats.TreadSeat and seats.PocketSeat, "missing bearing")
assert(C.stair.line - L.Drive > f.finish and C.stair.line + L.Drive < flights[4].start, "rest")
assert(t.head + L.Drive < A.walkwayLevels.top - D.Oak.drop, "drive reaches oak")
assert(
	C.stair.line - L.Drive > D.Sill.width * require("../Build/DataCentreKitSuspension").Stretch / 2,
	"drive reaches sill"
)
print("PASS tread and pocket bearings, stair and cradle clear")
