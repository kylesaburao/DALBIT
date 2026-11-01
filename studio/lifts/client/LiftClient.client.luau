--!strict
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
-- Every attribute, child, tag-name entry and remote action it reads is ReplicatedStorage.DalbitLifts.LiftNames'.
-- Script (RunContext Client) at ReplicatedStorage.DalbitLifts.LiftClient. Mirror of studio/lifts/client/LiftClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder = script.Parent
-- the names module's own name, before its table can be read (LiftNames.Module.Names)
local LIFT_NAMES = "LiftNames"
folder:WaitForChild(LIFT_NAMES) -- each sibling module is waited for (it may replicate after this script), then required
local N = require("./LiftNames")
local ATTR, CONFIG, ACTION, DOOR, PART, LOOK = N.Attr, N.Config, N.Action, N.Door, N.Part, N.Look
local config = folder:WaitForChild(N.Inst.Config)
local cars = folder:WaitForChild(N.Inst.Cars)
local request = folder:WaitForChild(N.Inst.Request) :: RemoteEvent
local player = Players.LocalPlayer

local function cfg(name: string): any
	return config:GetAttribute(name)
end

-- an instance's attribute (a car state's, ReplicatedStorage.DalbitLifts.Cars.<car>, or a tagged part's), as read
local function attr(o: Instance, name: string): any
	return o:GetAttribute(name)
end

local FLOORS = string.split(cfg(CONFIG.Floors), N.Separator) -- lowest first
local NUMBER: { [string]: number }, LABEL: { [number]: string } = {}, {} -- floor key -> its counter number; number
-- -> the key shown for it
for _, key in FLOORS do
	NUMBER[key] = cfg(N.Prefix.Number .. key)
	LABEL[NUMBER[key]] = key
end
-- the Korean and English names of floor key, empty for none
local NO_TEXT = ""
local function names(key: string?): (string, string)
	if key == nil then
		return NO_TEXT, NO_TEXT
	end
	local ko, en = cfg(N.Prefix.Ko .. key), cfg(N.Prefix.En .. key)
	return if ko ~= nil then ko else NO_TEXT, if en ~= nil then en else NO_TEXT
end

-- whether key is one of list's keys (joined by LiftNames.Separator)
local function listed(list: string, key: string?): boolean
	local sep = N.Separator
	return key ~= nil and string.find(sep .. list .. sep, sep .. key .. sep, 1, true) ~= nil
end

-- the fraction car state s's doors are open at time t
local function doorFrac(s: Instance, t: number): number
	local state = attr(s, ATTR.DoorState)
	if state == DOOR.Open then
		return 1
	elseif state == DOOR.Opening or state == DOOR.Closing then
		local from = attr(s, ATTR.DoorFrom) or 0
		local t0, d = attr(s, ATTR.DoorT0) or t, attr(s, ATTR.DoorDuration) or 0
		local k = if d > 0 then math.clamp((t - t0) / d, 0, 1) else 1
		return if state == DOOR.Opening then from + (1 - from) * k else from * (1 - k)
	end
	return 0
end

-- what car state s's counter shows at time t: the floor label, and the floor whose names go with it
local function shown(s: Instance, t: number): (string, string?)
	if attr(s, ATTR.Riding) then
		local a, b = attr(s, ATTR.RideFrom), attr(s, ATTR.RideTo)
		local na, nb = NUMBER[a], NUMBER[b]
		local t0, d = attr(s, ATTR.RideT0), attr(s, ATTR.RideDuration)
		if na ~= nil and nb ~= nil and t0 ~= nil and d ~= nil and d > 0 then
			local n = math.round(na + (nb - na) * math.clamp((t - t0) / d, 0, 1))
			local label = LABEL[n]
			return if label ~= nil then label else tostring(n), b
		end
	end
	local floor = attr(s, ATTR.Floor)
	return if floor ~= nil then floor else NO_TEXT, floor
end

-- a 3D display's text (its SurfaceGui's own, not screen UI: HudText is the HUD's)
local function setText(label: Instance?, text: string)
	local l = label :: TextLabel?
	if l ~= nil and l.Text ~= text then
		l.Text = text -- 3D display
	end
end

-- a display's GuiObject's property, set only when it changes (o may be missing: a display streamed in part)
local function setVisible(o: GuiObject?, value: boolean)
	if o ~= nil and o.Visible ~= value then
		o.Visible = value
	end
