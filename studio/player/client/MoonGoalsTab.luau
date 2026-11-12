--!strict
-- The MOON panel's GOALS tab (brief 61 item 45; BC-MOON-3; the Tabs board's GOALS and PhoneGoals): the player's goals in
-- the panel's own look (MoonLook): FIRST NIGHT while unfinished, TONIGHT, THIS WEEK and NIGHTS OUT, each a heading (its
-- all-done bonus at the right) over its rows, the sections of a column group an edge line apart. Two column groups side
-- by side (MoonGoalsGrid.split: TONIGHT and THIS WEEK in the second), ContentGroupGap apart with the divider between
-- (MoonContentView.divider), wide and wherever a compact panel's room holds them (MoonGoalsGrid.sideBySide: the native
-- 1115 x 658); else one (a phone, PhoneGoals). The columns' words are measured (HudText.width, which yields: measured
-- once each, a moment after the first drawing, which estimates them and is drawn again with them while GOALS shows).
-- Each group is a grid (MoonGoalsGrid.columns): the goal's words, its
-- count and its MOON right-aligned in their own columns (GoalsRowText), and the action column at the right: DONE on the
-- TAG tier at its right edge for a finished goal, or SWAP (a SECONDARY at rest) while a TONIGHT goal's swap is left.
-- Last in the first group, a BRING A FRIEND row with INVITE (a SECONDARY at rest; GoalsInvite; no reward). The tab is
-- drawn from the latest payload (GoalsStore) and again whenever one arrives while it is the tab shown.
--   MoonGoalsTab.render(store, request, say) -> (body, draw) -> ()   the render function for MoonTabs.register: store the
--                                  goals' payload; request(action, slot?) sends a request to the goals server; say a
--                                  SayOnce.Say
--   MoonGoalsTab.install(store, request, say)   registers it under GoalsNames.Tab with MoonTabs
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsTab. Mirror of studio/player/client/MoonGoalsTab.luau in the
-- project folder.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local AmountRules = require("./AmountRules")
local GoalsInvite = require("./GoalsInvite")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local GoalsRowText = require("./GoalsRowText")
local GoalsStore = require("./GoalsStore")
local HudLayout = require("./HudLayout")
local HudText = require("./HudText")
local MoonContentView = require("./MoonContentView")
local MoonGoalsGrid = require("./MoonGoalsGrid")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local MoonTabs = require("./MoonTabs")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw
type Look = MoonLook.Look
type Say = (reason: string, message: string) -> ()

local MoonGoalsTab = {}

local W = GoalsConfig.Words
local ACT, LOOK = MoonRules.Act, MoonRules.Look
local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local SECTION = GoalsNames.Section
-- the timed sections, the second column group's (MoonGoalsGrid.split)
local TIMED = { SECTION.Tonight, SECTION.Week }
local CLEAR = 1
local RIGHT_MIDDLE = Vector2.new(1, 0.5)

