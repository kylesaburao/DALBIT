--!strict
-- Run from the root with luau studio/services/ServerScriptService/DalbitFood/tests/order_tally.luau
local TableHolds = require("../TableHolds")
local departed, diner, npc = {}, {}, {}
local function order(id: number, owner: any, key: string): TableHolds.Order
	return {
		id = id,
		owner = owner,
		key = key,
		isPlayer = owner ~= npc,
		items = { drink = id },
		payload = {},
		state = "open",
	}
end
local tickets = {
	order(1, departed, "a"),
	order(2, diner, "a"),
	order(3, npc, "a"),
	order(4, "gift", "a"),
	order(5, diner, "b"),
	order(6, diner, "a"),
}
local visits = 0
local function listed(t: TableHolds.Order): TableHolds.Row?
	visits += 1
	local row: TableHolds.Row = { id = t.id, items = t.items, state = t.state }
	return if t.state == "open" then row else nil
end
local first = TableHolds.orders(tickets, listed)
assert(visits == 4, "each personal ticket visited once")
assert(first.a.count == 9, "departed guest stays charged, gifts and NPCs excluded")
assert(first.a.byOwner[diner].count == 8, "personal total")
assert(first.a.byOwner[diner].rows[2].id == 6, "stable panel order")
tickets[2].key = "b"
tickets[1].state = "finished"
local nextPass = TableHolds.orders(tickets, listed)
assert(nextPass.a.count == 6 and nextPass.b.count == 7, "re-read after transfer and completion")
assert(nextPass.a.byOwner[departed] == nil, "finished guest gone")
print("1 passed, 0 failed")
