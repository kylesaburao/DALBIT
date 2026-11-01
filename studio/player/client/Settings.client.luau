--!strict
-- The player's settings panel (phase 5q, README section 29), on each client: a gear disc on the screen's right edge
-- opens a panel to its left: the heading SETTINGS, a slider per volume (MUSIC, AMBIENCE, EFFECTS: drag or tap anywhere
-- along it, by mouse or touch, snapping to Step; its LED fill and its percent, as "100%", show the value) and a chip
-- per switch (REDUCE MOTION, lit while on). The gear toggles the panel and its ring lights while it is open.
-- Place: the edge discs' form (ButtonSize), at its step among the right-edge discs this player has (Kit.Display.
-- EdgeButtons, the column centred on the edge's middle, the discs present by Kit.Display.EdgePresence; EdgeSlot.place):
-- first in the list, so lowest in the column, clear of the lift HUD on the left. The panel stands beside it, centred
-- on it inside the screen's margins, and scrolls when the screen is shorter than it, so on a phone every control stays
-- in reach. Everything at the house HUDs' scale (its share of
-- ReferenceHeight by the viewport's height).
-- Values and sizes: ReplicatedStorage.DalbitPlayer.Config.Settings (Kit.Settings.Client); the look:
-- ReplicatedStorage.DalbitDisplay (Kit.Display): black glass, LED type, flush buttons with thin rings, the active
-- option lit; every word through ReplicatedStorage.DalbitPlayer.HudText (LabelFont, capitals, a text role); the gear
-- a ring and its square-ended teeth (SettingsRules.gear). Spacing: Kit.Display's spacing system (copied into
-- Kit.Settings.Client).
-- State: the server sets the player attributes Prefix .. name once it has loaded them; until then the gear is in the
-- Secondary role and it doesn't open. Then a change applies here at once (the attribute set locally, which the Mixer, LiftClient,
-- ClubShake and ClubRig read) and goes to the server through the RemoteEvent Remote, at most once each ChangeGap
-- seconds per setting and always ending on the last value. The panel is the truth for its own settings from then
-- on: an attribute the server sets to an older value on its way to the latest is set back locally.
-- Names: SettingsNames.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Settings. Mirror of
-- studio/player/client/Settings.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local WARN = "DalbitPlayer.Settings: " -- this script's warnings start with its name

local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local Names = require("./SettingsNames")
local SettingsRules = require("./SettingsRules")
local HudText = require("./HudText")
local EdgeSlot = require("./EdgeSlot")
local CONFIG, SHARED = PlayerNames.Config, PlayerNames.Shared
local PLACE = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local settings = folder:WaitForChild(CONFIG.Player):WaitForChild(CONFIG.Settings)
local look = ReplicatedStorage:WaitForChild(PLACE.Display) -- Kit.Display, the house UI kit
local function cfg(name: string): any
	return settings:GetAttribute(name)
end
local function kit(name: string): any
	return look:GetAttribute(name)
end
-- the sizes SettingsRules' and EdgeSlot's layout read (Sprint.server publishes them once, before the Configuration's
-- Parent)
local P: SettingsRules.Sizes & EdgeSlot.Spacing = table.freeze({
	ReferenceHeight = cfg("ReferenceHeight"),
	MinScale = cfg("MinScale"),
	MaxScale = cfg("MaxScale"),
	ScreenMargin = cfg("ScreenMargin"),
	ButtonSize = cfg("ButtonSize"),
	ButtonGap = cfg("ButtonGap"),
	RowGap = cfg("RowGap"),
})

local player = Players.LocalPlayer
local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg("Prefix")
local remote = folder:WaitForChild(cfg("Remote")) :: RemoteEvent
local gap: number = cfg("ChangeGap")

local glass, glassAlpha = kit("Glass"), kit("GlassTransparency")
local ringColor, ringAlpha, ringLit = kit("Ring"), kit("RingTransparency"), kit("RingLit")
local edgeColor, edgeAlpha = kit("GlassEdge"), kit("GlassEdgeTransparency")
local buttonColor, buttonAlpha = kit("Button"), kit("ButtonTransparency")
local stroke: number = kit("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: discs, pills and rails

local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number = cfg("LabelHeight")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local hitH: number, railH: number = cfg("SliderHitHeight"), cfg("RailHeight")

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = Names.Inst.Gui
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)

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

