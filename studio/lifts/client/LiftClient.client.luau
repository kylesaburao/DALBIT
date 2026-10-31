-- The lifts on each client (phase 5o; docs/detail-notes/5o/lifts.md): the doors' slide, the landing displays and the
-- car HUD, all drawn from the server's attributes (ServerScriptService.DalbitLifts.Lifts' header has the contract) on
-- the shared clock, workspace:GetServerTimeNow(). Values come from ReplicatedStorage.DalbitLifts.Config (Kit.Lifts)
-- and the HUD's look from ReplicatedStorage.DalbitDisplay (Kit.Display).
--
-- Doors. Every leaf and seam strip tagged LeafTag slides LiftSlide times the fraction its car's doors are open: a
-- landing's (with LiftFloor) only while its car stands at that floor, from the CFrame it was first seen at (the
-- server never moves it); a car's from its Cab's CFrame times LiftShut, and one with LiftServes (the service car's
-- gates: the floors whose landing door its wall meets, comma-separated) only while the car stands at one of those
-- floors. LiftSlide is any world offset: the passenger leaves slide sideways, the service lift's leaves and gates rise.
-- Linear in time, as the dispatch reckons a reopening door. Client-side CFrames only, so nothing replicates; a leaf
-- streamed out and in again is a fresh, shut copy and is picked up by its tag.
-- Displays. Every display tagged DisplayTag (over each landing door and in each car) shows its car's number (its
-- state's Number), its car's floor (during a ride the number runs from the start floor's to the destination's, by the
-- floors' numbers: G counts as GroundN and shows G; LiftGui.floor puts the display's FloorUnit after a numeral), its
-- direction arrow (LiftGui's triangle: gliding the way the car goes and fading in and out while it rides, LiftGui.glide
-- on the shared clock; still and full otherwise, or while the player has reduce motion on), and the Korean and English
-- names of that floor (the destination's during a ride) after it on the same baseline (one row, laid out by
-- LiftBuild). A landing display (LiftFloor) whose car is the one assigned to a hall call at its floor (its Halls, read
-- in ReplicatedStorage.DalbitLifts' Halls) pulses its car's number while the car comes (LiftGui.pulse; steady with
-- reduce motion on). While its car's doors are in a Kit.Lifts.InvertStates state (opening or open, waiting for
-- passengers), a landing display whose car stands at its floor, and the car's own, fade over Kit.Display.InvertFade
-- (on the clock) to the inverted look: the Field solid InvertField, the words, the rule and the arrow InvertInk; back
-- to black glass and Led as the doors start to close.
-- The arrow fades and the number pulses by colour, toward the screen's field (its part's colour, or InvertField), as
-- the arrow's frames overlap. The displays are SurfaceGuis, not screen UI: their own font and colours, their lines
-- marked "3D display" for the screen-text check (studio/gates/tests/screen_text_test.py).
-- Call LEDs. Every LED window tagged Config's CallLedTag (over each call panel's buttons) shows, for each of its rows
-- (a way, its Hall the Halls attribute of that way's call there), while that call is lit: its arrow, and the assigned
-- car's number (that car state's Number) once one is assigned, the two centred across for that number (the row's
-- LiftGui.ledAt places); dark while it is not lit. Both ways show when both are
-- lit; the server clears a call as its car opens there.
-- Held strips. Every member tagged HeldTag (round each landing door and each car's) pulses from HeldOff to HeldLit
-- and back every HeldPulse seconds (a cosine, on the shared clock, so every strip of a car throbs together) while its
-- car's HeldAttribute is set: in the car, and at a landing (LiftFloor) only while the car stands at that floor; else
-- it stays HeldOff. Client-side colour only, so nothing replicates.
-- HUD. While the player's attribute PlayerAttribute names a car: a panel ScreenMargin in from the screen's edge
-- Kit.Lifts.Hud.Side names, in the house UI kit's look (ReplicatedStorage.DalbitDisplay, Kit.Display): black glass
-- with a faint LED edge and CornerRadius corners; the title, the current floor (TitleTextSize; while the car's Loading,
-- LoadingText at ChipTextSize in its place) and the arrow, LiftGui's triangle in a CanvasGroup (faded as one by its
-- GroupTransparency, as the frames overlap), which glides in the car's direction, fading in and out, while it rides
-- and rests full otherwise or with reduce motion on (LiftGui.glide, on the shared clock); a pill button per floor the
-- car serves (its state's Floors: the service car's are its own; highest first, in FloorColumns columns filled row by
-- row: its number and its English name; re-laid when the player is in a car serving other floors); and door open and
-- door close, each a centre bar with a chevron each side pointing out from it or in to it. Every word goes through ReplicatedStorage.DalbitPlayer.HudText
-- (LabelFont, capitals, a text role); a glyph takes its role's colour. Every button is flush black glass with a ring;
-- a floor that is one of the car's calls is lit (its ring RingLit, its labels Primary), the rest at rest (the ring
-- Ring, the labels and the door symbols Secondary). The buttons fire LiftRequest (car, "Floor", floor), (car, "Open")
-- and (car, "Close"). Sized by Kit.Display's spacing system in GUI units under a UIScale (the house HUDs' scale by
-- the viewport's height), laid out by LiftGui.place: centred in the usable height (the ScreenGui's, under the
-- topbar's inset), or, while that height is under Kit.Lifts.Hud.SmallBelow, the small layout (SmallColumns columns,
-- its bottom SmallBottom of the height up from the screen's bottom), re-laid whenever the viewport or the usable
-- screen changes. Buttons take touch, mouse and gamepad (Activated).
-- Calls. While PlayerAttribute names a car (the server's Scan finds the player aboard it), every call panel's
-- ProximityPrompts (one a way, on the parts tagged CallTag) are turned off locally, and back on once it names none: no
-- calls from inside a car (the server ignores a rider's call too).
-- Rumble. While the player's car is Riding and their character is alive, the camera takes the ride's jolt, rumble and
-- settle (ReplicatedStorage.DalbitLifts.Rumble, from the car's RideT0 and RideDuration): bound to the render step just
-- after the camera's update, laid on its fresh CFrame each frame, and taken back off just before the next update, so
-- the camera's own control and zoom never see it and it never accumulates. Unbound, with the offset taken off, as soon
-- as the ride ends, the player leaves the car (the HUD hides), or the character dies or respawns.
-- Loading (brief 26 item 12). While the player's car (PlayerAttribute's, else the car of the ride last seen) carries a
-- Ride number (the server's arrival wait: from the ride's start until the destination is ready), the client watches
-- its destination (RideTo while riding, Floor once landed Loading, as first seen for that ride): once one of the car's landing leaves
-- at that floor (LeafTag, LiftFloor) has been present for LoadQuiet seconds, and at most LoadQuietMost instances have
-- arrived under Workspace in the last LoadQuiet, it fires LiftRequest (car, "Loaded", ride) once for that ride. The leaf says the destination's stream has reached this client; the quiet says it has
-- ended. The server keeps the doors shut till then (Kit.Lifts.ArrivalLoadMax at most), the HUD reading LOADING.
-- Script (RunContext Client) at ReplicatedStorage.DalbitLifts.LiftClient. Mirror of studio/lifts/client/LiftClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder = script.Parent
local config = folder:WaitForChild("Config")
local cars = folder:WaitForChild("Cars")
local request = folder:WaitForChild("LiftRequest")
local player = Players.LocalPlayer

local function cfg(name: string): any
	return config:GetAttribute(name)
end

-- LiftRequest's actions and the door states, shared with Lifts
local ACTION_FLOOR, ACTION_OPEN, ACTION_CLOSE, ACTION_LOADED = "Floor", "Open", "Close", "Loaded"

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

-- whether key is one of list's comma-separated keys
local function listed(list: string, key: string?): boolean
	return key ~= nil and string.find("," .. list .. ",", "," .. key .. ",", 1, true) ~= nil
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

-- a 3D display's text (its SurfaceGui's own, not screen UI: HudText is the HUD's)
local function setText(label: Instance?, text: string)
	if label and label.Text ~= text then
		label.Text = text -- 3D display
	end
end

-- o's property prop to value, only when it changes (o may be missing: a display streamed in part)
local function set(o: Instance?, prop: string, value: any)
	if o and (o :: any)[prop] ~= value then
		(o :: any)[prop] = value
	end
end

-- ---------------------------------------------------------------- tagged parts
local leaves = {} -- leaf -> the CFrame it was first seen at
local displays = {} -- display part -> true
local strips = {} -- held strip member -> true
local callPanels = {} -- call panel part -> true
local leds = {} -- call LED window part -> true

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
local LED_TAG, HALLS = cfg("CallLedTag"), cfg("HallsName") -- Lifts' Config publishes both (Kit.Lifts)
if LED_TAG then
	watch(LED_TAG, leds, function()
		return true
	end)
end

-- the lit hall calls (ReplicatedStorage.DalbitLifts' Halls: per bank, floor and way, the assigned car's name, "" before
-- one is assigned; the car stays named while it stands open for the call, until its doors begin to close; absent
-- otherwise), or nil while the server publishes none
local function halls(): Instance?
	return if HALLS then folder:FindFirstChild(HALLS) else nil
end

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
				local serves = leaf:GetAttribute("LiftServes")
				if not serves or (not s:GetAttribute("Riding") and listed(serves, s:GetAttribute("Floor"))) then
					f = doorFrac(s, t)
				end
			end
			local goal = shut + slide * f
			if leaf.CFrame ~= goal then
				leaf.CFrame = goal
			end
		end
	end
end

-- the arrow's glide (Kit.Display, from ReplicatedStorage.DalbitDisplay; LiftGui.glide, on the server clock so every
-- arrow glides together)
local LiftGui = require(folder:WaitForChild("LiftGui"))
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function kit(name: string): any
	return look:GetAttribute(name)
end
local D = setmetatable({}, { -- Kit.Display's spacing system, glide, arrow and pulse, read by name, for LiftGui
	__index = function(_, name)
		return kit(name)
	end,
})
local GLIDE, PERIOD = kit("ArrowGlide"), kit("ArrowPeriod")
local TALL = 1 + GLIDE -- an arrow's box over its height (LiftBuild's ArrowBox)

