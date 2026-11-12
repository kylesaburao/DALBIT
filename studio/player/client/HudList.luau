--!strict
-- The house ListRow group (brief 61 items 179, 184 and 189; docs/ui-spec/moonlight-hud/components.md section 4 "ListRow"),
-- a Fusion component: a list of rows, each the list's width and HudListRules.rowHeight tall (ButtonHeight; a fact row
-- ValueRowHeight), HudListRules.gap (RowGap) apart in a scroller padded RowGap so a focus ring is never clipped (a
-- UIListLayout and UIPadding; its canvas HudListRules.canvasHeight). A flush list (HudListRules.flush: no pick row, as
-- the boards draw action and fact rows with no inset) has its scroller reach HudListRules.outset past its parent on
-- every side, so its rows meet the parent's edges and the padding still holds a focus ring. Its maths, tiers and looks
-- are HudListRules' (pure, offline tested). Every row's name fills the room its row leaves it, steps down a tier and
-- then cuts whole words (HudType.Label's fit, HudTypeRules.fit: the one owner of a name's fit; no engine truncation).
--   - A pick row (GIFT TO's players) is pressed whole, with no button inside: ChipPaddingX inside its pill's ends, the
--     name (Tier.Name) at the left and one detail (Tier.Detail) at the right content edge. States: rest, hover
--     (HighlightTransparency), pressed and selected (SelectedFillTransparency; selected adds the lit Led ring inside its
--     edge and all its words at full), focus (the Led ring outside, HudChips.focus) and unavailable (Dim words, no
--     press).
--   - An action row (GOALS) is never pressed itself and has no inset: its name (Tier.Name, at Rest on a row whose action
--     column holds words: HudListRules.nameStrength), then its columns HudListRules.columnGap apart, each the list's
--     HudListRules.columns width: the count (Tier.Count) and the reward Amount right-aligned in theirs, then the action
--     column holding a Row HudButton or META words (DONE) at its right edge. A column of width 0 is left out.
--   - A fact row (STATS, EVENTS) is never pressed and has no inset: its name (Tier.FactName; HudListRules.factStrength,
--     Rest, Full on the Selected row) filling the row, and its number (Tier.FactValue, Full) at the row's right edge,
--     RowGap after.
-- API (HudProps.ListApi):
--   HudList.List(scope, { rows: UsedAs<{ HudTypes.ListRowSpec }>, onPick, columns? }) -> ScrollingFrame   its parent's
--       size (a flush list's reaching outset past it); the rows follow the state in place (a row is drawn anew only when
--       its kind changes, every row when the count does). A press on a pick row calls onPick(index) when
--       HudListRules.picks allows it; the caller owns the rows and sets the picked row Selected. `columns`: the action
--       columns' widths when several lists share them (a GOALS group's sections), else HudListRules.columns over the
--       rows, measured as drawn (HudFontMetrics at each part's tier; an amount by HudAmountRules.width). Cleaned with
--       scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudList. Mirror of studio/player/client/HudList.luau in the project
-- folder.
local AmountRun = require("./Amount")
local ButtonRoles = require("./ButtonRoles")
local Fusion = require("../Packages/Fusion")
local HudAmount = require("./HudAmount")
local HudAmountRules = require("./HudAmountRules")
local HudButton = require("./HudButton")
local HudChips = require("./HudChips")
local HudFontMetrics = require("./HudFontMetrics")
local HudListRules = require("./HudListRules")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")

local peek, Children, OnEvent, OnChange = Fusion.peek, Fusion.Children, Fusion.OnEvent, Fusion.OnChange
local N = HudLook.Name
local Tier, Width = HudListRules.Tier, HudNames.Width
local Interaction = ButtonRoles.Interaction
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local EVENT = table.freeze({ Activated = "Activated" })
local PROP = table.freeze({ GuiState = "GuiState" })
local LAYOUT = table.freeze({ Name = 1, Detail = 2, Count = 2, Value = 2, Amount = 3, Column = 4 })
local WORDS: HudAmountRules.Words = Kit.MoonPanel
local SIZE_SUFFIX = "TextSize" -- a tier's text size name's Kit.Display key (<Size>TextSize)
local FLUSH = 0 -- no inset: an action or fact row has no pill, and a flush list meets its parent's edges
local Z = table.freeze({ Tint = 1, Content = 2 })

-- Kit.Display's row heights and gap (HudListRules.Heights)
local function heights(): HudListRules.Heights
	return {
		ButtonHeight = HudLook.number(N.ButtonHeight),
		ValueRowHeight = HudLook.number(N.ValueRowHeight),
		ListLineHeight = HudLook.number(N.ListLineHeight),
		RowGap = HudLook.number(N.RowGap),
	}
end

-- Kit.Display's widths and gaps an action row's columns read (HudListRules.Widths)
local function widths(): HudListRules.Widths
	return {
		RowActionWidth = HudLook.number(N.RowActionWidth),
		SectionGap = HudLook.number(N.SectionGap),
	}
end

-- a tier's text size, px
local function tierPx(tier: HudNames.Tier): number
	return HudLook.number(HudLook.tier(tier).size .. SIZE_SUFFIX)
end

-- a word's px at a text size, as drawn (HudFontMetrics, in capitals)
local function wordWidth(text: string, px: number): number
	return HudFontMetrics.width(string.upper(text), px)
end

-- the list's measure for its columns (HudListRules.Measure): a count at Tier.Count; an amount as Amount draws it
-- (HudAmountRules.width: the coin and figure while the coin is set)
local MEASURE: HudListRules.Measure = {
	count = function(text: string): number
		return wordWidth(text, tierPx(Tier.Count))
	end,
	amount = function(spec: HudTypes.AmountSpec): number
		return HudAmountRules.width(spec, WORDS, tierPx(spec.tier), AmountRun.iconShown(), wordWidth, Kit.Display)
	end,
}

-- the pointer on a pick row (a record, so the state keeps its type)
type Pointer = { now: ButtonRoles.Interaction }

local INTERACTION: { [Enum.GuiState]: ButtonRoles.Interaction } = {
	[Enum.GuiState.Hover] = Interaction.Hover,
	[Enum.GuiState.Press] = Interaction.Press,
}

-- a row's state now: `fallback` while the list is briefly shorter (the rows are then about to be drawn anew)
local function rowState(
	scope: HudProps.Scope,
	rows: HudProps.UsedAs<{ HudTypes.ListRowSpec }>,
	i: number,
	fallback: HudTypes.ListRowSpec
): Fusion.Computed<HudTypes.ListRowSpec>
	return scope:Computed(function(use): HudTypes.ListRowSpec
		local row = use(rows)[i]
		return if row ~= nil then row else fallback
	end)
end

-- a row's content: `inset` in from each end, its parts in a row `gap` apart, the name filling the rest
local function content(scope: HudProps.Scope, parts: { Fusion.Child }, gap: number, inset: number): Frame
	local kids: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}),
		scope:New("UIPadding")({
			PaddingLeft = UDim.new(0, inset),
			PaddingRight = UDim.new(0, inset),
		}),
	}
	for _, part in parts do
		table.insert(kids, part)
	end
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Z.Content,
		[Children] = kids,
	}) :: Frame
