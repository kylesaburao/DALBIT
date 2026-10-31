-- The player's settings panel (phase 5q, README section 27), on each client: a gear disc on the screen's right edge
-- opens a panel to its left: the heading SETTINGS, a slider per volume (MUSIC, AMBIENCE, EFFECTS: drag or tap anywhere
-- along it, by mouse or touch, snapping to Step; its LED fill and its percent show the value) and a chip per switch
-- (REDUCE MOTION, lit while on). The gear toggles the panel and its ring lights while it is open.
-- Place: the dance HUD's disc form (Kit.ClubLife.Client's sizes), at its step among the right-edge discs this player
-- has (Kit.Display.EdgeButtons upward from the dance disc's spot at the edge's middle: the STAFF disc only for staff,
-- the player attribute StaffAttribute; EdgeSlot.place), so it stands over the others, clear of the lift HUD on the
-- left; on a screen too short for the column, EdgeSlot's overflow puts it one column further in. The panel stands
-- beside it, centred on it inside the screen's margins, and scrolls when the screen is shorter than it, so on a phone
-- every control stays in reach. Everything at the house HUDs' scale (its share of ReferenceHeight by the viewport's
-- height).
-- Values and sizes: ReplicatedStorage.DalbitPlayer.Config.Settings (Kit.Settings.Client); the look:
-- ReplicatedStorage.DalbitDisplay (Kit.Display): black glass, LED type, flush buttons with thin rings, the active
-- option lit; the gear in Kit.Display's dots.
-- State: the server sets the player attributes Prefix .. name once it has loaded them; until then the gear's dots are
-- dim and it doesn't open. Then a change applies here at once (the attribute set locally, which the Mixer, LiftClient,
-- ClubShake and ClubRig read) and goes to the server through the RemoteEvent Remote, at most once each ChangeGap
-- seconds per setting and always ending on the last value. The panel is the truth for its own settings from then
-- on: an attribute the server sets to an older value on its way to the latest is set back locally.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Settings. Mirror of
-- studio/player/client/Settings.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local folder = script.Parent
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local settings = folder:WaitForChild("Config"):WaitForChild("Settings")
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function cfg(name: string): any
	return settings:GetAttribute(name)
end
local function kit(name: string): any
	return look:GetAttribute(name)
end
local P = setmetatable({}, { -- the sizes, read by name for SettingsRules' and EdgeSlot's layout
	__index = function(_, name)
		return cfg(name)
	end,
})

local player = Players.LocalPlayer
local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg("Prefix")
local remote = folder:WaitForChild(cfg("Remote")) :: RemoteEvent
local gap: number = cfg("ChangeGap")

local glass, glassAlpha = kit("Glass"), kit("GlassTransparency")
local led, ledDim = kit("Led"), kit("LedDim")
local ringColor, ringAlpha, ringLit = kit("Ring"), kit("RingTransparency"), kit("RingLit")
local edgeColor, edgeAlpha = kit("GlassEdge"), kit("GlassEdgeTransparency")
local buttonColor, buttonAlpha = kit("Button"), kit("ButtonTransparency")
local stroke: number = kit("RingWidth")
local FONT = Font.new(kit("LabelFont"), Enum.FontWeight[kit("LabelFontWeight")]) -- every word and figure: the house's one face
local ROUND = UDim.new(0.5, 0) -- a full round: discs, pills and rails

local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number, labelText: number = cfg("LabelHeight"), cfg("LabelTextSize")
local chipH: number, chipText: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipTextSize"), cfg("ChipPaddingX")
local hitH: number, railH: number = cfg("SliderHitHeight"), cfg("RailHeight")

local SPLIT = 0.7 -- a slider's heading row: its label's share; the percent (at most 100) right-aligned in the rest

local function tracked(text: string): string
	return table.concat(string.split(string.upper(text), ""), cfg("Tracking"))
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitSettings"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

