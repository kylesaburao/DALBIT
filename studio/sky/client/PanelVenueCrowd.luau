--!strict
-- The STAFF panel's crowd of a show venue, one of CROWD's venue chips (brief 42 answers 34, 37 and 49; brief 54 items 7
-- and 10; README section 15; PanelCrowds shows it): one per Kit.ShowCrowd.Venues entry, one flow of setting chips
-- (PanelControls) of Kit.ShowCrowd.order (AUTO OFF LOW NIGHT FULL), the venue's Setting_<id> selected; the rail shows
-- the state in force (the setting, or AUTO with the level it resolves to, AUTO (NIGHT): VenueCrowdRow.state). A chip
-- asks the sky server on SkySync's Request for ("VenueCrowd", "<id> <setting>"). A venue with its own event (the
-- stadium) has an EVENT action pill under the chips, lit while its Event_<id> is true, asking for ("VenueEvent",
-- "<id> On"), or "<id> Off" while it is on (VenueCrowdRow.event; the Panel's EventOn and EventOff). Every state follows
-- the venues' crowd Configuration (ReplicatedStorage.<Kit.ShowCrowd folder>.<name>), never the tap. A pressed chip's
-- outline pends until Setting_<id> changes, the EVENT pill's until Event_<id> does (ui.pending, one per venue).
--   PanelVenueCrowd.new(ui, box, venue, C, changed) -> PanelUi.Section
--     ui: PanelUi's kit; box: its frame in the CROWD page; venue: the Kit.ShowCrowd.Venues entry; C: Kit.ShowCrowd;
--     changed: the panel's refresh, called when the Configuration arrives, when one of the venue's attributes changes
--     and after a tap (its connections and its wait for the Configuration in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVenueCrowd. Mirror of studio/sky/client/PanelVenueCrowd.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local VenueCrowdRules = require("./VenueCrowdRules")
local VenueCrowdRow = require("./VenueCrowdRow")
local PendingRules = require("./PendingRules")

local PanelVenueCrowd = {}

-- the venue's EVENT pill under the chips (a venue with its own event); `word` is what a press asks for, `read` the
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
	chip = PanelControls.chips(ui, box, { PanelUi.WORDS.Event }, PanelControls.Kind.Action, function()
		ui.pending.chip(box, chip, read)
		ui.ask(N.Request.VenueEvent, VenueCrowdRules.value(id, word()))
		changed()
	end)[1]
	return chip
end

function PanelVenueCrowd.new(
	ui: PanelUi.Ui,
	box: Frame,
	venue: VenueCrowdRules.Venue,
	C: VenueCrowdRules.Rules,
	changed: () -> ()
): PanelUi.Section
	local v, id = ui.values, venue.id
	local SETTING, LEVEL = VenueCrowdRules.settingAttribute(C, id), VenueCrowdRules.levelAttribute(C, id)
	local EVENT = VenueCrowdRules.eventAttribute(C, id)
	local state = "" -- the rail's state
	local cfg: Instance? = nil -- the venues' crowd Configuration, once it is here
	local function readOf(attr: string): () -> string
		return function(): string
			return PendingRules.token(if cfg ~= nil then cfg:GetAttribute(attr) else nil)
		end
	end
	local readSetting = readOf(SETTING)
	local chips: { PanelUi.Chip }
	chips = PanelControls.chips(ui, box, C.order, PanelControls.Kind.Setting, function(index: number)
		ui.pending.chip(box, chips[index], readSetting)
		ui.ask(N.Request.VenueCrowd, VenueCrowdRules.value(id, C.order[index]))
		changed()
	end)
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

	-- the selected chip, the rail's state and the EVENT pill, from the Configuration
	local function refresh()
		local c = cfg
		local setting = if c ~= nil then c:GetAttribute(SETTING) else nil
		local level = if c ~= nil then c:GetAttribute(LEVEL) else nil
		local row = VenueCrowdRow.state(C.order, setting, level, C.Setting.Auto, C.autoFormat)
		local index = PanelLayout.index(C.order, row.lit)
		for i, chip in chips do
			PanelControls.setting(ui, chip, i == index)
		end
		state = row.text
		if event ~= nil then
			local view = VenueCrowdRow.event(c ~= nil and c:GetAttribute(EVENT) == true, v.EventOn, v.EventOff)
			eventWord = view.word
			PanelControls.action(ui, event, view.lit)
		end
	end
	return {
		refresh = refresh,
		rail = function(): string
			return state
		end,
	}
end

return table.freeze(PanelVenueCrowd)
