--!strict
-- Offline tests for the laser engine's per-track score (studio/club/client/Show/Laser/LaserScore.luau, brief 51 items
-- 22 to 25, 29 to 37, 41, 47, 50, 52 and 54 to 57; brief 55 items 2 to 4) and its names (LaserNames), on every track TrackData holds, with
-- the section map and the tuning read from Kit.LaserEngine and Kit.LaserTracks. Each test names the failure it
-- catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_score.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserScore.luau
-- The runner passes Kit's source, the Roblox stubs' host and LaserScore's own text in as `...`. It prints one line per
-- test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, scoreSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserScore = require("../../client/Show/Laser/LaserScore")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local TrackData = require("../../client/Show/TrackData")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type Score = LaserScore.Score
type Slot = LaserScore.Slot
type Map = SectionMap.Map

local SECTIONS: SectionMap.Params = Kit.LaserEngine.Sections
local TUNING: LaserScore.Tuning = Kit.LaserEngine.Score
local TRACKS: LaserScore.Tracks = Kit.LaserTracks
local PHASE = LaserNames.Phase
local GENRE = LaserNames.Genre
local COLOUR = LaserNames.Colour
-- the phases whose shape length follows the genre rule (a build or between segment runs whole)
local RULED = { PHASE.Intro, PHASE.Calm, PHASE.Main, PHASE.Drop, PHASE.Rest }
-- the text a random draw would need in the score's source, and the evaluate functions that must hold no pick
local RANDOM_TEXT = { "math.random", "Random.new" }
local KEYED = "KeyedRandom"
local EVALUATE = { "function LaserScore.slotAt", "function LaserScore.reducedAt" }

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

local KEYS: { string } = {}
for key in TrackData do
	table.insert(KEYS, key)
end
table.sort(KEYS)

local function inputOf(map: Map, tracks: LaserScore.Tracks): LaserScore.Input
	local bpm = BeatMap.meanBpm(TrackData[map.trackKey])
	-- the first drop stands in for the venue's peak source, so the burst is exercised
	return { map = map, tracks = tracks, tuning = TUNING, bpm = bpm or 0, peakBeats = { map.dropBeats[1] } }
end

local MAPS: { [string]: Map } = {}
local SCORES: { [string]: Score } = {}
for _, key in KEYS do
	local mapOutcome = SectionMap.compile(TrackData[key], SECTIONS)
	if mapOutcome.ok then
		MAPS[key] = mapOutcome.value
		local outcome = LaserScore.compile(inputOf(mapOutcome.value, TRACKS))
		if outcome.ok then
			SCORES[key] = outcome.value
		end
	end
end

local function eachScore(fn: (key: string, score: Score, map: Map) -> ())
	for _, key in KEYS do
		local score = SCORES[key]
		check(score ~= nil, key .. ": no score")
		fn(key, score, MAPS[key])
	end
end

test("every real track scores (catches a score that refuses a track the venues play)", function()
	for _, key in KEYS do
		check(SCORES[key] ~= nil, key .. ": compile refused it")
	end
end)

