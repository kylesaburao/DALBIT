--!strict
-- Check the rounds against the live drawings, kit and wardrobe. Run from root:
-- python3 studio/gates/luau_bundle.py studio/npc/tests/data_centre_staff.luau kit studio/npc/tests/kit.luau
local Rounds = require("../DataCentreStaffRounds")
local Looks = require("../HouseLookData")
local Garments = require("../Garments")
local Layout = require("../../build/Build/DataCentreLayout")
local Displays = require("../../build/Build/DataCentreKitOperations")
local Racks = require("../../build/Build/DataCentreKitRacks")
local KitLoad = require("./kitload")
local Plan = require("../../build/Plan")
local kitSrc: string, stubSrc: string = ...
local kit = KitLoad.load(kitSrc, stubSrc, Plan)
local anim = kit.Npc.Anim
local rounds = Rounds.make(Layout, Displays, Racks.Pitch, anim)
local supervisor, technician, inspector = rounds[1], rounds[2], rounds[3]
assert(#rounds == 3, "one observer per role")
local names: { [string]: boolean } = {}
for _, round in rounds do
	local look = round.look
	assert(not names[look.name] and round.gesture > 0 and round.pause > 0, "unique name, gesture and pause")
	names[look.name] = true
	for _, guest in Looks.CUSTOMERS do
		assert(guest ~= look and guest.name ~= look.name, "guest look reused")
		assert(guest.face ~= look.face or guest.hair ~= look.hair or guest.skin ~= look.skin, "guest twin")
	end
	for _, kind in look.garments do
		assert(Garments.KINDS[kind], "unrecognised garment")
	end
	local a, b = round.stops[1], round.stops[2]
	assert(a.h == b.h and (a.u ~= b.u or a.v ~= b.v), "round must walk on one floor")
end
assert(
	technician.look.shoes == Looks.STAFF.Kitchen[1].shoes and inspector.look.shoes == technician.look.shoes,
	"worker boots"
)
assert(
	supervisor.look.garments[1] == "Tablet" and inspector.look.garments[1] == supervisor.look.garments[1],
	"tablet garments"
)
assert(
	supervisor.gesture == anim.Tablet and inspector.gesture == anim.Tablet and technician.gesture == anim.LiftLoad,
	"inspection gestures"
)
print("PASS  distinct staff variants, footwear, props and gestures")

for _, p in supervisor.stops do
	assert(kit.DataCentre.MachineY + p.h / kit.DataCentre.MetresPerStud == kit.DataCentre.WalkY, "walk floor")
	assert(p.aimU < p.u and p.u < Layout.gallery_origin[1], "west display sight line")
	assert(
		math.abs(math.abs(p.aimV - Layout.gallery_origin[2]) - Displays.CaseOffset) < Displays.CaseSpan / 2,
		"aim within a display"
	)
end
local row = Layout.rows[26]
local run = Racks.run(row, Layout.counts[26])
for _, p in technician.stops do
	assert(p.h == 0 and p.u > run.start and p.u < run.stop, "inside the cabinet run")
	assert(p.aimV == row[4] and p.v > p.aimV and p.u > Layout.aprons[3][3], "service front clear of the stair apron")
end
local cooling = Layout.plant.Cooling
for _, p in inspector.stops do
	assert(p.h == 0 and p.aimU == cooling[2][1] and p.u > p.aimU, "east of cooling glass")
	assert(p.v > cooling[1][2] and p.v < (cooling[1][2] + cooling[3][2]) / 2, "south panels")
end
for _, worker in { technician, inspector } do
	local a, b = worker.stops[1], worker.stops[2]
	for _, bounds in Layout.rows do
		assert(
			math.max(a.u, b.u) < bounds[1]
				or math.min(a.u, b.u) > bounds[3]
				or math.max(a.v, b.v) < bounds[2]
				or math.min(a.v, b.v) > bounds[4],
			worker.look.name
		)
	end
end
print("PASS  display, cabinet and cooling routes on their floors with open rack aisles")

local Visits = require("../DataCentreVisits")
local function stationCheck(round: Rounds.Round, at: number, side: number)
	local station = round.station(at, side)
	local a, b = round.stops[1], round.stops[2]
	local front = station.front
	assert(
		math.abs(front.u - (a.u + (b.u - a.u) * at)) < 1e-8
			and math.abs(front.v - (a.v + (b.v - a.v) * at)) < 1e-8
			and front.h == a.h,
		"outside route"
	)
	if round == supervisor then
		local across = assert(station.across, "missing comparison sight")
		local origin = Layout.gallery_origin
		for _, p in { front, across } do
			assert(p.u == front.u and p.v == front.v and p.aimU == a.aimU, "walk during turn")
			assert(
				math.abs(math.abs(p.aimV - origin[2]) - Displays.CaseOffset)
					< Displays.CaseSpan / 2 - Displays.DisplayRim,
				"missed a screen"
			)
		end
		assert((front.aimV - origin[2]) * (across.aimV - origin[2]) < 0, "comparison on same screen")
		if at == 0.5 then
			local target = assert(station.command, "missing command check")
			assert(target.v == origin[2] and target.aimV == target.v and target.aimU > target.u, "monitor gap")
		else
			assert(station.command == nil, "off-axis command check")
		end
	elseif round == technician then
		assert(front.aimU > run.start and front.aimU < run.stop and front.aimV == row[4], "off cabinet")
	else
		assert(front.aimU == cooling[2][1] and front.aimV > cooling[1][2] and front.aimV < cooling[3][2], "off glass")
	end
end

local function rotations(round: Rounds.Round, draw: (number) -> number)
	local pool = round.pool
	local deck = Visits.new(pool)
	local last: { [Visits.Card]: number } = {}
	local current, previous = 0, nil :: number?
	local lastShot = false
	local size = #pool.reads + #pool.records
	for _ = 1, 12 do
		local seen: { [string]: boolean } = {}
		local commands, shots = 0, 0
		for _ = 1, size do
			local card = Visits.draw(deck, draw)
			local signature: { string } = {}
			local hasShot = false
			for _, beat in card do
				table.insert(signature, table.concat({ beat.pitch, beat.yaw, beat.lean, beat.raise, beat.bend }, ","))
				if beat.shot then
					assert(not hasShot and beat.weight == 0, "duplicate or blended shot")
					hasShot = true
					shots += 1
				else
					assert(beat.weight > 0, "no time for work")
				end
				if beat.left then
					assert(round ~= technician, "tablet without garment")
				end
				if beat.command then
					commands += 1
				end
				assert(round == supervisor or not (beat.command or beat.across), "display check outside operations")
			end
			local key = table.concat(signature, "/")
			assert(#card >= 2 and not seen[key], "duplicate work sequence")
			seen[key] = true
			assert(not (lastShot and hasShot), "consecutive shots")
			lastShot = hasShot
			assert(last[card] == nil or deck.count - last[card] > Visits.Memory, "forgot recent work on refill")
			last[card] = deck.count
			if deck.count > 1 then
				local at = Rounds.nextStation(round, card, current, previous, draw)
				assert(at ~= current and at ~= previous, "immediate retrace")
				previous, current = current, at
			end
			assert((current == 0.5) == (card[1].command == true), "wrong command station")
		end
		assert(commands == (if round == supervisor then 1 else 0) and shots == #pool.records, "missing checks")
	end
end
math.randomseed(91)
for _, round in rounds do
	for _, side in { -1, 1 } do
		for _, at in round.stations do
			stationCheck(round, at, side)
		end
		stationCheck(supervisor, 0.5, side)
	end
	rotations(round, function(_n: number)
		return 1
	end)
	rotations(round, function(n: number)
		return n
	end)
	rotations(round, function(n: number)
		return math.random(n)
	end)
end
print("PASS three role decks, target geometry, recent protection, no retraces or consecutive shots")
