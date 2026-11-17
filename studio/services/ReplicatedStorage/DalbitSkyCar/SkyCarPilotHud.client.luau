--!strict
-- The player sky car's flying screens on each client (brief 69 items 18, 20, 28, 33, 34, 40, 44, 45, 53, 54; the accepted
-- boards docs/ui-spec/player-sky-car/Pilot.dc.html, sky-car-69-boards 78423e104), thin wiring over SkyCarPilotHudView (the
-- words), SkyCarPilotHudLayout (the sizes and places), SkyCarPilotHudPanel (the desktop Pane) and the house components.
-- Script (RunContext Client by its meta file) at ReplicatedStorage.DalbitSkyCar.SkyCarPilotHud.
--   Who sees what: the pilot (SkyCarPilotState.readout.piloting) sees the pilot screen; a passenger of a player car (the
--   local character sits in a sky car seat of a car with the Owner attribute, SkyCarSeatWatch) sees the passenger screen,
--   its readouts sampled from the car each frame (Root's speed and altitude over the street, SkyCarProbe's clearance, SkyCarPassenger.readout) and the
--   pilot's DisplayName from the car's Piloted attribute (the owner's while nobody pilots); anyone else sees nothing. The
--   scheduled ride's passengers keep SkyCarHud's panel.
--   Desktop and tablet-class: one Slot Pane in the lift HUD's slot (SkyCarPilotHudLayout.place, under the chat's box by
--   SkyCarChatBox), the pilot's with the state word, SPEED, HEIGHT (the altitude over the street; the
--   clearance line, for example 4 M BELOW, on its own line under HEIGHT's row while a surface lies below within Screen.ClearanceReach) and the LOCK and EXIT pair (key caps L and SPACE, B on a
--   gamepad, none for UP, DOWN or BOOST, item 54), the passenger's with the pilot's name, SPEED and HEIGHT (and its clearance line)
--   only.
--   Touch phone (HudViewport.touch): the readout as a SkyCarReadoutPill top left (the state word, SPEED, HEIGHT and, under HEIGHT
--   while a surface lies below, the clearance line; a passenger has no state word), LOCK and EXIT top right as Panel Buttons in cells of Kit.SkyCar.Screen.PairWidth (joined
--   to the column on a small phone), and the column of UP, DOWN and BOOST left of the right menu column (SkyCarPilotHudLayout.touch);
--   a column button is held while a touch is down on it (SkyCarPilotState.press) and shows Lit while the readout says it is
--   held. Roblox's jump button is hidden for the pilot by the seat's NoJump (SkyCarClient), which hides RUN with it.
--   EXIT: a Button that looks Unavailable up high (item 53) and still answers a press with TOO HIGH (the panel hooks the
--   hit box); a press low exits (SkyCarPilotState.exit, wired by the pilot rules' glue).
--   The toast (the Toast SlotPill, HudIcons warn): TURN BACK while the readout's limit holds, TOO HIGH for
--   Kit.SkyCar.Screen.TooHighHold seconds after EXIT is pressed up high; claimed in the top-centre toast stack
--   (HudToastStack.Name.Pilot) with its size and shown while it has words, hidden when the stack has no room. A desktop
--   lets the stack place it (the top centre, at the panel scale); a touch phone pins it under the readout pill, where the
--   board draws it (SkyCarPilotHudLayout.toastBox), and pins the pill itself as HudToastStack.Name.Readout so no other
--   toast covers it.
-- The HUD stays still (Parts section 7): readouts change in place, nothing rolls, fades or bobs.
-- Every Instance is in the Fusion scope and every connection in this script's scope; both end with the script.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require("../Packages/Fusion")
local EdgeBox = require("../DalbitPlayer/EdgeBox")
local EdgeSlot = require("../DalbitPlayer/EdgeSlot")
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudButton = require("../DalbitPlayer/HudButton")
local HudFontMetrics = require("../DalbitPlayer/HudFontMetrics")
local HudIcons = require("../DalbitPlayer/HudIcons")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
local HudSlotPill = require("../DalbitPlayer/HudSlotPill")
local HudText = require("../DalbitPlayer/HudText")
local HudToastStack = require("../DalbitPlayer/HudToastStack")
local HudToastStackHost = require("../DalbitPlayer/HudToastStackHost")
local HudType = require("../DalbitPlayer/HudType")
local HudTypeRules = require("../DalbitPlayer/HudTypeRules")
local HudTypes = require("../DalbitPlayer/HudTypes")
local HudViewport = require("../DalbitPlayer/HudViewport")
local LiftHudLayout = require("../DalbitLifts/LiftHudLayout")
local MoonGlass = require("../DalbitPlayer/MoonGlass")
local PlayerNames = require("../DalbitPlayer/PlayerNames")
local SettingsRules = require("../DalbitPlayer/SettingsRules")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarChatBox = require("./SkyCarChatBox")
local SkyCarFlightNames = require("./SkyCarFlightNames")
local SkyCarProbe = require("./SkyCarProbe")
local SkyCarHudLayout = require("./SkyCarHudLayout")
local SkyCarInputKind = require("./SkyCarInputKind")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPassenger = require("./SkyCarPassenger")
local SkyCarPilotHudLayout = require("./SkyCarPilotHudLayout")
local SkyCarPilotHudPanel = require("./SkyCarPilotHudPanel")
local SkyCarPilotHudView = require("./SkyCarPilotHudView")
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarPilotState = require("./SkyCarPilotState")
local SkyCarReadoutPill = require("./SkyCarReadoutPill")
local SkyCarSeatWatch = require("./SkyCarSeatWatch")

local peek, Children, OnEvent = Fusion.peek, Fusion.Children, Fusion.OnEvent
local D = Kit.Display
local SCREEN = Kit.SkyCar.Screen
local WORDS = SCREEN.Words
local FLIGHT = Kit.SkyCar.Flight
local MPS = SCREEN.MetersPerStud
local REACH = SCREEN.ClearanceReach
local STREET = SkyCarFlightNames.Attr.Street
local MODULE = "SkyCarPilotHud: "
local SPEC = SkyCarPilotHudLayout.spec(D, Kit.Lifts.Hud, SCREEN)
local Input, Look = SkyCarPilotHudView.Input, SkyCarPilotHudView.Look
local Tier, Role, BState = HudNames.Tier, HudNames.Role, HudNames.ButtonState
local PART = HudNames.SlotPartKind
-- a SlotPill's heading words
local function heading(text: string): HudTypes.SlotPart
	return { kind = PART.Heading :: "Heading", text = text }
end
local BUTTON = SkyCarFlightNames.Button
local OWNER, PILOTED = SkyCarPilotNames.Attr.Owner, SkyCarNames.Attr.Piloted
local SIZE_SUFFIX = "TextSize" -- a text size's px: Kit.Display's <Size>TextSize
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({
	Gui = "DalbitSkyCarPilotHud",
	Cell = "Cell",
	Pilot = "Pilot",
	Passenger = "Passenger",
	Pill = "Pill",
	Toast = "Toast",
	Glass = "Glass",
})
local EVENT = table.freeze({ Activated = "Activated", InputBegan = "InputBegan" })
local PROP = table.freeze({ UserInputState = "UserInputState", AbsoluteSize = "AbsoluteSize" })
local Mode = table.freeze({ None = "None", Pilot = "Pilot", Passenger = "Passenger" })
-- the input types a column button's hold starts and ends on
local HOLD: { [Enum.UserInputType]: boolean } =
	{ [Enum.UserInputType.Touch] = true, [Enum.UserInputType.MouseButton1] = true }

local player = Players.LocalPlayer
local life = Scope.new()
local scope: HudProps.Scope = Fusion.scoped(Fusion)

-- ---------------------------------------------------------------- the words and sizes

local function tierPx(tier: HudNames.Tier): number
	return HudLook.number(HudType.look(tier).size .. SIZE_SUFFIX)
end
local PX: SkyCarPilotHudLayout.Px = {
	title = tierPx(Tier.Title),
	meta = tierPx(Tier.Meta),
	action = tierPx(Tier.Action),
	value = tierPx(Tier.Value),
	heading = tierPx(Tier.Heading),
}

-- a text's box as the HUD shows it
local function measure(text: string, px: number): number
	return HudTypeRules.box(HudText.upper(text), px, HudFontMetrics.width)
end

-- every word either panel can show, for the width: each Half the pair row can hold on each input that draws caps
local function halves(): { SkyCarPilotHudLayout.Half }
	local out: { SkyCarPilotHudLayout.Half } = {}
	local prefix = HousePromptRules.Name.GamepadPrefix
	local kinds: { SkyCarPilotHudView.Input } = { Input.Keyboard, Input.Gamepad }
	for _, kind in kinds do
		local caps = SkyCarPilotHudView.caps(Kit.SkyCar.Flight.Keys, kind, prefix)
		for _, word in { WORDS.Lock, WORDS.Locked } do
			table.insert(out, { text = word, cap = caps.lock })
		end
		table.insert(out, { text = WORDS.Exit, cap = caps.exit })
	end
	return out
end

local function widest(digits: number): number
	return 10 ^ digits - 1
end

local TEXTS: SkyCarPilotHudLayout.Texts = {
	title = WORDS.Title,
	states = SkyCarPilotHudView.states(WORDS),
	pilot = string.rep("W", SCREEN.NameLength),
	halves = halves(),
	labels = { WORDS.Speed, WORDS.Height },
	values = {
		string.format(WORDS.SpeedFormat, widest(SCREEN.Digits.Speed)),
		string.format(WORDS.HeightFormat, widest(SCREEN.Digits.Height)),
	},
	-- the clearance line's widest words: a hit at the reach
	notes = { SkyCarPilotHudView.clearance(REACH, WORDS, MPS, REACH) },
}
local SIZES = {
	[Mode.Pilot] = SkyCarPilotHudLayout.size("Pilot", TEXTS, measure, PX, SPEC),
	[Mode.Passenger] = SkyCarPilotHudLayout.size("Passenger", TEXTS, measure, PX, SPEC),
}
local PILL_W = SkyCarPilotHudLayout.pillWidth(TEXTS, measure, PX, SPEC)
local STATE_W = SkyCarPilotHudLayout.stateWidth(TEXTS, measure, PX)
-- the toast's widest words, a glyph and its padding: its width for the touch layout's clearance
local TOAST_W = math.max(measure(WORDS.TooHigh, PX.action), measure(WORDS.TurnBack, PX.action))
	+ D.IconSmall
	+ 2 * D.PanelPadding

-- ---------------------------------------------------------------- the state

local mode = scope:Value(Mode.None)
local input: Fusion.Value<SkyCarPilotHudView.Input> =
	scope:Value(SkyCarInputKind.of(UserInputService:GetLastInputType()))
local readout = scope:Value(SkyCarPassenger.readout(0, FLIGHT.HeightProbe, nil, 0, FLIGHT)) -- the readout the screens show
local pilotName = scope:Value("")
local tooHigh = scope:Value(false)
local touchNow = HudViewport.touch(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
local touch = scope:Value(touchNow)
local hudScale = scope:Value(SettingsRules.scale(HudViewport.height(D.ReferenceHeight), D))

local function readoutNow(): SkyCarPilotHudView.Readout
	local r = SkyCarPilotState.readout
	return {
		speed = r.speed,
		height = r.height,
		altitude = r.altitude,
		clearance = r.clearance,
		limit = r.limit,
		low = r.low,
		stopped = r.stopped,
		locked = r.locked,
		up = r.up,
		down = r.down,
		boost = r.boost,
	}
end

local function sameReadout(a: SkyCarPilotHudView.Readout, b: SkyCarPilotHudView.Readout): boolean
	return math.floor(a.speed * MPS + 0.5) == math.floor(b.speed * MPS + 0.5)
		and math.floor(a.altitude * MPS + 0.5) == math.floor(b.altitude * MPS + 0.5)
		and SkyCarPilotHudView.clearance(a.clearance, WORDS, MPS, REACH) == SkyCarPilotHudView.clearance(
			b.clearance,
			WORDS,
			MPS,
			REACH
		)
		and a.limit == b.limit
		and a.low == b.low
		and a.stopped == b.stopped
		and a.locked == b.locked
		and a.up == b.up
		and a.down == b.down
		and a.boost == b.boost
end

-- the readout shown: only a change of the words or a flag sets the state, so the HUD never rebuilds on a fraction
local function show(r: SkyCarPilotHudView.Readout)
	if not sameReadout(peek(readout), r) then
		readout:set(r)
	end
end

-- the words of each part, from the readout
local stateWord = scope:Computed(function(use): string
	return SkyCarPilotHudView.state(use(readout), WORDS)
end)
local speedWords = scope:Computed(function(use): string
	return SkyCarPilotHudView.speed(use(readout).speed, WORDS, MPS)
end)
local heightWords = scope:Computed(function(use): string
	return SkyCarPilotHudView.height(use(readout).altitude, WORDS, MPS)
end)
local clearanceWords = scope:Computed(function(use): string
	return SkyCarPilotHudView.clearance(use(readout).clearance, WORDS, MPS, REACH)
end)
local controls = scope:Computed(function(use): SkyCarPilotHudView.Controls
	local kind = use(input)
	local caps = SkyCarPilotHudView.caps(Kit.SkyCar.Flight.Keys, kind, HousePromptRules.Name.GamepadPrefix)
	return SkyCarPilotHudView.controls(use(readout), kind, WORDS, caps)
end)
local lockControl = scope:Computed(function(use): SkyCarPilotHudView.Control
	return use(controls).lock
end)
local exitControl = scope:Computed(function(use): SkyCarPilotHudView.Control
	return use(controls).exit
end)
local toastWords = scope:Computed(function(use): string?
	return SkyCarPilotHudView.toast(use(readout).limit and use(mode) == Mode.Pilot, use(tooHigh), WORDS)
end)

-- ---------------------------------------------------------------- the place

local gui = scope:New("ScreenGui")({
	Name = NAME.Gui,
	ResetOnSpawn = false,
	DisplayOrder = Kit.Lifts.Hud.DisplayOrder,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}) :: ScreenGui
HudViewport.confine(gui)
local chat = SkyCarChatBox.new(gui)

local pilotAt: Fusion.Value<UDim2> = scope:Value(UDim2.new())
local passengerAt: Fusion.Value<UDim2> = scope:Value(UDim2.new())
local pilotBox: Fusion.Value<UDim2> = scope:Value(UDim2.new())
local passengerBox: Fusion.Value<UDim2> = scope:Value(UDim2.new())
local pillAt = scope:Value(UDim2.new())
local partScale = scope:Value(1) -- the parts' panel scale (SkyCarPilotHudLayout.scale): the touch parts' and the toast's
-- the touch pill's and toast's rects in screen px, where HudToastStack pins them (nil on a desktop)
local pillRect = scope:Value(nil :: SkyCarPilotHudLayout.Rect?)
local toastRoom = scope:Value(nil :: SkyCarPilotHudLayout.Rect?)
local toastAt = scope:Value(UDim2.new()) -- the stack's box for the toast, in GUI px
local toastBoxed = scope:Value(true) -- false while the stack has no room for it
-- the touch controls' cells, each a box in GUI px
local function emptyCell(): Fusion.Value<{ UDim2 }>
	return scope:Value({ UDim2.new(), UDim2.new() })
end
local cells: { [string]: Fusion.Value<{ UDim2 }> } = {
	lock = emptyCell(),
	exit = emptyCell(),
	up = emptyCell(),
	down = emptyCell(),
	boost = emptyCell(),
}

local function boxOf(r: SkyCarPilotHudLayout.Rect, scale: number): { UDim2 }
	-- the cell's Size is at reference px: its UIScale (the touch scale) makes it the rect
	return { UDim2.fromOffset(r.x, r.y), UDim2.fromOffset(r.w / scale, r.h / scale) }
end

-- the touch jump button's box in GUI px: the one Sprint publishes, else Roblox's small-screen place
local function jumpBox(area: Vector2): SkyCarPilotHudLayout.Rect
	local box = EdgeBox.read(player, D.EdgeJumpAttribute, gui.AbsolutePosition)
	if box ~= nil then
		return box
	end
	local rule = EdgeSlot.jumpRule(area.X, area.Y, Kit.Player)
	return { x = rule.x, y = rule.y, w = rule.size, h = rule.size }
end

-- a GUI rect in screen px (the stack's coordinates), `origin` the GUI's top left
local function screenRect(r: SkyCarPilotHudLayout.Rect, origin: Vector2): SkyCarPilotHudLayout.Rect
	return { x = r.x + origin.X, y = r.y + origin.Y, w = r.w, h = r.h }
end

local function place()
	local area = HudViewport.area(gui)
	local viewH = HudViewport.height(D.ReferenceHeight)
	local isTouch = HudViewport.touch(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	touch:set(isTouch)
	hudScale:set(SettingsRules.scale(viewH, D))
	if isTouch then
		local jump = jumpBox(area)
		-- the GUI stands inside the safe area: its top left is the insets, and the thumbstick zone is the screen's
		local origin = gui.AbsolutePosition
		local safeRight = HudViewport.safeRight(gui)
		local screenW = area.X + origin.X + safeRight
		-- the right menu column's left edge: the present discs' extent in from the GUI's right (the board's rule)
		local _, discs = EdgeSlot.index(D.EdgeButtons, "", EdgeSlot.shown(player, D.EdgePresence))
		local hud = SettingsRules.scale(viewH, D)
		local railLeft = area.X - EdgeSlot.extent(discs, area.Y, hud, D, jump.y, safeRight)
		local railTop =
			EdgeSlot.top(D.EdgeButtons, EdgeSlot.shown(player, D.EdgePresence), area.Y, hud, D, jump.y, safeRight)
		local t = SkyCarPilotHudLayout.touch({
			viewH = viewH,
			guiW = area.X,
			guiH = area.Y,
			railLeft = railLeft,
			railTop = railTop,
			thumb = SkyCarPilotHudLayout.thumbArea(screenW, viewH, { left = origin.X, top = origin.Y }, SPEC),
		}, PILL_W, TOAST_W, SPEC)
		partScale:set(t.scale)
		pillAt:set(UDim2.fromOffset(t.pill.x, t.pill.y))
		pillRect:set(screenRect(t.pill, origin))
		toastRoom:set(screenRect(t.toast, origin))
		local rects: { [string]: SkyCarPilotHudLayout.Rect } =
			{ lock = t.lock, exit = t.exit, up = t.up, down = t.down, boost = t.boost }
		for name, rect in rects do
			cells[name]:set(boxOf(rect, t.scale))
		end
		return
	end
	partScale:set(SkyCarPilotHudLayout.scale(viewH, SPEC))
	pillRect:set(nil)
	toastRoom:set(nil)
	local screen: SkyCarHudLayout.Screen = {
		viewH = viewH,
		guiW = area.X,
		guiH = area.Y,
		touch = false,
		chatBottom = chat.bottom(),
	}
	for _, name in { Mode.Pilot, Mode.Passenger } do
		local size = SIZES[name]
		local at = SkyCarPilotHudLayout.place(screen, size, SPEC, LiftHudLayout.panelSlot)
		local box: Fusion.Value<UDim2> = if name == Mode.Pilot then pilotBox else passengerBox
		local pos: Fusion.Value<UDim2> = if name == Mode.Pilot then pilotAt else passengerAt
		pos:set(UDim2.fromOffset(at.x, at.y))
		box:set(UDim2.fromOffset(at.w, at.h))
	end
end

-- ---------------------------------------------------------------- the desktop panels

local glassAt = scope:Value(nil :: number?) -- the Pane's glass by daylight (R11); nil: the plate's own

local function panel(kind: SkyCarPilotHudLayout.Mode, at: Fusion.Value<UDim2>, box: Fusion.Value<UDim2>): Frame
	local pane = SkyCarPilotHudPanel.Panel(scope, {
		mode = kind,
		size = SIZES[kind],
		spec = SPEC,
		scale = hudScale,
		title = WORDS.Title,
		state = stateWord,
		speed = speedWords,
		height = heightWords,
		clearance = clearanceWords,
		pilot = pilotName,
		labels = { speed = WORDS.Speed, height = WORDS.Height },
		lock = lockControl,
		exit = exitControl,
		onLock = SkyCarPilotState.lock,
		onExit = SkyCarPilotState.exit,
	})
	-- the glass sheet is the box the placement gives, its edge line inside it
	local plate = pane.BackgroundTransparency
	scope:Hydrate(pane)({
		BackgroundTransparency = scope:Computed(function(use): number
			local t = use(glassAt)
			return if t ~= nil then t else plate
		end),
	})
	local parts: { Instance } = { pane }
	return scope:New("Frame")({
		Name = if kind == "Pilot" then NAME.Pilot else NAME.Passenger,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Position = at,
		Size = box,
		Visible = scope:Computed(function(use): boolean
			return not use(touch) and use(mode) == (if kind == "Pilot" then Mode.Pilot else Mode.Passenger)
		end),
		[Children] = parts,
		Parent = gui,
	}) :: Frame
end

panel("Pilot", pilotAt, pilotBox)
panel("Passenger", passengerAt, passengerBox)

-- the glass by daylight (R11): MoonGlass with the sky car's seat as an outdoor seat, read while a desktop panel shows
local glass = MoonGlass.new({
	sun = Kit.Atmosphere.Sun,
	glass = { day = D.GlassTransparencyDay, night = D.GlassTransparencyNight, marginHours = D.GlassDayMarginHours },
	outdoorAreas = string.split(D.GlassDayAreas, ","),
	outdoorSeatTags = { Kit.SkyCar.Names.SeatTag },
	tick = Kit.Profile.AreaTick,
	paint = function(t: number)
		glassAt:set(t)
	end,
})
life:add(function()
	glass.destroy()
end)

-- ---------------------------------------------------------------- the touch controls

-- the readout pill: a pilot's with the state word, a passenger's with SPEED, HEIGHT and the clearance line only (SkyCarReadoutPill)
local function readoutPill(kind: string): Frame
	local pill = SkyCarReadoutPill.Pill(scope, {
		state = if kind == Mode.Pilot then stateWord else nil,
		stateWidth = STATE_W,
		speed = speedWords,
		height = heightWords,
		clearance = clearanceWords,
		labels = { speed = WORDS.Speed, height = WORDS.Height },
	})
	local scaled: { Instance } = { scope:New("UIScale")({ Scale = partScale }) :: UIScale }
	scope:Hydrate(pill)({
		Name = NAME.Pill,
		Position = pillAt,
		Visible = scope:Computed(function(use): boolean
			return use(touch) and use(mode) == kind
		end),
		Parent = gui,
		[Children] = scaled,
	})
	return pill
end
readoutPill(Mode.Pilot)
readoutPill(Mode.Passenger)

-- a touch control: a Panel Button over its float glass in a cell of its own box, shown for a pilot on touch only
-- the glass behind a button over the world: the button's own face (Kit.Display.ButtonTransparency) over this makes the
-- boards' 95 percent (Kit.SkyCar.Screen.FloatTransparency): transparencies multiply
local function floatGlass(): Frame
	return scope:New("Frame")({
		Name = NAME.Glass,
		BackgroundColor3 = D.Button,
		BackgroundTransparency = SCREEN.FloatTransparency / D.ButtonTransparency,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) },
	}) :: Frame
end

local function cell(name: string, button: TextButton): Frame
	local parts: { Instance } = { floatGlass(), button, scope:New("UIScale")({ Scale = partScale }) :: UIScale }
	return scope:New("Frame")({
		Name = NAME.Cell .. name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Position = scope:Computed(function(use): UDim2
			return use(cells[name])[1]
		end),
		Size = scope:Computed(function(use): UDim2
			return use(cells[name])[2]
		end),
		Visible = scope:Computed(function(use): boolean
			return use(touch) and use(mode) == Mode.Pilot
		end),
		[Children] = parts,
		Parent = gui,
	}) :: Frame
end

local function spec(
	control: HudProps.UsedAs<SkyCarPilotHudView.Control>,
	press: () -> ()
): HudProps.UsedAs<HudTypes.ButtonSpec>
	return scope:Computed(function(use): HudTypes.ButtonSpec
		local c = use(control)
		local state: HudNames.ButtonState = if c.state == Look.Lit
			then BState.Lit
			elseif c.state == Look.Unavailable then BState.Unavailable
			else BState.Rest
		return { role = Role.Secondary, text = c.text, key = nil, state = state, onActivated = press }
	end)
end

local function pressed(control: HudProps.UsedAs<SkyCarPilotHudView.Control>, press: () -> ()): TextButton
	return HudButton.Button(scope, { spec = spec(control, press), width = HudNames.Width.Panel })
end

local function noop() end

-- LOCK and EXIT: pressed; EXIT also answers a press while it looks Unavailable (item 53)
local lockButton = pressed(lockControl, SkyCarPilotState.lock)
local exitButton = pressed(exitControl, SkyCarPilotState.exit)
scope:Hydrate(exitButton)({
	[OnEvent(EVENT.Activated)] = function()
		if not SkyCarPilotState.readout.low then
			SkyCarPilotState.exit()
		end
	end,
})
cell("lock", lockButton)
cell("exit", exitButton)

-- UP, DOWN and BOOST: held while a touch is down on the button
local function held(
	name: string,
	button: SkyCarFlightNames.Button,
	control: HudProps.UsedAs<SkyCarPilotHudView.Control?>
)
	local used = scope:Computed(function(use): SkyCarPilotHudView.Control
		local c = use(control)
		return if c ~= nil then c else { text = "", state = Look.Rest, cap = nil }
	end)
	local hit = pressed(used, noop)
	scope:Hydrate(hit)({
		[OnEvent(EVENT.InputBegan)] = function(io: InputObject)
			if HOLD[io.UserInputType] ~= true then
				return
			end
			SkyCarPilotState.press(button, true)
			-- the hold ends with this input itself, wherever the finger is when it lifts
			local ended: RBXScriptConnection? = nil
			ended = io:GetPropertyChangedSignal(PROP.UserInputState):Connect(function()
				if io.UserInputState == Enum.UserInputState.End or io.UserInputState == Enum.UserInputState.Cancel then
					SkyCarPilotState.press(button, false)
					if ended ~= nil then
						ended:Disconnect()
					end
				end
			end)
		end,
	})
	cell(name, hit)
end
held(
	"up",
	BUTTON.Up,
	scope:Computed(function(use): SkyCarPilotHudView.Control?
		return use(controls).up
	end)
)
held(
	"down",
	BUTTON.Down,
	scope:Computed(function(use): SkyCarPilotHudView.Control?
		return use(controls).down
	end)
)
held(
	"boost",
	BUTTON.Boost,
	scope:Computed(function(use): SkyCarPilotHudView.Control?
		return use(controls).boost
	end)
)

-- ---------------------------------------------------------------- the toast

local toastSpec = scope:Computed(function(use): HudTypes.SlotPillSpec?
	local words = use(toastWords)
	if words == nil or use(mode) ~= Mode.Pilot or not use(toastBoxed) then
		return nil
	end
	return {
		words = { heading(words) },
		icon = HudIcons.Name.warn,
		actions = nil,
		confirm = nil,
		tag = nil,
		seconds = nil,
	}
end)
local toast = HudSlotPill.SlotPill(scope, { slot = HudNames.Slot.Toast, spec = toastSpec })
local toastScale = scope:New("UIScale")({ Scale = partScale }) :: UIScale
scope:Hydrate(toast)({
	Name = NAME.Toast,
	Position = toastAt,
	Parent = gui,
	[Children] = { toastScale },
})

-- the toast's place is the stack's (HudToastStack.Name.Pilot): shown with the pill's size while it has words (and again
-- when its size settles), its box turned into GUI px, hidden where the stack has no room
local stack = HudToastStack.shared()
local toastClaim = stack.claim(HudToastStack.Name.Pilot, { w = 0, h = 0 })
local readoutClaim = stack.claim(HudToastStack.Name.Readout, { w = 0, h = 0 })
HudToastStackHost.start()
local toastOn = scope:Computed(function(use): boolean
	return use(toastWords) ~= nil and use(mode) == Mode.Pilot
end)
local function claimToast()
	if peek(toastOn) then
		local size = toast.AbsoluteSize
		if size.X > 0 then -- not yet laid out: its size settling calls this again
			-- on a touch phone the toast is pinned where the board draws it, under the pill; on a desktop the stack places it
			local room = peek(toastRoom)
			local at = if room ~= nil then SkyCarPilotHudLayout.toastBox(room, size.X, size.Y) else nil
			toastClaim.show({ w = size.X, h = size.Y }, at)
		end
	else
		toastClaim.hide()
	end
