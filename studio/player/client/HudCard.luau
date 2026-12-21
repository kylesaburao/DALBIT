--!strict
-- The house Card (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 5 "Card"), a Fusion
-- component: one item in a grid, pressable as a whole. Its looks per state are HudCardRules' (pure, offline tested);
-- Roblox's layout objects place its parts. It never places itself: its grid sets its Position or LayoutOrder.
-- shop(scope, props, compact) lays the picture beside the product name and price.
-- API (HudProps.CardApi):
--   HudCard.Card(scope, props: HudProps.CardProps) -> TextButton   the card, cleaned with scope; you parent it. It
--       follows the spec state (HudTypes.CardSpec) in place:
--       - spec.preview   the preview Instance, filling the room the words leave;
--       - spec.name      VALUE words under the preview (HudType.Label), one line cut short at the end;
--       - spec.amount    an Amount (HudAmount) on the META tier, TightGap under the name;
--       - spec.tag       a META Tag (HudChips.tag) RowGap after the amount;
--       - spec.state     Rest, Selected or Unavailable (HudNames.PickState);
--       - spec.onActivated   run on a press in a state that takes one (Rest, Selected);
--       - props.size     the grid's cell, px at ReferenceHeight, the same for every card (MOON: CardHeight tall).
--       The card is glass at TrackFillTransparency with CornerRadius corners, a RingWidth ring inside its box (the
--       boards' border-box: a grid's gap shows whole between two rings) and RowGap padding;
--       hover lifts its ring, a press tints its face (SelectedFillTransparency), Selected lights its ring, Unavailable
--       dims it and takes no press; gamepad focus is the Led ring outside, its corners concentric with the card's
--       (HudChips.focus with CornerRadius). It has no pending state.
-- Kit values (Kit.Display, through HudLook): Led, CornerRadius, RowGap, TightGap, RingTransparency,
-- RingLitTransparency, RingDisabledTransparency, HoverRingTransparency, TrackFillTransparency,
-- SelectedFillTransparency.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudCard. Mirror of studio/player/client/HudCard.luau in the project
-- folder.
local ButtonRoles = require("./ButtonRoles")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Amount = require("./HudAmountRules")
local AmountRules = require("./AmountRules")
local Run = require("./Amount")
local HudAmount = require("./HudAmount")
local HudCardRules = require("./HudCardRules")
local HudChips = require("./HudChips")
local HudFocus = require("./HudFocus")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")

type Scope = HudProps.Scope
type Spec = HudTypes.CardSpec

local N = HudLook.Name
local Children = Fusion.Children
local peek = Fusion.peek
local Interaction = ButtonRoles.Interaction
local Tier = HudNames.Tier
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Preview = "Preview", Words = "Words", Amount = "Amount" })
local ORDER = table.freeze({ Preview = 1, Words = 2, Name = 1, Amount = 2, Tag = 3 })

local INTERACTION: { [Enum.GuiState]: ButtonRoles.Interaction } = {
	[Enum.GuiState.Hover] = Interaction.Hover,
	[Enum.GuiState.Press] = Interaction.Press,
}

local function tokens(): HudTypes.CardTokens
	return {
		ringRest = HudLook.number(N.RingTransparency),
		ringLit = HudLook.number(N.RingLitTransparency),
		ringDisabled = HudLook.number(N.RingDisabledTransparency),
		hoverRing = HudLook.number(N.HoverRingTransparency),
		face = HudLook.number(N.TrackFillTransparency),
		press = HudLook.number(N.SelectedFillTransparency),
	}
end

-- a list `gap` px apart, top to bottom or left to right, in LayoutOrder
local function list(scope: Scope, direction: Enum.FillDirection, gap: number): Instance
	return scope:New("UIListLayout")({
		FillDirection = direction,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, gap),
	})
end

