--!strict
-- MixDanger: the DANGER ring colour of the hall DJ's buttons (LEAVE DECKS, REMOVE DJ, REMOVE AND BAR), one place for the panel and
-- the line HUD. It is Kit.Display's button danger ring (ButtonDangerRing); while the kit has none, nil with one warning and the
-- caller keeps its own ring. HudChips with role Danger (g1's origin/g1-roles) replaces this fallback once it is on main.
--   MixDanger.ring() -> Color3?
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixDanger. Mirror of studio/player/client/MixDanger.luau.
local HudLook = require("./HudLook")

local MODULE = "MixDanger"
local DANGER_RING = "ButtonDangerRing" -- Kit.Display's danger ring colour (brief 61 item 128)

local MixDanger = {}

local warned = false

function MixDanger.ring(): Color3?
	local ok, colour = pcall(HudLook.color, DANGER_RING)
	if ok then
		return colour
	end
	if not warned then
		warned = true
		warn(`{MODULE}: Kit.Display has no {DANGER_RING}, so danger buttons keep their usual ring`)
	end
	return nil
end

return table.freeze(MixDanger)
