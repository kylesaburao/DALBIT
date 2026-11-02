--!strict
-- Offline tests for the profile's leave and shutdown saves ProfileLeave
-- (ServerScriptService.DalbitProfile.ProfileLeave), composed with the shared retry StoreRetry as the profile server
-- composes them: a save that fails is tried again (F3-01), and a grant that lands as the player leaves is saved
-- (X17-01). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_leave.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The store, the ledger
-- and the clock are fakes; the retry and leave values are the tests' own.
local ProfileLeave = require("../ProfileLeave")
local StoreRetry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")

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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local RETRY: StoreRetry.Retry = { tries = 3, gap = 5 }
local LEAVE: ProfileLeave.Leave = { grace = 1, rounds = 2 }

-- A fake player's profile: a ledger of unsaved grants and a store that fails its first `failures` writes. `onWait` and
-- `onWrite` run at each wait and each write's UpdateAsync (a grant landing then).
type Fake = {
	unsaved: number,
	stored: number,
	writes: number,
	failures: number,
	waits: { number },
	onWait: (() -> ())?,
	onWrite: (() -> ())?,
}

local function fake(unsaved: number, failures: number): Fake
	return { unsaved = unsaved, stored = 0, writes = 0, failures = failures, waits = {} }
end

-- the world the profile server gives ProfileLeave: a write retried by StoreRetry, as Profile.server's `write`
local function world(f: Fake): ProfileLeave.World
	local function wait(seconds: number)
		table.insert(f.waits, seconds)
		if f.onWait ~= nil then
			f.onWait()
		end
	end
	return {
		save = function(): (boolean, string?)
			local covered = f.unsaved -- the ledger as the write begins
			return StoreRetry.save(function()
				f.writes += 1
				if f.onWrite ~= nil then
					f.onWrite()
				end
				if f.writes <= f.failures then
					error("DataStore request failed")
				end
				f.stored += covered
				f.unsaved -= covered
				return true
			end, RETRY, wait)
		end,
		pending = function(): boolean
			return f.unsaved > 0
		end,
		wait = wait,
	}
end

test("a leave save that fails twice lands on its third try (F3-01)", function()
	local f = fake(3, 2)
	local ok, err = ProfileLeave.settle(world(f), LEAVE)
	eq(ok, true, "saved")
	eq(err, nil, "no error")
	eq(f.stored, 3, "every grant stored")
	eq(f.writes, 3, "three tries")
	eq(#f.waits, 3, "the grace and two gaps")
	eq(f.waits[1], LEAVE.grace, "the grace first")
	eq(f.waits[2], RETRY.gap, "then the retry's gap")
end)

test("a store that keeps failing gives up after the retry's tries, with its error", function()
	local f = fake(2, math.huge)
	local ok, err = ProfileLeave.settle(world(f), LEAVE)
	eq(ok, false, "not saved")
	eq(f.writes, RETRY.tries, "bounded: the retry's tries")
	eq(type(err) == "string" and string.find(err, "DataStore request failed", 1, true) ~= nil, true, "the error")
end)

test("a meal's MOON fired as its diner leaves is saved (X17-01)", function()
	-- nothing unsaved at the leave; the food's PlayerRemoving handler fires MealComplete in the leave's frames
	local f = fake(0, 0)
	f.onWait = function()
		if #f.waits == 1 then
			f.unsaved += 2 -- MEAL and CHEF
		end
	end
	local ok = ProfileLeave.settle(world(f), LEAVE)
	eq(ok, true, "saved")
	eq(f.stored, 2, "the meal's grants stored")
end)

test("a grant that lands while the leave's write is in flight is saved by the next round", function()
	local f = fake(1, 0)
	f.onWrite = function()
		if f.writes == 1 then
			f.unsaved += 1
		end
	end
	local ok = ProfileLeave.settle(world(f), LEAVE)
	eq(ok, true, "saved")
	eq(f.stored, 2, "both stored")
	eq(f.writes, 2, "two writes")
end)

test("nothing unsaved: no write", function()
	local f = fake(0, 0)
	eq(ProfileLeave.settle(world(f), LEAVE), true, "settled")
	eq(f.writes, 0, "no write")
end)

test("grants that keep landing: bounded by the rounds", function()
	local f = fake(1, 0)
	f.onWrite = function()
		f.unsaved += 1
	end
	local ok, err = ProfileLeave.settle(world(f), LEAVE)
	eq(ok, false, "not settled")
	eq(err, ProfileLeave.REASON.Rounds, "the reason")
	eq(f.writes, LEAVE.rounds, "one write per round")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
