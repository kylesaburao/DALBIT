--!strict
-- The STAFF panel's VISIT section (README section 15; phase 6b2, decision 70; the HUD spec's 04 Staff): RANDOM as a
-- card-footer action across the row (the Panel's VisitRandom), then a list box (HudTracks.list, 3 rows) of the named
-- acts (the Panel's VisitKeys and VisitLabels, Kit.Celeb.StaffChips, less RANDOM). RANDOM or a row asks for ("Visit",
-- its key), which starts that visit or sends the one in home, and clears the last answer's reason line. From
-- ReplicatedStorage.DalbitCeleb.State (the Panel's VisitFolder, VisitName, VisitAttribute and WaitingAttribute;
-- PanelLayout.visit over VisitRow.state): an act in shows ON STAGE on its row and one waiting for a table WAITING; the
-- first act in (else the first waiting) is the selected row, and the heading names the act in on its right, or WAITING;
-- RANDOM is lit while a VIP's visit waits for a table. A press on the selected row reaches the server too (the list's
-- repress), so pressing the act ON STAGE again sends it home, as the server's visit expects. The server answers each press with ("VisitAnswer", text): a
-- refusal's reason (Kit.Celeb.ReasonText) stands on one line under the heading in the Disabled role until the next
-- VISIT press or the next change of the visits' state; "" (a press it took) clears it. A press's outline on RANDOM or
-- its row pends until VISITING or WAITING changes (ui.pending); a refusal doesn't end it early.
--   PanelVisit.new(ui, parent, changed) -> Visit
--     ui: PanelUi's kit; parent: the panel's list; changed: the panel's refresh, called when the visits' state arrives,
--     on each change of it and after a press (its connections and its wait for the state in ui.scope).
--   visit.refresh()                the list, RANDOM and the heading from the visits' state
--   visit.answer(text)             the reason line: a refused press's reason, or hidden ("")
-- Types: Visit.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVisit. Mirror of studio/sky/client/PanelVisit.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PendingRules = require("./PendingRules")

local PanelVisit = {}

export type Visit = { refresh: () -> (), answer: (text: string) -> () }

-- the reason line under the heading, hidden until a refusal
local function reasonOf(ui: PanelUi.Ui, box: Frame): TextLabel
	local reason = ui.label(box, "", UDim2.new(1, 0, 0, ui.values.LabelHeight), N.Role.Disabled)
	reason.TextXAlignment = Enum.TextXAlignment.Left
	reason.LayoutOrder = ui.nextOrder()
	reason.Visible = false
	return reason
end

function PanelVisit.new(ui: PanelUi.Ui, parent: Instance, changed: () -> ()): Visit
	local v, hud, W = ui.values, ui.hud, PanelUi.WORDS
	local keys, labels, random = PanelUi.split(v.VisitKeys), PanelUi.split(v.VisitLabels), v.VisitRandom
	local VISITING, WAITING = v.VisitAttribute, v.WaitingAttribute
	local box = ui.section(parent)
	local now = ui.row(box, W.Visit)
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
	local randomChip: PanelUi.Chip
	randomChip = ui.hudChips.chip(box, {
		text = if randomAt ~= nil then labels[randomAt] else random,
		kind = ui.names.ChipKind.Footer,
		onActivated = function()
			ui.pending.chip(box, randomChip, readVisits)
			press(random)
		end,
	})
	ui.place(randomChip.root)
	local first = PanelLayout.visit(keys, labels, random, nil, nil, W)
	local list: PanelUi.List
	list = ui.hudTracks.list(box, {
		items = first.items,
		repress = true,
		onSelect = function(index: number)
			local key = first.keys[index]
			if key ~= nil then
				ui.pending.option(box, list, index, readVisits)
				press(key)
			end
		end,
	})
	ui.place(list.root)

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
			ui.hudTracks.items(list, view.items)
			shown = states
		end
		ui.hudTracks.choose(list, view.selected, view.rowState)
		local State = ui.names.State
		ui.hudChips.state(randomChip, if view.randomLit then State.Lit else State.Rest, ui.fade)
		ui.state(now, view.heading, false)
	end
	return { refresh = refresh, answer = answer }
end

return table.freeze(PanelVisit)
