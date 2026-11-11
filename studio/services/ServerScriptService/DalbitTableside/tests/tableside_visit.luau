--!strict
-- Offline test of a staff player's GRILL FOR GUESTS visit (DalbitTableside/TablesideVisit.luau) over the real TablesideRules and
-- TablesideConfig on this test's own numbers, a stand-in grill seam of plain values and THE LINE's marks as plain strings. Each
-- test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitTableside/tests/tableside_visit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local Grill = require("../../../ReplicatedStorage/DalbitFood/Grill")
local TablesideConfig = require("../../../ReplicatedStorage/DalbitTableside/TablesideConfig")
local TablesideRules = require("../../../ReplicatedStorage/DalbitTableside/TablesideRules")
local TablesideVisit = require("../TablesideVisit")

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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local GRILL: Grill.Config = {
	Classes = {
		Thin = { Kind = "meat", Fatty = false, Flip = true, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 },
	},
	CharDelay = 30,
	BurntDeepen = 20,
	Capacity = { Large = 5 },
	SmokeDone = 0.25,
	SizzleRaw = 0.5,
	SizzleDone = 0.8,
	SizzleBurnt = 0.75,
	NpcReact = { 1, 3 },
	NpcDistractChance = 0.1,
	NpcLateReact = { 1, 2 },
	HelpAfter = 6,
	VisitPieces = 2,
	Strip = { Pieces = 4, BiteMax = 0.4, MinPiece = 0.1, NpcCutAt = 0.5 },
	Flare = { Every = { 100, 140 }, Lasts = 10, Radius = 1, Rate = 2 },
	Dirt = { PerBurnt = 1, SwapAt = 3, RetryAfter = 30 },
}
local CFG = TablesideConfig.from({
	Food = {
		Grill = GRILL,
		GrillFor = { Pieces = 3, IdleSeconds = 40, TableGap = 200 },
		Menu = { GrillGap = 7 },
	},
	Npc = { ActTime = { GrillFor = 3 } },
})

local KEY = "T1"
local PERFECT, PLAIN = "Perfect", "Plain" -- this test's marks: the visit only collects them
type User = { name: string }

-- a stand-in piece: done pieces are takeable and turnable ones are the neglected, by this table's flags
type Fake = { id: number, take: boolean, turn: boolean, mark: string }

