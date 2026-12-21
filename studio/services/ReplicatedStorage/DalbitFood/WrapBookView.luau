--!strict
-- The MOON wrap book. Only discovered classics get food art. Unknown slots
-- share a neutral plate and padlock, independent of the recipe or its key.
local Fusion = require("../Packages/Fusion")
local HudLook = require("../DalbitPlayer/HudLook")
local HudPaneHeader = require("../DalbitPlayer/HudPaneHeader")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local MoonLook = require("../DalbitPlayer/MoonLook")
local MoonLayout = require("../DalbitPlayer/MoonLayout")
local Kit = require("../DalbitShared/Kit")
local Layout = require("./WrapBookLayout")
local Components = require("./DiningComponents")
local Meal = require("./MealPages")
local Art = require("./DiningArt")
local Page = require("./DiningPage")
type Scope = HudProps.Scope
type Tab = { render: (Frame, MoonLook.Draw) -> () }
export type Found = { [string]: boolean }
local N = HudLook.Name
local led = HudLook.color(N.Led)
local function tile(
	scope: Scope,
	parent: ScrollingFrame,
	grid: Layout.Grid,
	m: HudLook.Screen,
	index: number,
	row: Page.Row
)
	local gap = grid.gap
	local root = scope:New("Frame")({
		Position = UDim2.fromOffset(
			gap + (index - 1) % 2 * (grid.width + gap),
			gap + math.floor((index - 1) / 2) * grid.pitch
		),
		Size = UDim2.fromOffset(grid.width, grid.height),
		BorderSizePixel = 0,
		BackgroundColor3 = led,
		BackgroundTransparency = HudLook.number(N.HighlightTransparency),
		Parent = parent,
	}) :: Frame
	HudLook.corner(root, m.ControlRadius)
	HudLook.stroke(root, led, m.EdgeTransparency, HudLook.number(N.Hairline))
	local words = grid.captions[index]
	local top = (grid.height - grid.art - gap - #words * grid.label) / 2
	local picture = scope:New("Frame")({
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, top),
		Size = UDim2.fromOffset(grid.art, grid.art),
		Parent = root,
	}) :: Frame
	-- Illustration coordinates are fractions of the square art box.
	local function shape(x: number, y: number, w: number, h: number, color: Color3, angle: number?): (Frame, UICorner)
		local part = scope:New("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Rotation = angle or 0,
			Parent = picture,
		}) :: Frame
		return part, HudLook.corner(part)
	end
	local rim = shape(0.5, 0.5, 0.96, 0.72, m.Glass)
	HudLook.stroke(rim, led, m.RingTransparency, HudLook.number(N.Hairline))
	if row.locked then
		local leaf = m.Glass:Lerp(led, 0.27)
		for i = 1, 6 do
			local a = math.rad(i * 60)
			shape(0.5 + math.cos(a) * 0.19, 0.5 + math.sin(a) * 0.13, 0.35, 0.28, leaf, i * 60)
		end
		shape(0.5, 0.44, 0.2, 0.22, led)
		shape(0.5, 0.44, 0.12, 0.14, leaf)
		local _, corners = shape(0.5, 0.56, 0.31, 0.22, led)
		corners.CornerRadius = UDim.new(0.2, 0)
		shape(0.5, 0.56, 0.055, 0.09, m.Glass)
	else
		Art.picture(scope, assert(row.art, "A discovered wrap needs its key"), grid.art, false, index).Parent = picture
	end
	for i, word in words do
		local label: TextLabel = HudText.new("TextLabel", root, { text = word, pixels = m.Support })
		label.Position = UDim2.fromOffset(gap, top + grid.art + gap + (i - 1) * grid.label)
		label.Size = UDim2.new(1, -2 * gap, 0, grid.label)
	end
end
local function new(found: Fusion.Value<Found>): Tab
	local function render(body: Frame, draw: MoonLook.Draw)
		local scope = Fusion.scoped(Fusion)
		local compact = draw.mode ~= MoonLayout.Mode.Wide
		local m = HudLook.screen(compact)
		local config = Kit.Food.Wraps
		local page = Meal.book(Fusion.peek(found), config.Classics, config.Tab.Words)
		local root = scope:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }) :: Frame
		HudPaneHeader.PaneHeader(
			scope,
			{ compact = scope:Value(compact), spec = { title = page.title, tag = page.tag } }
		).Parent =
			root
		local scroll = scope:New("ScrollingFrame")({
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, m.Target + m.Gap),
			Size = UDim2.new(1, 0, 1, -m.Target - m.Gap),
			ScrollBarThickness = HudLook.number(N.ScrollBarWidth),
			ScrollBarImageColor3 = led,
			ScrollBarImageTransparency = 0,
			VerticalScrollBarInset = Enum.ScrollBarInset.Always,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Parent = root,
		}) :: ScrollingFrame
		local mounted: { [number]: Scope } = {}
		local grid: Layout.Grid? = nil
		local function clear()
			for i, child in mounted do
				Fusion.doCleanup(child)
				mounted[i] = nil
			end
		end
		local function update()
			local plan = grid
			if not plan then
				return
			end
			local first, last = Layout.range(plan, scroll.CanvasPosition.Y, scroll.AbsoluteWindowSize.Y)
			for i, child in mounted do
				if i < first or i > last then
					Fusion.doCleanup(child)
					mounted[i] = nil
				end
			end
			for i = first, last do
				if not mounted[i] then
					local child = Fusion.scoped(Fusion)
					mounted[i] = child
					tile(child, scroll, plan, m, i, page.rows[i])
				end
			end
		end
		local function redraw()
			local size = scroll.AbsoluteWindowSize
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			clear()
			local plan = Layout.grid(page.rows, size.X, size.Y, m, Components.measure)
			grid = plan
			scroll.CanvasSize = UDim2.fromOffset(0, plan.canvas)
			update()
		end
		table.insert(scope, clear)
		table.insert(scope, scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(redraw))
		table.insert(scope, scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(update))
		scope:Observer(found):onChange(function()
			draw.render()
		end)
		table.insert(
			scope,
			draw.look.beforeClear(body, function()
				Fusion.doCleanup(scope)
			end)
		)
		draw.look.place(root, body)
		redraw()
	end
	return { render = render }
end
return table.freeze({ new = new })
