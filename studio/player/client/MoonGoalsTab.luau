--!strict
-- The MOON panel's GOALS tab (brief 61 items 45, 176, 177, 184, 185, 189, 191.6 and 192.1; the accepted Tabs board's
-- GOALS and PhoneGoals), a Fusion tree of the house components: the player's goals as column groups
-- (MoonGoalsGrid.groups: TONIGHT and THIS WEEK first, then FIRST NIGHT and NIGHTS OUT with BRING A FRIEND). Each section
-- is a title row (HudType.Label on HudListRules.Tier.Title, HudListRules.titleHeight tall; its all-done bonus's META
-- words and HudAmount RowGap apart, ending at the group's action column), MoonGoalsGrid.titleGap, then a flush HudList
-- of action rows with no inset (MoonGoalsGrid.rows: the goal's words, its count, its reward Amount, and DONE or a
-- SECONDARY Row SWAP while a TONIGHT goal's swap is left; BRING A FRIEND with INVITE, GoalsInvite) on the group's shared
-- columns (MoonGoalsGrid's Group.columns), sections MoonGoalsGrid.sectionGap apart. Inside a group everything is Roblox
-- layout objects on Kit's sizes.
-- Screen space is MoonTabFit's, from the tab's model, never measured from the drawing: `fit` places the groups in the
-- body's room: wide, side by side as the board's equal columns (1168 px, BlockGap apart); compact, MoonGoalsGrid.Compact's
-- two columns where both groups fit their share, else one column (PhoneGoals, every phone: item 191.6), each group the
-- column's width, SectionGap clear of the body's right (MoonTabFit.clearRoom). It gives the panel its content size (MoonTabs' fit); a group narrower
-- than its words gives way in them (HudList steps a name down a tier, then cuts whole words). Text widths are
-- MoonTabFit.measure's (HudFontMetrics, the engine's own advances) at each part's tier, an amount's HudAmountRules.width
-- (as Amount draws it); a placement other than the one drawn draws the tab again. The tab is drawn from the latest
-- payload (GoalsStore) and again whenever one arrives while it is the tab shown; each drawing's Fusion scope is cleaned
-- when its root goes.
--   MoonGoalsTab.new(store, request, say) -> Tab   the tab: store the goals' payload; request(action, slot?, day?) sends a
--                                  request to the goals server; say a SayOnce.Say
--   tab.render(body, draw)         the render function for MoonTabs.register
--   tab.fit(room) -> MoonTabFit.Fit?   the content size in that room (MoonTabs' fit); nil until a payload arrives
--   MoonGoalsTab.install(store, request, say)   registers a new tab under GoalsNames.Tab with MoonTabs (Content sizing)
-- Kit values: Kit.Display's ButtonHeight, ValueRowHeight, ListLineHeight, RowGap, BlockGap, SectionGap and the amount's
-- metrics; Kit.MoonPanel's RowActionWidth, SectionGap, amount words, Unavailable and the room's sizes
-- (MoonTabFit.RoomTokens).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsTab. Mirror of studio/player/client/MoonGoalsTab.luau in the
-- project folder.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local AmountRun = require("./Amount")
local Fusion = require("../Packages/Fusion")
local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local GoalsInvite = require("./GoalsInvite")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local GoalsRowText = require("./GoalsRowText")
local GoalsStore = require("./GoalsStore")
local HudAmount = require("./HudAmount")
local HudAmountRules = require("./HudAmountRules")
local HudFontMetrics = require("./HudFontMetrics")
local HudList = require("./HudList")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")
local MoonGoalsGrid = require("./MoonGoalsGrid")
local GoalsSheet = require("./GoalsSheet")
local Sheet = require("./MoonSheet")
local Directory = require("./MoonDirectory")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")

type Draw = MoonLook.Draw
type Say = (reason: string, message: string) -> ()
type Request = (action: string, slot: string?, day: number?) -> ()
type Scope = HudProps.Scope
export type Tab = { render: MoonTabs.Render, fit: MoonTabs.Fit }

local MoonGoalsTab = {}

local D, V = Kit.Display, Kit.MoonPanel
local W: MoonGoalsGrid.Words = GoalsConfig.Words
local PART = MoonGoalsGrid.Tier
local Children = Fusion.Children
-- the timed sections, one column group (MoonGoalsGrid.split)
local TIMED = { GoalsNames.Section.Tonight, GoalsNames.Section.Week }
local HEIGHTS: MoonGoalsGrid.Heights = D
local TOKENS: MoonGoalsGrid.Tokens = V
local ROOM = MoonTabFit.roomTokens(V, D)
local MEASURE = MoonTabFit.measure(D)
local SIZE_SUFFIX = "TextSize" -- a tier's text size name's Kit.Display key (<Size>TextSize)
-- an amount's width as Amount draws it (HudAmountRules.width at its tier's size; the coin while its id is set)
local function amountWidth(spec: HudTypes.AmountSpec): number
	local px: number = D[HudType.look(spec.tier).size .. SIZE_SUFFIX]
	return HudAmountRules.width(spec, V, px, AmountRun.iconShown(), function(text: string, at: number): number
		return HudFontMetrics.width(string.upper(text), at)
	end, D)
end
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local CLASS = table.freeze({
	Frame = "Frame",
	List = "UIListLayout",
	Padding = "UIPadding",
	Flex = "UIFlexItem",
})

-- the model in a room: the column groups and their placement
type Model = { groups: { MoonGoalsGrid.Group }, placement: MoonTabFit.Placement }

local function modelOf(sections: { MoonGoalsGrid.Section }, room: MoonTabFit.Room): Model
	local plan: MoonGoalsGrid.Plan = {
		words = W,
		timed = TIMED,
		measure = MEASURE,
		amount = amountWidth,
		T = TOKENS,
		H = HEIGHTS,
	}
	local groups = MoonGoalsGrid.groups(sections, plan)
	local sizes: { MoonTabFit.Size } = {}
	for i, g in groups do
		sizes[i] = { width = g.width, height = g.height }
	end
	local placed = MoonTabFit.clearRoom(room, D.SectionGap)
	return { groups = groups, placement = MoonTabFit.place(sizes, placed, D.BlockGap, MoonGoalsGrid.Compact) }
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
-- then columnGap and its bonus's words and Amount RowGap apart, ending at the action column (`columns`); all in the
-- row's words frame (MoonNames.Gui.SectionWords: MoonHeadings hides it while the row is partly past a scroll edge)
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
	local right = if columns.action > 0 then gap + columns.action else 0
	local kids: { Fusion.Child } = {
		scope:New(CLASS.Padding)({ PaddingRight = UDim.new(0, right) }),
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
		[Children] = {
			clear(scope, { Name = MoonNames.Gui.SectionWords, Size = UDim2.fromScale(1, 1), [Children] = kids }),
		},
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
					clear(scope, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, MoonGoalsGrid.titleGap(HEIGHTS)) }),
					clear(scope, {
						LayoutOrder = 3,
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
			else MoonTabFit.firstRoom(draw.state.mode, draw.state.panelW, draw.state.bodyH, ROOM, draw.state.phone)
		local sections = payload.view.sections
		local m = modelOf(sections, room)
		drawn = MoonTabFit.key(m.placement)
		local scope: Scope = Fusion.scoped(Fusion)
		local function onSwap(slot: string)
			request(GoalsNames.Action.Swap, slot, payload.view.day)
		end
		local function onInvite()
			GoalsInvite.prompt(SocialService, Players.LocalPlayer, say)
		end
		local kids: { Fusion.Child } = {}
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
	local selected = 1
	local offer: GoalsSheet.Offer? = nil
	local function page(back: () -> (), invalidate: () -> ()): Sheet.Page
		local payload = store.get()
		if payload == nil or #payload.view.sections == 0 then
			local unavailable = Sheet.page(GoalsNames.Tab, Directory.Title, back)
			Sheet.grid(unavailable.rows, { Sheet.label(V.Unavailable) }, 1)
			return unavailable
		end
		local function cancel()
			offer = nil
			invalidate()
		end
		local function confirm(chosen: GoalsSheet.Offer)
			local slot, day = GoalsSheet.confirm(chosen, store.get())
			if slot ~= nil then
				request(GoalsNames.Action.Swap, slot, day)
			end
			cancel()
		end
		if offer ~= nil and offer.snapshot == payload then
			return GoalsSheet.review(offer, W.Swap, cancel, confirm)
		end
		offer = nil
		selected = math.min(selected, #payload.view.sections)
		return GoalsSheet.page(payload, selected, W, {
			back = back,
			invite = function()
				GoalsInvite.prompt(SocialService, Players.LocalPlayer, say)
			end,
			review = function(nextOffer)
				offer = nextOffer
				invalidate()
			end,
			select = function(index)
				selected = index
				invalidate()
			end,
		})
	end
	MoonTabs.register(GoalsNames.Tab, tab.render, {
		sizing = MoonLayout.Sizing.Content,
		fit = tab.fit,
		page = page,
		updates = store.changed,
		mission = function()
			return GoalsSheet.summary(store.get(), GoalsNames.Section.Tonight)
		end,
		reset = function()
			offer = nil
		end,
	})
end
return table.freeze(MoonGoalsTab)
