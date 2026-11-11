--!strict
-- The job card and the PASS card (6c-design.md decisions 8 to 10), WorkHud's: one black-glass panel at the screen's left
-- edge's middle while the State's job has a card or a pass. Its heading is the card's verb (else the shift's chip) with
-- the card's table at the right; then the card (the dish, the steps as chips with the current one lit and those done
-- dimmed, how a drink came out); then the PASS card: PLATES (each plate a chip with its dish; a tap picks it, lit, or
-- unpicks it) and TICKETS (each ticket its dish and table, a tap matching the picked plate to it:
-- WorkNames.Request.Match, plate, ticket; and a CALL chip: WorkNames.Request.Call, ticket, lit once called; a drawn moon
-- before a ticket whose table holds a player). A wrong
-- match (JobRules.match) blinks both rings lit for Client.Flash seconds; the server takes nothing for it.
--   WorkCard.new(ui, gui, state) -> Card     a dish's words are state.dishes'; its connections are held by its rows
--   card.setWidths(stepW, dishW, callW)   the measured chip widths (HudText.width yields, so they arrive after the GUI);
--                                         nothing is drawn before them
--   card.render(view)                     draw the card for the State's view (hidden with no card and no pass)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkCard. Mirror of studio/player/client/WorkCard.luau in the project
-- folder.
local WorkNames = require("../DalbitWork/WorkNames")
local JobRules = require("../DalbitWork/JobRules")
local Kit = require("../DalbitShared/Kit")
local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")
local WorkView = require("./WorkView")

local WorkCard = {}

export type Card = {
	setWidths: (stepW: number, dishW: number, callW: number) -> (),
	render: (view: WorkView.View?) -> (),
}

local ROLE, STATE, PICK = HudText.Role, HudNames.State, WorkClientNames.Pick

