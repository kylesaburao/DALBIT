--!strict
-- Glass, segmented ring and whole-level dots. The controller supplies
-- Kit.Food.Tipsy.Indicator geometry, animated opacity and motion policy.
local Fusion = require("../Packages/Fusion")
local Rules = require("./TipsyIndicatorRules")
local Props = require("./HudProps")
local Icons = require("./HudIcons")
local Look = require("./HudLook")
local HudText = require("./HudText")
local Names = require("./HudNames")
local View = {}
local CENTER = Vector2.new(0.5, 0.5)
export type Input = {
	sizes: Rules.Sizes,
	segments: number,
	level: Props.UsedAs<number>,
	amount: Props.UsedAs<number>,
	fade: Props.UsedAs<number>,
	bright: Props.UsedAs<boolean>,
}
local function paint(scope: Props.Scope, piece: Frame, lit: Props.UsedAs<boolean>, off: string)
	scope:Observer(lit):onBind(function()
		piece.BackgroundColor3, piece.BackgroundTransparency =
			Look.textLook(if Fusion.peek(lit) then HudText.Role.Primary else off)
	end)
	Look.corner(piece)
end
function View.mount(scope: Props.Scope, input: Input): CanvasGroup
	local sizes = input.sizes
	local layout = Rules.layout(sizes)
	local root = scope:New("CanvasGroup")({
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(layout.width, layout.height),
		GroupTransparency = input.fade,
	}) :: CanvasGroup
	local glass = Icons.new(root, Icons.Name.glass, { size = Names.IconSize.S, role = HudText.Role.Secondary })
	glass.AnchorPoint = CENTER
	glass.Position = UDim2.fromOffset(layout.centreX, layout.centreY)
	scope:Observer(input.bright):onBind(function()
		Icons.tint(glass, if Fusion.peek(input.bright) then HudText.Role.Primary else HudText.Role.Secondary)
	end)
	local count = scope:Computed(function(use)
		return Rules.lit(use(input.amount), input.segments)
	end)
	for i = 1, input.segments do
		local x, y, length, angle = Rules.segment(i, input.segments, layout.radius, sizes.stroke)
		local bar = scope:New("Frame")({
			Parent = root,
			AnchorPoint = CENTER,
			Rotation = angle,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(layout.centreX + x, layout.centreY + y),
			Size = UDim2.fromOffset(length, sizes.stroke),
			Visible = scope:Computed(function(use)
				return i <= use(count)
			end),
		}) :: Frame
		paint(scope, bar, input.bright, HudText.Role.Secondary)
	end
	for i, x in layout.dotX do
		local dot = scope:New("Frame")({
			Parent = root,
			AnchorPoint = CENTER,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, layout.dotsY),
			Size = UDim2.fromOffset(sizes.dot, sizes.dot),
		}) :: Frame
		paint(
			scope,
			dot,
			scope:Computed(function(use)
				return Rules.dotLit(i, use(input.level))
			end),
			HudText.Role.Disabled
		)
	end
	return root
end
return table.freeze(View)
