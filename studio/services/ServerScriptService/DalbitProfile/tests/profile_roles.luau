--!strict
-- Offline tests for ProfileRoles, the profile's side of player shifts (brief 61 items 34, 35 and 44): the shift event's
-- JOB and SHIFT pay, the first shift's lower bar, the rank-ups (their MOON once, the Kind.Rank grant), the UnlockRole request
-- and what ProfileApi.read reports, on the real rules and fake server functions. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_roles.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the tests'
-- own, so a change to Kit's never changes what the code is held to.
local ProfileApi = require("../ProfileApi")
local ProfileRoles = require("../ProfileRoles")
local ProfileShift = require("../../../ReplicatedStorage/DalbitProfile/ProfileShift")
local ProfileState = require("../ProfileState")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local Catalogue = require("../../../../build/Catalogue")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local err: any = nil
	local ok = xpcall(fn, function(e: any)
		err = e
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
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

local K = {
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = {
		Welcome = 100,
		Meal = 20,
		Toast = 5,
		Job = 5,
		Shift = 50,
		Visit = 25,
		Daily = 10,
		Celeb = 15,
		Umbra = 100,
		Chef = 10,
	},
	Spend = { Spill = 5 },
	Chef = { MinPieces = 3 },
	Spill = { Free = 2 },
	Meal = { MinBites = 3, AwaySeconds = 120 },
	Shift = { MinMinutes = 15, MinJobs = 3 },
	FirstShift = { MinMinutes = 5, MinJobs = 3 },
	VisitAreas = { "HwaMain" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = { "meals", "toasts", "nightsOut", "skyGardenNights", "traysCarried" },
	Best = { "toastTable" },
	Ranks = {
		Roles = { "Host", "Server", "Dj" },
		Steps = {
			{ Name = "NEW", At = 0 },
			{ Name = "CREW", At = 2 },
			{ Name = "SENIOR", At = 3 },
			{ Name = "LEAD", At = 4 },
		},
		UpMoon = 25,
		UpWord = "RANK UP",
		Piping = { SENIOR = "Brass", LEAD = "Gold" },
	},
	RoleLocks = { Dj = { Moon = 2500, Roles = { "Dj" } } },
	RefusedToast = "NOT ENOUGH MOON",
}
local R = ProfileRules.new(
	K,
	Catalogue,
	{},
	"Vip",
	{ Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 }, VipPass = "Vip", DoublePass = "DoubleMoon" }
)

-- the profile API, bound to a recorder of the grants a rank-up makes
local fixed: { { id: string, points: number, word: string } } = {}
local fixedResult = true -- what the stub's grantFixed answers
local rankEvents: { any } = {}
ProfileApi.bind({
	discoverWrap = function()
		return false
	end,
	goal = function()
		return false
	end,
	bump = function()
		return true
	end,
	grantFixed = function(_p: Player, id: string, points: number, word: string): boolean
		table.insert(fixed, { id = id, points = points, word = word })
		return fixedResult
	end,
	grantPlay = function(): boolean
		return true
	end,
	grantTitle = function(): boolean
		return true
	end,
	section = function(): { [string]: any }?
		return nil
	end,
	setSection = function(): boolean
		return false
	end,
	workRead = function(): ProfileApi.WorkRead?
		return nil
	end,
	read = function(): ProfileApi.Read?
		return nil
	end,
})
ProfileApi.granted:Connect(function(_p: Player, grant: any)
	if grant.kind == ProfileApi.Kind.Rank then
		table.insert(rankEvents, grant)
	end
end)

local clock = 1000000
local said: { string } = {}
local roles = ProfileRoles.new({
	sessionOnly = true,
	isStaff = function()
		return false
	end,
	K = K :: ProfileRoles.Config,
	Rules = ProfileRules,
	R = R,
	roster = { "Host", "Server", "Dj" },
	now = function(): number
		return clock
	end,
	say = function(key: string, _message: string)
		table.insert(said, key)
	end,
})

local player = {} :: any
local state = ProfileState.new(ProfileRules.session("sid", ProfileRules.decode({}, R), true))
state.ready = true
local toasts: { string } = {}
local granted = 0
local start: ProfileRoles.Start = {
	H = {},
	watch = function() end,
	scope = nil :: any,
	stateOf = function(): ProfileState.State?
		return state
	end,
	grant = function(_p: Player, _s: ProfileState.State, ok: boolean, _e: any): boolean
		if ok then
			granted += 1
		end
		return ok
	end,
	toast = function(_p: Player, words: string)
		table.insert(toasts, words)
	end,
}
roles.start(start)

local Shift = WorkNames.ShiftEvent
local function view(): any
	return ProfileRules.view(state.session, R)
end
-- one whole shift in `role` of `minutes` with `jobs` jobs
local function shift(role: string, minutes: number, jobs: number)
	roles.handle(start, player, Shift.ClockIn, role)
	for _ = 1, jobs do
		roles.handle(start, player, Shift.Job, nil)
	end
	clock += minutes * 60
	roles.handle(start, player, Shift.ClockOut, nil)
end

test(
	"a job on shift pays JOB and counts its stat; a job off shift or of an unknown stat pays nothing and is warned",
	function()
		local base = view().balance
		roles.handle(start, player, Shift.Job, nil)
		eq(view().balance, base, "off shift pays nothing")
		eq(#said >= 1, true, "and is warned")
		roles.handle(start, player, Shift.ClockIn, "Host")
		roles.handle(start, player, Shift.Job, "traysCarried")
		eq(view().balance, base + K.Earn.Job, "JOB")
		eq(view().stats.traysCarried, 1, "the stat")
		roles.handle(start, player, Shift.Job, "cocktails")
		eq(view().balance, base + K.Earn.Job, "an unknown stat pays nothing")
		roles.handle(start, player, Shift.ClockOut, nil)
	end
)

test("the first shift pays SHIFT after 5 minutes with 3 jobs; the next needs 15", function()
	local before = view().balance
	shift("Host", 5, 3)
	eq(view().shifts.Host, 1, "the shift counts for its role")
	eq(view().balance, before + 3 * K.Earn.Job + K.Earn.Shift, "3 jobs and SHIFT")
	local after = view().balance
	shift("Host", 14, 3)
	eq(view().shifts.Host, 1, "14 minutes is short now")
	eq(view().balance, after + 3 * K.Earn.Job, "only the jobs")
end)

test(
	"a rank-up grants its MOON once through grantFixed with a stable id, and fires Kind.Rank with the role and rank",
	function()
		fixed, rankEvents = {}, {}
		shift("Host", 15, 3) -- Host's 2nd saved shift: CREW
		eq(#fixed, 1, "one grant")
		eq(fixed[1].id, "Host:CREW", "the role and the rank, stable across servers")
		eq(fixed[1].points, K.Ranks.UpMoon, "25")
		eq(fixed[1].word, K.Ranks.UpWord, "the toast's word")
		eq(#rankEvents, 1, "one Rank grant")
		eq(rankEvents[1].role, "Host", "its role")
		eq(rankEvents[1].rank, "CREW", "its rank")
		shift("Host", 15, 3) -- 3rd: SENIOR
		eq(fixed[2].id, "Host:SENIOR", "the next rank")
		shift("Host", 15, 3)
		shift("Host", 15, 3) -- a 5th shift, past LEAD at 4: nothing more
		eq(#fixed, 3, "LEAD was the last step, no grant after it")
		eq(fixed[3].id, "Host:LEAD", "LEAD")
	end
)

test("a shift that pays nothing grants no rank and does not move the ladder", function()
	fixed = {}
	shift("Server", 1, 0)
	eq(view().shifts.Server, nil, "no shift saved")
	eq(#fixed, 0, "no grant")
end)

test("usable and ranksOf: STAFF and saved shifts open a lock; ranks are each ladder's", function()
	eq(table.concat(roles.usable(view(), false, state.session), ","), "Host,Server", "the Dj lock holds")
	eq(table.concat(roles.usable(view(), true, state.session), ","), "Host,Server,Dj", "STAFF")
	local r = roles.ranksOf(view())
	eq(r.Host.rank, "LEAD", "Host")
	eq(r.Server.rank, "NEW", "Server")
	eq(r.Host.nextAt, nil, "LEAD has no next")
end)

test(
	"UnlockRole spends the MOON and opens the lock; too little MOON toasts NOT ENOUGH MOON and records nothing",
	function()
		local entries = #state.session.ledger.entries
		eq(roles.unlock(player, state, "Dj", false), false, "short of 2,500")
		eq(toasts[#toasts], K.RefusedToast, "the player sees why")
		eq(#state.session.ledger.entries, entries, "nothing recorded")
		state.session.stored.balance = 3000
		eq(roles.unlock(player, state, "Dj", false), true, "covered")
		eq(table.concat(roles.usable(view(), false, state.session), ","), "Host,Server,Dj", "the lock is open")
		eq(roles.unlock(player, state, "Dj", false), false, "again")
		eq(roles.unlock(player, state, "Nope", false), false, "an unknown key")
	end
)

test("a rank-up whose grantFixed is refused is not announced as Kind.Rank", function()
	shift("Server", 15, 3) -- Server's 1st saved shift: no rank yet
	rankEvents = {}
	fixedResult = false
	shift("Server", 15, 3) -- its 2nd: CREW, the grant refused
	fixedResult = true
	eq(#rankEvents, 0, "no Rank grant fired for a refused rank-up")
end)

test("UnlockRole is refused for STAFF with a warning and no toast, and records nothing", function()
	local entries, toastCount, warned = #state.session.ledger.entries, #toasts, #said
	eq(roles.unlock(player, state, "Dj", true), false, "STAFF may not spend MOON on a lock")
	eq(#state.session.ledger.entries, entries, "nothing recorded")
	eq(#toasts, toastCount, "no toast")
	eq(#said, warned + 1, "warned")
end)

test(
	"a ClockOut's reason: Completed pays SHIFT at any length, Forfeit pays none quietly, an unknown one is warned",
	function()
		-- catches the reason dropped on the event (item 78's SHIFT held to the bar, a forfeit paid), a forfeit warned as a
		-- fault, or an unknown reason that leaves the shift open
		local Why = WorkNames.ClockOutWhy
		local before, saved = view().balance, view().shifts.Dj or 0
		roles.handle(start, player, Shift.ClockIn, "Dj")
		clock += 60
		roles.handle(start, player, Shift.ClockOut, Why.Completed)
		eq(view().shifts.Dj, saved + 1, "a minute with no jobs, completed: a saved Dj shift")
		eq(view().balance >= before + K.Earn.Shift, true, "SHIFT paid")
		local warned = #said
		roles.handle(start, player, Shift.ClockIn, "Dj")
		for _ = 1, 3 do
			roles.handle(start, player, Shift.Job, nil)
		end
		clock += 15 * 60
		roles.handle(start, player, Shift.ClockOut, Why.Forfeit)
		eq(view().shifts.Dj, saved + 1, "a forfeit saves no shift")
		eq(#said, warned, "a forfeit is the rules working, not warned")
		roles.handle(start, player, Shift.ClockIn, "Dj")
		roles.handle(start, player, Shift.ClockOut, "Strange")
		eq(#said > warned, true, "an unknown reason is warned")
		eq(state.session.memory.shift, nil, "and still ends the shift")
	end
)

test("a detached plain close matches an immediate close and cannot consume a successor", function()
	local function fixture(id: string): any
		local session = ProfileRules.session(id, ProfileRules.decode({}, R), true)
		ProfileRules.setFactor(session, function()
			return 2
		end)
		ProfileRules.clockIn(session, WorkNames.Role.Dj, clock)
		for _ = 1, K.FirstShift.MinJobs do
			ProfileRules.job(session, {}, clock, R)
		end
		return session
	end
	local finish = clock + K.FirstShift.MinMinutes * ProfileShift.Time.SecondsPerMinute
	local original, control = fixture("original"), fixture("control")
	local ok, entry = ProfileRules.clockOut(control, finish, R, nil)
	eq(ok, true, "ordinary close qualified")
	local receipt = assert(ProfileRules.captureShift(original, finish, R, nil), "capture")
	eq(receipt.first, true, "first-shift threshold frozen")
	eq(receipt.points, entry.points, "same pay")
	eq(ProfileRules.resolveShift(control, receipt, false), false, "wrong owner")
	ProfileRules.setFactor(original, nil)
	ProfileRules.clockIn(original, "Server", finish)
	ProfileRules.clockOut(original, finish, R, ProfileShift.How.Completed)
	ProfileRules.clockIn(original, "Host", finish)
	local successor = original.memory.shift
	local paid, landed = ProfileRules.resolveShift(original, receipt, false)
	eq(paid, true, "still qualified")
	eq(landed.points, entry.points, "original multiplier once")
	eq(landed.id, receipt.id, "original grant")
	eq(original.memory.shift, successor, "new shift intact")
	eq(ProfileRules.resolveShift(original, receipt, false), false, "only once")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, "; "))
end