-- the amount on the META tier at the look's strength, or nil
local function amountState(
	scope: Scope,
	spec: Fusion.StateObject<Spec>,
	look: Fusion.StateObject<HudTypes.CardLook>
): Fusion.StateObject<HudTypes.AmountSpec?>
	return scope:Computed(function(use): HudTypes.AmountSpec?
		local given = use(spec).amount
		if given == nil then
			return nil
		end
		local own = table.clone(given)
		own.tier = Tier.Meta
		own.strength = use(look).amount
		return own
	end)
end

-- the amount and its tag, RowGap apart: each made when it comes, the amount following its number in place
local function amountRow(
	scope: Scope,
	spec: Fusion.StateObject<Spec>,
	look: Fusion.StateObject<HudTypes.CardLook>
): Frame
	local amount = amountState(scope, spec, look)
	local hasAmount = scope:Computed(function(use): boolean
		return use(spec).amount ~= nil
	end)
	local tag = scope:Computed(function(use): string?
		return use(spec).tag
	end)
	local amountKid: Fusion.Child = scope:Computed(function(use, inner: Scope): Fusion.Child
		local first = peek(amount)
		if not use(hasAmount) or first == nil then
			return {}
		end
		local held: HudTypes.AmountSpec = first
		local shown = inner:Computed(function(useInner): HudTypes.AmountSpec
			local now = useInner(amount)
			if now ~= nil then
				held = now
			end
			return held
		end)
		return HudAmount.Amount(inner, { spec = shown })
	end)
	local tagKid: Fusion.Child = scope:Computed(function(use, inner: Scope): Fusion.Child
		local words = use(tag)
		if words == nil then
			return {}
		end
		local made = HudChips.tag(nil, words)
		made.root.LayoutOrder = ORDER.Tag
		table.insert(inner, made.root)
		return made.root
	end)
	local kids: { Fusion.Child } = {
		list(scope, Enum.FillDirection.Horizontal, HudLook.number(N.RowGap)),
		amountKid,
		tagKid,
	}
	return scope:New("Frame")({
		Name = NAME.Amount,
		BackgroundTransparency = CLEAR,
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = ORDER.Amount,
		[Children] = kids,
	}) :: Frame
end

-- the words under the preview: the name, TightGap, then the amount row
local function words(scope: Scope, spec: Fusion.StateObject<Spec>, look: Fusion.StateObject<HudTypes.CardLook>): Frame
	local name = HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = Tier.Value, strength = use(look).name, text = use(spec).name }
		end),
	})
	scope:Hydrate(name)({
		LayoutOrder = ORDER.Name,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromScale(1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return scope:New("Frame")({
		Name = NAME.Words,
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = ORDER.Words,
		[Children] = {
			list(scope, Enum.FillDirection.Vertical, HudLook.number(N.TightGap)),
			name,
			amountRow(scope, spec, look),
		},
	}) :: Frame
end

local function product(scope: Scope, spec: Fusion.StateObject<Spec>, compact: boolean): Frame
	local style = HudLook.screen(compact)
	local gap = style.Gap
	local art = style.Target + (if compact then gap else 3 * gap)
	local x = art + 2 * gap
	local name = HudType.Label(scope, {
		compact = compact,
		fit = {},
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = Tier.Action, text = use(spec).name }
		end),
	})
	name.Position = UDim2.new(0, x, 0.5, -style.Action - gap / 2)
	name.Size = UDim2.new(1, -x - gap, 0, style.Action + gap / 2)
	local price: TextLabel = HudText.new("TextLabel", nil, { pixels = style.Support })
	table.insert(scope, price)
	price.TextXAlignment = Enum.TextXAlignment.Left
	price.Position = UDim2.new(0, x, 0.5, 0)
	price.Size = UDim2.new(1, -x - gap, 0, style.Support + gap)
	scope:Observer(spec):onBind(function()
		local current = peek(spec)
		local amount = current.amount
		local text = current.tag or ""
		local role = HudText.Role.Primary
		if amount ~= nil then
			local figure = Amount.figure(amount.value, Kit.MoonPanel)
			local moon = amount.currency == HudNames.Currency.Moon
			text = if moon
				then AmountRules.amount(figure, string.format(Kit.MoonPanel.AmountAfterFormat, figure))
				else string.format(Kit.MoonPanel.RobuxFormat, figure)
			role = if moon then HudText.Role.Brass else HudText.Role.Robux
		end
		HudText.role(price, role)
		Run.into(price, text, HudType.look(Tier.Meta))
	end)
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromScale(1, 1),
		[Children] = {
			scope:New("Frame")({
				Name = NAME.Preview,
				BackgroundTransparency = CLEAR,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, gap, 0.5, 0),
				Size = UDim2.fromOffset(art, art),
				[Children] = scope:Computed(function(use): Fusion.Child
					return use(spec).preview
				end),
			}),
			name,
			price,
		},
	}) :: Frame
