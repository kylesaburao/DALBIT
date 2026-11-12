--!strict
-- The house ListRow group (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 4 "ListRow"), a
-- Fusion component: a list of rows, each the list's width and HudListRules.rowHeight tall (ButtonHeight; a fact row
-- LabelHeight; an action row with no button ListLineHeight), HudListRules.gap apart (none in a list with an action
-- column, else RowGap) in a scroller padded RowGap so a focus ring is never clipped (a UIListLayout and UIPadding; its
-- scroll height HudListRules.listHeight). Its maths and looks are HudListRules' (pure, offline tested). Every row's
-- name fills the room its row leaves it and steps down a tier before it is cut (HudType.Label's fit; item 186.3).
--   - A pick row (GIFT TO's players) is pressed whole, with no button inside: the name VALUE at the left, cut short at
--     the end, and one META detail at the right content edge. States: rest, hover (HighlightTransparency), pressed and
--     selected (SelectedFillTransparency; selected adds the lit Led ring inside its edge and all its words at full),
--     focus (the Led ring outside, HudChips.focus) and unavailable (Dim words, no press).
--   - An action row (GOALS) is never pressed itself: its name (HEADING, the GOALS boards' row words), then a META count
--     and an Amount, then the list's action
--     column (RowActionWidth) holding a Row HudButton or a Tag (DONE), so every row's values end on one right edge. A
--     list with any action row keeps the column on every row.
--   - A fact row (STATS) is never pressed: its name a META label (Rest) filling the row, cut short at the end, and its
--     value on the HEADING tier (Full) at the row's right edge, RowGap after; no inset of its own (it has no pill).
-- API (HudProps.ListApi):
--   HudList.List(scope, { rows: UsedAs<{ HudTypes.ListRowSpec }>, onPick }) -> ScrollingFrame   its parent's size; the
--       rows follow the state in place (a row is drawn anew only when its kind changes, every row when the count
--       does). A press on a pick row calls onPick(index) when HudListRules.picks allows it; the caller owns the rows
--       and sets the picked row Selected. Cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudList. Mirror of studio/player/client/HudList.luau in the project
-- folder.
local ButtonRoles = require("./ButtonRoles")
local Fusion = require("../Packages/Fusion")
local HudAmount = require("./HudAmount")
local HudButton = require("./HudButton")
local HudChips = require("./HudChips")
local HudListRules = require("./HudListRules")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")

local peek, Children, OnEvent, OnChange = Fusion.peek, Fusion.Children, Fusion.OnEvent, Fusion.OnChange
local N = HudLook.Name
local Tier, Width = HudNames.Tier, HudNames.Width
local Interaction = ButtonRoles.Interaction
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local EVENT = table.freeze({ Activated = "Activated" })
local PROP = table.freeze({ GuiState = "GuiState" })
local LAYOUT = table.freeze({ Name = 1, Detail = 2, Count = 2, Value = 2, Amount = 3, Column = 4 })
local Z = table.freeze({ Tint = 1, Content = 2 })

-- Kit.Display's row heights and gap (HudListRules.Heights)
local function heights(): HudListRules.Heights
	return {
		ButtonHeight = HudLook.number(N.ButtonHeight),
		LabelHeight = HudLook.number(N.LabelHeight),
		ListLineHeight = HudLook.number(N.ListLineHeight),
		RowGap = HudLook.number(N.RowGap),
	}
end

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

-- a row's content: ChipPaddingX in from each round end, its parts in a row RowGap apart, the name filling the rest
local function content(scope: HudProps.Scope, parts: { Fusion.Child }): Frame
	local kids: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, HudLook.number(N.RowGap)),
		}),
		scope:New("UIPadding")({
			PaddingLeft = UDim.new(0, HudLook.number(N.ChipPaddingX)),
			PaddingRight = UDim.new(0, HudLook.number(N.ChipPaddingX)),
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
	local at: HudNames.Tier = if tier ~= nil then tier else Tier.Value
	-- in the room the row leaves it (its laid-out width): a step down a tier before it is cut (item 186.3)
	local label = rowText(scope, row, at, function(r)
		return r.name
	end, strength, LAYOUT.Name, {})
	scope:Hydrate(label)({
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromScale(0, 1),
		TextTruncate = Enum.TextTruncate.AtEnd,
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
	local detail = rowText(scope, row, Tier.Meta, function(r)
		return r.detail
	end, function(use: Fusion.Use): HudNames.Strength
		return use(look).detail
	end, LAYOUT.Detail)
	local kids: { Fusion.Child } = { tint, content(scope, { name, detail }) }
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

-- the action column: a Row button, or a Tag at its right edge, drawn anew when the row swaps between them
local function column(scope: HudProps.Scope, row: Fusion.Computed<HudTypes.ListRowSpec>): Frame
	local shape = scope:Computed(function(use): string
		local r = use(row)
		return if r.action ~= nil then Width.Row elseif r.tag ~= nil then r.tag :: string else ""
	end)
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = LAYOUT.Column,
		Size = UDim2.new(0, HudLook.number(N.RowActionWidth), 1, 0),
		[Children] = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
			use(shape)
			local r = peek(row)
			local action = r.action
			if action ~= nil then
				local spec = inner:Computed(function(use2): HudTypes.ButtonSpec
					local now = use2(row).action
					return if now ~= nil then now else action
				end)
				local b = HudButton.Button(inner, { spec = spec, width = Width.Row })
				inner:Hydrate(b)({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5) })
				return b
			end
			local tag = r.tag
			if tag == nil then
				return {}
			end
			local made = HudChips.tag(nil, tag)
			table.insert(inner, made.root)
			made.root.AnchorPoint = Vector2.new(1, 0.5)
			made.root.Position = UDim2.fromScale(1, 0.5)
			return made.root
		end),
	}) :: Frame
