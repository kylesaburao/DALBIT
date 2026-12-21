--!strict
-- The house PaneHeader group (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 4
-- "PaneHeader"), a Fusion component: a pane's top row, ButtonHeight tall (so BACK and MORE fit) and its parent's width,
-- its parts in one row RowGap apart (a UIListLayout), in HudPaneHeaderRules.parts' order: a TERTIARY Fit BACK (its words
-- Kit.MoonPanel.Back) when the spec has `back`, the TITLE filling the room left on one line (a UIFlexItem; HudType's
-- fit: a step down to VALUE before it cuts at its end, item 186.3), then a META tag and one TERTIARY Fit trailing
-- button, both ending on the right content edge the stack and right-aligned values share. SectionGap follows it (the
-- container's to place).
-- API (HudProps.PaneHeaderApi):
--   HudPaneHeader.PaneHeader(scope, { spec: UsedAs<HudTypes.HeaderSpec> }) -> Frame   it follows the spec state: words
--       in place, a part made or ended as the spec gains or drops it. A trailing button that isn't Tertiary warns once
--       while it stays so (HudPaneHeaderRules.check). Cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPaneHeader. Mirror of studio/player/client/HudPaneHeader.luau in the
-- project folder.
local Fusion = require("../Packages/Fusion")
local EdgeIcons = require("./EdgeIcons")
local HudIcons = require("./HudIcons")
local HudFontMetrics = require("./HudFontMetrics")
local HudButton = require("./HudButton")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPaneHeaderRules = require("./HudPaneHeaderRules")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local Amount = require("./HudAmountRules")
local AmountRules = require("./AmountRules")
local Run = require("./Amount")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")

local peek, Children = Fusion.peek, Fusion.Children
local N = HudLook.Name
local Part = HudPaneHeaderRules.Part
local Tier, Width, Role = HudNames.Tier, HudNames.Width, HudNames.Role
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local WARN = "DalbitPlayer.HudPaneHeader: "
local BACK: string = Kit.MoonPanel.Back
-- the parts' places in the row, in HudPaneHeaderRules.parts' order
local ORDER = table.freeze({ Back = 1, Title = 2, Tag = 3, Trailing = 4 })

-- whether the spec holds `part` now
local function holds(spec: HudTypes.HeaderSpec, part: HudPaneHeaderRules.Part): boolean
	return table.find(HudPaneHeaderRules.parts(spec), part) ~= nil
end

local function wallet(value: number): string
	local figure = Amount.figure(value, Kit.MoonPanel)
	return AmountRules.amount(figure, string.format(Kit.MoonPanel.AmountAfterFormat, figure))
end
local function back(scope: HudProps.Scope, props: HudProps.HeaderProps, width: HudProps.UsedAs<number>): Instance
	local function press()
		local spec: HudTypes.HeaderSpec = peek(props.spec)
		local go = spec.back
		if go ~= nil then
			go()
		end
	end
	local made = HudButton.Button(scope, {
		spec = scope:Computed(function(use): HudTypes.ButtonSpec
			local spec: HudTypes.HeaderSpec = use(props.spec)
			local text = BACK
			local compact = props.compact
			if compact ~= nil then
				local style = HudLook.screen(use(compact))
				local parent = spec.parent or BACK
				local needed = HudFontMetrics.width("‹  " .. parent, style.Meta) + 2 * HudLook.number(N.ChipPaddingX)
				local reserved = HudFontMetrics.width(spec.title, style.Title) + style.Gap
				if spec.tag ~= nil and spec.tag ~= parent then
					reserved += HudFontMetrics.width(spec.tag, style.Meta) + style.Gap
				end
				if spec.balance ~= nil then
					reserved += HudFontMetrics.width(AmountRules.plain(wallet(spec.balance)), style.Meta) + style.Gap
				end
				if spec.trailing ~= nil then
					reserved += math.max(
						style.Target,
						HudFontMetrics.width(spec.trailing.text or "", style.Meta) + 2 * HudLook.number(N.ChipPaddingX)
					) + style.Gap
				end
				text = HudPaneHeaderRules.breadcrumb(parent, (use(width) :: number) - reserved, needed)
			end
			return { role = Role.Tertiary, text = text, onActivated = press }
		end),
		width = Width.Fit,
		screenCompact = props.compact,
	})
	made.LayoutOrder = ORDER.Back
	return made
end

local function title(scope: HudProps.Scope, props: HudProps.HeaderProps): Instance
	local label = HudType.Label(scope, {
		compact = props.compact,
		spec = scope:Computed(function(use): HudTypes.TextSpec
			local spec: HudTypes.HeaderSpec = use(props.spec)
			return { tier = Tier.Title, text = spec.title }
		end),
		fit = {},
	})
	local accent = props.accent
	if accent ~= nil then
		local function apply()
			HudText.accent(label, accent)
		end
		apply()
		table.insert(scope, label:GetPropertyChangedSignal("TextColor3"):Connect(apply))
	end
	scope:Hydrate(label)({
		LayoutOrder = ORDER.Title,
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromScale(0, 1),
		[Children] = { scope:New("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }) },
	})
	return label
end

local function tag(scope: HudProps.Scope, props: HudProps.HeaderProps): Instance
	local label = HudType.Label(scope, {
		compact = props.compact,
		spec = scope:Computed(function(use): HudTypes.TextSpec
			local spec: HudTypes.HeaderSpec = use(props.spec)
			return {
				tier = Tier.Meta,
				text = if spec.tag ~= nil then spec.tag else "",
				align = HudNames.Align.Right,
			}
		end),
	})
	label.LayoutOrder = ORDER.Tag
	return label
end

local function trailing(scope: HudProps.Scope, props: HudProps.HeaderProps, first: HudTypes.ButtonSpec): Instance
	local made = HudButton.Button(scope, {
		spec = scope:Computed(function(use): HudTypes.ButtonSpec
			local spec: HudTypes.HeaderSpec = use(props.spec)
			return if spec.trailing ~= nil then spec.trailing else first
		end),
		width = Width.Fit,
		screenCompact = props.compact,
	})
	made.LayoutOrder = ORDER.Trailing
	return made
end

-- an optional part, made while the spec holds it
local function optional(
	scope: HudProps.Scope,
	props: HudProps.HeaderProps,
	part: HudPaneHeaderRules.Part,
	make: (inner: HudProps.Scope, spec: HudTypes.HeaderSpec) -> Instance
): Fusion.Child
	local present = scope:Computed(function(use): boolean
		return holds(use(props.spec), part)
	end)
	return scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		if not use(present) then
			return {}
		end
		return make(inner, peek(props.spec))
	end)
end

local function PaneHeader(scope: HudProps.Scope, props: HudProps.HeaderProps): Frame
	local warned: string? = nil -- the rule last warned of, so a spec change that keeps it broken warns no more
	scope:Observer(props.spec):onBind(function()
		local _, reason = HudPaneHeaderRules.check(peek(props.spec))
		if reason ~= nil and reason ~= warned then
			warn(WARN .. reason)
		end
		warned = reason
	end)
	local width = scope:Value(0)
	local compact = props.compact
	local kids: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, HudLook.number(N.RowGap)),
		}),
		optional(scope, props, Part.Back, function(inner)
			return back(inner, props, width)
		end),
		title(scope, props),
		scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
			local spec: HudTypes.HeaderSpec = use(props.spec)
			if spec.icon == nil then
				return {}
			end
			local size = HudLook.screen(if compact ~= nil then use(compact) else false).Symbol
			local box = inner:New("Frame")({
				LayoutOrder = ORDER.Trailing + 1,
				Size = UDim2.fromOffset(size, size),
				BackgroundTransparency = CLEAR,
			}) :: Frame
			HudIcons.new(box, spec.icon, { size = size, glyph = EdgeIcons.Art[spec.icon] })
			return box
		end),
		optional(scope, props, Part.Tag, function(inner)
			return tag(inner, props)
		end),
		scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
			local spec: HudTypes.HeaderSpec = use(props.spec)
			if spec.balance == nil then
				return {}
			end
			local style = HudLook.screen(if compact ~= nil then use(compact) else false)
			local text = wallet(spec.balance)
			local label: TextLabel = HudText.new("TextLabel", nil, { pixels = style.Meta, role = HudText.Role.Brass })
			table.insert(inner, label)
			label.AutomaticSize = Enum.AutomaticSize.XY
			label.Size = UDim2.new()
			label.LayoutOrder = ORDER.Trailing
			Run.into(label, text, HudType.look(Tier.Meta))
			return label
		end),
		optional(scope, props, Part.Trailing, function(inner, spec)
			local first = spec.trailing :: HudTypes.ButtonSpec
			return trailing(inner, props, first)
		end),
	}
	return scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		Size = scope:Computed(function(use): UDim2
			return UDim2.new(
				1,
				0,
				0,
				if compact ~= nil then HudLook.screen(use(compact)).Target else HudLook.number(N.ButtonHeight)
			)
		end),
		[Fusion.OnChange("AbsoluteSize")] = function(size: Vector2)
			width:set(size.X)
		end,
		[Children] = kids,
	}) :: Frame
end

local HudPaneHeader: HudProps.PaneHeaderApi = table.freeze({ PaneHeader = PaneHeader })

return HudPaneHeader
