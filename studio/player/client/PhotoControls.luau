--!strict
-- The top camera controls and touch altitude keys have independent host
-- claims. Their scopes own focus, held inputs and page replacement.
local Gui = game:GetService("GuiService")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Host = require("./HudHost")
local Regions = require("./HudRegions")
local Viewport = require("./HudViewport")
local Button = require("./HudButton")
local Type = require("./HudType")
local Focus = require("./HudFocus")
local Header = require("./HudPaneHeader")
local Props = require("./HudProps")
local Look = require("./HudLook")
local Names = require("./HudNames")
local Sheet = require("./MoonSheet")
local View = require("./MoonSheetView")
local Photo = require("./PhotoSheet")
local PhotoNames = require("./PhotoNames")

local Controls = {}
local INSET = Look.number(Look.Name.ChipPaddingX)
local FLY_WIDTH = Photo.flyWidth(Look.screen(true), INSET)
local function fit(scope: Props.Scope, holder: Frame, compact: boolean, text: string, activate: () -> ()): TextButton
	local button = Button.Button(scope, {
		spec = { text = text, role = Names.Role.Secondary, onActivated = activate },
		screenCompact = compact,
		width = Names.Width.Fit,
	})
	button.Size = UDim2.fromScale(1, 1)
	button.Parent = holder
	return button
end
export type Input = {
	gui: ScreenGui,
	disc: GuiButton,
	overlay: (boolean, boolean) -> Photo.Overlay?,
	choice: () -> Sheet.Page?,
	back: () -> (),
	flying: { [InputObject]: number },
}
local function apply(root: Frame, box: Regions.Rect?)
	root.Visible = box ~= nil
	if box ~= nil then
		root.Position = UDim2.fromOffset(box.x, box.y)
		root.Size = UDim2.fromOffset(box.w, box.h)
	end
end
local function plate(scope: Props.Scope, gui: ScreenGui, name: string): Frame
	local style = Look.screen(false)
	local plateRoot = scope:New("Frame")({
		Name = name,
		Parent = gui,
		BackgroundColor3 = style.Glass,
		BackgroundTransparency = style.GlassTransparency,
		BorderSizePixel = 0,
		Visible = false,
	}) :: Frame
	Look.corner(plateRoot, style.Radius)
	return plateRoot
