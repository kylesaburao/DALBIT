--!strict
-- Offline tests for the PlayKit's audio-level rules (ServerStorage.DalbitPlayKit.PlayKitAudioRules; brief 70 item 2). They
-- catch: a sampling window outside its bounds or not the default for nil; a mean or peak miscomputed; no samples reading
-- as a level instead of zero; and a normalised ratio against a silent source (a division by zero) instead of nil. Test
-- data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_audio_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitAudioRules = require("../PlayKitAudioRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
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

test("the window is the default for nil and held between the bounds", function()
	check(PlayKitAudioRules.window(nil) == PlayKitAudioRules.DEFAULT_SECONDS, "nil is not the default")
	check(PlayKitAudioRules.window(0) == PlayKitAudioRules.MIN_SECONDS, "a short window is not raised")
	check(PlayKitAudioRules.window(1e6) == PlayKitAudioRules.MAX_SECONDS, "a long window is not cut")
	check(PlayKitAudioRules.window(2.5) == 2.5, "a window in range changed")
end)

test("the summary has the mean, the peak and the count", function()
	local s = PlayKitAudioRules.summarise({ 0.1, 0.3, 0.2 }, nil)
	check(s.samples == 3 and math.abs(s.mean - 0.2) < 1e-9 and s.peak == 0.3, "summary wrong")
	check(s.sourceMean == nil and s.ratio == nil, "a source appeared from nowhere")
end)

test("no samples read as zero", function()
	local s = PlayKitAudioRules.summarise({}, nil)
	check(s.samples == 0 and s.mean == 0 and s.peak == 0, "empty summary is not zero")
end)

test("the ratio is the listener's mean over the source's", function()
	local s = PlayKitAudioRules.summarise({ 0.1, 0.1 }, { 0.4, 0.4 })
	check(s.sourceMean == 0.4 and s.ratio ~= nil and math.abs((s.ratio :: number) - 0.25) < 1e-9, "ratio wrong")
end)

test("a silent source gives no ratio", function()
	local s = PlayKitAudioRules.summarise({ 0.1 }, { 0, 0 })
	check(s.sourceMean == 0 and s.ratio == nil, "a ratio against silence")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
