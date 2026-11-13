--!strict
-- The MOON item pane's Fusion tree (brief 61 items 170, 175 to 177, 179 and 184; the item states of the approved boards
-- docs/detail-notes/61/moon-ui Shop, PhoneItem, PhoneShort and Tablet; docs/ui-spec/moonlight-hud/components.md
-- section 6 "the MOON item pane"): one HudPane composed only of the house components, driven by one state object, the
-- pane's MoonItemPaneView.View. It builds no control of its own:
--   - header: HudPaneHeader (the TITLE, the slot word or @username as its tag, BACK on the compact pane);
--   - preview slot (the body): a frame on the pane's opaque backing (MoonItemPaneRules.Backing, CornerRadius corners,
--     its ring inside its box) the caller mounts the item's preview and its views' track into, GIFT TO's
--     HudList of pick rows (or, nobody to gift to, a HudNotice in its place) or a moment's queue as a HudList, one shown
--     at a time by the view's body kind;
--   - price: HudPriceBlock (absent for an item with no price);
--   - stack: HudActionStack, Kit.MoonPanel.ItemStackSlots rows, each button pressing its act through props.press.
-- The pane's height and the preview's are MoonItemPaneRules' (pure, offline tested in
-- studio/player/tests/moon_item_pane.luau), the same in every state; the slots stand in HudPane's layout objects.
-- API:
--   MoonItemPane.new(scope, props) -> ItemPane   the pane under `scope` (it ends with the scope's cleanup):
--       props.layout   Tall (its own glass plate, PaneWidth wide: the wide panel's pane lane) or Compact (the compact
--                      panel's body: nested, its parent's width)
--       props.view     a Fusion state object of the view (MoonItemPaneView.view's); every part follows it in place
--       props.press(act, target?)   a stack button pressed (MoonPaneRules.Act; SEND's or a row's target)
--       props.pick(userId)          a GIFT TO row pressed
--       props.back                  the compact pane's BACK (nil: none)
--     The ItemPane: root (place it with its Position and AnchorPoint), preview (the frame the item's preview mounts
--     into), focus(view) -> GuiObject? (the button or row the view's focus names, for the gamepad) and back() ->
--     GuiObject? (the header's BACK).
-- Kit values: Kit.MoonPanel's ItemPreviewHeight and ItemStackSlots; Kit.Display's spacing through MoonItemPaneRules,
-- CornerRadius and the tiers' text sizes.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonItemPane. Mirror of studio/player/client/MoonItemPane.luau in the
-- project folder.
local Fusion = require("../Packages/Fusion")
local HudActionStack = require("./HudActionStack")
local HudList = require("./HudList")
local HudNames = require("./HudNames")
local HudNotice = require("./HudNotice")
local HudPane = require("./HudPane")
local HudPaneHeader = require("./HudPaneHeader")
local HudPriceBlock = require("./HudPriceBlock")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")
local MoonItemPaneRules = require("./MoonItemPaneRules")
local MoonItemPaneView = require("./MoonItemPaneView")
local MoonPaneRules = require("./MoonPaneRules")

local peek, Children = Fusion.peek, Fusion.Children
local D, V = Kit.Display, Kit.MoonPanel
local RowKind, MetaKind, BodyKind = MoonItemPaneView.RowKind, MoonItemPaneView.MetaKind, MoonItemPaneView.BodyKind
local Layout, Tier = HudNames.PaneLayout, HudNames.Tier
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Preview = "Preview", Body = "Body" })
-- the tiers' text sizes, px: Kit.Display's Tier<Name>Size's <Size>TextSize
local SIZE = table.freeze({ Prefix = "Tier", Suffix = "Size", Px = "TextSize" })

export type Props = {
	layout: HudNames.PaneLayout,
	view: Fusion.UsedAs<MoonItemPaneView.View>,
	press: (act: MoonPaneRules.Act, target: number?) -> (),
	pick: (userId: number) -> (),
	back: (() -> ())?,
}

export type ItemPane = {
	root: Frame,
	preview: Frame,
	focus: (view: MoonItemPaneView.View) -> GuiObject?,
	back: () -> GuiObject?,
}

local function tierPx(tier: HudNames.Tier): number
	return D[D[SIZE.Prefix .. tier .. SIZE.Suffix] .. SIZE.Px]
end
local PX: MoonItemPaneRules.TierPx =
	{ title = tierPx(Tier.Title), value = tierPx(Tier.Value), meta = tierPx(Tier.Meta) }

local MoonItemPane = {}

-- ---------------------------------------------------------------- the view as the components' specs

local function buttonSpec(b: MoonItemPaneView.Button, press: (MoonPaneRules.Act, number?) -> ()): HudTypes.ButtonSpec
	return {
		role = b.role,
		main = b.main,
		text = b.text,
		price = b.price,
		state = b.state,
		onActivated = function()
			press(b.act, b.target)
		end,
	}
end

local function stackRows(v: MoonItemPaneView.View, press: (MoonPaneRules.Act, number?) -> ()): { HudTypes.StackRow }
	local rows: { HudTypes.StackRow } = {}
	for _, r in v.stack do
		if r.kind == RowKind.One and r.button ~= nil then
			table.insert(rows, { kind = "One", button = buttonSpec(r.button, press) })
		elseif r.kind == RowKind.Pair and r.keep ~= nil and r.commit ~= nil then
			table.insert(
				rows,
				{ kind = "Pair", keep = buttonSpec(r.keep, press), commit = buttonSpec(r.commit, press) }
			)
		elseif r.notice ~= nil then
			table.insert(rows, { kind = "Notice", notice = r.notice })
		end
	end
	return rows
end

-- the PriceBlock's META line, kind for kind
local function metaSpec(m: MoonItemPaneView.Meta?): HudTypes.PriceMeta?
	if m == nil then
		return nil
	end
	local a = m.amount
	if a == nil then
		return { kind = "Status", text = m.word }
	elseif m.kind == MetaKind.Left then
		return { kind = "Left", amount = a }
	elseif m.kind == MetaKind.Need then
		return { kind = "Need", amount = a }
	elseif m.kind == MetaKind.Have then
		return { kind = "Have", amount = a }
	end
	return { kind = "Becomes", amount = a }
end

local function headerSpec(v: MoonItemPaneView.View, back: (() -> ())?): HudTypes.HeaderSpec
	return { title = v.header.title, tag = v.header.tag, back = back }
end

local function listRows(v: MoonItemPaneView.View): { HudTypes.ListRowSpec }
	local rows: { HudTypes.ListRowSpec } = {}
	for _, r in (if v.body.rows ~= nil then v.body.rows else {}) :: { MoonItemPaneView.ListRow } do
		table.insert(rows, { name = r.name, detail = r.detail, keep = HudText.Keep.Typed, state = r.state })
	end
	return rows
end

-- ---------------------------------------------------------------- the tree

local function clear(scope: HudProps.Scope, name: string, height: number, kids: { Fusion.Child }): Frame
	return scope:New("Frame")({
		Name = name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height),
		[Children] = kids,
	}) :: Frame
end

-- the GuiObjects that take a press under `root`, top to bottom and left to right
local function pressables(root: Instance): { GuiObject }
	local out: { GuiObject } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible then
			table.insert(out, d)
		end
	end
	table.sort(out, function(a: GuiObject, b: GuiObject): boolean
		local pa, pb = a.AbsolutePosition, b.AbsolutePosition
		return if pa.Y ~= pb.Y then pa.Y < pb.Y else pa.X < pb.X
	end)
	return out
end

function MoonItemPane.new(scope: HudProps.Scope, props: Props): ItemPane
	local view = props.view
	local blocks = MoonItemPaneRules.blocks(props.layout, MoonItemPaneRules.width(props.layout, 0, D), PX, D, V)
	local bodyH = blocks.body.height
	local kind = scope:Computed(function(use): MoonItemPaneView.BodyKind
		return use(view).body.kind
	end)
	local function shownWhen(want: MoonItemPaneView.BodyKind, also: ((MoonItemPaneView.View) -> boolean)?)
		return scope:Computed(function(use): boolean
			return use(kind) == want and (also == nil or also(use(view)))
		end)
	end
	local preview = clear(scope, NAME.Preview, bodyH, {})
	scope:Hydrate(preview)({ Visible = shownWhen(BodyKind.Preview), ClipsDescendants = true })
	local listRowsState = scope:Computed(function(use): { HudTypes.ListRowSpec }
		return listRows(use(view))
	end)
	local list = HudList.List(scope, {
		rows = listRowsState,
		onPick = function(index: number)
			local rows = peek(view).body.rows
			if rows ~= nil and rows[index] ~= nil then
				props.pick(rows[index].id)
			end
		end,
	})
	scope:Hydrate(list)({
		Visible = scope:Computed(function(use): boolean
			local k = use(kind)
			return (k == BodyKind.List and use(view).body.empty == nil) or k == BodyKind.Queue
		end),
	})
	local empty = HudNotice.Notice(scope, {
		spec = scope:Computed(function(use): HudTypes.NoticeSpec
			local e = use(view).body.empty
			return if e ~= nil then e else { kind = HudNames.NoticeKind.Info, text = "" }
		end),
	})
	scope:Hydrate(empty)({
		Visible = shownWhen(BodyKind.List, function(v: MoonItemPaneView.View): boolean
			return v.body.empty ~= nil
		end),
	})
	local body = clear(scope, NAME.Body, bodyH, {
		preview,
		list,
		empty,
		scope:New("UICorner")({ CornerRadius = UDim.new(0, D.CornerRadius) }),
	})
	-- its ring inside its box, as the boards' border draws it: the box's bottom stands flush with a scroller's edge (the
	-- compact panel's body, PhoneItem's 86 + 212) and nothing of the ring falls past it to be clipped
	HudText.plate(body, MoonItemPaneRules.Backing).BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local hasPrice = scope:Computed(function(use): boolean
		return use(view).price ~= nil
	end)
	local price: Fusion.Child = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		if not use(hasPrice) then
			return {}
		end
		return HudPriceBlock.PriceBlock(inner, {
			spec = inner:Computed(function(use2): HudTypes.PriceSpec
				local p = use2(view).price
				return if p ~= nil then { price = p.price, meta = metaSpec(p.meta) } else {}
			end),
		})
	end)
	local header = HudPaneHeader.PaneHeader(scope, {
		spec = scope:Computed(function(use): HudTypes.HeaderSpec
			return headerSpec(use(view), props.back)
		end),
	})
	local stack = HudActionStack.ActionStack(scope, {
		slots = V.ItemStackSlots,
		rows = scope:Computed(function(use): { HudTypes.StackRow }
			return stackRows(use(view), props.press)
		end),
	})
	local compact = props.layout == Layout.Compact
	local root = HudPane.Pane(scope, {
		layout = props.layout,
		height = MoonItemPaneRules.height(props.layout, PX, D, V),
		nested = compact,
		header = header,
		preview = body,
		price = price,
		stack = stack,
	})

	local function focus(v: MoonItemPaneView.View): GuiObject?
		local f = v.focus
		if f == nil then
			return nil
		end
		if f.row ~= nil then
			return pressables(list)[f.row]
		end
		local at = 0
		for i, b in MoonItemPaneView.buttons(v) do
			if b.act == f.act and b.target == f.target then
				at = i
				break
			end
		end
		return pressables(stack)[at]
	end

	local function back(): GuiObject?
		return if compact and props.back ~= nil then pressables(header)[1] else nil
	end

	return { root = root, preview = preview, focus = focus, back = back }
end

return table.freeze(MoonItemPane)
