--!strict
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
local N = require("./SkyNames")

local CrowdRow = {}

export type State = { lit: string?, roles: { [string]: string }, open: { [string]: boolean }, reason: boolean }

local ROLE = N.Role

function CrowdRow.state(levels: { string }, event: string, level: string?, eventOn: boolean, locked: boolean): State
	local lit = if eventOn or locked then event else level
	local roles: { [string]: string }, open: { [string]: boolean } = {}, {}
	for _, segment in levels do
		roles[segment] = if locked then ROLE.Disabled elseif segment == lit then ROLE.Primary else ROLE.Secondary
		open[segment] = not locked
	end
	roles[event] = if event == lit then ROLE.Primary else ROLE.Secondary
	open[event] = not locked
	return { lit = lit, roles = roles, open = open, reason = locked }
end

return table.freeze(CrowdRow)
