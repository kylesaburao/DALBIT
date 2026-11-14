--!strict
-- Offline tests for the local rider's holds (ReplicatedStorage.DalbitSkyCar.SkyCarRiderLock). They catch an exit that
-- leaves the jump off or the prompt gate held (a hold that outlives a death, a respawn, a stand-up, the car's unlock or
-- the script), a release run twice when two exits come together (a death then CharacterRemoving), a release with no
-- hold, a second hold that stacks, the prompt gate held only in flight (R2: no world prompt while seated at all) and the
-- jump locked while the seats are free. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_rider_lock.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarRiderLock = require("../SkyCarRiderLock")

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

-- each tier's holds and releases
type Count = { holds: number, releases: number }
type Counts = { seat: Count, lock: Count }

local function hook(count: Count): SkyCarRiderLock.Hook
	return {
		hold = function()
			count.holds += 1
		end,
		release = function()
			count.releases += 1
		end,
	}
end

local function counted(): (SkyCarRiderLock.Lock, Counts)
	local counts: Counts = { seat = { holds = 0, releases = 0 }, lock = { holds = 0, releases = 0 } }
	return SkyCarRiderLock.new({ seat = hook(counts.seat), lock = hook(counts.lock) }), counts
end

local X = SkyCarRiderLock.Exit
local EXITS: { SkyCarRiderLock.Exit } = { X.Unlocked, X.LeftSeat, X.Died, X.CharacterRemoving, X.Cleanup }

test("each exit ends both holds exactly once", function()
	local named = 0
	for _ in SkyCarRiderLock.Exit do
		named += 1
	end
	assert(named == #EXITS, "every exit is in the list: " .. named)
	for _, exit: SkyCarRiderLock.Exit in EXITS do
		local lock, counts = counted()
		SkyCarRiderLock.settle(lock, true, true, X.Unlocked)
		assert(SkyCarRiderLock.release(lock, exit), exit .. " ends the holds")
		assert(counts.seat.releases == 1 and counts.lock.releases == 1, exit .. ": each released once")
		assert(not SkyCarRiderLock.held(lock) and not SkyCarRiderLock.seated(lock), exit .. ": nothing held")
		assert(lock.exit == exit, exit .. ": named")
		for _, other: SkyCarRiderLock.Exit in EXITS do
			assert(not SkyCarRiderLock.release(lock, other), exit .. " then " .. other .. ": nothing more")
		end
		assert(counts.seat.releases == 1 and counts.lock.releases == 1, exit .. ": still once after every other exit")
	end
end)

test("seated holds the prompt gate alone; locked adds the jump; unlocking ends the jump alone", function()
	local lock, counts = counted()
	SkyCarRiderLock.settle(lock, true, false, X.Unlocked)
	assert(SkyCarRiderLock.seated(lock) and not SkyCarRiderLock.held(lock), "seated: the gate, no jump lock")
	assert(counts.seat.holds == 1 and counts.lock.holds == 0, "seated: holds")
	SkyCarRiderLock.settle(lock, true, true, X.Unlocked)
	assert(SkyCarRiderLock.held(lock) and counts.lock.holds == 1 and counts.seat.holds == 1, "locked: the jump too")
	SkyCarRiderLock.settle(lock, true, false, X.Unlocked)
	assert(counts.lock.releases == 1 and counts.seat.releases == 0, "unlocked: the jump back, the gate kept")
	assert(SkyCarRiderLock.seated(lock), "still seated")
	-- locked but out of the seat (the server reseats them): neither is held
	SkyCarRiderLock.settle(lock, false, true, X.LeftSeat)
	assert(not SkyCarRiderLock.seated(lock) and not SkyCarRiderLock.held(lock), "out of the seat: nothing held")
	assert(counts.seat.releases == 1, "the gate released once")
end)

test("a release with no hold does nothing", function()
	local lock, counts = counted()
	for _, exit: SkyCarRiderLock.Exit in EXITS do
		assert(not SkyCarRiderLock.release(lock, exit), exit)
	end
	assert(counts.seat.releases == 0 and counts.lock.releases == 0, "no release")
end)

test("a second hold does not stack, and a new hold after an exit holds again", function()
	local lock, counts = counted()
	SkyCarRiderLock.settle(lock, true, true, X.Unlocked)
	SkyCarRiderLock.settle(lock, true, true, X.Unlocked)
	assert(counts.seat.holds == 1 and counts.lock.holds == 1, "one hold each")
	SkyCarRiderLock.release(lock, X.Died)
	SkyCarRiderLock.settle(lock, true, true, X.Unlocked)
	assert(counts.lock.holds == 2 and SkyCarRiderLock.held(lock), "held again")
	SkyCarRiderLock.release(lock, X.Cleanup)
	assert(counts.seat.releases == 2 and counts.lock.releases == 2, "each hold released once")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_rider_lock: " .. table.concat(failed, ", "))
end
