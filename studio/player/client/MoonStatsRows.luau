--!strict
-- The MOON panel's heading and fact rows (brief 36 panel 08; README section 30), drawn by its ALBUM, STATS and EVENTS
-- tabs with MoonLook's rows and labels: a heading's words Primary with its state Secondary on the right (EVENT ON,
-- SCHEDULE EVERY 3 NIGHTS, a set's %d OF %d), a fact's label Secondary with its value Primary on the right.
--   MoonStatsRows.heading(look, parent, words, value?) -> (Frame, TextLabel?)
--       a heading row LabelHeight tall; the value's label when it has one
--   MoonStatsRows.fact(look, parent, h, label, value) -> (Frame, TextLabel, TextLabel)
--       a fact row h tall (Kit.Display.ValueRowHeight); its label's and its value's labels, for updating in place
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsRows. Mirror of studio/player/client/MoonStatsRows.luau in
-- the project folder.
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")

type Look = MoonLook.Look

local MoonStatsRows = {}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local ROLE = HudText.Role

function MoonStatsRows.heading(look: Look, parent: Instance, words: string, value: string?): (Frame, TextLabel?)
	local f = look.row(parent, look.labelH)
	look.label(f, LEFT, ROLE.Primary, words)
	if value == nil then
		return f, nil
	end
	return f, look.label(f, RIGHT, ROLE.Secondary, value)
end

function MoonStatsRows.fact(
	look: Look,
	parent: Instance,
	h: number,
	label: string,
	value: string
): (Frame, TextLabel, TextLabel)
	local f = look.row(parent, h)
	return f, look.label(f, LEFT, ROLE.Secondary, label), look.label(f, RIGHT, ROLE.Primary, value)
end

return table.freeze(MoonStatsRows)
