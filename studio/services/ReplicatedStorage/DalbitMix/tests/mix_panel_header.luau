--!strict
-- Offline test of the DJ panel header's SONG and TURN CAP values and its line notice (DalbitMix/MixPanelHeader.luau; brief 61 BC-DJ-8, the
-- Main and Phone boards). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_header.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelHeader = require("../MixPanelHeader")

local SONGS = MixConfig.Turn.Songs
local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

test("song: the song on now of the turn's, never 0 and never past the turn's songs", function()
	expect(MixPanelHeader.song(0) == `1 OF {SONGS}`, "a turn with nothing on air yet is on its first song")
	expect(MixPanelHeader.song(2) == `2 OF {SONGS}`, "two played: the second is on")
	expect(MixPanelHeader.song(SONGS + 2) == `{SONGS} OF {SONGS}`, "a turn past its songs stays at the last")
end)

test("cap: minutes and seconds left, rounded up; nothing without a cap", function()
	expect(MixPanelHeader.cap(nil) == nil, "no cap known: no words, TURN CAP hides")
	expect(MixPanelHeader.cap(559.2) == "9:20", "559.2 s is 9:20, rounded up")
	expect(MixPanelHeader.cap(-3) == "0:00", "a passed cap reads 0:00")
end)

test("lineNotice: the notice shows on the open panel's header only while the server holds it", function()
	-- catches: a notice that lingers after the server clears the attribute, shows with no panel, or reads a wrong-typed value
	local words = MixNames.Words.LeaveDecksFirst
	expect(MixPanelHeader.lineNotice(words, true) == words, "an open panel shows the held notice")
	expect(MixPanelHeader.lineNotice(nil, true) == nil, "the server cleared the attribute: the tag is gone")
	expect(MixPanelHeader.lineNotice("", true) == nil, "empty words show no tag")
	expect(MixPanelHeader.lineNotice(5, true) == nil, "a non-string attribute shows no tag")
	expect(MixPanelHeader.lineNotice(words, false) == nil, "no panel: no tag")
end)

test("covers: only a tag laid over the track title's row hides that row", function()
	-- catches: the full header's tag hiding a deck's track title, or a deck tab's tag showing over the title text
	local tag = { x = 100, y = 0, w = 200, h = 20 }
	expect(MixPanelHeader.covers(tag, { x = 120, y = 2, w = 100, h = 16 }), "a title inside the tag's span is covered")
	expect(not MixPanelHeader.covers(tag, { x = 100, y = 40, w = 200, h = 16 }), "a title in a lower row is clear")
	expect(not MixPanelHeader.covers(tag, { x = 300, y = 0, w = 50, h = 20 }), "a title beside the tag is clear")
	expect(not MixPanelHeader.covers(tag, nil) and not MixPanelHeader.covers(nil, tag), "a missing rect covers nothing")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_header: " .. table.concat(failed, "; "))
end