local function clearFrame(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	return f
end

-- what a group draws: its sections, and BRING A FRIEND last in the first group
type GroupPlan = { sections: { GoalsStore.Section }, invite: boolean }

-- a text's width at the Label size the grid's words take (HudLayout's estimate; a reward's MOON amount by its words,
-- never narrower than its coin and figure)
local function measurer(draw: Draw): (text: string) -> number
	local D = draw.D
	return function(text: string): number
		return HudLayout.estimateWidth(AmountRules.plain(text), D.LabelTextSize, D.TextAdvanceEstimate)
	end
end

-- the grid's words' widths: measured (HudText.width, a MOON amount by its words) once each, measurer's estimate until
-- then; `missing` collects the texts not measured yet
type Widths = { measured: { [string]: number }, missing: { [string]: boolean } }

local function widthOf(draw: Draw, widths: Widths): (text: string) -> number
	local estimate = measurer(draw)
	return function(text: string): number
		local w = widths.measured[text]
		if w ~= nil then
			return w
		end
		widths.missing[text] = true
		return estimate(text)
	end
end

local function columnsOf(draw: Draw, plan: GroupPlan, widths: Widths): MoonGoalsGrid.Columns
	local lines: { MoonGoalsGrid.Line } = {}
	local headings: { MoonGoalsGrid.Heading } = {}
	for _, section in plan.sections do
		table.insert(headings, { words = section.words, bonus = GoalsRowText.bonus(W, section) })
		for _, row in section.rows do
			table.insert(lines, {
				words = row.words,
				count = GoalsRowText.count(W, row),
				reward = GoalsRowText.points(W, row),
				action = if row.done then W.Done elseif row.swap == true then W.Swap else nil,
			})
		end
	end
	if plan.invite then
		table.insert(lines, { words = W.InviteRow, action = W.Invite })
	end
	return MoonGoalsGrid.columns(lines, headings, widthOf(draw, widths), draw.V)
end

-- words in a cell `w` wide at `x` in row f, centred down it, at the cell's left or right
local function cellText(
	look: Look,
	f: Frame,
	text: string,
	x: number,
	w: number,
	right: boolean,
	strength: MoonType.Strength
)
	local t = look.text(nil, TIER.Value, text, { strength = strength })
	t.AutomaticSize = Enum.AutomaticSize.None
	t.Size = UDim2.new(0, w, 1, 0)
	t.TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Position = UDim2.fromOffset(x, 0)
	t.Parent = f
end

-- the action column's chip (SWAP, INVITE) at the row's right end, the column's width
local function actionChip(look: Look, f: Frame, words: string, c: MoonGoalsGrid.Columns, onTap: () -> ())
	look.action(f, { act = ACT.None, text = words, look = LOOK.Rest }, onTap, c.action)
end

-- one goal's row: its words, count and MOON in their columns, and its action
local function drawRow(
	look: Look,
	draw: Draw,
	g: Frame,
	c: MoonGoalsGrid.Columns,
	row: GoalsStore.Row,
	onSwap: (slot: string) -> ()
)
	local chip = not row.done and row.swap == true and row.slot ~= nil
	local f = look.row(g, MoonGoalsGrid.rowHeight({ words = row.words, chip = chip }, draw.V))
	local strength: MoonType.Strength = if row.done then STRENGTH.Full else STRENGTH.Rest
	cellText(look, f, row.words, c.x.words, c.words, false, strength)
	cellText(look, f, GoalsRowText.count(W, row), c.x.count, c.count, true, strength)
	cellText(look, f, GoalsRowText.points(W, row), c.x.reward, c.reward, true, strength)
	if row.done then
		local done = look.text(f, TIER.Tag, W.Done)
		done.AnchorPoint, done.Position = RIGHT_MIDDLE, UDim2.fromScale(1, 0.5)
	elseif row.swap == true and row.slot ~= nil then
		local slot = row.slot
		actionChip(look, f, W.Swap, c, function()
			onSwap(slot)
		end)
	end
end

local function drawInvite(look: Look, draw: Draw, g: Frame, c: MoonGoalsGrid.Columns, say: Say)
	local f = look.row(g, MoonGoalsGrid.rowHeight({ words = W.InviteRow, chip = true }, draw.V))
	cellText(look, f, W.InviteRow, c.x.words, c.words, false, STRENGTH.Rest)
	actionChip(look, f, W.Invite, c, function()
		GoalsInvite.prompt(SocialService, Players.LocalPlayer, say)
	end)
end

-- a section's heading: its words on the TITLE tier, its bonus on the TAG tier at the group's right edge, RowGap over
-- its first row
local function heading(look: Look, g: Frame, section: GoalsStore.Section)
	local f = look.row(g, look.labelH + look.rowGap)
	local words = look.text(f, TIER.Title, section.words)
	words.AnchorPoint, words.Position = Vector2.new(0, 0), UDim2.fromScale(0, 0)
	local bonus = GoalsRowText.bonus(W, section)
	if bonus ~= nil then
		local tag = look.text(f, TIER.Tag, bonus)
		tag.AnchorPoint, tag.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	end
end

local function drawGroup(
	look: Look,
	draw: Draw,
	parent: Frame,
	plan: GroupPlan,
	c: MoonGoalsGrid.Columns,
	onSwap: (slot: string) -> (),
	say: Say
)
	local g = clearFrame()
	g.Size = UDim2.fromOffset(c.width, 0)
	g.AutomaticSize = Enum.AutomaticSize.Y
	look.list(g, 0)
	for i, section in plan.sections do
		if i > 1 then
			look.rule(g)
		end
		heading(look, g, section)
		for _, row in section.rows do
			drawRow(look, draw, g, c, row, onSwap)
		end
	end
	if plan.invite then
		drawInvite(look, draw, g, c, say)
	end
	look.place(g, parent)
end

-- the column groups' plans and grids: two side by side where they fit (wide, or the compact panel's room), else one
local function groupsOf(
	draw: Draw,
	sections: { GoalsStore.Section },
	widths: Widths
): { { plan: GroupPlan, columns: MoonGoalsGrid.Columns } }
	local ids: { string } = {}
	for _, section in sections do
		table.insert(ids, section.id)
	end
	local function build(wide: boolean): { { plan: GroupPlan, columns: MoonGoalsGrid.Columns } }
		local out = {}
		for i, indices in MoonGoalsGrid.split(ids, wide, TIMED) do
			local plan: GroupPlan = { sections = {}, invite = i == 1 }
			for _, index in indices do
				table.insert(plan.sections, sections[index])
			end
			table.insert(out, { plan = plan, columns = columnsOf(draw, plan, widths) })
		end
		return out
	end
	local two = build(true)
	if draw.mode == nil or draw.mode == MoonLayout.Mode.Wide then
		return two
	end
	local across: { number } = {}
	for _, g in two do
		table.insert(across, g.columns.width)
	end
	local room = draw.state.panelW - 2 * draw.V.CompactPadding
	return if MoonGoalsGrid.sideBySide(across, room, draw.V.ContentGroupGap) then two else build(false)
