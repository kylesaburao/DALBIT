--!strict
-- Offline tests for the Seoul 2100 stadium's blasts plan (studio/club/client/StadiumBlastsPlan.luau, brief 46 item 37) on
-- the real generated data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit's
-- Kit.ShowVenues.hanmadang.Blasts. It checks: a jet per Reveal and Haze row, ids in Azimuth order round the bowl; a stage
-- jet on the parapet (the plan's Spots.Stage) at its row's azimuth, one per DJ set, a pylon jet over its cabinet, in the
-- world's mapping, and each clear of every DJ stand; the confetti's rings are the 3 big rings only (brief 50 answer 19), one inside each of the three largest
-- annuli of SeoulShowPlan's Rings, and every ring's Head row stands in one of them; a column about 30 studs high; the
-- confetti's wedges under the rings, its speed landing in Land seconds, its rates summing to Density times the bands; the fog at about three times
-- ECLIPSE's puff size; ECLIPSE's values untouched by the merges; and the puff counts. Under seoul_mock's instances, on
-- the real StadiumBlasts, ClubBlasts and StadiumHaze: the puffs' count and emission, the FOG BLAST stream's emission, the
-- ambient cells' emission and ECLIPSE's spec with no fog. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stadium_blasts.luau kit studio/npc/tests/kit.luau studio/club/client/ClubBlasts.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumHaze.luau
-- The runner passes Kit's source, studio/npc/tests/kit.luau (the Roblox stubs' host) and the three runtime modules in as
-- `...` (KitShim, seoul_mock). It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local ClubBlastsConfig = require("../../client/ClubBlastsConfig")
local ClubBlastsNames = require("../../client/ClubBlastsNames")
local ClubLightsConfig = require("../../client/ClubLightsConfig")
local Mock = require("../../../context/tests/seoul_mock")
local RoomNames = require("../../client/Show/RoomNames")
local StadiumBlastsPlan = require("../../client/StadiumBlastsPlan")
local StadiumHazePlan = require("../../client/StadiumHazePlan")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc, clubBlastsSrc, stadiumBlastsSrc, stadiumHazeSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local TOL = 1e-6
local PYLON_JETS = 8
-- the user's "3 big rings only" (brief 50 answer 19): the client plan's Rings carry no role, so the count is the answer's
local BIG_RINGS = 3
-- the briefed look (brief 46 item 37's answers), each as a range: "about"
local COLUMN_MIN, COLUMN_MAX = 25, 35
local FOG_TIMES_MIN, FOG_TIMES_MAX = 2.5, 3.5
local B = Kit.ShowVenues.hanmadang.Blasts
local P = SeoulPlan.Production
local C = P.Spots.Floor.Centre
local STAGE = P.Spots.Stage
-- a stage jet per Reveal row, one per DJ set (brief 53)
local STAGE_JETS = #P.Spots.Sets
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.9g, got %.9g", what, b, a), 2)
	end
end

local function rowsOf(family: string): { [string]: typeof(P.Fixtures[1]) }
	local out = {}
	for _, row in P.Fixtures do
		if row.Family == family then
			out[row.BindingKey] = row
		end
	end
	return out
end

local LIFT = ClubBlastsConfig.Co2.Height
local JETS = StadiumBlastsPlan.jets(SeoulPlan, LIFT)

test("a jet per Reveal and Haze row, ids in Azimuth order, and SeoulRoom's event rows", function()
	eq(#JETS, STAGE_JETS + PYLON_JETS, "jets")
	local ids = StadiumBlastsPlan.jetIds(SeoulPlan)
	eq(#ids, #JETS, "ids")
	local byId = {}
	for _, row in P.Fixtures do
		byId[row.BindingKey] = row
	end
	local last = -1
	for i, id in ids do
		eq(JETS[i].id, id, "jet " .. i)
		local row = byId[id]
		assert(row.Family == P.Names.Family.Reveal or row.Family == P.Names.Family.Haze, id .. " family")
		assert(row.Azimuth >= last, id .. " out of azimuth order")
		last = row.Azimuth
	end
	local emitters = StadiumBlastsPlan.emitters(SeoulPlan)
	local F = RoomNames.EventFamily
	eq(#emitters[F.Jets], #ids, "jets row")
	eq(#emitters[F.Confetti], 1, "confetti row")
	eq(emitters[F.Sparks], nil, "no sparks")
end)

test("a stage jet stands on the parapet at its row's azimuth; a pylon jet over its cabinet", function()
	local reveal, haze = rowsOf(P.Names.Family.Reveal), rowsOf(P.Names.Family.Haze)
	local stage, pylon = 0, 0
	for _, jet in JETS do
		local x, y, z = jet.at.x, -jet.at.z, jet.at.y - SeoulPlan.Root.z
		local row = reveal[jet.id]
		if row ~= nil then
			stage += 1
			near(math.sqrt((x - C.x) ^ 2 + (y - C.y) ^ 2), STAGE.ParapetR, jet.id .. " radius")
			near(z, STAGE.ParapetTop + LIFT, jet.id .. " height")
			-- beside its reveal row, on the same bearing from the centre
			local gap = math.sqrt((x - row.Position.x) ^ 2 + (y - row.Position.y) ^ 2)
			assert(gap < P.Spots.Floor.InnerR - STAGE.ParapetR + 1, jet.id .. " is off its row's azimuth")
		else
			local cabinet = haze[jet.id]
			assert(cabinet ~= nil, jet.id .. " has no row")
			pylon += 1
			near(x, cabinet.Position.x, jet.id .. " x")
			near(y, cabinet.Position.y, jet.id .. " y")
			near(z, cabinet.Position.z + LIFT, jet.id .. " height")
		end
	end
	eq(stage, STAGE_JETS, "stage jets")
	eq(pylon, PYLON_JETS, "pylon jets")
	assert(STAGE.ParapetR < P.Spots.Floor.InnerR, "the parapet stands inside the stage's rim")
end)

test("every jet stands clear of every DJ stand, by more than the jet is wide at its nozzle", function()
	for _, jet in JETS do
		for _, set in P.Spots.Sets do
			for i, s in set.Stands do
				local gap = math.sqrt((jet.at.x - s.x) ^ 2 + (-jet.at.z - s.y) ^ 2)
				assert(gap > B.Co2.Size[1], jet.id .. " against " .. set.Id .. " stand " .. i .. ": " .. gap)
			end
		end
	end
end)

-- the BIG_RINGS annuli of SeoulShowPlan's Rings with the largest OuterR, inside out
local function bigAnnuli(): typeof(P.Rings)
	local all = table.clone(P.Rings)
	table.sort(all, function(a, b): boolean
		return a.OuterR > b.OuterR
	end)
	local big: typeof(P.Rings) = {}
	for i = BIG_RINGS, 1, -1 do
		table.insert(big, all[i])
	end
	return big
end

test("the confetti's rings are the 3 big rings only, one in each of the largest annuli, inside out", function()
	local rings = StadiumBlastsPlan.rings(SeoulPlan)
	local big = bigAnnuli()
	eq(#rings, BIG_RINGS, "rings")
	for i, ring in rings do
		local a = big[i]
		assert(
			ring.radius >= a.InnerR and ring.radius <= a.OuterR,
			"ring " .. i .. " in " .. a.Id .. ": " .. ring.radius
		)
	end
	-- the smaller annuli carry no ring heads, so no confetti falls under them
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.Head and row.Group == P.Names.Group.Ring then
			local r = math.sqrt((row.Position.x - C.x) ^ 2 + (row.Position.y - C.y) ^ 2)
			local inBig = false
			for _, a in big do
				inBig = inBig or (r >= a.InnerR and r <= a.OuterR)
			end
			assert(inBig, row.BindingKey .. " at " .. r .. " is under a big ring")
		end
	end
end)

test(
	"the jets' merge takes Speed, Size, Brightness and LightInfluence from Kit and keeps ECLIPSE's Rate; the column is about 30 studs high",
	function()
		local original = table.clone(ClubBlastsConfig.Co2)
		local co2 = StadiumBlastsPlan.co2(ClubBlastsConfig.Co2, B)
		-- a merge that dropped LightInfluence would leave ECLIPSE's, greying the jets again
		eq(co2.LightInfluence, B.Co2.LightInfluence, "light influence")
		eq(table.isfrozen(ClubBlastsConfig.Co2), true, "ECLIPSE's table stays frozen")
		for key, value in original do
			eq(ClubBlastsConfig.Co2[key], value, "ECLIPSE's " .. key .. " unchanged by the call")
		end
		eq(co2.Speed, B.Co2.Speed, "speed")
		eq(co2.Size, B.Co2.Size, "size")
		eq(co2.Rate, ClubBlastsConfig.Co2.Rate, "the stadium's jets take ECLIPSE's rate")
		eq(co2.Brightness, B.Co2.Brightness, "brightness")
		eq(co2.Drag, ClubBlastsConfig.Co2.Drag, "drag")
		eq(ClubBlastsConfig.Co2.Speed[1] ~= co2.Speed[1], true, "ECLIPSE's speed is its own")
		eq(ClubBlastsConfig.Co2.LightInfluence ~= co2.LightInfluence, true, "ECLIPSE's light influence is its own")
		-- under Drag a puff rises speed / Drag * (1 - exp(-Drag * life))
		local middle = (co2.Speed[1] + co2.Speed[2]) / 2
		local life = (co2.Life[1] + co2.Life[2]) / 2
		local column = middle / co2.Drag * (1 - math.exp(-co2.Drag * life))
		assert(column >= COLUMN_MIN and column <= COLUMN_MAX, "column " .. column)
	end
)

test("the confetti: wedges under the rings, Land seconds at the middle speed, rates of Density", function()
	local cfg = ClubBlastsConfig.Confetti
	local confetti = StadiumBlastsPlan.confetti(SeoulPlan, cfg, B)
	local rings = StadiumBlastsPlan.rings(SeoulPlan)
	local falls = StadiumBlastsPlan.falls(SeoulPlan, cfg, B)
	local W = B.Confetti
	eq(#falls, #rings * W.Wedges, "wedges")
	eq(confetti.Size, W.Size, "size")
	eq(confetti.Rate, cfg.Rate, "ECLIPSE's other values")
	assert(cfg.Size ~= W.Size, "ECLIPSE's size is its own")
	local middle = (confetti.Speed[1] + confetti.Speed[2]) / 2
	local lowest = rings[1].z - W.BelowRing - P.Spots.Floor.Z
	for _, ring in rings do
		lowest = math.min(lowest, ring.z - W.BelowRing - P.Spots.Floor.Z)
	end
	near(middle * W.Land, lowest, "falls the height in Land")
	local total = 0
	for k, f in falls do
		eq(f.life, W.Land, "life")
		total += f.rate
		local ring = rings[math.floor((k - 1) / W.Wedges) + 1]
		local r = math.sqrt((f.centre.x - C.x) ^ 2 + (-f.centre.z - C.y) ^ 2)
		near(r, ring.radius, "wedge " .. k .. " radius")
		near(f.centre.y, SeoulPlan.Root.z + ring.z - W.BelowRing + cfg.Depth / 2, "wedge " .. k .. " height")
		near(f.size.y, cfg.Depth, "wedge " .. k .. " depth")
		near(f.size.x, W.BandWidth, "wedge " .. k .. " width")
	end
	local band = 0
	for _, ring in rings do
		band += 2 * math.pi * ring.radius * W.BandWidth
	end
	near(total, W.Density * band, "rates")
end)

test("the fog is about three times ECLIPSE's puff; puff counts", function()
	local times = B.Fog.Size / Kit.Detail.HAZE_SIZE
	assert(times >= FOG_TIMES_MIN and times <= FOG_TIMES_MAX, "fog size " .. times)
	-- the rule on the test's own round numbers
	local burst, peakBurst = 40, 3
	eq(StadiumBlastsPlan.puffCount(burst, peakBurst, false, 1, 1), burst, "a puff")
	eq(StadiumBlastsPlan.puffCount(burst, peakBurst, true, 1, 1), burst * peakBurst, "a peak's")
	eq(StadiumBlastsPlan.puffCount(burst, peakBurst, false, 1 / 2, 1), burst / 2, "at reduce motion's share")
	eq(StadiumBlastsPlan.puffCount(burst, peakBurst, false, 1, 1 / 2), burst / 2, "at the puff share")
	eq(StadiumBlastsPlan.puffCount(burst, peakBurst, true, 1 / 2, 1 / 2), burst * peakBurst / 4, "a peak's at both")
	eq(StadiumBlastsPlan.puffCount(1, 1, false, 1 / 100, 1), 1, "at least one")
end)

-- the runtime modules under seoul_mock, with what a stadium frame needs and nothing more: a Kit whose white can Lerp
-- (neither stand-in colour does), and stand-ins for the event paths this test doesn't drive
local RAVE = Kit.ClubLife.Rave.Haze
local VENUE = Kit.ShowVenues.hanmadang
local MADE = ClubBlastsNames.Made
local Vector3Mock = Mock.load("return Vector3", "Vector3", {})
Vector3Mock.one = Vector3Mock.new(1, 1, 1)

local function signal(): any
	local fns: { (...any) -> () } = {}
	return {
		Connect = function(_: any, fn: (...any) -> ()): any
			table.insert(fns, fn)
			return {
				Disconnect = function(_: any)
					table.remove(fns, table.find(fns, fn))
				end,
			}
		end,
		Fire = function(_: any, ...: any)
			for _, fn in table.clone(fns) do
				fn(...)
			end
		end,
	}
end

local plainColor = Mock.load("return Color3.new(1, 1, 1)", "White", {})
local mockKit: any = setmetatable({
	LightColorLed = {
		Lerp = function(): any
			return plainColor
		end,
	},
}, { __index = Kit })

local players = Mock.new("Players")
players.Parent = Mock.game
local replicated = Mock.new("ReplicatedStorage")
replicated.Parent = Mock.game
rawset(replicated, "ChildAdded", signal())
rawset(Mock.workspace, "GetServerTimeNow", function(): number
	return 0
end)

local modules: { [string]: any } = {
	BlastsPeakStep = {
		new = function(): any
			return {}
		end,
		mapName = function(): string?
			return nil
		end,
		step = function() end,
		idle = function() end,
	},
	ClubBlastsConfig = ClubBlastsConfig,
	ClubBlastsJets = require("../../client/ClubBlastsJets"),
	ClubBlastsLayout = require("../../client/ClubBlastsLayout"),
	ClubBlastsNames = ClubBlastsNames,
	ClubClientNames = require("../../client/ClubClientNames"),
	ClubLightsConfig = ClubLightsConfig,
	ClubLightsNames = require("../../client/ClubLightsNames"),
	ClubLightsRules = require("../../client/ClubLightsRules"),
	ClubWarn = require("../../client/ClubWarn"),
	RaveRigNames = require("../../client/RaveRigNames"),
	RoomBlasts = {
		new = function(): any
			return {}
		end,
	},
	StadiumBlastsPlan = StadiumBlastsPlan,
	StadiumHazePlan = StadiumHazePlan,
	VenueColours = {},
	VenueEvent = {
		new = function(): any
			return {}
		end,
		on = function(): boolean
			return false
		end,
	},
	VenueShow = {},
	["Show/RoomTypes"] = {},
	["../DalbitMix/ListenerClock"] = {
		-- the test's clock is the mock workspace's, undelayed (the listener buffer is ListenerClock's own test's)
		now = function(): number
			return Mock.workspace:GetServerTimeNow()
		end,
	},
	["../DalbitShared/Kit"] = mockKit,
	["../DalbitShared/Scope"] = require("../../../services/ReplicatedStorage/DalbitShared/Scope"),
}
local ClubBlasts = Mock.load(clubBlastsSrc, "ClubBlasts", modules)
modules.ClubBlasts = ClubBlasts
local StadiumHaze = Mock.load(stadiumHazeSrc, "StadiumHaze", modules)
modules.StadiumHaze = StadiumHaze
local StadiumBlasts = Mock.load(stadiumBlastsSrc, "StadiumBlasts", modules)

-- the stadium's real blasts, with its Config in place, each fog point's puffs counted
local venueConfig = Mock.new("Configuration")
venueConfig.Name = VENUE.Names.Config
venueConfig:SetAttribute(ClubBlastsNames.Life.SeekJump, 1)
rawset(venueConfig, "AttributeChanged", signal())
venueConfig.Parent = replicated
local stadium = StadiumBlasts.start({
	venueId = VENUE.Id,
	entry = VENUE,
	plan = SeoulPlan,
	session = {
		blastsSource = function(): any
			return {}
		end,
	},
	colours = { palette = { white = {} }, wash = {} },
	warn = function(message: string)
		error(message)
	end,
})
assert(stadium ~= nil, "the stadium's blasts started")

local function fogPoints(): { any }
	local out: { any } = {}
	for _, child in Mock.workspace:FindFirstChild(StadiumBlastsPlan.Names.Folder):GetChildren() do
		if child.Name == MADE.Fog then
			table.insert(out, child)
		end
	end
	return out
end

-- each fog point's puffs in one frame fired at intensity
local function emittedAt(intensity: number): { number }
	local counts: { number } = {}
	for _, point in fogPoints() do
		rawset(point:FindFirstChild(MADE.FogPuff), "Emit", function(_: any, count: number)
			table.insert(counts, count)
		end)
	end
	local music = { TimePosition = 0, IsPlaying = true, PlaybackSpeed = 1 }
	StadiumBlasts.frame(stadium, music, nil, false, 0, { { intensity = intensity } })
	return counts
end

test("a show's puff blows the Kit share of Rave's Burst and PeakBurst, so a full count blows out white", function()
	local peak = Kit.ClubLife.Show.Atmosphere.Puffs.PeakPuff
	local share = B.Fog.PuffShare
	assert(share > 0 and share < 1, "PuffShare lowers the count")
	local points = #JETS
	local peakCounts, plainCounts = emittedAt(peak), emittedAt(peak / 2)
	eq(#peakCounts, points, "every point blows on a peak")
	eq(#plainCounts, points, "every point blows off a peak")
	for i = 1, points do
		eq(peakCounts[i], math.round(RAVE.Burst * RAVE.PeakBurst * share), "a peak's puff")
		eq(plainCounts[i], math.round(RAVE.Burst * share), "a plain puff")
	end
end)

test(
	"the puff emitter takes Rave's Emission and the FOG BLAST's stream the venue Haze's: neither takes the other's",
	function()
		assert(RAVE.Emission ~= VENUE.Haze.Emission, "the two sources differ, so these pins tell them apart")
		for _, point in fogPoints() do
			local puffs, stream = point:FindFirstChild(MADE.FogPuff), point:FindFirstChild(MADE.FogBlast)
			eq(puffs.LightEmission, RAVE.Emission, "BlastFogPuff")
			eq(stream.LightEmission, VENUE.Haze.Emission, "BlastFogStream")
			eq(stream.Rate, B.Fog.Rate, "the stream's rate")
			eq(stream.Speed.Min, ClubLightsConfig.FogSpeed, "the stream's speed")
		end
	end
)

test("the ambient haze cells keep the venue Haze's Emission, so a puff's retune never dims the bowl's haze", function()
	local handle = StadiumHaze.start(SeoulPlan, VENUE.Haze, error, RAVE.Tone)
	local cells = handle.folder:GetChildren()
	eq(#cells, #StadiumHazePlan.cells(SeoulPlan, VENUE.Haze), "cells")
	for _, cell in cells do
		eq(cell:FindFirstChild(StadiumHaze.Names.Emitter).LightEmission, VENUE.Haze.Emission, "a cell")
	end
	StadiumHaze.stop(handle)
end)

test(
	"ECLIPSE's spec makes no fog: a venue with none gets no fog parts, and a stray puff warns and emits nothing",
	function()
		local life = Mock.new("Folder")
		rawset(replicated, "WaitForChild", function(): any
			return life
		end)
		rawset(replicated, "DalbitShared", { Kit = "DalbitKit", Plan = "DalbitPlan", BuildingFrame = "DalbitFrame" })
		modules.DalbitKit, modules.DalbitPlan = mockKit, require("../../../build/Plan")
		-- the building frame's number forms, its Vector3 the mock's (ClubBlasts places ECLIPSE through Kit.Building)
		local frame = require("../../../build/BuildingFrame")
		local vector3 = Mock.load("return Vector3", "Vector3", {})
		modules.DalbitFrame = {
			toWorld = function(f: any, x: number, y: number, z: number): any
				return vector3.new(frame.plateToWorld(f, x, y, z))
			end,
			yawRadians = frame.yawRadians,
		}
		ClubBlasts.start()
		local folder = Mock.workspace:FindFirstChild(MADE.Folder)
		assert(folder ~= nil, "ECLIPSE's folder")
		local nozzles = 0
		for _, child in folder:GetChildren() do
			assert(child.Name ~= MADE.Fog, "a fog point in ECLIPSE")
			if child:FindFirstChild(MADE.Jet) ~= nil then
				nozzles += 1
			end
		end
		eq(nozzles, ClubBlastsConfig.Co2.Nozzles, "ECLIPSE's nozzles")
		ClubBlasts.stop()
		Mock.clearWarnings()
		local bare = ClubBlasts.new({
			folderName = "NoFog",
			nozzles = {},
			falls = {},
			co2 = ClubBlastsConfig.Co2,
			confetti = ClubBlastsConfig.Confetti,
			reduceShare = ClubBlastsConfig.ReduceShare,
			white = plainColor,
			jetTexture = "",
			calm = function(): boolean
				return false
			end,
			startAccent = plainColor,
			accent = function(): any
				return plainColor
			end,
		})
		bare.puff(1, plainColor)
		eq(#Mock.warnings, 1, "one warning")
		bare.stop()
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadium_blasts: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