end
life:add(toastClaim.onBox(function(box: HudToastStack.Rect?)
	toastBoxed:set(box ~= nil)
	if box ~= nil then
		local origin = gui.AbsolutePosition
		toastAt:set(UDim2.fromOffset(box.x - origin.X, box.y - origin.Y))
	end
end))
life:add(scope:Observer(toastOn):onChange(claimToast))
life:add(scope:Observer(toastRoom):onChange(claimToast))

-- the touch readout pill is pinned too, so the stack keeps every other toast clear of it
local function claimReadout()
	local r = peek(pillRect)
	if r ~= nil and peek(mode) ~= Mode.None then
		readoutClaim.show({ w = r.w, h = r.h }, r)
	else
		readoutClaim.hide()
	end
end
life:add(scope:Observer(pillRect):onChange(claimReadout))
life:add(scope:Observer(mode):onChange(claimReadout))
life:add(readoutClaim.hide)
life:add(toast:GetPropertyChangedSignal(PROP.AbsoluteSize):Connect(claimToast))
life:add(toastClaim.hide)

local tooHighTurn = 0 -- the latest EXIT-up-high answer; an older one's end clears nothing
life:add(SkyCarPilotState.onTooHigh(function()
	tooHighTurn += 1
	local turn = tooHighTurn
	tooHigh:set(true)
	task.delay(SCREEN.TooHighHold, function()
		if tooHighTurn == turn then
			tooHigh:set(false)
		end
	end)
end))

