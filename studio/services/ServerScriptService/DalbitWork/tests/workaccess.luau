--!strict
-- Offline tests for WorkAccess.mayRole, the one role lock the WORK panel and the DJ line (DeckHooks.may) ask: a free role, STAFF
-- before and after the profile loads, a pass holder's profile, and the lock while no profile has loaded. Over a fake profile api
-- and fake players. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitWork/tests/workaccess.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkAccess = require("../WorkAccess")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")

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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the fake Kit's names: a lock on the DJ role, a free role, and the staff attribute
local STAFF_ATTRIBUTE, DJ_LOCK, FREE_ROLE = "StaffFlag", "DjPass", "Cook"
local DJ = WorkNames.Role.Dj

local function player(name: string, staff: boolean): any
	return {
		Name = name,
		GetAttribute = function(_self, attribute: string): any
			return if attribute == STAFF_ATTRIBUTE and staff then true else nil
		end,
	}
end

-- an access over a profile api whose reads are the table passed (nil: not loaded), with each say recorded
local function access(reads: { [any]: any }): (WorkAccess.Access, { string }, { full: number, narrow: number })
	local said: { string } = {}
	local calls = { full = 0, narrow = 0 }
	local kit = {
		Profile = {
			RoleLocks = { [DJ_LOCK] = { Moon = 1, Roles = { DJ } } },
			Ranks = { Roles = {}, Steps = {}, Piping = {} },
		},
		Store = { Passes = {}, PassOrder = {} },
		Atmosphere = { Staff = { attribute = STAFF_ATTRIBUTE } },
	} :: any
	local api = {
		read = function(p: any): any
			calls.full += 1
			return reads[p]
		end,
		workRead = function(p: Player): WorkAccess.WorkRead?
			calls.narrow += 1
			return reads[p]
		end,
	}
	return WorkAccess.new({
		api = api,
		kit = kit,
		say = function(reason: string, _message: string)
			table.insert(said, reason)
		end,
	}),
		said,
		calls
end

test("a free role and STAFF both need an accepting ledger to book", function()
	local reads: { [any]: any } = {}
	local a = access(reads)
	for _, worker in { player("Fresh", false), player("Staff", true) } do
		eq(a.mayRole(worker, FREE_ROLE), true, "eligible")
		eq(a.canBook(worker), false, "no profile yet")
		reads[worker] = { acceptingWork = true, authoritative = false }
		eq(a.canBook(worker), true, "ready after failed read")
		reads[worker].acceptingWork = false
		eq(a.canBook(worker), false, "leaving")
	end
end)

test("STAFF are eligible for a locked role before their profile loads", function()
	-- catches a staff player refused the DJ line by start-up order (the profile still loading)
	local staff = player("Staff", true)
	local a, said, calls = access({})
	eq(a.mayRole(staff, DJ), true, "staff, no profile")
	eq(a.mayRole(player("Fresh", false), FREE_ROLE), true, "free role")
	eq(calls.full + calls.narrow, 0, "no profile calls")
	eq(#said, 0, "nothing said")
end)

test("STAFF may work a locked role their loaded profile does not list", function()
	-- catches the staff answer depending on what the profile reports
	local staff = player("Staff", true)
	local a = access({ [staff] = { roles = {}, ranks = {} } })
	eq(a.mayRole(staff, DJ), true, "staff, profile without the role")
end)

test("a pass holder may work the role once the profile lists it, and not before it loads", function()
	-- catches a pass holder let in without a profile, or refused with one that lists the role
	local holder = player("Holder", false)
	local reads: { [any]: any } = {}
	local a, said, calls = access(reads)
	eq(a.mayRole(holder, DJ), false, "not loaded")
	eq(said[1], "may:Holder", "the lock is said")
	eq(calls.narrow, 1, "one eligibility check")
	eq(calls.full, 0, "no fallback")
	reads[holder] = { roles = { DJ }, ranks = {}, acceptingWork = true }
	eq(a.mayRole(holder, DJ), true, "loaded with the role")
	reads[holder].acceptingWork = false
	eq(a.mayRole(holder, DJ), true, "still eligible on departure")
	eq(a.canBook(holder), false, "cannot book on departure")
	reads[holder].roles = {}
	eq(a.mayRole(holder, DJ), false, "revoked")
	eq(calls.narrow, 4, "fresh role checks")
	eq(calls.full, 1, "only booking reads the full profile")
end)

test("a guest without the role is locked; a free role needs no profile", function()
	-- catches a lock that opens for anyone, or a free role that waits for the profile
	local guest = player("Guest", false)
	local a = access({ [guest] = { roles = {}, ranks = {} } })
	eq(a.mayRole(guest, DJ), false, "locked")
	eq(a.mayRole(player("Fresh", false), FREE_ROLE), true, "free role, no profile")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, ", "))
end