function WorkCard.new(ui: WorkUi.Ui, gui: ScreenGui, state: WorkState.State): Card
	local T, rules, look = state.T, state.rules, ui.look
	local chipH: number = T.ChipHeight
	local flash = TweenInfo.new(T.Flash, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local panel = ui.panel(gui, WorkClientNames.Panel.Job, WorkClientNames.Side.Left)
	local head = look.row(panel.header, look.labelH)
	local title = look.label(head, Enum.TextXAlignment.Left, ROLE.Primary, "")
	local tableWord = look.label(head, Enum.TextXAlignment.Right, ROLE.Secondary, "")
	local picked: number? = nil -- the PASS card's picked plate
	local stepW: number?, dishW: number?, callW: number?
	local drawn = look.box(panel.body, 0) -- the card's rows, emptied on each draw
	local render: (view: WorkView.View?) -> ()
	local lastView: WorkView.View? = nil

	-- a wrong match: both rings lit for Flash, then back to rest over Flash
	local function blink(rings: { UIStroke })
		for _, r in rings do
			HudText.ringRole(r, HudText.RingRole.Lit)
		end
		task.delay(T.Flash, function()
			for _, r in rings do
				if r.Parent ~= nil then
					HudText.ringRole(r, HudText.RingRole.Rest, flash)
				end
			end
		end)
	end

	local function drawSteps(c: WorkView.Card, box: Frame, cellW: number)
		if c.dish ~= nil then
			look.note(box, ROLE.Primary, c.dish)
		end
		if #c.steps > 0 then
			local grid = ui.grid(box, cellW, T.WorkColumns)
			for _, s in c.steps do
				local b, ring = look.chip(nil, s.word, 0)
				b.Active = false
				ui.chipState(b, ring, s.look)
				look.place(b, grid)
			end
		end
		if c.look ~= nil then
			look.note(box, ROLE.Secondary, c.look)
		end
	end

	local iconW: number = Kit.Display.IconSmall -- the moon's cell at the start of each ticket row

	local function drawTicket(box: Frame, t: WorkView.TicketView, rings: { [number]: UIStroke }, dishCell: number)
		local r = look.row(box, chipH)
		-- a moon (a drawn glyph) when the ticket's table holds a player, so the kitchen sees who it is feeding; an empty
		-- cell of the same width otherwise, so the chips line up
		local mark = Instance.new("Frame")
		mark.BackgroundTransparency = 1
		mark.Size = UDim2.fromOffset(iconW, chipH)
		if t.player then
			local moon = HudIcons.new(mark, HudIcons.Name.moon, { size = HudNames.IconSize.S, role = ROLE.Primary })
			moon.AnchorPoint = Vector2.new(0.5, 0.5)
			moon.Position = UDim2.fromScale(0.5, 0.5)
		end
		mark.Parent = r
		local role = if picked ~= nil then ROLE.Primary else ROLE.Secondary
		local b, ring = ui.pairChip(r, dishCell, t.word or "", t.table or "", role)
		look.connect(
			drawn,
			b.Activated:Connect(function()
				local after, plate = rules.pick(picked, PICK.Ticket, t.id)
				picked = after
				if plate ~= nil then
					state.send(WorkNames.Request.Match, plate, t.id)
					if not JobRules.match(plate, t.id) then
						-- the blink plays out on these chips before they are drawn anew
						local plateRing: UIStroke? = rings[plate]
						blink(if plateRing ~= nil then { ring, plateRing } else { ring })
						task.delay(2 * T.Flash, function()
							render(lastView)
						end)
						return
					end
				end
				render(lastView)
			end)
		)
		local call = look.rightChip(r, T.Call, callW :: number, if t.called then STATE.Lit else STATE.Rest)
		look.connect(
			drawn,
			call.Activated:Connect(function()
				state.send(WorkNames.Request.Call, t.id)
			end)
		)
	end

	local function drawPass(p: WorkView.PassView, box: Frame, dishCell: number)
		if #p.plates == 0 and #p.tickets == 0 then
			look.note(box, ROLE.Disabled, T.PassEmpty)
		end
		local rings: { [number]: UIStroke } = {}
		if #p.plates > 0 then
			look.note(box, ROLE.Primary, T.Plates)
			for _, plate in p.plates do
				local b, ring = look.chip(nil, plate.word, dishCell)
				ui.chipState(b, ring, plate.look)
				look.place(b, box)
				rings[plate.id] = ring
				look.connect(
					drawn,
					b.Activated:Connect(function()
						picked = rules.pick(picked, PICK.Plate, plate.id)
						render(lastView)
					end)
				)
			end
		end
		if #p.tickets > 0 then
			look.note(box, ROLE.Primary, T.Tickets)
			for _, t in p.tickets do
				drawTicket(box, t, rings, dishCell)
			end
		end
	end

	render = function(view: WorkView.View?)
		lastView = view
		local job = if view ~= nil and view.shift ~= nil then view.job else nil
		local c = if job ~= nil then rules.card(job.card, state.dishes) else nil
		local p = if job ~= nil then rules.pass(job.pass, picked, state.dishes) else nil
		local sW, dW, cW = stepW, dishW, callW
		local ready = sW ~= nil and dW ~= nil and cW ~= nil
		panel.frame.Visible = (c ~= nil or p ~= nil) and ready
		if
			not (panel.frame.Visible and view ~= nil and view.shift ~= nil and sW ~= nil and dW ~= nil and cW ~= nil)
		then
			return
		end
		picked = if p ~= nil then p.picked else nil
		panel.setWidth(
			math.max(rules.panelWidth(sW, T.WorkColumns), iconW + dW + 2 * T.RowGap + cW + 2 * T.PanelPadding)
		)
		HudText.text(title, if c ~= nil then c.title else (rules.chipWord(view.shift.chip) or ""))
		HudText.text(tableWord, if c ~= nil then c.table or "" else "")
		look.clear(drawn)
		if c ~= nil then
			drawSteps(c, drawn, sW)
		end
		if p ~= nil then
			if c ~= nil then
				look.rule(drawn)
			end
			drawPass(p, drawn, dW)
		end
		panel.fit()
	end

	local card = {} :: Card
	function card.setWidths(s: number, d: number, c: number)
		stepW, dishW, callW = s, d, c
		render(lastView)
	end
	card.render = render
	return card
end

return WorkCard
