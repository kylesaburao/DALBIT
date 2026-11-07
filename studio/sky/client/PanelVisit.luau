--!strict
-- The STAFF panel's VISIT category (README section 15; phase 6b2, decision 70; brief 54 item 7): its pane holds RANDOM
-- as an action pill (the Panel's VisitRandom), then the named acts (the Panel's VisitKeys and VisitLabels,
-- Kit.Celeb.StaffChips, less RANDOM) as list rows (PanelControls.list). RANDOM or a row asks for ("Visit", its key),
-- which starts that visit or sends the one in home, and clears the last answer's reason line. From
-- ReplicatedStorage.DalbitCeleb.State (the Panel's VisitFolder, VisitName, VisitAttribute and WaitingAttribute;
-- PanelLayout.visit over VisitRow.state): the first act in (else the first waiting) is the chosen row, with ON STAGE on
-- its right while it is in (the only tag: no WAITING tag); the rail names the act in, or WAITING; RANDOM is lit while a
-- VIP's visit waits for a table. A press on the chosen row reaches the server too (the list's repress), so pressing the
-- act ON STAGE again sends it home, as the server's visit expects. The server answers each press with ("VisitAnswer",
-- text): a refusal's reason (Kit.Celeb.ReasonText) stands on one line over the pills in the Disabled role until the next
-- VISIT press or the next change of the visits' state; "" (a press it took) clears it. A press's outline on RANDOM or
-- its row pends until VISITING or WAITING changes (ui.pending); a refusal doesn't end it early.
--   PanelVisit.new(ui, page, changed) -> Visit
--     ui: PanelUi's kit; page: the category's page in the pane; changed: the panel's refresh, called when the visits'
--     state arrives, on each change of it and after a press (its connections and its wait for the state in ui.scope).
--   visit.refresh(), visit.rail()  the rows and RANDOM from the visits' state; the rail's state
--   visit.answer(text)             the reason line: a refused press's reason, or hidden ("")
-- Types: Visit.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVisit. Mirror of studio/sky/client/PanelVisit.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local PendingRules = require("./PendingRules")

local PanelVisit = {}

export type Visit = { refresh: () -> (), rail: () -> string, opened: (() -> ())?, answer: (text: string) -> () }

-- the reason line over the pills, hidden until a refusal
local function reasonOf(ui: PanelUi.Ui, box: Frame): TextLabel
	local reason = ui.label(box, "", UDim2.new(1, 0, 0, ui.values.LabelHeight), N.Role.Disabled)
	reason.TextXAlignment = Enum.TextXAlignment.Left
	reason.TextTruncate = Enum.TextTruncate.AtEnd
	reason.LayoutOrder = ui.nextOrder()
	reason.Visible = false
	return reason
end

function PanelVisit.new(ui: PanelUi.Ui, page: Frame, changed: () -> ()): Visit
	local v, hud, W = ui.values, ui.hud, PanelUi.WORDS
	local keys, labels, random = PanelUi.split(v.VisitKeys), PanelUi.split(v.VisitLabels), v.VisitRandom
	local VISITING, WAITING = v.VisitAttribute, v.WaitingAttribute
	local box = PanelControls.group(ui, page)
	local heading = "" -- the rail's state
	local reason = reasonOf(ui, box)
	local function answer(text: string)
		hud.text(reason, text)
		reason.Visible = text ~= ""
	end
	local visitCfg: Instance? = nil -- the celebrity visits' state, once it is here
	local function readVisits(): string
		return PendingRules.token(
			if visitCfg ~= nil then visitCfg:GetAttribute(VISITING) else nil,
			if visitCfg ~= nil then visitCfg:GetAttribute(WAITING) else nil
		)
	end
	local function press(key: string)
		answer("")
		ui.ask(N.Request.Visit, key)
		changed()
	end
	local randomAt = table.find(keys, random)
	local randomLabel = if randomAt ~= nil then labels[randomAt] else random
	local randomChip: PanelUi.Chip
	randomChip = PanelControls.chips(ui, box, { randomLabel }, PanelControls.Kind.Action, function()
		ui.pending.chip(box, randomChip, readVisits)
		press(random)
	end)[1]
	local first = PanelLayout.visit(keys, labels, random, nil, nil, W)
	local acts = PanelControls.group(ui, page, W.Acts)
	local list: PanelControls.List
	list = PanelControls.list(ui, acts, {
		tags = { W.OnStage },
		repress = true,
		onSelect = function(index: number)
			local key = first.keys[index]
			local row = list.rows[index]
			if key ~= nil and row ~= nil then
				ui.pending.row(acts, row.row.button, readVisits)
				press(key)
			end
		end,
	})
	PanelControls.items(ui, list, first.items)

	ui.spawn(function()
		local found = ReplicatedStorage:WaitForChild(v.VisitFolder):WaitForChild(v.VisitName)
		visitCfg = found
		-- a change of the visits' state shows in the list and clears the last answer's reason
		local function visitsChanged()
			answer("")
			changed()
		end
		ui.scope:add(found:GetAttributeChangedSignal(VISITING):Connect(visitsChanged))
		ui.scope:add(found:GetAttributeChangedSignal(WAITING):Connect(visitsChanged))
		changed()
	end)

	local shown = PanelLayout.states(first.items) -- the rows' states the list box shows
	local function refresh()
		local visiting = if visitCfg ~= nil then visitCfg:GetAttribute(VISITING) else nil
		local waiting = if visitCfg ~= nil then visitCfg:GetAttribute(WAITING) else nil
		local view = PanelLayout.visit(
			keys,
			labels,
			random,
			if type(visiting) == "string" then visiting else nil,
			if type(waiting) == "string" then waiting else nil,
			W
		)
		local states = PanelLayout.states(view.items)
		if states ~= shown then
			PanelControls.items(ui, list, view.items)
			shown = states
		end
		PanelControls.choose(ui, list, view.selected, view.rowState)
		PanelControls.action(ui, randomChip, view.randomLit)
		heading = view.heading
	end
	return {
		refresh = refresh,
		rail = function(): string
			return heading
		end,
		opened = nil,
		answer = answer,
	}
end

return table.freeze(PanelVisit)