-- the gear disc: black glass, a ring, the gear (SettingsRules.gear) drawn ButtonSize across at the HUD scale (its own
-- UIScale, as the disc is placed in screen px), in the Secondary role until the server's values arrive, then Primary
local gear = HudText.new("TextButton", nil) :: TextButton
gear.Name = Names.Inst.Gear
gear.AnchorPoint = Vector2.new(1, 0.5)
gear.BackgroundColor3 = glass
gear.BackgroundTransparency = glassAlpha
gear.BorderSizePixel = 0
corner(gear, ROUND)
local gearRing = line(gear, ringColor, ringAlpha)
gear.Parent = gui
local gearArt = Instance.new("Frame")
gearArt.AnchorPoint = Vector2.new(0.5, 0.5)
gearArt.Position = UDim2.fromScale(0.5, 0.5)
gearArt.Size = UDim2.fromOffset(cfg("ButtonSize"), cfg("ButtonSize"))
gearArt.BackgroundTransparency = 1
gearArt.Parent = gear
local gearScale = Instance.new("UIScale")
gearScale.Parent = gearArt
local gearParts: { Instance } = {} -- the gear's ring stroke and its teeth, recoloured by its role
do
	local weight: number = kit("GlyphWeight")
	local art = SettingsRules.gear(
		cfg("ButtonSize") * cfg("GearShare"),
		weight,
		cfg("GearTeeth"),
		weight * cfg("GearToothWidth"),
		cfg("GearToothShare")
	)
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	-- the stroke drawn on the border's middle: the frame's edge on the ring's middle
	hub.Size = UDim2.fromOffset(2 * art.ring, 2 * art.ring)
	hub.BackgroundTransparency = 1
	corner(hub, ROUND)
	local s = Instance.new("UIStroke")
	s.Thickness = weight
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = hub
	hub.Parent = gearArt
	table.insert(gearParts, s)
	for _, b in art.bars do
		local tooth = Instance.new("Frame")
		tooth.AnchorPoint = Vector2.new(0.5, 0.5)
		tooth.Position = UDim2.new(0.5, b.x, 0.5, b.y)
		tooth.Size = UDim2.fromOffset(b.length, b.width)
		tooth.Rotation = b.rotation
		tooth.BorderSizePixel = 0
		tooth.Parent = gearArt
		table.insert(gearParts, tooth)
	end
end
-- the gear in text role `role`'s colour and transparency (a glyph reads as text)
local function gearRole(role: string)
	local colour, alpha = kit("Text" .. role), kit("Text" .. role .. "Transparency")
	for _, part in gearParts do
		if part:IsA("UIStroke") then
			part.Color, part.Transparency = colour, alpha
		elseif part:IsA("GuiObject") then
			part.BackgroundColor3, part.BackgroundTransparency = colour, alpha
		end
	end
end
gearRole("Secondary")

-- the panel, under the gear, at the HUD scale
local panel = Instance.new("Frame")
panel.Name = Names.Inst.Panel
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
list.Name = Names.Inst.List
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 0 -- place() shows it when the panel is cut short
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

local heading = HudText.new("TextLabel", list, { text = cfg("Title"), size = "Label" })
heading.Size = UDim2.new(1, 0, 0, labelH)
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.LayoutOrder = nextOrder()

-- ---------------------------------------------------------------- the state
local want = {} -- a setting's value here: what the panel shows and the attribute holds
local ready = false -- the server's values have arrived
local shows: { [string]: (any) -> () } = {} -- a setting's name -> its control's show(value)
-- per setting: when it was last sent, and whether a send waits for the gap
local sentAt: { [string]: number }, trailing: { [string]: boolean } = {}, {}
local warned: { [string]: boolean } = {} -- the reasons already warned about, once each

local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn(WARN .. reason)
	end
end

local function send(name: string)
	if trailing[name] == true then
		return -- a send already waits for the gap's end, and it sends the latest value
	end
	local last = sentAt[name]
	local due = SettingsRules.wait(if last ~= nil then last else -math.huge, os.clock(), gap)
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
	if not ready then
		warnOnce("a change before the server's values arrived is not applied")
		return
	end
	if want[name] == v then
		return
	end
	want[name] = v
	shows[name](v)
	player:SetAttribute(PREFIX .. name, v)
	send(name)
end

