--!strict
-- A carried Tool as the hotbar sees it (brief 37 answers 16, 35, 39, 44, 90): pure Luau on values passed in, so the
-- offline test (studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_item.luau) drives it. The Hotbar client reads
-- a Tool's attributes through `read` (Tool:GetAttribute) and its ToolTip and Name, and draws the slot from the result.
--
-- A Tool whose Kit.Food.Tools.ToolAttr.Kind is a food or drink kind (ToolNames.KIND) is food or drink: one ring segment
-- per bite or sip it had (ToolAttr.BitesTotal), the bites left (ToolAttr.BitesLeft, none when ToolAttr.Empty is true),
-- and a glass or cup is a vessel (ToolRules.afterLast: it stays as an empty tool). Any other Tool is gear (answer 16):
-- glowsticks (Kit.Food.Tools.GearAttribute equal to GearDance) take the DANCE ring, a role kit's work tool (equal to
-- ToolNames.GEAR.Work, passed in as GearWork) the WORK ring, the rest the plain ring.
--   HotbarItem.of(read, names) -> (HotbarRing.Item, string?)   the slot's item, and why a food or drink tool's numbers
--                                    were missing or wrong (the caller warns; the item still shows, at least one segment)
--   HotbarItem.name(toolTip, name) -> string   the name pill's words: the Tool's ToolTip, else its Name (HudText puts
--                                    them in capitals)
--   HotbarItem.icon(item, icons) -> string     the glyph a slot shows when its Tool has no visible parts to turn in the
--                                    viewport: icons.gear for gear, icons.vessel for a glass or cup, icons.food otherwise
--   HotbarItem.menuPicture(portion, key, menu) -> T?   the model a slot shows in place of its Tool's copy (answer 146):
--                                    a portion tool (its copy rides a utensil) shows its item's MENU model, menu(key),
--                                    when the item has one; nil (the Tool's own copy, shrinking as it is eaten, answer
--                                    53) for a whole item, and for a portion whose key has no menu model (a wrap)
--   HotbarItem.frame(handle, held, box) -> (F, string?)   the frame a slot's picture is seen in, the item's own: the
--                                    Tool's Handle's when it has one, else its held copy's pivot (the copy's build frame,
--                                    carried rigidly wherever the hand left it), else the copy's bounding box with why
--                                    (the caller warns: that box follows the world, not the item). So equipping and
--                                    putting away, which move the item in the world, never turn the picture
-- Types: Names (Kit.Food.Tools' attribute names read here), Icons.
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarItem. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarItem.luau in the project folder.
local HotbarRing = require("./HotbarRing")
local ToolRules = require("./ToolRules")

local HotbarItem = {}

-- Kit.Food.Tools.ToolAttr's Kind, BitesLeft, BitesTotal and Empty, Kit.Food.Tools' GearAttribute and GearDance, and
-- ToolNames.GEAR.Work
export type Names = {
	Kind: string,
	BitesLeft: string,
	BitesTotal: string,
	Empty: string,
	Gear: string,
	GearDance: string,
	GearWork: string,
}

-- the HudIcons glyph names a slot falls back to
export type Icons = { gear: string, vessel: string, food: string }

export type Read = (name: string) -> any

local function gearItem(dance: boolean, work: boolean): HotbarRing.Item
	return { bites = 0, left = 0, vessel = false, gear = true, dance = dance, work = work }
end

function HotbarItem.of(read: Read, names: Names): (HotbarRing.Item, string?)
	local kind = read(names.Kind)
	local gear = read(names.Gear)
	local gearName: string? = if type(gear) == "string" then gear else nil
	if type(kind) ~= "string" or not ToolRules.isTool(kind) or ToolRules.isGear(gearName) then
		return gearItem(gearName == names.GearDance, gearName == names.GearWork), nil
	end
	local problem: string? = nil
	local total = read(names.BitesTotal)
	local bites = 1
	if type(total) == "number" and total >= 1 then
		bites = math.floor(total)
	else
		problem = "no whole " .. names.BitesTotal .. " (found " .. tostring(total) .. "): one segment"
	end
	local left = 0
	if read(names.Empty) ~= true then
		local n = read(names.BitesLeft)
		if type(n) == "number" then
			left = math.clamp(math.floor(n), 0, bites)
		else
			problem = "no " .. names.BitesLeft .. " (found " .. tostring(n) .. "): none left"
		end
	end
	local vessel = ToolRules.afterLast(kind) == ToolRules.AFTER.Empty
	return { bites = bites, left = left, vessel = vessel, gear = false, dance = false, work = false }, problem
end

function HotbarItem.name(toolTip: string, name: string): string
	if toolTip ~= "" then
		return toolTip
	end
	return name
end

function HotbarItem.icon(item: HotbarRing.Item, icons: Icons): string
	if item.gear then
		return icons.gear
	elseif item.vessel then
		return icons.vessel
	end
	return icons.food
end

function HotbarItem.menuPicture<T>(portion: boolean, key: string, menu: (key: string) -> T?): T?
	if not portion then
		return nil
	end
	return menu(key)
end

function HotbarItem.frame<F>(handle: F?, held: F?, box: F): (F, string?)
	if handle ~= nil then
		return handle, nil
	elseif held ~= nil then
		return held, nil
	end
	return box, "no Handle and no held copy: the picture is framed on its bounding box"
end

return table.freeze(HotbarItem)
