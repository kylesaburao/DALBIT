--!strict
-- luau studio/npc/tests/kitchen_coverage.luau
local Coverage = require("../KitchenCoverage")
local Service = require("../Service")
local Kitchen = require("../Kitchen")
local Staff = require("../Staff")
local cfg = {
	JobRoles = {
		Cook = { Cook = true },
		Plate = { Pass = true, Bartender = true },
		Carry = { Server = true, Bartender = true },
		Lift = { Pass = true, Server = true },
	},
}
local food = {
	Zone = "Kitchen",
	OpenOrders = 3,
	Priority = { Player = 1, Party = 0 },
	Classes = { Rice = { plate = 1 }, Stew = { cook = 5, plate = 1 }, Drink = { plate = 1 } },
	LiftRide = { Lower = 8 },
	Bar = { Prefix = "Bar:", Places = { Cart = true }, Classes = { Drink = true } },
}
local server = { m = Staff.newServer("floor", { Hall = true }, 0) }
local pass = { m = Staff.new("pass", "Pass", { Kitchen = true }, 0), retired = false, covered = false }
local cook = { m = Staff.new("cook", "Cook", { Kitchen = true }, 0) }
local bar = { m = Staff.new("bar", "Bartender", { ["Bar:Cart"] = true }, 0) }
local map = Coverage.new()
local function refresh(workers: { any })
	Coverage.refresh(map, workers, cfg, function(r)
		return not r.retired or r.covered
	end)
end
local function accepts(items: { [string]: number }): boolean
	return Coverage.accepts(map, food, items, "Cart", "Hall", nil)
