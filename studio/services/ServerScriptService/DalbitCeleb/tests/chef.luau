-- Offline tests for CHEF ODA RYU at the pass (CelebRuntime's chef, phase 6b2 decision 74, 6b2 interfaces 13) with the
-- real Kit.Celeb, CelebRules and CelebLookData, a stubbed kitchen (builder2's Kitchen.claimPlate, Service.finish and
-- Kitchen.unclaim behind the claim) and a stubbed house handle whose walks the tests finish by hand. Also Kit.Celeb
-- .Kitchen's stand points against Plan. Kit comes in as source text with the stubs' host
-- (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitCeleb/tests/chef.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local CelebRules = require("../CelebRules")
local CelebLookData = require("../CelebLookData")
local CelebRuntime = require("../CelebRuntime")
local HouseRules = require("../../../../npc/HouseRules")

local C = Kit.Celeb
local K = C.Kitchen
local CHEF = "oda_ryu"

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

-- a STAFF press: its reason, and ok true exactly for a start or a send-home
local REASON = CelebRules.REASON
local function visited(R, key: string, reason: string, what: string?)
	local ok, got = R.visit(key)
	eq(got, reason, what or key)
	eq(ok, reason == REASON.Started or reason == REASON.SentHome, (what or key) .. ": ok")
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function count(list: { string }, item: string): number
	local n = 0
	for _, x in list do
		n += if x == item then 1 else 0
	end
	return n
end

-- ---------------------------------------------------------------- stubs
-- a generator whose draws the test sets: NextNumber gives roll.u across its range, NextInteger its lowest
local function rollRng(u: number)
	local r = { u = u }
	function r:NextNumber(lo: number?, hi: number?): number
		local a, b = lo or 0, hi or 1
		return a + (b - a) * self.u
	end
	function r:NextInteger(lo: number, _hi: number): number
		return lo
	end
	return r
end

-- builder2's kitchen: claim gives the scripted claim (or nil) and logs every call; a claim logs finish and unclaim
local function kitchenStub(log: { string })
	local k = { calls = {}, plate = nil :: number? }
	function k.claim(key, taker, now)
		table.insert(k.calls, { key = key, taker = taker, now = now })
		if not k.plate then
			return nil
		end
		table.insert(log, "claim")
		return {
			seconds = k.plate,
			finish = function()
				table.insert(log, "finish")
			end,
			unclaim = function()
				table.insert(log, "unclaim")
			end,
		}
	end
	return k
end

-- the spot's name in Kit.Celeb.Kitchen, for the log
local function spotName(spot): string
	for _, name in { "door", "line", "pass" } do
		if K[name] == spot then
			return name
		end
	end
	return "?"
end

-- the house's handle on the chef's party: seated at a table on floor (the house walks him from any floor: floors logs
-- the floor each walk starts on); its walks end when the test says (finish)
local function handle(log: { string }, floor)
	local h = { seated_ = true, stars_ = { CHEF }, walk = nil, weights = {}, holds = {}, at = floor, floors = {} }
	function h.seated()
		return h.seated_
	end
	function h.walking()
		return false
	end
	function h.leaderAt()
		return nil
	end
	function h.seatPoints()
		return nil
	end
	function h.tableKey()
		return "Grill_7"
	end
	function h.stars()
		local out = {}
		for _, id in h.stars_ do
			table.insert(out, { id = id, model = "Model:" .. id })
		end
		return out
	end
	function h.playersNear()
		return {}
	end
	function h.play(name, starId, weight)
		eq(starId, CHEF, "the chef plays it")
		table.insert(log, "play:" .. name)
		table.insert(h.weights, weight)
	end
	function h.pose(starId, name, seconds)
		eq(starId, CHEF, "the chef poses")
		table.insert(log, "pose:" .. name .. ":" .. seconds)
	end
	function h.away(starId, spot, f, holds)
		eq(starId, CHEF, "the chef walks")
		eq(f, K.floor, "every walk's goal on the kitchen's floor")
		table.insert(h.floors, h.at)
		h.at = f
		table.insert(log, "away:" .. spotName(spot))
		h.holds[spotName(spot)] = holds
		h.walk = { there = nil }
		return true
	end
	function h.arrived(starId)
		eq(starId, CHEF, "the chef's walk")
		return h.walk and h.walk.there
	end
	function h.back(starId)
		eq(starId, CHEF, "the chef goes back")
		h.at = floor
		table.insert(log, "back")
	end
	-- the walk under way gets there (true) or not (false)
	function h.finish(there: boolean?)
		h.walk.there = if there == nil then true else there
	end
	return h
end

-- the chef's visit in the house: runtime R, its visit v, the handle h, the kitchen k, the clock and the log
local function chefVisit(opts)
	opts = opts or {}
	local log = {}
	local clock = { t = 0 }
	local k = kitchenStub(log)
	local R = CelebRuntime.new({
		cfg = C,
		rules = CelebRules,
		looks = CelebLookData,
		partyMax = Kit.Npc.PartyMax,
		rng = rollRng(opts.roll or 0),
		seed = 1,
		events = { CardGranted = { Fire = function() end }, ToastedWith = { Fire = function() end } },
		toast = function()
			return {}
		end,
		held = { put = function() end, clear = function() end },
		now = function()
			return clock.t
		end,
		kitchen = if opts.noKitchen then nil else k,
	})
	visited(R, CHEF, REASON.Started, "his visit")
	local v = R.waiting()[1]
	local h = handle(log, opts.floor or K.floor)
	if opts.noAway then
		h.away = nil
	end
	R.entered(v, h)
	-- one pass at t
	local function at(t: number)
		clock.t = t
		R.step(nil)
	end
	return R, v, h, k, at, log
end

-- runs the chef from seated to the pass: the walks finish one pass after they start. Returns the time at the pass
local function toPass(h, at): number
	at(0) -- seated: the draw
	at(K.settle) -- up, to the door
	h.finish()
	at(K.settle + 1) -- into the kitchen, to the line
	h.finish()
	at(K.settle + 2) -- the nod
	at(K.settle + 2 + K.nod.hold) -- to the pass
	h.finish()
	local t = K.settle + 3 + K.nod.hold
	at(t) -- at the pass: the first claim
	return t
end

-- ---------------------------------------------------------------- the trip
test("chef: on his chance, after settling, door (guards held there), line and nod, pass, plate, finish, back", function()
	local _, v, h, k, at, log = chefVisit({ roll = C.Stars[CHEF].kitchenChance / 2 })
	k.plate = 6
	at(0)
	truthy(v.chef and v.chef.star == CHEF, "drawn on his chance")
	at(K.settle - 1)
	eq(#log, 0, "seated till settle")
	local t = toPass(h, at)
	eq(table.concat(log, " "), "away:door away:line play:Bow away:pass claim pose:Cook:6", "door, line, nod, pass, plate")
	eq(h.holds.door, K.holds, "his guards hold at the door")
	eq(h.holds.line, nil, "and stay there")
	eq(h.weights[1], K.nod.weight, "a small nod")
	eq(#k.calls, 1, "one claim")
	eq(k.calls[1].key, "Grill_7", "his table's key")
	eq(k.calls[1].taker, "Chef:" .. CHEF, "taken as the chef")
	eq(k.calls[1].now, t, "at the kitchen's time")
	at(t + 5)
	eq(count(log, "finish"), 0, "still plating within its plate seconds")
	at(t + 6)
	eq(count(log, "finish"), 1, "finished after its plate seconds")
	eq(log[#log], "away:door", "then out by the door")
	h.finish()
	at(t + 7)
	eq(log[#log], "back", "and back to his seat")
	at(t + 100)
	eq(count(log, "back"), 1, "once")
	eq(count(log, "unclaim"), 0, "nothing given back")
	eq(v.chef.phase, "Done", "done for this visit")
end)

test("chef: not on his chance he stays seated all visit", function()
	local _, v, _, k, at, log = chefVisit({ roll = (1 + C.Stars[CHEF].kitchenChance) / 2 })
	for t = 0, 3 * K.settle do
		at(t)
	end
	eq(v.chef, false, "not drawn")
	eq(#log, 0, "never up")
	eq(#k.calls, 0, "never at the pass")
end)

test("chef: at a lower-floor table he goes too, on the same chance: up the stair to the door, the pass, back down",
	function()
	local lower = Kit.Lifts.LOWER
	truthy(lower ~= K.floor, "the lower floor is not the kitchen's")
	local _, v, h, k, at, log = chefVisit({ floor = lower, roll = C.Stars[CHEF].kitchenChance / 2 })
	k.plate = 6
	local t = toPass(h, at)
	truthy(v.chef and v.chef.star == CHEF, "drawn on his chance, wherever he sits")
	eq(h.floors[1], lower, "up from his table's floor")
	eq(table.concat(log, " "), "away:door away:line play:Bow away:pass claim pose:Cook:6", "the same trip")
	eq(h.holds.door, K.holds, "his guards hold at the door")
	at(t + 6)
	h.finish()
	at(t + 7)
	eq(log[#log], "back", "back down to his seat")
	eq(h.at, lower, "on his table's floor")
	local _, w, _, _, at2, log2 = chefVisit({ floor = lower, roll = (1 + C.Stars[CHEF].kitchenChance) / 2 })
	at2(0)
	at2(K.settle)
	eq(w.chef, false, "off his chance he stays seated there too")
	eq(#log2, 0, "never up")
end)

test("chef: no Ready plate within the wait: claims each pass, nods, and goes back", function()
	local _, _, h, k, at, log = chefVisit()
	local t = toPass(h, at)
	at(t + K.wait - 1)
	eq(count(log, "play:Bow"), 1, "still waiting: only the line's nod")
	at(t + K.wait)
	eq(#k.calls, 3, "a claim tried each pass")
	eq(count(log, "play:Bow"), 2, "nods at the pass")
	eq(count(log, "away:door"), 1, "not yet out")
	at(t + K.wait + K.nod.hold)
	eq(log[#log], "away:door", "out by the door")
	h.finish()
	at(t + K.wait + K.nod.hold + 1)
	eq(log[#log], "back", "back to his seat")
	eq(count(log, "finish") + count(log, "unclaim") + count(log, "claim"), 0, "no plate touched")
end)

test("chef: his party leaving mid-plate gives the plate back and stops his plating", function()
	local _, v, h, k, at, log = chefVisit()
	k.plate = 8
	local t = toPass(h, at)
	h.seated_ = false
	at(t + 1)
	eq(count(log, "unclaim"), 1, "unclaimed")
	eq(count(log, "finish"), 0, "not finished")
	eq(log[#log - 1], "pose:Cook:0", "the plating stopped")
	eq(count(log, "back"), 0, "his party's own walk takes him")
	at(t + 20)
	eq(count(log, "unclaim"), 1, "once")
	eq(v.chef.phase, "Done", "done")
end)

test("chef: sent home or gone mid-plate gives the plate back", function()
	local R, _, h, k, at, log = chefVisit()
	k.plate = 8
	local t = toPass(h, at)
	visited(R, CHEF, REASON.SentHome, "his chip again")
	at(t + 1)
	eq(count(log, "unclaim"), 1, "sent home: unclaimed")
	local R2, v2, h2, k2, at2, log2 = chefVisit()
	k2.plate = 8
	toPass(h2, at2)
	R2.gone(v2)
	eq(count(log2, "unclaim"), 1, "gone: unclaimed")
	eq(count(log2, "finish"), 0, "not finished")
end)

test("chef: his body gone mid-plate gives the plate back", function()
	local _, _, h, k, at, log = chefVisit()
	k.plate = 8
	local t = toPass(h, at)
	h.stars_ = {}
	at(t + 1)
	eq(count(log, "unclaim"), 1, "unclaimed")
	eq(count(log, "back"), 0, "nobody to send back")
end)

test("chef: a walk that does not get there sends him back to his seat", function()
	local _, v, h, k, at, log = chefVisit()
	at(0)
	at(K.settle)
	h.finish()
	at(K.settle + 1)
	h.finish(false) -- the line not reached
	at(K.settle + 2)
	eq(table.concat(log, " "), "away:door away:line back", "back from where the walk ended")
	eq(#k.calls, 0, "never at the pass")
	eq(v.chef.phase, "Done", "done")
end)

test("chef: no kitchen adapter, or a house with no away walk: no trip", function()
	local _, v, _, _, at, log = chefVisit({ noKitchen = true })
	at(0)
	at(K.settle)
	eq(v.chef, nil, "never drawn")
	eq(#log, 0, "never up")
	local _, v2, _, _, at2, log2 = chefVisit({ noAway = true })
	at2(0)
	at2(K.settle)
	eq(v2.chef, false, "no trip")
	eq(#log2, 0, "never up")
end)

-- ---------------------------------------------------------------- Kit.Celeb.Kitchen against Plan
local function inside(p: { number }, r: { number }): boolean
	return p[1] > r[1] and p[1] < r[3] and p[2] > r[2] and p[2] < r[4]
end

local function dist(a: { number }, b: { number }): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

test("Kitchen: the door and the guards' holds in the passage, the line and the pass inside the kitchen", function()
	local KR, D = Plan.KITCHEN, Plan.KITCHEN_DOOR
	local passage = { KR[3], D[1] - 2 * C.Diamond.reach * #C.Diamond.slots, Plan.CORE[1], D[2] + 2 * C.Diamond.reach
		* #C.Diamond.slots }
	truthy(inside(K.door.at, passage), "the door's stop in the passage")
	truthy(K.door.at[2] > D[1] and K.door.at[2] < D[2], "in front of the door")
	eq(#K.holds, #C.Diamond.slots, "a hold for each diamond slot")
	for i, hold in K.holds do
		truthy(inside(hold.at, passage), "hold " .. i .. " in the passage")
		truthy(hold.at[2] < D[1] or hold.at[2] > D[2], "hold " .. i .. " clear of the doorway")
		truthy(hold.face[1] > hold.at[1], "hold " .. i .. " faces across the passage")
		for j = 1, i - 1 do
			truthy(dist(hold.at, K.holds[j].at) >= Kit.Lifts.SpotGap, "holds " .. j .. " and " .. i .. " a body apart")
		end
	end
	local room = { KR[1], KR[2], KR[3] - Plan.ROOM_WALL, KR[4] }
	truthy(inside(K.line.at, room), "the line's stop in the kitchen")
	truthy(not inside(K.line.at, Plan.KITCHEN_ISLAND), "off the island")
	truthy(K.line.face[1] < K.line.at[1], "facing west, to the line")
	truthy(inside(K.pass.at, room), "the pass stand in the kitchen")
	truthy(K.pass.at[2] < Plan.KITCHEN_PASS[2] and K.pass.face[2] > K.pass.at[2], "on its kitchen side, facing it")
	local cook = HouseRules.post(Plan.KITCHEN_PASS, "S", Kit.Npc.CounterGap).at
	truthy(dist(K.pass.at, cook) > 2 * Kit.Lifts.SpotGap, "clear of the pass cook's post")
	truthy(K.pass.at[1] < KR[3] - Plan.ROOM_WALL - Kit.Lifts.SpotGap / 2, "a body's room off the parked leaf's wall")
	truthy(K.pass.at[2] > Plan.KITCHEN_ISLAND[4], "north of the island")
	truthy(C.Anim[K.nod.anim] == nil and Kit.Npc.Anim[K.nod.anim] ~= nil, "the nod is 6a's")
	truthy(Kit.Npc.Anim[K.plateAnim] ~= nil, "the plating is 6a's")
	truthy(K.nod.weight > 0 and K.nod.weight < 1, "a small nod")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
