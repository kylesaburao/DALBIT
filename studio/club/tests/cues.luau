-- Offline tests for ECLIPSE's cue maps (the pure module studio/club/ClubCues.luau). Run from the repo root:
--     luau studio/club/tests/cues.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The lead, the
-- seek jump and the maps below are the tests' own (Kit.ClubLife.Client's shape, not its numbers), so the expectations
-- don't move when Kit is tuned. ClubRig's use of the result (the detector held off while a map is active) is not
-- covered here.
local ClubCues = require("../ClubCues")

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

local LEAD, JUMP = 0.1, 0.25
local DT = 1 / 60 -- a frame at 60 Hz
local MAP = "10:build,20:drop,35.5:break,40:burst,52.25:drop"

-- a reader on `track` driven frame by frame; at(pos) steps it to pos (the advance since the last frame as the frame
-- time, unless dt is given) and returns the kinds fired, joined, and whether the track is mapped
local function player(track: string?, map: string?)
	local r, prev = ClubCues.new(), nil
	local p = {}
	function p.at(pos: number, dt: number?, newTrack: string?, newMap: string?): (string, boolean)
		if newTrack then
			track, map = newTrack, newMap
		end
		local fired, mapped = ClubCues.step(r, track, map, pos, prev, dt or (prev and pos - prev or DT), LEAD, JUMP)
		prev = pos
		return table.concat(fired, ","), mapped
	end
	-- plays from a to b at DT a frame, returning every kind fired ("<position> <kinds>") and the positions they fired at
	function p.play(a: number, b: number): ({ string }, { number })
		local out, at, pos = {}, {}, a
		while pos <= b do
			local fired = p.at(pos, DT)
			if fired ~= "" then
				table.insert(out, string.format("%.3f %s", pos, fired))
				table.insert(at, pos)
			end
			pos += DT
		end
		return out, at
	end
	return p
end

