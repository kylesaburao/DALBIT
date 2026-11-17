--!strict
-- The player sky car's phone readout pill (brief 69 items 18 and 28; the boards docs/ui-spec/player-sky-car/Pilot.dc.html
-- phone frames, Parts section 3), a Fusion component made only of house parts: one fully round glass plate (HudText.plate)
-- ButtonHeight tall and as wide as its row, the row's parts SectionGap apart with SectionGap inside each end:
--   the state word's slot (a pilot's), as wide as its widest word so the readout never moves, a hairline rule, SPEED and
--   its value, HEIGHT and its value (a label and its value RowGap apart; while a clearance is found its line stands
--   under them, TightGap down, at the left, the two lines centred in the pill). A passenger's pill has no state slot or rule.
--   SkyCarReadoutPill.Pill(scope, props) -> Frame   the pill, cleaned with scope; the caller places it
--       props.state       the state word (a state), or nil for a passenger's pill
--       props.stateWidth  the state slot's width, px at ReferenceHeight (SkyCarPilotHudLayout.stateWidth)
--       props.speed, props.height   the two values' words (states)
--       props.clearance   the clearance line's words (a state), under HEIGHT's row; "" hides it (it takes no room)
--       props.labels      { speed: string, height: string } the facts' labels
-- Kit values (Kit.Display through HudLook, Kit.SkyCar.Screen): ButtonHeight, SectionGap, RowGap, TightGap, Hairline,
-- LabelHeight, Led, and Screen.DividerTransparency.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarReadoutPill. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarReadoutPill.luau.
local Fusion = require("../Packages/Fusion")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local HudType = require("../DalbitPlayer/HudType")
local HudTypes = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")

type Scope = HudProps.Scope
type UsedAs<T> = HudProps.UsedAs<T>

export type Props = {
	state: UsedAs<string>?,
	stateWidth: number,
	speed: UsedAs<string>,
	height: UsedAs<string>,
	clearance: UsedAs<string>,
	labels: { speed: string, height: string },
}

local N = HudLook.Name
local Children = Fusion.Children
local Tier, Align = HudNames.Tier, HudNames.Align
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Pill = "Pill", State = "State", Rule = "Rule", Fact = "Fact", Column = "Column" })

local function text(scope: Scope, tier: HudNames.Tier, words: UsedAs<string>, align: HudNames.Align?): TextLabel
	return HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = tier, text = use(words), align = align }
		end),
	})
end

-- a row of parts laid left to right, centred across, `gap` apart
local function row(scope: Scope, name: string, gap: number, parts: { Instance }): Frame
	local list: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, gap),
		}),
	}
	for _, part in parts do
		table.insert(list, part)
	end
	return scope:New("Frame")({
		Name = name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		[Children] = list,
	}) :: Frame
end

local function fact(scope: Scope, label: string, value: UsedAs<string>): Frame
	local parts: { Instance } = { text(scope, Tier.Meta, label), text(scope, Tier.Value, value, Align.Right) }
	return row(scope, NAME.Fact, HudLook.number(N.RowGap), parts)
end

-- HEIGHT's column: its fact over the clearance line (a hidden line takes no room), TightGap apart, at the left
local function column(scope: Scope, label: string, value: UsedAs<string>, note: UsedAs<string>): Frame
	local line = text(scope, Tier.Meta, note)
	scope:Hydrate(line)({
		Visible = scope:Computed(function(use): boolean
			return #use(note) > 0
		end),
	})
	local parts: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			Padding = UDim.new(0, HudLook.number(N.TightGap)),
		}),
		fact(scope, label, value),
		line,
	}
	return scope:New("Frame")({
		Name = NAME.Column,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		[Children] = parts,
	}) :: Frame
end

local function Pill(scope: Scope, props: Props): Frame
	local section = HudLook.number(N.SectionGap)
	local parts: { Instance } = {}
	local state = props.state
	if state ~= nil then
		local word = text(scope, Tier.Heading, state)
		-- the slot keeps its widest word's width: the word stands at its left
		local slot = scope:New("Frame")({
			Name = NAME.State,
			BackgroundTransparency = CLEAR,
			BorderSizePixel = 0,
			Size = UDim2.new(0, props.stateWidth, 1, 0),
			[Children] = { word },
		}) :: Frame
		scope:Hydrate(word)({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
		local rule = scope:New("Frame")({
			Name = NAME.Rule,
			BackgroundColor3 = HudLook.color(N.Led),
			BackgroundTransparency = Kit.SkyCar.Screen.DividerTransparency,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(HudLook.number(N.Hairline), HudLook.number(N.LabelHeight)),
		}) :: Frame
		table.insert(parts, slot)
		table.insert(parts, rule)
	end
	table.insert(parts, fact(scope, props.labels.speed, props.speed))
	table.insert(parts, column(scope, props.labels.height, props.height, props.clearance))
	local children: { Fusion.Child } = {
		scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, section),
		}),
		scope:New("UIPadding")({ PaddingLeft = UDim.new(0, section), PaddingRight = UDim.new(0, section) }),
	}
	for _, part in parts do
		table.insert(children, part)
	end
	local pill = scope:New("Frame")({
		Name = NAME.Pill,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, HudLook.number(N.ButtonHeight)),
		[Children] = children,
	}) :: Frame
	HudText.plate(pill, HudText.PlateRole.Panel)
	return pill
end

return table.freeze({ Pill = Pill })