-- ---------------------------------------------------------------- who the screens are for

local watch = SkyCarSeatWatch.new(player, Kit.SkyCar.Names)
life:add(watch.destroy)
local carScope = life:add(Scope.new()) -- the passenger car's connections
local sampler = life:add(Scope.new()) -- the passenger's per-frame sampling
local ground = SkyCarProbe.params()

-- a player's display name from a UserId attribute, "" when none is here
local function nameOf(id: unknown): string
	local who = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	return if who ~= nil then who.DisplayName else ""
end

-- the pilot's name on the passenger panel: the pilot's, else the owner's while nobody flies
local function renamePilot(car: Model)
	local name = nameOf(car:GetAttribute(PILOTED))
	if name == "" then
		name = nameOf(car:GetAttribute(OWNER))
	end
	pilotName:set(name)
end

local sampled = "" -- the words last sampled
local warnedStreet = false -- the missing street height is warned once
local function sample(car: Model)
	local root = car.PrimaryPart
	if root == nil then
		return
	end
	local character = player.Character
	ground.FilterDescendantsInstances = if character ~= nil then { car, character } else { car }
	local clearance = SkyCarProbe.clearance(ground, root, FLIGHT)
	-- the street's height is on the cars' folder; the world's zero plane while it is not
	local folder = car.Parent
	local street = if folder ~= nil then folder:GetAttribute(STREET) else nil
	local streetY = if type(street) == "number" then street else nil
	if streetY == nil and not warnedStreet then
		warnedStreet = true
		warn(MODULE .. "no " .. STREET .. " on the cars' folder; HEIGHT reads over the world's zero plane")
	end
	local altitude = SkyCarPilotHudView.altitude(root.Position.Y, streetY)
	local speed = root.AssemblyLinearVelocity.Magnitude
	local height = if clearance ~= nil then clearance else SkyCarProbe.missHeight(root.Position.Y, streetY, FLIGHT)
	local reading = SkyCarPassenger.readout(speed, height, clearance, altitude, FLIGHT)
	-- nothing is made unless a shown whole metre or a flag changed
	local key = SkyCarPilotHudView.speed(speed, WORDS, MPS)
		.. SkyCarPilotHudView.height(altitude, WORDS, MPS)
		.. SkyCarPilotHudView.clearance(clearance, WORDS, MPS, REACH)
		.. tostring(reading.low)
		.. tostring(reading.stopped)
	if key ~= sampled then
		sampled = key
		show(reading)
	end
