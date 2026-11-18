--!strict
-- The meal summary's rows (brief 74 item 13), a Fusion component the tablet's drawing (TabletDraw) places in the Rows
-- part's box and the meal card (MealCard) under its title: a list of MealSummaryRules' rows, each a label at its left (quiet) and its value at its right
-- (lit), one row tall each (rowHeight, Kit.Display.LabelHeight), gap apart (Kit.Display.RowGap). The label takes a
-- share of the row (LABEL_SHARE) and the value the rest, each cut at its end. In-world text, so FoodWorldText's.
--
--   SummaryRows.Rows(scope, props) -> Frame   cleaned with scope; the caller parents and places it
--       props.rows       { { label, value } } the rows to list (TabletScreen.Row)
--       props.rowHeight  px of one row
--       props.gap        px between rows
-- ModuleScript at ReplicatedStorage.DalbitFood.SummaryRows. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/SummaryRows.luau.
local Fusion = require("../Packages/Fusion")
local FoodWorldText = require("./FoodWorldText")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local TabletScreen = require("./TabletScreen")

type Scope = HudProps.Scope

export type Props = { rows: { TabletScreen.Row }, rowHeight: number, gap: number }

local Children = Fusion.Children
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local LABEL_SHARE = 0.4
local NAME = table.freeze({ Rows = "Rows", Row = "Row", Label = "Label", Value = "Value" })

local function cell(
	scope: Scope,
	name: string,
	text: string,
	role: string,
	align: Enum.TextXAlignment,
	from: number,
	to: number
)
	local label = FoodWorldText.Label(scope, { text = text, size = HudText.Size.Label, role = role, align = align })
	label.Name = name
	label.Position = UDim2.fromScale(from, 0)
	label.Size = UDim2.fromScale(to - from, 1)
	return label
end

local function row(scope: Scope, entry: TabletScreen.Row, order: number, rowHeight: number): Frame
	return scope:New("Frame")({
		Name = NAME.Row,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, rowHeight),
		[Children] = {
			cell(scope, NAME.Label, entry.label, HudText.Role.Secondary, Enum.TextXAlignment.Left, 0, LABEL_SHARE),
			cell(scope, NAME.Value, entry.value, HudText.Role.Primary, Enum.TextXAlignment.Right, LABEL_SHARE, 1),
		},
	}) :: Frame
end

local function Rows(scope: Scope, props: Props): Frame
	local children: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, props.gap),
		}),
	}
	for i, entry in props.rows do
		table.insert(children, row(scope, entry, i, props.rowHeight))
	end
	return scope:New("Frame")({
		Name = NAME.Rows,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		[Children] = children,
	}) :: Frame
end

return table.freeze({ Rows = Rows })
