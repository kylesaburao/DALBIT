--!strict
-- The MOON panel's GOALS tab (brief 61 items 45, 176, 177, 184, 185 and 189; the Tabs board's GOALS and PhoneGoals), a
-- Fusion tree of the house components: the player's goals as column groups (MoonGoalsGrid.groups: TONIGHT and THIS
-- WEEK first, then FIRST NIGHT and NIGHTS OUT with BRING A FRIEND). Each section is a title row (HudType.Label on
-- HudListRules.Tier.Title, HudListRules.titleHeight tall; its all-done bonus's META words and HudAmount RowGap apart,
-- ending at the group's action column) over a HudList of action rows (MoonGoalsGrid.rows: the goal's words, its count,
-- its reward Amount, and DONE or a SECONDARY Row SWAP while a TONIGHT goal's swap is left; BRING A FRIEND with INVITE,
-- GoalsInvite) on the group's shared columns (MoonGoalsGrid's Group.columns), sections MoonGoalsGrid.sectionGap apart.
-- Inside a group everything is Roblox layout objects on Kit's sizes.
-- Screen space is MoonTabFit's, from the tab's model, never measured from the drawing: `fit` places the groups in the
-- body's room (across while they fit, else wrapped). Wide, a line fills the panel's room, its groups BlockGap apart with
-- no divider (the Tabs board's 1168 px GOALS); compact lines fill the width with a divider centred in each gap. It gives
-- the panel its content size (MoonTabs' fit); each group stands in its placed box, and a group narrower than its words
-- gives way in them (HudList steps a name down a tier, then cuts it). Text widths are MoonTabFit.measure's
-- (HudFontMetrics, the engine's own advances) at each part's tier; a placement other than the one drawn draws the tab
-- again. The content takes no lead (MoonTabFit.unled: the board's 12 px, PaneGap, from the edge line). The tab is drawn
-- from the latest payload (GoalsStore) and again whenever one arrives while it is the tab shown; each drawing's Fusion
-- scope is cleaned when its root goes.
--   MoonGoalsTab.new(store, request, say) -> Tab   the tab: store the goals' payload; request(action, slot?) sends a
--                                  request to the goals server; say a SayOnce.Say
--   tab.render(body, draw)         the render function for MoonTabs.register
--   tab.fit(room) -> MoonTabFit.Fit?   the content size in that room (MoonTabs' fit); nil until a payload arrives
--   MoonGoalsTab.install(store, request, say)   registers a new tab under GoalsNames.Tab with MoonTabs (Content sizing)
-- Kit values: Kit.Display's ButtonHeight, ValueRowHeight, ListLineHeight, RowGap and BlockGap; Kit.MoonPanel's RowGap,
-- ChipPaddingX, RowActionWidth, SectionGap, ContentGroupGap, ContentGroupGapMost, amount words, Unavailable and the room's
-- sizes (MoonTabFit.RoomTokens).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsTab. Mirror of studio/player/client/MoonGoalsTab.luau in the
-- project folder.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Fusion = require("../Packages/Fusion")
local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local GoalsInvite = require("./GoalsInvite")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local GoalsRowText = require("./GoalsRowText")
local GoalsStore = require("./GoalsStore")
local HudAmount = require("./HudAmount")
local HudLines = require("./HudLines")
local HudList = require("./HudList")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")
local MoonGoalsGrid = require("./MoonGoalsGrid")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")

type Draw = MoonLook.Draw
type Say = (reason: string, message: string) -> ()
type Request = (action: string, slot: string?) -> ()
type Scope = HudProps.Scope
export type Tab = { render: MoonTabs.Render, fit: MoonTabs.Fit }

local MoonGoalsTab = {}

local D, V = Kit.Display, Kit.MoonPanel
local W: MoonGoalsGrid.Words = GoalsConfig.Words
local PART = MoonGoalsGrid.Tier
local Children = Fusion.Children
-- the timed sections, one column group (MoonGoalsGrid.split)
local TIMED = { GoalsNames.Section.Tonight, GoalsNames.Section.Week }
local GAPS: MoonTabFit.Gaps =
	{ across = V.ContentGroupGap, most = V.ContentGroupGapMost, down = D.BlockGap, fill = D.BlockGap }
local HEIGHTS: MoonGoalsGrid.Heights = D
local TOKENS: MoonGoalsGrid.Tokens = V
local ROOM = MoonTabFit.roomTokens(V, D)
local MEASURE = MoonTabFit.measure(D)
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local CLASS = table.freeze({
	Frame = "Frame",
	List = "UIListLayout",
	Padding = "UIPadding",
	Flex = "UIFlexItem",
})
-- a row's or heading's inset from its group's edges: the list's RowGap padding and the row's ChipPaddingX
local INSET = V.RowGap + V.ChipPaddingX

-- the model in a room: the column groups and their placement
type Model = { groups: { MoonGoalsGrid.Group }, placement: MoonTabFit.Placement }

local function modelOf(sections: { MoonGoalsGrid.Section }, room: MoonTabFit.Room): Model
	local plan: MoonGoalsGrid.Plan = {
		words = W,
		timed = TIMED,
		amounts = V,
		measure = MEASURE,
		T = TOKENS,
		H = HEIGHTS,
	}
	local groups = MoonGoalsGrid.groups(sections, plan)
	local sizes: { MoonTabFit.Size } = {}
	for i, g in groups do
		sizes[i] = { width = g.width, height = g.height }
	end
	return { groups = groups, placement = MoonTabFit.place(sizes, MoonTabFit.unled(room), GAPS) }
end

local function clear(scope: Scope, props: { [any]: any }): Frame
	props.BackgroundTransparency = CLEAR
	props.BorderSizePixel = 0
	return scope:New(CLASS.Frame)(props) :: Frame
end

local function list(scope: Scope, across: boolean, gap: number): Instance
	return scope:New(CLASS.List)({
		FillDirection = if across then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if across then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		Padding = UDim.new(0, gap),
	})
end

-- a section's title row: its words filling the left (HudType.Label's fit: a tier down, then cut, never past their box),
-- then columnGap and its bonus's words and Amount RowGap apart, ending at the action column (`columns`)
local function heading(
	scope: Scope,
	section: MoonGoalsGrid.Section,
	columns: HudTypes.ListColumns,
	order: number
): Frame
	local gap = HudListRules.columnGap(TOKENS)
	local words = HudType.Label(scope, { spec = { tier = PART.Heading, text = section.words }, fit = {} })
	scope:Hydrate(words)({
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 1),
		[Children] = { scope:New(CLASS.Flex)({ FlexMode = Enum.UIFlexMode.Fill }) },
	})
	local right = INSET + (if columns.action > 0 then gap + columns.action else 0)
	local kids: { Fusion.Child } = {
		scope:New(CLASS.Padding)({ PaddingLeft = UDim.new(0, INSET), PaddingRight = UDim.new(0, right) }),
		list(scope, true, gap),
		words,
	}
	local bonusWords, bonus = GoalsRowText.bonusWords(W, section), GoalsRowText.bonus(section)
	if bonusWords ~= nil and bonus ~= nil then
		local label =
			HudType.Label(scope, { spec = { tier = PART.Bonus, strength = HudNames.Strength.Rest, text = bonusWords } })
		label.LayoutOrder = 1
		local amount = HudAmount.Amount(scope, { spec = bonus })
		amount.LayoutOrder = 2
		table.insert(
			kids,
			clear(scope, {
				LayoutOrder = 2,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				[Children] = { list(scope, true, D.RowGap), label, amount },
			})
		)
	end
	return clear(scope, {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, HudListRules.titleHeight(HEIGHTS)),
		[Children] = kids,
	})
end

-- the rows with their presses: SWAP requests the swap of its goal's slot, INVITE prompts the invite
local function pressed(
	section: MoonGoalsGrid.Section,
	rows: { HudTypes.ListRowSpec },
	onSwap: (slot: string) -> (),
	onInvite: () -> ()
): { HudTypes.ListRowSpec }
	local out: { HudTypes.ListRowSpec } = {}
	for r, row in rows do
		local spec = table.clone(row)
		local action = row.action
		if action ~= nil then
			local press = table.clone(action)
			local goal = section.rows[r]
			local slot = if goal ~= nil then goal.slot else nil
			press.onActivated = if slot ~= nil
				then function()
					onSwap(slot)
				end
				else onInvite
			spec.action = press
		end
		out[r] = spec
	end
	return out
end

-- the spacer between two sections (MoonGoalsGrid.sectionGap)
local function sectionGap(scope: Scope, order: number): Frame
	return clear(scope, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, MoonGoalsGrid.sectionGap(HEIGHTS)) })
