-- Offline tests for the hall DJ's deck (DeckRules and WorkConfig.Decks) (6c-design.md decisions 1-15). Plan.luau and Kit.luau are loaded in a shim
-- environment (as the profile tests'); WorkConfig.build derives the config from them. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expected numbers
-- are worked by hand from the config's values as the tests read them.
local DeckHooks = require("../../../ServerScriptService/DalbitWork/DeckHooks")
local DeckRules = require("../DeckRules")
local WorkConfig = require("../WorkConfig")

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
test("kit: the deck zones have players; the house CROSSFADE is set; the HUD's values are published", function()
	local zones = {}
	for _, chip in W.Chips do
		if chip.deck then
			zones[chip.deck] = true
			eq(V["Player_" .. chip.deck], Kit.Sound.Playlists[chip.deck][1], "the zone's player " .. chip.deck)
		end
	end
	eq(zones.Dj, true, "the hall DJ's zone")
	eq(type(D.Fade.Default), "number", "the house CROSSFADE")
	eq(V.HypeGap, D.HypeGap)
	eq(V.HypeAttribute, D.HypeAttribute)
	eq(V.ShakeFreq, Kit.ClubLife.Client.ShakeFreq)
	eq(V.ReduceMotion, Kit.ClubLife.Client.ReduceMotion)
	-- every Client value is an attribute: no table among them
	for name, value in V do
		eq(type(value) ~= "table", true, "Client." .. tostring(name) .. " is a table")
	end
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
	eq(DeckRules.hypeZone("Other_Dj", D.HypeAttribute, zones), nil, "another attribute")
end)

test("fired: a firing's age inside its time, else nil", function()
	eq(DeckRules.fired(nil, 10, D.HypeGap), nil, "never fired")
	eq(DeckRules.fired("x", 10, D.HypeGap), nil, "not a time")
	eq(DeckRules.fired(10, 10, D.HypeGap), 0, "just now")
	eq(DeckRules.fired(10, 10 + D.HypeGap, D.HypeGap), nil, "over")
	eq(DeckRules.fired(10, 9, D.HypeGap), nil, "a clock behind the server's")
	near(DeckRules.fired(10, 10 + D.ShakeSeconds / 2, D.ShakeSeconds) :: number, D.ShakeSeconds / 2, "half the shake")
end)

test("shake: full at the press, eased out to nothing", function()
	local s = D.ShakeSeconds
	eq(DeckRules.shake(0, s), 1)
	eq(DeckRules.shake(s, s), 0)
	eq(DeckRules.shake(s * 2, s), 0, "past it")
	near(DeckRules.shake(s / 2, s), 0.25, "a quarter at the half")
end)

-- ---------------------------------------------------------------- DeckHooks (the MIX seam)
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

test("a seat booked apart writes nothing to the chip's zone: its HYPE is refused", function()
	-- catches a stadium seat on the hall's chip reaching the hall's zone, or the line's own seat refused its HYPE
	eq(DeckRules.apart({ apart = true }), true, "a seat booked apart")
	eq(DeckRules.apart({ apart = false }), false, "the line's own seat")
	eq(DeckRules.apart(nil), false, "no booking")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("decks tests failed: " .. table.concat(failed, "; "))
end
