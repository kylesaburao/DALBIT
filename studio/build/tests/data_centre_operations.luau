--!strict
-- luau studio/build/tests/data_centre_operations.luau
-- Repeated native hardware is grouped by finish. Check its operands before
-- CSG, including the full jack schedule and every terminated cable position.
local A = require("../Build/DataCentreLayout")
local K = require("../Build/DataCentreKitRooms")
local O = require("../Build/DataCentreKitOperations")
local S = require("../Build/DataCentreKitSuspension")

-- Compare measured seats and tooling against both rounded desktop profiles.
local desk, island = O.Dispatch, O.Engineering
local clearance = O.DispatchX - desk.depth / 2 - (A.gallery.passage / 2 + O.BackDepth + K.ChairDepth)
assert(clearance > 0 and desk.width < K.DispatchPitch, "dispatch seat or neighbouring desk obstructed")
for _, p in { desk, island } do
	assert(p.width > p.pad and p.depth > p.inset and p.radius > (p.depth - p.inset) / 2, "pad crosses wrist rail")
	assert(p.inset / 2 - math.abs(p.offset) > O.PedestalDepth / 2, "support outside desktop")
	local radius = p.radius - (p.depth - p.inset) / 2
	assert(p.offset + p.inset / 2 - radius > O.ExitBack and O.ExitBack > O.ExitFront, "exit leaves pad")
end
assert(O.FeedOffset + O.FeedRadius < O.ExitWidth / 2 and O.FeedOffset > O.FeedRadius, "feed misses fitting")
local angle = math.rad(O.TerminalAngle)
local drop = O.TerminalDepth * math.sin(angle)
assert(drop > 0 and drop < O.Worktop and drop < O.TerminalHeight * math.cos(angle), "instrument angle")
local high = island.offset + island.depth / 2
assert(high < O.RiserY - O.BrushDepth / 2, "rear rim covers cable brush")
assert(O.MixerY + O.WellDepth / 2 < O.TerminalY - O.TerminalDepth / 2, "bank under touch plate")
assert(O.TerminalY + O.TerminalDepth / 2 < island.offset + island.inset / 2, "control spine leaves pad")
-- The glass fits the existing steelwork. Vertical limits use the top
-- of the raised selector index and the underside of the task canopy.
assert(O.GlassWidth == 2.771 and O.GlassHeight == 1.09 and O.GlassDepth == 0.019, "bonded glass dimensions")
assert(O.BridgeWidth > O.GlassWidth and O.BridgeHeight > O.GlassHeight, "glass overhang")
local edge = O.BridgePost - O.PostWidth / 2
assert(O.BridgeWidth / 2 < edge, "no hinge between frame and upright")
local lowest = O.BridgeLift - O.BridgeHeight / 2
assert(lowest > O.TerminalHeight + O.Cuff + 0.108, "controls touch bridge")
assert(O.BridgeLift + O.BridgeHeight / 2 < O.HoodBase, "bridge crosses hood")
local front = O.BridgeRear - O.BridgeThickness - O.GlassDepth
for _, baffle in O.baffles()[1].blocks do
	assert(front > baffle.y + baffle.d / 2, "glass crosses task light baffles")
end
for i, access in A.engineeringAccess do
	local half = (access.seat_targets[2][1] - access.seat_targets[1][1]) / 2
	assert(half - O.TerminalWidth / 2 > O.ExitWidth / 2, "spine fouls exit")
	assert(half + O.TerminalWidth / 2 < edge, "spine fouls post")
	local b = A.engineeringInstalled[i].bounds
	assert(island.width <= b[3] - b[1] + 1e-6, "wrist rail leaves mat")
end