end

local function group(
	scope: Scope,
	sections: { MoonGoalsGrid.Section },
	g: MoonGoalsGrid.Group,
	box: MoonTabFit.Box,
	onSwap: (slot: string) -> (),
	onInvite: () -> ()
): Frame
	local kids: { Fusion.Child } = { list(scope, false, 0) }
	for k, i in g.sections do
		if k > 1 then
			table.insert(kids, sectionGap(scope, 2 * k - 1))
		end
		local section = sections[i]
		local rows = pressed(section, g.rows[k], onSwap, onInvite)
		local rowsList = HudList.List(scope, {
			rows = rows,
			onPick = function() end, -- action rows only: none is pressed whole
			columns = g.columns,
		})
		table.insert(
			kids,
			clear(scope, {
				LayoutOrder = 2 * k,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				[Children] = {
					list(scope, false, 0),
					heading(scope, section, g.columns, 1),
					clear(scope, {
						LayoutOrder = 2,
						Size = UDim2.new(1, 0, 0, HudListRules.listHeight(rows, HEIGHTS)),
						[Children] = { rowsList },
					}),
				},
			})
		)
	end
	return clear(scope, {
		Position = UDim2.fromOffset(box.x, box.y),
		Size = UDim2.fromOffset(box.width, box.height),
		[Children] = kids,
	})
