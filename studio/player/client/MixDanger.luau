--!strict
-- MixDanger: the DANGER ring colour of the hall DJ panel's buttons (LEAVE DECKS, REMOVE DJ, REMOVE AND BAR; the line HUD's
-- buttons take their role's, HudChips with role Danger). It is Kit.Display's button danger ring (ButtonDangerRing); while
-- the kit has none it is nil and the caller keeps its own ring and warns once (it holds the warning state; this module
-- holds none). HudChips with role Danger (g1's origin/g1-roles) replaces this fallback once it is on main.
--   MixDanger.ring() -> Color3?
--   MixDanger.MISSING                  the words a caller's warning gives: "Kit.Display has no ButtonDangerRing"
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixDanger. Mirror of studio/player/client/MixDanger.luau.
local HudLook = require("./HudLook")

local DANGER_RING = "ButtonDangerRing" -- Kit.Display's danger ring colour (brief 61 item 128)

local MixDanger = {}

MixDanger.MISSING = `Kit.Display has no {DANGER_RING}`

function MixDanger.ring(): Color3?
	local ok, colour = pcall(HudLook.color, DANGER_RING)
	if ok then
		return colour
	end
	return nil
end

return table.freeze(MixDanger)
