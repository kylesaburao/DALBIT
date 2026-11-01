-- Offline tests for the street soundscape's rules and values (studio/sound/client/StreetSoundRules.luau,
-- StreetSoundConfig.luau, StreetSoundNames.luau; brief 34 item 3): which zone a plan point is in, each zone's points
-- from the real DistrictPlan, the cells, the siren scheduler, and the crossing cue timeline, checked against
-- CarModel.phase (the lamps' own clock). Run from the repo root:
--     luau studio/sound/tests/streetsound.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../client/StreetSoundRules")
local Config = require("../client/StreetSoundConfig")
local Names = require("../client/StreetSoundNames")
local DP = require("../../context/DistrictPlan")
local CarModel = require("../../context/CarModel")

local Z = Names.Zone
local CUE = Names.Cue

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- Kit.Audio.spread's rule (the server passes Kit's own): the rect cut into the fewest equal cells no longer than
-- spacing, a point at each centre
local function spread(r, spacing, z)
	local nx = math.max(1, math.ceil((r[3] - r[1]) / spacing))
	local ny = math.max(1, math.ceil((r[4] - r[2]) / spacing))
	local out = {}
	for i = 1, nx do
		for j = 1, ny do
			table.insert(out, { r[1] + (i - 0.5) * (r[3] - r[1]) / nx, r[2] + (j - 0.5) * (r[4] - r[2]) / ny, z })
		end
	end
	return out
end

local function centre(r)
	return (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
end

local function inside(r, x, y)
	return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4]
end

local EAR = 5 -- a stand-in ear height: the tests check heights relative to it

local spacing = {}
for name, zone in Config.Zones do
	spacing[name] = zone.far
end
local points = Rules.points(DP, spread, spacing, EAR)

test("zoneOf: the market, the pool, a street, a sidewalk and off the street", function()
	eq(Rules.zoneOf(DP, centre(DP.SUNKEN.rect)), Z.Market, "the sunken market's centre")
	eq(Rules.zoneOf(DP, centre(DP.PLAZAS.pool)), Z.Pool, "the moon pool's centre")
	eq(Rules.zoneOf(DP, centre(DP.STREETS[1].rect)), Z.Street, "the first street's centre")
	eq(Rules.zoneOf(DP, centre(DP.SIDEWALKS[1])), Z.Street, "the first sidewalk's centre")
	eq(Rules.zoneOf(DP, 1e6, 1e6), nil, "a point far off the district")
end)

