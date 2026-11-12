--!strict
-- A content tab's text widths for its life (brief 61 items 176 and 185): the widths its pure model (MoonTabFit,
-- MoonGoalsGrid, MoonContentRules) places from. Each text is measured once by HudText.width (TextService in the HUD face
-- at its size, which yields); until then it reads the house estimate (HudLayout.estimateWidth at
-- Kit.Display.TextAdvanceEstimate) and is noted, and measure() measures the noted ones off the caller's thread, then
-- calls back so the tab is drawn and laid out again with them.
--   MoonTextWidths.new() -> Widths
--   widths.width(text, size) -> number   the text's width at a HudText size name (HudNames.TextSizeName)
--   widths.measure(done)                 measures the texts read on estimates since the last call, then done(); nothing
--                                        while a measure runs or when none waits
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonTextWidths. Mirror of studio/player/client/MoonTextWidths.luau in
-- the project folder.
local HudLayout = require("./HudLayout")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local Kit = require("../DalbitShared/Kit")

export type Widths = {
	width: (text: string, size: HudNames.TextSizeName) -> number,
	measure: (done: () -> ()) -> (),
}

local D = Kit.Display
-- a measured width's key: the size and the words
local KEY = "%s|%s"
-- a HudText size name's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"

local MoonTextWidths = {}

function MoonTextWidths.new(): Widths
	local measured: { [string]: number } = {}
	local missing: { [string]: { text: string, size: HudNames.TextSizeName } } = {}
	local running = false

	local function width(text: string, size: HudNames.TextSizeName): number
		local key = string.format(KEY, size, text)
		local w = measured[key]
		if w ~= nil then
			return w
		end
		missing[key] = { text = text, size = size }
		return HudLayout.estimateWidth(HudText.upper(text), D[size .. SIZE_SUFFIX], D.TextAdvanceEstimate)
	end

	local function measure(done: () -> ())
		if running or next(missing) == nil then
			return
		end
		running = true
		local todo = table.clone(missing)
		table.clear(missing)
		task.spawn(function()
			for key, part in todo do
				measured[key] = HudText.width(part.text, part.size)
			end
			running = false
			done()
		end)
	end

	return { width = width, measure = measure }
end

return table.freeze(MoonTextWidths)