end
function Controls.mount(scope: Props.Scope, input: Input): () -> ()
	local top = plate(scope, input.gui, PhotoNames.Inst.Top)
	local pad = plate(scope, input.gui, PhotoNames.Inst.Fly)
	local function fly(inner: Props.Scope, key: string, holder: Frame)
		local button = fit(inner, holder, true, key, function() end)
		table.insert(
			inner,
			button.InputBegan:Connect(function(event)
				local kind = event.UserInputType
				if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
					input.flying[event] = if key == Photo.Up then 1 else -1
				end
			end)
		)
	end
	local scroller: ScrollingFrame? = nil
	local home = false
	local first: GuiObject? = nil
	local function buttons(): { GuiButton }
		local list: { GuiButton } = {}
		if scroller ~= nil then
			for _, child in scroller:GetDescendants() do
				if child:IsA("GuiButton") then
					table.insert(list, child)
				end
			end
		end
		return list
	end
	local function draw(
		inner: Props.Scope,
		screen: Viewport.Snapshot,
		width: number,
		compact: boolean
	): (number, number)
		local touch = screen.touch
		local overlay = input.overlay(touch, screen.input == Enum.PreferredInput.Gamepad)
		if overlay == nil then
			return 0, 0
		end
		local style = Look.screen(compact)
		local gap = style.Gap
		local page = input.choice()
		home = page == nil
		local y = gap
		local content = Photo.arrange(overlay, width - 2 * gap, style, INSET)
		if page ~= nil then
			local header = Header.PaneHeader(inner, { spec = page.header, compact = compact })
			header.Position = UDim2.fromOffset(gap, gap)
			header.Size = UDim2.fromOffset(width - 2 * gap, style.Target)
			header.Parent = top
			content = page.rows
			y += style.Target + gap
		end
		local body = View.group(inner, content, width - 2 * gap, compact, function(layer, words, holder)
			if words == Photo.Exit then
				fit(layer, holder, compact, words, overlay.exit)
				return
			end
			local label = Type.Label(layer, {
				spec = { text = words, tier = Names.Tier.Meta },
				compact = compact,
				fit = { width = holder.Size.X.Offset },
			})
			label.Size = UDim2.fromScale(1, 1)
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.Parent = holder
		end)
		local h = body.Size.Y.Offset
		local scroll = inner:New("ScrollingFrame")({
			Parent = top,
			Position = UDim2.fromOffset(gap, y),
			Size = UDim2.new(1, -2 * gap, 1, -y - gap),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 0,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			CanvasSize = UDim2.fromOffset(0, h),
			ClipsDescendants = true,
		}) :: ScrollingFrame
		body.Parent = scroll
		scroller = scroll
		if touch then
			local keys = View.group(inner, overlay.altitude, FLY_WIDTH, compact, fly)
			keys.Parent = pad
			return y + h + gap, keys.Size.Y.Offset
		end
		return y + h + gap, 0
	end
	local focused = false
	local page: Props.Scope? = nil
	local lastWidth, lastTouch, lastCompact = 0, false, false
	local lastInput: Enum.PreferredInput? = nil
	local height, altitude = 0, 0
	local rebuild = true
	local function redraw()
		rebuild = true
		Host.invalidate()
	end
	local function clean()
		scroller = nil
		first = nil
		home = false
		Focus.leave(top, true)
		focused = false
		if page ~= nil then
			Fusion.doCleanup(page)
			page = nil
		end
	end
	table.insert(scope, clean)
	table.insert(
		scope,
		Host.claim(input.gui.Name .. top.Name, function(screen)
			local compact = screen.phone == true
			local style = Look.screen(compact)
			local area = Regions.area(screen, Kit.Display)
			local gap = math.max(style.Gap, Kit.Display.RowGap * screen.scale)
			local room = Photo.room(
				area,
				screen.movement.Stick,
				screen.movement.Jump,
				gap,
				style.Target * 2 + style.Gap,
				style.Inner + style.Target * 3 + style.Gap * 2
			)
			local width = room.w

			if
				rebuild
				or screen.input ~= lastInput
				or width ~= lastWidth
				or screen.touch ~= lastTouch
				or compact ~= lastCompact
			then
				local carry = home and scroller ~= nil and width == lastWidth
				local selected = Gui.SelectedObject
				local index = if carry
						and selected ~= nil
						and selected:IsA("GuiButton")
					then table.find(buttons(), selected)
					else nil
				local canvas = if carry and scroller ~= nil then scroller.CanvasPosition else nil
				clean()
				local inner: Props.Scope = Fusion.scoped(Fusion)
				page = inner
				height, altitude = draw(inner, screen, width, compact)
				if home and scroller ~= nil and canvas ~= nil then
					scroller.CanvasPosition = canvas
					if index ~= nil then
						first = buttons()[index]
					end
				end
				lastWidth, lastTouch, lastCompact = width, screen.touch, compact
				lastInput = screen.input
				rebuild = false
				Host.invalidate()
			end
			if height == 0 or room.h <= 0 then
				return nil
			end
			return {
				region = Regions.Region.Band,
				priority = Host.Priority.Panel,
				visible = true,
				size = { w = width, h = math.min(height, room.h) },
				startX = room.x,
			}
		end, function(box)
			apply(top, box)
			if box ~= nil and not focused then
				Focus.enter(top, input.disc, input.back, first)
				focused = true
			elseif box == nil and focused then
				Focus.leave(top, true)
				focused = false
			end
		end)
	)
	table.insert(
		scope,
		Host.claim(input.gui.Name .. pad.Name, function(screen)
			if not screen.touch or altitude == 0 then
				return nil
			end
			return {
				region = Regions.Region.Touch,
				priority = Host.Priority.Sprint,
				visible = true,
				size = { w = FLY_WIDTH, h = altitude },
			}
		end, function(box)
			apply(pad, box)
			if box == nil then
				table.clear(input.flying)
			end
		end)
	)
	return redraw
end
return table.freeze(Controls)