-- the inverted look (Kit.Display's InvertField and InvertInk, faded over InvertFade) in the door states
-- Kit.Lifts.InvertStates
local INVERT_STATES = {}
for _, state in string.split(cfg("InvertStates"), ",") do
	INVERT_STATES[state] = true
end
local INK, INVERT_INK, INVERT_FIELD = kit("Led"), kit("InvertInk"), kit("InvertField")
local FADE = kit("InvertFade")

-- whether display plate (of car state s) takes the inverted look: its car's doors in an InvertStates state, and over a
-- landing door (LiftFloor) only while the car stands at that floor
local function invertOf(plate: BasePart, s: Instance): boolean
	local floor = plate:GetAttribute("LiftFloor")
	if floor and (s:GetAttribute("Floor") ~= floor or s:GetAttribute("Riding")) then
		return false
	end
	return INVERT_STATES[s:GetAttribute("DoorState")] == true
end

-- whether landing display plate's car (state s) is the one assigned to a hall call at its floor, or standing open for
-- one it served there: one of its Halls names that car
local function coming(plate: BasePart, s: Instance, lit: Instance?): boolean
	local list = plate:GetAttribute("Halls")
	if not (lit and list) then
		return false
	end
	for _, name in string.split(list, ",") do
		if lit:GetAttribute(name) == s.Name then
			return true
		end
	end
	return false
end

-- a display's parts (LiftBuild's names), found once a SurfaceGui
local seen = setmetatable({}, { __mode = "k" }) -- display part -> its record
local function record(plate: BasePart, gui: SurfaceGui)
	local rec = seen[plate]
	if rec and rec.gui == gui then
		return rec
	end
	local box = gui:FindFirstChild("ArrowBox")
	local arrows = {}
	for _, a in if box then box:GetChildren() else {} do
		local frames = {}
		for _, f in a:GetChildren() do
			if f:IsA("Frame") then
				table.insert(frames, f)
			end
		end
		table.insert(arrows, { frame = a, dir = a:GetAttribute("Dir") or 0, frames = frames })
	end
	local labels = {}
	for _, o in gui:GetChildren() do
		if o:IsA("TextLabel") and o.Name ~= "Car" then
			table.insert(labels, o)
		end
	end
	rec = {
		gui = gui,
		field = gui:FindFirstChild("Field"),
		rule = gui:FindFirstChild("Rule"),
		car = gui:FindFirstChild("Car"),
		number = gui:FindFirstChild("Number"),
		unit = gui:FindFirstChild("Unit"),
		name = gui:FindFirstChild("Name"),
		labels = labels, -- every word but the car's number, which may pulse
		arrows = arrows,
		on = nil, -- the inverted look it is fading to (nil: not drawn yet, so it takes the look at once)
		t0 = -math.huge, -- when that fade began
	}
	seen[plate] = rec
	return rec