local ceiling = A.heights.room[2] - K.Roof - S.LiningDrop
local groups = O.acoustic(ceiling)
local panels, fins, caps, returns = 0, 0, 0, 0
for _, batch in groups do
	for _, item in batch.blocks do
		local top, bottom = item.z + item.h / 2, item.z - item.h / 2
		assert(top <= ceiling + 1e-6 and bottom > A.gallery.height + K.Lintel, "entry or lining obstruction")
		if item.w == O.RaftWidth then
			panels += 1
			assert(math.abs(item.y) + item.d / 2 < S.GlassStraight, "raft leaves flat side")
		elseif item.w == O.FinWidth then
			fins += 1
			local v = item.y - math.round(item.y / K.DispatchPitch) * K.DispatchPitch
			assert(math.abs(v) + item.d / 2 < O.CapLength / 2, "fin beyond cap")
			assert(top > O.RaftLift - O.RaftDepth / 2, "floating fin")
		elseif item.h == O.CapHeight then
			caps += 1
			assert(math.abs(math.abs(item.x) - item.w / 2 - O.FinWidth / 2) < 1e-6, "end grain exposed")
		elseif item.w == O.ReturnWidth then
			returns += 1
			assert(batch.finish == "Oak", "return finish")
			assert(math.abs(item.y) - item.d / 2 > K.DispatchPitch + O.RaftLength / 2, "return touches raft")
			assert(math.abs(item.y) + item.d / 2 < S.GlassEnd - S.PortalDepth / 2, "return crosses jamb")
		end
	end
end
assert(panels == 3 and fins == 75 and caps == 6 and returns == 2 and #groups[3].blocks == 12, "acoustic schedule")

assert(O.RibbonDepth < O.FinPitch - O.FinLength and O.RibbonWidth < O.FinWidth, "ribbon over timber")
for _, strip in groups[3].blocks do
	assert(math.abs(strip.w - 11.2464) < 1e-6 and strip.d == 0.033, "opal strip size")
	for _, b in groups[2].blocks do
		local across = math.abs(strip.x - b.x) >= (strip.w + b.w) / 2
		assert(across or math.abs(strip.y - b.y) >= (strip.d + b.d) / 2, "ribbon intersects fin or cap")
	end
end
local relief = O.boardTrim()
local ducts, blades, sills, lights, strokes =
	relief[1].blocks, relief[2].blocks, relief[3].blocks, relief[4].blocks, relief[5].blocks
assert(#ducts == 4 and #blades == 64 and #sills == 2 and #lights == 2 and #strokes == 5, "wall trim")
for i, duct in ducts do
	assert(
		math.abs(duct.y) + duct.d / 2 < O.WallSpan / 2 and math.abs(duct.y) - duct.d / 2 > O.PlaqueWidth / 2,
		"vent location"
	)
	assert(O.VentOffset - duct.d / 2 > O.CaseSpan / 2, "vent on screen")
	for j = 1, O.VentFins do
		local blade = blades[(i - 1) * O.VentFins + j]
		assert(blade.y == duct.y and math.abs(blade.z - duct.z) + blade.h / 2 < duct.h / 2, "fin off vent")
	end
end
for i, sill in sills do
	local wash = lights[i]
	assert(sill.z + sill.h / 2 < O.CaseLift - O.CaseHeight / 2, "sill blocks display")
	assert(math.abs(sill.z - sill.h / 2 - wash.z - wash.h / 2) < 1e-6 and wash.d <= sill.d, "detached diffuser")
end
assert(O.Worktop - O.WritingPad - O.Inlay - O.Steel - O.UnderEdge > 0.015, "wrist edge too thin")
assert(O.ToeWidth < K.SetteeWidth and O.ToeDepth < K.SetteeDepth, "toe crosses settee footprint")
for _, group in O.arms(0.15) do
	for _, item in group.blocks do
		assert(math.abs(item.x) + item.w / 2 <= (K.ChairWidth + O.ArmWidth) / 2 + 1e-6, "arm past seat")
		assert(math.abs(item.y - O.ArmCentre) + item.d / 2 <= O.ArmDepth / 2, "arm beyond rail")
	end
end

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
