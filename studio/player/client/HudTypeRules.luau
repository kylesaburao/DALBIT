--!strict
-- The house text tiers' strength rule (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 1.2 and 2
-- "Text"). Pure Luau, no Roblox API: HudType reads a tier's full look from Kit.Display (HudLook.tier) and applies a
-- strength here, MoonType applies its own tiers' strengths here, and the offline test
-- (studio/player/tests/hud_type.luau) drives it on Kit.Display's tiers.
--   HudTypeRules.look(full, strength?) -> HudTypes.TierLook   a tier at a strength (HudNames.Strength): Full (default)
--       the tier's own look, Rest its size in the Secondary role, Dim its size in the Disabled role. An unknown
--       strength is the caller's error and raises
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTypeRules. Mirror of studio/player/client/HudTypeRules.luau in the
-- project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local Strength, TextRole = HudNames.Strength, HudNames.TextRole

local HudTypeRules = {}

function HudTypeRules.look(full: HudTypes.TierLook, strength: HudNames.Strength?): HudTypes.TierLook
	local s: HudNames.Strength = if strength ~= nil then strength else Strength.Full
	if s == Strength.Full then
		return full
	elseif s == Strength.Rest then
		return { size = full.size, role = TextRole.Secondary }
	elseif s == Strength.Dim then
		return { size = full.size, role = TextRole.Disabled }
	end
	error("HudTypeRules.look: no strength " .. tostring(strength), 2)
end

return table.freeze(HudTypeRules)
