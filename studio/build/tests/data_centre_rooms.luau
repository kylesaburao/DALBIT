--!strict
-- From the checkout root: luau studio/build/tests/data_centre_rooms.luau
-- Independent furnishing schedule and clear widths from narae-data-centre-design.
local K = require("../Build/DataCentreKitRooms")
local Plan = require("../Build/DataCentreLayout")
local schedule = { 23, 20, 22, 32, 16 }
local drinks: { [string]: boolean } = {}
local entranceHalf = Plan.cafes[1].clear / 2
local aisle = 1.8
local loungeSeats = 0
assert(#K.Lounges == #schedule, "one lounge per outlook")
for index, bay in K.Lounges do
	assert(not drinks[bay.drink], "duplicate appliance")
	drinks[bay.drink] = true
	assert(-bay.machine.x - K.MachineWidth / 2 >= entranceHalf, "appliance in entry")
	local cafe = Plan.cafes[index]
	assert(#K.Rafts[index] == 2, "paired lounge rafts")
	for _, raft in K.Rafts[index] do
		assert(math.abs(raft[1]) - raft[3] / 2 >= entranceHalf, "raft across central approach")
	end
	local depth = math.sqrt((cafe.anchor[1] - cafe.entry[1]) ^ 2 + (cafe.anchor[2] - cafe.entry[2]) ^ 2)
	assert(depth - bay.machine.y - K.MachineDepth / 2 >= 2.2, "queue at " .. bay.drink)
	local seats = #bay.stools + #bay.crescents * K.CrescentCount
	local sofaHalf = 0
	for _, bench in bay.benches do
		assert(bench.pitch >= 0.65, "bench pitch")
		seats += bench.count
		local half = bench.count * bench.pitch / 2
		if bench.x == 0 then
			sofaHalf = math.max(sofaHalf, half)
			assert(bench.y - K.SeatDepth / 2 >= aisle, "window aisle")
		else
			assert(math.abs(bench.x) - half >= entranceHalf, "approach width")
			if math.abs(bench.y - K.SofaY) < K.SeatDepth then
				assert(math.abs(bench.x) - half - sofaHalf >= aisle, "sofa bypass")
			end
		end
	end
	assert(seats == schedule[index], "seat count at " .. bay.drink)
	loungeSeats += seats
end
assert(2 * K.CrescentRadius * math.sin(math.rad(K.CrescentPitch / 2)) > 2 * K.RoundSeat, "crescent seats overlap")
print("PASS", loungeSeats, "lounge seats and", #schedule, "dedicated appliances")
assert(Plan.gallery.portal >= 2 * aisle and Plan.gallery.north_portal >= 2 * aisle, "portal clearance")
assert(K.DispatchPitch > K.DeskWidth, "overlapping operations desks")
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
