--!strict
-- The STAFF panel's CROWD section (README section 15; phase 5q): one choice in one row, the crowd levels (the Panel's
-- CrowdLevels, Kit.Npc.Crowd) and EVENT. A level asks for ("Crowd", it), which ends the event mode first while it is
-- on (the server's StaffRules.crowd); EVENT asks for ("Event", the Panel's EventOn): the night, the party music and the
-- full club. One segment is lit: EVENT while the event mode is on (SkySync's Event), else the level in force (the
-- crowd level's Configuration, the Panel's CrowdFolder, CrowdName and CrowdAttribute), and the heading names it on the
-- right (CrowdRow.state). While SkySync's lock (the Panel's LockAttribute) is true (an automatic event night, which
-- staff can't end) EVENT is lit, the levels are Disabled and take no press, and the lock's reason (the Panel's
-- LockReason) stands under the heading in the Disabled role.
--   PanelCrowd.segments(values) -> { string }   the row's segments: the crowd levels, then EVENT
--   PanelCrowd.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when SkySync's Event or lock changes, when the crowd's Configuration arrives and when its level changes (its
--     connections in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelCrowd. Mirror of studio/sky/client/PanelCrowd.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local CrowdRow = require("./CrowdRow")

local PanelCrowd = {}

function PanelCrowd.segments(values: PanelUi.PanelValues): { string }
	local segments = PanelUi.split(values.CrowdLevels)
	table.insert(segments, PanelUi.WORDS.Event)
	return segments
end

-- the heading's reason line: the lock's reason in the Disabled role, hidden until the lock is on
local function reasonOf(ui: PanelUi.Ui, box: Frame): TextLabel
	local reason = ui.label(box, ui.values.LockReason, UDim2.new(1, 0, 0, ui.values.LabelHeight), N.Role.Disabled)
	reason.TextXAlignment = Enum.TextXAlignment.Left
	reason.LayoutOrder = ui.nextOrder()
	reason.Visible = false
	return reason
end

function PanelCrowd.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local v, hud = ui.values, ui.hud
	local levels, segments = PanelUi.split(v.CrowdLevels), PanelCrowd.segments(v)
	local EVENT, LOCK, LEVEL = PanelUi.WORDS.Event, v.LockAttribute, v.CrowdAttribute
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Crowd, "") :: TextLabel
	local reason = reasonOf(ui, box)
	local open: { [string]: boolean } = {} -- each segment: whether it takes a press now
	local chips = ui.chips(box, segments, #segments, function(segment: string): (string?, string?)
		if open[segment] ~= true then
			return nil, nil
		end
		if segment == EVENT then
			return N.Request.Event, v.EventOn
		end
		return N.Request.Crowd, segment
	end)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.Event):Connect(changed))
	ui.scope:add(sync:GetAttributeChangedSignal(LOCK):Connect(changed))

	local crowdCfg: Instance? = nil -- the crowd level's Configuration, once it is here
	task.spawn(function()
		local found = ReplicatedStorage:WaitForChild(v.CrowdFolder):WaitForChild(v.CrowdName)
		crowdCfg = found
		ui.scope:add(found:GetAttributeChangedSignal(LEVEL):Connect(changed))
		changed()
	end)

	-- its one lit segment, each segment's role and whether it takes a press, the reason
	local function refresh()
		local level = if crowdCfg ~= nil then crowdCfg:GetAttribute(LEVEL) else nil
		local crowd = CrowdRow.state(
			levels,
			EVENT,
			if type(level) == "string" then level else nil,
			sync:GetAttribute(N.Attr.Event) == true,
			sync:GetAttribute(LOCK) == true
		)
		for c, chip in chips do
			ui.pillState(chip, c == crowd.lit)
			hud.role(chip.button, crowd.roles[c], ui.fade)
			chip.button.Interactable = crowd.open[c]
			open[c] = crowd.open[c]
		end
		reason.Visible = crowd.reason
		hud.text(now, if crowd.lit ~= nil then crowd.lit else "")
	end
	return { refresh = refresh }
end

return table.freeze(PanelCrowd)