end

local function card(scope: Scope, props: HudProps.CardProps, compact: boolean?): TextButton
	local given = props.spec
	local spec = scope:Computed(function(use): Spec
		return use(given)
	end)
	-- the pointer on the card: the root's GuiState, kept as the two states that paint
	local hovered = scope:Value(false)
	local pressed = scope:Value(false)
	local t = tokens()
	local look = scope:Computed(function(use): HudTypes.CardLook
		local now: ButtonRoles.Interaction = if use(pressed)
			then Interaction.Press
			elseif use(hovered) then Interaction.Hover
			else Interaction.Idle
		return HudCardRules.look(use(spec).state, now, t)
	end)
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, root)
	-- Pointer, pad and keyboard use one binding. Read the current permission
	-- and handler together so an unavailable or replaced card cannot activate.
	table.insert(
		scope,
		HudFocus.bind(root, function()
			if peek(look).presses then
				peek(spec).onActivated()
			end
		end)
	)
	local size = props.size
	local radius = if compact ~= nil then HudLook.screen(compact).ControlRadius else HudLook.number(N.CornerRadius)
	local pad = UDim.new(0, HudLook.number(N.RowGap))
	local children: { Fusion.Child } = { scope:New("UICorner")({ CornerRadius = UDim.new(0, radius) }) }
	if compact ~= nil then
		table.insert(children, product(scope, spec, compact))
	else
		local shownPreview: Fusion.Child = scope:Computed(function(use): Fusion.Child
			return use(spec).preview
		end)
		table.insert(
			children,
			scope:New("UIPadding")({ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad })
		)
		table.insert(children, list(scope, Enum.FillDirection.Vertical, HudLook.number(N.RowGap)))
		table.insert(
			children,
			scope:New("Frame")({
				Name = NAME.Preview,
				BackgroundTransparency = CLEAR,
				Size = UDim2.fromScale(1, 0),
				LayoutOrder = ORDER.Preview,
				[Children] = { scope:New("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }), shownPreview } :: { Fusion.Child },
			})
		)
		table.insert(children, words(scope, spec, look))
	end
	scope:Hydrate(root)({
		Name = script.Name,
		BackgroundColor3 = HudLook.color(N.Led),
		BorderSizePixel = 0,
		Size = scope:Computed(function(use): UDim2
			local v = use(size)
			return UDim2.fromOffset(v.X, v.Y)
		end),
		BackgroundTransparency = scope:Computed(function(use): number
			return use(look).face
		end),
		[Fusion.OnChange("GuiState")] = function(now: Enum.GuiState)
			local over: ButtonRoles.Interaction? = INTERACTION[now]
			hovered:set(over == Interaction.Hover)
			pressed:set(over == Interaction.Press)
		end,
		[Children] = children,
	})
	local ring = HudText.ring(root, HudText.RingRole.Rest)
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	scope:Hydrate(ring)({
		Transparency = scope:Computed(function(use): number
			return use(look).ring
		end),
	})
	HudChips.focus(root, nil, nil, radius)
	return root
end

local HudCard = table.freeze({
	Card = function(scope: Scope, props: HudProps.CardProps): TextButton
		return card(scope, props, nil)
	end,
	shop = function(scope: Scope, props: HudProps.CardProps, compact: boolean): TextButton
		return card(scope, props, compact)
	end,
})

return HudCard
