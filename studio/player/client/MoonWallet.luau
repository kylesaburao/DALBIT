--!strict
-- The approved social board's skyline uses a 280 by 100 drawing grid.
local Props = require("./HudProps")
local Types = require("./HudTypes")
local Look = require("./HudLook")
local Names = require("./HudNames")
local HudText = require("./HudText")
local Metrics = require("./HudFontMetrics")
local Sheet = require("./MoonSheet")
local Tile = require("./MoonHomeTile")
local Wallet = {}
export type Model =
	{ balance: number, figure: string?, mission: Types.ButtonSpec?, progress: number?, nextGoal: string? }
local SKY = Color3.fromHex("263848")
local CITY = Color3.fromHex("172732")
local GOLD = Color3.fromHex("edce95")
local WINDOWS = Color3.fromHex("e3c08b")
local SKYLINE = {
	{ 0, 100, 18, 20 },
	{ 18, 100, 12, 33 },
	{ 30, 100, 19, 14 },
	{ 49, 100, 8, 30 },
	{ 57, 100, 33, 11 },
	{ 90, 100, 18, 32 },
	{ 108, 100, 35, 24 },
	{ 143, 100, 12, 40 },
	{ 155, 100, 46, 21 },
	{ 201, 100, 19, 33 },
	{ 220, 100, 16, 18 },
	{ 236, 100, 16, 41 },
	{ 252, 100, 28, 25 },
	{ 167, 82, 20, 39 },
	{ 173, 43, 8, 16 },
	{ 176, 27, 2, 19 },
}
local function block(
	scope: Props.Scope,
	parent: GuiObject,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number
): Frame
	return scope:New("Frame")({
		Parent = parent,
		BorderSizePixel = 0,
		BackgroundColor3 = color,
		Position = UDim2.fromScale(x / 280, y / 100),
		Size = UDim2.fromScale(w / 280, h / 100),
	}) :: Frame
end
local function hills(scope: Props.Scope, scene: Frame, color: Color3, points: { { number } })
	-- A sloping top strip and a solid skirt under each segment.
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local y = math.max(a[2], b[2])
		block(scope, scene, color, a[1], y - 1, dx, 101 - y)
		for x = a[1], b[1] - 1, 3 do
			local top = a[2] + dy * (x - a[1]) / dx
			block(scope, scene, color, x, top, math.min(3, b[1] - x), y - top + 1)
		end
	end
end
local function skyline(scope: Props.Scope, root: Frame, width: number, bottom: number, compact: boolean)
	local height = math.min(if compact then 84 else 118, math.round(width / 2.15))
	local scene = scope:New("Frame")({
		Parent = root,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -bottom),
		Size = UDim2.fromOffset(width, height),
		ClipsDescendants = true,
	}) :: Frame
	local canvas = scope:New("Frame")({
		Parent = scene,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(height * 2.8, height),
	}) :: Frame
	for _, r in { 47, 46, 41 } do
		local disk = block(scope, canvas, if r == 46 then SKY else GOLD, 208 - r, 55 - r, 2 * r, 2 * r)
		Look.corner(disk)
		if r == 47 then
			disk.BackgroundTransparency = 0.68
		end
	end
	hills(scope, canvas, Color3.fromHex("536776"), {
		{ 0, 86 },
		{ 57, 58 },
		{ 82, 68 },
		{ 117, 51 },
		{ 161, 68 },
		{ 192, 47 },
		{ 213, 62 },
		{ 236, 55 },
		{ 280, 73 },
	})
	hills(
		scope,
		canvas,
		Color3.fromHex("2a3e4e"),
		{ { 0, 74 }, { 45, 91 }, { 131, 64 }, { 186, 77 }, { 230, 68 }, { 280, 84 } }
	)
	for _, v in SKYLINE do
		block(scope, canvas, CITY, v[1], v[2] - v[4], v[3], v[4])
	end
	for _, v in { { 176, 42, 72 }, { 172, 47, 60 }, { 182, 47, 69 }, { 99, 75, 84 }, { 246, 65, 75 } } do
		for y = v[2], v[3] - 1, 6 do
			block(scope, canvas, WINDOWS, v[1], y, 1.5, 3)
		end
	end
	for _, v in { { 15, 113 }, { 120, 198 }, { 232, 263 } } do
		for x = v[1], v[2], 6 do
			block(scope, canvas, WINDOWS, x, 92, 3, 1.5)
		end
	end
