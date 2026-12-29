--!strict
-- luau studio/build/tests/data_centre_operations.luau
-- Repeated native hardware is grouped by finish. Check its operands before
-- CSG, including the full jack schedule and every terminated cable position.
local A = require("../Build/DataCentreLayout")
local K = require("../Build/DataCentreKitRooms")
local O = require("../Build/DataCentreKitOperations")
local keys, bars = 0, 0
for _, batch in O.keyboard() do
	for _, key in batch.blocks do
		assert(math.abs(key.x) + key.w / 2 <= O.KeyboardWidth / 2, "key overhang")
		assert(math.abs(key.y) + key.d / 2 <= O.KeyboardDepth / 2, "key off bed")
		keys += 1
		if key.w == O.SpaceWidth then
			bars += 1
		end
	end
end
assert(bars == 1 and keys == O.KeyRows * O.KeyColumns - O.SpaceKeys + bars, "keybed layout")
local patch = O.patch()
local rails, jacks, sockets = patch[1].blocks, patch[2].blocks, patch[3].blocks
assert(#rails == K.PatchRows and #jacks == #sockets and 2 * #jacks == 72, "patch bank")
local cableCount = 0
for i, jack in jacks do
	local socket = sockets[i]
	local row = math.ceil(i / K.PatchColumns)
	assert(socket.x == jack.x and socket.z == jack.z and jack.z == rails[row].z, "socket alignment")
	assert(math.abs(jack.x) + jack.w / 2 <= rails[row].w / 2, "jack outside rail")
	if row == K.PatchRows then
		cableCount += 1
		assert(socket.x == O.jackX(cableCount), "drop misses socket")
		assert(math.abs(socket.x) + O.LeadRadius < O.TrunkWidth / 2 - O.CombHeight, "lead past cheek")
		assert(socket.z - O.LeadDrop > O.CombUpper + O.CombHeight / 2, "elbow under comb")
	end
end
assert(cableCount == K.PatchColumns and O.LeadPlane + O.LeadRadius < O.TrunkDepth, "open termination")
for i, access in A.engineeringAccess do
	local b = A.engineeringInstalled[i].bounds
	local y = access.seat_back_y + K.ChairDepth / 2 + O.BackDepth + K.ConsoleOffset
	assert(y + O.PatchRear + O.TrunkDepth <= b[4], "cable trunk outside mat")
	local u = math.max(O.PatchOffset + O.PatchWidth / 2, O.RiserOffsets[2] + O.RiserRing, O.HoodWidth / 2)
	assert(access.x - u >= b[1] and access.x + u <= b[3], "island narrows route")
	assert(
		O.RiserY - O.BrushDepth / 2 > O.BridgeRear and O.RiserY + O.BrushDepth / 2 <= O.PatchRear - O.PatchDepth,
		"brush leaves spine"
	)
end
assert(O.PadWidth < K.ChairWidth and O.BackInset < O.BackDepth, "chair upholstery past frame")
assert(O.MonitorWidth < 2 * K.DispatchSeat, "paired dispatch screens touch")
assert(O.CaseOffset > (O.CaseSpan + O.PlaqueWidth) / 2, "wall boards cover crest")
assert(O.CaseOffset + O.CaseSpan / 2 < O.WallSpan / 2, "case leaves wall")
assert(#O.flutes()[1].blocks == O.WallSlats, "full-height lining")
assert(#O.baffles()[1].blocks == O.BaffleCount and #O.cooling()[1].blocks == O.LouvreCount, "bridge relief")
print(
	"PASS",
	keys,
	"keys per operator,",
	2 * #sockets,
	"jacks and",
	2 * cableCount,
	"dressed leads per engineering island"
)
