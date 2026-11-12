--!strict
-- Offline test of the DJ panel header's SONG and TURN CAP values (DalbitMix/MixPanelHeader.luau; brief 61 BC-DJ-8, the
-- Main and Phone boards). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_header.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_header: " .. table.concat(failed, "; "))
end
