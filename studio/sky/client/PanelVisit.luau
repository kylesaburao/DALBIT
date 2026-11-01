--!strict
-- The STAFF panel's VISIT section (README section 15; phase 6b2, decision 70): RANDOM then a chip per named act (the
-- Panel's VisitKeys and VisitLabels, Kit.Celeb.StaffChips), KeyColumns to a row. A chip asks for ("Visit", its key),
-- which starts that visit or sends the one in home, and clears the last answer's reason line. A visiting act's chip is
-- lit (ReplicatedStorage.DalbitCeleb.State's Visiting, the Panel's VisitFolder, VisitName and VisitAttribute) and a
-- chip whose visit waits for a table half lit, its ring lit and its label at rest (State's WaitingTable, the Panel's
-- WaitingAttribute; RANDOM's for a VIP's; VisitRow.state). The server answers each press with ("VisitAnswer", text): a
-- refusal's reason (Kit.Celeb.ReasonText) stands on one line under the heading in the Disabled role until the next
-- VISIT press or the next change of the visits' state; "" (a press it took) clears it. RANDOM lights for nothing.
--   PanelVisit.new(ui, parent, changed) -> Visit
--     ui: PanelUi's kit; parent: the panel's list; changed: the panel's refresh, called when the visits' state arrives
--     and on each change of it (its connections in ui.scope).
--   visit.refresh()                the chips' looks from the visits' state
--   visit.answer(text)             the reason line: a refused press's reason, or hidden ("")
-- Types: Visit.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVisit. Mirror of studio/sky/client/PanelVisit.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local VisitRow = require("./VisitRow")

local PanelVisit = {}

export type Visit = { refresh: () -> (), answer: (text: string) -> () }

function PanelVisit.new(ui: PanelUi.Ui, parent: Instance, changed: () -> ()): Visit
	local v, hud = ui.values, ui.hud
	local keys = PanelUi.split(v.VisitKeys)
	local VISITING, WAITING = v.VisitAttribute, v.WaitingAttribute
	local box = ui.section(parent)
	ui.row(box, PanelUi.WORDS.Visit)
	local reason = ui.label(box, "", UDim2.new(1, 0, 0, v.LabelHeight), N.Role.Disabled)
	reason.TextXAlignment = Enum.TextXAlignment.Left
	reason.LayoutOrder = ui.nextOrder()
	reason.Visible = false
	local function answer(text: string)
		hud.text(reason, text)
		reason.Visible = text ~= ""
	end
	local chips = ui.chips(box, keys, v.KeyColumns, function(key: string): (string?, string?)
		answer("")
		return N.Request.Visit, key
	end, PanelUi.split(v.VisitLabels))

	local visitCfg: Instance? = nil -- the celebrity visits' state, once it is here
	task.spawn(function()
		local found = ReplicatedStorage:WaitForChild(v.VisitFolder):WaitForChild(v.VisitName)
		visitCfg = found
		-- a change of the visits' state lights the chips and clears the last answer's reason
		local function visitsChanged()
			answer("")
			changed()
		end
		ui.scope:add(found:GetAttributeChangedSignal(VISITING):Connect(visitsChanged))
		ui.scope:add(found:GetAttributeChangedSignal(WAITING):Connect(visitsChanged))
		changed()
	end)

	-- each chip's look (VisitRow.LOOK): Lit as a lit pill, Rest at rest, Waiting half lit (the ring lit, the label at
	-- rest)
	local function refresh()
		local visiting = if visitCfg ~= nil then visitCfg:GetAttribute(VISITING) else nil
		local waiting = if visitCfg ~= nil then visitCfg:GetAttribute(WAITING) else nil
		local looks = VisitRow.state(
			keys,
			if type(visiting) == "string" then visiting else nil,
			if type(waiting) == "string" then waiting else nil
		)
		for key, chip in chips do
			local look = looks[key]
			ui.light(chip, look ~= VisitRow.LOOK.Rest, look == VisitRow.LOOK.Lit)
		end
	end
	return { refresh = refresh, answer = answer }
end

return table.freeze(PanelVisit)
