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
--   HotbarItem.icon(item, icons, gear, workTool) -> (name, optional glyph)
--                                    static slot art by gear attribute and work tool key. No display-name matching.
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
local ToolNames = require("./ToolNames")
local Work = require("../DalbitWork/WorkGearNames").Tool
type Glyph = typeof(require("../DalbitPlayer/HudIconShapes").Glyphs.gear)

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
export type Icons = {
	gear: string,
	vessel: string,
	food: string,
	dance: string,
	chopsticks: string,
	bottle: string,
	tray: string,
	work: string,
}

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

-- Paths use HudIconShapes' optical grid. The paired batons and capped shaker
-- follow service-boards.js. Finger loops distinguish shears from straight utensils.
local function glyph(lines: { { number } }, rings: { { number } }?, rects: { { number } }?): Glyph
	return table.freeze({ lines = lines, rings = rings or {}, rects = rects or {}, dots = {} })
end
local BATONS = glyph({ { 6, 16, 9, 4 }, { 14, 16, 18, 5 }, { 5, 20, 5.4, 18.5 }, { 13, 20, 13.4, 18.5 } })
local SCISSORS = glyph({ { 8.5, 15.5, 19, 3 }, { 15.5, 15.5, 5, 3 } }, { { 6.5, 18, 3 }, { 17.5, 18, 3 } })
local WORK_ART: { [string]: Glyph } = table.freeze({
	[Work.Knife] = glyph({
		{ 5, 20, 10, 15 },
		{ 8, 13, 18, 3 },
		{ 18, 3, 18, 8 },
		{ 18, 8, 12, 17 },
		{ 12, 17, 8, 13 },
	}),
	[Work.Spatula] = glyph({ { 12, 21, 12, 13 }, { 10, 6, 10, 9 }, { 14, 6, 14, 9 } }, nil, { { 6, 3, 12, 10, 2, 0 } }),
	[Work.Ladle] = glyph({
		{ 3, 14, 15, 14 },
		{ 3, 14, 5, 19 },
		{ 5, 19, 9, 21 },
		{ 9, 21, 13, 19 },
		{ 13, 19, 15, 14 },
		{ 15, 14, 20, 3 },
	}),
	[Work.Tongs] = glyph({
		{ 4, 17, 10, 4 },
		{ 10, 4, 13, 4 },
		{ 13, 4, 20, 17 },
		{ 4, 17, 6, 20 },
		{ 20, 17, 18, 20 },
	}),
	[Work.Cloth] = glyph(
		{ { 4, 15, 17, 15 }, { 7, 5, 7, 18 } },
		nil,
		{ { 4, 5, 13, 14, 2, 0 }, { 9, 5, 11, 11, 2, 0 } }
	),
	[Work.Jigger] = glyph({ { 4, 4, 20, 4 }, { 4, 4, 17, 20 }, { 20, 4, 7, 20 }, { 7, 20, 17, 20 } }),
	[Work.Shaker] = glyph({
		{ 9, 6, 5, 10 },
		{ 15, 6, 19, 10 },
		{ 5, 10, 19, 10 },
		{ 5, 10, 8, 21 },
		{ 19, 10, 16, 21 },
		{ 8, 21, 16, 21 },
	}, nil, { { 9, 3, 6, 3, 1, 0 } }),
	[Work.BarSpoon] = glyph({ { 9, 20, 14, 9 }, { 8, 19, 10, 21 } }, { { 15, 6, 3 } }),
	[Work.Menus] = glyph({
		{ 12, 6, 12, 19 },
		{ 3, 4, 12, 6 },
		{ 12, 6, 21, 4 },
		{ 3, 4, 3, 17 },
		{ 21, 4, 21, 17 },
		{ 3, 17, 12, 19 },
		{ 12, 19, 21, 17 },
	}),
	[Work.GuestList] = glyph(
		{ { 8, 10, 16, 10 }, { 8, 15, 14, 15 } },
		nil,
		{ { 5, 4, 14, 17, 2, 0 }, { 9, 2, 6, 4, 1, 0 } }
	),
	[Work.Scanner] = glyph({
		{ 4, 8, 4, 4 },
		{ 4, 4, 8, 4 },
		{ 16, 4, 20, 4 },
		{ 20, 4, 20, 8 },
		{ 4, 16, 4, 20 },
		{ 4, 20, 8, 20 },
		{ 16, 20, 20, 20 },
		{ 20, 20, 20, 16 },
		{ 3, 12, 21, 12 },
	}),
	[Work.Torch] = glyph({
		{ 9, 21, 9, 11 },
		{ 15, 21, 15, 11 },
		{ 9, 21, 15, 21 },
		{ 9, 11, 6, 6 },
		{ 15, 11, 18, 6 },
		{ 6, 6, 18, 6 },
		{ 12, 3, 12, 2 },
		{ 5, 3, 4, 2 },
		{ 19, 3, 20, 2 },
	}),
	[Work.Hanger] = glyph({
		{ 9, 6, 10, 4 },
		{ 10, 4, 14, 4 },
		{ 14, 4, 15, 7 },
		{ 15, 7, 12, 10 },
		{ 12, 10, 3, 17 },
		{ 12, 10, 21, 17 },
		{ 3, 17, 21, 17 },
	}),
})

function HotbarItem.icon(item: HotbarRing.Item, icons: Icons, gear: unknown?, workTool: unknown?): (string, Glyph?)
	if not item.gear then
		return if item.vessel then icons.vessel else icons.food, nil
	elseif item.dance then
		return icons.dance, BATONS
	elseif item.work then
		if workTool == Work.Chopsticks then
			return icons.chopsticks, nil
		end
		if workTool == Work.Bottle then
			return icons.bottle, nil
		end
		if workTool == Work.Tray then
			return icons.tray, nil
		end
		if type(workTool) == "string" and WORK_ART[workTool] ~= nil then
			return workTool, WORK_ART[workTool]
		end
		return icons.work, nil
	elseif gear == ToolNames.GEAR.Chopsticks then
		return icons.chopsticks, nil
	elseif gear == ToolNames.GEAR.Scissors then
		return ToolNames.GEAR.Scissors, SCISSORS
	end
	return icons.gear, nil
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
