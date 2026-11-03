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

local PanelVenueCrowd = {}

local WORD_SEPARATOR = " " -- between the heading's words

-- the venue's EVENT action under the track (a venue with its own event); `word` is what a press asks for
local function eventOf(ui: PanelUi.Ui, box: Frame, id: string, word: () -> string, changed: () -> ()): PanelUi.Chip
	local chip = ui.hudChips.chip(box, {
		text = PanelUi.WORDS.Event,
		kind = ui.names.ChipKind.Footer,
		onActivated = function()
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
	local tabs = tracks.tabs(box, {
		labels = C.order,
		columns = #C.order,
		onSelect = function(index: number)
			ui.ask(N.Request.VenueCrowd, VenueCrowdRules.value(id, C.order[index]))
			changed()
		end,
	})
	ui.place(tabs.root)
	local eventWord = v.EventOn -- what the EVENT action asks for now
	local event: PanelUi.Chip? = if venue.ownEvent
		then eventOf(ui, box, id, function(): string
			return eventWord
		end, changed)
		else nil

	local cfg: Instance? = nil -- the venues' crowd Configuration, once it is here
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
