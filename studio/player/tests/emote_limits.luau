--!strict
-- Offline tests for the emote and dance remotes' per-player rate limits: EmoteLimits (studio/player/EmoteLimits.luau:
-- the acts and their gaps driving the shared Limiter, ReplicatedStorage.DalbitShared.Limiter, as Emotes.server does;
-- latest and the Playing reports' latest-state rule, driven through bursts with a stand-in clock and wait).
-- Run from the repo root:
--     luau studio/player/tests/emote_limits.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The gaps are the
-- tests' own, distinct per act, so a Kit change never breaks a rule's test.
local EmoteLimits = require("../EmoteLimits")
local Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../services/ReplicatedStorage/DalbitShared/SayOnce")

local ACT = EmoteLimits.ACT
local STEP = EmoteLimits.STEP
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
	{ act = ACT.Emote, gap = VALUES.ReportGap },
	{ act = ACT.Cheers, gap = VALUES.ReportGap },
	{ act = ACT.Sticks, gap = VALUES.SticksGap },
}

test("ACT: three distinct acts, frozen", function()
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
	eq(limits.allow("p1", ACT.Emote, 0), true, "first")
	eq(limits.allow("p1", ACT.Emote, gap * 0.9), false, "within")
	eq(limits.allow("p1", ACT.Emote, gap), true, "a gap after the first, not after the refused one")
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

-- ---------------------------------------------------------------- the Playing reports' latest-state rule
local GAP = VALUES.ReportGap

test("latest: apply first and a gap after, wait the rest within, nothing more while a look is due", function()
	eq((EmoteLimits.latest(nil, 0, GAP, false)), STEP.Apply, "never applied")
	eq((EmoteLimits.latest(10, 10 + GAP, GAP, false)), STEP.Apply, "a gap after")
	local step, wait = EmoteLimits.latest(10, 10 + GAP / 4, GAP, false)
	eq(step, STEP.Wait, "within the gap")
	assert(math.abs(wait - GAP * 3 / 4) < 1e-9, "waits the rest of the gap, got " .. tostring(wait))
	eq((EmoteLimits.latest(10, 10 + GAP / 2, GAP, true)), STEP.None, "a look is due already")
end)

-- Emotes.server's glue over a list of events ({ at, key }: a report of key, or a stop when key is nil), in time order,
-- with one wait per player: returns the dance the server ends on (nil: none), and the times the dances applied
local function run(events: { { at: number, key: string? } }): (string?, { number })
	local playing = EmoteLimits.playing(GAP) :: EmoteLimits.Playing<string>
	local current: string? = nil
	local applied: { number } = {}
	local due: number? = nil
	local function look(at: number)
		due = nil
		local r = playing.due("p1", at)
		if r ~= nil then
			current = r.key
			table.insert(applied, at)
		end
	end
	for _, ev in events do
		while due ~= nil and due <= ev.at do
			look(due)
		end
		local key = ev.key
		if key == nil then
			playing.stop("p1")
			due, current = nil, nil
		else
			local apply, wait = playing.report("p1", { key = key, pair = false }, ev.at)
			if apply ~= nil then
				current = apply.key
				table.insert(applied, ev.at)
			elseif wait ~= nil then
				due = ev.at + wait
			end
		end
	end
	while due ~= nil do
		look(due)
	end
	return current, applied
end

test("playing: a burst of switches ends on the last key, applied at most once per gap", function()
	local events = {}
	for i = 1, 12 do
		table.insert(events, { at = (i - 1) * GAP / 5, key = "d" .. i })
	end
	local final, applied = run(events)
	eq(final, "d12", "the last key")
	for i = 2, #applied do
		assert(applied[i] - applied[i - 1] >= GAP - 1e-9, "applied a gap apart at least")
	end
end)

test("playing: a switch within the gap is applied when the gap ends", function()
	local final, applied = run({ { at = 0, key = "a" }, { at = GAP / 2, key = "b" } })
	eq(final, "b", "the switch")
	eq(#applied, 2, "both applied")
	assert(math.abs(applied[2] - GAP) < 1e-9, "the switch applies at the gap")
end)

test("playing: a stop inside the gap wins", function()
	local final = run({ { at = 0, key = "a" }, { at = GAP / 4, key = "b" }, { at = GAP / 2, key = nil } })
	eq(final, nil, "stopped")
end)

test("playing: a report after a stop inside the gap is held again and applies", function()
	local final = run({
		{ at = 0, key = "a" },
		{ at = GAP / 4, key = "b" },
		{ at = GAP / 2, key = nil },
		{ at = GAP * 3 / 4, key = "c" },
	})
	eq(final, "c", "the report after the stop")
end)

test("playing: forget clears the player's record", function()
	local playing = EmoteLimits.playing(GAP) :: EmoteLimits.Playing<string>
	assert(playing.report("p1", { key = "a", pair = false }, 0) ~= nil, "first applies")
	local apply, wait = playing.report("p1", { key = "b", pair = true }, 0)
	eq(apply, nil, "within the gap")
	assert(wait ~= nil, "waits")
	playing.forget("p1")
	eq(playing.due("p1", GAP), nil, "nothing held after forget")
	assert(playing.report("p1", { key = "c", pair = false }, 0) ~= nil, "applies at once after forget")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("emote_limits: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
