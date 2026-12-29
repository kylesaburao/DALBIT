--!strict
-- From the checkout root: luau studio/build/tests/data_centre_rooms.luau
-- Independent furnishing schedule and clear widths from narae-data-centre-design.
local K = require("../Build/DataCentreKitRooms")
local O = require("../Build/DataCentreKitOperations")
local Plan = require("../Build/DataCentreLayout")
local schedule = { 23, 20, 22, 32, 16 }
local drinks: { [string]: boolean } = {}
local titles: { [string]: boolean } = {}
local entranceHalf = Plan.cafes[1].clear / 2
local S = K.Station
local span = K.MachineWidth / 2 + 2 * S.SideLayer
local projection = K.MachineDepth / 2 + math.max(2 * S.VentLayer, S.GripRadius)
assert(S.LeverX < 0 and S.CupX > 0, "visitor-right lever, visitor-left clean cups")
assert(2 * S.LegendRise < S.PivotRise and S.PivotRise < S.GripRise - S.GripHeight / 2, "lever obstructs pull legend")
assert(S.Tray + S.GripRise + S.GripHeight / 2 < S.FasciaBottom, "handle into fascia")
assert(S.UrnBase < S.UrnRim, "barley tea urn must flare toward shoulder")
assert(K.BarX - K.BarWidth / 2 >= entranceHalf and K.BarWidth > K.BarBaseWidth, "counter overhang and approach")
assert(2 * K.PadRadius < K.SeatDepth and 2 * K.PlinthRadius < K.BarBaseDepth, "invalid rounded stock")
local underside = K.BaffleCentre - K.BaffleDrop / 2
assert(S.FasciaBottom + S.HeaderHeight + S.CapHeight < underside, "machine into raft")
assert(S.RearSetback < S.Liner, "no liner behind rear service hatch")
assert(K.DiffuserWidth < K.BaffleGap and K.BaffleGap < K.BafflePitch, "line outside baffle gap")
assert(
	K.DiffuserCentre - K.DiffuserDrop / 2 > underside and K.DiffuserCentre + K.DiffuserDrop / 2 < K.SoffitBottom,
	"unrecessed line"
)
assert(
	K.SoffitBottom <= K.BaffleCentre + K.BaffleDrop / 2 and K.SoffitBottom <= K.RailCentre + K.RailDrop / 2,
	"detached trim"
)
local study = { { 33, 34 }, { 33, 33 }, { 34, 34 }, { 33, 33 }, { 13, 13 } }
local blades, lines = 0, 0
assert(K.BackDepth > K.BackBoard and K.BackTop + K.Cap < 1.25, "upholstery or seated sightline")
local aisle = 1.8
local loungeSeats = 0
assert(#K.Lounges == #schedule, "one lounge per outlook")
for index, bay in K.Lounges do
	assert(not drinks[bay.drink], "duplicate appliance")
	drinks[bay.drink] = true
	assert(not titles[bay.title] and #bay.title > 0, "rear lounge sign")
	titles[bay.title] = true
	assert(-bay.machine.x - span >= entranceHalf, "appliance trim in entry")
	local cafe = Plan.cafes[index]
	assert(#K.Rafts[index] == 2, "paired lounge rafts")
	for side, raft in K.Rafts[index] do
		local count = math.floor(raft[3] / K.BafflePitch)
		assert(count == study[index][side], "study blade count")
		blades += count
		local pitch = raft[3] / count
		for i = K.FirstGap, count - 1, K.GapStep do
			assert(i % 7 == 4, "study gap sequence")
			local edge = math.min(i, count - i) * pitch
			assert(edge > K.DiffuserWidth / 2 and K.DiffuserInset > K.BaffleInset, "line past trim")
			lines += 1
		end
		assert(math.abs(raft[1]) - raft[3] / 2 >= entranceHalf, "raft across central approach")
		local pins = K.canopyPins(raft)
		assert(#pins == 4, "one suspension rod at each corner")
		local corners: { [number]: boolean } = {}
		for _, pin in pins do
			local dx, dy = pin.x - raft[1], pin.y - raft[2]
			local corner = math.sign(dx) + 2 * math.sign(dy)
			assert(not corners[corner] and dx ~= 0 and dy ~= 0, "duplicate suspension corner")
			assert(math.abs(dx) < raft[3] / 2 and math.abs(dy) < raft[4] / 2, "suspender outside canopy")
			corners[corner] = true
		end
	end
	local depth = math.sqrt((cafe.anchor[1] - cafe.entry[1]) ^ 2 + (cafe.anchor[2] - cafe.entry[2]) ^ 2)
	assert(depth - bay.machine.y - projection >= 2.2, "queue at " .. bay.drink)
	local seats = #bay.stools + #bay.crescents * K.CrescentCount
	for _, stool in bay.stools do
		assert(math.abs(stool.x) - K.PerchRadius >= entranceHalf, "stool wraps into approach")
		assert(stool.y - K.PerchRadius > K.BarY + K.BarBaseDepth / 2, "stool against counter")
	end
	for _, at in bay.tables do
		local r = K.TableRadius[index]
		assert(math.abs(at.x) - r >= entranceHalf, "low table into approach")
		for _, bench in bay.benches do
			if math.abs(bench.x - at.x) < bench.count * bench.pitch / 2 + r then
				assert(math.abs(bench.y - at.y) > K.SeatDepth / 2 + r, "table overlaps seat")
			end
		end
	end
	local sofaHalf = 0
	for _, bench in bay.benches do
		assert(bench.pitch >= 0.65, "bench pitch")
		seats += bench.count
		local half = bench.count * bench.pitch / 2
		if bench.x == 0 then
			sofaHalf = math.max(sofaHalf, half)
			assert(bench.y - K.SeatDepth / 2 >= aisle, "window aisle")
			local rear = K.SeatDepth / 2 + K.BackDepth
			assert(bench.y == K.SofaY + (if bench.yaw == 0 then rear else -rear), "sofa backboards must meet")
		else
			if index == 3 then
				assert(
					math.abs(bench.y - K.LibraryY) > (K.SeatDepth + K.LibraryDepth) / 2,
					"library desk overlaps seat"
				)
			end
			assert(math.abs(bench.x) - half >= entranceHalf, "approach width")
			if math.abs(bench.y - K.SofaY) < K.SeatDepth then
				assert(math.abs(bench.x) - half - sofaHalf >= aisle, "sofa bypass")
			end
		end
	end
	assert(seats == schedule[index], "seat count at " .. bay.drink)
	loungeSeats += seats
end
assert(blades == 293 and lines == 44, "GUST raft schedule")
assert(2 * K.CrescentRadius * math.sin(math.rad(K.CrescentPitch / 2)) > 2 * K.RoundSeat, "crescent seats overlap")
print("PASS", loungeSeats, "lounge seats and", #schedule, "dedicated appliances")
assert(Plan.gallery.portal >= 2 * aisle and Plan.gallery.north_portal >= 2 * aisle, "portal clearance")
assert(K.DispatchPitch > K.DeskWidth, "overlapping operations desks")
-- Two finish groups share the same keybed. The rear rows stand taller,
-- with visible gaps around the keys and the full length of the spacebar.
local keyboard = O.keyboard()
assert(#keyboard == 2 and keyboard[1].finish == "Stainless" and keyboard[2].finish == "Brass", "key finishes")
assert(#keyboard[1].blocks == 60 and #keyboard[2].blocks == 5, "modifier and spacebar count")
assert(O.KeyboardSetback + O.KeyboardDepth / 2 < O.Dispatch.inset / 2, "keyboard over wrist rail")
assert(K.DispatchSeat - O.KeyboardWidth / 2 > O.ExitWidth / 2, "keyboard over cable exit")
local keys: { O.Block } = {}
for _, group in keyboard do
	for _, key in group.blocks do
		local row = math.round(key.y / O.KeyStep)
		assert(key.z == key.h / 2 and key.h > 0, "key not seated on bed")
		assert(math.abs(key.h - O.KeyHeight - row * 0.002) < 1e-6, "row rise")
		assert(key.d == 0.022 and (key.w == 0.024 or key.w == O.SpaceWidth), "key size")
		for _, other in keys do
			local x = math.abs(key.x - other.x) - (key.w + other.w) / 2
			local y = math.abs(key.y - other.y) - (key.d + other.d) / 2
			assert(math.max(x, y) > 0, "touching keycaps")
		end
		table.insert(keys, key)
	end
end
for i, access in Plan.engineeringAccess do
	local bounds = Plan.engineeringInstalled[i].bounds
	assert(access.x - K.DeskWidth / 2 >= bounds[1] and access.x + K.DeskWidth / 2 <= bounds[3], "engineering reserve")
	assert(access.seat_back_y >= bounds[2], "engineering chair behind mat")
end
assert(K.DeskCount == 3 and K.SetteeWidth / K.SetteeSeats >= 0.65, "dispatch and settee schedule")
assert(-K.SetteeX - K.SetteeDepth / 2 >= Plan.gallery.passage / 2, "settee intrudes into dispatch route")
assert(K.PatchRows * K.PatchColumns * 2 == 72 and K.Faders * 2 == 12, "engineering module hardware")
local plants = 0
for _, group in K.Plants do
	plants += #group
	for _, at in group do
		assert(math.abs(at[1]) - at[3] >= entranceHalf, "planter in entrance")
	end
end
assert(plants == 10, "five lounge planting schedule")