end

function MoonGoalsTab.render(store: GoalsStore.Store, request: (action: string, slot: string?) -> (), say: Say)
	-- the words' widths for this tab's life, and whether a measuring of the missing ones is under way
	local widths: Widths = { measured = {}, missing = {} }
	local measuring = false
	-- the texts drawn on estimates measured (HudText.width yields), then GOALS drawn again with them while it shows
	local function measureMissing(draw: Draw)
		if measuring or next(widths.missing) == nil then
			return
		end
		measuring = true
		local texts: { string } = {}
		for text in widths.missing do
			table.insert(texts, text)
		end
		table.clear(widths.missing)
		task.spawn(function()
			for _, text in texts do
				widths.measured[text] = HudText.width(AmountRules.plain(text), HudText.Size.Label)
			end
			measuring = false
			if draw.state.shown == GoalsNames.Tab then
				draw.render()
			end
		end)
	end
	return function(b: Frame, draw: Draw)
		local look = draw.look
		look.connect(
			b,
			store.changed:Connect(function()
				if draw.state.shown == GoalsNames.Tab then
					draw.render()
				end
			end)
		)
		local payload = store.get()
		if payload == nil then
			look.note(b, HudText.Role.Disabled, draw.V.Unavailable)
			return
		end
		local root = clearFrame()
		root.Size = UDim2.new()
		root.AutomaticSize = Enum.AutomaticSize.XY
		local across = look.list(root, 0, true)
		across.VerticalAlignment = Enum.VerticalAlignment.Top
		across.ItemLineAlignment = Enum.ItemLineAlignment.Stretch -- the divider as tall as the groups (MoonContentView)
		look.place(root, b)
		local function onSwap(slot: string)
			request(GoalsNames.Action.Swap, slot)
		end
		for i, g in groupsOf(draw, payload.view.sections, widths) do
			if i > 1 then
				MoonContentView.divider(look, root, draw.V)
			end
			drawGroup(look, draw, root, g.plan, g.columns, onSwap, say)
		end
		measureMissing(draw)
	end
end

function MoonGoalsTab.install(store: GoalsStore.Store, request: (action: string, slot: string?) -> (), say: Say)
	MoonTabs.register(GoalsNames.Tab, MoonGoalsTab.render(store, request, say))
end

return table.freeze(MoonGoalsTab)
