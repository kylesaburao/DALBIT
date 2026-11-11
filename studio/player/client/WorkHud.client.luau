--!strict
-- The WORK panel, the ON SHIFT pill, the job card, the PASS card and the station prompts (6c-design.md decisions 5, 7
-- to 10 and 14), on each client, for every player. Everything it shows is the player's State from the shift server
-- (WorkState, the one listener), and every word is WorkConfig.Client's or a menu item's name (MenuData); the rules are
-- WorkView's. The pieces: WorkPills (ON SHIFT and the line), WorkCard (the job and PASS card, hidden while the job's
-- offers are all a work tool's: rules.cardShown), WorkPrompts (the untargeted stations and the clock's words); this script
-- is the WORK panel and the wiring.
-- The WORK panel (a time clock's CLOCK IN prompt opens it: the State's open). One black-glass panel at the screen's
-- centre: WORK and a CLOSE chip, then the groups in Client.Groups' order, each its word over a grid of WorkColumns
-- chips, each chip its word at the left and OPEN, FULL or JOIN DJ LINE at the right. An OPEN chip is at rest and a tap clocks in
-- (WorkNames.Request.ClockIn, chip); on shift a tap on another OPEN chip clocks out and in there (ClockOut, then
-- ClockIn, chip); a JOIN DJ LINE chip (the hall's while a DJ line holds it) is at rest and a tap sends ClockIn alone, from any
-- shift (the server puts the player in the line); a FULL chip is dimmed and takes no tap; a chip the player's roles don't
-- open (a role lock) reads LOCKED, dimmed; the chip on shift is lit. After the groups, each lock covering a locked chip has
-- a row (brief 61 item 35): its pass's name, then an UNLOCK chip with the MOON price (the Spend button role; a tap sends
-- the profile's UnlockRole) and a PASS chip with the Robux price (the Robux button role; a tap sends BuyRobux, Pass, the
-- key; UNAVAILABLE and dimmed while the pass has no Id). CLOSE shuts it at once and sends (Close, Panel.Work); it stays
-- shut until the server's State has shut it too, so a State already on its way doesn't open it again.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the shift server: the HUD builds
-- itself from the config at once, and the widths of its chips a moment later (HudText.width yields).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.WorkHud. Mirror of
-- studio/player/client/WorkHud.client.luau in the project folder.
local Players = game:GetService("Players")