test("slots cover the whole track with no gap or overlap (catches a stretch with no look)", function()
	eachScore(function(key, score, map)
		local nextBar = 1
		for i, slot in score.slots do
			check(slot.startBar == nextBar and slot.bars >= 1, key .. ": slot " .. i .. " doesn't follow on")
			check(slot.startBeat == map.bars[slot.startBar].startBeat, key .. ": slot " .. i .. " start off its bar")
			check(slot.endBeat == map.bars[slot.startBar + slot.bars - 1].endBeat, key .. ": slot " .. i .. " end")
			nextBar += slot.bars
		end
		check(nextBar == #map.bars + 1 and score.slots[#score.slots].endBeat == map.endBeat, key .. ": not to the end")
	end)
end)

test("shapes change only on bar lines of their length (catches a shape cut off its grid)", function()
	eachScore(function(key, score)
		local buildHero: { [number]: LaserNames.Shape? } = {}
		for i, slot in score.slots do
			local offset = slot.startBar - slot.segmentBar
			if slot.phase == PHASE.Build then
				-- a build holds one shape, its slots a step or its last bar each
				check(slot.bars <= SECTIONS.BuildStepBars, key .. ": build slot longer than a step")
				if offset == 0 then
					buildHero[slot.segmentBar] = slot.hero
				end
				check(slot.hero == buildHero[slot.segmentBar], key .. ": build changed shape mid-build")
			else
				check(
					offset % slot.shapeBars == 0,
					key .. ": slot " .. i .. " off its " .. slot.shapeBars .. "-bar grid"
				)
				check(slot.bars <= slot.shapeBars, key .. ": slot " .. i .. " longer than its shape")
			end
		end
	end)
end)

test("EDM drops change shape every Fast bars and techno never runs on Fast (catches the genre lengths)", function()
	local edmDrops, technoSlots = 0, 0
	eachScore(function(key, score)
		for _, slot in score.slots do
			if table.find(RULED, slot.phase) == nil then
				continue
			end
			if score.genre == GENRE.Techno then
				technoSlots += 1
				check(slot.shapeBars == TUNING.ShapeBars.Slow, key .. ": techno shape not Slow")
				check(slot.shapeBars ~= TUNING.ShapeBars.Fast, key .. ": techno shape on Fast bars")
			elseif slot.phase == PHASE.Drop then
				edmDrops += 1
				check(slot.shapeBars == TUNING.ShapeBars.Fast, key .. ": EDM drop shape not Fast")
			end
		end
	end)
	check(edmDrops > 0 and technoSlots > 0, "no EDM drop or no techno track in the data")
end)

test("a build ends with the dark beat right before the drop's downbeat (catches a missing pause)", function()
	local pauses = 0
	eachScore(function(key, score)
		for i, slot in score.slots do
			local nextSlot = score.slots[i + 1]
			local beforeDrop = slot.phase == PHASE.Build and slot.lastBuildBar and nextSlot ~= nil
			if beforeDrop and nextSlot.phase == PHASE.Drop then
				local dark = slot.darkBeat or -math.huge
				check(dark == nextSlot.startBeat - 1, key .. ": no dark beat before the drop")
				check(dark >= slot.startBeat and dark < slot.endBeat, key .. ": dark beat outside its slot")
				pauses += 1
			else
				check(slot.darkBeat == nil, key .. ": dark beat with no drop after it")
			end
		end
	end)
	check(pauses > 0, "no real track has a build before a drop")
end)

test("every drop landing with a bar before it follows a build slot with its dark beat (catches item 73)", function()
	local landings = 0
	eachScore(function(key, score, map)
		for i, slot in score.slots do
			local before = score.slots[i - 1]
			local landing = slot.phase == PHASE.Drop and map.bars[slot.startBar].dropStart
			if landing and before ~= nil and before.phase ~= PHASE.Between then
				landings += 1
				check(
					before.phase == PHASE.Build and before.darkBeat == slot.startBeat - 1,
					key .. ": drop with no build"
				)
			end
		end
	end)
	check(landings > 0, "no real drop landing")
end)

test("the same track key gives the same score (catches a non-deterministic score)", function()
	eachScore(function(key, score, map)
		local again = LaserScore.compile(inputOf(map, TRACKS))
		check(again.ok, key .. ": refused the second time")
		local b = again.value
		check(b.hero == score.hero and b.colourPair == score.colourPair and b.genre == score.genre, key .. ": picks")
		check(#b.slots == #score.slots, key .. ": slot count")
		for i, slot in score.slots do
			local o = b.slots[i]
			local same = slot.startBar == o.startBar and slot.bars == o.bars and slot.hero == o.hero
			same = same and slot.accent == o.accent and slot.phase == o.phase and slot.burst == o.burst
			check(same, key .. ": slot " .. i .. " differs")
		end
	end)
end)

test("no pick happens at evaluate time (catches a keyed or random draw in the laser path)", function()
	check(type(scoreSrc) == "string", "pass LaserScore's source (see the header)")
	check(string.find(scoreSrc, KEYED, 1, true) ~= nil, "LaserScore makes its keyed picks with " .. KEYED)
	for _, text in RANDOM_TEXT do
		check(string.find(scoreSrc, text, 1, true) == nil, "LaserScore mentions " .. text)
	end
	for _, header in EVALUATE do
		local from = string.find(scoreSrc, header, 1, true)
		check(from ~= nil, "no " .. header)
		local body = string.sub(scoreSrc, from :: number, (string.find(scoreSrc, "\nend", from, true)))
		check(string.find(body, KEYED, 1, true) == nil, header .. " picks")
	end
	eachScore(function(key, score)
		check(table.isfrozen(score) and table.isfrozen(score.slots), key .. ": score not frozen")
		for _, slot in score.slots do
			check(LaserScore.slotAt(score, slot.startBeat) == slot, key .. ": slotAt isn't the stored slot")
		end
		check(LaserScore.slotAt(score, score.endBeat) == nil, key .. ": slot past the end")
	end)
end)

test(
	"drops land on the signature hero with one accent; only drops have accents and white (catches items 29, 47, 50)",
	function()
		eachScore(function(key, score, map)
			check(table.find(LaserScore.Burst, LaserNames.Shape.Star) ~= nil, "burst holds the star")
			for _, slot in score.slots do
				local drop = slot.phase == PHASE.Drop
				if drop and slot.startBar == slot.segmentBar and map.bars[slot.startBar].dropStart then
					check(slot.hero == score.hero, key .. ": drop's downbeat not the signature hero")
				end
				check((slot.accent ~= nil) == drop and slot.whiteHits == drop, key .. ": accent or white off a drop")
				check(slot.accent ~= slot.hero or slot.accent == nil, key .. ": accent same as hero")
				check(slot.accentColour == (if drop then COLOUR.Accent else nil), key .. ": accent colour")
				if slot.hero ~= nil then
					check(
						slot.heroColour == COLOUR.Hero and slot.level == LaserNames.LevelOf[slot.hero],
						key .. ": hero"
					)
				end
				check(
					not slot.burst or (drop and slot.startBar == slot.segmentBar),
					key .. ": burst off a drop's landing"
				)
			end
		end)
	end
)

test(
	"every slot shows a shape, quiet main bars play calm, the pickup holds the between halo, intros are sparse (catches brief 55 items 2 to 4, items 56, 57)",
	function()
		eachScore(function(key, score, map)
			for _, slot in score.slots do
				check(slot.hero ~= nil and slot.level ~= nil, key .. ": a slot shows no shape")
				local first = map.bars[slot.startBar]
				if first.quiet then
					check(slot.phase == PHASE.Calm, key .. ": a quiet main bar plays " .. slot.phase)
				end
				if map.bars[slot.startBar].number == 0 then
					check(
						slot.phase == PHASE.Between and slot.hero == LaserScore.Between.hero,
						key .. ": pickup not halo"
					)
				end
				check(slot.sparse == (slot.phase == PHASE.Intro), key .. ": sparse off the intro")
			end
		end)
	end
)

test("REDUCE MOTION's ceiling changes colour only on phrase lines (catches item 52)", function()
	eachScore(function(key, score, map)
		local nextBar = 1
		for i, slot in score.reduced do
			check(slot.startBar == nextBar, key .. ": reduced gap")
			check(slot.shape == LaserNames.Shape.Ceiling, key .. ": reduced not a ceiling")
			check(i == 1 or map.bars[slot.startBar].phraseLine, key .. ": reduced change off a phrase line")
			check(i == 1 or slot.colour ~= score.reduced[i - 1].colour, key .. ": reduced colour didn't change")
			check(LaserScore.reducedAt(score, slot.startBeat) == slot, key .. ": reducedAt")
			nextBar += slot.bars
		end
		check(nextBar == #map.bars + 1, key .. ": reduced short of the end")
	end)
end)

test("genre comes from the key, an override wins, a bad override is refused (catches the per-track data)", function()
	for _, key in KEYS do
		local techno = string.find(key, TRACKS.TechnoMarker, 1, true) ~= nil
		local expected = if techno then GENRE.Techno else GENRE.Edm
		if TRACKS.Overrides[key] == nil then
			check(SCORES[key].genre == expected, key .. ": genre not from its key")
		end
	end
	local key = KEYS[1]
	local tracks: LaserScore.Tracks = {
		TechnoMarker = TRACKS.TechnoMarker,
		Overrides = { [key] = { genre = GENRE.Techno, hero = LaserNames.Shape.Tunnel, colourPair = 2 } },
	}
	local outcome = LaserScore.compile(inputOf(MAPS[key], tracks))
	check(outcome.ok, "a valid override refused")
	check(outcome.value.genre == GENRE.Techno and outcome.value.hero == LaserNames.Shape.Tunnel, "override ignored")
	check(outcome.value.colourPair == LaserNames.ColourPairs[2], "colour pair override ignored")
	tracks.Overrides[key] = { genre = LaserNames.Shape.Halo }
	check(not LaserScore.compile(inputOf(MAPS[key], tracks)).ok, "an unknown genre compiled")
	tracks.Overrides[key] = { hero = LaserNames.Shape.Halo }
	check(not LaserScore.compile(inputOf(MAPS[key], tracks)).ok, "a hero outside the drop heroes compiled")
	tracks.Overrides[key] = { colourPair = #LaserNames.ColourPairs + 1 }
	check(not LaserScore.compile(inputOf(MAPS[key], tracks)).ok, "a missing colour pair compiled")
end)

test("Kit's overrides name real tracks, genres, heroes and pairs (catches a typo in Kit.LaserTracks)", function()
	for key, override in TRACKS.Overrides do
		check(TrackData[key] ~= nil, "Kit.LaserTracks.Overrides." .. key .. ": no such track")
		check(override.genre == nil or LaserNames.isGenre(override.genre), key .. ": unknown genre")
		check(override.hero == nil or LaserNames.isShape(override.hero), key .. ": unknown shape")
		check(SCORES[key] ~= nil, key .. ": its override is refused")
	end
end)

test("tracks get their own signatures (catches every track picking the same hero and pair)", function()
	local heroes: { [string]: boolean } = {}
	local colourPairs: { [LaserNames.ColourPair]: boolean } = {}
	for _, key in KEYS do
		heroes[SCORES[key].hero] = true
		colourPairs[SCORES[key].colourPair] = true
	end
	local heroCount, pairCount = 0, 0
	for _ in heroes do
		heroCount += 1
	end
	for _ in colourPairs do
		pairCount += 1
	end
	check(heroCount > 1 and pairCount > 1, "one signature for every track")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("laser_score: " .. #failed .. " failed")
end
