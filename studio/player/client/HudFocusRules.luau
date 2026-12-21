--!strict
-- Focus history keyed by the actual surface, not by the panel's display name.
-- Only closing the top entry grants permission to restore its invoker.
local MoonParts = require("./MoonParts")
local HudFocusRules = {}

function HudFocusRules.blocked(menu: boolean, typing: boolean, chat: boolean): boolean
	return menu or typing or chat
end

-- One axis of the selected control relative to its scrolling window.
function HudFocusRules.offset(position: number, size: number, scroll: number, window: number, canvas: number): number
	return MoonParts.follow(position + scroll, size, scroll, window, canvas, 0)
end

-- Roblox groups keyboard and mouse under a single PreferredInput. The
-- concrete last device distinguishes keyboard selection from pointer clicks.
function HudFocusRules.selectOnEntry(keyboard: boolean, gamepad: boolean): boolean
	return keyboard or gamepad
end

function HudFocusRules.leave<T>(stack: { T }, panel: T): boolean
	local index = table.find(stack, panel)
	if index == nil then
		return false
	end
	local restore = index == #stack
	table.remove(stack, index)
	return restore
end

function HudFocusRules.enter<T>(stack: { T }, panel: T)
	HudFocusRules.leave(stack, panel)
	table.insert(stack, panel)
end

return table.freeze(HudFocusRules)