-- a fresh world: a clock, pieces on the grill, a plate, and what was bumped
type Opts = { requested: boolean?, plate: boolean?, reach: boolean? }
local function world(opts: Opts?)
	local o: Opts = if opts ~= nil then opts else {}
	local w = {
		t = 0,
		pieces = {} :: { Fake },
		plate = o.plate ~= false,
		requested = o.requested == true,
		reach = o.reach ~= false,
		posted = 0,
		cleared = nil :: ((key: string) -> ())?,
		bumps = 0,
	}
	local user: User = { name = "staff" }
	local seam: TablesideVisit.Seam<Fake> = {
		now = function()
			return w.t
		end,
		load = function(): (number, number)
			return #w.pieces, 0
		end,
		pieces = function()
			return w.pieces
		end,
		hasDiner = function()
			return true
		end,
		plated = function()
			return w.plate
		end,
		requested = function()
			return w.requested
		end,
		ensureJob = function()
			w.posted += 1
			return true
		end,
		turn = function(_key: string, id: number, _actor: number): Fake?
			for _, p in w.pieces do
				if p.id == id then
					p.turn = false
					return p
				end
			end
			return nil
		end,
		take = function(_key: string, id: number): Fake?
			for i, p in w.pieces do
				if p.id == id then
					table.remove(w.pieces, i)
					return p
				end
			end
			return nil
		end,
		onCleared = function(fn: (key: string) -> ()): () -> ()
			w.cleared = fn
			return function() end
		end,
	}
	local visit = TablesideVisit.new({
		seam = function()
			return seam
		end,
		reach = function()
			return w.reach
		end,
		actorOf = function()
			return 1
		end,
		idOf = function(piece: Fake): number
			return piece.id
		end,
		turnPick = function(pieces: { Fake }): number?
			for _, p in pieces do
				if p.turn then
					return p.id
				end
			end
			return nil
		end,
		takePick = function(pieces: { Fake }): number?
			for _, p in pieces do
				if p.take then
					return p.id
				end
			end
			return nil
		end,
		markOf = function(piece: Fake): string
			return piece.mark
		end,
		visitDone = function(taken: number): boolean
			return TablesideRules.visitDone(taken, CFG)
		end,
		idleExpired = function(since: number, now: number): boolean
			return TablesideRules.idleExpired(since, now, CFG)
		end,
		pays = function(requested: boolean, taken: number, lastPaid: number?, now: number): boolean
			return TablesideRules.paysVisit(requested, taken, lastPaid, now, CFG)
		end,
		perfectVisit = function(marks: { string }, taken: number): boolean
			if not TablesideRules.visitDone(taken, CFG) then
				return false
			end
			for _, m in marks do
				if m ~= PERFECT then
					return false
				end
			end
			return true
		end,
		perfect = function()
			w.bumps += 1
		end,
		say = function() end,
	})
	local function addDone(n: number, mark: string)
		for i = 1, n do
			table.insert(w.pieces, { id = #w.pieces + i + 10 * i, take = true, turn = false, mark = mark })
		end
	end
	return w, user, visit, addDone
end

test("3 takes finish and pay a requested visit (a visit that never ends or never pays)", function()
	local w, user, visit, addDone = world({ requested = true })
	addDone(3, PLAIN)
	eq(visit.start(user, KEY), true, "start")
	eq(w.posted, 1, "the job is ensured")
	for i = 1, 3 do
		local done = visit.finished(user, KEY)
		eq(done, false, "not done before take " .. i)
		eq(visit.take(user, KEY), true, "take " .. i)
	end
	local done, paid = visit.finished(user, KEY)
	eq(done, true, "done after 3")
	eq(paid, true, "requested visit pays")
end)

test("an unrequested visit inside TableGap finishes unpaid (a pay farm at one table)", function()
	local w, user, visit, addDone = world()
	addDone(3, PLAIN)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	local _, firstPaid = visit.finished(user, KEY)
	eq(firstPaid, true, "the first unrequested visit pays")
	visit.stopped(user, KEY)
	w.t += CFG.TableGap - 1
	addDone(3, PLAIN)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	local done, paid = visit.finished(user, KEY)
	eq(done, true, "done")
	eq(paid, false, "inside the gap: unpaid")
	visit.stopped(user, KEY)
	w.t += 1
	addDone(3, PLAIN)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	local _, third = visit.finished(user, KEY)
	eq(third, true, "a gap past the first paid visit pays again")
end)

test("a sitting's end resets the quiet gap (a new sitting refused its first pay)", function()
	local w, user, visit, addDone = world()
	addDone(3, PLAIN)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	visit.finished(user, KEY)
	visit.stopped(user, KEY)
	local clear = w.cleared
	assert(clear ~= nil, "the visit listens for a sitting's end")
	clear(KEY)
	addDone(3, PLAIN)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	local _, paid = visit.finished(user, KEY)
	eq(paid, true, "paid at once")
end)

test("idle closes unpaid (a visit with nothing to do held forever)", function()
	local w, user, visit = world({ requested = true })
	visit.start(user, KEY)
	eq((visit.finished(user, KEY)), false, "not yet")
	w.t += CFG.IdleSeconds
	local done, paid = visit.finished(user, KEY)
	eq(done, true, "idle expired")
	eq(paid, false, "unpaid")
end)

test("a piece cooking keeps the visit from idling (a visit closed on a slow grill)", function()
	local w, user, visit = world({ requested = true })
	table.insert(w.pieces, { id = 1, take = false, turn = false, mark = PLAIN })
	visit.start(user, KEY)
	w.t += CFG.IdleSeconds * 2
	eq((visit.finished(user, KEY)), false, "something is on the grill")
end)

test("DONE after one act returns done=true, unpaid (a DONE press that leaves the visit held)", function()
	local w, user, visit, addDone = world({ requested = true })
	addDone(2, PLAIN)
	visit.start(user, KEY)
	eq(visit.take(user, KEY), true, "one take")
	eq((visit.finished(user, KEY)), false, "after the act: not done")
	visit.pressDone(user, KEY)
	local done, paid = visit.finished(user, KEY)
	eq(done, true, "DONE is done")
	eq(paid, false, "one piece is not a paid visit")
	eq(w.bumps, 0, "no perfect dish")
end)

test("a PERFECT 3-piece visit bumps perfectDishes once (HEAD CHEF never counted, or counted twice)", function()
	local w, user, visit, addDone = world({ requested = true })
	addDone(3, PERFECT)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	visit.finished(user, KEY)
	visit.finished(user, KEY)
	eq(w.bumps, 1, "one bump however often it is asked")
end)

test("a non-perfect 3-piece visit does not bump (a PLAIN piece counted as perfect)", function()
	local w, user, visit, addDone = world({ requested = true })
	addDone(2, PERFECT)
	addDone(1, PLAIN)
	visit.start(user, KEY)
	for _ = 1, 3 do
		visit.take(user, KEY)
	end
	local done, paid = visit.finished(user, KEY)
	eq(done and paid, true, "still a paid visit")
	eq(w.bumps, 0, "no bump")
end)

test("out of reach refuses an act (a turn or take from across the room)", function()
	local w, user, visit, addDone = world({ requested = true, reach = false })
	addDone(1, PLAIN)
	table.insert(w.pieces, { id = 99, take = false, turn = true, mark = PLAIN })
	visit.start(user, KEY)
	eq(visit.take(user, KEY), false, "take refused")
	eq(visit.turn(user, KEY), false, "turn refused")
	eq(#w.pieces, 2, "the grill is untouched")
end)

test("no plate leaves the piece on the grill and offers no TAKE (a piece lost off the grill)", function()
	local w, user, visit, addDone = world({ requested = true, plate = false })
	addDone(1, PLAIN)
	visit.start(user, KEY)
	eq(visit.take(user, KEY), false, "refused")
	eq(#w.pieces, 1, "the piece stays")
	eq(visit.can(KEY).take, false, "TAKE not offered")
end)

test("can: TURN follows a turnable piece, TAKE a done piece with a plate", function()
	local w, user, visit, addDone = world({ requested = true })
	visit.start(user, KEY)
	eq(visit.can(KEY).turn, false, "nothing to turn")
	table.insert(w.pieces, { id = 5, take = false, turn = true, mark = PLAIN })
	eq(visit.can(KEY).turn, true, "a turnable piece")
	eq(visit.can(KEY).take, false, "nothing done")
	addDone(1, PLAIN)
	eq(visit.can(KEY).take, true, "a done piece")
	eq(visit.turn(user, KEY), true, "the turn lands")
	eq(visit.can(KEY).turn, false, "turned")
end)

test("offerable needs a piece on the grill (an offer at an empty grill)", function()
	local w, user, visit, addDone = world()
	eq(visit.offerable(user, KEY), false, "empty")
	addDone(1, PLAIN)
	eq(visit.offerable(user, KEY), true, "a piece")
	eq(#w.pieces, 1, "unchanged")
end)

if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
print(("%d passed, 0 failed"):format(passed))
