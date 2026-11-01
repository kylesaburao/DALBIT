-- Offline tests for the city screens (brief 34): the pure ScreenContent (studio/sky/client/ScreenContent.luau) on the
-- real ScreenConfig (studio/sky/client/ScreenConfig.luau): the slots turning on the server's clock, the rotation and its
-- fallbacks to ads, every ad shown, the countdown, the landscape row and the portrait word in step, the stacked
-- letters, and every text upper case without the middle dot. The facts are the tests' own. Run from the repo root:
--     luau studio/sky/tests/screens.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ScreenContent = require("../client/ScreenContent")
local ScreenConfig = require("../client/ScreenConfig")
local SkyNames = require("../client/SkyNames")
local S = SkyNames.Slot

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local CLOCK, CLEAR, RAIN = "21:40", "CLEAR", "RAIN"
local MIDDLE_DOT = utf8.char(0xB7)

-- the facts: a clear night, the next event night 125.2 s away, no event, no drones; `with` overrides
local function facts(with: { [string]: any }?): ScreenContent.Facts
	local f: { [string]: any } = { clock = CLOCK, weather = CLEAR, eventIn = 125.2, eventOn = false, drones = false }
	if with ~= nil then
		for k, v in with do
			f[k] = v
		end
	end
	return f :: ScreenContent.Facts
end

-- the slot number of the first slot of `kind` in the rotation's pass `pass`
local function slotOf(kind: string, pass: number): number
	local at = table.find(ScreenConfig.Rotation, kind)
	assert(at ~= nil, "no " .. kind .. " slot in the rotation")
	return pass * #ScreenConfig.Rotation + at - 1
end

local function seen(t: { [string]: boolean }, key: string): { [string]: boolean }
	t[key] = true
	return t
end

test("a slot lasts Period seconds on the server's clock, 10 s", function()
	eq(ScreenConfig.Period, 10, "Period")
	eq(ScreenContent.slot(0, ScreenConfig.Period), 0, "at 0")
	eq(ScreenContent.slot(9.99, ScreenConfig.Period), 0, "just before 10 s")
	eq(ScreenContent.slot(10, ScreenConfig.Period), 1, "at 10 s")
	eq(ScreenContent.slot(1e9 + 5, ScreenConfig.Period), 1e8, "a server time a billion seconds in")
end)

test("the rotation shows the time and weather, the event night, the drones and ads", function()
	local kinds = {}
	for _, kind in ScreenConfig.Rotation do
		kinds[kind] = true
	end
	for _, kind in { S.Clock, S.Event, S.Drones, S.Ad } do
		eq(kinds[kind], true, kind .. " in the rotation")
	end
	for n = 0, #ScreenConfig.Rotation - 1 do
		eq(ScreenContent.kind(ScreenConfig, n, facts({ drones = true })), ScreenConfig.Rotation[n + 1], "slot " .. n)
	end
end)

test("the drones' slot shows an ad while no show is live", function()
	local n = slotOf(S.Drones, 0)
	eq(ScreenContent.kind(ScreenConfig, n, facts()), S.Ad, "no show")
	eq(ScreenContent.line(ScreenConfig, n, facts({ drones = true })), ScreenConfig.Lines.Drones, "a live show")
	eq(ScreenContent.word(ScreenConfig, n, facts({ drones = true })), ScreenConfig.Words.Drones, "its word")
	eq(ScreenContent.word(ScreenConfig, n, facts({ drones = true })), "DRONES", "DRONES")
end)

test("the event slot counts down to the next event night, and says so while one is on", function()
	local n = slotOf(S.Event, 0)
	eq(ScreenContent.line(ScreenConfig, n, facts()), string.format(ScreenConfig.Lines.Event, 2, 6), "125.2 s left")
	eq(
		ScreenContent.line(ScreenConfig, n, facts({ eventIn = 3600 })),
		string.format(ScreenConfig.Lines.Event, 60, 0),
		"an hour"
	)
	eq(ScreenContent.line(ScreenConfig, n, facts({ eventIn = 0 })), ScreenConfig.Lines.EventOn, "the event night dark")
	eq(ScreenContent.line(ScreenConfig, n, facts({ eventOn = true })), ScreenConfig.Lines.EventOn, "an event on")
	local unknown = facts()
	unknown.eventIn = nil
	eq(ScreenContent.line(ScreenConfig, n, unknown), ScreenContent.ad(ScreenConfig, n).line, "unknown: an ad")
	eq(ScreenContent.word(ScreenConfig, n, facts()), ScreenConfig.Words.Event, "its word")
end)

