--!strict
-- The STAFF panel's house-wide crowd, CROWD's HOUSE chip (README section 15; phase 5q; brief 54 items 7 and 10;
-- PanelCrowds shows it): one flow of setting chips (PanelControls), the crowd levels (the Panel's CrowdLevels,
-- Kit.Npc.Crowd) and EVENT. A level asks for ("Crowd", it), which ends the event mode first while it is on (the server's
-- StaffRules.crowd); EVENT asks for ("Event", the Panel's EventOn): the night, the party music and the full club. One
-- chip is selected: EVENT while the event mode is on (SkySync's Event), else the level in force (the crowd level's
-- Configuration, the Panel's CrowdFolder, CrowdName and CrowdAttribute), and the rail names it (CrowdRow.state). While
-- SkySync's lock (the Panel's LockAttribute) is true (an automatic event night, which staff can't end) EVENT is
-- selected, the levels are unavailable (HudChips' Unavailable: dim, taking no press), and the lock's reason (the Panel's
-- LockReason) stands under them in the Disabled role. A press that asks has its chip's outline pend until the crowd's
-- level, Event or the lock changes (ui.pending).
--   PanelCrowd.segments(values) -> { string }   the chips: the crowd levels, then EVENT
--   PanelCrowd.new(ui, box, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; box: its frame in the CROWD page; sync: ReplicatedStorage.SkySync; changed: the panel's
--     refresh, called when SkySync's Event or lock changes, when the crowd's Configuration arrives, when its level
--     changes and after a tap (its connections and its wait for the crowd's Configuration in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelCrowd. Mirror of studio/sky/client/PanelCrowd.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local CrowdRow = require("./CrowdRow")
local PendingRules = require("./PendingRules")

local PanelCrowd = {}

function PanelCrowd.segments(values: PanelUi.PanelValues): { string }
	local segments = PanelUi.split(values.CrowdLevels)
	table.insert(segments, PanelUi.WORDS.Event)
	return segments
end

-- the lock's reason line: in the Disabled role, hidden until the lock is on
local function reasonOf(ui: PanelUi.Ui, box: Frame): TextLabel
	local reason = ui.label(box, ui.values.LockReason, UDim2.new(1, 0, 0, ui.values.LabelHeight), N.Role.Disabled)
	reason.TextXAlignment = Enum.TextXAlignment.Left
	reason.TextTruncate = Enum.TextTruncate.AtEnd
	reason.LayoutOrder = ui.nextOrder()
	reason.Visible = false
	return reason
end

function PanelCrowd.new(ui: PanelUi.Ui, box: Frame, sync: Instance, changed: () -> ()): PanelUi.Section
	local v = ui.values
	local levels, segments = PanelUi.split(v.CrowdLevels), PanelCrowd.segments(v)
	local EVENT, LOCK, LEVEL = PanelUi.WORDS.Event, v.LockAttribute, v.CrowdAttribute
	local lit = "" -- the rail's state: the selected chip's word
	local open: { [string]: boolean } = {} -- each chip: whether it takes a press now
	local crowdCfg: Instance? = nil -- the crowd level's Configuration, once it is here
	local function readCrowd(): string
		local level = if crowdCfg ~= nil then crowdCfg:GetAttribute(LEVEL) else nil
		return PendingRules.token(level, sync:GetAttribute(N.Attr.Event), sync:GetAttribute(LOCK))
	end
	local chips: { PanelUi.Chip }
	chips = PanelControls.chips(ui, box, segments, PanelControls.Kind.Setting, function(index: number)
		local segment = segments[index]
		if open[segment] == true then
			ui.pending.chip(box, chips[index], readCrowd)
			if segment == EVENT then
				ui.ask(N.Request.Event, v.EventOn)
			else
				ui.ask(N.Request.Crowd, segment)
			end
		end
		changed()
	end)
	local reason = reasonOf(ui, box)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.Event):Connect(changed))
	ui.scope:add(sync:GetAttributeChangedSignal(LOCK):Connect(changed))

	ui.spawn(function()
		local found = ReplicatedStorage:WaitForChild(v.CrowdFolder):WaitForChild(v.CrowdName)
		crowdCfg = found
		ui.scope:add(found:GetAttributeChangedSignal(LEVEL):Connect(changed))
		changed()
	end)

	-- its one selected chip, the Disabled levels unavailable (while locked), which take a press, the reason
	local function refresh()
		local level = if crowdCfg ~= nil then crowdCfg:GetAttribute(LEVEL) else nil
		local crowd = CrowdRow.state(
			levels,
			EVENT,
			if type(level) == "string" then level else nil,
			sync:GetAttribute(N.Attr.Event) == true,
			sync:GetAttribute(LOCK) == true
		)
		local index = PanelLayout.index(segments, crowd.lit)
		for i, segment in segments do
			open[segment] = crowd.open[segment]
			if crowd.roles[segment] == N.Role.Disabled then
				ui.hudChips.fill(chips[i], false)
				ui.hudChips.state(chips[i], ui.names.State.Unavailable, ui.fade)
			else
				PanelControls.setting(ui, chips[i], i == index)
			end
		end
		reason.Visible = crowd.reason
		lit = if crowd.lit ~= nil then crowd.lit else ""
	end
	return {
		refresh = refresh,
		rail = function(): string
			return lit
		end,
	}
end

return table.freeze(PanelCrowd)
