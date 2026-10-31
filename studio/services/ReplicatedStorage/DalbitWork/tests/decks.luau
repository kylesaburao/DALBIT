-- Offline tests for the DJ's DECKS (phase 6c2; docs/detail-notes/6c/6c2-plan.md "DECKS"): DeckRules' helpers for the
-- server's Decks (when NEXT is picked, which track changes count, the view's pads and HYPE) and for DecksHud (the
-- time, the CROSSFADE slider, a firing's age, FILTER's sweep, HYPE's shake) on the real Kit.Work.Decks. Plan.luau
-- and Kit.luau are passed in as source text and loaded in a shim environment (as tests/work.luau). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expected numbers
-- are worked by hand from Kit.Work.Decks' values as the tests read them.
local DeckRules = require("../DeckRules")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local D, V = Kit.Work.Decks, Kit.Work.Client

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual, expected, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- Kit.Work.Decks
test("kit: the club zone is a deck zone; NEXT's lead is the reach and the load; the HUD's values are published", function()
	local zones = {}
	for _, chip in Kit.Work.Chips do
		if chip.deck then
			zones[chip.deck] = true
			eq(V["Player_" .. chip.deck], Kit.Sound.Playlists[chip.deck][1], "the zone's player " .. chip.deck)
		end
	end
	eq(zones[D.ClubZone], true, "the ECLIPSE DJ's zone")
	near(D.NextLead, Kit.Sound.Sync.PressLead + D.NextLoad, "NextLead")
	eq(V.ClubZone, D.ClubZone)
	eq(V.InClubAttribute, Kit.ClubLife.Client.InClubAttribute)
	eq(V.ReduceMotion, Kit.ClubLife.Client.ReduceMotion)
	for name, value in D.Fx do
		eq(V["Fx_" .. name], value, "Fx_" .. name)
	end
	for _, pad in D.Pads do
		eq(type(V["Pad_" .. pad]), "string", "the pad's word " .. pad)
	end
	-- every Client value is an attribute: no table among them
	for name, value in V do
		eq(type(value) ~= "table", true, "Client." .. tostring(name) .. " is a table")
	end
end)

test("kit: FILTER sweeps down from the top, ECHO repeats a beat", function()
	eq(D.Fx.FilterLow < D.Fx.FilterHigh, true)
	near(D.Fx.EchoDelay, 60 / Kit.Detail.WASH_BPM, "one beat")
	eq(D.Fx.EchoFeedback > 0 and D.Fx.EchoFeedback < 1, true, "the repeats die away")
end)

-- ---------------------------------------------------------------- the server's rules
test("plan: NEXT is picked lead before the end, once its pick falls inside the window", function()
	local deck = DeckRules.new()
	local lead, within = D.NextLead, Kit.Work.Tick
	-- a 100 s track from 0: the pick at 100 - lead
	eq(DeckRules.plan(deck, 0, 100, 50, lead, within), nil, "nothing queued")
	DeckRules.queue(deck, "B", { "A", "B" })
	eq(DeckRules.plan(deck, 0, nil, 99, lead, within), nil, "no length known")
	eq(deck.next, "B", "still queued")
	local early = 100 - lead - within - 0.5
	eq(DeckRules.plan(deck, 0, 100, early, lead, within), nil, "past the window")
	local now = 100 - lead - within / 2
	local key, delay = DeckRules.plan(deck, 0, 100, now, lead, within)
	eq(key, "B")
	near(delay :: number, within / 2, "the wait to the pick")
	eq(deck.next, nil, "left the queue")
	eq(deck.picked, "B", "marked as the deck's own pick")
	-- past the pick time (a late queue): at once
	DeckRules.queue(deck, "A", { "A", "B" })
	local _, late = DeckRules.plan(deck, 0, 100, 100, lead, within)
	eq(late, 0, "no wait")
end)

test("changed: a new key, or the deck's pick of the key playing starting again", function()
	eq(DeckRules.changed("A", 10, "B", 50, nil), true, "a new key")
	eq(DeckRules.changed("A", 10, "A", 20, nil), false, "a seek or resume of the same key")
	eq(DeckRules.changed("A", 10, "A", 20, "A"), true, "the deck picked the playing key again")
	eq(DeckRules.changed("A", 10, "A", 10, "A"), false, "nothing new yet")
	eq(DeckRules.changed(nil, nil, nil, nil, nil), false, "no music")
	-- with seen: the deck's own pick counts as played (seen false), a staff change clears NEXT (seen true)
	local deck = DeckRules.new()
	DeckRules.queue(deck, "B", { "A", "B" })
	DeckRules.plan(deck, 0, 100, 100, D.NextLead, Kit.Work.Tick)
	eq(DeckRules.seen(deck, "B"), false, "a NEXT that played")
	DeckRules.queue(deck, "A", { "A", "B" })
	eq(DeckRules.seen(deck, "C"), true, "a staff pick")
	eq(deck.next, nil, "NEXT cleared")
end)

test("running and hypeReady: the view's pads and HYPE", function()
	local deck = DeckRules.new()
	eq(next(DeckRules.running(deck, 0, D)), nil, "none")
	eq(DeckRules.hypeReady(deck, D), nil, "never fired")
	DeckRules.pad(deck, "Filter", 100, D)
	DeckRules.pad(deck, "Echo", 100 - D.PadSeconds, D)
	local r = DeckRules.running(deck, 100 + D.PadSeconds / 2, D)
	eq(r.Filter, 100 + D.PadSeconds, "FILTER until")
	eq(r.Echo, nil, "ECHO over")
	DeckRules.hype(deck, 40, D)
	eq(DeckRules.hypeReady(deck, D), 40 + D.HypeGap)
end)

-- ---------------------------------------------------------------- the HUD's rules
test("time: M:SS, whole seconds", function()
	eq(DeckRules.time(0), "0:00")
	eq(DeckRules.time(59.9), "0:59")
	eq(DeckRules.time(61), "1:01")
	eq(DeckRules.time(605), "10:05")
	eq(DeckRules.time(-3), "0:00", "never below 0")
end)

test("share and slide: the CROSSFADE slider on its range and step", function()
	local c = D.Crossfade
	eq(DeckRules.share(c.min, D), 0)
	eq(DeckRules.share(c.max, D), 1)
	eq(DeckRules.share(c.max + 10, D), 1, "clamped")
	eq(DeckRules.slide(0, D), c.min)
	eq(DeckRules.slide(1, D), c.max)
	eq(DeckRules.slide(-1, D), c.min, "clamped")
	-- the middle of the range, on the step
	eq(DeckRules.slide(0.5, D), DeckRules.fade((c.min + c.max) / 2, D))
	local v = DeckRules.slide(0.37, D)
	eq((v - c.min) % c.step, 0, "on the step")
	eq(DeckRules.slide(DeckRules.share(c.start, D), D), c.start, "the start round-trips")
end)

test("fired: a firing's age inside its time, else nil", function()
	eq(DeckRules.fired(nil, 10, D.PadSeconds), nil, "never fired")
	eq(DeckRules.fired("x", 10, D.PadSeconds), nil, "not a time")
	eq(DeckRules.fired(10, 10, D.PadSeconds), 0, "just now")
	eq(DeckRules.fired(10, 10 + D.PadSeconds, D.PadSeconds), nil, "over")
	eq(DeckRules.fired(10, 9, D.PadSeconds), nil, "a clock behind the server's")
	near(DeckRules.fired(10, 10 + D.ShakeSeconds / 2, D.ShakeSeconds) :: number, D.ShakeSeconds / 2, "half the shake")
end)

test("sweep: FILTER from the top to the low at the middle and back", function()
	local F, s = D.Fx, D.PadSeconds
	near(DeckRules.sweep(0, s, F.FilterHigh, F.FilterLow), F.FilterHigh, "start")
	near(DeckRules.sweep(s / 2, s, F.FilterHigh, F.FilterLow), F.FilterLow, "middle")
	near(DeckRules.sweep(s, s, F.FilterHigh, F.FilterLow), F.FilterHigh, "end")
	-- a quarter in: halfway in pitch, the geometric mean
	near(DeckRules.sweep(s / 4, s, F.FilterHigh, F.FilterLow), math.sqrt(F.FilterHigh * F.FilterLow), "a quarter")
	near(DeckRules.sweep(s * 2, s, F.FilterHigh, F.FilterLow), F.FilterHigh, "past the end")
end)

test("shake: full at the press, eased out to nothing", function()
	local s = D.ShakeSeconds
	eq(DeckRules.shake(0, s), 1)
	eq(DeckRules.shake(s, s), 0)
	eq(DeckRules.shake(s * 2, s), 0, "past it")
	near(DeckRules.shake(s / 2, s), 0.25, "a quarter at the half")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("decks tests failed: " .. table.concat(failed, "; "))
end