test("parse: entries sorted by time, spaces allowed, equal times keep their order", function()
	local cues, bad = ClubCues.parse(" 40:burst , 10.25 : drop,10.25:break,0:build ")
	truthy(#bad == 0, "bad entries: " .. table.concat(bad, "|"))
	local got = {}
	for _, c in cues do
		table.insert(got, c.t .. ":" .. c.kind)
	end
	truthy(table.concat(got, ",") == "0:build,10.25:drop,10.25:break,40:burst", table.concat(got, ","))
end)

test("parse: unreadable entries are returned and skipped", function()
	local cues, bad = ClubCues.parse("5:drop,x:drop,6:boom,-1:drop,7,,8:burst")
	truthy(#cues == 2 and cues[1].t == 5 and cues[2].t == 8, "cues " .. #cues)
	truthy(table.concat(bad, "|") == "x:drop|6:boom|-1:drop|7", table.concat(bad, "|"))
end)

test("parse: empty and nil give no cues", function()
	for _, s in { "", " ", nil } do
		local cues, bad = ClubCues.parse(s)
		truthy(#cues == 0 and #bad == 0, "got " .. #cues .. " cues, " .. #bad .. " bad")
	end
end)

test("plays in order, each the lead ahead of its time, once", function()
	local fired, at = player("A", MAP).play(0, 60)
	truthy(#fired == 5, "fired " .. table.concat(fired, "; "))
	local kinds, times = {}, { 10, 20, 35.5, 40, 52.25 }
	for i, f in fired do
		table.insert(kinds, string.match(f, "%S+$"))
		-- the first frame at or past t - LEAD
		local early = times[i] - at[i]
		truthy(early <= LEAD + 1e-9 and early > LEAD - DT - 1e-9, f .. ": " .. early .. " s early")
	end
	truthy(table.concat(kinds, ",") == "build,drop,break,burst,drop", table.concat(kinds, ","))
end)

test("no double fire: a still or slow player fires a cue once", function()
	local p = player("A", MAP)
	p.at(19, DT)
	local first = p.at(19.95, 0.95)
	truthy(first == "drop", "first " .. first)
	for _ = 1, 30 do
		-- paused (no advance) and then crawling on past the cue
		truthy(p.at(19.95, DT) == "", "fired again while paused")
	end
	truthy(p.at(19.96, DT) == "" and p.at(20.2, 0.24) == "", "fired again after it")
end)

test("cues together in one frame fire in time order", function()
	local p = player("A", "20:drop,20.05:burst,20.08:break")
	p.at(19.8)
	truthy(p.at(20, 0.2) == "drop,burst,break", "not in order")
end)

test("seek forward: the cues passed are skipped, the ones ahead fire", function()
	local p = player("A", MAP)
	p.at(5)
	truthy(p.at(5 + DT) == "", "fired before the seek")
	-- MusicSync seeks past the build and the first drop
	truthy(p.at(30, DT) == "", "fired across a seek")
	local fired = p.play(30 + DT, 41)
	truthy(#fired == 2 and fired[1]:find("break") and fired[2]:find("burst"), table.concat(fired, "; "))
end)

test("seek back: the cues ahead fire again, nothing behind the new position", function()
	local p = player("A", MAP)
	p.play(0, 45)
	truthy(p.at(15, DT) == "", "fired across a seek back")
	local fired = p.play(15 + DT, 21)
	truthy(#fired == 1 and fired[1]:find("drop"), table.concat(fired, "; "))
end)

test("a jump just under the seek limit is play, not a seek", function()
	local p = player("A", MAP)
	p.at(19.5, DT)
	-- a long frame: the player advanced with it
	truthy(p.at(20, 0.5) == "drop", "the drop inside a long frame was lost")
	-- the player stalled while the frame ran, by under the limit
	truthy(p.at(20.1, DT + JUMP * 0.9) == "", "fired again")
end)

test("a seek landing inside the lead fires the cue still ahead", function()
	local p = player("A", MAP)
	p.at(5)
	truthy(p.at(19.95, DT) == "drop", "the drop just ahead was lost")
end)

test("a track change resets: the new track's cues from its position", function()
	local p = player("A", MAP)
	p.play(0, 25)
	-- the next track starts with its Track attribute first, while the player is still at the old track's end, then
	-- the player is back at 0, then MusicSync seeks to the shared moment
	truthy(p.at(25 + DT, DT, "B", "0.2:drop,3:burst") == "", "fired on the track change")
	truthy(p.at(0, DT) == "", "fired at the new track's start")
	truthy(p.at(0.5, DT) == "", "fired across the seek to the shared moment")
	local fired = p.play(0.5 + DT, 4)
	truthy(#fired == 1 and fired[1]:find("burst"), table.concat(fired, "; "))
end)

test("a track change back to the same map starts it afresh", function()
	local p = player("A", MAP)
	p.play(0, 25)
	p.at(0, DT, "B", "")
	truthy(p.at(0, DT, "A", MAP) == "", "fired on the change")
	local fired = p.play(DT, 21)
	truthy(#fired == 2, table.concat(fired, "; "))
end)

test("a retimed map re-indexes like a seek", function()
	local p = player("A", MAP)
	p.play(0, 15)
	truthy(p.at(15 + DT, DT, "A", "12:drop,16:burst") == "", "fired on the retime")
	local fired = p.play(15 + 2 * DT, 17)
	truthy(#fired == 1 and fired[1]:find("burst"), table.concat(fired, "; "))
end)

test("empty, unknown and missing tracks: nothing fired, not mapped", function()
	for _, case in { { "A", "" }, { "A", nil }, { nil, nil }, { "A", "x:drop" } } do
		local p = player(case[1], case[2])
		local fired, mapped = p.at(0)
		for _ = 1, 120 do
			local f, m = p.at(0)
			fired, mapped = fired .. f, mapped or m
		end
		truthy(fired == "" and not mapped, tostring(case[1]) .. " / " .. tostring(case[2]))
	end
end)

test("mapped while the track has a cue, before and after them all", function()
	local p = player("A", "5:drop")
	local _, before = p.at(0)
	p.play(DT, 10)
	local _, after = p.at(10 + DT)
	truthy(before and after, "mapped " .. tostring(before) .. " " .. tostring(after))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