end

-- every display at server time t; still: the player has reduce motion on
local function boards(t: number, still: boolean)
	local lit = halls()
	for plate in displays do
		local s = cars:FindFirstChild(plate:GetAttribute("LiftCar") or "")
		local gui = plate:FindFirstChildOfClass("SurfaceGui")
		if s and gui then
			local rec = record(plate, gui)
			-- the inverted look: how far toward it, faded on the clock (at once on a display first drawn)
			local on = invertOf(plate, s)
			if rec.on ~= on then
				rec.t0 = if rec.on == nil then -math.huge else t
				rec.on = on
			end
			local k = math.clamp((t - rec.t0) / FADE, 0, 1)
			local inv = if on then k else 1 - k
			local ink = INK:Lerp(INVERT_INK, inv)
			local field = plate.Color:Lerp(INVERT_FIELD, inv) -- what the screen shows behind the ink
			set(rec.field, "BackgroundTransparency", 1 - inv)
			set(rec.rule, "BackgroundColor3", ink)
			for _, label in rec.labels do
				set(label, "TextColor3", ink) -- 3D display
			end
			-- the car's number, pulsing while it comes to a hall call here
			local number = s:GetAttribute("Number")
			if number then
				setText(rec.car, number)
			end
			local share = if coming(plate, s, lit) then LiftGui.pulse(t, still, D) else 1
			set(rec.car, "TextColor3", field:Lerp(ink, share)) -- 3D display
			-- the floor, its unit and its names
			local text, floor = shown(s, t)
			local figure, unit = LiftGui.floor(text, plate:GetAttribute("FloorUnit") or "")
			setText(rec.number, figure)
			setText(rec.unit, unit)
			local ko, en = names(floor)
			setText(rec.name, if floor then LiftGui.names(ko, en) else "")
			-- the arrow: the car's way, gliding and fading while it rides
			local dir = s:GetAttribute("Dir") or 0
			local offset, glow = LiftGui.glide(t, dir, s:GetAttribute("Riding") == true and not still, PERIOD, GLIDE)
			local color = field:Lerp(ink, glow)
			local at = UDim2.fromScale(0, (1 - 1 / TALL) / 2 + offset / TALL)
			for _, a in rec.arrows do
				local shows = a.dir ~= 0 and a.dir == math.sign(dir)
				set(a.frame, "Visible", shows)
				if shows then
					set(a.frame, "Position", at)
					LiftGui.paint(a.frames, color)
				end
			end
		end
	end
