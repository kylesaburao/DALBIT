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
--   TableWatch.retry(rec, now)       a post that went nowhere: the wait starts again from now (tried again after `after`)
-- ModuleScript at ServerScriptService.DalbitFood.TableWatch. Mirror of
-- studio/services/ServerScriptService/DalbitFood/TableWatch.luau in the project folder.
local TableWatch = {}

export type Screens = { Menu: string, OnItsWay: string, ThankYou: string }
export type Clear = { since: number?, posted: boolean }

function TableWatch.screenFor(coming: boolean, checked: boolean, SCREEN: Screens): string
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

function TableWatch.retry(rec: Clear, now: number)
	rec.since, rec.posted = now, false
end

return table.freeze(TableWatch)
