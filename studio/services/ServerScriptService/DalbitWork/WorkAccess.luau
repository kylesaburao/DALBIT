--!strict
-- WorkAccess: whether a player may take a role on a WORK shift, the one seam where role locks will go. Every role is open
-- for now. ModuleScript at ServerScriptService.DalbitWork.WorkAccess.
--
--   WorkAccess.may(player, roleId) -> boolean   roleId is a WorkConfig chip id; true while no role is locked
local WorkAccess = {}

-- Role locks (the bartender, chef and DJ passes) are brief 61 item 35, on hold: nothing locks a role until it lands, so
-- this returns true for every player and every role. The profile's pass ownership is read here then, and nowhere else.
function WorkAccess.may(_player: Player, _roleId: string): boolean
	return true
end

return WorkAccess
