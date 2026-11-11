--!strict
-- Offline tests for the earnings brief 61 adds to ProfileRules: the play multiplier (ProfileMultiplier, ProfileKinds), the
-- grants other systems make (fixed, play, title) and the saved sections (ProfileSections). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/profile_earn.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the tests'
-- own (the multiplier's 1.5, 2 and 3 included), so a change to Kit's values never changes what the rules are held to.
local ProfileKinds = require("../ProfileKinds")
local ProfileMultiplier = require("../ProfileMultiplier")
local ProfileRules = require("../ProfileRules")
local ProfileSections = require("../ProfileSections")
local Catalogue = require("../../../../build/Catalogue")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local err: any = nil
	local ok = xpcall(fn, function(e: any)
		err = e
	end)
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
	VisitAreas = { "HwaMain", "Umbra" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = { "meals", "toasts", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
local STORE = {
	Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 },
	VipPass = "Vip",
	DoublePass = "DoubleMoon",
}
local STARS = { star_a = { group = "g" } }
local R = ProfileRules.new(K, Catalogue, STARS, STORE.VipPass, STORE)
local M = ProfileMultiplier.new(STORE)
local NOW = 1000000

-- a session on an empty stored profile whose play factor is `factor`
local function session(factor: number?): any
	local s = ProfileRules.session("sid", ProfileRules.decode({}, R), true)
	if factor ~= nil then
		ProfileRules.setFactor(s, function(): number
			return factor
		end)
	end
	return s
end

local function points(s: any): number
	return s.ledger.entries[#s.ledger.entries].points
end

test("the factor: 1 with no pass, 1.5 VIP, 2 DOUBLE MOON, 3 both, 1 for STAFF whatever they hold", function()
	eq(M.of({}, false), 1, "none")
	eq(M.of({ Vip = true }, false), 1.5, "vip")
	eq(M.of({ DoubleMoon = true }, false), 2, "double")
	eq(M.of({ Vip = true, DoubleMoon = true }, false), 3, "both")
	eq(M.of({ Vip = true, DoubleMoon = true }, true), 1, "staff")
	eq(M.of({ Dj = true }, false), 1, "another pass")
end)

test("rounding goes to the nearest whole, halves up: TOAST 5 at 1.5x is 8, never 7 (floor) or 7.5", function()
	eq(M.scale(ProfileKinds.Kind.Toast, 5, 1.5), 8, "5 at 1.5")
	eq(M.scale(ProfileKinds.Kind.Meal, 20, 1.5), 30, "20 at 1.5")
	eq(M.scale(ProfileKinds.Kind.Job, 5, 2), 10, "5 at 2")
	eq(M.scale(ProfileKinds.Kind.Chef, 10, 3), 30, "10 at 3")
	eq(M.scale(ProfileKinds.Kind.Play, 3, 1.5), 5, "3 at 1.5 is 4.5, up")
	eq(M.scale(ProfileKinds.Kind.Play, 1, 1.5), 2, "1 at 1.5 is 1.5, up")
end)

test("a kind not earned by play, a debit and zero points are never scaled", function()
	for _, kind in { "Fixed", "Pack", "Gift", "GiftReceived", "Refund", "Rank", "Order", "Spill", "Buy" } do
		eq(M.scale(kind, 7, 3), 7, kind .. " is not multiplied")
	end
	eq(M.scale(ProfileKinds.Kind.Meal, 0, 3), 0, "zero")
	eq(M.scale(ProfileKinds.Kind.Meal, -5, 3), -5, "a negative")
end)

test("every play kind is multiplied: MEAL TOAST JOB SHIFT VISIT DAILY CELEB CARD UMBRA CHEF TEAM PLAY", function()
	local want = { "Meal", "Toast", "Job", "Shift", "Visit", "Daily", "Celeb", "Card", "Umbra", "Chef", "Team", "Play" }
	for _, kind in want do
		eq(ProfileKinds.Multiplied[kind], true, kind)
	end
	local n = 0
	for _ in ProfileKinds.Multiplied do
		n += 1
	end
	eq(n, #want, "no other kind")
end)

test("each rule credits its points at the session's factor, and the entry carries the final points", function()
	local s = session(1.5)
	ProfileRules.meal(s, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
	eq(points(s), 30, "meal")
	ProfileRules.toast(s, { meal = "t1:1:100", atTable = 2 }, NOW, R)
	eq(points(s), 8, "toast 5 at 1.5")
	ProfileRules.daily(s, NOW, R)
	eq(points(s), 15, "daily")
	ProfileRules.visit(s, "HwaMain", NOW, R)
	eq(points(s), 38, "visit 25 at 1.5 is 37.5")
	ProfileRules.celeb(s, "star_a", "job", 1, NOW, R)
	eq(points(s), 23, "celeb 15 at 1.5 is 22.5")
	ProfileRules.umbra(s, NOW, R)
	eq(points(s), 150, "umbra")
	ProfileRules.chef(s, { id = "t1:1:100", checked = true, grilled = 4, burnt = 0 }, NOW, R)
	eq(points(s), 15, "chef")
	ProfileRules.clockIn(s, "Server", NOW - 3600)
	ProfileRules.job(s, {}, NOW, R)
	eq(points(s), 8, "job")
	ProfileRules.job(s, {}, NOW, R)
	ProfileRules.job(s, {}, NOW, R)
	ProfileRules.clockOut(s, NOW, R)
	eq(points(s), 75, "shift")
end)

test(
	"the view and the saved merge hold the final points: balance and earned are the multiplied sum, the welcome not",
	function()
		local s = ProfileRules.session("sid", nil, true)
		ProfileRules.setFactor(s, function(): number
			return 3
		end)
		ProfileRules.meal(s, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
		local v = ProfileRules.view(s, R)
		eq(v.balance, K.Earn.Welcome + 60, "welcome 100 unscaled, meal 20 at 3")
		eq(v.earned, K.Earn.Welcome + 60, "earned")
		local again = ProfileRules.merge(ProfileRules.decode(ProfileRules.encode(v, R), R), s.ledger, R)
		eq(again.balance, v.balance, "a ledger merged again counts once")
	end
)

test("a session with no factor, or a factor of 1, earns the plain points", function()
	local s = session(nil)
	ProfileRules.daily(s, NOW, R)
	eq(points(s), 10, "no factor")
	local t = session(1)
	ProfileRules.daily(t, NOW, R)
	eq(points(t), 10, "factor 1")
end)

test("the factor is read at each credit: a pass bought between two grants changes the second only", function()
	local factor = 1
	local s = session(nil)
	ProfileRules.setFactor(s, function(): number
		return factor
	end)
	ProfileRules.visit(s, "HwaMain", NOW, R)
	eq(points(s), 25, "before")
	factor = 2
	ProfileRules.visit(s, "Umbra", NOW, R)
	eq(points(s), 50, "after")
end)

test("SPILL's debit and a Pack entry are never scaled", function()
	local s = session(3)
	ProfileRules.daily(s, NOW, R) -- 30 MOON to take from
	local ok, e = ProfileRules.spill(s, { id = "t1:1:100", count = 3 }, NOW, R)
	eq(ok, true, "spilled")
	eq(e.price, 5, "the debit")
	ProfileRules.record(s, "Pack", { bought = 500 })
	eq(ProfileRules.view(s, R).balance, 30 - 5 + 500, "daily at 3x, debit, pack")
end)

test("fixed is never multiplied, play is; a repeat id counts once and says granted", function()
	local s = session(3)
	local ok, e = ProfileRules.fixed(s, { id = "goal1", points = 40, word = "GOAL" }, R)
	eq(ok, true, "fixed")
	eq(e.points, 40, "fixed unscaled")
	eq(e.word, "GOAL", "the word")
	eq(e.kind, ProfileKinds.Kind.Fixed, "kind")
	local again, why = ProfileRules.fixed(s, { id = "goal1", points = 40, word = "GOAL" }, R)
	eq(again, false, "repeat")
	eq(why, "granted", "reason")
	local p1, e1 = ProfileRules.play(s, { id = "team1", points = 5, word = "TEAM" }, R)
	eq(p1, true, "play")
	eq(e1.points, 15, "play at 3x")
	eq(e1.kind, ProfileKinds.Kind.Play, "kind")
	eq((ProfileRules.play(s, { id = "team1", points = 5, word = "TEAM" }, R)), false, "play repeat")
	eq((ProfileRules.fixed(s, { id = "team1", points = 5, word = "X" }, R)), true, "fixed and play ids are apart")
end)

test("a malformed outside grant is refused as an event: no id, fraction, zero, negative, no word", function()
	local s = session(1)
	local events: { any } = {
		{ id = "", points = 5, word = "W" },
		{ id = "a", points = 2.5, word = "W" },
		{ id = "a", points = 0, word = "W" },
		{ id = "a", points = -3, word = "W" },
		{ id = "a", points = 5 },
		{ id = 7, points = 5, word = "W" },
	}
	for _, ev in events do
		local ok, why = ProfileRules.fixed(s, ev, R)
		eq(ok, false, "refused")
		eq(why, "event", "reason")
	end
	eq(#s.ledger.entries, 0, "nothing added")
end)

test("a title is given once, only an earned catalogue title, and is then usable and listed owned", function()
	local s = session(1)
	local ok, e = ProfileRules.title(s, "title_head_chef", R)
	eq(ok, true, "given")
	eq(e.kind, ProfileKinds.Kind.Title, "kind")
	eq(ProfileRules.view(s, R).owned.title_head_chef, true, "owned")
	local _, why = ProfileRules.title(s, "title_head_chef", R)
	eq(why, "owned", "again")
	local _, why2 = ProfileRules.title(s, "title_vip", R)
	eq(why2, "item", "a title sold by the pass is no earned title")
	local _, why3 = ProfileRules.title(s, "nothing", R)
	eq(why3, "item", "unknown")
end)

test("a section saves and round-trips through merge, encode and decode; the last write wins per section", function()
	local s = session(1)
	eq(ProfileRules.section(s, "quests", R), nil, "none yet")
	eq((ProfileRules.setSection(s, "quests", { done = { "a", "b" }, n = 2 }, R)), true, "saved")
	eq((ProfileRules.setSection(s, "quests", { done = { "a", "b" }, n = 2 }, R)), false, "same data is no write")
	eq((ProfileRules.setSection(s, "quests", { done = { "a", "b", "c" }, n = 3 }, R)), true, "changed")
	eq((ProfileRules.setSection(s, "other", { x = true }, R)), true, "another section")
	local view = ProfileRules.view(s, R)
	eq(view.sections.quests.n, 3, "the later write")
	eq(#view.sections.quests.done, 3, "whole section replaced")
	local stored = ProfileRules.decode(ProfileRules.encode(view, R), R)
	eq(stored.sections.quests.done[3], "c", "decoded")
	eq(stored.sections.other.x, true, "other kept")
	local copy = ProfileRules.section(s, "quests", R)
	copy.n = 99
	eq(ProfileRules.section(s, "quests", R).n, 3, "a copy, not the saved table")
end)

test("a section refuses a bad name or a value JSON can't hold, and decode drops one in the store", function()
	local s = session(1)
	local cyc: any = {}
	cyc.me = cyc
	local bads: { any } =
		{ 5, "text", { f = function() end }, { n = math.huge - math.huge }, { [1] = "a", x = "b" }, { [3] = "a" }, cyc }
	for _, bad in bads do
		local ok, why = ProfileRules.setSection(s, "x", bad, R)
		eq(ok, false, "refused")
		eq(why, "event", "reason")
	end
	eq((ProfileRules.setSection(s, "", { a = 1 }, R)), false, "empty name")
	local p = ProfileRules.decode(
		{ sections = { good = { a = 1 }, bad = { f = math.huge }, [3] = { a = 1 }, str = "no" } },
		R
	)
	eq(p.sections.good.a, 1, "kept")
	eq(p.sections.bad, nil, "infinite dropped")
	eq(p.sections.str, nil, "not a table dropped")
end)

test("sections helpers: equal and copy", function()
	eq(ProfileSections.equal({ a = { 1, 2 } }, { a = { 1, 2 } }), true, "equal")
	eq(ProfileSections.equal({ a = { 1, 2 } }, { a = { 1, 3 } }), false, "differs")
	eq(ProfileSections.equal({ a = 1 }, { a = 1, b = 2 }), false, "extra key")
	eq(ProfileSections.safe({ { 1 }, { 2 } }), true, "array of arrays")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
