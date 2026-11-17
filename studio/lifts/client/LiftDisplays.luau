--!strict
-- The lift displays and call LEDs on each client (a part of LiftClient, over LiftWorld's tagged parts; Lifts' header has
-- the attributes).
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
-- the arrow's frames overlap. The displays are SurfaceGuis, not screen UI: their own font and colours, their words and
-- ink set through the Surface setters LiftClient passes in (the screen-text check, studio/gates/tests/screen_text_test.py,
-- allows a 3D display's text only in LiftClient).
-- Call LEDs. Every LED window tagged Config's CallLedTag (over each call panel's buttons) shows, for each of its rows
-- (a way, its Hall the Halls attribute of that way's call there), while that call is lit: its arrow, and the assigned
-- car's number (that car state's Number) once one is assigned, the two centred across for that number (the row's
-- LiftGui.ledAt places); dark while it is not lit. Both ways show when both are lit; the server clears a call as its
-- car opens there.
--
--   LiftDisplays.new(world, surface) -> Displays   displays.boards(t, still) -> unresolved: the displays of the awake
--       cars (world.wake) at server time t (still: reduce motion on); displays.lamps() -> unresolved: every call LED.
--       Each property is set only when it changes; a TextLabel's words and colour through surface (text, color), which
--       set them only when they change. unresolved counts the displays and LEDs that could not be drawn yet (no
--       SurfaceGui, or no car state), which keep every car awake until they can; the LEDs are drawn only on a frame the
--       wake says changed
-- State: each display's record (its SurfaceGui's parts, its Halls list and its fade) and each LED's (its SurfaceGui and
--   rows), found once and held by its part in the Displays it was made for until the part leaves (LiftWorld.follow
--   drops it), written only here.
-- Types: Displays, Surface.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftDisplays. Mirror of studio/lifts/client/LiftDisplays.luau in the
-- project folder.
local N = require("./LiftNames")
local LiftGui = require("./LiftGui")
local LiftRead = require("./LiftRead")
local LiftWorld = require("./LiftWorld")

local ATTR, CONFIG, PART, LOOK = N.Attr, N.Config, N.Part, N.Look

local LiftDisplays = {}

export type Displays = { boards: (t: number, still: boolean) -> number, lamps: () -> number }
-- a 3D display's text setters: a TextLabel's words (label may be missing or not a TextLabel's) and its colour
export type Surface = { text: (label: Instance?, text: string) -> (), color: (label: TextLabel?, value: Color3) -> () }
type World = LiftWorld.World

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
	halls: { string }, -- the Halls attributes of the hall calls at its floor (its Halls, split), none for a car's display
	arrows: { Arrow },
	on: boolean?, -- the inverted look it is fading to (nil: not drawn yet, so it takes the look at once)
	t0: number, -- when that fade began
}
-- an LED window's SurfaceGui and its rows, found once
type Lamp = { gui: SurfaceGui, rows: { Instance } }
-- the inverted look's values (the door states it shows in, the inks and field, and its fade) and the text setters
type Invert = {
	states: { [string]: boolean },
	ink: Color3,
	invertInk: Color3,
	field: Color3,
	fade: number,
	surface: Surface,
}

local NO_TEXT = ""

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

-- whether display plate (of car state s) takes the inverted look: its car's doors in an InvertStates state, and over a
-- landing door (LiftFloor) only while the car stands at that floor
local function invertOf(w: World, inv: Invert, plate: BasePart, s: Instance): boolean
	local floor = w.attr(plate, ATTR.LiftFloor)
	if floor ~= nil and not w.standsAt(s, floor) then
		return false
	end
	local state = w.attr(s, ATTR.DoorState)
	return state ~= nil and inv.states[state] == true
end

-- whether landing display rec's car (state s) is the one assigned to a hall call at its floor, or standing open for one
-- it served there: one of its Halls names that car
local function coming(w: World, rec: Board, s: Instance, lit: Instance?): boolean
	if lit == nil then
		return false
	end
	for _, name in rec.halls do
		if w.attr(lit, name) == s.Name then
			return true
		end
	end
	return false
end

