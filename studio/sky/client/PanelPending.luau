--!strict
-- The STAFF panel's pending outlines (README section 15), the thin runtime over PendingRules: a category calls the
-- control's method just before it asks the server, with its slot (a frame of its own: one per category, one per music
-- zone, one per venue) and a read of the state that control waits on (PendingRules.token). The shared components draw
-- the outline (HudChips.pending on a chip's ring, HudPulse.outline in Led round a list row), still under REDUCE MOTION as
-- read at the press; it ends when the panel's refresh finds the state changed, on a new press in its slot, or after
-- `seconds`.
--   PanelPending.new(seconds, reduced, chips, pulse, led, scope) -> Pending
--     seconds: the longest an outline runs (the Panel's PendingSeconds); reduced: whether motion is reduced; chips,
--     pulse: the shared HudChips and HudPulse; led: Kit.Display's Led (a row's outline); scope: the panel's lifetime,
--     whose cleanup ends every outline.
--   pending.chip(slot, chip, read), pending.row(slot, button, read)
--   pending.sweep()                ends what no longer waits (the panel's refresh calls it first)
-- Types: Pending. PanelUi makes the one Pending; this module requires no part of the panel but the rules.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelPending. Mirror of studio/sky/client/PanelPending.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PendingRules = require("./PendingRules")

type HudChipsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
type HudPulseApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudPulse))
type Chip = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips).chip(Instance.new("Frame"), {}))
type Scope = typeof(require(ReplicatedStorage.DalbitShared.Scope).new())

export type Pending = {
	chip: (slot: PendingRules.Slot, chip: Chip, read: () -> string) -> (),
	row: (slot: PendingRules.Slot, button: GuiButton, read: () -> string) -> (),
	sweep: () -> (),
}

local PanelPending = {}

function PanelPending.new(
	seconds: number,
	reduced: () -> boolean,
	chips: HudChipsApi,
	pulse: HudPulseApi,
	led: Color3,
	scope: Scope
): Pending
	local book = PendingRules.new()
	scope:add(function()
		PendingRules.clear(book)
	end)
	-- the press and its time limit: a timer outliving its entry finds it replaced or cleared and does nothing
	local function start(slot: PendingRules.Slot, read: () -> string, draw: () -> () -> ())
		local entry = PendingRules.press(book, slot, read, draw)
		task.delay(seconds, function()
			PendingRules.finish(book, slot, entry)
		end)
	end
	return {
		chip = function(slot: PendingRules.Slot, chip: Chip, read: () -> string)
			start(slot, read, function()
				return chips.pending(chip, reduced())
			end)
		end,
		row = function(slot: PendingRules.Slot, button: GuiButton, read: () -> string)
			start(slot, read, function()
				local stop = pulse.outline(button, led, reduced())
				return stop
			end)
		end,
		sweep = function()
			PendingRules.sweep(book)
		end,
	}
end

return table.freeze(PanelPending)