end
local function setPosition(o: GuiObject?, value: UDim2)
	if o ~= nil and o.Position ~= value then
		o.Position = value
	end
end
local function setBackgroundTransparency(o: GuiObject?, value: number)
	if o ~= nil and o.BackgroundTransparency ~= value then
		o.BackgroundTransparency = value
	end
end
local function setBackgroundColor(o: GuiObject?, value: Color3)
	if o ~= nil and o.BackgroundColor3 ~= value then
		o.BackgroundColor3 = value
	end
end
local function setTextColor(o: TextLabel?, value: Color3)
	if o ~= nil and o.TextColor3 ~= value then -- 3D display
		o.TextColor3 = value -- 3D display
	end
end

-- ---------------------------------------------------------------- tagged parts
-- Every connection below is the session's (the script runs once for the player's visit; the HUD has ResetOnSpawn off),
-- but the death watch, which is its character's.

local leaves: { [BasePart]: CFrame } = {} -- leaf -> the CFrame it was first seen at
local displays: { [BasePart]: boolean } = {} -- display part -> true
local strips: { [BasePart]: boolean } = {} -- held strip member -> true
local callPanels: { [BasePart]: boolean } = {} -- call panel part -> true
local leds: { [BasePart]: boolean } = {} -- call LED window part -> true

local function watch<T>(tag: string, into: { [BasePart]: T }, value: (BasePart) -> T)
	local function add(part: Instance)
		if part:IsA(N.Class.BasePart) then
			local p = part :: BasePart
			into[p] = value(p)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part: Instance)
		into[part :: BasePart] = nil
	end)
	for _, part in CollectionService:GetTagged(tag) do
		add(part)
	end
end
local function present(): boolean
	return true
end
watch(cfg(CONFIG.LeafTag), leaves, function(part: BasePart): CFrame
	return part.CFrame
end)
watch(cfg(CONFIG.DisplayTag), displays, present)
watch(cfg(CONFIG.CallTag), callPanels, present)
watch(cfg(CONFIG.HeldTag), strips, present)
local LED_TAG, HALLS = cfg(CONFIG.CallLedTag), cfg(CONFIG.HallsName) -- Lifts' Config publishes both (Kit.Lifts)
if LED_TAG ~= nil then
	watch(LED_TAG, leds, present)
end

-- the lit hall calls (ReplicatedStorage.DalbitLifts' Halls: per bank, floor and way, the assigned car's name, "" before
-- one is assigned; the car stays named while it stands open for the call, until its doors begin to close; absent
-- otherwise), or nil while the server publishes none
local function halls(): Instance?
	return if HALLS ~= nil then folder:FindFirstChild(HALLS) else nil
end

-- the held strips: each pulses while its car is held (and, at a landing, stands there), else HeldOff
local HELD, HELD_PULSE = cfg(CONFIG.HeldAttribute), cfg(CONFIG.HeldPulse)
local HELD_OFF: Color3, HELD_LIT: Color3 = cfg(CONFIG.HeldOff), cfg(CONFIG.HeldLit)
-- the car state a tagged part names (its LiftCar), or nil
local function carOf(part: Instance): Instance?
	local name = attr(part, ATTR.LiftCar)
	return if name ~= nil then cars:FindFirstChild(name) else nil
end
-- whether car state s stands (not riding) at floor
local function standsAt(s: Instance, floor: string): boolean
	return attr(s, ATTR.Floor) == floor and not attr(s, ATTR.Riding)
end
local function held(t: number)
	local glow = HELD_OFF:Lerp(HELD_LIT, (1 - math.cos(2 * math.pi * t / HELD_PULSE)) / 2)
	for strip in strips do
		local s = carOf(strip)
		local on = s ~= nil and attr(s, HELD) == true
		local floor = attr(strip, ATTR.LiftFloor)
		if on and floor ~= nil and not standsAt(s :: Instance, floor) then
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
		local s = carOf(leaf)
		local slide = attr(leaf, ATTR.LiftSlide)
		if s ~= nil and slide ~= nil then
			local floor = attr(leaf, ATTR.LiftFloor)
			local shut, f = first, 0
			if floor ~= nil then
				if standsAt(s, floor) then
					f = doorFrac(s, t)
				end
			else
				local parent = leaf.Parent
				local cab = if parent ~= nil and parent:IsA(N.Class.Model) then (parent :: Model).PrimaryPart else nil
				local offset = attr(leaf, ATTR.LiftShut)
				shut = if cab ~= nil and offset ~= nil then cab.CFrame * offset else first
				local serves = attr(leaf, ATTR.LiftServes)
				if serves == nil or (not attr(s, ATTR.Riding) and listed(serves, attr(s, ATTR.Floor))) then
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
folder:WaitForChild(N.Module.Gui)
local LiftGui = require("./LiftGui")
local look = ReplicatedStorage:WaitForChild(N.Module.Display) -- Kit.Display, the house UI kit
local function kit(name: string): any
	return look:GetAttribute(name)
