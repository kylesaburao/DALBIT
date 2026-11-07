--!strict
-- Offline tests for the stadium's laser engine wiring (brief 51 items 46, 64, 69 and 79; slice 5b): the venue's input
-- (studio/club/client/Show/Laser/LaserVenueInput.luau) on the real SeoulShowPlan and Kit, its host
-- (studio/club/client/Show/Laser/LaserHost.luau), and the ring-hung lasers on the ripple. It checks:
--   - LaserVenueInput.stadium: an emitter per plan laser row, each with a span, and the plan's anchors;
--   - LaserHost: the venue prepared once, a track's engine held while it plays, its onsets LaserEngine.onsets' over the
--     whole track;
--   - a ring-hung laser's beams aimed as the renderer aims them (LaserFan.writeEngine): from its mount lowered by the
--     ripple's whole travel (Kit's Ripple.Travel, the trough) to each beam's target, every Check.ClearanceBars bars of
--     every stadium track: each ray passes item 79's first-hit rule (LaserRay.passes) and, from that lowered mount to its
--     first hit, LaserClearance.check for the stadium (StadiumClearance) finds no Crowd, RigBand, Blocked or
--     BlockedLowest (items 69 and 46).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_stadium.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check, INFO lines with
-- the measurements, and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local LaserClearance = require("../../client/LaserClearance")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserRay = require("./LaserRay")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local RigRows = require("../../client/RigRows")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumClearance = require("./StadiumClearance")
local TrackData = require("../../client/Show/TrackData")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end
local warnings: { string } = {}
local function warn(reason: string, detail: string?)
	table.insert(warnings, if detail ~= nil then reason .. " " .. detail else reason)
end

local VENUE_ID = "hanmadang"
local venue = Kit.ShowVenues[VENUE_ID]
local P = SeoulShowPlan.Production
local input = LaserVenueInput.stadium(SeoulShowPlan, Kit, VENUE_ID, warn)