end

-- every call LED: each row's arrow while its call is lit, and the assigned car's number once one is
local function lamps()
	local lit = halls()
	for led in leds do
		local gui = led:FindFirstChildOfClass("SurfaceGui")
		for _, row in if gui then gui:GetChildren() else {} do
			local hall = row:GetAttribute("Hall")
			if hall then
				local car = if lit then lit:GetAttribute(hall) else nil
				local arrow, number = row:FindFirstChild("Arrow"), row:FindFirstChild("Number")
				set(arrow, "Visible", car ~= nil)
				local s = if car and car ~= "" then cars:FindFirstChild(car) else nil
				local text = if s then s:GetAttribute("Number") or "" else ""
				setText(number, text)
				-- the line's content centred across for that number (LiftBuild's places, LiftGui.ledAt)
				local arrowAt, numberAt = LiftGui.ledAt(text)
				local a, n = row:GetAttribute(arrowAt), row:GetAttribute(numberAt)
				if a and n then
					set(arrow, "Position", UDim2.fromScale(a.X, a.Y))
					set(number, "Position", UDim2.fromScale(n.X, n.Y))
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- the HUD
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText"))
local HUD = setmetatable({}, { -- Kit.Lifts.Hud's values, read from Config by name, for LiftGui
	__index = function(_, name)
		return cfg(name)
	end,
})
local RING_WIDTH, WEIGHT = kit("RingWidth"), kit("GlyphWeight")
local ROUND = UDim.new(0.5, 0) -- a full round: buttons and the glyphs' bars