end

-- a text in a row: `pick` its words from the row, at `tier` and the strength `strength` gives; `fit`, one line that
-- steps down a tier before it is cut (HudType.Label's fit)
local function rowText(
	scope: HudProps.Scope,
	row: Fusion.Computed<HudTypes.ListRowSpec>,
	tier: HudNames.Tier,
	pick: (HudTypes.ListRowSpec) -> string?,
	strength: (use: Fusion.Use) -> HudNames.Strength,
	order: number,
	fit: HudProps.TextFit?
): TextLabel
	local first = peek(row)
	local label = HudType.Label(scope, {
		fit = fit,
		spec = scope:Computed(function(use): HudTypes.TextSpec
			local words = pick(use(row))
			return {
				tier = tier,
				strength = strength(use),
				text = if words ~= nil then words else "",
				keep = first.keep,
			}
		end),
	})
	scope:Hydrate(label)({
		LayoutOrder = order,
		Visible = scope:Computed(function(use): boolean
			local words = pick(use(row))
			return words ~= nil and words ~= ""
		end),
	})
	return label
end

-- the name: it fills the row's room left of the other parts, a tier down where its words don't fit there, then cut short
-- at the end
local function nameText(
	scope: HudProps.Scope,
	row: Fusion.Computed<HudTypes.ListRowSpec>,
	strength: (use: Fusion.Use) -> HudNames.Strength,
	tier: HudNames.Tier?
): TextLabel
	local at: HudNames.Tier = if tier ~= nil then tier else Tier.Name
	-- in the room the row leaves it (its laid-out width): a step down a tier before it is cut (item 186.3)
	local label = rowText(scope, row, at, function(r)
		return r.name
	end, strength, LAYOUT.Name, {})
	scope:Hydrate(label)({
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromScale(0, 1),
		[Children] = { scope:New("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }) },
	})
	return label
end

local function pickRow(
	scope: HudProps.Scope,
	props: HudProps.ListProps,
	row: Fusion.Computed<HudTypes.ListRowSpec>,
	i: number
): Instance
	local pointer: Pointer = { now = Interaction.Idle }
	local interaction = scope:Value(pointer)
	local tints: HudListRules.Tints =
		{ hover = HudLook.number(N.HighlightTransparency), press = HudLook.number(N.SelectedFillTransparency) }
	local look = scope:Computed(function(use): HudListRules.RowLook
		return HudListRules.look(use(row).state, use(interaction).now, tints)
	end)
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, root)
	HudLook.corner(root)
	HudChips.focus(root)
	local tint = scope:New("Frame")({
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		ZIndex = Z.Tint,
		BackgroundColor3 = HudLook.color(N.Led),
		BackgroundTransparency = scope:Computed(function(use): number
			return use(look).tint
		end),
	}) :: Frame
	HudLook.corner(tint)
	local ring = HudText.ring(root, HudText.RingRole.Lit)
	scope:Hydrate(ring)({
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Enabled = scope:Computed(function(use): boolean
			return use(look).ring
		end),
	})
	local name = nameText(scope, row, function(use: Fusion.Use): HudNames.Strength
		return use(look).name
	end)
	local detail = rowText(scope, row, Tier.Detail, function(r)
		return r.detail
	end, function(use: Fusion.Use): HudNames.Strength
		return use(look).detail
	end, LAYOUT.Detail)
	local inset = HudLook.number(N.ChipPaddingX) -- a pick row's words in from its pill's round ends
	local kids: { Fusion.Child } = { tint, content(scope, { name, detail }, HudLook.number(N.RowGap), inset) }
	scope:Hydrate(root)({
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.ButtonHeight)),
		[Children] = kids,
		[OnEvent(EVENT.Activated)] = function()
			if HudListRules.picks(peek(props.rows), i) then
				props.onPick(i)
			end
		end,
		[OnChange(PROP.GuiState)] = function(gui: Enum.GuiState)
			local now: ButtonRoles.Interaction? = INTERACTION[gui]
			local next: Pointer = { now = if now ~= nil then now else Interaction.Idle }
			interaction:set(next)
		end,
	})
	return root