end

local function dividers(scope: Scope, p: MoonTabFit.Placement): { Fusion.Child }
	local out: { Fusion.Child } = {}
	for _, d in p.dividers do
		local rule = HudLines.rule(nil, { vertical = true, length = d.height })
		table.insert(scope, rule)
		rule.AnchorPoint, rule.Position = Vector2.new(0.5, 0), UDim2.fromOffset(d.x, d.y)
		table.insert(out, rule)
	end
	return out
end

function MoonGoalsTab.new(store: GoalsStore.Store, request: Request, say: Say): Tab
	local laid: MoonTabFit.Room? = nil -- the room the panel last laid GOALS out in
	local drawn: string? = nil -- the placement last drawn (MoonTabFit.key)
	local shownDraw: Draw? = nil -- the draw GOALS was last drawn with

	local function redraw()
		local d = shownDraw
		if d ~= nil and d.state.shown == GoalsNames.Tab then
			d.render()
		end
	end

	local function fit(room: MoonTabFit.Room): MoonTabFit.Fit?
		local payload = store.get()
		if payload == nil then
			return nil
		end
		laid = room
		local m = modelOf(payload.view.sections, room)
		if drawn ~= nil and drawn ~= MoonTabFit.key(m.placement) then
			drawn = nil
			task.defer(redraw)
		end
		return MoonTabFit.content(m.placement, room)
	end

	local function render(b: Frame, draw: Draw)
		shownDraw = draw
		draw.look.connect(b, store.changed:Connect(redraw))
		local payload = store.get()
		if payload == nil then
			draw.look.note(b, HudText.Role.Disabled, V.Unavailable)
			return
		end
		-- not laid out in this mode yet: drawn in the panel's last body, then again once the panel lays it out
		local last = laid
		local room: MoonTabFit.Room = if last ~= nil and last.mode == draw.mode
			then last
			else MoonTabFit.firstRoom(draw.state.mode, draw.state.panelW, draw.state.bodyH, ROOM)
		local sections = payload.view.sections
		local m = modelOf(sections, room)
		drawn = MoonTabFit.key(m.placement)
		local scope: Scope = Fusion.scoped(Fusion)
		local function onSwap(slot: string)
			request(GoalsNames.Action.Swap, slot)
		end
		local function onInvite()
			GoalsInvite.prompt(SocialService, Players.LocalPlayer, say)
		end
		local kids: { Fusion.Child } = dividers(scope, m.placement)
		for i, g in m.groups do
			table.insert(kids, group(scope, sections, g, m.placement.boxes[i], onSwap, onInvite))
		end
		local root = clear(scope, {
			Size = UDim2.fromOffset(m.placement.width, m.placement.height),
			[Children] = kids,
		})
		-- the drawing's scope ends with its root (the connection is the scope's, cleaned with it)
		table.insert(
			scope,
			root.Destroying:Connect(function()
				Fusion.doCleanup(scope)
			end)
		)
		draw.look.place(root, b)
	end

	return { render = render, fit = fit }
end

function MoonGoalsTab.install(store: GoalsStore.Store, request: Request, say: Say)
	local tab = MoonGoalsTab.new(store, request, say)
	MoonTabs.register(GoalsNames.Tab, tab.render, { sizing = MoonLayout.Sizing.Content, fit = tab.fit })
end

return table.freeze(MoonGoalsTab)