local gui = Instance.new("ScreenGui")
gui.Name = "LiftHud"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local uiScale = Instance.new("UIScale") -- the house HUDs' scale (LiftGui.scale); every size below is in GUI units
uiScale.Parent = gui

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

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

-- a glyph's bars (LiftGui's) in a frame `size` square named `name`, centred in `parent`, in text role `role`'s
-- colour (a glyph reads as text)
local function glyph(parent: Instance, name: string, bars: { LiftGui.Bar }, w: number, h: number, role: string): Frame
	local g = Instance.new("Frame")
	g.Name = name
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale(0.5, 0.5)
	g.Size = UDim2.fromOffset(w, h)
	g.BackgroundTransparency = 1
	for _, b in bars do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, b.x, 0.5, b.y)
		bar.Size = UDim2.fromOffset(b.length, WEIGHT)
		bar.Rotation = b.rotation
		bar.BackgroundColor3 = kit("Text" .. role)
		bar.BackgroundTransparency = kit("Text" .. role .. "Transparency")
		bar.BorderSizePixel = 0
		corner(bar, ROUND)
		bar.Parent = g
	end
	g.Parent = parent
	return g
end

-- the black-glass panel with its edge line
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.BackgroundColor3 = kit("Glass")
panel.BackgroundTransparency = kit("GlassTransparency")
panel.BorderSizePixel = 0
panel.Parent = gui
corner(panel, UDim.new(0, kit("CornerRadius")))
ring(panel, kit("GlassEdge"), kit("GlassEdgeTransparency"))

-- a flush black-glass pill button with its ring at rest
local function button(name: string, parent: Instance): (TextButton, UIStroke)
	local b = HudText.new("TextButton", nil) :: TextButton
	b.Name = name
	b.BackgroundColor3 = kit("Button")
	b.BackgroundTransparency = kit("ButtonTransparency")
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local r = ring(b, kit("Ring"), kit("RingTransparency"))
	b.Parent = parent
	return b, r
end

local current = nil -- the car the player is in (its state Configuration's name), or nil

-- the title: the current floor at TitleTextSize, ChipPaddingX in as the buttons' numbers, and the arrow at the right
local title = Instance.new("Frame")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Parent = panel
local titleFloor = HudText.new("TextLabel", title, { size = "Title" }) :: TextLabel
titleFloor.Name = "Floor"
titleFloor.TextXAlignment = Enum.TextXAlignment.Left
-- in the floor's place while the car is Loading (landed, its doors shut till the riders' destination has streamed in):
-- LoadingText at the chips' size, so the word fits where the floor's few digits stand
local titleLoading = HudText.new("TextLabel", title, { text = cfg("LoadingText") }) :: TextLabel
titleLoading.Name = "Loading"
titleLoading.TextXAlignment = Enum.TextXAlignment.Left
titleLoading.Visible = false
-- the arrow's glide: as tall as the title, as wide as the arrow; a CanvasGroup, so the arrow's overlapping frames fade
-- as one (its GroupTransparency)
local arrowCell = Instance.new("CanvasGroup")
arrowCell.Name = "Arrow"
arrowCell.BackgroundTransparency = 1
arrowCell.Parent = title
local glyphs = {} -- 1 (up) and -1 (down) -> the arrow's frame, drawn by fit at the layout's arrow size

