--!strict
-- Content cells on a transit sheet. Target and gap are device pixels at both
-- densities. Individual screens supply the controls and the live text.
local Fusion = require("../Packages/Fusion")
local Button = require("../DalbitPlayer/HudButton")
local Names = require("../DalbitPlayer/HudNames")
local Props = require("../DalbitPlayer/HudProps")
local Type = require("../DalbitPlayer/HudType")
local Types = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")
local Layout = require("./TravelLayout")
local Parts = {}
type Scope = Props.Scope
local D = Kit.Display
local GAP = D.ScreenGap
local TARGET = D.ScreenTarget
Parts.Pitch = TARGET + GAP

function Parts.cell(scope: Scope, parent: GuiObject, y: number, column: number?, count: number?, height: number?): Frame
	local n = count or 1
	local i = (column or 1) - 1
	return scope:New("Frame")({
		Parent = parent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(i / n, i * GAP / n, 0, y),
		Size = UDim2.new(1 / n, -GAP * (n - 1) / n, 0, height or TARGET),
	}) :: Frame
end

function Parts.label(
	scope: Scope,
	cell: GuiObject,
	compact: Props.UsedAs<boolean>,
	words: Props.UsedAs<string>,
	tier: Names.Tier,
	right: boolean?,
	keep: string?
): TextLabel
	local label = Type.Label(scope, {
		compact = compact,
		fit = {},
		spec = scope:Computed(function(use): Types.TextSpec
			return {
				text = use(words),
				tier = tier,
				align = if right then Names.Align.Right else Names.Align.Left,
				keep = keep,
			}
		end),
	})
	scope:Hydrate(label)({ Parent = cell, Size = UDim2.fromScale(1, 1) })
	return label
end

function Parts.button(
	scope: Scope,
	cell: GuiObject,
	compact: Props.UsedAs<boolean>,
	spec: Props.UsedAs<Types.ButtonSpec>
): TextButton
	local hit = Button.Button(scope, { spec = spec, width = Names.Width.Panel, screenCompact = compact })
	scope:Hydrate(hit)({ Parent = cell })
	return hit
end

-- Sample the board curve once. Countdown changes only repaint the travelled
-- portion, including when a VIP car is sent home.
local SEGMENTS = 32
function Parts.route(scope: Scope, parent: GuiObject, y: number, progress: Props.UsedAs<number>): Frame
	local width = 4 * Layout.RouteHeight
	local frame = Parts.cell(scope, parent, y, nil, nil, Layout.RouteHeight)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, y)
	frame.Size = UDim2.fromOffset(width, Layout.RouteHeight)
	local function mark(x: number, at: number, w: number, h: number, rotation: number, opacity: Props.UsedAs<number>)
		scope:New("Frame")({
			Parent = frame,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, at),
			Size = UDim2.fromOffset(w, h),
			Rotation = rotation,
			BackgroundColor3 = D.Led,
			BackgroundTransparency = opacity,
			BorderSizePixel = 0,
			[Fusion.Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		})
	end
	local x, at = Layout.point(0, width)
	local base = at
	mark(x, at, GAP, GAP, 0, 0)
	for i = 1, SEGMENTS do
		local nx, ny = Layout.point(i / SEGMENTS, width)
		local dx, dy = nx - x, ny - at
		mark((nx + x) / 2, base, D.Hairline, D.Hairline, 0, D.TextSecondaryTransparency)
		mark(
			(nx + x) / 2,
			(ny + at) / 2,
			math.sqrt(dx * dx + dy * dy) + D.Hairline,
			D.RingWidth,
			math.deg(math.atan2(dy, dx)),
			scope:Computed(function(use)
				return if i <= (use(progress) :: number) * SEGMENTS then 0 else D.TextSecondaryTransparency
			end)
		)
		x, at = nx, ny
	end
	mark(x, at, GAP, GAP, 0, 0)
	return frame
end
return table.freeze(Parts)