end

-- a fixed column `width` wide at `order`, its one part at its right edge; left out at width 0
local function fixedColumn(
	scope: HudProps.Scope,
	width: Fusion.Computed<number>,
	order: number,
	part: Fusion.Child
): Frame
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = order,
		Size = scope:Computed(function(use): UDim2
			return UDim2.new(0, use(width), 1, 0)
		end),
		Visible = scope:Computed(function(use): boolean
			return use(width) > 0
		end),
		[Children] = part,
	}) :: Frame
end

-- a part at its column's right edge, centred down it
local function atRight(inst: GuiObject): GuiObject
	inst.AnchorPoint = Vector2.new(1, 0.5)
	inst.Position = UDim2.fromScale(1, 0.5)
	return inst
end

-- the action column's part: a Row button, or META words at its right edge, drawn anew when the row swaps between them
local function actionPart(scope: HudProps.Scope, row: Fusion.Computed<HudTypes.ListRowSpec>): Fusion.Child
	local shape = scope:Computed(function(use): string
		local r = use(row)
		return if r.action ~= nil then Width.Row elseif r.tag ~= nil then r.tag :: string else ""
	end)
	return scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		use(shape)
		local r = peek(row)
		local action = r.action
		if action ~= nil then
			local spec = inner:Computed(function(use2): HudTypes.ButtonSpec
				local now = use2(row).action
				return if now ~= nil then now else action
			end)
			return atRight(HudButton.Button(inner, { spec = spec, width = Width.Row }))
		end
		local tag = r.tag
		if tag == nil then
			return {}
		end
		return atRight(HudType.Label(inner, { spec = { tier = Tier.Count, text = tag, align = HudNames.Align.Right } }))
	end)
end

-- the reward's Amount, drawn while the row has one
local function amountPart(scope: HudProps.Scope, row: Fusion.Computed<HudTypes.ListRowSpec>): Fusion.Child
	local hasAmount = scope:Computed(function(use): boolean
		return use(row).amount ~= nil
	end)
	return scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		if not use(hasAmount) then
			return {}
		end
		local last: HudTypes.AmountSpec? = nil
		local spec = inner:Computed(function(use2): HudTypes.AmountSpec
			local now = use2(row).amount
			if now ~= nil then
				last = now
				return now
			end
			-- gone: this amount is about to end; it keeps the last it showed
			return last :: HudTypes.AmountSpec
		end)
		return atRight(HudAmount.Amount(inner, { spec = spec }))
	end)
end

