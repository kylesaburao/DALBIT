--!strict
-- The STAFF panel's VISIT row (README section 15): each chip's look from the celebrity visits' state, as pure Luau on
-- plain values, so SkyPanel draws from it and the offline test (studio/sky/tests/staff.luau) drives it.
--   VisitRow.keys(list) -> { string }
--     list: one of ReplicatedStorage.DalbitCeleb.State's comma-joined chip keys (Kit.Celeb.State: Visiting, the acts
--     in, or WaitingTable, the visits waiting for a table), nil or "" for none. The chip keys it names, in order.
--   VisitRow.state(keys, visiting, waiting) -> { [key]: Look }
--     keys: the row's chip keys (the Panel's VisitKeys); visiting and waiting: those two attributes' values. Each
--     chip's look: Waiting while its visit waits for a table (RANDOM's chip for a VIP's), else Lit while its act is
--     in, else Rest. A star waiting for a table is in Visiting too; Waiting is the look it shows.
-- ModuleScript at ReplicatedStorage.DalbitSky.VisitRow. Mirror of studio/sky/client/VisitRow.luau in the project
-- folder.
local VisitRow = {}

-- each chip's look
VisitRow.LOOK = table.freeze({ Rest = "Rest", Lit = "Lit", Waiting = "Waiting" })
export type Look = string

local LIST_SEPARATOR = "," -- between the keys of a State attribute (Kit.Celeb.State's comma-joined lists)

function VisitRow.keys(list: string?): { string }
	if list == nil or list == "" then
		return {}
	end
	return string.split(list, LIST_SEPARATOR)
end

function VisitRow.state(keys: { string }, visiting: string?, waiting: string?): { [string]: Look }
	local inNow, waitNow = VisitRow.keys(visiting), VisitRow.keys(waiting)
	local out: { [string]: Look } = {}
	for _, key in keys do
		out[key] = if table.find(waitNow, key) ~= nil
			then VisitRow.LOOK.Waiting
			elseif table.find(inNow, key) ~= nil then VisitRow.LOOK.Lit
			else VisitRow.LOOK.Rest
	end
	return out
end

return table.freeze(VisitRow)
