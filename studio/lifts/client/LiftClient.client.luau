-- The lifts on each client (phase 5o; docs/detail-notes/5o/lifts.md): the doors' slide, the landing displays and the
-- car HUD, all drawn from the server's attributes (ServerScriptService.DalbitLifts.Lifts' header has the contract) on
-- the shared clock, workspace:GetServerTimeNow(). Values come from ReplicatedStorage.DalbitLifts.Config (Kit.Lifts)
-- and the HUD's look from ReplicatedStorage.DalbitDisplay (Kit.Display).
--
-- Doors. Every leaf and seam strip tagged LeafTag slides LiftSlide times the fraction its car's doors are open: a
-- landing's (with LiftFloor) only while its car stands at that floor, from the CFrame it was first seen at (the
-- server never moves it); a car's from its Cab's CFrame times LiftShut. Linear in time, as the dispatch reckons a
-- reopening door. Client-side CFrames only, so nothing replicates; a leaf streamed out and in again is a fresh, shut
-- copy and is picked up by its tag.
-- Displays. Every display tagged DisplayTag (over each landing door and in each car) shows its car's floor (during a
-- ride the number runs from the start floor's to the destination's, by the floors' numbers: G counts as GroundN and
-- shows G), its direction arrow (Kit.Display's dot-drawn arrow, marching the way the car goes while it rides), and
-- the Korean and English names of that floor (the destination's during a ride) on one line below. While its car's
-- doors are in a Kit.Lifts.InvertStates state (opening or open, waiting for passengers), a landing display (LiftFloor)
-- whose car stands at its floor, and the car's own, fade (Kit.Display.InvertFade) to the inverted look: the Field
-- solid InvertField, the words and dots InvertInk; back to black glass and Led as the doors start to close.
-- Held strips. Every member tagged HeldTag (round each landing door and each car's) pulses from HeldOff to HeldLit
-- and back every HeldPulse seconds (a cosine, on the shared clock, so every strip of a car throbs together) while its
-- car's HeldAttribute is set: in the car, and at a landing (LiftFloor) only while the car stands at that floor; else
-- it stays HeldOff. Client-side colour only, so nothing replicates.
-- HUD. While the player's attribute PlayerAttribute names a car: a panel at the screen's edge Kit.Lifts.Hud.Side
-- names, in the house UI kit's look (ReplicatedStorage.DalbitDisplay, Kit.Display): black glass with a faint LED edge;
-- the title, the current floor and the dot-drawn arrow, which marches in the car's direction while it
-- rides and stands still otherwise (ReplicatedStorage.DalbitLifts.LiftGui.arrowAt, on the shared clock); a button per
-- floor (highest first, in FloorColumns columns filled row by row: its number and its English
-- name), every text in Kit.Display's LabelFont, and door open and door close (Kit.Display's DoorOpen and DoorClose symbols, in
-- the arrow's dots). Every button is flush black glass with a ring;
-- a floor that is one of the car's calls is lit (its ring RingLit, its labels full Led), the rest at rest (the ring
-- Ring, the labels LedDim). The title and the door row span the panel. The buttons fire LiftRequest (car, "Floor",
-- floor), (car, "Open") and (car, "Close"). Sized in shares of the screen (the ScreenGui's size, under the topbar's
-- inset) with an aspect-ratio constraint, by LiftGui's layout: centred in its height, or, while that height is under
-- Kit.Lifts.Hud.SmallBelow, the small layout (SmallColumns columns, SmallHeight, SmallAspect, standing SmallBottom up
-- from the screen's bottom), re-chosen whenever the usable height crosses SmallBelow. Buttons take touch, mouse and
-- gamepad (Activated).
-- Calls. While PlayerAttribute names a car (the server's Scan finds the player's root in its Cab), every call panel's
-- ProximityPrompt (on the parts tagged CallTag) is turned off locally, and back on once it names none: no calls from
-- inside a car (the server ignores a rider's call too).
-- Rumble. While the player's car is Riding and their character is alive, the camera takes the ride's jolt, rumble and
-- settle (ReplicatedStorage.DalbitLifts.Rumble, from the car's RideT0 and RideDuration): bound to the render step just
-- after the camera's update, laid on its fresh CFrame each frame, and taken back off just before the next update, so
-- the camera's own control and zoom never see it and it never accumulates. Unbound, with the offset taken off, as soon
-- as the ride ends, the player leaves the car (the HUD hides), or the character dies or respawns.
-- Script (RunContext Client) at ReplicatedStorage.DalbitLifts.LiftClient. Mirror of studio/lifts/client/LiftClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local folder = script.Parent
local config = folder:WaitForChild("Config")
local cars = folder:WaitForChild("Cars")
local request = folder:WaitForChild("LiftRequest")
local player = Players.LocalPlayer

local function cfg(name: string): any
	return config:GetAttribute(name)
end

-- LiftRequest's actions and the door states, shared with Lifts
local ACTION_FLOOR, ACTION_OPEN, ACTION_CLOSE = "Floor", "Open", "Close"

local FLOORS = string.split(cfg("Floors"), ",") -- lowest first
local NUMBER, LABEL = {}, {} -- floor key -> its counter number; number -> the key shown for it
for _, key in FLOORS do
	NUMBER[key] = cfg("N_" .. key)
	LABEL[NUMBER[key]] = key
end
local function names(key: string?): (string, string)
	if not key then
		return "", ""
	end
	return cfg("Ko_" .. key) or "", cfg("En_" .. key) or ""
end

-- the fraction car state s's doors are open at time t
local function doorFrac(s: Instance, t: number): number
	local state = s:GetAttribute("DoorState")
	if state == "Open" then
		return 1
	elseif state == "Opening" or state == "Closing" then
		local from = s:GetAttribute("DoorFrom") or 0
		local t0, d = s:GetAttribute("DoorT0") or t, s:GetAttribute("DoorDuration") or 0
		local k = if d > 0 then math.clamp((t - t0) / d, 0, 1) else 1
		return if state == "Opening" then from + (1 - from) * k else from * (1 - k)
	end
	return 0
end

-- what car state s's counter shows at time t: the floor label, and the floor whose names go with it
local function shown(s: Instance, t: number): (string, string?)
	if s:GetAttribute("Riding") then
		local a, b = s:GetAttribute("RideFrom"), s:GetAttribute("RideTo")
		local na, nb = NUMBER[a], NUMBER[b]
		local t0, d = s:GetAttribute("RideT0"), s:GetAttribute("RideDuration")
		if na and nb and t0 and d and d > 0 then
			local n = math.round(na + (nb - na) * math.clamp((t - t0) / d, 0, 1))
			return LABEL[n] or tostring(n), b
		end
	end
	local floor = s:GetAttribute("Floor")
	return floor or "", floor
end

local function setText(label: Instance?, text: string)
	if label and label.Text ~= text then
		label.Text = text
	end
end

-- ---------------------------------------------------------------- tagged parts
local leaves = {} -- leaf -> the CFrame it was first seen at
local displays = {} -- display part -> true
local strips = {} -- held strip member -> true
local callPanels = {} -- call panel part -> true

local function watch(tag: string, set, value: (Instance) -> any)
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		if part:IsA("BasePart") then
			set[part] = value(part)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		set[part] = nil
	end)
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") then
			set[part] = value(part)
		end
	end
end
watch(cfg("LeafTag"), leaves, function(part)
	return part.CFrame
end)
watch(cfg("DisplayTag"), displays, function()
	return true
end)
watch(cfg("CallTag"), callPanels, function()
	return true
end)
watch(cfg("HeldTag"), strips, function()
	return true
end)

-- the held strips: each pulses while its car is held (and, at a landing, stands there), else HeldOff
local HELD, HELD_PULSE = cfg("HeldAttribute"), cfg("HeldPulse")
local HELD_OFF, HELD_LIT = cfg("HeldOff"), cfg("HeldLit")
local function held(t: number)
	local glow = HELD_OFF:Lerp(HELD_LIT, (1 - math.cos(2 * math.pi * t / HELD_PULSE)) / 2)
	for strip in strips do
		local s = cars:FindFirstChild(strip:GetAttribute("LiftCar") or "")
		local on = s ~= nil and s:GetAttribute(HELD) == true
		local floor = strip:GetAttribute("LiftFloor")
		if on and floor and (s:GetAttribute("Floor") ~= floor or s:GetAttribute("Riding")) then
			on = false
		end
		local colour = if on then glow else HELD_OFF
		if strip.Color ~= colour then
			strip.Color = colour
		end
	end
end

local function doors(t: number)
	for leaf, first in leaves do
		local s = cars:FindFirstChild(leaf:GetAttribute("LiftCar") or "")
		local slide = leaf:GetAttribute("LiftSlide")
		if s and slide then
			local floor = leaf:GetAttribute("LiftFloor")
			local shut, f = first, 0
			if floor then
				if s:GetAttribute("Floor") == floor and not s:GetAttribute("Riding") then
					f = doorFrac(s, t)
				end
			else
				local cab = leaf.Parent and leaf.Parent:IsA("Model") and leaf.Parent.PrimaryPart
				local offset = leaf:GetAttribute("LiftShut")
				shut = if cab and offset then cab.CFrame * offset else first
				f = doorFrac(s, t)
			end
			local goal = shut + slide * f
			if leaf.CFrame ~= goal then
				leaf.CFrame = goal
			end
		end
	end
end

-- the arrow's march (Kit.Display, from ReplicatedStorage.DalbitDisplay; LiftGui.arrowAt, on the server clock so every
-- arrow steps together): the arrow's top in its box, a share of the box's height
local LiftGui = require(folder:WaitForChild("LiftGui"))
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local ARROW_ROWS = #string.split(look:GetAttribute("Arrow"), ",")
local ARROW_TRAVEL, ARROW_PERIOD = look:GetAttribute("ArrowTravel"), look:GetAttribute("ArrowPeriod")
local ARROW_BOX = LiftGui.box(ARROW_ROWS, ARROW_TRAVEL)

-- car state s's arrow way (1 up, -1 down, 0 none) and its top's share of the box at time t
local function march(s: Instance, t: number): (number, number)
	local dir = s:GetAttribute("Dir") or 0
	local row = LiftGui.arrowAt(t, dir, s:GetAttribute("Riding") == true, ARROW_ROWS, ARROW_TRAVEL, ARROW_PERIOD)
	return dir, row / ARROW_BOX
end

-- the inverted look (Kit.Display's InvertField and InvertInk, faded over InvertFade) in the door states
-- Kit.Lifts.InvertStates
local INVERT_STATES = {}
for _, state in string.split(cfg("InvertStates"), ",") do
	INVERT_STATES[state] = true
end
local INK, INVERT_INK = look:GetAttribute("Led"), look:GetAttribute("InvertInk")
local FADE = TweenInfo.new(look:GetAttribute("InvertFade"))
local inverted = setmetatable({}, { __mode = "k" }) -- display part -> whether it shows the inverted look

-- whether display plate (of car state s) takes the inverted look: its car's doors in an InvertStates state, and over a
-- landing door (LiftFloor) only while the car stands at that floor
local function invertOf(plate: BasePart, s: Instance): boolean
	local floor = plate:GetAttribute("LiftFloor")
	if floor and (s:GetAttribute("Floor") ~= floor or s:GetAttribute("Riding")) then
		return false
	end
	return INVERT_STATES[s:GetAttribute("DoorState")] == true
end

-- display gui to the inverted look or back: its Field solid or clear, its words and dots in InvertInk or Led; faded,
-- or at once on a display first seen (streamed in)
local function invert(gui: SurfaceGui, on: boolean, fade: boolean)
	local function set(o: Instance, props)
		if fade then
			TweenService:Create(o, FADE, props):Play()
		else
			for k, v in props do
				(o :: any)[k] = v
			end
		end
	end
	local ink = if on then INVERT_INK else INK
	for _, o in gui:GetDescendants() do
		if o.Name == "Field" and o:IsA("Frame") then
			set(o, { BackgroundTransparency = if on then 0 else 1 })
		elseif o:IsA("TextLabel") then
			set(o, { TextColor3 = ink })
		elseif o:IsA("Frame") then
			set(o, { BackgroundColor3 = ink })
		end
	end
end

local function boards(t: number)
	for plate in displays do
		local s = cars:FindFirstChild(plate:GetAttribute("LiftCar") or "")
		local gui = plate:FindFirstChildOfClass("SurfaceGui")
		if s and gui then
			local on = invertOf(plate, s)
			if inverted[plate] ~= on then
				invert(gui, on, inverted[plate] ~= nil)
				inverted[plate] = on
			end
			local text, floor = shown(s, t)
			local ko, en = names(floor)
			setText(gui:FindFirstChild("Number"), text)
			setText(gui:FindFirstChild("Name"), if floor then ko .. " " .. en else "")
			local box = gui:FindFirstChild("ArrowBox")
			if box then
				local dir, k = march(s, t)
				local at = UDim2.fromScale(0, k)
				for _, a in box:GetChildren() do
					local on = (a.Name == "Up" and dir > 0) or (a.Name == "Down" and dir < 0)
					if a.Visible ~= on then
						a.Visible = on
					end
					if on and a.Position ~= at then
						a.Position = at
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- the HUD
local function kit(name: string): any
	return look:GetAttribute(name)
end
local LED, LED_DIM = kit("Led"), kit("LedDim")
local FACE = Font.new(kit("LabelFont"), Enum.FontWeight[kit("LabelFontWeight")]) -- all the lift text
local RING_WIDTH = kit("RingWidth")
local HUD = setmetatable({}, { -- Kit.Lifts.Hud's values, read from Config by name, for LiftGui
	__index = function(_, name)
		return cfg(name)
	end,
})

local gui = Instance.new("ScreenGui")
gui.Name = "LiftHud"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- a line round `parent`'s border in `color` at `transparency`, RingWidth wide
local function ring(parent: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = RING_WIDTH
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- the black-glass panel with its edge line
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.BackgroundColor3 = kit("Glass")
panel.BackgroundTransparency = kit("GlassTransparency")
panel.BorderSizePixel = 0
panel.Parent = gui
ring(panel, kit("GlassEdge"), kit("GlassEdgeTransparency"))
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = cfg("Aspect")
aspect.DominantAxis = Enum.DominantAxis.Height
aspect.Parent = panel
local pad = Instance.new("UIPadding")
local p = UDim.new(cfg("Pad"), 0)
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
pad.Parent = panel
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Vertical
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(cfg("Gap"), 0)
list.Parent = panel

-- LED text in `font`, scaled to its box
local function text(parent: Instance, name: string, font: Font, x: number, w: number, y: number, h: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.BackgroundTransparency = 1
	t.FontFace = font
	t.TextScaled = true
	t.TextColor3 = LED
	t.Text = ""
	t.Parent = parent
	return t
end

-- a flush black-glass button with its ring at rest
local function button(name: string, order: number, w: number, x: number): (TextButton, UIStroke)
	local b = Instance.new("TextButton")
	b.Name = name
	b.LayoutOrder = order
	b.Size = UDim2.fromScale(w, 1)
	b.Position = UDim2.fromScale(x, 0)
	b.BackgroundColor3 = kit("Button")
	b.BackgroundTransparency = kit("ButtonTransparency")
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.FontFace = FACE
	b.TextScaled = true
	b.TextColor3 = LED
	b.TextTransparency = LED_DIM
	b.Text = ""
	return b, ring(b, kit("Ring"), kit("RingTransparency"))
end

local current = nil -- the car the player is in (its state Configuration's name), or nil

local title = Instance.new("Frame")
title.Name = "Title"
title.LayoutOrder = 0
title.BackgroundTransparency = 1
title.Parent = panel
local split = cfg("TitleSplit")
local titleFloor = text(title, "Floor", FACE, 0, split, 0, 1)

-- A frame named `name` in `parent`, filling it, of a dot symbol's lit dots (LiftGui.dots: rows, columns, lit), each
-- a Led square at `transparency`; flipped top to bottom when `flip`.
local function dots(parent: Instance, name: string, rows: number, columns: number, lit: { { number } }, flip: boolean,
	transparency: number): Frame
	local g = Instance.new("Frame")
	g.Name = name
	g.Size = UDim2.fromScale(1, 1)
	g.BackgroundTransparency = 1
	for _, dot in lit do
		local r = if flip then rows + 1 - dot[1] else dot[1]
		local d = Instance.new("Frame")
		d.Position = UDim2.fromScale((dot[2] - 1) / columns, (r - 1) / rows)
		d.Size = UDim2.fromScale(1 / columns, 1 / rows)
		d.BackgroundColor3 = LED
		d.BackgroundTransparency = transparency
		d.BorderSizePixel = 0
		d.Parent = g
	end
	g.Parent = parent
	return g
end

-- The title's arrow: Kit.Display's dots (an Up and a Down glyph, one shown while the car has a direction) in a box of
-- square dots, as tall as the title, the arrow ArrowTravel of its height shorter than the box; the glyph's place in
-- the box is LiftGui.arrowAt's, in whole dot rows.
local arrowRows, arrowColumns, arrowLit = LiftGui.dots(kit("Arrow"))
local arrowCell = Instance.new("Frame")
arrowCell.Name = "Arrow"
arrowCell.Position = UDim2.fromScale(split, 0)
arrowCell.Size = UDim2.fromScale(1 - split, 1)
arrowCell.BackgroundTransparency = 1
arrowCell.Parent = title
local arrowBox = Instance.new("Frame")
arrowBox.Name = "Box"
arrowBox.AnchorPoint = Vector2.new(0.5, 0.5)
arrowBox.Position = UDim2.fromScale(0.5, 0.5)
arrowBox.Size = UDim2.fromScale(1, 1)
arrowBox.BackgroundTransparency = 1
arrowBox.Parent = arrowCell
local boxAspect = Instance.new("UIAspectRatioConstraint")
boxAspect.AspectRatio = arrowColumns / ARROW_BOX -- square dots
boxAspect.Parent = arrowBox
local glyphs = {} -- 1 (up) and -1 (down) -> the glyph's frame
for _, dir in { 1, -1 } do
	local g = dots(arrowBox, if dir > 0 then "Up" else "Down", arrowRows, arrowColumns, arrowLit, dir < 0, 0)
	g.Size = UDim2.fromScale(1, arrowRows / ARROW_BOX)
	g.Visible = false
	glyphs[dir] = g
end

-- the title's arrow for car state s at server time t: its direction's glyph, marching while the car rides, still at
-- the middle of its box otherwise
local function arrow(s: Instance, t: number)
	local dir = s:GetAttribute("Dir") or 0
	for d, g in glyphs do
		g.Visible = d == math.sign(dir)
	end
	local g = glyphs[math.sign(dir)]
	if g then
		local row = LiftGui.arrowAt(t, dir, s:GetAttribute("Riding") == true, ARROW_ROWS, ARROW_TRAVEL, ARROW_PERIOD)
		g.Position = UDim2.fromScale(0, row / ARROW_BOX)
	end
end

-- the floor buttons' frame: the grid of FloorColumns columns, the highest floor first, filled row by row
local floors = Instance.new("Frame")
floors.Name = "Floors"
floors.LayoutOrder = 1
floors.BackgroundTransparency = 1
floors.Parent = panel

local floorButtons = {} -- floor key -> { button, ring, labels, lit, slot }
local share = cfg("NumberShare")
for i, key in FLOORS do
	-- highest first, as on a lift's panel: slot 1 is the highest
	local slot = #FLOORS - i + 1
	local b, r = button("Floor_" .. key, slot, 1, 0)
	local _, en = names(key) -- screen UI is English only (docs/ops/rules.md "Screen UI")
	local labels = {
		text(b, "Number", FACE, 0, share, 0, 1),
		text(b, "En", FACE, share, 1 - share, 0, 1),
	}
	labels[1].Text, labels[2].Text = key, en
	for _, label in labels do
		label.TextTransparency = LED_DIM
	end
	b.Activated:Connect(function()
		if current then
			request:FireServer(current, ACTION_FLOOR, key)
		end
	end)
	b.Parent = floors
	floorButtons[key] = { button = b, ring = r, labels = labels, lit = false, slot = slot }
end

local doorRow = Instance.new("Frame")
doorRow.Name = "Doors"
doorRow.LayoutOrder = 2
doorRow.BackgroundTransparency = 1
doorRow.Parent = panel
local half = (1 - cfg("DoorGap")) / 2
-- each door button's symbol (Kit.Display's DoorOpen and DoorClose, in the arrow's dots) centred in it, DoorSymbol of
-- its height tall, its dots at LedDim as any button at rest
for _, d in { { name = "Open", symbol = kit("DoorOpen"), action = ACTION_OPEN, x = 0 },
	{ name = "Close", symbol = kit("DoorClose"), action = ACTION_CLOSE, x = 1 - half } } do
	local b = button(d.name, 0, half, d.x)
	local rows, columns, lit = LiftGui.dots(d.symbol)
	local box = Instance.new("Frame")
	box.Name = "Symbol"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(1, cfg("DoorSymbol"))
	box.BackgroundTransparency = 1
	box.Parent = b
	local boxShape = Instance.new("UIAspectRatioConstraint")
	boxShape.AspectRatio = columns / rows -- square dots
	boxShape.DominantAxis = Enum.DominantAxis.Height
	boxShape.Parent = box
	dots(box, "Dots", rows, columns, lit, false, LED_DIM)
	b.Activated:Connect(function()
		if current then
			request:FireServer(current, d.action)
		end
	end)
	b.Parent = doorRow
end

-- the layout the panel is in: small or not (nil before the first fit)
local laidSmall: boolean? = nil

-- lays the panel out for the ScreenGui's usable height (px, under the topbar's inset): LiftGui's small layout while it
-- is under Kit.Lifts.Hud.SmallBelow, else the desktop one. Every size is a share, so only crossing SmallBelow changes
-- anything.
local function fit(usable: number)
	local small = LiftGui.isSmall(usable, HUD)
	if small == laidSmall then
		return
	end
	laidSmall = small
	local l = LiftGui.layout(small, #FLOORS, HUD)
	local atRight = cfg("Side") == "Right" -- Kit.Lifts.Hud.Side: "Left" or "Right"
	-- centred in the usable height, or the small layout's bottom edge SmallBottom up from the bottom
	local atBottom = if small then 1 else 1 / 2
	panel.AnchorPoint = Vector2.new(if atRight then 1 else 0, atBottom)
	panel.Position = UDim2.fromScale(
		if atRight then 1 - cfg("Margin") else cfg("Margin"),
		if small then 1 - cfg("SmallBottom") else 1 / 2
	)
	panel.Size = UDim2.fromScale(1 - 2 * cfg("Margin"), l.height)
	aspect.AspectRatio = l.aspect
	title.Size = UDim2.fromScale(1, l.unit * cfg("TitleRows"))
	floors.Size = UDim2.fromScale(1, l.floorsHeight)
	doorRow.Size = UDim2.fromScale(1, l.unit)
	for _, entry in floorButtons do
		local x, y, w, h = LiftGui.slot(l, entry.slot, HUD)
		entry.button.Size = UDim2.fromScale(w, h)
		entry.button.Position = UDim2.fromScale(x, y)
	end
end
fit(0)

gui.Parent = player:WaitForChild("PlayerGui")

-- a floor button lit (its ring RingLit, its labels full Led) or at rest (its ring Ring, its labels LedDim)
local function light(entry, lit: boolean)
	if entry.lit == lit then
		return
	end
	entry.lit = lit
	entry.ring.Color = if lit then kit("RingLit") else kit("Ring")
	entry.ring.Transparency = if lit then 0 else kit("RingTransparency")
	for _, label in entry.labels do
		label.TextTransparency = if lit then 0 else LED_DIM
	end
end

-- ---------------------------------------------------------------- the ride's rumble
local Rumble = require(folder:WaitForChild("Rumble"))
local RUMBLE = setmetatable({}, { -- Rumble's values (Kit.Lifts.Rumble and RideFar), read from Config by name
	__index = function(_, name)
		return cfg(name)
	end,
})
local UNDO, SHAKE = "LiftRumbleUndo", "LiftRumble" -- the render step bindings' names
local shaking = false -- bound
local applied, shaken = CFrame.identity, nil -- the offset laid on, and the camera it is on

-- the car state the player is riding in, while their character is alive with a root
local function riding(): Instance?
	local s = cars:FindFirstChild(player:GetAttribute(cfg("PlayerAttribute")) or "")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if s and s:GetAttribute("Riding") and humanoid and humanoid.Health > 0 and humanoid.RootPart then
		return s
	end
	return nil
end

-- takes the offset back off the camera it was laid on
local function undo()
	if shaken and applied ~= CFrame.identity then
		shaken.CFrame *= applied:Inverse()
	end
	applied, shaken = CFrame.identity, nil
end

local function stopRumble()
	if shaking then
		shaking = false
		RunService:UnbindFromRenderStep(UNDO)
		RunService:UnbindFromRenderStep(SHAKE)
	end
	undo()
end

local function startRumble()
	if shaking then
		return
	end
	shaking = true
	-- before the camera's update: last frame's offset off, so the camera works from its own CFrame
	RunService:BindToRenderStep(UNDO, Enum.RenderPriority.Camera.Value - 1, undo)
	-- after it: this frame's offset on, at the ride's time on the server clock
	RunService:BindToRenderStep(SHAKE, Enum.RenderPriority.Camera.Value + 1, function()
		local s = riding()
		local camera = workspace.CurrentCamera
		if not (s and camera) then
			stopRumble()
			return
		end
		local t0, d = s:GetAttribute("RideT0"), s:GetAttribute("RideDuration")
		if t0 and d then
			local x, y, roll = Rumble.at(workspace:GetServerTimeNow() - t0, d, RUMBLE)
			applied, shaken = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll), camera
			camera.CFrame *= applied
		end
	end)
end

-- a death, a departing character or a new one takes the rumble off at once
local function watchCharacter(character: Model)
	stopRumble()
	character:WaitForChild("Humanoid").Died:Connect(stopRumble)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(stopRumble)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

-- every call panel's prompt on, or off while the player is in a car; looked up each frame, as a panel streamed in again
-- is a fresh copy with its prompt on
local function prompts(on: boolean)
	for part in callPanels do
		local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt and prompt.Enabled ~= on then
			prompt.Enabled = on
		end
	end
end

local function hud(t: number)
	current = player:GetAttribute(cfg("PlayerAttribute"))
	local s = current and cars:FindFirstChild(current)
	gui.Enabled = s ~= nil
	prompts(current == nil)
	-- none for a player with reduce motion on (the player attribute Config's ReduceMotion names; Kit.Settings)
	local calm = cfg("ReduceMotion")
	if riding() and not (calm and player:GetAttribute(calm) == true) then
		startRumble()
	else
		stopRumble()
	end
	if not s then
		return
	end
	fit(gui.AbsoluteSize.Y)
	local label = shown(s, t)
	setText(titleFloor, label)
	arrow(s, t)
	local calls = {}
	for _, key in string.split(s:GetAttribute("Calls") or "", ",") do
		calls[key] = true
	end
	for key, entry in floorButtons do
		light(entry, calls[key] == true)
	end
end

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	doors(t)
	boards(t)
	held(t)
	hud(t)
end)