local function actionRow(
	scope: HudProps.Scope,
	row: Fusion.Computed<HudTypes.ListRowSpec>,
	i: number,
	columns: Fusion.Computed<HudTypes.ListColumns>
): Instance
	local name = nameText(scope, row, function(use: Fusion.Use): HudNames.Strength
		return HudListRules.nameStrength(use(row))
	end)
	local count = rowText(scope, row, Tier.Count, function(r)
		return r.count
	end, function(_: Fusion.Use): HudNames.Strength
		return HudNames.Strength.Full
	end, 0)
	scope:Hydrate(count)({ TextXAlignment = Enum.TextXAlignment.Right })
	local function width(pick: (HudTypes.ListColumns) -> number): Fusion.Computed<number>
		return scope:Computed(function(use): number
			return pick(use(columns))
		end)
	end
	local parts: { Fusion.Child } = {
		name,
		fixedColumn(
			scope,
			width(function(c)
				return c.count
			end),
			LAYOUT.Count,
			atRight(count)
		),
		fixedColumn(
			scope,
			width(function(c)
				return c.amount
			end),
			LAYOUT.Amount,
			amountPart(scope, row)
		),
		fixedColumn(
			scope,
			width(function(c)
				return c.action
			end),
			LAYOUT.Column,
			actionPart(scope, row)
		),
	}
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.ButtonHeight)),
		[Children] = { content(scope, parts, HudListRules.columnGap(widths()), FLUSH) },
	})
end

-- a fact row: its name filling the room, its number at the right edge; never pressed
local function factRow(scope: HudProps.Scope, row: Fusion.Computed<HudTypes.ListRowSpec>, i: number): Instance
	local name = nameText(scope, row, function(use: Fusion.Use): HudNames.Strength
		return HudListRules.factStrength(use(row))
	end, Tier.FactName)
	local value = rowText(scope, row, Tier.FactValue, function(r)
		return r.value
	end, function(_: Fusion.Use): HudNames.Strength
		return HudNames.Strength.Full
	end, LAYOUT.Value)
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.ValueRowHeight)),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLook.number(N.RowGap)),
			}),
			name,
			value,
		},
	})
end

-- one row, drawn for its kind
local function slot(
	scope: HudProps.Scope,
	props: HudProps.ListProps,
	i: number,
	first: HudTypes.ListRowSpec,
	columns: Fusion.Computed<HudTypes.ListColumns>
): Fusion.Child
	local row = rowState(scope, props.rows, i, first)
	local kind = scope:Computed(function(use): HudListRules.Kind
		return HudListRules.kind(use(row))
	end)
	return scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		local k = use(kind)
		if k == HudListRules.Kind.Action then
			return actionRow(inner, row, i, columns)
		elseif k == HudListRules.Kind.Fact then
			return factRow(inner, row, i)
		end
		return pickRow(inner, props, row, i)
	end)
end

local function List(scope: HudProps.Scope, props: HudProps.ListProps): ScrollingFrame
	local H = heights()
	local gap = HudListRules.gap(H)
	local W = widths()
	local count = scope:Computed(function(use): number
		return #use(props.rows)
	end)
	local shared = props.columns
	local columns = scope:Computed(function(use): HudTypes.ListColumns
		return if shared ~= nil then shared else HudListRules.columns(use(props.rows), MEASURE, W)
	end)
	local rows: Fusion.Child = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		local n = use(count)
		local now = peek(props.rows)
		local made: { Fusion.Child } = {}
		for i = 1, n do
			table.insert(made, slot(inner, props, i, now[i], columns))
		end
		return made
	end)
	local kids: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}),
		scope:New("UIPadding")({
			PaddingTop = UDim.new(0, gap),
			PaddingBottom = UDim.new(0, gap),
			PaddingLeft = UDim.new(0, gap),
			PaddingRight = UDim.new(0, gap),
		}),
		rows,
	}
	-- a flush list's scroller reaches outset past its parent, so its rows meet the parent's edges
	local out = scope:Computed(function(use): number
		return if HudListRules.flush(use(props.rows)) then HudListRules.outset(H) else FLUSH
	end)
	return scope:New("ScrollingFrame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Position = scope:Computed(function(use): UDim2
			return UDim2.fromOffset(-use(out), -use(out))
		end),
		Size = scope:Computed(function(use): UDim2
			return UDim2.new(1, 2 * use(out), 1, 2 * use(out))
		end),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = HudLook.number(N.ScrollBarWidth),
		CanvasSize = scope:Computed(function(use): UDim2
			return UDim2.fromOffset(0, HudListRules.canvasHeight(use(props.rows), H))
		end),
		[Children] = kids,
	}) :: ScrollingFrame
end

local HudList: HudProps.ListApi = table.freeze({ List = List })

return HudList