end

-- the mode shown; the daylight glass is read while a screen shows
local function setMode(now: string)
	mode:set(now)
	glass.setOpen(now ~= Mode.None)
end

local function settle()
	carScope:clean()
	sampler:clean()
	local car = watch.car()
	local mine = SkyCarPilotState.readout.piloting
	if mine then
		setMode(Mode.Pilot)
		show(readoutNow())
		return
	end
	-- a passenger of a player's car; the scheduled ride's riders have no Owner and keep SkyCarHud's panel
	if car ~= nil and car:GetAttribute(OWNER) ~= nil then
		setMode(Mode.Passenger)
		renamePilot(car)
		carScope:add(car:GetAttributeChangedSignal(PILOTED):Connect(function()
			renamePilot(car)
		end))
		sampler:add(RunService.Heartbeat:Connect(function()
			sample(car)
		end))
		return
	end
	setMode(Mode.None)
end

life:add(watch.onChanged(settle))
life:add(SkyCarPilotState.onChanged(function()
	if SkyCarPilotState.readout.piloting then
		if peek(mode) ~= Mode.Pilot then
			settle()
		else
			show(readoutNow())
		end
	elseif peek(mode) == Mode.Pilot then
		settle()
	end
end))

-- ---------------------------------------------------------------- the watches

life:add(UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
	local now = SkyCarInputKind.of(kind)
	if now ~= peek(input) then
		input:set(now)
	end
end))
life:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	chat.reset()
	place()
end))
for _, c in HudViewport.watch(place) do
	life:add(c)
end
for _, c in HudViewport.watchCamera(place) do
	life:add(c)
end
for _, c in EdgeSlot.watch(player, D.EdgePresence, place, D.EdgeJumpAttribute) do
	life:add(c)
end

gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
life:add(chat.watch(place))
settle()

life:add(script.Destroying:Connect(function()
	life:clean()
	Fusion.doCleanup(scope)
end))
