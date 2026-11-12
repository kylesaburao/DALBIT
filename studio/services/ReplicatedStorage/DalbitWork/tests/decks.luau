-- Offline tests for the hall DJ's DECKS (DeckRules and WorkConfig.Decks) (6c-design.md decisions 1-15). Plan.luau and Kit.luau are loaded in a shim
-- environment (as the profile tests'); WorkConfig.build derives the config from them. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expected numbers
-- are worked by hand from the config's values as the tests read them.
local DeckHooks = require("../../../ServerScriptService/DalbitWork/DeckHooks")
local DeckRules = require("../DeckRules")
local WorkConfig = require("../WorkConfig")
local WorkNames = require("../WorkNames")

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
local Plan = modules.Plan
local Kit = load(kitSrc, "Kit")
local W = WorkConfig.build(Kit, Plan)
local N, F = Kit.Npc, Kit.Food
local D, V = W.Decks, W.Client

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

-- ---------------------------------------------------------------- WorkConfig.Decks
test(
	"kit: the deck zones have players; NEXT's lead is the reach and the load; the HUD's values are published",
	function()
		local zones = {}
		for _, chip in W.Chips do
			if chip.deck then
				zones[chip.deck] = true
				eq(V["Player_" .. chip.deck], Kit.Sound.Playlists[chip.deck][1], "the zone's player " .. chip.deck)
			end
		end
		eq(zones.Dj, true, "the hall DJ's zone")
		near(D.NextLead, Kit.Sound.Sync.PressLead + D.NextLoad, "NextLead")
		eq(V.ShakeFreq, Kit.ClubLife.Client.ShakeFreq)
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
	end
)

test("kit: FILTER sweeps down from the top, ECHO repeats a beat", function()
	eq(D.Fx.FilterLow < D.Fx.FilterHigh, true)
	near(D.Fx.EchoDelay, 60 / Kit.Detail.WASH_BPM, "one beat")
	eq(D.Fx.EchoFeedback > 0 and D.Fx.EchoFeedback < 1, true, "the repeats die away")
end)

-- ---------------------------------------------------------------- the server's rules
test("plan: NEXT is picked lead before the end, once its pick falls inside the window", function()
	local deck = DeckRules.new()
	local lead, within = D.NextLead, W.Tick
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

test("setFade: only a deck with CROSSFADE, a finite number from Least to Most", function()
	local FADE = D.Fade
	eq(
		FADE.Least < FADE.Most and FADE.Default >= FADE.Least and FADE.Default <= FADE.Most,
		true,
		"the default is inside the range"
	)
	local none = DeckRules.new()
	eq(DeckRules.setFade(none, FADE.Least, FADE), false, "a deck with none refuses")
	eq(none.fade, nil, "unchanged")
	local deck = DeckRules.new(FADE.Default)
	eq(DeckRules.setFade(deck, FADE.Most, FADE), true, "the most")
	eq(deck.fade, FADE.Most)
	eq(DeckRules.setFade(deck, FADE.Least, FADE), true, "the least")
	eq(DeckRules.setFade(deck, FADE.Least - 1, FADE), false, "under")
	eq(DeckRules.setFade(deck, FADE.Most + 1, FADE), false, "over")
	eq(DeckRules.setFade(deck, 0 / 0, FADE), false, "NaN")
	eq(DeckRules.setFade(deck, math.huge, FADE), false, "infinity")
	eq(DeckRules.setFade(deck, "8", FADE), false, "text")
	eq(deck.fade, FADE.Least, "a refused one leaves it")
end)

test("fade slider arithmetic: shares and whole seconds round-trip, snaps one a second", function()
	local FADE = D.Fade
	near(DeckRules.fadeShare(FADE.Least, FADE), 0, "least")
	near(DeckRules.fadeShare(FADE.Most, FADE), 1, "most")
	for s = FADE.Least, FADE.Most do
		eq(DeckRules.fadeSeconds(DeckRules.fadeShare(s, FADE), FADE), s, "round trip " .. s)
	end
	eq(DeckRules.fadeSeconds(-1, FADE), FADE.Least, "under the rail")
	eq(DeckRules.fadeSeconds(2, FADE), FADE.Most, "over the rail")
	eq(#DeckRules.fadeSnaps(FADE), FADE.Most - FADE.Least + 1, "one a second")
end)

test("view: a deck with CROSSFADE says so and one with none doesn't", function()
	local music = { track = nil, title = nil, start = nil, length = nil, paused = nil }
	eq(DeckRules.view(DeckRules.new(D.Fade.Default), "Dj", music, {}, {}, 0, D, nil).fade, D.Fade.Default)
	eq(DeckRules.view(DeckRules.new(), "Eclipse", music, {}, {}, 0, D, nil).fade, nil)
end)

test("cheer: the Kit asset's id, nothing with no key, no entry or no id", function()
	eq(DeckRules.cheer(nil, Kit.Sound.Assets), nil, "no key: HYPE plays nothing new")
	eq(DeckRules.cheer("NoSuchSound", Kit.Sound.Assets), nil, "no such entry")
	eq(DeckRules.cheer("X", { X = {} }), nil, "an entry with no id")
	eq(DeckRules.cheer("X", { X = { id = 0 } }), nil, "an id of 0 (not uploaded)")
	eq(DeckRules.cheer("X", { X = { id = 7 } }), 7, "an id")
	eq(D.HypeCheer, "HypeCheer", "the config names the cheer")
	eq(DeckRules.cheer(D.HypeCheer, Kit.Sound.Assets), 9120974708, "the licensed crowd sound")
	local bare = table.clone(Kit)
	bare.Sound = table.clone(Kit.Sound)
	bare.Sound.Assets = {}
	local W2 = WorkConfig.build(bare, Plan)
	eq(W2.Decks.HypeCheer, nil, "a place without the asset has no cheer")
	eq(W2.Client.HypeCheer, nil, "and the clients are told none")
	eq(W.Client.HypeCheer, "HypeCheer", "clients are told the key")
end)

test("hypeZone: the zone a HYPE attribute is for, only a deck zone", function()
	local zones = { "Dj", "Eclipse" }
	eq(DeckRules.hypeZone(D.HypeAttribute .. "Dj", D.HypeAttribute, zones), "Dj", "the hall")
	eq(DeckRules.hypeZone(D.HypeAttribute .. "Eclipse", D.HypeAttribute, zones), "Eclipse", "ECLIPSE")
	eq(DeckRules.hypeZone(D.HypeAttribute .. "Umbra", D.HypeAttribute, zones), nil, "not a deck zone")
	eq(DeckRules.hypeZone(D.PadAttribute .. "Dj_Echo", D.HypeAttribute, zones), nil, "a pad's attribute")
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
	DeckRules.plan(deck, 0, 100, 100, D.NextLead, W.Tick)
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

-- ---------------------------------------------------------------- DeckHooks (the MIX seam)
-- Decks.step passes `played` mixed = not DeckRules.seen(...), and Decks.pad calls `padFired` only after DeckRules.pad accepts.
test("played mixed: true for the deck's own pick, false for a foreign track", function()
	local deck = DeckRules.new(nil)
	deck.picked = "B"
	eq(not DeckRules.seen(deck, "B"), true, "the pick played: a failure marks the deck's own pick as foreign")
	eq(deck.picked, nil, "the pick is spent")
	eq(not DeckRules.seen(deck, "C"), false, "a staff skip or shuffle: a failure counts it as the player's mix")
end)

test("padFired: only an accepted pad reaches the bound handler", function()
	local deck = DeckRules.new(nil)
	local fired = {}
	local unbind = DeckHooks.bind({
		padFired = function(_player, zone, pad, at)
			table.insert(fired, zone .. pad .. at)
		end,
	})
	local function press(pad: string, now: number)
		if DeckRules.pad(deck, pad, now, D) then
			DeckHooks.padFired(nil :: any, "hall", pad, now)
		end
	end
	press(D.Pads[1], 100)
	press(D.Pads[1], 100 + D.PadSeconds / 2) -- still playing: refused
	press("NoSuchPad", 100)
	eq(#fired, 1, "a refused or unknown pad fired the hook")
	eq(fired[1], "hall" .. D.Pads[1] .. 100, "the hook carries the zone, the pad and the time")
	unbind()
	press(D.Pads[1], 100 + D.PadSeconds * 2)
	eq(#fired, 1, "an unbound handler still fires")
end)

test("stopped forwards to the bound handler and stops after unbind; unbound calls are no-ops", function()
	local count = 0
	DeckHooks.stopped(nil :: any) -- nothing bound: must not error
	local unbind = DeckHooks.bind({
		stopped = function(_p)
			count += 1
		end,
	})
	DeckHooks.stopped(nil :: any)
	eq(count, 1, "stopped not forwarded")
	unbind()
	DeckHooks.stopped(nil :: any)
	eq(count, 1, "an unbound handler still fires")
end)

test("played forwards to the bound handler and stops after unbind; unbound calls are no-ops", function()
	local got = nil
	DeckHooks.played(nil :: any, "hall", "A", 1, true) -- nothing bound: must not error
	local unbind = DeckHooks.bind({
		played = function(_p, zone, key, start, mixed)
			got = { zone, key, start, mixed }
		end,
	})
	DeckHooks.played(nil :: any, "hall", "A", 7, true)
	eq(got ~= nil and got[4], true, "played not forwarded with mixed")
	got = nil
	unbind()
	DeckHooks.played(nil :: any, "hall", "A", 7, true)
	eq(got, nil, "played fired after unbind")
end)

test("hype: false with no decks attached; forwards once attached; detach is stale-safe", function()
	local warned = 0
	DeckHooks.warn = function()
		warned += 1
	end
	eq(DeckHooks.hype(nil :: any), false, "hype without decks must refuse")
	DeckHooks.hype(nil :: any)
	eq(warned, 1, "the refusal warns once, not on every call")
	local first = {
		hype = function(_p)
			return true
		end,
	}
	local second = {
		hype = function(_p)
			return false
		end,
	}
	local detachFirst = DeckHooks.attach(first)
	eq(DeckHooks.hype(nil :: any), true, "attached decks' hype not reached")
	local detachSecond = DeckHooks.attach(second)
	detachFirst() -- stale: must not unseat the newer attach
	eq(DeckHooks.hype(nil :: any), false, "a stale detach removed the newer decks (or a refusal was lost)")
	detachSecond()
	eq(DeckHooks.hype(nil :: any), false, "detached")
end)

test("handed: the line chip's deck while claimed refuses NEXT, SKIP, pads and CROSSFADE, never HYPE", function()
	-- catches a claimed hall deck still taking a press the mixer owns, HYPE refused to the mixer, or a deck refusing
	-- anything while unclaimed or off the line chip (ECLIPSE's)
	local V2 = WorkNames.DeckVerb
	eq(DeckRules.handed(true, true), true, "the line chip, claimed")
	eq(DeckRules.handed(true, false), false, "unclaimed")
	eq(DeckRules.handed(false, true), false, "not the line chip")
	for _, verb in { V2.Next, V2.Skip, V2.Pad, V2.Fade } do
		eq(DeckRules.handedRefuses(true, verb, V2.Hype), true, verb .. " refused while handed")
	end
	eq(DeckRules.handedRefuses(true, V2.Hype, V2.Hype), false, "HYPE stays")
	for _, verb in V2 do
		eq(DeckRules.handedRefuses(false, verb, V2.Hype), false, verb .. " while not handed")
	end
	local hallLine, eclipseLine = nil, nil
	for _, chip in W.Chips do
		if chip.id == "HallDj" then
			hallLine = chip.line
		elseif chip.id == "EclipseDj" then
			eclipseLine = chip.line
		end
	end
	eq(hallLine, true, "the hall's chip is the line chip")
	eq(eclipseLine, nil, "ECLIPSE's is untouched")
	eq(type(D.RefusalWords[WorkNames.DeckRefusal.Handed]), "string", "a handed refusal has its word")
end)

test(
	"a seat the DJ line booked is the line's from its start, and one booked apart writes nothing to the chip's zone",
	function()
		-- catches a line seat whose deck writes its zone (its CROSSFADE) before any venue's claim marks it handed, a stadium seat
		-- on the hall's chip reaching the hall's zone (HYPE included), or a WORK clock-in handed without the claim
		local V2 = WorkNames.DeckVerb
		local own: DeckRules.Booking, apart: DeckRules.Booking = { apart = false }, { apart = true }
		for _, claimed in { false, true } do
			eq(DeckRules.lineHeld(own, true, claimed), true, "the line's own seat, claimed " .. tostring(claimed))
			eq(DeckRules.lineHeld(apart, true, claimed), true, "a seat booked apart, claimed " .. tostring(claimed))
			eq(
				DeckRules.lineHeld(nil, true, claimed),
				claimed,
				"a WORK clock-in on the line chip, claimed " .. tostring(claimed)
			)
		end
		eq(DeckRules.lineHeld(nil, false, true), false, "a deck off the line chip")
		for _, verb in V2 do
			eq(DeckRules.zoneRefuses(true, apart, verb, V2.Hype), true, verb .. " from a seat booked apart")
			eq(DeckRules.zoneRefuses(false, nil, verb, V2.Hype), false, verb .. " on a deck not handed")
		end
		eq(DeckRules.zoneRefuses(true, own, V2.Hype, V2.Hype), false, "HYPE from the line's own seat")
		eq(DeckRules.zoneRefuses(true, own, V2.Fade, V2.Hype), true, "CROSSFADE from the line's own seat")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("decks tests failed: " .. table.concat(failed, "; "))
end