-- the floor buttons' grid: the highest floor first, filled row by row
local floors = Instance.new("Frame")
floors.Name = "Floors"
floors.BackgroundTransparency = 1
floors.Parent = panel

local floorButtons = {} -- floor key -> { button, ring, labels, lit, slot }: every live floor's, shown for the cars
-- serving it
for _, key in FLOORS do
	local b, r = button("Floor_" .. key, floors)
	local _, en = names(key) -- screen UI is English only (docs/ops/rules.md "Screen UI")
	local labels = {
		HudText.new("TextLabel", b, { text = key, role = "Secondary" }),
		HudText.new("TextLabel", b, { text = en, role = "Secondary" }),
	}
	labels[1].Name, labels[2].Name = "Number", "En"
	for _, label in labels do
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	b.Activated:Connect(function()
		if current then
			request:FireServer(current, ACTION_FLOOR, key)
		end
	end)
	floorButtons[key] = { button = b, ring = r, labels = labels, lit = false, slot = 0 }
end

-- the floors the player's car serves (its state's Floors, else every live floor): their buttons shown, highest first
-- (slot 1 is the highest, as on a lift's panel), the others hidden; and the widest number and English name among them
-- at ChipTextSize, which size every floor button. Set by serve when the car's floors change
local served, shownCount = nil, 0
local numberW, nameW = 0, 0
local laidFor = nil -- the last fit's viewport height, usable height and width and the served floors, as one key
local function serve(list: string)
	if list == served then
		return
	end
	served = list
	local keys = {}
	for _, key in FLOORS do
		if listed(list, key) then
			table.insert(keys, key)
		end
	end
	numberW, nameW = 0, 0
	for _, key in keys do
		local _, en = names(key)
		numberW = math.max(numberW, HudText.width(key, "Chip"))
		nameW = math.max(nameW, HudText.width(en, "Chip"))
	end
	for key, entry in floorButtons do
		local at = table.find(keys, key)
		entry.slot = if at then #keys - at + 1 else 0
		entry.button.Visible = at ~= nil
	end
	shownCount = #keys
	laidFor = nil
end
serve(cfg("Floors"))

local doorRow = Instance.new("Frame")
doorRow.Name = "Doors"
doorRow.BackgroundTransparency = 1
doorRow.Parent = panel
local doorButtons = {} -- door open and door close, each with its symbol centred in it at rest (Secondary)
for _, d in { { name = "Open", action = ACTION_OPEN, open = true }, { name = "Close", action = ACTION_CLOSE, open = false } } do
	local b = button(d.name, doorRow)
	b.Activated:Connect(function()
		if current then
			request:FireServer(current, d.action)
		end
	end)
	table.insert(doorButtons, { button = b, open = d.open })
end

-- Lays the HUD out for the viewport's height (its scale), the usable screen (the ScreenGui's size, under the
-- topbar's inset) and the served floors (serve), by LiftGui.place; only when one of them changes.
local function fit()
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else kit("ReferenceHeight")
	local size = gui.AbsoluteSize
	local key = string.format("%g %g %g %s", viewH, size.Y, size.X, served)
	if key == laidFor then
		return
	end
	laidFor = key
	local at = LiftGui.place(viewH, size.Y, size.X, shownCount, numberW, nameW, HUD, D)
	local l = at.layout
	local pad, chipH, chipPad, gap = D.PanelPadding, D.ChipHeight, D.ChipPaddingX, D.RowGap
	uiScale.Scale = at.scale
	panel.Position = UDim2.fromOffset(at.left, at.top)
	panel.Size = UDim2.fromOffset(l.panelW, l.panelH)
	title.Position = UDim2.fromOffset(pad, pad)
	title.Size = UDim2.fromOffset(l.gridW, chipH)
	titleFloor.Position = UDim2.fromOffset(chipPad, 0)
	titleFloor.Size = UDim2.new(1, -2 * chipPad - l.arrowW, 1, 0)
	titleLoading.Position = titleFloor.Position
	titleLoading.Size = titleFloor.Size
	arrowCell.Position = UDim2.new(1, -chipPad - l.arrowW, 0, 0)
	arrowCell.Size = UDim2.new(0, l.arrowW, 1, 0)
	for dir, g in glyphs do
		g:Destroy()
		glyphs[dir] = nil
	end
	for _, dir in { 1, -1 } do
		local g = Instance.new("Frame")
		g.Name = if dir > 0 then "Up" else "Down"
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Size = UDim2.fromOffset(l.arrowW, l.arrow)
		g.BackgroundTransparency = 1
		g.Visible = false
		-- in the Primary role's colour (a glyph reads as text); its transparency is the group's
		LiftGui.draw(g, LiftGui.triangle(l.arrow, dir, D), kit("TextPrimary"))
		g.Parent = arrowCell
		glyphs[dir] = g
	end
	floors.Position = UDim2.fromOffset(pad, pad + chipH + D.SectionGap)
	floors.Size = UDim2.fromOffset(l.gridW, l.floorsH)
	for _, entry in floorButtons do
		local x, y, w, h = LiftGui.slot(l, math.max(entry.slot, 1), D)
		entry.button.Position = UDim2.fromOffset(x, y)
		entry.button.Size = UDim2.fromOffset(w, h)
		entry.labels[1].Position = UDim2.fromOffset(chipPad, 0)
		entry.labels[1].Size = UDim2.new(0, numberW, 1, 0)
		entry.labels[2].Position = UDim2.fromOffset(chipPad + numberW + gap, 0)
		entry.labels[2].Size = UDim2.new(1, -(2 * chipPad + numberW + gap), 1, 0)
	end
	doorRow.Position = UDim2.fromOffset(pad, pad + chipH + D.SectionGap + l.floorsH + D.SectionGap)
	doorRow.Size = UDim2.fromOffset(l.gridW, chipH)
	for i, entry in doorButtons do
		entry.button.Position = UDim2.fromOffset((i - 1) * (l.doorW + gap), 0)
		entry.button.Size = UDim2.fromOffset(l.doorW, chipH)
		local old = entry.button:FindFirstChild("Symbol")
		if old then
			old:Destroy()
		end
		local bars, w = LiftGui.door(l.door, WEIGHT, entry.open)
		glyph(entry.button, "Symbol", bars, w, l.door, "Secondary")
	end
end

-- the title's arrow for car state s at server time t: its direction's triangle, gliding while the car rides (LiftGui.glide,
-- on the shared clock), resting in place and full otherwise or when still (reduce motion); faded by the group
local LIT = kit("TextPrimaryTransparency")
local function arrow(s: Instance, t: number, still: boolean)
	local dir = s:GetAttribute("Dir") or 0
	for d, g in glyphs do
		g.Visible = d == math.sign(dir)
	end
	local g = glyphs[math.sign(dir)]
	if g then
		local offset, lit = LiftGui.glide(t, dir, s:GetAttribute("Riding") == true and not still, PERIOD, GLIDE)
		g.Position = UDim2.new(0.5, 0, 0.5, offset * g.Size.Y.Offset)
		arrowCell.GroupTransparency = 1 - lit * (1 - LIT)
	end
end

gui.Parent = player:WaitForChild("PlayerGui")

-- a floor button lit (its ring RingLit, its labels Primary) or at rest (its ring Ring, its labels Secondary)
local function light(entry, lit: boolean)
	if entry.lit == lit then
		return
	end
	entry.lit = lit
	entry.ring.Color = if lit then kit("RingLit") else kit("Ring")
	entry.ring.Transparency = if lit then 0 else kit("RingTransparency")
	for _, label in entry.labels do
		HudText.role(label, if lit then "Primary" else "Secondary")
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

-- every call panel's prompts (one a way) on, or off while the player is in a car; looked up each frame, as a panel
-- streamed in again is a fresh copy with its prompts on
local function prompts(on: boolean)
	for part in callPanels do
		for _, prompt in part:GetDescendants() do
			if prompt:IsA("ProximityPrompt") and prompt.Enabled ~= on then
				prompt.Enabled = on
			end
		end
	end
end

-- whether the player has reduce motion on (the player attribute Config's ReduceMotion names; Kit.Settings): no
-- rumble, every arrow still and full, the car numbers steady
local function calm(): boolean
	local name = cfg("ReduceMotion")
	return name ~= nil and player:GetAttribute(name) == true
end

local function hud(t: number, still: boolean)
	current = player:GetAttribute(cfg("PlayerAttribute"))
	local s = current and cars:FindFirstChild(current)
	gui.Enabled = s ~= nil
	prompts(current == nil)
	if riding() and not still then
		startRumble()
	else
		stopRumble()
	end
	if not s then
		return
	end
	serve(s:GetAttribute("Floors") or cfg("Floors"))
	fit()
	local label = shown(s, t)
	HudText.text(titleFloor, label)
	local loading = s:GetAttribute("Loading") == true
	titleFloor.Visible = not loading
	titleLoading.Visible = loading
	arrow(s, t, still)
	local calls = {}
	for _, key in string.split(s:GetAttribute("Calls") or "", ",") do
		calls[key] = true
	end
	for key, entry in floorButtons do
		light(entry, calls[key] == true)
	end
end

-- ---------------------------------------------------------------- the arrival's load
local QUIET, QUIET_MOST = cfg("LoadQuiet"), cfg("LoadQuietMost")
local added = 0 -- instances arrived under Workspace since the last frame
workspace.DescendantAdded:Connect(function()
	added += 1
end)
local recent = {} -- { t, n } a frame: the instances that arrived by each frame within the last QUIET
local ride = nil -- the ride watched: { car, id, to, since (when its destination's landing was first present), sent }

-- whether one of car's landing leaves at floor is present (streamed in)
local function landed(car: string, floor: string): boolean
	for leaf in leaves do
		if leaf.Parent and leaf:GetAttribute("LiftCar") == car and leaf:GetAttribute("LiftFloor") == floor then
			return true
		end
	end
	return false
end

-- each frame: the arrivals counted; the player's ride's destination reported Loaded once it holds
local function load(t: number)
	table.insert(recent, { t, added })
	added = 0
	while recent[1][1] <= t - QUIET do
		table.remove(recent, 1)
	end
	local name = player:GetAttribute(cfg("PlayerAttribute")) or (ride and ride.car)
	local s = name and cars:FindFirstChild(name)
	local id = s and s:GetAttribute("Ride")
	if not id then
		ride = nil
		return
	end
	if not ride or ride.car ~= name or ride.id ~= id then
		-- the destination: RideTo while riding, Floor once landed loading; neither yet: not this frame
		local to = if s:GetAttribute("Riding") then s:GetAttribute("RideTo")
			elseif s:GetAttribute("Loading") then s:GetAttribute("Floor")
			else nil
		if not to then
			return
		end
		ride = { car = name, id = id, to = to, since = nil, sent = false }
	end
	if ride.sent then
		return
	end
	if not landed(name, ride.to) then
		ride.since = nil
		return
	end
	ride.since = ride.since or t
	if t - ride.since < QUIET then
		return -- the window wholly after the landing streamed in: it may come in the stream's first batch
	end
	local n = 0
	for _, entry in recent do
		n += entry[2]
	end
	if n <= QUIET_MOST then
		ride.sent = true
		request:FireServer(name, ACTION_LOADED, id)
	end
end

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	local still = calm()
	doors(t)
	boards(t, still)
	lamps()
	held(t)
	hud(t, still)
	load(t)
end)
