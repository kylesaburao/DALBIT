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

return JobRules
