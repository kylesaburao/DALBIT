--!strict
-- Offline tests for the emote and dance remotes' per-player rate limit: EmoteLimits (studio/player/EmoteLimits.luau,
-- the acts and their gaps) driving the shared Limiter (ReplicatedStorage.DalbitShared.Limiter) as Emotes.server does.
-- Run from the repo root:
--     luau studio/player/tests/emote_limits.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The gaps are the
-- tests' own, distinct per act, so a Kit change never breaks a rule's test.
local EmoteLimits = require("../EmoteLimits")
local Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../services/ReplicatedStorage/DalbitShared/SayOnce")

local ACT = EmoteLimits.ACT
local VALUES: EmoteLimits.Values = { ReportGap = 0.25, SticksGap = 0.5 }

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

-- a limiter keyed by stand-in players, with its warnings recorded
local function limiter(): (Limiter.Limiter<string>, { string })
	local said: { string } = {}
	local say = SayOnce.new(function(message: string)
		table.insert(said, message)
	end)
	return Limiter.new(EmoteLimits.gaps(VALUES), say), said
end

-- every act with the gap EmoteLimits gives it
local ALL: { { act: string, gap: number } } = {
	{ act = ACT.Playing, gap = VALUES.ReportGap },
	{ act = ACT.Emote, gap = VALUES.ReportGap },
	{ act = ACT.Cheers, gap = VALUES.ReportGap },
	{ act = ACT.Sticks, gap = VALUES.SticksGap },
}

test("ACT: four distinct acts, frozen", function()
	assert(table.isfrozen(ACT), "ACT is frozen")
	local seen: { [string]: boolean } = {}
	for _, a in ALL do
		assert(seen[a.act] == nil, a.act .. " is distinct")
		seen[a.act] = true
	end
end)

test("gaps: each act's gap from the values, frozen", function()
	local gaps = EmoteLimits.gaps(VALUES)
	assert(table.isfrozen(gaps), "gaps is frozen")
	for _, a in ALL do
		eq(gaps[a.act], a.gap, a.act .. "'s gap")
	end
end)

test("each act passes once, is refused within its gap, passes at the gap", function()
	local limits, said = limiter()
	for _, a in ALL do
		local t0 = 100
		eq(limits.allow("p1", a.act, t0), true, a.act .. " first")
		eq(limits.allow("p1", a.act, t0), false, a.act .. " again at once")
		eq(limits.allow("p1", a.act, t0 + a.gap / 2), false, a.act .. " within its gap")
		eq(limits.allow("p1", a.act, t0 + a.gap), true, a.act .. " at its gap")
	end
	eq(#said, 0, "no warning for a known act")
end)

test("acts and players are apart: one's gap never refuses another", function()
	local limits = limiter()
	for _, a in ALL do
		eq(limits.allow("p1", a.act, 0), true, a.act .. " for p1")
	end
	for _, a in ALL do
		eq(limits.allow("p2", a.act, 0), true, a.act .. " for p2 at the same time")
	end
end)

test("a refused act never moves the last time", function()
	local limits = limiter()
	local gap = VALUES.ReportGap
	eq(limits.allow("p1", ACT.Playing, 0), true, "first")
	eq(limits.allow("p1", ACT.Playing, gap * 0.9), false, "within")
	eq(limits.allow("p1", ACT.Playing, gap), true, "a gap after the first, not after the refused one")
end)

test("forget clears the player's record", function()
	local limits = limiter()
	for _, a in ALL do
		eq(limits.allow("p1", a.act, 0), true, a.act .. " first")
	end
	limits.forget("p1")
	for _, a in ALL do
		eq(limits.allow("p1", a.act, 0), true, a.act .. " again after forget")
	end
end)

test("an act with no gap is refused and warned of once", function()
	local limits, said = limiter()
	eq(limits.allow("p1", "NotAnAct", 0), false, "unknown act")
	eq(limits.allow("p1", "NotAnAct", 100), false, "unknown act later")
	eq(#said, 1, "one warning")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("emote_limits: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
