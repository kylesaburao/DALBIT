--!strict
-- Offline tests for the haze's swell into each drop (studio/club/client/HazeSwell.luau, brief 51 items 28, 71 and 73),
-- on small hand-made analyses and every track TrackData holds, with the values read from Kit.LaserEngine.Sections and
-- Kit.HazeSwell. They check only the user's rule: the swell rises over a build's last bar (a marked build's, or item
-- 73's lead-in before an unmarked drop), is full at the drop's downbeat, has eased back by Kit.HazeSwell.EaseBars bars
-- after it (2 to 4, item 28), and never passes the haze's own top. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/haze_swell.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local HazeSwell = require("../../client/HazeSwell")
local BeatMap = require("../../client/Show/BeatMap")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local ClubWarn = require("../../client/ClubWarn")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type TrackAnalysis = ShowTypes.TrackAnalysis

local SECTIONS: SectionMap.Params = Kit.LaserEngine.Sections
local PARAMS: HazeSwell.Params = Kit.HazeSwell
local BAR = SECTIONS.BarBeats
local LABEL = ShowNames.SectionLabel
local TOL = 1e-9
-- item 28's range for the ease back, in bars
local EASE_MIN, EASE_MAX = 2, 4
-- the hand-made tracks' beat, seconds
local BEAT_SECONDS = 0.5
-- the hand-made tracks: 32 bars of main (or build from bar 9), then 16 of drop
local DROP_BEAT = 32 * BAR
local END_BEAT = DROP_BEAT + 16 * BAR
-- the real tracks' sampling step, seconds
local SAMPLE_SECONDS = 0.25

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(what .. ": " .. a .. " vs " .. b, 2)
	end
end

-- a hand-made analysis: beats every BEAT_SECONDS from 0, downbeats every bar from 0, the sections given
type Part = { startBeat: number, endBeat: number, label: ShowTypes.SectionLabel }
local function analysisOf(sections: { Part }): TrackAnalysis
	local times, downbeats = {}, {}
	for i = 0, END_BEAT do
		table.insert(times, i * BEAT_SECONDS)
	end
	for b = 0, END_BEAT - 1, BAR do
		table.insert(downbeats, b)
	end
	local list: { ShowTypes.Section } = {}
	for _, s in sections do
		table.insert(
			list,
			{ startBeat = s.startBeat, endBeat = s.endBeat, label = s.label, energy = 1, confidence = 1 }
		)
	end
	return {
		key = "Synthetic",
		revision = 1,
		duration = END_BEAT * BEAT_SECONDS,
		beats = times,
		firstBeat = 0,
		downbeats = downbeats,
		phrases = { 0 },
		sections = list,
		curves = {},
		missing = {},
	}
end

local function compiled(analysis: TrackAnalysis): HazeSwell.Swell
	local made = HazeSwell.compile(analysis, SECTIONS, PARAMS)
	assert(made.ok, "compile refused the track")
	return made.value
end

local function at(swell: HazeSwell.Swell, beat: number): number
	return HazeSwell.at(swell, beat * BEAT_SECONDS)
end

-- the user's rule on one drop at DROP_BEAT: nothing before the last build bar, rising over it, full on the downbeat,
-- falling, and gone by EaseBars bars after the drop
local function ruleHolds(swell: HazeSwell.Swell, what: string)
	local rise, fall = DROP_BEAT - BAR, DROP_BEAT + PARAMS.EaseBars * BAR
	for beat = 0, rise, 1 / 4 do
		near(at(swell, beat), 0, what .. ": before the last build bar, beat " .. beat)
	end
	local last = 0
	for beat = rise, DROP_BEAT, 1 / 4 do
		local v = at(swell, beat)
		check(v >= last - TOL and v <= 1, what .. ": the rise falls or passes the top at beat " .. beat)
		last = v
	end
	near(at(swell, DROP_BEAT), 1, what .. ": full on the drop's downbeat")
	for beat = DROP_BEAT, fall, 1 / 4 do
		local v = at(swell, beat)
		check(v <= last + TOL and v >= 0, what .. ": the ease rises at beat " .. beat)
		last = v
	end
	for beat = fall, END_BEAT, 1 / 4 do
		near(at(swell, beat), 0, what .. ": not eased back by EaseBars bars after the drop, beat " .. beat)
	end
end

test("Kit's ease back is a whole count of bars in item 28's 2 to 4", function()
	local ease = PARAMS.EaseBars
	check(ease >= EASE_MIN and ease <= EASE_MAX and ease == math.floor(ease), "EaseBars " .. ease)
end)

test("a marked build swells over its last bar and eases back after the drop", function()
	ruleHolds(
		compiled(analysisOf({
			{ startBeat = 0, endBeat = 8 * BAR, label = LABEL.Main },
			{ startBeat = 8 * BAR, endBeat = DROP_BEAT, label = LABEL.Build },
			{ startBeat = DROP_BEAT, endBeat = END_BEAT, label = LABEL.Drop },
		})),
		"marked build"
	)
end)

test("an unmarked drop's lead-in (item 73) swells as a build does", function()
	ruleHolds(
		compiled(analysisOf({
			{ startBeat = 0, endBeat = DROP_BEAT, label = LABEL.Main },
			{ startBeat = DROP_BEAT, endBeat = END_BEAT, label = LABEL.Drop },
		})),
		"lead-in"
	)
end)

test("every real track's swell stays in 0..1 and is full on each drop after a build", function()
	local keys: { string } = {}
	for key in TrackData do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		local analysis = TrackData[key]
		local swell = compiled(analysis)
		local map = SectionMap.compile(analysis, SECTIONS)
		assert(map.ok, key .. ": no section map")
		local bars = map.value.bars
		for i = 2, #bars do
			if bars[i].dropStart and bars[i - 1].lastBuildBar then
				local t = BeatMap.timeAt(swell.beats, bars[i].startBeat)
				assert(t ~= nil, key .. ": the drop at bar " .. i .. " has no time")
				near(HazeSwell.at(swell, t), 1, key .. ": not full on the drop at bar " .. i)
			end
		end
		local t = 0
		while t <= analysis.duration do
			local v = HazeSwell.at(swell, t)
			check(v >= 0 and v <= 1, key .. ": swell " .. v .. " at " .. t)
			t += SAMPLE_SECONDS
		end
	end
end)

test("the host holds the playing track's swell; no track, an unknown one or a refused one is 0, warned once", function()
	local warnings: { string } = {}
	local good = analysisOf({
		{ startBeat = 0, endBeat = DROP_BEAT, label = LABEL.Main },
		{ startBeat = DROP_BEAT, endBeat = END_BEAT, label = LABEL.Drop },
	})
	local bad = table.clone(good)
	bad.beats = {}
	local host = HazeSwell.new(
		{ Good = good, Bad = bad },
		SECTIONS,
		PARAMS,
		ClubWarn.new("haze_swell", function(m: string)
			table.insert(warnings, m)
		end)
	)
	near(HazeSwell.level(host, "Good", DROP_BEAT * BEAT_SECONDS), 1, "the playing track's drop")
	near(HazeSwell.level(host, nil, DROP_BEAT * BEAT_SECONDS), 0, "no track")
	for _ = 1, 2 do
		near(HazeSwell.level(host, "Missing", DROP_BEAT * BEAT_SECONDS), 0, "unknown")
		near(HazeSwell.level(host, "Bad", DROP_BEAT * BEAT_SECONDS), 0, "refused")
	end
	check(#warnings == 2, "each warned once: " .. #warnings)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("haze_swell: " .. table.concat(failed, ", "))
end
