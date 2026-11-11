--!strict
-- Offline test of a deck's LOAD list (DalbitMix/MixTrackList.luau). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_track_list.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. A test track has a beat every
-- 60 / bpm seconds for its length.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixTrackList = require("../MixTrackList")

local Words = MixNames.Words
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function source(title: string, bpm: number, duration: number): MixTrackList.Source
	local beats: { number } = {}
	for index = 0, math.floor(duration * bpm / 60) do
		table.insert(beats, index * 60 / bpm)
	end
	return { title = title, beats = beats, duration = duration }
end

local KEYS = { "a", "b", "c", "d" }
local SOURCES = {
	a = source("NEAR", 124, 200),
	b = source("FAR", 160, 180),
	c = source("DOUBLE", 244, 190),
	d = source("HALF", 62, 150),
}
local range = MixConfig.Tempo.Range

test("REACH is DeckMath.sync's: the same, half or double tempo within the range of the other deck's BPM", function()
	local rows = MixTrackList.rows(KEYS, SOURCES, 122, {}, {})
	expect(#rows == 4, "every track is listed, in order")
	expect(rows[1].reach, "124 against 122 is inside the range")
	expect(not rows[2].reach, "160 against 122 is out of reach")
	expect(rows[3].reach, "244 is double 122")
	expect(rows[4].reach, "62 is half 122")
	local near = MixTrackList.rows({ "a" }, { a = source("EDGE", 122 * (1 + range) + 0.5, 100) }, 122, {}, {})
	expect(not near[1].reach, "just past the range has a REACH mark")
	-- failure caught: REACH disagreeing with what SYNC can do, or a half or double tempo pair never marked
end)

test("with no other BPM nothing is marked REACH, and a track is never blocked", function()
	local rows = MixTrackList.rows(KEYS, SOURCES, nil, {}, {})
	for _, row in rows do
		expect(not row.reach, "a REACH mark with no other deck")
	end
	expect(#rows == 4, "a track was dropped from the list")
end)

test("PLAYED and ON DECK come from the turn's keys and the decks", function()
	local rows = MixTrackList.rows(KEYS, SOURCES, 122, { "b" }, { a = "A" })
	expect(rows[2].played and not rows[1].played, "PLAYED on the wrong track")
	expect(rows[1].onDeck == "A", "the loaded track is not marked")
	expect(MixTrackList.detail(rows[2]) == "160.0 BPM | 3:00 | PLAYED", "detail: " .. MixTrackList.detail(rows[2]))
	expect(
		MixTrackList.detail(rows[1]) == `124.0 {Words.BpmUnit} | 3:20 | ` .. string.format(Words.OnDeck, "A"),
		"detail: " .. MixTrackList.detail(rows[1])
	)
end)

test("a played track in reach shows both marks, in the board's order", function()
	local rows = MixTrackList.rows({ "a" }, SOURCES, 122, { "a" }, {})
	expect(MixTrackList.detail(rows[1]) == "124.0 BPM | 3:20 | PLAYED | REACH", MixTrackList.detail(rows[1]))
end)

test("the header names the deck and the other deck's BPM", function()
	local title, other = MixTrackList.header("B", "A", 122)
	expect(title == "LOAD TO DECK B" and other == "A IS 122.0", title .. " / " .. other)
	local _, none = MixTrackList.header("B", "A", nil)
	expect(none == "", "a header with no other BPM shows a number")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
