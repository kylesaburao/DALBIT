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
print("1 passed, 0 failed")