end
-- Kit.Display's spacing system, glide, arrow and pulse, read by name, for LiftGui
local D: LiftGui.Look = {
	ReferenceHeight = kit(LOOK.ReferenceHeight),
	MinScale = kit(LOOK.MinScale),
	MaxScale = kit(LOOK.MaxScale),
	Unit = kit(LOOK.Unit),
	ChipPaddingX = kit(LOOK.ChipPaddingX),
	ChipHeight = kit(LOOK.ChipHeight),
	RowGap = kit(LOOK.RowGap),
	PanelPadding = kit(LOOK.PanelPadding),
	SectionGap = kit(LOOK.SectionGap),
	ScreenMargin = kit(LOOK.ScreenMargin),
	ArrowGlide = kit(LOOK.ArrowGlide),
	ArrowAspect = kit(LOOK.ArrowAspect),
	ArrowRound = kit(LOOK.ArrowRound),
	CarPulse = kit(LOOK.CarPulse),
	CarPulseDim = kit(LOOK.CarPulseDim),
}
local GLIDE, PERIOD = kit(LOOK.ArrowGlide), kit(LOOK.ArrowPeriod)
local TALL = 1 + GLIDE -- an arrow's box over its height (LiftBuild's ArrowBox)

-- the inverted look (Kit.Display's InvertField and InvertInk, faded over InvertFade) in the door states
-- Kit.Lifts.InvertStates
local INVERT_STATES: { [string]: boolean } = {}
for _, state in string.split(cfg(CONFIG.InvertStates), N.Separator) do
	INVERT_STATES[state] = true
end
local INK: Color3, INVERT_INK: Color3, INVERT_FIELD: Color3 = kit(LOOK.Led), kit(LOOK.InvertInk), kit(LOOK.InvertField)
local FADE = kit(LOOK.InvertFade)

-- whether display plate (of car state s) takes the inverted look: its car's doors in an InvertStates state, and over a
-- landing door (LiftFloor) only while the car stands at that floor
local function invertOf(plate: BasePart, s: Instance): boolean
	local floor = attr(plate, ATTR.LiftFloor)
	if floor ~= nil and not standsAt(s, floor) then
		return false
	end
	local state = attr(s, ATTR.DoorState)
	return state ~= nil and INVERT_STATES[state] == true
end

-- whether landing display plate's car (state s) is the one assigned to a hall call at its floor, or standing open for
-- one it served there: one of its Halls names that car
local function coming(plate: BasePart, s: Instance, lit: Instance?): boolean
	local list = attr(plate, ATTR.Halls)
	if lit == nil or list == nil then
		return false
	end
	for _, name in string.split(list, N.Separator) do
		if attr(lit, name) == s.Name then
			return true
		end
	end
	return false
end

-- a display's parts (LiftBuild's names), found once a SurfaceGui
-- a display's arrow each way: its frame, its way (Dir) and the arrow's frames
type Arrow = { frame: GuiObject, dir: number, frames: { Frame } }
-- a display's parts (LiftBuild's names), found once a SurfaceGui
type Board = {
	gui: SurfaceGui,
	field: GuiObject?,
	rule: GuiObject?,
	car: TextLabel?,
	number: Instance?,
	unit: Instance?,
	name: Instance?,
	labels: { TextLabel }, -- every word but the car's number, which may pulse
	arrows: { Arrow },
	on: boolean?, -- the inverted look it is fading to (nil: not drawn yet, so it takes the look at once)
	t0: number, -- when that fade began
}
-- the weak-keyed table's mode: a display part streamed out is forgotten
local WEAK_KEYS = "k"
local seen: { [BasePart]: Board } = {} -- display part -> its record
setmetatable(seen, { __mode = WEAK_KEYS })
local function record(plate: BasePart, gui: SurfaceGui): Board
	local found = seen[plate] :: Board?
	if found ~= nil and found.gui == gui then
		return found
	end
	local box = gui:FindFirstChild(PART.ArrowBox)
	local arrows: { Arrow } = {}
	local ways: { Instance } = if box ~= nil then box:GetChildren() else {}
	for _, a in ways do
		local frames: { Frame } = {}
		for _, f in a:GetChildren() do
			if f:IsA(N.Class.Frame) then
				table.insert(frames, f :: Frame)
			end
		end
		local dir = attr(a, ATTR.Dir)
		table.insert(arrows, { frame = a :: GuiObject, dir = if dir ~= nil then dir else 0, frames = frames })
	end
	local labels: { TextLabel } = {}
	for _, o in gui:GetChildren() do
		if o:IsA(N.Class.TextLabel) and o.Name ~= PART.Car then
			table.insert(labels, o :: TextLabel)
		end
	end
	local rec: Board = {
		gui = gui,
		field = gui:FindFirstChild(PART.Field) :: GuiObject?,
		rule = gui:FindFirstChild(PART.Rule) :: GuiObject?,
		car = gui:FindFirstChild(PART.Car) :: TextLabel?,
		number = gui:FindFirstChild(PART.Number),
		unit = gui:FindFirstChild(PART.Unit),
		name = gui:FindFirstChild(PART.Name),
		labels = labels,
		arrows = arrows,
		on = nil,
		t0 = -math.huge,
	}
	seen[plate] = rec
	return rec