end

local function actionRow(
	scope: HudProps.Scope,
	row: Fusion.Computed<HudTypes.ListRowSpec>,
	i: number,
	hasColumn: Fusion.Computed<boolean>
): Instance
	local function full(_: Fusion.Use): HudNames.Strength
		return HudNames.Strength.Full
	end
	local name = nameText(scope, row, full, Tier.Heading)
	local count = rowText(scope, row, Tier.Meta, function(r)
		return r.count
	end, full, LAYOUT.Count)
	local hasAmount = scope:Computed(function(use): boolean
		return use(row).amount ~= nil
	end)
	local amount: Fusion.Child = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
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
		local made = HudAmount.Amount(inner, { spec = spec })
		made.LayoutOrder = LAYOUT.Amount
		return made
	end)
	local col: Fusion.Child = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		return if use(hasColumn) then column(inner, row) else {}
	end)
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = i,
		Size = scope:Computed(function(use): UDim2
			return UDim2.new(1, 0, 0, HudListRules.rowHeight(use(row), heights()))
		end),
		[Children] = { content(scope, { name, count, amount, col }) },
	})
end

-- a fact row: its name a META label filling the room, its value on the HEADING tier at the right edge; never pressed
local function factRow(scope: HudProps.Scope, row: Fusion.Computed<HudTypes.ListRowSpec>, i: number): Instance
	local name = nameText(scope, row, function(_: Fusion.Use): HudNames.Strength
		return HudNames.Strength.Rest
	end, Tier.Meta)
	local value = rowText(scope, row, Tier.Heading, function(r)
		return r.value
	end, function(_: Fusion.Use): HudNames.Strength
		return HudNames.Strength.Full
	end, LAYOUT.Value)
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.LabelHeight)),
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
	hasColumn: Fusion.Computed<boolean>
): Fusion.Child
	local row = rowState(scope, props.rows, i, first)
	local kind = scope:Computed(function(use): HudListRules.Kind
		return HudListRules.kind(use(row))
	end)
	return scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		local k = use(kind)
		if k == HudListRules.Kind.Action then
			return actionRow(inner, row, i, hasColumn)
		elseif k == HudListRules.Kind.Fact then
			return factRow(inner, row, i)
		end
		return pickRow(inner, props, row, i)
	end)
end

local function List(scope: HudProps.Scope, props: HudProps.ListProps): ScrollingFrame
	local gap = HudLook.number(N.RowGap)
	local H = heights()
	local count = scope:Computed(function(use): number
		return #use(props.rows)
	end)
	local hasColumn = scope:Computed(function(use): boolean
		return HudListRules.hasColumn(use(props.rows))
	end)
	local rows: Fusion.Child = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		local n = use(count)
		local now = peek(props.rows)
		local made: { Fusion.Child } = {}
		for i = 1, n do
			table.insert(made, slot(inner, props, i, now[i], hasColumn))
		end
		return made
	end)
	local kids: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = scope:Computed(function(use): UDim
				return UDim.new(0, HudListRules.gap(use(props.rows), H))
			end),
		}),
		scope:New("UIPadding")({
			PaddingTop = UDim.new(0, gap),
			PaddingBottom = UDim.new(0, gap),
			PaddingLeft = UDim.new(0, gap),
			PaddingRight = UDim.new(0, gap),
		}),
		rows,
	}
	return scope:New("ScrollingFrame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = HudLook.number(N.ScrollBarWidth),
		CanvasSize = scope:Computed(function(use): UDim2
			return UDim2.fromOffset(0, HudListRules.listHeight(use(props.rows), H))
		end),
		[Children] = kids,
	}) :: ScrollingFrame
end

local HudList: HudProps.ListApi = table.freeze({ List = List })

return HudList