-- ---------------------------------------------------------------- the controls
-- A control's connections end with its GUI (destroyed with it); UserInputService's are script-lifetime, as the panel
-- (ResetOnSpawn off) lives for the whole session.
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
	-- the label at the left and the percent at the right, each across the row
	local l =
		HudText.new("TextLabel", row, { text = SettingsRules.labelOf(rules, name), size = "Label", role = "Secondary" })
	l.Size = UDim2.fromScale(1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local readout = HudText.new("TextLabel", row, { size = "Label" })
	readout.Size = UDim2.fromScale(1, 1)
	readout.TextXAlignment = Enum.TextXAlignment.Right

	local track = HudText.new("TextButton", nil) :: TextButton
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
	fill.BackgroundColor3 = kit("Led")
	fill.BorderSizePixel = 0
	corner(fill, ROUND)
	fill.Parent = rail

	shows[name] = function(v: number)
		fill.Size = UDim2.fromScale(SettingsRules.share(rules, v), 1)
		HudText.text(readout, string.format("%d%%", SettingsRules.percent(rules, v)))
	end

	local dragging: InputObject? = nil -- the touch or the mouse button dragging it
	local function dragTo(x: number)
		set(name, SettingsRules.fromPointer(rules, x, rail.AbsolutePosition.X, rail.AbsoluteSize.X))
	end
	track.InputBegan:Connect(function(input: InputObject)
		if isPointer(input) then
			dragging = input
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = dragging
		if held == nil then
			return
		end
		if
			input == held
			or (
				held.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input == dragging
			or (
				dragging ~= nil
				and input.UserInputType == dragging.UserInputType
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			dragging = nil
		end
	end)
end

-- A switch: a full-width pill chip with its label, lit (RingLit, Primary) while on, at rest (Ring, Secondary) while
-- off.
local function toggle(name: string)
	local box = section()
	local chip = HudText.new("TextButton", nil, { text = SettingsRules.labelOf(rules, name) }) :: TextButton
	chip.Size = UDim2.new(1, 0, 0, chipH)
	chip.BackgroundColor3 = buttonColor
	chip.BackgroundTransparency = buttonAlpha
	chip.BorderSizePixel = 0
	corner(chip, ROUND)
	local cpad = Instance.new("UIPadding")
	cpad.PaddingLeft, cpad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	cpad.Parent = chip
	local ring = line(chip, ringColor, ringAlpha)
	chip.Parent = box
	shows[name] = function(on: boolean)
		ring.Color = if on then ringLit else ringColor
		ring.Transparency = if on then 0 else ringAlpha
		HudText.role(chip, if on then "Primary" else "Secondary")
	end
	chip.Activated:Connect(function()
		set(name, not want[name])
	end)
end

for _, name in rules.order do
	want[name] = rules.defaults[name]
	if rules.kinds[name] == SettingsRules.KIND.Slider then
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
-- the one edge panel open at a time (EdgeSlot.panel): the gear toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), kit("EdgePresence"), cfg("EdgeSelf"), show)
gear.Activated:Connect(function()
	if ready then
		edge.toggle()
	else
		warnOnce("the gear opens once the server's values arrive")
	end
end)

-- ---------------------------------------------------------------- the layout
local EDGE: string, PRESENCE: string, SELF: string = kit("EdgeButtons"), kit("EdgePresence"), cfg("EdgeSelf")

local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else cfg("ReferenceHeight"), P)
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), screen.Y, s, P)
	if slot == nil then
		warnOnce("the gear has no place: EdgeSelf " .. SELF .. " is not in EdgeButtons")
		return
	end
	local right, centre, size = screen.X - slot.inset, screen.Y / 2 - slot.rise, slot.size
	gear.Position = UDim2.fromOffset(right, centre)
	gear.Size = UDim2.fromOffset(size, size)
	gearScale.Scale = s
	-- the list as tall as its content and its padding, at most the screen less its margins
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local pRight, top, h, cut = SettingsRules.panel(right, centre, size, content, screen.Y, s, P)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
	list.ScrollBarThickness = if cut then stroke else 0
end
-- script-lifetime: the presence attributes and the panel's own GUI live for the whole session
EdgeSlot.watch(player, PRESENCE, place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
local viewportWatch: RBXScriptConnection? = nil -- the current camera's, replaced with the camera
local function watchCamera()
	if viewportWatch ~= nil then
		viewportWatch:Disconnect()
		viewportWatch = nil
	end
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		viewportWatch = camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera) -- script-lifetime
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
			gearRole("Primary")
		end
	elseif v ~= want[name] then
		-- the server on its way to this panel's latest, or a stray: the panel's value stands
		player:SetAttribute(PREFIX .. name, want[name])
	end
end
for name in rules.kinds do
	-- script-lifetime: the player's settings for as long as they play
	player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
		follow(name)
	end)
end
for name in rules.kinds do
	follow(name)
end