end

-- every display at server time t; still: the player has reduce motion on
local function boards(t: number, still: boolean)
	local lit = halls()
	for plate in displays do
		local s = carOf(plate)
		local gui = plate:FindFirstChildOfClass(N.Class.SurfaceGui) :: SurfaceGui?
		if s ~= nil and gui ~= nil then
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
			setBackgroundTransparency(rec.field, 1 - inv)
			setBackgroundColor(rec.rule, ink)
			for _, label in rec.labels do
				setTextColor(label, ink) -- 3D display
			end
			-- the car's number, pulsing while it comes to a hall call here
			local number = attr(s, ATTR.Number)
			if number ~= nil then
				setText(rec.car, number)
			end
			local share = if coming(plate, s, lit) then LiftGui.pulse(t, still, D) else 1
			setTextColor(rec.car, field:Lerp(ink, share)) -- 3D display
			-- the floor, its unit and its names
			local text, floor = shown(s, t)
			local floorUnit = attr(plate, ATTR.FloorUnit)
			local figure, unit = LiftGui.floor(text, if floorUnit ~= nil then floorUnit else NO_TEXT)
			setText(rec.number, figure)
			setText(rec.unit, unit)
			local ko, en = names(floor)
			setText(rec.name, if floor ~= nil then LiftGui.names(ko, en) else NO_TEXT)
			-- the arrow: the car's way, gliding and fading while it rides
			local dir = attr(s, ATTR.Dir) or 0
			local offset, glow = LiftGui.glide(t, dir, attr(s, ATTR.Riding) == true and not still, PERIOD, GLIDE)
			local color = field:Lerp(ink, glow)
			local at = UDim2.fromScale(0, (1 - 1 / TALL) / 2 + offset / TALL)
			for _, a in rec.arrows do
				local shows = a.dir ~= 0 and a.dir == math.sign(dir)
				setVisible(a.frame, shows)
				if shows then
					setPosition(a.frame, at)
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
		local gui = led:FindFirstChildOfClass(N.Class.SurfaceGui)
		local rows: { Instance } = if gui ~= nil then gui:GetChildren() else {}
		for _, row in rows do
			local hall = attr(row, ATTR.Hall)
			if hall ~= nil then
				local car = if lit ~= nil then attr(lit, hall) else nil
				local arrow = row:FindFirstChild(PART.Arrow) :: GuiObject?
				local number = row:FindFirstChild(PART.Number) :: GuiObject?
				setVisible(arrow, car ~= nil)
				local s = if car ~= nil and car ~= NO_TEXT then cars:FindFirstChild(car) else nil
				local carNumber = if s ~= nil then attr(s, ATTR.Number) else nil
				local text = if carNumber ~= nil then carNumber else NO_TEXT
				setText(number, text)
				-- the line's content centred across for that number (LiftBuild's places, LiftGui.ledAt)
				local arrowAt, numberAt = LiftGui.ledAt(text)
				local a, n = attr(row, arrowAt), attr(row, numberAt)
				if a ~= nil and n ~= nil then
					setPosition(arrow, UDim2.fromScale(a.X, a.Y))
					setPosition(number, UDim2.fromScale(n.X, n.Y))
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- the HUD
-- HudText's type from its static path; the runtime require waits for it by name
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
local HudText = require(ReplicatedStorage:WaitForChild(N.Module.Player):WaitForChild(N.Module.HudText)) :: HudTextApi
-- Kit.Lifts.Hud's values, read from Config by name, for LiftGui
local HUD: LiftGui.Hud = {
	SmallBelow = cfg(CONFIG.SmallBelow),
	SmallColumns = cfg(CONFIG.SmallColumns),
	FloorColumns = cfg(CONFIG.FloorColumns),
	SmallBottom = cfg(CONFIG.SmallBottom),
	Side = cfg(CONFIG.Side),
}
local RING_WIDTH, WEIGHT = kit(LOOK.RingWidth), kit(LOOK.GlyphWeight)
local ROUND = UDim.new(0.5, 0) -- a full round: buttons and the glyphs' bars

