-- The STAFF panel's CROWD row (README section 15): one choice of the crowd levels (LOW, NORMAL, BUSY) and EVENT, as
-- pure Luau on plain values, so SkyPanel draws from it and the offline test (studio/sky/tests/staff.luau) drives it
-- with the server's own rules (StaffRules.crowd and StaffRules.event).
--   CrowdRow.state(levels, event, level, eventOn, locked) -> { lit, roles, open, reason }
--     levels: the crowd levels in order; event: the EVENT segment's key; level: the crowd level in force (nil before it
--     is known); eventOn: SkySync's Event; locked: SkySync's lock (an automatic event night, which staff can't end).
--     lit: the one segment lit, EVENT while the event mode is on or locked, else the level. roles: each segment's
--     text role (Primary lit, Secondary at rest; while locked every level Disabled). open: each segment's whether it
--     takes a press (while locked no level does). reason: whether the lock's reason line shows under the heading.
-- ModuleScript at ReplicatedStorage.DalbitSky.CrowdRow. Mirror of studio/sky/client/CrowdRow.luau in the project
-- folder.
local CrowdRow = {}

function CrowdRow.state(levels: { string }, event: string, level: string?, eventOn: boolean, locked: boolean)
	local lit = if eventOn or locked then event else level
	local roles, open = {}, {}
	for _, segment in levels do
		roles[segment] = if locked then "Disabled" elseif segment == lit then "Primary" else "Secondary"
		open[segment] = not locked
	end
	roles[event] = if event == lit then "Primary" else "Secondary"
	open[event] = not locked
	return { lit = lit, roles = roles, open = open, reason = locked }
end

return CrowdRow