test("the market's points lie over the sunken market at its floor's ear height", function()
	truthy(#points[Z.Market] > 0, "no market points")
	for _, p in points[Z.Market] do
		truthy(inside(DP.SUNKEN.rect, p[1], p[2]), "a market point outside SUNKEN.rect")
		eq(p[3], DP.GROUND_Z + DP.SUNKEN.z + EAR, "a market point's height")
	end
end)

test("one sizzle point at each stall's centre, at the market's floor", function()
	eq(#points[Z.Stalls], #DP.SUNKEN.stalls, "stall points")
	for i, r in DP.SUNKEN.stalls do
		local x, y = centre(r)
		eq(points[Z.Stalls][i][1], x, "stall " .. i .. " x")
		eq(points[Z.Stalls][i][2], y, "stall " .. i .. " y")
		eq(points[Z.Stalls][i][3], DP.GROUND_Z + DP.SUNKEN.z + EAR, "stall " .. i .. " height")
	end
end)

test("the pool's points lie over the moon pool at the street's ear height", function()
	truthy(#points[Z.Pool] > 0, "no pool points")
	for _, p in points[Z.Pool] do
		truthy(inside(DP.PLAZAS.pool, p[1], p[2]), "a pool point outside PLAZAS.pool")
		eq(p[3], DP.GROUND_Z + DP.LEVELS.street + EAR, "a pool point's height")
	end
end)

test("the street bed and the sirens lie on the street only, over the road", function()
	for _, name in { Z.Street, Z.Siren } do
		truthy(#points[name] > 0, "no " .. name .. " points")
		for _, p in points[name] do
			eq(Rules.zoneOf(DP, p[1], p[2]), Z.Street, name .. " point's zone")
			eq(p[3], DP.GROUND_Z + DP.GROUND.road_z + EAR, name .. " point's height")
		end
	end
	truthy(#points[Z.Siren] < #points[Z.Street], "the sirens are sparser than the street bed")
end)

test("cells: every point once, each in its own cell, keys in order", function()
	local size = 400
	local all = points[Z.Street]
	local cells = Rules.cells(all, size)
	local count = 0
	for i, cell in cells do
		if i > 1 then
			truthy(cells[i - 1].key < cell.key, "cell keys out of order")
		end
		for _, p in cell.points do
			count += 1
			local key = math.floor(p[1] / size) .. Names.Separator .. math.floor(p[2] / size)
			eq(key, cell.key, "a point's cell")
		end
	end
	eq(count, #all, "points in cells")
end)

test("sirens: the delay spans every's bounds and the pick stays in range", function()
	local every = Config.Zones[Z.Siren].every
	truthy(every ~= nil and every[1] > 0 and every[1] < every[2], "the siren's every bounds")
	eq(
		Rules.sirenDelay(every, function(lo, _)
			return lo
		end),
		every[1],
		"the shortest wait"
	)
	eq(
		Rules.sirenDelay(every, function(_, hi)
			return hi
		end),
		every[2],
		"the longest wait"
	)
	eq(
		Rules.sirenPick(5, function(lo, _)
			return lo
		end),
		1,
		"the first set"
	)
	eq(
		Rules.sirenPick(5, function(_, hi)
			return hi
		end),
		5,
		"a draw at the top stays the last set"
	)
	eq(
		Rules.sirenPick(5, function()
			return 3.7
		end),
		3,
		"a draw in the middle"
	)
end)

-- the crossing cues against CarModel.phase over two cycles at every node's offset
local SIG = CarModel.signals(DP)
local STEADY = 1
local HZ = DP.TRAFFIC.flash_hz
-- the walk phase's name (Kit.Streets.WalkPhase): the phase the crossings' walk heads follow, the plan's last
local WALK = DP.SIGNALS.phases[#DP.SIGNALS.phases].name

test("the cue timeline: the chime first, ticks through the green, a beep per lamp change in the flash", function()
	local ph = SIG.phases[WALK]
	truthy(ph ~= nil, "no walk phase " .. tostring(WALK))
	local beat, cue = Rules.crossingCue(0, ph.green, ph.amber, STEADY, HZ)
	eq(beat, 0, "the walk's first beat")
	eq(cue, CUE.Chime, "the walk's first cue")
	beat, cue = Rules.crossingCue(STEADY, ph.green, ph.amber, STEADY, HZ)
	eq(beat, 1, "the second beat")
	eq(cue, CUE.Tick, "the second cue")
	local a, ca = Rules.crossingCue(ph.green, ph.green, ph.amber, STEADY, HZ)
	local b = Rules.crossingCue(ph.green + 1 / (2 * HZ), ph.green, ph.amber, STEADY, HZ)
	eq(ca, CUE.Flash, "the flash's cue")
	truthy(a ~= nil and a < 0, "flash beats are negative")
	eq(b, a - 1, "one beep per lamp change")
	eq(select(2, Rules.crossingCue(ph.amber, ph.green, ph.amber, STEADY, HZ)), nil, "silent after the flash")
	eq(select(2, Rules.crossingCue(-1, ph.green, ph.amber, STEADY, HZ)), nil, "silent before the walk")
end)

test("the cues follow CarModel.phase for every phase at every node: green ticks, amber beeps, red silent", function()
	for _, ph in SIG.phases do
		for id, off in SIG.offsets do
			for t = 0, 2 * SIG.cycle, 0.05 do
				local state = CarModel.phase(SIG, off, ph, t)
				local rel = Rules.walkRel(t, off, SIG.cycle, ph.start)
				local beat, cue = Rules.crossingCue(rel, ph.green, ph.amber, STEADY, HZ)
				if state == "green" then
					truthy(
						cue == CUE.Chime or cue == CUE.Tick,
						"node " .. id .. " t " .. t .. ": a green without a tick"
					)
					truthy(beat ~= nil and beat >= 0, "a green beat is not negative")
				elseif state == "amber" then
					eq(cue, CUE.Flash, "node " .. id .. " t " .. t .. ": an amber's cue")
				else
					eq(cue, nil, "node " .. id .. " t " .. t .. ": a red's cue")
				end
			end
		end
	end
end)

test("the config: every zone ordered once, own asset keys known, frozen", function()
	eq(table.isfrozen(Config), true, "Config frozen")
	eq(table.isfrozen(Config.Zones), true, "Zones frozen")
	local seen = {}
	for _, name in Config.Order do
		truthy(Config.Zones[name] ~= nil, "Order names an unknown zone " .. name)
		truthy(seen[name] == nil, "Order repeats " .. name)
		seen[name] = true
	end
	for name, zone in Config.Zones do
		truthy(seen[name], "zone " .. name .. " is not in Order")
		truthy(zone.near > 0 and zone.near < zone.far, "zone " .. name .. "'s roll-off")
		truthy(#zone.sounds > 0, "zone " .. name .. " has no sounds")
		for _, s in zone.sounds do
			truthy(s.volume > 0 and s.volume <= 1, "zone " .. name .. "'s " .. s.key .. " volume")
		end
	end
	for key in Names.Asset do
		truthy(Config.Assets[key] ~= nil, "no asset for " .. key)
	end
	truthy(Config.Assets[Config.Crossing.chime.key] ~= nil, "the chime's asset")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("streetsound: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
