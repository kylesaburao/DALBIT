--!strict
-- The bartender's mixer (6c-design.md decision 11), on each client, for every player: shown while the player's State
-- has job.mix (MIX at a bar: a lane's drink, or free mixing with no drink). One black-glass panel at the screen's
-- centre, every word WorkConfig.Client's: the drink's name (MenuData's; FREE MIX with none) and a CLOSE chip (the mixer
-- opens from the bar, not an edge disc), the drink's recipe as a hint when WorkConfig.Bar has it (its taps, then its
-- method), then the back bar (Client.BackBar in order) as tap chips BarColumns across, the taps so far (MaxTaps at
-- most; TAP THE BACK BAR before the first; a tap on any of them takes the last off), and SHAKE, STIR and POUR
-- (Client.Methods), which send (WorkNames.Request.Mix, taps, method) and start the taps afresh; they are dimmed and take
-- no tap before the first tap. Any taps and any method make a drink (no failing): the server works out how it looks.
-- CLOSE shuts it at once and sends (Close, Panel.Mix); it stays shut until the State's mix has gone, and the taps
-- start afresh with each new mix. While it shows it holds the free mouse (HudModal.shared, under
-- WorkClientNames.Gui.Bar), so first person can click it.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the shift server.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.BarHud. Mirror of
-- studio/player/client/BarHud.client.luau in the project folder.
local WorkNames = require("../DalbitWork/WorkNames")
local Scope = require("../DalbitShared/Scope")
local HudModal = require("./HudModal")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")

local state = WorkState.get()
local T, rules = state.T, state.rules
local scope = Scope.new()
local ui = WorkUi.new(T, scope)
local look = ui.look
local gui = ui.gui(WorkClientNames.Gui.Bar)
local modal = HudModal.shared()
scope:add(function()
	modal.hold(WorkClientNames.Gui.Bar, false)
end)
local STATE, ROLE = HudNames.State, HudText.Role
local chipH: number = T.ChipHeight
local backBar, methods = rules.list(T.BackBar), rules.list(T.Methods)
local cols: number = T.BarColumns
local P = WorkNames.Prefix

local panel = ui.panel(gui, WorkClientNames.Panel.Mixer, WorkClientNames.Side.Centre)
local head = look.row(panel.header, chipH)
local drinkWord = look.label(head, Enum.TextXAlignment.Left, ROLE.Primary, "")
local hint =
	HudText.new("TextLabel", nil, { text = "", size = HudText.Size.Label, role = ROLE.Secondary, lines = true })
hint.Size = UDim2.fromScale(1, 0)
hint.TextWrapped = true
hint.TextXAlignment = Enum.TextXAlignment.Left
look.place(hint, panel.header)
local drawn = look.box(panel.body, look.rowGap) -- the back bar, the taps and the methods, emptied on each draw

local cellW: number? = nil
local taps: { string } = {}
local mixKey: string? = nil -- the mix the taps are for (its drink, or FreeMix): a new one starts them afresh
local dismissed = false
local render: () -> ()

local function word(key: string): string
	local w = T[P.Bar .. key]
	return if type(w) == "string" then w else string.upper(key)
end

local function drawBackBar(cell: number)
	local bar = ui.grid(drawn, cell, cols)
	for _, key in backBar do
		local b, ring = look.chip(nil, word(key), 0)
		ui.chipState(b, ring, STATE.Rest)
		look.place(b, bar)
		look.connect(
			drawn,
			b.Activated:Connect(function()
				taps = rules.tap(taps, key)
				render()
			end)
		)
	end
end

local function drawTaps(cell: number)
	if #taps == 0 then
		look.note(drawn, ROLE.Disabled, T.NoTaps)
		return
	end
	local held = ui.grid(drawn, cell, cols)
	for _, key in taps do
		local b, ring = look.chip(nil, word(key), 0)
		ui.chipState(b, ring, STATE.Lit)
		look.place(b, held)
		look.connect(
			drawn,
			b.Activated:Connect(function()
				taps = rules.untap(taps)
				render()
			end)
		)
	end
end

local function drawMethods(contentW: number)
	local n = #methods
	local methodW = math.floor((contentW - (n - 1) * T.RowGap) / n)
	local row = ui.grid(drawn, methodW, n)
	local ready = #taps > 0
	for _, m in methods do
		local b, ring = look.chip(nil, word(m), 0)
		b.Active = ready
		ui.chipState(b, ring, if ready then STATE.Rest else STATE.Unavailable)
		look.place(b, row)
		look.connect(
			drawn,
			b.Activated:Connect(function()
				if #taps == 0 then
					return
				end
				state.send(WorkNames.Request.Mix, taps, m)
				taps = {}
				render()
			end)
		)
	end
end

render = function()
	local view = state.view()
	local mix = if view ~= nil and view.shift ~= nil and view.job ~= nil then view.job.mix else nil
	if mix == nil then
		dismissed = false
		mixKey = nil
		taps = {}
	end
	local key = if mix ~= nil then (mix.drink or T.FreeMix) else nil
	if key ~= mixKey then
		mixKey = key
		taps = {}
	end
	local cell = cellW
	panel.frame.Visible = mix ~= nil and not dismissed and cell ~= nil
	modal.hold(WorkClientNames.Gui.Bar, panel.frame.Visible)
	if not panel.frame.Visible or mix == nil or cell == nil then
		return
	end
	local drink = mix.drink
	HudText.text(drinkWord, if drink ~= nil then (rules.dishWord(drink, state.dishes) or drink) else T.FreeMix)
	local recipe = if drink ~= nil then rules.recipe(state.config.Bar.Recipes, drink) else nil
	hint.Visible = recipe ~= nil
	HudText.text(hint, if recipe ~= nil then table.concat(recipe, ", ") else "")
	look.clear(drawn)
	drawBackBar(cell)
	look.rule(drawn)
	drawTaps(cell)
	look.rule(drawn)
	drawMethods(cols * cell + (cols - 1) * T.RowGap)
	panel.fit()
end

task.spawn(function()
	local words: { string } = {}
	for _, key in backBar do
		table.insert(words, word(key))
	end
	for _, m in methods do
		table.insert(words, word(m))
	end
	local cell = ui.widest(words)
	cellW = cell
	panel.setWidth(rules.panelWidth(cell, cols))
	local close = look.rightChip(head, T.Close, ui.widest({ T.Close }), HudText.RingRole.Rest)
	drinkWord.Size = UDim2.new(1, -close.Size.X.Offset - T.RowGap, 1, 0)
	scope:add(close.Activated:Connect(function()
		dismissed = true
		panel.frame.Visible = false
		modal.hold(WorkClientNames.Gui.Bar, false)
		state.send(WorkNames.Request.Close, WorkNames.Panel.Mix)
	end))
	render()
end)

scope:add(state.changed:Connect(render))
render()