local gui = Instance.new("ScreenGui")
gui.Name = N.Inst.Hud
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = cfg(CONFIG.DisplayOrder)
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
		bar.BackgroundColor3 = kit(N.Prefix.TextRole .. role)
		bar.BackgroundTransparency = kit(N.Prefix.TextRole .. role .. N.Suffix.Transparency)
		bar.BorderSizePixel = 0
		corner(bar, ROUND)
		bar.Parent = g
	end
	g.Parent = parent
	return g
end

-- the black-glass panel with its edge line
local panel = Instance.new("Frame")
panel.Name = N.Inst.Panel
panel.BackgroundColor3 = kit(LOOK.Glass)
panel.BackgroundTransparency = kit(LOOK.GlassTransparency)
panel.BorderSizePixel = 0
panel.Parent = gui
corner(panel, UDim.new(0, kit(LOOK.CornerRadius)))
ring(panel, kit(LOOK.GlassEdge), kit(LOOK.GlassEdgeTransparency))

-- a flush black-glass pill button with its ring at rest
local function button(name: string, parent: Instance): (TextButton, UIStroke)
	local b = HudText.new(N.Class.TextButton, nil) :: TextButton
	b.Name = name
	b.BackgroundColor3 = kit(LOOK.Button)
	b.BackgroundTransparency = kit(LOOK.ButtonTransparency)
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local r = ring(b, kit(LOOK.Ring), kit(LOOK.RingTransparency))
	b.Parent = parent
	return b, r
end

local current: string? = nil -- the car the player is in (its state Configuration's name), or nil

-- the title: the current floor at TitleTextSize, ChipPaddingX in as the buttons' numbers, and the arrow at the right
local title = Instance.new("Frame")
title.Name = N.Inst.Title
title.BackgroundTransparency = 1
title.Parent = panel
local titleFloor = HudText.new(N.Class.TextLabel, title, { size = N.Size.Title }) :: TextLabel
titleFloor.Name = N.Inst.Floor
titleFloor.TextXAlignment = Enum.TextXAlignment.Left
-- in the floor's place while the car is Loading (landed, its doors shut till the riders' destination has streamed in):
-- LoadingText at the chips' size, so the word fits where the floor's few digits stand
local titleLoading = HudText.new(N.Class.TextLabel, title, { text = cfg(CONFIG.LoadingText) }) :: TextLabel
titleLoading.Name = N.Inst.Loading
titleLoading.TextXAlignment = Enum.TextXAlignment.Left
titleLoading.Visible = false
-- the arrow's glide: as tall as the title, as wide as the arrow; a CanvasGroup, so the arrow's overlapping frames fade
-- as one (its GroupTransparency)
local arrowCell = Instance.new("CanvasGroup")
arrowCell.Name = N.Inst.Arrow
arrowCell.BackgroundTransparency = 1
arrowCell.Parent = title
local glyphs: { [number]: Frame } = {} -- 1 (up) and -1 (down) -> the arrow's frame, drawn by fit at the layout's arrow
-- size

-- the floor buttons' grid: the highest floor first, filled row by row
local floors = Instance.new("Frame")
floors.Name = N.Inst.Floors
floors.BackgroundTransparency = 1
floors.Parent = panel