-- a display's arrows (its ArrowBox's children: each way's frame and its frames)
local function arrowsOf(w: World, gui: SurfaceGui): { Arrow }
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
		local dir = w.attr(a, ATTR.Dir)
		table.insert(arrows, { frame = a :: GuiObject, dir = if dir ~= nil then dir else 0, frames = frames })
	end
	return arrows
end

-- display plate's record for its SurfaceGui gui, found anew and kept in seen
local function record(w: World, seen: { [BasePart]: Board }, plate: BasePart, gui: SurfaceGui): Board
	local labels: { TextLabel } = {}
	for _, o in gui:GetChildren() do
		if o:IsA(N.Class.TextLabel) and o.Name ~= PART.Car then
			table.insert(labels, o :: TextLabel)
		end
	end
	local list = w.attr(plate, ATTR.Halls)
	local rec: Board = {
		gui = gui,
		field = gui:FindFirstChild(PART.Field) :: GuiObject?,
		rule = gui:FindFirstChild(PART.Rule) :: GuiObject?,
		car = gui:FindFirstChild(PART.Car) :: TextLabel?,
		number = gui:FindFirstChild(PART.Number),
		unit = gui:FindFirstChild(PART.Unit),
		name = gui:FindFirstChild(PART.Name),
		labels = labels,
		halls = if list ~= nil then string.split(list, N.Separator) else {},
		arrows = arrowsOf(w, gui),
		on = nil,
		t0 = -math.huge,
	}
	seen[plate] = rec
	return rec
end

-- the floor, its unit and its names on rec at time t
local function floorText(w: World, inv: Invert, rec: Board, plate: BasePart, s: Instance, t: number)
	local setText = inv.surface.text
	local text, floor = w.shown(s, t)
	local floorUnit = w.attr(plate, ATTR.FloorUnit)
	local figure, unit = LiftGui.floor(text, if floorUnit ~= nil then floorUnit else NO_TEXT)
	setText(rec.number, figure)
	setText(rec.unit, unit)
	local ko, en = w.names(floor)
	setText(rec.name, if floor ~= nil then LiftGui.names(ko, en) else NO_TEXT)
end

-- the arrow on rec: the car's way, gliding and fading while it rides, coloured from field to ink
local function arrowOn(w: World, rec: Board, s: Instance, t: number, still: boolean, field: Color3, ink: Color3)
	local glide = w.glide
	local tall = 1 + glide -- an arrow's box over its height (LiftBuild's ArrowBox)
	local dir = w.attr(s, ATTR.Dir) or 0
	local offset, glow = LiftGui.glide(t, dir, w.attr(s, ATTR.Riding) == true and not still, w.period, glide)
	local color = field:Lerp(ink, glow)
	local at = UDim2.fromScale(0, (1 - 1 / tall) / 2 + offset / tall)
	for _, a in rec.arrows do
		local shows = a.dir ~= 0 and a.dir == math.sign(dir)
		setVisible(a.frame, shows)
		if shows then
			setPosition(a.frame, at)
			LiftGui.paint(a.frames, color)
		end
	end
end

-- one display at time t (lit: the Halls Configuration): the inverted look's fade, the inks, the car's number (pulsing
-- while it comes), the floor and the arrow
local function board(
	w: World,
	inv: Invert,
	rec: Board,
	plate: BasePart,
	s: Instance,
	lit: Instance?,
	t: number,
	still: boolean
)
	local setText, setTextColor = inv.surface.text, inv.surface.color
	local on = invertOf(w, inv, plate, s)
	if rec.on ~= on then
		rec.t0 = if rec.on == nil then -math.huge else t
		rec.on = on
	end
	local k = math.clamp((t - rec.t0) / inv.fade, 0, 1)
	local amount = if on then k else 1 - k
	local ink = inv.ink:Lerp(inv.invertInk, amount)
	local field = plate.Color:Lerp(inv.field, amount) -- what the screen shows behind the ink
	setBackgroundTransparency(rec.field, 1 - amount)
	setBackgroundColor(rec.rule, ink)
	for _, label in rec.labels do
		setTextColor(label, ink)
	end
	local number = w.attr(s, ATTR.Number)
	if number ~= nil then
		setText(rec.car, number)
	end
	local share = if coming(w, rec, s, lit) then LiftGui.pulse(t, still, w.look) else 1
	setTextColor(rec.car, field:Lerp(ink, share))
	floorText(w, inv, rec, plate, s, t)
	arrowOn(w, rec, s, t, still, field, ink)