end
assert(not accepts({ Rice = 1 }), "startup has no worker")
local warm = Kitchen.new(Service.new(), food)
local party: any = { state = "Wait", deadline = 10 }
party.pendingFood = { owner = party, key = "warm", zone = "Hall", items = { Rice = 1 } }
Coverage.resume(map, warm, party, 0)
assert(#warm.tickets == 0, "unavailable during startup")
refresh({ server, bar, cook })
assert(not accepts({ Rice = 1 }), "only Pass can plate in the kitchen")
assert(accepts({ Drink = 1 }), "bar-only order unaffected")
refresh({ server, bar, pass })
assert(not accepts({ Stew = 1 }), "requires cook")
assert(accepts({ Rice = 1 }), "fast lane")
Coverage.resume(map, warm, party, 1)
Coverage.resume(map, warm, party, 2)
assert(#warm.tickets == 1, "one admission when staffed")
party.pendingFood = { owner = party, key = "late", zone = "Hall", items = { Rice = 1 } }
Coverage.resume(map, warm, party, 10)
assert(not party.pendingFood and #warm.tickets == 1, "expired wait")
refresh({ server, bar, pass, cook })
assert(accepts({ Stew = 1, Drink = 1 }), "fully staffed")
pass.retired = true
refresh({ server, bar, pass, cook })
assert(not accepts({ Rice = 1 }), "retired without holder")
pass.covered = true
refresh({ server, bar, pass, cook })
assert(accepts({ Rice = 1 }), "player cover")
local q = Service.new()
local kitchen = Kitchen.new(q, food)
local function order()
	return Kitchen.order(kitchen, {
		items = { Rice = 1, Drink = 1 },
		key = "meal",
		owner = "player",
		isPlayer = true,
		zone = "Hall",
		place = "Cart",
	}, 0)
end
local first = order()
local function take(worker: any)
	return Service.takeAs(q, worker, worker.m.role, worker.m.zones, 0, cfg, nil)
end
assert(take(pass) == first[1].job, "pass claims ticket")
Service.giveBack(q, pass)
local released = first[1].job
assert(released and released.staff == nil, "lost worker releases its job")
pass.retired, pass.covered = false, false
refresh({ server, bar, pass, cook })
local recovered = take(pass)
assert(recovered and recovered == first[1].job, "recovery resumes same ticket")
Service.finish(q, recovered)
Kitchen.update(kitchen, 1)
local second = order()
local notices = 0
local function cancel()
	Coverage.cancelLost(map, kitchen, pass.m, cfg, function()
		notices += 1
	end)
end
cancel()
assert(notices == 0, "no cancellation while covered")
refresh({ server, bar, cook })
cancel()
cancel()
assert(notices == 1, "one cancellation notice")
assert(Kitchen.get(kitchen, second[1].id) == nil, "unserviceable ticket removed")
assert(Kitchen.get(kitchen, first[1].id) ~= nil, "already plated food continues")
assert(Kitchen.get(kitchen, second[2].id) ~= nil, "same batch bar ticket survives")
assert(kitchen.batches[2].open == 1, "batch reservation released")
for _, job in q.jobs do
	assert(job.ticket ~= second[1].id, "no abandoned job")
end
for step = 2, 5 do
	for _, worker in { server, bar } do
		local job = Service.takeAs(q, worker, worker.m.role, worker.m.zones, step, cfg, nil)
		if job then
			Service.finish(q, job)
		end
	end
	Kitchen.update(kitchen, step)
end
assert(#q.jobs == 0 and #kitchen.batches == 0 and #kitchen.tickets == 0, "remaining work completed")

-- A tablet is a destination independent of who prepares each class. No jobs or
-- pending reservations can escape a refused basket or a failed partial move.
local Bus = require("../FoodBus")
local Carry = require("../TrayCarry")
local active: { [number]: any } = {}
local serial, limit, committed = 0, math.huge, 0
local anchor = {}
local function cancelBar(token: number): boolean
	local pending = active[token] ~= nil
	active[token] = nil
	return pending
end
local function reserve(ticket: any): number?
	if serial >= limit then
		return nil
	end
	serial += 1
	active[serial] = table.clone(ticket.items)
	return serial
end
Bus.current = function(d: any)
	return d.anchor == anchor
end
local function commit(tray: any): (boolean, boolean)
	if not cancelBar(tray.barToken) then
		return false, false
	end
	committed += 1
	return true, false
end
Bus.setBars({
	reserve = reserve,
	cancel = cancelBar,
	commit = commit,
	reset = function()
		table.clear(active)
	end,
	trim = function(ticket: any)
		active[ticket.barToken] = table.clone(ticket.items)
	end,
})
local destination = { anchor = anchor }
local spec: Kitchen.OrderSpec = {
	owner = party,
	items = { Rice = 1, Drink = 1 },
	key = "cart",
	place = "Cart",
	zone = "Hall",
	destination = destination,
	bus = Bus,
}
limit = 1
assert(#Kitchen.order(kitchen, spec, 6) == 0 and next(active) == nil, "rollback across production lanes")
assert(#q.jobs == 0 and #kitchen.tickets == 0 and #kitchen.batches == 0, "rejected before publication")
limit = math.huge
local warmBar = Kitchen.served(kitchen, spec, 7)
assert(#warmBar == 2 and #kitchen.tickets == 0 and #q.jobs == 0, "warm bar tickets already retired")
for _, tray in warmBar do
	assert(
		tray.bar
			and tray.destination.anchor == destination.anchor
			and table.isfrozen(tray.destination)
			and tray.owner == party,
		"retained destination and original owner"
	)
	assert(Bus.finishBar(tray, true), "one lay")
	local again, lost = Bus.finishBar(tray, true)
	assert(not again and not lost, "duplicate ignored")
end
assert(committed == #warmBar and next(active) == nil, "all reservations committed")
local mixed = table.clone(spec)
mixed.place = nil
local original = Kitchen.order(kitchen, mixed, 8)[1]
local before = assert(original.barToken, "original token")
local to: Kitchen.Target = { key = "patio", zone = "Hall", destination = { anchor = anchor }, bus = Bus }
limit = serial
assert(Kitchen.move(kitchen, original, { Drink = 1 }, to, 9) == nil, "destination full")
assert(#kitchen.tickets == 1 and original.items.Drink == 1 and active[before].Drink == 1, "failed move untouched")
limit = math.huge
local moved = assert(Kitchen.move(kitchen, original, { Drink = 1 }, to, 10))
local after = assert(moved.barToken, "split token")
assert(after ~= before and moved.items.Rice == nil and active[after].Drink == 1, "new token per split")
assert(active[before].Rice == 1 and active[before].Drink == nil, "old footprint reduced")
Kitchen.drop(kitchen, party, moved.key, moved.id)
assert(active[after] == nil and active[before] ~= nil, "split cancellation isolated")
local grill = assert(Kitchen.move(kitchen, original, nil, { key = "grill", zone = "Hall" }, 11))
assert(not grill.bar and grill.barToken == nil and next(active) == nil, "grill retarget releases the reservation")
Kitchen.drop(kitchen, party)
local trays = Kitchen.served(kitchen, spec, 12)
local empty: any = { laid = true, carried = false }
local laid, lost = Bus.finishBar(trays[1], Carry.delivery(empty) ~= Carry.DELIVERY.None)
assert(not laid and lost, "None releases despite retirement")
Bus.commitBar = nil
laid, lost = Bus.finishBar(trays[2], true)
assert(not laid and lost and next(active) == nil, "missing commit still releases")
assert(#Kitchen.served(kitchen, spec, 13) == 0, "no admission without commit")
Bus.commitBar = commit
local stale = Kitchen.served(kitchen, spec, 14)
anchor = {}
laid, lost = Bus.finishBar(stale[1], true)
assert(not laid and lost, "replacement anchor")
assert(Bus.resetBars, "registered reset")()
assert(not Bus.finishBar(stale[2], true) and next(active) == nil, "reset")
destination.anchor = anchor
refresh({ server, bar, pass, cook })
local pending = Kitchen.order(kitchen, mixed, 15)
assert(#pending == 1 and next(active) ~= nil, "new reservation after reset")
refresh({ server, bar, cook })
cancel()
assert(next(active) == nil and #kitchen.tickets == 0, "loss of coverage frees the footprint")
-- A worker has handed off a kitchen-made bar order. Until the pass advances,
-- a returning diner must not redirect the deferred lay to their grill.
local returning = table.clone(mixed)
returning.owner, returning.isPlayer = "diner", true
local ticket = Kitchen.order(kitchen, returning, 16)[1]
local token = assert(ticket.barToken, "deferred reservation")
local plateJob = assert(ticket.job, "plate")
Service.finish(q, plateJob)
Kitchen.update(kitchen, 17)
local carryJob = assert(ticket.job, "carry")
assert(carryJob.kind == Service.KIND.Carry, "worker has the delivery")
local hand: any = { sets = { { ticket = ticket, id = ticket.id, trays = { {} }, laid = false } } }
local ops: any = {
	setDown = function()
		return true, nil
	end,
}
local carried, receipt = Carry.setDown(hand, ticket.id, ops)
assert(carried and receipt == nil, "bar tray defers placement")
Service.finish(q, carryJob)
local target: Kitchen.Target = { key = "grill", zone = "Hall", bus = Bus }
assert(Kitchen.move(kitchen, ticket, nil, target, 18) == nil, "completed Carry cannot move")
assert(Kitchen.move(kitchen, ticket, { Drink = 1 }, target, 18) == nil, "completed Carry cannot split")
local delivered = Kitchen.update(kitchen, 19)
assert(#delivered == 1 and delivered[1].key == mixed.key and delivered[1].barToken == token, "original delivery")
assert(Bus.finishBar(delivered[1], true) and next(active) == nil, "pending lay commits at its reserved top")
Bus.setBars(nil)
print("3 passed, 0 failed")