local function line(inst: GuiObject, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = stroke
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function text(parent: Instance, value: string, size: number, font: Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = value
	l.TextColor3 = led
	l.FontFace = font
	l.TextSize = size
	l.TextWrapped = false
	l.Parent = parent
	return l
end

-- the gear disc: black glass, a ring, the gear's dots
local gear = Instance.new("TextButton")
gear.Name = "Gear"
gear.AnchorPoint = Vector2.new(1, 0.5)
gear.Text = ""
gear.AutoButtonColor = false
gear.BackgroundColor3 = glass
gear.BackgroundTransparency = glassAlpha
gear.BorderSizePixel = 0
corner(gear, ROUND)
local gearRing = line(gear, ringColor, ringAlpha)
gear.Parent = gui
local dotBox = Instance.new("Frame")
dotBox.AnchorPoint = Vector2.new(0.5, 0.5)
dotBox.Position = UDim2.fromScale(0.5, 0.5)
dotBox.Size = UDim2.fromScale(cfg("GearShare"), cfg("GearShare"))
dotBox.BackgroundTransparency = 1
dotBox.Parent = gear
local gearDots = {}
do
	local rows, columns, lit = SettingsRules.dots(cfg("Gear"))
	for _, d in lit do
		local dot = Instance.new("Frame")
		dot.BorderSizePixel = 0
		dot.BackgroundColor3 = led
		dot.BackgroundTransparency = ledDim
		dot.Position = UDim2.fromScale((d[2] - 1) / columns, (d[1] - 1) / rows)
		dot.Size = UDim2.fromScale(1 / columns, 1 / rows)
		dot.Parent = dotBox
		table.insert(gearDots, dot)
	end
end

-- the panel, under the gear, at the HUD scale
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(cfg("PanelWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = glass
panel.BackgroundTransparency = glassAlpha
panel.BorderSizePixel = 0
panel.Visible = false
corner(panel, UDim.new(0, cfg("CornerRadius")))
line(panel, edgeColor, edgeAlpha)
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = stroke
list.ScrollBarImageColor3 = ringColor
list.ScrollBarImageTransparency = ringAlpha
list.Parent = panel
local pad = Instance.new("UIPadding")
local p = UDim.new(0, panelPad)
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
pad.Parent = list
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, sectionGap)
layout.Parent = list

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function section(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = f
	f.Parent = list
	return f
end

local heading = text(list, tracked(cfg("Title")), labelText, FONT)
heading.Size = UDim2.new(1, 0, 0, labelH)
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.LayoutOrder = nextOrder()

-- ---------------------------------------------------------------- the state
local want = {} -- a setting's value here: what the panel shows and the attribute holds
local ready = false -- the server's values have arrived
local shows = {} -- a setting's name -> its control's show(value)
local sentAt, trailing = {}, {} -- per setting: when it was last sent, and whether a send waits for the gap

local function send(name: string)
	if trailing[name] then
		return
	end
	local due = SettingsRules.wait(sentAt[name] or -math.huge, os.clock(), gap)
	if due == 0 then
		sentAt[name] = os.clock()
		remote:FireServer(name, want[name])
		return
	end
	trailing[name] = true
	task.delay(due, function()
		trailing[name] = false
		send(name)
	end)
end

-- a setting changes here: shown, applied locally at once, and sent
local function set(name: string, v: any)
	if not ready or want[name] == v then
		return
	end
	want[name] = v
	shows[name](v)
	player:SetAttribute(PREFIX .. name, v)
	send(name)
end

-- ---------------------------------------------------------------- the controls
local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- A volume: its label and percent over a glass rail with a ring and an LED fill, in a SliderHitHeight touch area.
local function slider(name: string)
	local box = section()
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, labelH)
	row.Parent = box
	local l = text(row, tracked(SettingsRules.label(name)), labelText, FONT)
	l.Size = UDim2.fromScale(SPLIT, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local readout = text(row, "", labelText, FONT)
	readout.Size = UDim2.fromScale(1 - SPLIT, 1)
	readout.Position = UDim2.fromScale(SPLIT, 0)
	readout.TextXAlignment = Enum.TextXAlignment.Right

	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundTransparency = 1
	track.Size = UDim2.new(1, 0, 0, hitH)
	track.LayoutOrder = 1
	track.Parent = box
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromScale(0, 0.5)
	rail.Size = UDim2.new(1, 0, 0, railH)
	rail.BackgroundColor3 = buttonColor
	rail.BackgroundTransparency = buttonAlpha
	rail.BorderSizePixel = 0
	corner(rail, ROUND)
	line(rail, ringColor, ringAlpha)
	rail.Parent = track
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = led
	fill.BorderSizePixel = 0
	corner(fill, ROUND)
	fill.Parent = rail

	shows[name] = function(v: number)
		fill.Size = UDim2.fromScale(SettingsRules.share(rules, v), 1)
		readout.Text = tostring(SettingsRules.percent(rules, v))
	end

	local dragging: InputObject? = nil -- the touch or the mouse button dragging it
	local function dragTo(x: number)
		set(name, SettingsRules.fromPointer(rules, x, rail.AbsolutePosition.X, rail.AbsoluteSize.X))
	end
	track.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = input
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement) then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging or (dragging and input.UserInputType == dragging.UserInputType
			and input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)
end

-- A switch: a full-width pill chip with its label, lit (RingLit, full Led) while on, at rest (Ring, LedDim) while off.
local function toggle(name: string)
	local box = section()
	local chip = Instance.new("TextButton")
	chip.AutoButtonColor = false
	chip.Size = UDim2.new(1, 0, 0, chipH)
	chip.BackgroundColor3 = buttonColor
	chip.BackgroundTransparency = buttonAlpha
	chip.BorderSizePixel = 0
	chip.Text = tracked(SettingsRules.label(name))
	chip.TextColor3 = led
	chip.FontFace = FONT
	chip.TextSize = chipText
	corner(chip, ROUND)
	local cpad = Instance.new("UIPadding")
	cpad.PaddingLeft, cpad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	cpad.Parent = chip
	local ring = line(chip, ringColor, ringAlpha)
	chip.Parent = box
	shows[name] = function(on: boolean)
		ring.Color = if on then ringLit else ringColor
		ring.Transparency = if on then 0 else ringAlpha
		chip.TextTransparency = if on then 0 else ledDim
	end
	chip.Activated:Connect(function()
		set(name, not want[name])
	end)
end

for _, name in rules.order do
	want[name] = rules.defaults[name]
	if rules.kinds[name] == "number" then
		slider(name)
	else
		toggle(name)
	end
	shows[name](want[name])
end

-- ---------------------------------------------------------------- open and close
local function show(open: boolean)
	panel.Visible = open
	gearRing.Color = if open then ringLit else ringColor
	gearRing.Transparency = if open then 0 else ringAlpha
end
gear.Activated:Connect(function()
	if ready then
		show(not panel.Visible)
	end
end)

-- ---------------------------------------------------------------- the layout
local EDGE: string = kit("EdgeButtons")
local SELF: string, STAFF_DISC: string, STAFF: string = cfg("EdgeSelf"), cfg("EdgeStaff"), cfg("StaffAttribute")
local has = {} -- EdgeSlot's: the STAFF disc only for staff, every other disc for everyone

local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(camera and camera.ViewportSize.Y or cfg("ReferenceHeight"), P)
	has[STAFF_DISC] = player:GetAttribute(STAFF) == true
	local slot = EdgeSlot.place(EDGE, SELF, has, screen.Y, s, P) :: EdgeSlot.Slot
	local right, centre, size = screen.X - slot.inset, screen.Y / 2 - slot.rise, slot.size
	gear.Position = UDim2.fromOffset(right, centre)
	gear.Size = UDim2.fromOffset(size, size)
	-- the list as tall as its content and its padding, at most the screen less its margins
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local pRight, top, h = SettingsRules.panel(right, centre, size, content, screen.Y, s, P)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
end
player:GetAttributeChangedSignal(STAFF):Connect(place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- the server's values
local function arrived(): boolean
	for name, kind in rules.kinds do
		if type(player:GetAttribute(PREFIX .. name)) ~= kind then
			return false
		end
	end
	return true
end

local function follow(name: string)
	local v = player:GetAttribute(PREFIX .. name)
	if not ready then
		if arrived() then
			ready = true
			for n in rules.kinds do
				want[n] = player:GetAttribute(PREFIX .. n)
				shows[n](want[n])
			end
			for _, dot in gearDots do
				dot.BackgroundTransparency = 0
			end
		end
	elseif v ~= want[name] then
		-- the server on its way to this panel's latest, or a stray: the panel's value stands
		player:SetAttribute(PREFIX .. name, want[name])
	end
end
for name in rules.kinds do
	player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
		follow(name)
	end)
end
for name in rules.kinds do
	follow(name)
end
