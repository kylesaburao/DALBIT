--!strict
-- Offline test of REQUEST GRILL's server state (DalbitFood/FoodGrillFor.luau) over the real TablesideRules and names, with a
-- stand-in queue, grill and table of plain values. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_grillfor.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local FoodGrillFor = require("../FoodGrillFor")
local TablesideNames = require("../../../ReplicatedStorage/DalbitTableside/TablesideNames")
local TablesideRules = require("../../../ReplicatedStorage/DalbitTableside/TablesideRules")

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

local KEY, KIND, SPOT, PRIORITY = "T1", "GrillFor", "Grill", 9
local Chip = TablesideNames.Chip

-- a fresh world: a clock, the grill's load, who is seated, what was sent, posted and dropped
local function world(coverage: boolean)
	local w = {
		t = 0,
		pieces = 1,
		plates = 0,
		seated = { "ann", "bo" } :: { any },
		sent = {} :: { { any } },
		posted = {} :: { { any } },
		dropped = 0,
		said = 0,
		nextId = 0,
	}
	local grillFor = FoodGrillFor.new({
		rules = TablesideRules,
		names = TablesideNames,
		cfg = { IdleSeconds = 30 },
		kind = KIND,
		spotId = SPOT,
		priority = PRIORITY,
		post = function(kind: string, key: string, spot: string?, opts: { priority: number? }?): number?
			if not coverage then
				return nil
			end
			w.nextId += 1
			local entry: { any } = { kind, key, spot, if opts ~= nil then opts.priority else nil, w.nextId }
			table.insert(w.posted, entry)
			return w.nextId
		end,
		drop = function()
			w.dropped += 1
		end,
		load = function(): (number, number)
			return w.pieces, w.plates
		end,
		now = function(): number
			return w.t
		end,
		seated = function(): { any }
			return w.seated
		end,
		send = function(player: any, key: string, chip: string)
			table.insert(w.sent, { player, key, chip })
		end,
		say = function()
			w.said += 1
		end,
	})
	return w, grillFor
end
local function lastChip(w: any): string
	return w.sent[#w.sent][3]
end

test("a press with a piece on the grill posts one player-priority job and tells every diner ASKED", function()
	local w, g = world(true)
	g.request("ann", KEY)
	eq(#w.posted, 1, "one job")
	eq(w.posted[1][1], KIND, "kind")
	eq(w.posted[1][3], SPOT, "the Grill spot")
	eq(w.posted[1][4], PRIORITY, "player priority")
	eq(#w.sent, 2, "both diners told")
	eq(lastChip(w), Chip.Asked, "asked")
	eq(g.isOpen(KEY), true, "open")
end)

test("a second press cancels: the job is dropped and the chip is back to Request", function()
	local w, g = world(true)
	g.request("ann", KEY)
	g.request("bo", KEY)
	eq(w.dropped, 1, "dropped")
	eq(g.isOpen(KEY), false, "closed")
	eq(lastChip(w), Chip.Request, "request again")
end)

test("nothing to grill posts nothing and reads ORDER MEAT FIRST; a meat plate is enough", function()
	local w, g = world(true)
	w.pieces = 0
	g.request("ann", KEY)
	eq(#w.posted, 0, "nothing posted")
	eq(lastChip(w), Chip.OrderFirst, "order first")
	w.plates = 1
	g.request("ann", KEY)
	eq(#w.posted, 1, "a plate is something to grill")
end)

test("a job nobody covers warns and leaves the chip at Request", function()
	local w, g = world(false)
	g.request("ann", KEY)
	eq(w.said, 1, "warned")
	eq(g.isOpen(KEY), false, "not open")
	eq(lastChip(w), Chip.Request, "still askable")
end)

test("done closes only its own request; another kind or a stale id is not this one's", function()
	local w, g = world(true)
	g.request("ann", KEY)
	eq(g.done({ kind = "SwapGrate", key = KEY, id = 1 }), false, "another kind")
	eq(g.done({ kind = KIND, key = KEY, id = 99 }), false, "a stale id")
	eq(g.isOpen(KEY), true, "still open")
	eq(g.done({ kind = KIND, key = KEY, id = 1 }), true, "its own")
	eq(g.isOpen(KEY), false, "closed")
	eq(w.dropped, 0, "a finished job is not dropped")
end)

test("the sitting's end drops the request", function()
	local w, g = world(true)
	g.request("ann", KEY)
	g.cleared(KEY)
	eq(w.dropped, 1, "dropped")
	eq(g.isOpen(KEY), false, "closed")
end)

test("step closes a request idle for IdleSeconds with nothing on the grill, and keeps one with pieces", function()
	local w, g = world(true)
	g.request("ann", KEY)
	w.t = 100
	g.step(w.t)
	eq(g.isOpen(KEY), true, "pieces on the grill keep it")
	w.pieces = 0
	w.t = 110
	g.step(w.t)
	eq(g.isOpen(KEY), true, "idle, not long enough")
	w.t = 140
	g.step(w.t)
	eq(g.isOpen(KEY), false, "closed unpaid")
	eq(w.dropped, 1, "dropped")
	eq(lastChip(w), Chip.OrderFirst, "the chip follows")
end)

test("a watched table's chip follows the grill; an empty table is forgotten", function()
	local w, g = world(true)
	g.watch("ann", KEY)
	eq(lastChip(w), Chip.Request, "on open")
	local before = #w.sent
	g.step(1)
	eq(#w.sent, before, "unchanged: nothing sent")
	w.pieces = 0
	g.step(2)
	eq(lastChip(w), Chip.OrderFirst, "the grill emptied")
	w.seated = {}
	g.step(3)
	w.pieces = 1
	local n = #w.sent
	g.step(4)
	eq(#w.sent, n, "forgotten once nobody sits there")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