end
local function label(parent: GuiObject, words: string, pixels: number, x: number, y: number, w: number): TextLabel
	local text: TextLabel =
		HudText.new("TextLabel", parent, { text = words, pixels = pixels, role = Names.TextRole.Primary :: string })
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Position = UDim2.fromOffset(x, y)
	text.Size = UDim2.fromOffset(w, pixels + 3)
	return text
end
function Wallet.mount(scope: Props.Scope, root: Frame, model: Model, compact: boolean): GuiObject?
	local m = Look.screen(compact)
	local width = root.Size.X.Offset
	local tight = width < 164
	local pad = if tight then m.Gap elseif compact then 12 else 20
	local height = if compact then 82 else 98
	root.BackgroundColor3 = SKY
	root.BackgroundTransparency = 0
	root.BorderSizePixel = 0
	Look.corner(root, 14)
	skyline(scope, root, width, if model.mission then height - 8 else 8, compact)
	local room = width - 2 * pad
	label(root, "BALANCE", m.Meta, pad, pad, room)
	local figure = model.figure or tostring(model.balance)
	local px, fw, unit, stacked = Sheet.figureFit(figure, room, compact, m.Meta, m.Support, m.Name, m.Gap)
	local y = pad + m.Meta + m.Gap
	label(root, figure, px, pad, y, fw)
	label(
		root,
		"MOON",
		m.Support,
		if stacked then pad else pad + fw + m.Gap,
		if stacked then y + px + 1 else y + px - m.Support,
		unit
	)
	local mission = model.mission
	if mission == nil then
		return nil
	end
	local button = Tile.root(scope, mission, 14)
	button.Parent = root
	button.Size = UDim2.new(1, 0, 0, height)
	button.Position = UDim2.new(0, 0, 1, -height)
	button.BackgroundColor3 = CITY
	local inset = if tight then m.Gap elseif compact then 12 else 16
	local usable = width - 2 * inset
	local count = string.match(mission.text or "", "(%d+/%d+)$")
	local summary = if count ~= nil then string.gsub(count, "/", " / ") else ""
	local countPx = if tight then m.Meta else m.Name
	local countW = math.ceil(Metrics.width(summary, countPx)) + 2
	if count ~= nil then
		label(
			button,
			if usable - countW >= Metrics.width("GOALS / TONIGHT", m.Meta) then "GOALS / TONIGHT" else "GOALS",
			m.Meta,
			inset,
			inset,
			usable - countW
		)
		label(button, summary, countPx, width - inset - countW, inset - 2, countW)
	end
	if model.progress ~= nil then
		local line = scope:New("Frame")({
			Parent = button,
			Position = UDim2.fromOffset(inset, inset + m.Name + m.Gap),
			Size = UDim2.fromOffset(usable, 3),
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.fromHex("384852"),
		}) :: Frame
		block(scope, line, GOLD, 0, 0, 280 * math.clamp(model.progress, 0, 1), 100)
	end
	local textY = if count then height - inset - m.Name - 2 else math.floor((height - m.Name) / 2)
	label(button, model.nextGoal or "GOALS", if tight then m.Meta else m.Name, inset, textY, usable - m.Symbol)
	Tile.icon(button, "right", 16, Names.TextRole.Primary).Position = UDim2.fromOffset(width - inset - 16, textY)
	return button
end
return table.freeze(Wallet)
