--!strict
-- Flat directory controls and their 24-unit board silhouettes.
local Shapes = require("./HudIconShapes")
local Edge = require("./EdgeIcons")
local Icons = require("./HudIcons")
local Focus = require("./HudFocus")
local Chips = require("./HudChips")
local Names = require("./HudNames")
local HudText = require("./HudText")
local Look = require("./HudLook")
local Props = require("./HudProps")
local Types = require("./HudTypes")
local Tile = {}
local glyphs: { [string]: Shapes.Glyph } = {
	cart = {
		lines = {
			{ 2, 4, 5, 4 },
			{ 5, 4, 8, 16 },
			{ 8, 16, 19, 16 },
			{ 19, 16, 22, 8 },
			{ 22, 8, 6, 8 },
			{ 9, 20, 10, 20 },
			{
				17,
				20,
				18,
				20,
			},
		},
		rings = {},
		rects = {},
		dots = {},
	},
	clock = { rings = { { 12, 12, 9 } }, lines = { { 12, 6, 12, 12 }, { 12, 12, 16, 14 } }, dots = {}, rects = {} },
	people = {
		rings = { { 10, 8, 4 } },
		lines = {
			{ 2, 20, 3, 17 },
			{ 3, 17, 6, 15 },
			{ 6, 15, 10, 14 },
			{ 10, 14, 14, 15 },
			{ 14, 15, 17, 17 },
			{ 17, 17, 18, 20 },
			{ 17, 5, 19, 6.5 },
			{ 19, 6.5, 19.5, 8 },
			{ 19.5, 8, 19, 9.5 },
			{ 19, 9.5, 17, 11 },
			{ 18, 14, 21, 16 },
			{ 21, 16, 22, 20 },
		},
		rects = {},
		dots = {},
	},
	right = { lines = { { 9, 5, 16, 12 }, { 16, 12, 9, 19 } }, rings = {}, dots = {}, rects = {} },
	[Icons.Name.moon] = Edge.Art[Icons.Name.moon],
}
function Tile.root(scope: Props.Scope, spec: Types.ButtonSpec, radius: number): TextButton
	local button: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, button)
	button.Size = UDim2.fromScale(1, 1)
	button.BorderSizePixel = 0
	Look.corner(button, radius)
	if spec.state == Names.ButtonState.Unavailable then
		button.Selectable = false
	else
		table.insert(scope, Focus.bind(button, spec.onActivated))
		Chips.focus(button, nil, true, radius)
	end
	return button
end
function Tile.icon(root: GuiObject, key: string, size: number, role: string): Frame
	return Icons.new(root, key, { size = size, role = role, glyph = glyphs[key] })
end
function Tile.new(scope: Props.Scope, spec: Types.ButtonSpec, compact: boolean, width: number): TextButton
	local m = Look.screen(compact)
	local root = Tile.root(scope, spec, m.Gap)
	local active = spec.role == Names.Role.Primary
	local role = if active then Names.TextRole.Inverted else Names.TextRole.Primary
	root.BackgroundColor3 = Look.color(Look.Name.Led)
	local function paint()
		root.BackgroundTransparency = if root.GuiState == Enum.GuiState.Press
			then (if active then 0.2 else 0.82)
			elseif active then 0
			elseif root.GuiState == Enum.GuiState.Hover then 0.91
			else 0.974
	end
	table.insert(scope, root:GetPropertyChangedSignal("GuiState"):Connect(paint))
	paint()
	local pad = if compact then m.Gap else m.ControlRadius
	local symbol = if compact then 18 else 20
	local words = spec.text or ""
	local text: TextLabel =
		HudText.new("TextLabel", root, { text = words, pixels = if compact then m.Meta else m.Support, role = role })
	local start = pad
	if spec.icon ~= nil and width < symbol + 3 * pad + 5 * m.Meta then
		local icon = Tile.icon(root, spec.icon, symbol, role)
		icon.Position = UDim2.new(0.5, -symbol / 2, 0.5, -symbol)
		text.Size = UDim2.new(1, 0, 0, m.Meta + 3)
		text.Position = UDim2.new(0, 0, 0.5, 2)
		return root
	end
	if spec.icon ~= nil then
		local icon = Tile.icon(root, spec.icon, symbol, role)
		icon.Position = UDim2.new(0, pad, 0.5, -symbol / 2)
		start += symbol + pad
	end
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Size = UDim2.new(1, -start - pad, 1, 0)
	text.Position = UDim2.fromOffset(start, 0)
	return root
end
return table.freeze(Tile)
