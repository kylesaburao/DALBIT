--!strict
-- The STAFF panel's pending outlines (README section 15), the thin runtime over PendingRules: a section calls the
-- control's method just before it asks the server, with its slot (its own section frame: one per section, one per music
-- zone, one per venue) and a read of the state that control waits on (PendingRules.token). The shared components draw
-- the outline (HudChips.pending, HudTracks.pendingTab and pendingOption), still under REDUCE MOTION as read at the press;
-- it ends when the panel's refresh finds the state changed, on a new press in its slot, or after `seconds`.
--   PanelPending.new(seconds, reduced, chips, tracks, scope) -> Pending
--     seconds: the longest an outline runs (the Panel's PendingSeconds); reduced: whether motion is reduced; chips, tracks:
--     the shared HudChips and HudTracks; scope: the panel's lifetime, whose cleanup ends every outline.
--   pending.chip(slot, chip, read), pending.tab(slot, tabs, index, read), pending.option(slot, list, index, read)
--   pending.sweep()                ends what no longer waits (the panel's refresh calls it first)
-- Types: Pending. PanelUi makes the one Pending; this module requires no part of the panel but the rules.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelPending. Mirror of studio/sky/client/PanelPending.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PendingRules = require("./PendingRules")

type HudChipsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
type HudTracksApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudTracks))
type Chip = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips).chip(Instance.new("Frame"), {}))
type Tabs = typeof(require(ReplicatedStorage.DalbitPlayer.HudTracks).tabs(Instance.new("Frame"), { labels = {} }))
type List = typeof(require(ReplicatedStorage.DalbitPlayer.HudTracks).list(Instance.new("Frame"), { items = {} }))
type Scope = typeof(require(ReplicatedStorage.DalbitShared.Scope).new())

export type Pending = {
	chip: (slot: PendingRules.Slot, chip: Chip, read: () -> string) -> (),
	tab: (slot: PendingRules.Slot, tabs: Tabs, index: number, read: () -> string) -> (),
	option: (slot: PendingRules.Slot, list: List, index: number, read: () -> string) -> (),
	sweep: () -> (),
}

local PanelPending = {}

function PanelPending.new(
	seconds: number,
	reduced: () -> boolean,
	chips: HudChipsApi,
	tracks: HudTracksApi,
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
		tab = function(slot: PendingRules.Slot, tabs: Tabs, index: number, read: () -> string)
			start(slot, read, function()
				return tracks.pendingTab(tabs, index, reduced())
			end)
		end,
		option = function(slot: PendingRules.Slot, list: List, index: number, read: () -> string)
			start(slot, read, function()
				return tracks.pendingOption(list, index, reduced())
			end)
		end,
		sweep = function()
			PendingRules.sweep(book)
		end,
	}
end

return table.freeze(PanelPending)