end

-- one call LED row: its arrow while its call is lit, the assigned car's number once one is, centred for that number
local function lampRow(w: World, surface: Surface, row: Instance, lit: Instance?)
	local hall = w.attr(row, ATTR.Hall)
	if hall == nil then
		return
	end
	local car = if lit ~= nil then w.attr(lit, hall) else nil
	local arrow = row:FindFirstChild(PART.Arrow) :: GuiObject?
	local number = row:FindFirstChild(PART.Number) :: GuiObject?
	setVisible(arrow, car ~= nil)
	local s = if car ~= nil and car ~= NO_TEXT then w.cars:FindFirstChild(car) else nil
	local carNumber = if s ~= nil then w.attr(s, ATTR.Number) else nil
	local text = if carNumber ~= nil then carNumber else NO_TEXT
	surface.text(number, text)
	-- the line's content centred across for that number (LiftBuild's places, LiftGui.ledAt)
	local arrowAt, numberAt = LiftGui.ledAt(text)
	local a, n = w.attr(row, arrowAt), w.attr(row, numberAt)
	if a ~= nil and n ~= nil then
		setPosition(arrow, UDim2.fromScale(a.X, a.Y))
		setPosition(number, UDim2.fromScale(n.X, n.Y))
	end
end

function LiftDisplays.new(w: World, surface: Surface): Displays
	local inv: Invert = {
		states = LiftRead.set(w.cfg(CONFIG.InvertStates), N.Separator),
		ink = w.kit(LOOK.Led),
		invertInk = w.kit(LOOK.InvertInk),
		field = w.kit(LOOK.InvertField),
		fade = w.kit(LOOK.InvertFade),
		surface = surface,
	}
	-- display part -> its record, dropped as the part leaves (a part streamed in again is a fresh copy, found anew)
	local seen: { [BasePart]: Board } = {}
	local lamps: { [BasePart]: Lamp } = {} -- LED part -> its window, dropped the same way
	w.follow(w.displays, nil, function(plate: BasePart)
		seen[plate] = nil
	end)
	w.follow(w.leds, nil, function(led: BasePart)
		lamps[led] = nil
	end)
	local function boards(t: number, still: boolean): number
		local lit = w.halls()
		local unresolved = 0
		for plate in w.displays do
			local s = w.carOf(plate)
			if s == nil then
				unresolved += 1
			elseif w.wake.awake(s) then
				local rec: Board? = seen[plate]
				if rec == nil or rec.gui.Parent ~= plate then
					local gui = plate:FindFirstChildOfClass(N.Class.SurfaceGui) :: SurfaceGui?
					rec = if gui ~= nil then record(w, seen, plate, gui) else nil
				end
				if rec == nil then
					unresolved += 1
				else
					board(w, inv, rec, plate, s, lit, t, still)
				end
			end
		end
		return unresolved
	end
	local function lampsOf(led: BasePart): Lamp?
		local found = lamps[led]
		if found ~= nil and found.gui.Parent == led then
			return found
		end
		local gui = led:FindFirstChildOfClass(N.Class.SurfaceGui) :: SurfaceGui?
		if gui == nil then
			return nil
		end
		local fresh: Lamp = { gui = gui, rows = gui:GetChildren() }
		lamps[led] = fresh
		return fresh
	end
	local function lights(): number
		local lit = w.halls()
		local unresolved = 0
		for led in w.leds do
			local lamp = lampsOf(led)
			if lamp == nil then
				unresolved += 1
			else
				for _, row in lamp.rows do
					lampRow(w, surface, row, lit)
				end
			end
		end
		return unresolved
	end
	return { boards = boards, lamps = lights }
end

return table.freeze(LiftDisplays)
