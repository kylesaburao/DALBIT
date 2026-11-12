--!strict
-- The Studio-only screen override's maths (HudViewport is its runtime, whose header is the contract): pure, no Roblox
-- API, every value passed in. Offline tests: studio/player/tests/hud_viewport.luau.
--   HudViewportRules.override(x, y, z) -> Screen?   the override a Kit.Display.ViewportOverrideAttribute Vector3's
--                                                  components give: x by y px, touch when z > 0; nil unless both
--                                                  sizes are positive
--   HudViewportRules.screen(real, override, isStudio) -> Screen   the screen the HUD lays out for: the override in
--                                                  Studio when there is one, else the real screen
--   HudViewportRules.area(guiW, guiH, real, screen) -> (w, h)   a GUI's area on `screen`: its real area less the real
--                                                  screen plus `screen`, so the GUI keeps its own insets (the topbar's,
--                                                  the safe area's)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudViewportRules. Mirror of studio/player/client/HudViewportRules.luau
-- in the project folder.
local HudViewportRules = {}

-- a screen in px and whether it is touch first
export type Screen = { width: number, height: number, touch: boolean }

function HudViewportRules.override(x: number, y: number, z: number): Screen?
	if x > 0 and y > 0 then
		return { width = x, height = y, touch = z > 0 }
	end
	return nil
end

function HudViewportRules.screen(real: Screen, override: Screen?, isStudio: boolean): Screen
	if isStudio and override ~= nil then
		return override
	end
	return real
end

function HudViewportRules.area(guiW: number, guiH: number, real: Screen, screen: Screen): (number, number)
	return math.max(0, guiW - real.width + screen.width), math.max(0, guiH - real.height + screen.height)
end

return table.freeze(HudViewportRules)