-- a floor button: its button, ring and labels (its number and English name), whether it is lit, and its slot (from 1,
-- the highest shown; 0 while hidden)
type FloorButton = { button: TextButton, ring: UIStroke, labels: { TextLabel }, lit: boolean, slot: number }
local floorButtons: { [string]: FloorButton } = {} -- floor key -> its button: every live floor's, shown for the cars
-- serving it
for _, key in FLOORS do
	local b, r = button(N.Prefix.FloorButton .. key, floors)
	local _, en = names(key) -- screen UI is English only (docs/ops/rules.md "Screen UI")
	local labels: { TextLabel } = {
		HudText.new(N.Class.TextLabel, b, { text = key, role = N.Role.Secondary }),
		HudText.new(N.Class.TextLabel, b, { text = en, role = N.Role.Secondary }),
	}
	labels[1].Name, labels[2].Name = N.Inst.Number, N.Inst.En
	for _, label in labels do
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	b.Activated:Connect(function()
		if current ~= nil then
			request:FireServer(current, ACTION.Floor, key)
		end
	end)
	floorButtons[key] = { button = b, ring = r, labels = labels, lit = false, slot = 0 }
end

-- the floors the player's car serves (its state's Floors, else every live floor): their buttons shown, highest first
-- (slot 1 is the highest, as on a lift's panel), the others hidden; and the widest number and English name among them
-- at ChipTextSize, which size every floor button. Set by serve when the car's floors change
local served: string?, shownCount = nil, 0
local numberW, nameW = 0, 0
local laidFor: string? = nil -- the last fit's viewport height, usable height and width and the served floors, as one
-- key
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
		numberW = math.max(numberW, HudText.width(key, N.Size.Chip))
		nameW = math.max(nameW, HudText.width(en, N.Size.Chip))
	end
	for key, entry in floorButtons do
		local at = table.find(keys, key)
		entry.slot = if at ~= nil then #keys - at + 1 else 0
		entry.button.Visible = at ~= nil
	end
	shownCount = #keys
	laidFor = nil
end
serve(cfg(CONFIG.Floors))

local doorRow = Instance.new("Frame")
doorRow.Name = N.Inst.DoorRow
doorRow.BackgroundTransparency = 1
doorRow.Parent = panel
-- door open and door close, each with its symbol centred in it at rest (Secondary)
local doorButtons: { { button: TextButton, open: boolean } } = {}
for _, d in
	{
		{ name = N.Inst.Open, action = ACTION.Open, open = true },
		{ name = N.Inst.Close, action = ACTION.Close, open = false },
	}
do
	local b = button(d.name, doorRow)
	b.Activated:Connect(function()
		if current ~= nil then
			request:FireServer(current, d.action)
		end
	end)
	table.insert(doorButtons, { button = b, open = d.open })
end

-- Lays the HUD out for the viewport's height (its scale), the usable screen (the ScreenGui's size, under the
-- topbar's inset) and the served floors (serve), by LiftGui.place; only when one of them changes.
-- the layout's key format: the viewport's height, the usable height and width, the served floors
local FIT_KEY = "%g %g %g %s"
local function fit()
	local camera = workspace.CurrentCamera
	local viewH = if camera ~= nil then camera.ViewportSize.Y else kit(LOOK.ReferenceHeight)
	local size = gui.AbsoluteSize
	local key = string.format(FIT_KEY, viewH, size.Y, size.X, tostring(served))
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
		g.Name = if dir > 0 then N.Inst.Up else N.Inst.Down
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Size = UDim2.fromOffset(l.arrowW, l.arrow)
		g.BackgroundTransparency = 1
		g.Visible = false
		-- in the Primary role's colour (a glyph reads as text); its transparency is the group's
		LiftGui.draw(g, LiftGui.triangle(l.arrow, dir, D), kit(LOOK.TextPrimary))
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
		local old = entry.button:FindFirstChild(N.Inst.Symbol)
		if old ~= nil then
			old:Destroy()
		end
		local bars, w = LiftGui.door(l.door, WEIGHT, entry.open)
		glyph(entry.button, N.Inst.Symbol, bars, w, l.door, N.Role.Secondary)
	end
end

-- the title's arrow for car state s at server time t: its direction's triangle, gliding while the car rides (LiftGui.glide,
-- on the shared clock), resting in place and full otherwise or when still (reduce motion); faded by the group
local LIT = kit(LOOK.TextPrimaryTransparency)
local function arrow(s: Instance, t: number, still: boolean)
	local dir = attr(s, ATTR.Dir) or 0
	for d, g in glyphs do
		g.Visible = d == math.sign(dir)
	end
	local g = glyphs[math.sign(dir)] :: Frame?
	if g ~= nil then
		local offset, lit = LiftGui.glide(t, dir, attr(s, ATTR.Riding) == true and not still, PERIOD, GLIDE)
		g.Position = UDim2.new(0.5, 0, 0.5, offset * g.Size.Y.Offset)
		arrowCell.GroupTransparency = 1 - lit * (1 - LIT)
	end
end

gui.Parent = player:WaitForChild(N.Inst.PlayerGui)

-- a floor button lit (its ring RingLit, its labels Primary) or at rest (its ring Ring, its labels Secondary)
local function light(entry: FloorButton, lit: boolean)
	if entry.lit == lit then
		return
	end
	entry.lit = lit
	entry.ring.Color = if lit then kit(LOOK.RingLit) else kit(LOOK.Ring)
	entry.ring.Transparency = if lit then 0 else kit(LOOK.RingTransparency)
	for _, label in entry.labels do
		HudText.role(label, if lit then N.Role.Primary else N.Role.Secondary)
	end
end

-- ---------------------------------------------------------------- the ride's rumble
folder:WaitForChild(N.Module.Rumble)
local Rumble = require("./Rumble")
-- Rumble's values (Kit.Lifts.Rumble and RideFar), read from Config by name
local RUMBLE: Rumble.Params = {
	JoltTime = cfg(CONFIG.JoltTime),
	JoltCycles = cfg(CONFIG.JoltCycles),
	JoltMove = cfg(CONFIG.JoltMove),
	JoltRoll = cfg(CONFIG.JoltRoll),
	RampIn = cfg(CONFIG.RampIn),
	RampOut = cfg(CONFIG.RampOut),
	RideFar = cfg(CONFIG.RideFar),
	RumbleFreq = cfg(CONFIG.RumbleFreq),
	RumbleMove = cfg(CONFIG.RumbleMove),
	RumbleRoll = cfg(CONFIG.RumbleRoll),
	SettleTime = cfg(CONFIG.SettleTime),
	SettleMove = cfg(CONFIG.SettleMove),
	SettleRoll = cfg(CONFIG.SettleRoll),
}
local UNDO, SHAKE = N.Bind.Undo, N.Bind.Shake -- the render step bindings' names
local shaking = false -- bound
local applied: CFrame, shaken: Camera? = CFrame.identity, nil -- the offset laid on, and the camera it is on

-- the car state named by the player's PlayerAttribute (the car they are aboard), or nil
local function aboard(): Instance?
	local name = attr(player, cfg(CONFIG.PlayerAttribute))
	return if name ~= nil then cars:FindFirstChild(name) else nil
end

-- the car state the player is riding in, while their character is alive with a root
local function riding(): Instance?
	local s = aboard()
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid? else nil
	if
		s ~= nil
		and attr(s, ATTR.Riding)
		and humanoid ~= nil
		and humanoid.Health > 0
		and (humanoid.RootPart :: BasePart?) ~= nil
	then
		return s
	end
	return nil
end

-- takes the offset back off the camera it was laid on
local function undo()
	if shaken ~= nil and applied ~= CFrame.identity then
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
		if s == nil or camera == nil then
			stopRumble()
			return
		end
		local t0, d = attr(s, ATTR.RideT0), attr(s, ATTR.RideDuration)
		if t0 ~= nil and d ~= nil then
			local x, y, roll = Rumble.at(workspace:GetServerTimeNow() - t0, d, RUMBLE)
			applied, shaken = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll), camera
			camera.CFrame *= applied
		end
	end)
