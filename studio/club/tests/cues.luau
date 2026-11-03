-- Offline tests for ECLIPSE's cue maps (the pure module studio/club/client/ClubCues.luau), and the release check's gate on
-- the maps' data (docs/ops/release-check.md). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/cues.luau kit \
--       docs/detail-notes/eclipse-cues/cues.md ls:docs/detail-notes/eclipse-cues studio/npc/tests/kit.luau
-- The four arguments are the sources of Kit (its Kit.ClubLife.Cues strings and Tempo, read as text, and the show
-- venues' lists), of b4's measured cue lists, the file names in their folder (the loudness logs, <key>.csv) and the
-- Roblox stubs' host KitShim loads Kit behind. The playlist, below, is every show venue's tracks: each Kit.ShowVenues
-- entry's club and hard sets (VenueLists.keys over Kit evaluated, ECLIPSE's first), so a stadium list built in code
-- reads as the place reads it. Hand cue maps (Kit.ClubLife.Cues) and hand tempos (Kit.ClubLife.Tempo) are ECLIPSE's
-- only (brief 41 answer 13): ECLIPSE's own tracks are its Kit.ShowVenues entry's club and hard sets
-- (VenueNames.Default's venue alone through VenueLists.keys), and other venues' tracks run on their analysis. The test
-- of the real maps fails when a Cues key is not one of ECLIPSE's tracks, when a Kit string is not its track's "High
-- confidence only (no builds)" string in cues.md, when an entry doesn't read, or when its count is not that track's
-- high-confidence rows other than builds. The test of the real peaks and tempos fails when a map has no peak or over
-- Kit.ClubLife.CuePeaks of them, or a peak off a drop, or when a track's given Kit.ClubLife.Tempo (optional: a track
-- without one uses its analysis's) is not one of ECLIPSE's tracks, is not two decimals inside
-- Kit.ClubLife.B2B.TempoRange, or is unlike its cues.md section's "Tempo:" line. A test on synthetic venues checks that
-- a map or tempo on another venue's track is reported. It warns (and passes) for an ECLIPSE track with no map, whose
-- cues come from its analysis (CueMaps) or, without one, the rig's loudness detector (another venue's track with no map
-- is expected and not warned), for a playlist track with no log, and for a cues.md section or log of a key off the
-- playlist;
-- each message points to docs/ops/adding-music.md. It prints one line per test, the warnings, and ends with the
-- totals; it exits with an error when a test fails. The lead, the seek jump and the other maps are the tests' own
-- (Kit.ClubLife.Client's shape, not its numbers), so the expectations don't move when Kit is tuned.
-- ClubRig's use of the result (the looks each list starts, the detector held off while a map is active) is not
-- covered here.
local kitSrc, cuesMd, cueFiles, stubsHostSrc = ...
local ClubCues = require("../client/ClubCues")
local VenueLists = require("../client/VenueLists")
local VenueNames = require("../client/VenueNames")
local KitShim = require("./KitShim")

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local LEAD, JUMP, WINDOW = 0.1, 0.25, 6
local DT = 1 / 60 -- a frame at 60 Hz
local MAP = "10 build, 20 drop, 35.5 break, 40 burst, 52.25 drop"

-- a reader on `track` driven frame by frame; at(pos) steps it to pos (the advance since the last frame as the frame
-- time, unless dt is given) and returns the early and due kinds, each joined, and whether the map holds off the
-- detector's drops and its peaks. Its warnings collect in p.warnings.
local function player(track: string?, map: string?)
	local p = { warnings = {} }
	local r, prev = ClubCues.new(function(message)
		table.insert(p.warnings, message)
	end), nil
	function p.at(pos: number, dt: number?, newTrack: string?, newMap: string?): (string, string, boolean, boolean)
		if newTrack then
			track, map = newTrack, newMap
		end
		local early, due, drops, peaks = ClubCues.step(r, track, map, pos, prev, dt or (prev and pos - prev or DT), LEAD,
			JUMP, WINDOW)
		prev = pos
		return table.concat(early, ","), table.concat(due, ","), drops, peaks
	end
	-- plays from a to b at DT a frame: every early and every due firing ("<position> <kinds>"), and the positions of
	-- each
	function p.play(a: number, b: number): ({ string }, { string }, { number }, { number })
		local early, due, earlyAt, dueAt, pos = {}, {}, {}, {}, a
		while pos <= b do
			local e, d = p.at(pos, DT)
			if e ~= "" then
				table.insert(early, string.format("%.3f %s", pos, e))
				table.insert(earlyAt, pos)
			end
			if d ~= "" then
				table.insert(due, string.format("%.3f %s", pos, d))
				table.insert(dueAt, pos)
			end
			pos += DT
		end
		return early, due, earlyAt, dueAt
	end
	return p
end

test("parse: entries sorted by time, spaces allowed, equal times keep their order", function()
	local cues, bad = ClubCues.parse(" 40 burst ,10.25  drop,10.25 break,0 build ")
	truthy(#bad == 0, "bad entries: " .. table.concat(bad, "|"))
	local got = {}
	for _, c in cues do
		table.insert(got, c.t .. " " .. c.kind)
	end
	truthy(table.concat(got, ",") == "0 build,10.25 drop,10.25 break,40 burst", table.concat(got, ","))
end)

test("parse: unreadable entries are returned trimmed and skipped", function()
	local cues, bad = ClubCues.parse("5 drop, x drop,6 boom, -1 drop,7,,8:burst, 9 burst")
	truthy(#cues == 2 and cues[1].t == 5 and cues[2].t == 9, "cues " .. #cues)
	truthy(table.concat(bad, "|") == "x drop|6 boom|-1 drop|7|8:burst", table.concat(bad, "|"))
end)

test("parse: a drop may carry the peak flag; no other kind may, and nothing else follows a kind", function()
	local cues, bad = ClubCues.parse("76.10 drop peak, 80 drop, 90 burst peak, 95 drop loud, 99 drop  peak ")
	truthy(#cues == 3, "cues " .. #cues)
	truthy(cues[1].peak == true and cues[2].peak == false and cues[3].peak == true, "peak flags")
	truthy(cues[3].t == 99 and cues[3].kind == "drop", "the spaced flag")
	truthy(table.concat(bad, "|") == "90 burst peak|95 drop loud", table.concat(bad, "|"))
end)

test("parse: empty and nil give no cues", function()
	for _, s in { "", " ", nil } do
		local cues, bad = ClubCues.parse(s)
		truthy(#cues == 0 and #bad == 0, "got " .. #cues .. " cues, " .. #bad .. " bad")
	end
end)

test("plays in order: each early the lead ahead of its time and due on it, once each", function()
	local early, due, earlyAt, dueAt = player("A", MAP).play(0, 60)
	truthy(#early == 5 and #due == 5, "early " .. table.concat(early, "; ") .. " / due " .. table.concat(due, "; "))
	local kinds, times = {}, { 10, 20, 35.5, 40, 52.25 }
	for i in early do
		truthy(string.match(early[i], "%S+$") == string.match(due[i], "%S+$"), early[i] .. " / " .. due[i])
		table.insert(kinds, string.match(early[i], "%S+$"))
		-- early on the first frame at or past t - LEAD, due on the first at or past t
		local ahead, late = times[i] - earlyAt[i], dueAt[i] - times[i]
		truthy(ahead <= LEAD + 1e-9 and ahead > LEAD - DT - 1e-9, early[i] .. ": " .. ahead .. " s early")
		truthy(late >= -1e-9 and late < DT + 1e-9, due[i] .. ": " .. late .. " s late")
	end
	truthy(table.concat(kinds, ",") == "build,drop,break,burst,drop", table.concat(kinds, ","))
end)

test("no double fire: a still or slow player fires a cue once early and once due", function()
	local p = player("A", MAP)
	p.at(19, DT)
	local e = p.at(19.95, 0.95)
	truthy(e == "drop", "early " .. e)
	for _ = 1, 30 do
		-- paused (no advance) and then crawling on past the cue
		local e2, d2 = p.at(19.95, DT)
		truthy(e2 == "" and d2 == "", "fired again while paused")
	end
	local e3, d3 = p.at(20, 0.05)
	truthy(e3 == "" and d3 == "drop", "due " .. d3)
	local e4, d4 = p.at(20.2, 0.2)
	truthy(e4 == "" and d4 == "", "fired again after it")
end)

test("the staff's pause: a reader not stepped while paused carries on from the same place, each cue once", function()
	-- ClubRig skips the step while the player carries PausedAt; the resume's first frame is one frame on from the last
	local p = player("A", MAP)
	local early, due = p.play(0, 19.95)
	truthy(#early == 2 and early[2]:find("drop") and #due == 1, "before the pause: " .. table.concat(early, "; "))
	local e, d = p.at(19.95 + DT, DT)
	truthy(e == "" and d == "", "the resume's first frame fired the early drop again")
	early, due = p.play(19.95 + 2 * DT, 20.5)
	truthy(#early == 0 and #due == 1 and due[1]:find("drop"), "the drop due once on its time: " .. table.concat(due, "; "))
end)

test("the staff's pause with a seek on the resume: what the seek passes is skipped", function()
	local p = player("A", MAP)
	p.play(0, 19)
	-- a copy that lost its place past tolerance seeks back to PausedAt on the resume (beyond the seek limit)
	local e, d = p.at(19.5, DT)
	truthy(e == "" and d == "", "fired across the resume's seek")
	local early, due = p.play(19.5 + DT, 20.5)
	truthy(#early == 1 and early[1]:find("drop") and #due == 1, "the drop once: " .. table.concat(early, "; "))
end)

test("cues together in one frame fire in time order", function()
	local p = player("A", "20 drop, 20.05 burst, 20.08 break")
	p.at(19.8)
	local e, d = p.at(20.1, 0.3)
	truthy(e == "drop,burst,break" and d == "drop,burst,break", e .. " / " .. d)
end)

test("seek forward: the cues passed are skipped, the ones ahead fire", function()
	local p = player("A", MAP)
	p.at(5)
	p.at(5 + DT)
	-- MusicSync seeks past the build and the first drop
	local e, d = p.at(30, DT)
	truthy(e == "" and d == "", "fired across a seek")
	local early, due = p.play(30 + DT, 41)
	truthy(#early == 2 and early[1]:find("break") and early[2]:find("burst") and #due == 2, table.concat(early, "; "))
end)

test("seek back: the cues ahead fire again, nothing behind the new position", function()
	local p = player("A", MAP)
	p.play(0, 45)
	local e, d = p.at(15, DT)
	truthy(e == "" and d == "", "fired across a seek back")
	local early, due = p.play(15 + DT, 21)
	truthy(#early == 1 and early[1]:find("drop") and #due == 1, table.concat(early, "; "))
end)

test("a jump under the seek limit is play, not a seek", function()
	local p = player("A", MAP)
	p.at(19.5, DT)
	-- a long frame: the player advanced with it
	local e, d = p.at(20, 0.5)
	truthy(e == "drop" and d == "drop", "the drop inside a long frame was lost")
	-- the player stalled while the frame ran, by under the limit
	e, d = p.at(20.1, DT + JUMP * 0.9)
	truthy(e == "" and d == "", "fired again")
end)

test("a seek landing inside the lead fires the cue early at once and due on its time", function()
	local p = player("A", MAP)
	p.at(5)
	local e, d = p.at(19.95, DT)
	truthy(e == "drop" and d == "", "the drop just ahead was lost")
	e, d = p.at(20, 0.05)
	truthy(e == "" and d == "drop", "not due on its time")
end)

test("a seek landing between early and due skips the due too (the music passed it)", function()
	local p = player("A", MAP)
	p.at(19.9, DT)
	p.at(19.95)
	local e, d = p.at(25, DT)
	truthy(e == "" and d == "", "fired across the seek")
end)

test("a track change resets: the new track's cues from its position", function()
	local p = player("A", MAP)
	p.play(0, 25)
	-- the next track starts with its Track attribute first, while the player is still at the old track's end, then
	-- the player is back at 0, then MusicSync seeks to the shared moment
	for _, step in { { 25 + DT, "B", "0.2 drop, 3 burst" }, { 0 }, { 0.5 } } do
		local e, d = p.at(step[1], DT, step[2], step[3])
		truthy(e == "" and d == "", "fired at " .. step[1])
	end
	local early = p.play(0.5 + DT, 4)
	truthy(#early == 1 and early[1]:find("burst"), table.concat(early, "; "))
end)

test("a track change back to the same map starts it afresh", function()
	local p = player("A", MAP)
	p.play(0, 25)
	p.at(0, DT, "B", "")
	local e, d = p.at(0, DT, "A", MAP)
	truthy(e == "" and d == "", "fired on the change")
	local early = p.play(DT, 21)
	truthy(#early == 2, table.concat(early, "; "))
end)

test("a retimed map re-indexes like a seek", function()
	local p = player("A", MAP)
	p.play(0, 15)
	local e, d = p.at(15 + DT, DT, "A", "12 drop, 16 burst")
	truthy(e == "" and d == "", "fired on the retime")
	local early = p.play(15 + 2 * DT, 17)
	truthy(#early == 1 and early[1]:find("burst"), table.concat(early, "; "))
end)

test("empty, unknown and missing tracks: nothing fired, nothing held off", function()
	for _, case in { { "A", "" }, { "A", nil }, { nil, nil }, { "A", "x drop" }, { "A", "5 burts" } } do
		local p = player(case[1], case[2])
		local fired, held = "", false
		for _ = 1, 120 do
			local e, d, drops, peaks = p.at(0)
			fired, held = fired .. e .. d, held or drops or peaks
		end
		truthy(fired == "" and not held, tostring(case[1]) .. " / " .. tostring(case[2]))
	end
end)

test("held off per event: drops by any map, peaks only near a burst cue", function()
	-- each map with, per position, whether the detector's peaks are held off there (drops always are)
	for _, case in {
		{ "5 drop, 9 break", { [0] = false, [7] = false, [30] = false } },
		{ "5 break", { [0] = false, [30] = false } },
		{ "5 build", { [0] = false, [30] = false } },
		{ "5 drop, 9 burts", { [0] = false, [9] = false } },
		-- the window, WINDOW either side of the burst's time
		{ "20 burst", { [0] = false, [20 - WINDOW - 0.1] = false, [20 - WINDOW + 0.1] = true, [20] = true,
			[20 + WINDOW - 0.1] = true, [20 + WINDOW + 0.1] = false, [60] = false } },
		-- two bursts: held near each, free between them and after
		{ "5 drop, 10 burst, 30 break, 40 burst", { [0] = false, [5] = true, [10] = true, [17] = false, [25] = false,
			[35] = true, [46.5] = false } },
	} do
		local positions = {}
		for pos in case[2] do
			table.insert(positions, pos)
		end
		table.sort(positions)
		local p = player("A", case[1])
		for _, pos in positions do
			-- each position reached by a seek, so the rule holds wherever playback lands
			local _, _, drops, peaks = p.at(pos, DT)
			truthy(drops == true and peaks == case[2][pos],
				string.format("%s at %g: drops %s, peaks %s", case[1], pos, tostring(drops), tostring(peaks)))
		end
	end
end)

test("a burst cue's window holds the detector's peaks through playback, and a track change carries the rule", function()
	local p = player("A", "20 burst")
	local held = {}
	local pos = 0
	while pos <= 40 do
		local _, _, _, peaks = p.at(pos, DT)
		if peaks then
			table.insert(held, pos)
		end
		pos += DT
	end
	local first, last = held[1], held[#held]
	truthy(first and math.abs(first - (20 - WINDOW)) <= DT and math.abs(last - (20 + WINDOW)) <= DT,
		string.format("held from %s to %s", tostring(first), tostring(last)))
	local _, _, _, peaks = p.at(20, DT)
	truthy(peaks, "burst map not holding peaks at its burst")
	_, _, _, peaks = p.at(20, DT, "B", "20 drop")
	truthy(not peaks, "the next track's map has no burst: peaks still held")
	local drops
	_, _, drops, peaks = p.at(20, DT, "C", "")
	truthy(not drops and not peaks, "an unmapped track still held")
end)

test("a typo warns once per track key and map, naming the key and the entry", function()
	local p = player("A", "5 drop, 6 dorp")
	p.play(0, 7)
	truthy(#p.warnings == 1 and p.warnings[1] == "ClubCues: A entry '6 dorp' skipped", table.concat(p.warnings, "|"))
	-- another track and back: the same map warns no more
	p.at(0, DT, "B", "1 burst")
	p.at(0, DT, "A", "5 drop, 6 dorp")
	truthy(#p.warnings == 1, "warned again: " .. table.concat(p.warnings, "|"))
	-- a retimed map with a new typo warns for it
	p.at(0, DT, "A", "5 drop, 7 brk")
	truthy(#p.warnings == 2 and p.warnings[2] == "ClubCues: A entry '7 brk' skipped", table.concat(p.warnings, "|"))
	-- a clean map never warns
	local q = player("C", MAP)
	q.play(0, 60)
	truthy(#q.warnings == 0, table.concat(q.warnings, "|"))
end)

local GUIDE = "see docs/ops/adding-music.md"
local warnings = {}

-- the real data's sources: Kit's maps by key, every track a show venue plays (each venue's club and hard sets, the
-- event mode's, mixed into its normal nights) as one quoted list, ECLIPSE's own tracks as a set, and a track's cues.md
-- section (from its heading to the next)
-- the parsed cues match want's, each time within half a hundredth (the map's precision), kind and peak exactly
local function sameCues(got, want, what: string)
	truthy(#got == #want, what .. ": " .. #got .. " cues, want " .. #want)
	for i, c in want do
		local g = got[i]
		truthy(math.abs(g.t - c.t) <= 0.005 + 1e-9, what .. ": cue " .. i .. " at " .. g.t .. ", want " .. c.t)
		local said = what .. ": cue " .. i .. " is " .. g.kind .. " " .. tostring(g.peak)
		truthy(g.kind == c.kind and g.peak == c.peak, said)
	end
end

test("encode: parse reads its string back as the cues, peaks flagged on drops, times to two decimals", function()
	local cues = {
		{ t = 3.14159, kind = "build", peak = false },
		{ t = 10.004, kind = "drop", peak = true },
		{ t = 10.004, kind = "burst", peak = false },
		{ t = 42.996, kind = "break", peak = false },
		{ t = 96.05, kind = "drop", peak = false },
	}
	local map, left = ClubCues.encode(cues)
	truthy(left == 0, "left out " .. left)
	truthy(map == "3.14 build, 10.00 drop peak, 10.00 burst, 43.00 break, 96.05 drop", map)
	local back, bad = ClubCues.parse(map)
	truthy(#bad == 0, "unreadable: " .. table.concat(bad, "|"))
	sameCues(back, cues, "round trip")
end)

test("encode: a peak flag off a drop is not written; cues parse would skip are left out and counted", function()
	local map, left = ClubCues.encode({
		{ t = 1, kind = "burst", peak = true },
		{ t = 0 / 0, kind = "drop", peak = false },
		{ t = -1, kind = "drop", peak = false },
		{ t = math.huge, kind = "drop", peak = false },
		{ t = 2, kind = "loud", peak = false },
		{ t = 0, kind = "drop", peak = false },
	})
	truthy(map == "1.00 burst, 0.00 drop" and left == 4, map .. " / " .. left)
	local map2, left2 = ClubCues.encode({})
	truthy(map2 == "" and left2 == 0, "empty list: '" .. map2 .. "' / " .. left2)
end)

-- ECLIPSE's own tracks as a set: its Kit.ShowVenues entry's club and hard sets (VenueLists.keys over that venue alone).
-- Hand cue maps and tempos are ECLIPSE's only; other venues' tracks run on their analysis (brief 41 answer 13).
local function eclipseKeys(venues, playlists, party): { [string]: boolean }
	local default = VenueNames.Default
	truthy(venues[default] ~= nil, "no Kit.ShowVenues entry " .. default .. " (VenueNames.Default)")
	local set = {}
	for _, key in VenueLists.keys({ [default] = venues[default] }, playlists, party, default) do
		set[key] = true
	end
	return set
end

-- the problems for hand data off ECLIPSE's lists: each key of `hand` (Kit.ClubLife.Cues or Kit.ClubLife.Tempo, named
-- by `what`) not in `own` (eclipseKeys), sorted so the message reads the same each run
local function offEclipse(hand: { [string]: string }, own: { [string]: boolean }, what: string): { string }
	local problems = {}
	for key in hand do
		if own[key] == nil then
			local why = "%s: in %s but not on %s's lists (hand cue maps and tempos are %s's only; other venues' tracks "
				.. "run on their analysis)"
			table.insert(problems, string.format(why, key, what, VenueNames.Default, VenueNames.Default))
		end
	end
	table.sort(problems)
	return problems
end

local function realMaps(): ({ [string]: string }, string, { [string]: boolean })
	truthy(
		kitSrc and cuesMd and cueFiles and stubsHostSrc,
		"pass Kit, cues.md, the eclipse-cues folder's file names and the stubs' host as arguments (see the header)"
	)
	local block = string.match(kitSrc, "\nKit%.ClubLife%.Cues = {\n(.-)\n}")
	truthy(block, "no Kit.ClubLife.Cues table in Kit")
	local kit = {}
	for key, map in string.gmatch(block, '(%w+) = "([^"]*)"') do
		kit[key] = map
	end
	local Kit = KitShim(kitSrc, stubsHostSrc)
	local keys = VenueLists.keys(Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default)
	return kit,
		'"' .. table.concat(keys, '", "') .. '"',
		eclipseKeys(Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party)
end

test(
	"hand data off ECLIPSE's lists: a cue map or tempo on another venue's track is reported, ECLIPSE's are not",
	function()
		local default = VenueNames.Default
		local venues = {
			[default] = { Id = default, Lists = { Club = "Own", Hard = "OwnHard" } },
			other = { Id = "other", Lists = { Club = "Other", Hard = "OtherHard" } },
		}
		local playlists = { Own = { "e1", "e2" }, Other = { "o1", "e1" } }
		local party = { OwnHard = { "h1" }, OtherHard = { "o2" } }
		local own = eclipseKeys(venues, playlists, party)
		truthy(own.e1 and own.e2 and own.h1 and own.o1 == nil and own.o2 == nil, "ECLIPSE's set is not its two lists")
		local cues = offEclipse({ e1 = MAP, h1 = MAP, o1 = MAP }, own, "Kit.ClubLife.Cues")
		truthy(
			#cues == 1 and string.find(cues[1], "^o1: in Kit%.ClubLife%.Cues but not on ") ~= nil,
			"cue maps: " .. table.concat(cues, "|")
		)
		local tempo = offEclipse({ e2 = "120.00", o2 = "128.00", stray = "100.00" }, own, "Kit.ClubLife.Tempo")
		truthy(
			#tempo == 2
				and string.find(tempo[1], "^o2: in Kit%.ClubLife%.Tempo") ~= nil
				and string.find(tempo[2], "^stray: in Kit%.ClubLife%.Tempo") ~= nil,
			"tempos: " .. table.concat(tempo, "|")
		)
	end
)

local function section(key: string): string?
	return string.match(cuesMd, "\n### " .. key .. "\n(.-)\n##") or string.match(cuesMd, "\n### " .. key .. "\n(.*)$")
end

test("the real maps: each Kit string is cues.md's high-confidence string, every entry read, every key ECLIPSE's",
	function()
	local kit, playlist, own = realMaps()
	local files, onList, problems = {}, {}, {}
	for name in string.gmatch(cueFiles, "[^\n]+") do
		files[name] = true
	end
	local function problem(text: string)
		table.insert(problems, text)
	end
	for key in string.gmatch(playlist, "\"(%w+)\"") do
		onList[key] = true
		if not files[key .. ".csv"] then
			table.insert(warnings, key .. ": no loudness log " .. key .. ".csv in docs/detail-notes/eclipse-cues; "
				.. GUIDE)
		end
		local map = kit[key]
		if not map or map == "" then
			if own[key] == nil then
				continue -- another venue's track runs on its analysis: no hand map is expected
			end
			table.insert(warnings, key .. ": no cue map in Kit.ClubLife.Cues; its cues come from its analysis, else the "
				.. "loudness detector, until mapped; " .. GUIDE)
			continue
		end
		local text = section(key)
		local high = text and string.match(text, "High confidence only %(no builds%): `\"([^\"]*)\"`")
		if not high then
			problem(key .. ": has a cue map but no cues.md section with a high-confidence string")
			continue
		end
		if map ~= high then
			problem(key .. ": Kit.ClubLife.Cues string is not cues.md's high-confidence string (copy it verbatim)")
		end
		local rows = 0
		for kind, confidence in string.gmatch(text, "\n| [%d%.]+ | (%a+) | (%a+) |") do
			if confidence == "high" and kind ~= "build" then
				rows += 1
			end
		end
		local cues, bad = ClubCues.parse(map)
		if #bad > 0 then
			problem(key .. ": unread entries " .. table.concat(bad, "|"))
		end
		if #cues ~= rows then
			problem(key .. ": " .. #cues .. " cues, " .. rows .. " high-confidence rows in cues.md's table")
		end
		print(string.format("      %s: %d cues", key, #cues))
	end
	for _, text in offEclipse(kit, own, "Kit.ClubLife.Cues") do
		problem(text)
	end
	for key in string.gmatch(cuesMd, "\n### (%w+)\n") do
		if not onList[key] then
			table.insert(warnings, key .. ": a cues.md section for a track off the playlist; " .. GUIDE)
		end
	end
	for name in files do
		local key = string.match(name, "^(%w+)%.csv$")
		if key and not onList[key] then
			table.insert(warnings, name .. ": a loudness log for a track off the playlist; " .. GUIDE)
		end
	end
	truthy(#problems == 0, table.concat(problems, "; ") .. "; " .. GUIDE)
end)

test("encode: every real map read and encoded parses back to the same cues", function()
	local kit = realMaps()
	for key, map in kit do
		local cues = ClubCues.parse(map)
		local encoded, left = ClubCues.encode(cues)
		truthy(left == 0, key .. ": left out " .. left)
		sameCues((ClubCues.parse(encoded)), cues, key)
	end
end)

test("the real peaks and tempos: 1 to CuePeaks peaks a map, each a drop; every track's Tempo in range, as cues.md's",
	function()
	local kit, playlist, own = realMaps()
	local most = tonumber(string.match(kitSrc, "\nKit%.ClubLife%.CuePeaks = (%d+)"))
	truthy(most, "no Kit.ClubLife.CuePeaks in Kit")
	local lo, hi = string.match(kitSrc, "\n%s*TempoRange = { ([%d%.]+), ([%d%.]+) }")
	lo, hi = tonumber(lo), tonumber(hi)
	truthy(lo and hi, "no Kit.ClubLife.B2B.TempoRange in Kit")
	local block = string.match(kitSrc, "\nKit%.ClubLife%.Tempo = {\n(.-)\n}")
	truthy(block, "no Kit.ClubLife.Tempo table in Kit")
	local tempo = {}
	for key, bpm in string.gmatch(block, "(%w+) = ([%d%.]+),") do
		tempo[key] = bpm
	end
	local problems = {}
	for key in string.gmatch(playlist, "\"(%w+)\"") do
		local map = kit[key]
		if map and map ~= "" then
			local peaks = 0
			for _, cue in (ClubCues.parse(map)) do
				if cue.peak then
					peaks += 1
					if cue.kind ~= "drop" then
						table.insert(problems, key .. ": a peak on a " .. cue.kind)
					end
				end
			end
			if peaks < 1 or peaks > most then
				table.insert(problems, key .. ": " .. peaks .. " peaks, not 1 to " .. most)
			end
		end
		local bpm = tempo[key]
		if not bpm then
			continue
		end
		local n = tonumber(bpm)
		if not string.match(bpm, "^%d+%.%d%d$") or not n or n < lo or n >= hi then
			table.insert(problems, key .. ": Tempo " .. bpm .. " is not two decimals in TempoRange")
		end
		local text = section(key)
		local line = text and string.match(text, "\nTempo: ([%d%.]+) BPM")
		if not line then
			table.insert(problems, key .. ": no Tempo line in its cues.md section")
		elseif tonumber(line) ~= n then
			table.insert(problems, key .. ": Kit's Tempo " .. bpm .. " is not cues.md's " .. line)
		end
		print(string.format("      %s: %s BPM", key, bpm))
	end
	for _, text in offEclipse(tempo, own, "Kit.ClubLife.Tempo") do
		table.insert(problems, text)
	end
	truthy(#problems == 0, table.concat(problems, "; ") .. "; " .. GUIDE)
end)

for _, w in warnings do
	print("WARN  " .. w)
end
print(string.format("%d passed, %d failed, %d warnings", passed, #failed, #warnings))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