-- the input
do
	local rows = 0
	for _, row in P.Fixtures do
		rows += if row.Family == P.Names.Family.Laser then 1 else 0
	end
	local spans = true
	for i in input.emitters do
		spans = spans and input.spans[i] ~= nil
	end
	check(#input.emitters == rows and rows > 0, `an emitter per plan laser row ({#input.emitters} of {rows})`)
	check(spans, "every emitter has a span")
	local anchors = RigRows.stadiumAnchors(P.Anchors)
	check(
		input.anchors.ceiling == anchors.ceiling and input.anchors.stage.z == anchors.stage.z,
		"the anchors are the plan's"
	)
	check(input.venue == VENUE_ID, "the input names the venue")
end

-- the host
local host = LaserHost.new(input, Kit, warn)
local rig = LaserHost.rig(host)
check(rig ~= nil, "the host prepares the stadium")
check(LaserHost.rig(host) == rig, "the venue is prepared once")
local keys: { string } = {}
do
	local seen: { [string]: boolean } = {}
	for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	table.sort(keys)
end
check(#keys > 0, `the stadium's tracks ({#keys})`)
do
	local key = keys[1]
	local analysis: ShowTypes.TrackAnalysis = TrackData[key]
	local engine = LaserHost.engine(host, key, analysis)
	check(engine ~= nil and LaserHost.engine(host, key, analysis) == engine, "a track's engine is held while it plays")
	local onsets = LaserHost.onsets(host, key, analysis, 1)
	local own: { ShowTypes.Onset } = {}
	if engine ~= nil then
		local map = BeatMap.fromAnalysis(analysis)
		assert(map.ok and map.value ~= nil, key .. ": no beat map")
		local beats = map.value
		LaserEngine.onsets(engine, -math.huge, math.huge, function(beat: number): number
			return BeatMap.timeAt(beats, beat) :: number
		end, 1, own)
	end
	local same = onsets ~= nil and #onsets == #own
	if onsets ~= nil and same then
		for i, onset in onsets do
			same = same and onset.id == own[i].id and onset.time == own[i].time
		end
	end
	check(same, `the host's onsets are the engine's over the whole track ({#own})`)
end

-- the ring-hung lasers at the ripple's trough
local travel: number = venue.Ripple.Travel
local ringIds: { [string]: boolean } = {}
for _, ring in P.Rings do
	ringIds[ring.Id] = true
end
local hung: { [string]: boolean } = {}
for _, row in P.Fixtures do
	if row.Family == P.Names.Family.Laser and ringIds[(row :: any).Mount] == true then
		hung[row.BindingKey] = true
	end
end
local sets = LaserRay.stadium(SeoulShowPlan :: any, input.anchors, venue.Rig.Clearance, travel)
local clearance = StadiumClearance.venue(venue.Rig, travel)
do
	assert(rig ~= nil, "the stadium is prepared")
	local emitters = rig.layout.emitters
	local hungCount = 0
	for _, e in emitters do
		hungCount += if hung[e.id] then 1 else 0
	end
	check(hungCount > 0, `the plan's ring-hung lasers ({hungCount})`)
	local stepBars = Kit.LaserEngine.Engine.Check.ClearanceBars
	local rays, refused, findings = 0, 0, 0
	local why: { [string]: number } = {}
	for _, key in keys do
		local analysis: ShowTypes.TrackAnalysis = TrackData[key]
		local engine = LaserHost.engine(host, key, analysis)
		if engine ~= nil then
			local segments: { LaserClearance.Segment } = {}
			local barBeats = rig.barBeats
			local beat = engine.barStarts[1]
			while beat < engine.endBeat do
				local out = LaserEngine.evaluate(engine, { beat = beat, songTime = 0, reduceMotion = false }, nil)
				for i, beams in out.beams do
					local e = emitters[i]
					if hung[e.id] then
						local p = e.position
						local from = { x = p.x, y = p.y, z = p.z - travel }
						for _, b in beams do
							if b.lit then
								local dx, dy, dz = b.x - from.x, b.y - from.y, b.z - from.z
								local length = math.sqrt(dx * dx + dy * dy + dz * dz)
								dx, dy, dz = dx / length, dy / length, dz / length
								rays += 1
								local ok = LaserRay.passes(sets, from, dx, dy, dz, e.stage == true)
								refused += if ok then 0 else 1
								local d, hit = LaserRay.cast(sets, from, dx, dy, dz)
								if d ~= nil and hit ~= nil then
									local onRig = hit.kind == LaserRay.Kind.Halo or hit.kind == LaserRay.Kind.Corona
									table.insert(segments, {
										emitter = e.id,
										from = from,
										to = { x = from.x + dx * d, y = from.y + dy * d, z = from.z + dz * d },
										ends = if onRig then LaserClearance.End.Rig else LaserClearance.End.Open,
									})
								end
							end
						end
					end
				end
				beat += stepBars * barBeats
			end
			for _, finding in LaserClearance.check(clearance, segments) do
				local rule = finding.rule
				if
					rule == LaserClearance.Rule.Crowd
					or rule == LaserClearance.Rule.RigBand
					or rule == LaserClearance.Rule.Blocked
					or rule == LaserClearance.Rule.BlockedLowest
				then
					findings += 1
					local by = `{rule} {finding.kind} {finding.id}`
					why[by] = (why[by] or 0) + 1
				end
			end
		end
	end
	local named: { string } = {}
	for by, n in why do
		table.insert(named, `{by} x{n}`)
	end
	table.sort(named)
	print(`INFO ring-hung rays at the trough: {rays}, refused {refused}, findings {table.concat(named, ", ")}`)
	check(rays > 0, "the ring-hung lasers throw beams on the stadium's tracks")
	check(refused == 0, `every ring-hung ray from its trough mount passes the first-hit rule ({refused} of {rays})`)
	check(findings == 0, `every ring-hung ray from its trough mount clears the crowd and the rig ({findings})`)
end

print(`INFO warnings: {#warnings}`)
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} check(s) failed`)
end