end

-- a death, a departing character or a new one takes the rumble off at once; the death's connection is the
-- character's, let go as it leaves
local died: RBXScriptConnection? = nil
local function forgetDeath()
	if died ~= nil then
		died:Disconnect()
		died = nil
	end
end
local function watchCharacter(character: Model)
	stopRumble()
	forgetDeath()
	local humanoid = character:WaitForChild(N.Class.Humanoid) :: Humanoid
	died = humanoid.Died:Connect(stopRumble)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
	forgetDeath()
	stopRumble()
end)
if player.Character ~= nil then
	task.spawn(watchCharacter, player.Character)
end

-- every call panel's prompts (one a way) on, or off while the player is in a car; looked up each frame, as a panel
-- streamed in again is a fresh copy with its prompts on
local function prompts(on: boolean)
	for part in callPanels do
		for _, prompt in part:GetDescendants() do
			if prompt:IsA(N.Class.ProximityPrompt) and (prompt :: ProximityPrompt).Enabled ~= on then
				(prompt :: ProximityPrompt).Enabled = on
			end
		end
	end
end

-- whether the player has reduce motion on (the player attribute Config's ReduceMotion names; Kit.Settings): no
-- rumble, every arrow still and full, the car numbers steady
local function calm(): boolean
	local name = cfg(CONFIG.ReduceMotion)
	return name ~= nil and attr(player, name) == true
end

local function hud(t: number, still: boolean)
	current = attr(player, cfg(CONFIG.PlayerAttribute))
	local s = aboard()
	gui.Enabled = s ~= nil
	prompts(current == nil)
	if riding() ~= nil and not still then
		startRumble()
	else
		stopRumble()
	end
	if s == nil then
		return
	end
	local list = attr(s, ATTR.Floors)
	serve(if list ~= nil then list else cfg(CONFIG.Floors))
	fit()
	local label = shown(s, t)
	HudText.text(titleFloor, label)
	local loading = attr(s, ATTR.Loading) == true
	titleFloor.Visible = not loading
	titleLoading.Visible = loading
	arrow(s, t, still)
	local calls: { [string]: boolean } = {}
	local called = attr(s, ATTR.Calls)
	for _, key in string.split(if called ~= nil then called else NO_TEXT, N.Separator) do
		calls[key] = true
	end
	for key, entry in floorButtons do
		light(entry, calls[key] == true)
	end
end

-- ---------------------------------------------------------------- the arrival's load
local QUIET, QUIET_MOST = cfg(CONFIG.LoadQuiet), cfg(CONFIG.LoadQuietMost)
local added = 0 -- instances arrived under Workspace since the last frame
workspace.DescendantAdded:Connect(function()
	added += 1
end)
-- a frame's arrivals: its time and the instances that arrived by it
type Arrivals = { t: number, n: number }
local recent: { Arrivals } = {} -- a frame's arrivals each, within the last QUIET
-- the ride watched: its car, its number, its destination, since (when its destination's landing was first present)
-- and whether its Loaded was sent
type Watched = { car: string, id: number, to: string, since: number?, sent: boolean }
local ride: Watched? = nil

-- whether one of car's landing leaves at floor is present (streamed in)
local function landed(car: string, floor: string): boolean
	for leaf in leaves do
		if leaf.Parent ~= nil and attr(leaf, ATTR.LiftCar) == car and attr(leaf, ATTR.LiftFloor) == floor then
			return true
		end
	end
	return false
end

-- each frame: the arrivals counted; the player's ride's destination reported Loaded once it holds
local function load(t: number)
	table.insert(recent, { t = t, n = added })
	added = 0
	while recent[1].t <= t - QUIET do
		table.remove(recent, 1)
	end
	local aboardName = attr(player, cfg(CONFIG.PlayerAttribute))
	local name: string? = if aboardName ~= nil then aboardName elseif ride ~= nil then ride.car else nil
	local s = if name ~= nil then cars:FindFirstChild(name) else nil
	local id = if s ~= nil then attr(s, ATTR.Ride) else nil
	if s == nil or name == nil or id == nil then
		ride = nil
		return
	end
	local watched = ride
	if watched == nil or watched.car ~= name or watched.id ~= id then
		-- the destination: RideTo while riding, Floor once landed loading; neither yet: not this frame
		local to = if attr(s, ATTR.Riding)
			then attr(s, ATTR.RideTo)
			elseif attr(s, ATTR.Loading) then attr(s, ATTR.Floor)
			else nil
		if to == nil then
			return
		end
		watched = { car = name, id = id, to = to, since = nil, sent = false }
		ride = watched
	end
	local w = watched :: Watched
	if w.sent then
		return
	end
	if not landed(name, w.to) then
		w.since = nil
		return
	end
	local since = if w.since ~= nil then w.since else t
	w.since = since
	if t - since < QUIET then
		return -- the window wholly after the landing streamed in: it may come in the stream's first batch
	end
	local n = 0
	for _, entry in recent do
		n += entry.n
	end
	if n <= QUIET_MOST then
		w.sent = true
		request:FireServer(name, ACTION.Loaded, id)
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
