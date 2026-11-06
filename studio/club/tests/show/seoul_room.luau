--!strict
-- Offline tests for the Seoul 2100 stadium's room builder (studio/club/client/SeoulRoom.luau) on the real generated
-- data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit: one projector per laser
-- row with the row's binding key, the data's beam count, its azimuth's share of a turn and its half of the bowl;
-- the ArchDomains rows then the Towers.ArchDomains rows as domains, then the bars' ring last, the rows' ranks unchanged by it; the fixtures (one RoomLed
-- fixture per domain, each bar's BindingKey its azimuth-order sample); every scene's arch row moving RoomLed's levels for
-- the rig's and the bars' domains on a real session's frames; the blasts' emitters (StadiumBlastsPlan) and no haze zones; every Kit-sourced value (rows, semantic, flash, beats a
-- bar, the families' params) ECLIPSE's own, as EclipseRoom builds them over the house Plan; and the venue's RoomShow
-- compiling on a logged stadium track through the venue session (VenueTrack) with no warning, its lasers evaluating
-- every projector's rays in a cue with a row and its atmosphere off. The session's heads are ECLIPSE's (EclipseManifest
-- over the house Plan): the room reads only their score's cues and their flash onsets, and the stadium heads' config
-- over its own manifest is the runner's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/seoul_room.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host, KitShim) in as `...`. It prints
-- one line per test and ends with the totals; it exits with an error when a test fails. The counts are the data's
-- (brief 46's lasers), so a regenerated plan that changes them fails on purpose.
local SeoulRoom = require("../../client/SeoulRoom")
local EclipseRoom = require("../../client/EclipseRoom")
local SeoulManifest = require("../../client/SeoulManifest")
local EclipseManifest = require("../../client/EclipseManifest")
local BeatMap = require("../../client/Show/BeatMap")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumBlastsPlan = require("../../client/StadiumBlastsPlan")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")
local VenueShow = require("../../client/VenueShow")
local VenueStep = require("../../client/VenueStep")
local VenueTrack = require("../../client/VenueTrack")
local ArchFields = require("../../client/Show/ArchFields")
local RaveBuses = require("../../client/RaveBuses")
local RoomLed = require("../../client/RoomLed")
local ClubWarn = require("../../client/ClubWarn")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local TOL = 1e-9
local LASERS = 72
local BARS = 24
-- seconds past a frame's song time the levels are compared at: not whole beats, so a beat look isn't sampled in phase
local LEVEL_TIMES = { 0, 1.3, 2.9, 4.7, 7.1, 11.3 }
local DEGREES_A_TURN = 360 -- the data's Azimuth is degrees; its share of a turn is the projector's coordinate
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
		error(string.format("%s: expected %.12g, got %.12g", what, b, a), 2)
	end
end

-- a and b hold the same values, key by key, at any depth
local function same(a: unknown, b: unknown, what: string)
	if type(a) ~= "table" or type(b) ~= "table" then
		eq(a, b, what)
		return
	end
	local ta, tb = a :: { [unknown]: unknown }, b :: { [unknown]: unknown }
	for k, v in ta do
		same(v, tb[k], what .. "." .. tostring(k))
	end
	for k in tb do
		assert(ta[k] ~= nil, what .. "." .. tostring(k) .. ": missing")
	end
end

local said: { string } = {}
local function collect(message: string)
	table.insert(said, message)
end
local ROOM = SeoulRoom.build(SeoulPlan, Kit, collect)
local ECLIPSE = EclipseRoom.build(Plan, Kit)
local P = SeoulPlan.Production

-- the laser rows, in the rows' order
local function laserRows(): { SeoulManifest.FixtureRow }
	local out: { SeoulManifest.FixtureRow } = {}
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.Laser then
			table.insert(out, row)
		end
	end
	return out
end

test("the build warns nothing", function()
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
end)

test("one projector per laser row: its binding key, the data's beams, its azimuth's turn share and half", function()
	local rows = laserRows()
	eq(#rows, LASERS, "laser rows")
	local projectors = ROOM.lasers.projectors
	eq(#projectors, LASERS, "projectors")
	local sides = { [-1] = 0, [1] = 0 }
	for k, row in rows do
		local p = projectors[k]
		eq(p.id, row.BindingKey, "projector " .. k .. " id")
		eq(p.rayCount, P.LaserBeams, row.BindingKey .. " rays")
		near(p.coordinate, row.Azimuth / DEGREES_A_TURN, row.BindingKey .. " coordinate")
		eq(p.side, if p.coordinate < 1 / 2 then -1 else 1, row.BindingKey .. " side")
		sides[p.side] += 1
	end
	eq(sides[-1], LASERS / 2, "projectors in the first half")
	eq(sides[1], LASERS / 2, "projectors in the second half")
end)

local TOWER_ROWS = SeoulPlan.Towers.ArchDomains
local RIG = #P.ArchDomains

test("the domains are the ArchDomains rows, the tower rows, then the bars' ring", function()
	local domains = ROOM.arch.domains
	eq(#domains, RIG + #TOWER_ROWS + 1, "domains")
	local rows = table.move(TOWER_ROWS, 1, #TOWER_ROWS, RIG + 1, table.move(P.ArchDomains, 1, RIG, 1, {}))
	for k, row in rows do
		local d = domains[k]
		eq(d.id, row.id, "domain " .. k .. " id")
		eq(d.topology, row.topology, row.id .. " topology")
		eq(d.sampleCount, row.sampleCount, row.id .. " samples")
		eq(d.origin, row.origin, row.id .. " origin")
		eq(d.direction, row.direction, row.id .. " direction")
		eq(d.radius, row.radius, row.id .. " radius")
	end
	local bars = domains[#domains]
	eq(bars.id, SeoulRoom.BarDomain, "the bars' id")
	eq(bars.topology, RoomNames.DomainTopology.Ring, "the bars' topology")
	eq(bars.sampleCount, BARS, "the bars' samples")
	eq(bars.origin, 0, "the bars' origin")
	eq(bars.direction, 1, "the bars' direction")
	eq(bars.radius, 1, "the bars' radius")
end)

test("the rig's domains keep their ranks and senses beside the bars' ring", function()
	local withBars, alone =
		ArchFields.new(ROOM.arch.domains), ArchFields.new(table.move(ROOM.arch.domains, 1, RIG, 1, {}))
	assert(withBars.ok and alone.ok, "the rigs build")
	if withBars.ok and alone.ok then
		for k, slot in alone.value.slots do
			local other = withBars.value.slots[k]
			eq(other.id, slot.id, "slot " .. k)
			eq(other.rank, slot.rank, slot.id .. " rank")
			eq(other.sense, slot.sense, slot.id .. " sense")
		end
		-- the tower paths rank after every rig path (radius 1 ties by declaration), each rank above the rig's
		local top = 0
		for k = 1, RIG do
			top = math.max(top, alone.value.slots[k].rank)
		end
		for k = RIG + 1, RIG + #TOWER_ROWS do
			local slot = withBars.value.slots[k]
			eq(slot.id, TOWER_ROWS[k - RIG].id, "tower slot " .. k)
			assert(slot.rank > top, slot.id .. " ranks after the rig's")
			top = slot.rank
		end
	end
end)

test("the fixtures: one per domain, no glass, leak or inlay, each bar's key its sample in azimuth order", function()
	local fx = SeoulRoom.fixtures(SeoulPlan, Kit, RaveBuses.new().LED)
	local domains = ROOM.arch.domains
	eq(#fx.led.LedWalls, #domains, "LED fixtures")
	eq(#fx.led.LedWalls, RIG + #TOWER_ROWS + 1, "rig, tower and bars fixtures")
	for k, d in domains do
		local f = fx.led.LedWalls[k]
		eq(f.domainId, d.id, "fixture " .. k .. " domain")
		eq(f.key, d.id, "fixture " .. k .. " key")
		eq(f.cols, d.sampleCount, d.id .. " cols")
		eq(f.rows, 1, d.id .. " rows")
	end
	eq(#fx.led.Glass, 0, "glass")
	eq(#fx.led.Leak, 0, "leak")
	eq(fx.vip, nil, "inlay")
	local bars = fx.bars
	assert(bars ~= nil, "the bars")
	eq(bars.key, SeoulRoom.BarDomain, "the bars' key")
	local rows: { SeoulManifest.FixtureRow } = {}
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.LedBar then
			table.insert(rows, row)
		end
	end
	eq(#rows, BARS, "bar rows")
	local byAzimuth: { [number]: number } = {}
	for _, row in rows do
		local sample = bars.samples[row.BindingKey]
		assert(sample ~= nil, row.BindingKey .. " has a sample")
		eq(byAzimuth[sample], nil, "sample " .. sample .. " taken once")
		byAzimuth[sample] = row.Azimuth
	end
	for i = 2, BARS do
		assert(byAzimuth[i - 1] <= byAzimuth[i], "sample " .. i .. " follows the azimuth")
	end
end)

test("the emitters are the blasts plan's: the jets round the bowl and one confetti id, no sparks", function()
	local F = RoomNames.EventFamily
	same(ROOM.events.emitters, StadiumBlastsPlan.emitters(SeoulPlan), "emitters")
	eq(ROOM.events.emitters[F.Sparks], nil, "sparks")
end)

test("every Kit-sourced value is ECLIPSE's", function()
	same(ROOM.rows, ECLIPSE.rows, "rows")
	same(ROOM.semantic, ECLIPSE.semantic, "semantic")
	same(ROOM.lasers.params, ECLIPSE.lasers.params, "laser params")
	same(ROOM.arch.params, ECLIPSE.arch.params, "arch params")
	same(ROOM.events.params, ECLIPSE.events.params, "event params")
	same(ROOM.flash, ECLIPSE.flash, "flash")
	eq(ROOM.flashTolerance, ECLIPSE.flashTolerance, "flash tolerance")
	eq(ROOM.beatsPerBar, ECLIPSE.beatsPerBar, "beats a bar")
end)

-- the venue session's deps over the stadium's room and ECLIPSE's heads, its warnings into said
local function deps(): VenueTrack.Deps
	local cueKit = Kit.ClubLife.Show.Cues
	local cueParams: TrackCues.CueParams = {
		peakMargin = cueKit.PeakMargin,
		peakMax = cueKit.PeakMax,
		burstRise = cueKit.BurstRise,
		burstWindow = cueKit.BurstWindow,
		burstGap = cueKit.BurstGap,
	}
	return {
		venueId = Kit.ShowVenues.hanmadang.Id,
		show = { Heads = true },
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = EclipseManifest.build(Plan, Kit),
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		room = ROOM,
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, cueParams)
		end,
		warn = collect,
	}
end

-- the first cue with a room row, the middle of its span
local function rowTime(show: RoomShow.RoomShow): number?
	for _, entry in show.cues.entries do
		if entry.row ~= nil and entry.endTime > entry.startTime then
			return (entry.startTime + entry.endTime) / 2
		end
	end
	return nil
end

test("the room compiles on a stadium track and its lasers play every projector's rays", function()
	table.clear(said)
	local key = Kit.Sound.Party.Hanmadang[1]
	local analysis = TrackData[key]
	assert(analysis ~= nil, key .. ": no logged analysis")
	local d = deps()
	local warnOnce = ClubWarn.new("seoul_room", d.warn)
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }
	local t = VenueTrack.compile(d, key, analysis.duration, comfort, warnOnce)
	local show, beats = t.room, t.beats
	assert(show ~= nil, key .. ": no room (" .. table.concat(said, "; ") .. ")")
	assert(beats ~= nil, key .. ": no beat map")
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
	local at = rowTime(show)
	assert(at ~= nil, key .. ": no cue with a room row")
	local beat = BeatMap.beatAt(beats, at)
	assert(beat ~= nil, key .. ": no beat at the cue's middle")
	local now, next_ = BeatMap.timeAt(beats, math.floor(beat)), BeatMap.timeAt(beats, math.floor(beat) + 1)
	assert(now ~= nil and next_ ~= nil, key .. ": no beat period at the cue's middle")
	local row = RoomShow.evaluate(show, at, {
		beat = beat,
		beatSeconds = next_ - now,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 1,
		reduceMotion = false,
		flashMaxRate = comfort.flashMaxRate,
	})
	assert(row ~= nil, key .. ": no row at the cue's middle")
	local out = show.output
	eq(out.hasLasers, true, "lasers")
	eq(out.hasAtmosphere, false, "atmosphere")
	eq(#out.atmosphere, 0, "haze zones")
	eq(#out.lasers, LASERS, "laser frames")
	for _, frame in out.lasers do
		eq(#frame.rays, P.LaserBeams, frame.projectorId .. " rays")
	end
end)

-- every scene's row, forced on a real session's frames: which of the fixtures' levels move over LEVEL_TIMES. RoomLed's
-- table on its own bus is what the stadium's strips read. A row whose intensity is at or under Show.Arch's floor is flat
-- by ArchFields' rule (a level is floor + (intensity - floor) * shape, the floor min(floor, intensity)) on every domain,
-- ECLIPSE's too: such a scene holds its intensity, and every other scene moves every domain
test(
	"each scene's arch row reaches RoomLed for the rig's and the bars' domains: moving, or flat under the floor",
	function()
		table.clear(said)
		local key = Kit.Sound.Party.Hanmadang[1]
		local analysis = TrackData[key]
		assert(analysis ~= nil, key .. ": no logged analysis")
		local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }
		local session = VenueShow.new(deps())
		local stepper = VenueStep.new(session, TrackData, comfort)
		local fx = SeoulRoom.fixtures(SeoulPlan, Kit, RaveBuses.new().LED)
		local bus: RoomLed.LedBus = { led = nil }
		local led = RoomLed.new({ show = { Families = { LedWalls = true } }, groups = fx.led, warn = collect }, bus)
		local scenes: { string } = {}
		for scene in ROOM.rows do
			table.insert(scenes, scene)
		end
		table.sort(scenes)
		local base = analysis.duration / 2
		local floor = Kit.ClubLife.Show.Arch.floor
		local wrong: { string } = {}
		for _, scene in scenes do
			local seen: { [string]: { number } } = {}
			local moved: { [string]: boolean } = {}
			local written = 0
			local lastShares: { number }? = nil
			local sharesMoved = false
			for _, dt in LEVEL_TIMES do
				VenueStep.begin(stepper, key, base + dt, analysis.duration, true, scene :: ShowTypes.SceneId)
				local frame = VenueStep.frame(stepper)
				RoomLed.write(led, frame, false)
				local room = frame.room
				local shares = if room ~= nil then RoomLed.sharesOf(room.arch, SeoulRoom.BarDomain) else nil
				if shares ~= nil then
					if lastShares ~= nil then
						for i, v in shares do
							sharesMoved = sharesMoved or math.abs(v - lastShares[i]) > TOL
						end
					end
					lastShares = table.clone(shares)
				end
				local out = bus.led
				if out ~= nil then
					written += 1
					for k, levels in out do
						local last = seen[k]
						if last ~= nil then
							for i, v in levels do
								moved[k] = moved[k] == true or math.abs(v - last[i]) > TOL
							end
						end
						seen[k] = table.clone(levels)
					end
				end
			end
			local strips = 0
			for _, f in fx.led.LedWalls do
				if f.key ~= SeoulRoom.BarDomain and moved[f.key] == true then
					strips += 1
				end
			end
			local barsMoved = moved[SeoulRoom.BarDomain] == true
			local intensity = ROOM.rows[scene :: ShowTypes.SceneId].arch.intensity
			local flat = intensity <= floor
			print(
				string.format(
					"  %-12s intensity %.2f, strips moved %d of %d, bars moved %s, bars' accent shares moved %s",
					scene,
					intensity,
					strips,
					RIG + #TOWER_ROWS,
					tostring(barsMoved),
					tostring(sharesMoved)
				)
			)
			local right = written == #LEVEL_TIMES
				and strips == (if flat then 0 else RIG + #TOWER_ROWS)
				and barsMoved == not flat
			if not right then
				table.insert(wrong, scene)
			end
		end
		eq(#wrong, 0, "scenes that don't reach their domains (" .. table.concat(wrong, ", ") .. ")")
		eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("seoul_room: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
