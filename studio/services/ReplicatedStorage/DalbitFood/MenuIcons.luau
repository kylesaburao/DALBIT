--!strict
-- Which drawn icon (b3's HudIcons, the spec's line icons) stands for each menu glyph (MenuData.glyphs, brief 36 panels
-- 09 and 11): the spec draws meat for GRILL, the cloche for SETS, the bowl for PLATES and the stews, the glass for
-- drinks, the bottle for SOJU, the bingsu for DESSERTS and the crescent for the signatures; the champagne tower's coupe is
-- a glass and the lightstick the glow. Pure Luau: the icon names are passed in (HudIcons.Name), so the offline test
-- (studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau) checks every glyph against the real names.
--
--   MenuIcons.of(glyph, names) -> string?   the icon name in `names` (HudIcons.Name) for a MenuData glyph; nil for a glyph
--                                    with none
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuIcons. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuIcons.luau in the project folder.
local MenuIcons = {}

-- a MenuData glyph -> its icon's key in HudIcons.Name
local ICON_OF: { [string]: string } = table.freeze({
	grate = "meat",
	board = "cloche",
	plate = "bowl",
	glass = "glass",
	scoop = "bingsu",
	crescent = "moon",
	bottle = "bottle",
	coupe = "glass",
	lightstick = "glow",
	pot = "bowl",
})

function MenuIcons.of(glyph: string, names: { [string]: string }): string?
	local key = ICON_OF[glyph]
	return if key ~= nil then names[key] else nil
end

return table.freeze(MenuIcons)