local WorkNames = require("../DalbitWork/WorkNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonRules = require("./MoonRules")
local WorkCard = require("./WorkCard")
local WorkClientNames = require("./WorkClientNames")
local WorkGoal = require("./WorkGoal")
local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local WorkPills = require("./WorkPills")
local WorkPrompts = require("./WorkPrompts")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")
local WorkView = require("./WorkView")

local state = WorkState.get()
local T, rules = state.T, state.rules
local scope = Scope.new()
local ui = WorkUi.new(T, scope)
local look = ui.look
local gui = ui.gui(WorkClientNames.Gui.Work)
local chipH: number = T.ChipHeight
local ROLE, LEFT = HudText.Role, Enum.TextXAlignment.Left
local TAP = WorkClientNames.Tap
local ACTION, KINDS, CHIP = Kit.Profile.Actions, Kit.Store.Kinds, HudNames.State

local pills = WorkPills.new(ui, state, gui, scope)
local goalName, goalIdName = WorkGoal.attribute(GoalsNames), WorkGoal.idAttribute(GoalsNames)
local readGoal: () -> ()
do
	local me = Players.LocalPlayer
	local warned = false
	local function rolesOf(id: string): { string }?
		local def = GoalsConfig.Tonight[id]
		if def == nil then
			if not warned then
				warned = true
				warn(
					"WorkHud: the work goal id "
						.. id
						.. " is in no GoalsConfig.Tonight def: it is not shown on the ON SHIFT pill"
				)
			end
			return nil
		end
		return def.roles or {}
	end
	function readGoal()
		local view = state.view()
		local chip = if view ~= nil and view.shift ~= nil then view.shift.chip else nil
		pills.goal(WorkGoal.shown(me:GetAttribute(goalName), me:GetAttribute(goalIdName), rolesOf, chip))
	end
	scope:add(me:GetAttributeChangedSignal(goalName):Connect(readGoal))
	scope:add(me:GetAttributeChangedSignal(goalIdName):Connect(readGoal))
	readGoal()
end
local card = WorkCard.new(ui, gui, state)
local prompts = WorkPrompts.new(state, scope)

-- ---------------------------------------------------------------- the WORK panel
local work = ui.panel(gui, WorkClientNames.Panel.Work, WorkClientNames.Side.Centre)
local workHead = look.row(work.header, chipH)
local workTitle = HudText.new("TextLabel", workHead, { text = T.Title, size = HudText.Size.Title, role = ROLE.Primary })
workTitle.Size = UDim2.fromScale(1, 1)
workTitle.TextXAlignment = LEFT
local workW: number? = nil -- the chips' width, once measured
local dismissed = false -- CLOSE tapped: shut until the State shuts it too
local drawn = look.box(work.body, 0) -- the groups, emptied on each draw

-- a chip with its word at the left and its state at the right
local function stateChip(parent: Instance, c: WorkView.GroupChip)
	local role = ui.role(c.look)
	local b, ring = ui.pairChip(parent, 0, c.word, c.state, role)
	b.Size = UDim2.fromScale(1, 1)
	b.Active = c.tap ~= nil
	ui.chipState(b, ring, c.look)
	look.place(b, parent)
	if c.tap ~= nil then
		look.connect(
			drawn,
			b.Activated:Connect(function()
				if c.tap == TAP.Switch then
					state.send(WorkNames.Request.ClockOut)
				end
				state.send(WorkNames.Request.ClockIn, c.id)
			end)
		)
	end
end

-- a lock's row: its pass's name over the UNLOCK chip (MOON) and the PASS chip (Robux)
local function lockRow(row: WorkView.LockRow)
	local pass = Kit.Store.Passes[row.key]
	look.note(drawn, ROLE.Primary, pass.Name)
	local grid = ui.grid(drawn, workW :: number, T.WorkColumns)
	local unlock, unlockRing =
		ui.pairChip(grid, 0, T.Unlock, MoonRules.price(row.moon, Kit.MoonPanel), ui.role(CHIP.Rest))
	unlock.Size = UDim2.fromScale(1, 1)
	HudChips.dress(unlock, unlockRing, HudNames.ButtonRole.Spend, CHIP.Rest)
	look.place(unlock, grid)
	look.connect(
		drawn,
		unlock.Activated:Connect(function()
			state.profile(ACTION.UnlockRole, row.key)
		end)
	)
	local passLook: HudNames.State = if row.pass then CHIP.Rest else CHIP.Unavailable
	local passState = if row.pass then MoonRules.robux(row.robux, Kit.MoonPanel) else T.PassUnavailable
	local buy, buyRing = ui.pairChip(grid, 0, T.PassWord, passState, ui.role(passLook))
	buy.Size = UDim2.fromScale(1, 1)
	buy.Active = row.pass
	HudChips.dress(buy, buyRing, HudNames.ButtonRole.Robux, passLook)
	look.place(buy, grid)
	if row.pass then
		look.connect(
			drawn,
			buy.Activated:Connect(function()
				state.profile(ACTION.BuyRobux, KINDS.Pass, row.key)
			end)
		)
	end
end

local function renderWork(view: WorkView.View?)
	local shown = view ~= nil and view.open and not dismissed and workW ~= nil
	work.frame.Visible = shown
	if not shown then
		return
	end
	look.clear(drawn)
	local first = true
	for _, g in rules.groups(view) do
		if not first then
			look.rule(drawn)
		end
		first = false
		look.note(drawn, ROLE.Primary, g.word)
		local grid = ui.grid(drawn, workW :: number, T.WorkColumns)
		for _, c in g.chips do
			stateChip(grid, c)
		end
	end
	if view ~= nil then
		for _, row in view.locks do
			look.rule(drawn)
			lockRow(row)
		end
	end
	work.fit()
end

-- ---------------------------------------------------------------- the State
local lastLine: string? = nil
local function render()
	local view = state.view()
	if view ~= nil and not view.open then
		dismissed = false
	end
	renderWork(view)
	readGoal()
	pills.shift(rules.shiftWord(view))
	card.render(if rules.cardShown(view) then view else nil)
	prompts.render(view)
	local now = rules.line(view)
	local fresh = rules.lineNew(lastLine, now)
	lastLine = now
	if fresh ~= nil then
		pills.line(fresh)
	end
end

-- the widths, then the CLOSE chip and the first render
task.spawn(function()
	local config = state.config
	local wordW, stateW = 0, 0
	for _, c in config.Chips do
		wordW = math.max(wordW, HudText.width(c.word, HudText.Size.Chip))
	end
	for _, w in { config.Open, config.Full, T.JoinLine, T.Locked, T.PassUnavailable, T.Unlock, T.PassWord } do
		stateW = math.max(stateW, HudText.width(w, HudText.Size.Chip))
	end
	for key, lock in Kit.Profile.RoleLocks do
		local passes = Kit.Store.Passes[key]
		for _, w in { MoonRules.price(lock.Moon, Kit.MoonPanel), MoonRules.robux(passes.Robux, Kit.MoonPanel) } do
			stateW = math.max(stateW, HudText.width(w, HudText.Size.Chip))
		end
	end
	local cell = MoonRules.chipWidth(wordW + T.ChipPaddingX + stateW, T) -- a word, a gap and a state, as wide as each
	workW = cell
	local steps: { string } = {}
	for _, word in config.Cook.Words do
		table.insert(steps, word)
	end
	local dishes: { string } = { T.PassEmpty }
	for _, name in state.dishes do
		table.insert(dishes, name)
	end
	for _, word in config.ClassWords do
		table.insert(dishes, word)
	end
	-- a ticket chip holds its dish and its table side by side
	card.setWidths(ui.widest(steps), ui.widest(dishes) + ui.widest({ T.TableSample }), ui.widest({ T.Call }))
	work.setWidth(rules.panelWidth(cell, T.WorkColumns))
	local close = look.rightChip(workHead, T.Close, ui.widest({ T.Close }), HudText.RingRole.Rest)
	scope:add(close.Activated:Connect(function()
		dismissed = true
		work.frame.Visible = false
		state.send(WorkNames.Request.Close, WorkNames.Panel.Work)
	end))
	render()
end)

scope:add(state.changed:Connect(render))
render()
