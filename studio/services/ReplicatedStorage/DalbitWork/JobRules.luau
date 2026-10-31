-- The roles' jobs as rules (phase 6c2; docs/detail-notes/6c/6c2-plan.md; 6c-design.md decisions 8-11): a ticket's cook
-- method and its steps, a step's check, the pass's plates and rail, and a drink's mix and how it looks. Pure Luau on
-- plain values, no game access and no requires, so the offline tests drive it
-- (studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau).
--
-- W is Kit.Work; menu maps an item key to its menu class (MenuData's items: { [key] = class }); F is Kit.Food (its
-- Table.KitchenClass maps a menu class to the kitchen's, its Kitchen.Classes give each kitchen class's cook seconds). A
-- ticket is Kitchen's (items: kitchen class -> count; payload: a player's { basket = { [itemKey] = n } } or nil).
--
--   JobRules.cookMethod(ticket, menu, W, F) -- method (a W.Cook.Methods key), item (the basket's item it cooks, nil for
--                                           -- an NPC party's ticket), or nil when nothing on it is cooked: the
--                                           -- ticket's slowest cooked class decides, and of a basket's items of that
--                                           -- class the first by key
--   JobRules.steps(method, W)               -- its steps in order and its station (a W.Cook.Stations key)
--   JobRules.newCook(method)                -- a cook's progress { method, i = 1 }
--   JobRules.step(progress, step, W)        -- ok (the expected step), done (that was the last)
--   JobRules.holdOf(step, W)                -- a step's hold in seconds, or nil for a tap
--   JobRules.dish(ticket, menu, F)          -- the word a ticket shows as a plate: its basket's first item by key, or
--                                           -- its first kitchen class by name for an NPC party's
--   JobRules.plates(tickets, seed)          -- the pass's plates: the Ready tickets' ids in a shuffled order (the match
--                                           -- is the job: the rail keeps the tickets' own order), stable for a seed
--   JobRules.match(plateId, ticketId)       -- a plate goes with its own ticket
--   JobRules.mix(item, taps, method, W)     -- how the drink comes out: W.Bar.Looks' Right, Off (the taps are wrong) or
--                                           -- Cloudy (only the method is); an item with no recipe comes out Right
--   JobRules.drinkOf(ticket, W)             -- the first item of a player's basket with a recipe, or nil
--   JobRules.named(taps, method, W)         -- free mixing (no drink ordered): the first recipe by key whose taps these
--                                           -- are, and how it came out (Right, or Cloudy for another method); nil when
--                                           -- they make no recipe
-- The station prompts (Jobs builds a player's from these each pass):
--   JobRules.places(Plan, post, gap)        -- the house's pickups as plan points { x, y }, as the house's servers use
--                                           -- them (post is HouseRules.post, gap Kit.Npc.AisleGap): Pass (the pass's
--                                           -- dining side), ServiceLift (in front of the lower service lift door) and
--                                           -- LiftLoad (in front of the service lift's door on 151, the kitchen side)
--   JobRules.counter(Plan, spec, post, gap) -- a W.Posts entry's prompt point { x, y }: the counter's edge in front of
--                                           -- the post (gap out from its side, Kit.Npc.CounterGap), or its Plan point;
--                                           -- nil when Plan lacks it (the cart's before 6b2)
--   JobRules.skip(kind, opts)               -- Service.take's skip for a press: passes over every job but an open one
--                                           -- of kind, a waiting one (a tray still riding), one of another ticket
--                                           -- (opts.ticket) and one opts.can(job) refuses (a table with no place)
--   JobRules.offers(s, W)                   -- the prompts to show: s = { verbs (the chip's, a set), job (the one held,
--                                           -- or nil), cook (its progress), open = { Cook, Lift, Carry } (an open job
--                                           -- of that kind the player may take), glow (a called tray at the pickup),
--                                           -- at = { rail, lift, pickup, bar, desk, table, station = fn(key) } }; each
--                                           -- { id, verb, step?, at, hold? , glow? }, where a place is nil none is
--                                           -- offered. Holding a job: its next step (a cook step at its station,
--                                           -- DELIVER at the table, MIX at the bar); else COOK at the rail, RUN at the
--                                           -- lift, TAKE TRAY at the pickup while one is open, MIX at the bar and
--                                           -- GREET at the desk always (free mixing; a greeting finds its own arrival)
--   JobRules.card(job, ticket, cook, menu, W, F, number, extra) -- the job card: { verb, dish, steps?, step?, table?,
--                                           -- key?, look?, called? } (extra: { look, called }), nil with no job
--   JobRules.passCard(ready, menu, F, seed, numberOf, picked, called) -- the PASS card from the Ready tickets in the
--                                           -- rail's order: plates { { id, dish } } shuffled (JobRules.plates), tickets
--                                           -- { { id, dish, table?, key? } } in order, picked, called (a list of ids)
-- ModuleScript at ReplicatedStorage.DalbitWork.JobRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitWork/JobRules.luau in the project folder.
local JobRules = {}

local function sortedKeys(t): { string }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

-- a kitchen class's cook seconds, nil for a fast class (no cook step)
local function cookTime(F, class: string): number?
	local c = F.Kitchen.Classes[class]
	return c and c.cook
end

function JobRules.cookMethod(ticket, menu: { [string]: string }, W, F): (string?, string?)
	-- the slowest cooked class on the ticket
	local slowest, best = nil, -1
	for _, class in sortedKeys(ticket.items or {}) do
		local t = cookTime(F, class)
		if t and t > best then
			slowest, best = class, t
		end
	end
	if not slowest then
		return nil, nil
	end
	local basket = type(ticket.payload) == "table" and ticket.payload.basket or nil
	if type(basket) == "table" then
		for _, key in sortedKeys(basket) do
			local class = menu[key]
			if class and F.Table.KitchenClass[class] == slowest then
				local method = W.Cook.Items[key] or W.Cook.Classes[slowest]
				return method, key
			end
		end
	end
	return W.Cook.Classes[slowest], nil
end

function JobRules.steps(method: string, W): ({ string }, string)
	local m = assert(W.Cook.Methods[method], "JobRules.steps: no method " .. tostring(method))
	return m.steps, m.station
end

function JobRules.newCook(method: string)
	return { method = method, i = 1 }
end

function JobRules.step(progress, step: string, W): (boolean, boolean)
	local steps = JobRules.steps(progress.method, W)
	if steps[progress.i] ~= step then
		return false, false
	end
	progress.i += 1
	return true, progress.i > #steps
end

function JobRules.holdOf(step: string, W): number?
	return W.Cook.Holds[step]
end

function JobRules.dish(ticket, menu: { [string]: string }, F): string?
	local basket = type(ticket.payload) == "table" and ticket.payload.basket or nil
	if type(basket) == "table" then
		for _, key in sortedKeys(basket) do
			if menu[key] then
				return key
			end
		end
	end
	return sortedKeys(ticket.items or {})[1]
end

-- a small deterministic shuffle (a linear congruential step per swap, the C library's rand constants: any full-period
-- pair would do), so a client and a test agree for a seed
function JobRules.plates(tickets, seed: number): { number }
	local ids = {}
	for _, t in tickets do
		table.insert(ids, t.id)
	end
	local s = seed
	for i = #ids, 2, -1 do
		s = (s * 1103515245 + 12345) % 2147483648
		local j = s % i + 1
		ids[i], ids[j] = ids[j], ids[i]
	end
	return ids
end

function JobRules.match(plateId: number, ticketId: number): boolean
	return plateId == ticketId
end

local function sameSet(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	local count = {}
	for _, x in a do
		count[x] = (count[x] or 0) + 1
	end
	for _, x in b do
		if not count[x] or count[x] == 0 then
			return false
		end
		count[x] -= 1
	end
	return true
end

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i, x in a do
		if b[i] ~= x then
			return false
		end
	end
	return true
end

function JobRules.mix(item: string, taps: { string }, method: string, W): string
	local L = W.Bar.Looks
	local r = W.Bar.Recipes[item]
	if not r then
		return L.Right
	end
	local right = if r.ordered then sameList(r.taps, taps) else sameSet(r.taps, taps)
	if not right then
		return L.Off
	end
	return if method == r.method then L.Right else L.Cloudy
end

function JobRules.drinkOf(ticket, W): string?
	local basket = type(ticket.payload) == "table" and ticket.payload.basket or nil
	if type(basket) ~= "table" then
		return nil
	end
	for _, key in sortedKeys(basket) do
		if W.Bar.Recipes[key] then
			return key
		end
	end
	return nil
end

function JobRules.named(taps: { string }, method: string, W): (string?, string?)
	for _, key in sortedKeys(W.Bar.Recipes) do
		local look = JobRules.mix(key, taps, method, W)
		if look ~= W.Bar.Looks.Off then
			return key, look
		end
	end
	return nil, nil
end

-- ---------------------------------------------------------------- the station prompts

function JobRules.places(Plan, post, gap: number)
	local lower, main = Plan.SVC_DOOR_LOWER, Plan.SVC_DOOR_MAIN
	local core = Plan.CORE
	return {
		Pass = post(Plan.KITCHEN_PASS, "N", gap).at,
		ServiceLift = post({ lower[1], core[4], lower[2], core[4] }, "N", gap).at,
		LiftLoad = post({ core[1], main[1], core[1], main[2] }, "W", gap).at,
	}
end

function JobRules.counter(Plan, spec, post, gap: number): { number }?
	if spec.rect then
		local r = Plan[spec.rect]
		return r and post(r, spec.side, gap).toward
	end
	local p = Plan[spec.at]
	return p and { p[1], p[2] }
end

function JobRules.skip(kind: string, opts: { ticket: number?, can: ((any) -> boolean)? }?)
	return function(job): boolean
		if job.kind ~= kind or job.waiting then
			return true
		end
		if opts and opts.ticket ~= nil and job.ticket ~= opts.ticket then
			return true
		end
		return opts ~= nil and opts.can ~= nil and not opts.can(job)
	end
end

function JobRules.offers(s, W)
	local out = {}
	local at = s.at or {}
	local function offer(id: string, verb: string, where, extra)
		if where == nil then
			return
		end
		local o = { id = id, verb = verb, at = where }
		for k, v in extra or {} do
			o[k] = v
		end
		table.insert(out, o)
	end
	local job = s.job
	if job then
		if job.kind == "Cook" and s.cook then
			local steps, station = JobRules.steps(s.cook.method, W)
			local step = steps[s.cook.i]
			if step then
				offer("Step:" .. tostring(job.ticket) .. ":" .. s.cook.i, "Step",
					at.station and at.station(station), { step = step, hold = JobRules.holdOf(step, W) })
			end
		elseif job.kind == "Carry" then
			offer("Deliver:" .. tostring(job.ticket), "Deliver", at.table)
		elseif job.kind == "Plate" and s.verbs.Mix then
			offer("Mix", "Mix", at.bar)
		end
		return out
	end
	local open = s.open or {}
	if s.verbs.Cook and open.Cook then
		offer("Cook", "Cook", at.rail)
	end
	if s.verbs.Run and open.Lift then
		offer("Run", "Run", at.lift)
	end
	if s.verbs.Carry and open.Carry then
		offer("Carry", "Carry", at.pickup, { glow = s.glow or nil })
	end
	if s.verbs.Mix then
		offer("Mix", "Mix", at.bar)
	end
	if s.verbs.Greet then
		offer("Greet", "Greet", at.desk)
	end
	return out
end

local CARD_VERB = { Cook = "Cook", Carry = "Carry", Plate = "Mix" }

function JobRules.card(job, ticket, cook, menu: { [string]: string }, W, F, number: number?, extra)
	if not job then
		return nil
	end
	local card = { verb = CARD_VERB[job.kind] or job.kind, table = number }
	if ticket then
		card.dish = (job.kind == "Plate" and JobRules.drinkOf(ticket, W)) or JobRules.dish(ticket, menu, F)
		card.key = if type(ticket.key) == "string" then ticket.key else nil
	end
	if job.kind == "Cook" and cook then
		card.steps = JobRules.steps(cook.method, W)
		card.step = cook.i
	end
	if extra then
		card.look, card.called = extra.look, extra.called
	end
	return card
end

function JobRules.passCard(ready, menu: { [string]: string }, F, seed: number, numberOf: (any) -> number?,
	picked: number?, called: { number }?)
	local byId = {}
	for _, t in ready do
		byId[t.id] = t
	end
	local plates, tickets = {}, {}
	for _, id in JobRules.plates(ready, seed) do
		table.insert(plates, { id = id, dish = JobRules.dish(byId[id], menu, F) })
	end
	for _, t in ready do
		table.insert(tickets, { id = t.id, dish = JobRules.dish(t, menu, F), table = numberOf(t.key),
			key = if type(t.key) == "string" then t.key else nil })
	end
	return { plates = plates, tickets = tickets, picked = picked, called = called or {} }
end

return JobRules
