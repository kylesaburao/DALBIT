--!strict
-- The tables' per-pass rules that FoodTablets applies (brief 22 item 44; docs/detail-notes/6b/interfaces.md "6b3" C6 and
-- C8): what a tablet's screen shows, and when an Open table with food and nobody near is sent a server to clear it.
-- Pure Luau with no Roblox API and no requires: values are passed in, so the offline test (tests/tablewatch.luau)
-- drives every transition.
--
--   TableWatch.screenFor(coming, checked, SCREEN) -> screen
--       SCREEN: TabletScreen.SCREEN. ThankYou once a meal there asked for the check (checked wins), else OnItsWay while
--       an order to the table is in progress (ordered, not yet delivered), else Menu (nothing coming, or delivered)
--   TableWatch.newClear() -> Clear   an Open table's clearing record: since (when it last had food and nobody near
--       began, or nil) and posted (the ClearOpenTable job is out)
--   TableWatch.clearStep(rec, hasFood, anyoneNear, now, after) -> boolean
--       one pass: true exactly once when the table has held food with nobody near for `after` seconds
--       (Kit.Food.Open.ClearAfter), the moment to post the job; food gone or someone near starts the wait again
--   TableWatch.clearKeys(openPlaces, setDownKeys) -> { string }   the keys the staff's clearing walks: the Open places'
--       keys, then every set-down key (always Open) not already listed
--   TableWatch.retry(rec, now)       a post that went nowhere: the wait starts again from now (tried again after `after`)
--   TableWatch.orderLines(baskets, items) -> { { count, name } }   the coming orders' items at a table, for the tablet's
--       order line (MenuLayout.orderLine): every basket ({ [itemKey] = count }) summed, in the menu's order (`items`,
--       MenuData.items: key and name); an item the menu doesn't list is left out
-- ModuleScript at ServerScriptService.DalbitFood.TableWatch. Mirror of
-- studio/services/ServerScriptService/DalbitFood/TableWatch.luau in the project folder.
local TableWatch = {}

export type Screens<S = string> = { Menu: S, OnItsWay: S, ThankYou: S }
export type Clear = { since: number?, posted: boolean }
export type Line = { count: number, name: string }

function TableWatch.screenFor<S>(coming: boolean, checked: boolean, SCREEN: Screens<S>): S
	if checked then
		return SCREEN.ThankYou
	elseif coming then
		return SCREEN.OnItsWay
	end
	return SCREEN.Menu
end

function TableWatch.newClear(): Clear
	return { since = nil, posted = false }
end

function TableWatch.clearStep(rec: Clear, hasFood: boolean, anyoneNear: boolean, now: number, after: number): boolean
	if not hasFood or anyoneNear then
		rec.since, rec.posted = nil, false
		return false
	end
	local since = rec.since
	if since == nil then
		rec.since = now
		return false
	end
	if not rec.posted and now - since >= after then
		rec.posted = true
		return true
	end
	return false
end

function TableWatch.clearKeys(openPlaces: { string }, setDownKeys: { string }): { string }
	local keys: { string } = table.clone(openPlaces)
	for _, key in setDownKeys do
		if not table.find(keys, key) then
			table.insert(keys, key)
		end
	end
	return keys
end

function TableWatch.retry(rec: Clear, now: number)
	rec.since, rec.posted = now, false
end

function TableWatch.orderLines(baskets: { { [string]: number } }, items: { { key: string, name: string } }): { Line }
	local sums: { [string]: number } = {}
	for _, basket in baskets do
		for key, n in basket do
			sums[key] = (sums[key] or 0) + n
		end
	end
	local lines: { Line } = {}
	for _, item in items do
		local n = sums[item.key]
		if n ~= nil and n > 0 then
			table.insert(lines, { count = n, name = item.name })
		end
	end
	return lines
end

return table.freeze(TableWatch)
