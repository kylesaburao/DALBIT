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
-- a row (brief 61 item 35; the States board, item 157 BC-DJ-21), as WorkView's rules.lockRow says: its heading (JOIN DJ
-- LINE over the hall line chip's lock), then an UNLOCK chip with the MOON price (the Spend button role) whose tap asks
-- first: the question (UNLOCK THE DJ ROLE?), PRICE with the price, CONFIRM with the price (Spend; a tap sends the
-- profile's UnlockRole) and CANCEL. Short of the price (the balance from ProfileState), a BALANCE row and the MOON chip
-- unavailable as NEED n MORE. The pass chip is the pass's own name (DJ PASS) with the Robux price (the Robux button role;
-- a tap sends BuyRobux, Pass, the key; UNAVAILABLE and dimmed while the pass has no Id), and is left out while the
-- profile says Robux purchases are off (ProfileState's canBuy). While a skip's bar runs on the player (the LocalPlayer
-- attribute MixLineNames.Mine.BarEndsAt), the line chip reads BACK IN with its clock (MixLineView.clock), unavailable,
-- redrawn each second until the bar ends. CLOSE shuts it at once and sends (Close, Panel.Work); it stays shut until the
-- server's State has shut it too, so a State already on its way doesn't open it again. While it shows it holds the free
-- mouse (HudModal.shared, under WorkClientNames.Gui.Work; first person and shift-lock otherwise hold it at the centre,
-- over the panel), so CLOSE and the chips take a click and the wheel zooms.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the shift server: the HUD builds
-- itself from the config at once, and the widths of its chips a moment later (HudText.width yields).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.WorkHud. Mirror of
-- studio/player/client/WorkHud.client.luau in the project folder.
local Players = game:GetService("Players")

local WorkNames = require("../DalbitWork/WorkNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local AmountRules = require("./AmountRules")
local HudChips = require("./HudChips")
local HudModal = require("./HudModal")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MixConfig = require("../DalbitMix/MixConfig")
local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLineView = require("../DalbitMix/MixLineView")
local ProfileState = require("./ProfileState")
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
local modal = HudModal.shared()
local MODAL_KEY = WorkClientNames.Gui.Work -- the WORK panel's hold on the free mouse
scope:add(function()
	modal.hold(MODAL_KEY, false)
end)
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

local asking: string? = nil -- the lock whose UNLOCK is asking to confirm
local askedAt = 0 -- os.clock() when it began asking
local renderWork: (view: WorkView.View?) -> ()

-- a lock row's chip as the rules give it, dressed in its button role; a tap that acts runs onTap
local function lockChip(grid: Frame, c: WorkView.LockChip, role: HudNames.ButtonRole, onTap: () -> ())
	local chip, ring = ui.pairChip(grid, 0, c.word, c.state, ui.role(c.look))
	chip.Size = UDim2.fromScale(1, 1)
	chip.Active = c.tap
	HudChips.dress(chip, ring, role, c.look)
	look.place(chip, grid)
	if c.tap then
		look.connect(drawn, chip.Activated:Connect(onTap))
	end
end

-- the confirm in the lock row's place: the question, PRICE and the price, CONFIRM (Spend, with the price) and CANCEL
local function lockConfirm(key: string, c: WorkView.LockConfirm)
	look.note(drawn, ROLE.Primary, c.question)
	look.line(drawn, c.priceLabel, ROLE.Secondary, c.price)
	local grid = ui.grid(drawn, workW :: number, T.WorkColumns)
	if not c.ready then
		-- drawn again once CONFIRM takes a tap
		task.delay(Kit.MoonPanel.ConfirmGuardSeconds - (os.clock() - askedAt), function()
			if asking == key then
				renderWork(state.view())
			end
		end)
	end
	lockChip(
		grid,
		{ word = c.confirm, state = c.price, look = CHIP.Rest, tap = c.ready },
		HudNames.ButtonRole.Spend,
		function()
			asking = nil
			state.profile(ACTION.UnlockRole, key)
			renderWork(state.view())
		end
	)
	local cancel = HudChips.chip(grid, {
		text = c.cancel,
		kind = HudNames.ChipKind.Cancel,
		onActivated = function()
			asking = nil
			renderWork(state.view())
		end,
	})
	look.place(cancel.root, grid)
end

-- a lock's rows, as rules.lockRow gives them (the balance and the Robux policy from the profile)
local function lockRow(view: WorkView.View, row: WorkView.LockRow)
	local profile = ProfileState.view()
	local money: WorkView.LockMoney = {
		balance = if profile ~= nil then profile.balance else nil,
		canBuy = profile == nil or profile.canBuy,
		confirming = asking == row.key,
		askedFor = if asking == row.key then os.clock() - askedAt else nil,
	}
	local m = rules.lockRow(view, row, money, {
		passName = Kit.Store.Passes[row.key].Name,
		price = function(n: number): string
			return MoonRules.price(n, Kit.MoonPanel)
		end,
		robux = function(n: number): string
			return MoonRules.robux(n, Kit.MoonPanel)
		end,
		number = function(n: number): string -- a shortfall (NEED n MORE): a MOON amount, its figure alone in words
			local figure = MoonRules.number(n, Kit.MoonPanel.Thousands)
			return AmountRules.amount(figure, figure)
		end,
		confirm = Kit.MoonPanel.Confirm,
		cancel = Kit.MoonPanel.Cancel,
		guard = Kit.MoonPanel.ConfirmGuardSeconds,
	})
	if m.confirm ~= nil then
		lockConfirm(row.key, m.confirm)
		return
	end
	look.note(drawn, ROLE.Primary, m.heading)
	if m.balance ~= nil then
		look.line(drawn, m.balance.label, ROLE.Secondary, m.balance.value)
	end
	local grid = ui.grid(drawn, workW :: number, T.WorkColumns)
	lockChip(grid, m.unlock, HudNames.ButtonRole.Spend, function()
		asking, askedAt = row.key, os.clock()
		renderWork(state.view())
	end)
	local pass = m.pass
	if pass ~= nil then
		lockChip(grid, pass, HudNames.ButtonRole.Robux, function()
			state.profile(ACTION.BuyRobux, KINDS.Pass, row.key)
		end)
	end
end

-- the clock of a skip's bar on the player (MixLineView.clock), nil when none runs; while one runs the panel is drawn
-- again at the next second
local me = Players.LocalPlayer
local barTick = 0 -- the redraw scheduled last; an older one does nothing
local function barClock(): string?
	local ends = me:GetAttribute(MixLineNames.Mine.BarEndsAt)
	if type(ends) ~= "number" then
		return nil
	end
	local left = ends - workspace:GetServerTimeNow()
	if left <= 0 then
		return nil
	end
	barTick += 1
	local mine = barTick
	task.delay(left - math.floor(left - 1e-3), function()
		if mine == barTick then
			renderWork(state.view())
		end
	end)
	return MixLineView.clock(left)
end

function renderWork(view: WorkView.View?)
	local shown = view ~= nil and view.open and not dismissed and workW ~= nil
	work.frame.Visible = shown
	modal.hold(MODAL_KEY, shown)
	if not shown then
		asking = nil -- a confirm never outlives the panel: it opens again on UNLOCK
		return
	end
	look.clear(drawn)
	local first = true
	for _, g in rules.groups(view, barClock()) do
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
			lockRow(view, row)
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
	for _, w in { config.Open, config.Full, T.JoinLine, T.Locked, T.PassUnavailable, T.Unlock } do
		stateW = math.max(stateW, HudText.width(w, HudText.Size.Chip))
	end
	-- the barred line chip's state at the bar's full length (MixConfig.Vote.BarSeconds)
	stateW = math.max(
		stateW,
		HudText.width(string.format(T.BackIn, MixLineView.clock(MixConfig.Vote.BarSeconds)), HudText.Size.Chip)
	)
	for key, lock in Kit.Profile.RoleLocks do
		stateW = math.max(stateW, HudText.width(Kit.Store.Passes[key].Name, HudText.Size.Chip))
		-- the MOON chip short of the whole price: NEED and the price, the widest shortfall
		local need = string.format(T.NeedMore, MoonRules.number(lock.Moon, Kit.MoonPanel.Thousands))
		wordW = math.max(wordW, HudText.width(need, HudText.Size.Chip))
	end
	for key, lock in Kit.Profile.RoleLocks do
		local passes = Kit.Store.Passes[key]
		for _, w in { MoonRules.price(lock.Moon, Kit.MoonPanel), MoonRules.robux(passes.Robux, Kit.MoonPanel) } do
			stateW = math.max(stateW, HudText.width(AmountRules.plain(w), HudText.Size.Chip))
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
		modal.hold(MODAL_KEY, false)
		state.send(WorkNames.Request.Close, WorkNames.Panel.Work)
	end))
	render()
end)

scope:add(state.changed:Connect(render))
-- the balance and the Robux policy (the lock rows) and a skip's bar (the line chip) redraw the panel
scope:add(ProfileState.changed:Connect(function()
	renderWork(state.view())
end))
scope:add(me:GetAttributeChangedSignal(MixLineNames.Mine.BarEndsAt):Connect(function()
	renderWork(state.view())
end))
render()
