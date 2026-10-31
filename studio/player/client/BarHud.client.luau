-- The bartender's mixer (phase 6c2; docs/detail-notes/6c/6c2-plan.md "Slice 2 contract"; 6c-design.md decision 11), on
-- each client, for every player: shown while the player's State has job.mix (MIX at a bar: a lane's drink, or free
-- mixing with no drink). One black-glass panel at the screen's centre, every word Config's (Kit.Work.Client: Bar_*):
-- the drink's name (MenuData's; FREE MIX with none) and a CLOSE chip (the mixer opens from the bar, not an edge disc),
-- the drink's recipe as a hint when Config's Recipes has it (its taps, then its method), then the back bar (Config's
-- BackBar in order) as tap chips BarColumns across, the taps so far (MaxTaps at most; TAP THE BACK BAR before the
-- first; a tap on any of them takes the last off), and SHAKE, STIR and POUR (Config's Methods), which send ("Mix",
-- taps, method) and start the taps afresh; they are dimmed and take no tap before the first tap. Any taps and any
-- method make a drink (no failing): the server works out how it looks. CLOSE shuts it at once and sends ("Close"); it
-- stays shut until State's mix has gone, and the taps start afresh with each new mix.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the WORK server: the panel builds
-- itself when Config arrives.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.BarHud. Mirror of
-- studio/player/client/BarHud.client.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local HudText = require(folder:WaitForChild("HudText"))
local WorkView = require(folder:WaitForChild("WorkView"))
local WorkState = require(folder:WaitForChild("WorkState"))
local WorkUi = require(folder:WaitForChild("WorkUi"))
local MenuData = require(ReplicatedStorage:WaitForChild("DalbitFood"):WaitForChild("MenuData"))

local T = WorkState.T
local send = WorkState.send
local ITEMS = MenuData.items

local started = false
local function start()
	if started or not WorkState.ready() then
		return
	end
	started = true
	local ui = WorkUi.new(T)
	local gui = ui.gui("DalbitBar")
	local chipH: number = T.ChipHeight
	local backBar = WorkView.list(T.BackBar)
	local methods = WorkView.list(T.Methods)
	local cols: number = T.BarColumns

	local panel = ui.panel(gui, "Mixer", "Centre")
	local head = ui.row(panel.header, chipH)
	local drinkWord = ui.label(head, ui.LEFT, "Primary", "")
	local hint = HudText.new("TextLabel", nil, { text = "", size = "Label", role = "Secondary", lines = true })
	hint.Size = UDim2.fromScale(1, 0)
	hint.TextWrapped = true
	hint.TextXAlignment = ui.LEFT
	ui.place(hint, panel.header)

	local cellW: number? = nil
	local taps: { string } = {}
	local mixKey: string? = nil -- the mix the taps are for (its drink, or FreeMix): a new one starts them afresh
	local dismissed = false
	local render: () -> ()

	local function word(key: string): string
		return T["Bar_" .. key] or string.upper(key)
	end

	local function renderBody(contentW: number)
		ui.clear(panel.body)
		local bar = ui.grid(panel.body, cellW :: number, cols)
		for _, key in backBar do
			local b, ring = ui.chip(nil, word(key), 0)
			ui.chipState(b, ring, "Rest")
			ui.place(b, bar)
			b.Activated:Connect(function()
				taps = WorkView.tap(taps, key, T.MaxTaps)
				render()
			end)
		end
		ui.rule(panel.body)
		if #taps == 0 then
			ui.note(panel.body, "Disabled", T.NoTaps)
		else
			local held = ui.grid(panel.body, cellW :: number, cols)
			for _, key in taps do
				local b, ring = ui.chip(nil, word(key), 0)
				ui.chipState(b, ring, "Lit")
				ui.place(b, held)
				b.Activated:Connect(function()
					taps = WorkView.untap(taps)
					render()
				end)
			end
		end
		ui.rule(panel.body)
		local n = #methods
		local methodW = math.floor((contentW - (n - 1) * T.RowGap) / n)
		local row = ui.grid(panel.body, methodW, n)
		for _, m in methods do
			local b, ring = ui.chip(nil, word(m), 0)
			local ready = #taps > 0
			b.Active = ready
			ui.chipState(b, ring, if ready then "Rest" else "Disabled")
			ui.place(b, row)
			b.Activated:Connect(function()
				if #taps == 0 then
					return
				end
				send("Mix", taps, m)
				taps = {}
				render()
			end)
		end
	end

	render = function()
		local view = WorkState.view()
		local mix = view and view.shift and view.job and view.job.mix
		if not mix then
			dismissed = false
			mixKey = nil
			taps = {}
		end
		local key = mix and (mix.drink or T.FreeMix)
		if key ~= mixKey then
			mixKey = key
			taps = {}
		end
		local shown = mix ~= nil and not dismissed and cellW ~= nil
		panel.frame.Visible = shown
		if not shown then
			return
		end
		local drink = mix.drink
		HudText.text(drinkWord, if drink then (WorkView.dishWord(drink, ITEMS, T) or drink) else T.FreeMix)
		local recipe = WorkView.recipe(WorkState.recipes(), drink, T)
		hint.Visible = recipe ~= nil
		HudText.text(hint, if recipe then table.concat(recipe, ", ") else "")
		local contentW = cols * (cellW :: number) + (cols - 1) * T.RowGap
		renderBody(contentW)
		panel.fit()
	end

	task.spawn(function()
		local words = {}
		for _, key in backBar do
			table.insert(words, word(key))
		end
		for _, m in methods do
			table.insert(words, word(m))
		end
		cellW = ui.widest(words, "Chip")
		panel.setWidth(WorkView.panelWidth(cellW :: number, cols, T))
		local close = ui.rightChip(head, T.Close, ui.widest({ T.Close }, "Chip"), "Rest")
		drinkWord.Size = UDim2.new(1, -close.Size.X.Offset - T.RowGap, 1, 0)
		close.Activated:Connect(function()
			dismissed = true
			panel.frame.Visible = false
			send("Close")
		end)
		render()
	end)

	WorkState.changed:Connect(function()
		render()
	end)
	render()
end

WorkState.configChanged:Connect(start)
start()
