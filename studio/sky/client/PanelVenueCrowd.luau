--!strict
-- The STAFF panel's CROWD row of a show venue (brief 42 answers 34, 37 and 49; README section 15): one per
-- Kit.ShowCrowd.Venues entry, standing right after that venue's MUSIC section (PanelLayout.musicSlots; PanelMusic
-- builds it there). Its heading is CROWD and the venue's label, with the state in force on the right (the setting, or
-- AUTO with the level it resolves to, AUTO (NIGHT): VenueCrowdRow.state); then one tab track in one row
-- (HudTracks.tabs) of Kit.ShowCrowd.order (AUTO OFF LOW NIGHT FULL), the venue's Setting_<id> selected. A tab asks the
-- sky server on SkySync's Request for ("VenueCrowd", "<id> <setting>"). A venue with its own event (the stadium) has an
-- EVENT card-footer action across the row under the track, lit while its Event_<id> is true, asking for
-- ("VenueEvent", "<id> On"), or "<id> Off" while it is on (VenueCrowdRow.event; the Panel's EventOn and EventOff).
-- Every state follows the venues' crowd Configuration (ReplicatedStorage.<Kit.ShowCrowd folder>.<name>), never the tap.
-- A pressed tab's outline pends until Setting_<id> changes, the EVENT action's until Event_<id> does (ui.pending, one per
-- venue).
--   PanelVenueCrowd.new(ui, parent, venue, C, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; venue: the Kit.ShowCrowd.Venues entry; C: Kit.ShowCrowd; changed:
--     the panel's refresh, called when the Configuration arrives, when one of the venue's attributes changes and after
--     a tap (its connections and its wait for the Configuration in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVenueCrowd. Mirror of studio/sky/client/PanelVenueCrowd.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local VenueCrowdRules = require("./VenueCrowdRules")
local VenueCrowdRow = require("./VenueCrowdRow")
local PendingRules = require("./PendingRules")

local PanelVenueCrowd = {}

local WORD_SEPARATOR = " " -- between the heading's words

-- the venue's EVENT action under the track (a venue with its own event); `word` is what a press asks for, `read` the
-- state it waits on
local function eventOf(
	ui: PanelUi.Ui,
	box: Frame,
	id: string,
	word: () -> string,
	read: () -> string,
	changed: () -> ()
): PanelUi.Chip
	local chip: PanelUi.Chip
	chip = ui.hudChips.chip(box, {
		text = PanelUi.WORDS.Event,
		kind = ui.names.ChipKind.Footer,
		onActivated = function()
			ui.pending.chip(box, chip, read)
			ui.ask(N.Request.VenueEvent, VenueCrowdRules.value(id, word()))
			changed()
		end,
	})
	ui.place(chip.root)
	return chip
end

function PanelVenueCrowd.new(
	ui: PanelUi.Ui,
	parent: Instance,
	venue: VenueCrowdRules.Venue,
	C: VenueCrowdRules.Rules,
	changed: () -> ()
): PanelUi.Section
	local v, tracks, id = ui.values, ui.hudTracks, venue.id
	local SETTING, LEVEL = VenueCrowdRules.settingAttribute(C, id), VenueCrowdRules.levelAttribute(C, id)
	local EVENT = VenueCrowdRules.eventAttribute(C, id)
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Crowd .. WORD_SEPARATOR .. venue.label)
	local cfg: Instance? = nil -- the venues' crowd Configuration, once it is here
	local function readOf(attr: string): () -> string
		return function(): string
			return PendingRules.token(if cfg ~= nil then cfg:GetAttribute(attr) else nil)
		end
	end
	local readSetting = readOf(SETTING)
	local tabs: PanelUi.Tabs
	tabs = tracks.tabs(box, {
		labels = C.order,
		columns = #C.order,
		onSelect = function(index: number)
			ui.pending.tab(box, tabs, index, readSetting)
			ui.ask(N.Request.VenueCrowd, VenueCrowdRules.value(id, C.order[index]))
			changed()
		end,
	})
	ui.place(tabs.root)
	local eventWord = v.EventOn -- what the EVENT action asks for now
	local event: PanelUi.Chip? = if venue.ownEvent
		then eventOf(ui, box, id, function(): string
			return eventWord
		end, readOf(EVENT), changed)
		else nil

	ui.spawn(function()
		local found = ReplicatedStorage:WaitForChild(C.folder):WaitForChild(C.name)
		cfg = found
		ui.scope:add(found.AttributeChanged:Connect(function(name: string)
			if name == SETTING or name == LEVEL or name == EVENT then
				changed()
			end
		end))
		changed()
	end)

	-- the selected tab, the heading's state and the EVENT action, from the Configuration
	local function refresh()
		local c = cfg
		local setting = if c ~= nil then c:GetAttribute(SETTING) else nil
		local level = if c ~= nil then c:GetAttribute(LEVEL) else nil
		local row = VenueCrowdRow.state(C.order, setting, level, C.Setting.Auto, C.autoFormat)
		local index = PanelLayout.index(C.order, row.lit)
		if index ~= nil then
			tracks.select(tabs, index)
		end
		ui.state(now, row.text, false)
		if event ~= nil then
			local view = VenueCrowdRow.event(c ~= nil and c:GetAttribute(EVENT) == true, v.EventOn, v.EventOff)
			eventWord = view.word
			ui.hudChips.state(event, if view.lit then ui.names.State.Lit else ui.names.State.Rest, ui.fade)
		end
	end
	return { refresh = refresh }
end

return table.freeze(PanelVenueCrowd)