test("the countdown rounds up to the second and never goes below 0", function()
	local m, s = ScreenContent.countdown(59.01)
	eq(m * 60 + s, 60, "59.01 s shows 1:00")
	m, s = ScreenContent.countdown(61)
	eq(m, 1, "61 s minutes")
	eq(s, 1, "61 s seconds")
	m, s = ScreenContent.countdown(-3)
	eq(m + s, 0, "past")
end)

test("the clock slot shows the time and the weather; the portrait shows the weather word", function()
	local n = slotOf(S.Clock, 3)
	eq(ScreenContent.line(ScreenConfig, n, facts()), string.format(ScreenConfig.Lines.Clock, CLOCK, CLEAR), "clear")
	eq(ScreenContent.word(ScreenConfig, n, facts({ weather = RAIN })), RAIN, "RAIN")
end)

test("every ad shows over a few passes, and neighbouring ad slots differ", function()
	local lines, words = {}, {}
	local last: string? = nil
	for n = 0, 20 * #ScreenConfig.Rotation do
		if ScreenContent.kind(ScreenConfig, n, facts()) == S.Ad then
			local line = ScreenContent.line(ScreenConfig, n, facts())
			seen(lines, line)
			seen(words, ScreenContent.word(ScreenConfig, n, facts()))
			if last ~= nil and #ScreenConfig.Ads > 1 then
				assert(line ~= last, "two ad slots in a row show " .. line)
			end
			last = line
		else
			last = nil
		end
	end
	for _, ad in ScreenConfig.Ads do
		eq(lines[ad.line], true, ad.line)
		eq(words[ad.word], true, ad.word)
	end
end)

test(
	"the ads include the brief's four: an air taxi, robot noodles, a sky-garden tea house, MOONLIGHT 600 M UP",
	function()
		local all = {}
		for _, ad in ScreenConfig.Ads do
			table.insert(all, ad.line)
		end
		local text = table.concat(all, "|")
		for _, want in { "AIR TAXI", "ROBOT NOODLE", "SKY GARDEN TEA", "MOONLIGHT 600 M UP" } do
			assert(string.find(text, want, 1, true) ~= nil, "no ad with " .. want)
		end
	end
)

test("the portrait word and the landscape row change in the same slot", function()
	for n = 0, 3 * #ScreenConfig.Rotation do
		local f = facts({ drones = n % 2 == 0 })
		local kind = ScreenContent.kind(ScreenConfig, n, f)
		if kind == S.Ad then
			local ad = ScreenContent.ad(ScreenConfig, n)
			eq(ScreenContent.line(ScreenConfig, n, f), ad.line, "slot " .. n .. " row")
			eq(ScreenContent.word(ScreenConfig, n, f), ad.word, "slot " .. n .. " word")
		end
	end
end)

test("a word stacks one character a line, Hangul whole", function()
	eq(ScreenContent.stack("RAIN"), "R\nA\nI\nN", "RAIN")
	eq(ScreenContent.stack("달빛"), "달\n빛", "달빛")
	eq(ScreenContent.stack("A"), "A", "one letter")
end)

test("every text is one row, upper case, without the middle dot", function()
	local texts =
		{ ScreenConfig.Lines.EventOn, ScreenConfig.Lines.Drones, ScreenConfig.Words.Event, ScreenConfig.Words.Drones }
	for _, ad in ScreenConfig.Ads do
		table.insert(texts, ad.line)
		table.insert(texts, ad.word)
	end
	table.insert(texts, string.format(ScreenConfig.Lines.Clock, CLOCK, CLEAR))
	table.insert(texts, string.format(ScreenConfig.Lines.Event, 12, 34))
	for _, t in texts do
		eq(string.upper(t), t, t .. " upper case")
		eq(string.find(t, "\n", 1, true), nil, t .. " one row")
		eq(string.find(t, MIDDLE_DOT, 1, true), nil, t .. " no middle dot")
	end
end)

test("the spacing and the screens' look are set", function()
	assert(ScreenConfig.MarginUnits > 0 and ScreenConfig.PadUnits > 0, "a margin and a padding")
	assert(ScreenConfig.ShortSide.Landscape > 0 and ScreenConfig.ShortSide.Portrait > 0, "the canvases")
	assert(ScreenConfig.Brightness > 0, "a glow")
	assert(ScreenConfig.Refresh < ScreenConfig.Period, "a redraw inside every slot")
	eq(table.isfrozen(ScreenConfig), true, "ScreenConfig frozen")
	eq(table.isfrozen(ScreenConfig.Ads), true, "Ads frozen")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
