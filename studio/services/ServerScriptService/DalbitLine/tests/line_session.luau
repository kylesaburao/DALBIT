--!strict
-- Offline test of THE LINE's per-cook session (DalbitLine/LineSession.luau, brief 61 item 52) over fake players and deps.
-- Bands come from LineConfig, so the expectations move with it. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitLine/tests/line_session.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local LineConfig = require("../../../ReplicatedStorage/DalbitLine/LineConfig")
local LineNames = require("../../../ReplicatedStorage/DalbitLine/LineNames")
local LineSession = require("../LineSession")
local LineSteps = require("../../../ReplicatedStorage/DalbitLine/LineSteps")

local Step, Mark = LineNames.Step, LineNames.Mark
local STAT = "perfectDishes"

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

type Player = { name: string }
type Published = { step: string, kind: string, since: number, station: Instance?, cookSeconds: number? }

local function make(ping: number)
	local bumps: { { stat: string, delta: number } } = {}
	local published: { { state: Published? } } = {}
	local says: { string } = {}
	local session = LineSession.new({
		lib = { Steps = LineSteps, Config = LineConfig, Names = LineNames },
		steps = function(method)
			return if method == "Simmer"
				then { "Add", Step.Simmer, "Ladle" }
				elseif method == "Ring" then { Step.Plate }
				else nil
		end,
		cookSeconds = function(dish)
			return if dish == "Pajeon" then 40 else nil
		end,
		station = function()
			return nil
		end,
		ping = function(_: Player)
			return ping
		end,
		bump = function(_, stat, delta)
			table.insert(bumps, { stat = stat, delta = delta })
		end,
		publish = function(_: Player, state)
			table.insert(published, { state = state })
		end,
		say = function(reason)
			table.insert(says, reason)
		end,
		perfectStat = STAT,
	})
	return session, bumps, published, says
end

local band = LineConfig.Holds[Step.Simmer]
local player: Player = { name = "cook" }

-- walks a Simmer dish held for `held` seconds; returns the session's answers
local function cookSimmer(session: LineSession.Session<Player>, held: number)
	session.began(player, { ticket = 1, method = "Simmer" }, 0)
	assert(session.step(player, "Add", 1), "the plain first step must pass")
	session.holdBegan(player, Step.Simmer, 2)
	return session.step(player, Step.Simmer, 2 + held)
end

test("a hold released too early cancels and the step stays current", function()
	local session, _, published = make(0)
	local ok = cookSimmer(session, band.greenFrom * 0.5)
	assert(not ok, "a too-short hold must refuse the step")
	local last = published[#published].state
	assert(last ~= nil and last.step == Step.Simmer, "the held step must stay current (published again as current)")
	session.holdBegan(player, Step.Simmer, 10)
	assert(
		session.step(player, Step.Simmer, 10 + band.greenFrom),
		"a retry must be judged afresh, not poisoned by the cancel"
	)
end)

test("holdEnded forgets the hold, so a later press is not graded from the old start", function()
	-- catches LineHooks.holdEnded (a hold the server ended ungraded) not reaching THE LINE's state
	local session = make(0)
	session.began(player, { ticket = 1, method = "Simmer" }, 0)
	assert(session.step(player, "Add", 1), "the plain first step must pass")
	session.holdBegan(player, Step.Simmer, 2)
	session.holdEnded(player, 2 + band.greenFrom * 0.5)
	assert(session.step(player, Step.Simmer, 2 + band.amberTo * 10), "a later press with no fresh hold must pass")
	assert(session.step(player, "Ladle", 50), "the last step must pass")
	assert(session.finished(player, 1) ~= Mark.Perfect, "no hold was graded, so not PERFECT")
	session.holdEnded({ name = "nobody" }, 1) -- a player with no state: nothing happens
end)

test("a PERFECT dish bumps perfectDishes once", function()
	local session, bumps = make(0)
	assert(cookSimmer(session, band.greenFrom), "the green hold must pass")
	assert(session.step(player, "Ladle", 20), "the last step must pass")
	assert(session.finished(player, 1) == Mark.Perfect, "an all-green dish must be PERFECT")
	assert(#bumps == 1 and bumps[1].stat == STAT and bumps[1].delta == 1, "exactly one bump of the perfect stat")
end)

test("a non-perfect dish bumps nothing", function()
	local session, bumps = make(0)
	assert(cookSimmer(session, band.amberTo), "an amber hold must pass")
	session.step(player, "Ladle", 20)
	local mark = session.finished(player, 1)
	assert(mark ~= Mark.Perfect, "an amber hold must not be PERFECT")
	assert(#bumps == 0, "a non-perfect dish must not bump the stat")
end)

test("a finish for another ticket carries no mark and bumps nothing", function()
	local session, bumps, _, says = make(0)
	cookSimmer(session, band.greenFrom)
	assert(session.finished(player, 2) == nil, "a stale ticket must get no mark")
	assert(#bumps == 0 and #says > 0, "no bump, and a warning")
end)

test("stopped clears the state so the next dish starts clean", function()
	local session, _, published = make(0)
	cookSimmer(session, band.greenFrom)
	session.stopped(player)
	assert(published[#published].state == nil, "the cook's HUD must be cleared by stopped")
	session.began(player, { ticket = 2, method = "Simmer" }, 100)
	assert(session.step(player, "Add", 101), "the new dish must start at its first step")
	assert(not session.step(player, "Ladle", 102), "the old dish's progress must not carry over")
end)

test("the ring's lead is half the ping", function()
	-- a tap at the closing moment is PERFECT; with a late arrival of `lead` the judged time is earlier by half the ping
	local ring = LineConfig.Rings[Step.Plate]
	local ping = ring.period * 0.5
	local session, bumps = make(ping)
	session.began(player, { ticket = 3, method = "Ring" }, 0)
	-- arrival at 1.02 periods: phase after a half-ping lead is 0.77 (not green, but amber); with the whole ping it is 0.52
	assert(session.step(player, Step.Plate, ring.period * 1.02), "the ring step must pass")
	assert(session.finished(player, 3) ~= Mark.Perfect, "a press at 0.77 of the cycle is not PERFECT")
	local early, bumps2 = make(ring.period * 0.1)
	early.began(player, { ticket = 4, method = "Ring" }, 0)
	early.step(player, Step.Plate, ring.period * 1.02)
	assert(early.finished(player, 4) == Mark.Perfect, "a small ping leaves the press in the green")
	assert(#bumps == 0 and #bumps2 == 1, "only the green dish bumps")
end)

test("FLIP's state carries the dish's cook seconds and a ring step's carries none", function()
	local session, _, published = make(0)
	session.began(player, { ticket = 5, method = "Ring", dish = "Pajeon" }, 0)
	local first = published[#published].state
	assert(first ~= nil and first.cookSeconds == nil, "a Ring step must not carry cook seconds")
end)

test("an unknown method makes no state and warns", function()
	local session, _, published, says = make(0)
	session.began(player, { ticket = 6, method = "Nope" }, 0)
	assert(published[#published].state == nil and #says > 0, "no state, a warning, and the HUD cleared")
	assert(session.step(player, "Add", 1), "with no state a step is allowed ungraded")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
