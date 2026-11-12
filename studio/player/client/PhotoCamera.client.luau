--!strict
-- Photo mode (phase 5q, README section 28), on each client: a free camera for shots, with every HUD hidden.
-- On and off. Kit.PhotoMode.Key or the PHOTO disc turns it on; the Key again or the overlay's EXIT turns it off, and so
-- do a death, the character leaving or a new one, the player boarding a lift (the LiftAttribute set; it can't start
-- in a car either), the camera taken by another script (its CameraType changed) or a new CurrentCamera.
-- On. It records the camera's FieldOfView, Focus, CFrame, CameraSubject and CameraType and each core UI type's state;
-- then sets the camera Scriptable, turns the core UI off, and holds the HUD off (PhotoHold): every ScreenGui and
-- BillboardGui in PlayerGui (PhotoNames.Held: the screen HUDs and the HUD's world markers, the party's YOUR TABLE and
-- the seat labels) but its own and Keep's (the teleport's fade and Roblox's touch controls), by events: one added or
-- turned on meanwhile is turned off too. The proximity prompts are off (ProximityPromptService), the
-- mouse in its default behaviour, the character still: its HumanoidRootPart anchored locally (the client owns its
-- character, so everyone sees it hold) and the Humanoid's Jumping state off (which also hides the touch jump button).
-- The LocalPlayer's Attribute is true, which the dance HUD reads to leave its ScreenGui alone.
-- Off. Everything goes back as recorded: the held HUD on (PhotoHold: what it turned off, and what an owner turned on
-- meanwhile; one that left PlayerGui is not), each core UI type, the prompts, the mouse, the
-- root's Anchored, the jump, the attribute; the camera's fields last, CameraType last of them (not when another script
-- took the camera; the subject and CFrame not when the subject has left the game, a respawn's case).
-- The camera. Bound to the render step at Camera plus RenderAfter, after the lift rumble and ECLIPSE's shake, so it is
-- the CFrame drawn; it starts where the camera was, at its FieldOfView in whole degrees within FovMin..FovMax. It
-- flies level along the Humanoid's MoveDirection at Speed: whatever control system runs (WASD and the arrows, a
-- gamepad's left stick, the touch thumbstick) moves the Humanoid relative to the current camera, this one, and MoveDirection carries that as a
-- world direction while the root is anchored. Up and Down, a gamepad's PadUp and PadDown, or the touch UP and DOWN keys
-- fly it straight up and down. A drag on empty screen (mouse, either button, or one finger) or a gamepad's right stick
-- turns it, at rates for LookFov scaled by the FieldOfView, the pitch within PitchMax. Its position stays within Radius
-- of the HumanoidRootPart, read each frame. The wheel, or the overlay's minus and plus, steps the FieldOfView by
-- FovStep; Slower and Faster, or the overlay's minus and plus, step the speed by SpeedStep. No collision.
-- The UI (docs/ui-spec/moonlight-hud/docs/panels/15-photo.md), in the house UI kit's look (Kit.Display) with the shared
-- HUD components (docs/detail-notes/36/hud-components.md), every text through HudText. The PHOTO disc on the right
-- edge is an EdgeDisc (HudIcons' camera, its hover label ButtonText), its place among the discs this player has from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot, re-placed when the screen changes or a disc comes or goes
-- (Kit.Display.EdgePresence); hidden while photo mode is on; while the player is in a lift car (LiftAttribute set) it
-- stays in place Unavailable (dimmed, EdgeDisc.state) and takes no press until they leave the car. While photo mode is
-- on, one overlay: a plate in the Solid plate role (Kit.Display.PlateSolid, near opaque) ScreenMargin under the top
-- middle, as tall as its content (PhotoRules.topHeight; every row a fixed height, growing only in width), SectionGap
-- inside and between its rows: the controls row (EXIT a HudChips cancel chip, PhotoRules.exitKind(); SPEED and FOV
-- each a group on the track fill holding its label, a HudIcons minus chip, its value (SpeedValueWidth or FovValueWidth
-- wide, a warning when its widest value would not fit) and a plus chip at PhotoRules.group's places; HudLines
-- vertical rules between), a rule as wide as that row, and the keyboard's hint (PhotoRules.hints: units of HudChips key
-- caps, a gesture word in Primary and an action in Secondary, split by vertical rules). On a touch screen, UP over DOWN
-- (HudChips, each with its key's cap, Up and Down; lit while held) on a plate at the bottom right; on one without a
-- keyboard the touch hint on a plate under them takes the keyboard's hint's place. Every control is KeyHeight tall in
-- its slot with its words at HudText's Control size; the hints' words are at its Label size. A tap on empty screen
-- (moving under TapSlop, within TapTime) shows or hides the overlay; the mouse pointer shows only with it. Sizes are px
-- at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped to
-- MinScale..MaxScale: SettingsRules.scale, the HUDs' one scale).
-- The extras (PhotoExtras, PhotoExtrasRules): under the controls row, a FILTER row (six looks, each a camera effect) and a
-- FRAME row (four frames, and a STAMP chip), for the PHOTO EXTRAS pass; the frame and the stamp are drawn in a layer of
-- this GUI outside the overlay, so they stay in the shot when the overlay is hidden.
-- Values: ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode); the look: ReplicatedStorage.DalbitDisplay; the
-- names: PhotoNames (Attr the Configuration's attributes, Prop the properties followed), Kit.Display's HudLook.Name.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.PhotoCamera. Mirror of
-- studio/player/client/PhotoCamera.client.luau in the project folder.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local WARN = "DalbitPlayer.PhotoCamera: " -- this script's warnings start with its name

local player = Players.LocalPlayer
local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local Names = require("./PhotoNames")
local ROBLOX, SHARED = PlayerNames.Roblox, PlayerNames.Shared
local A, PROP = Names.Attr, Names.Prop
local PLACE = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
local config = folder:WaitForChild(PlayerNames.Config.PhotoMode)
local display = ReplicatedStorage:WaitForChild(PLACE.Display)
local PhotoRules = require("./PhotoRules")
local PhotoHold = require("./PhotoHold")
local PhotoExtras = require("./PhotoExtras")
local SettingsRules = require("./SettingsRules")
local EdgeSlot = require("./EdgeSlot")
local EdgeBox = require("./EdgeBox")
local HudText = require("./HudText")
local HudLook = require("./HudLook")
local HudViewport = require("./HudViewport")
local HudNames = require("./HudNames")
local HudChips = require("./HudChips")
local HudLines = require("./HudLines")
local HudIcons = require("./HudIcons")
local EdgeDisc = require("./EdgeDisc")
local LOOK = HudLook.Name

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- the values EdgeSlot and the HUD scale (SettingsRules.scale) read (PhotoMode.server publishes them once, before the
-- Configuration's Parent)
local P: SettingsRules.Sizes & EdgeSlot.Spacing = table.freeze({
	ReferenceHeight = cfg(A.ReferenceHeight),
	MinScale = cfg(A.MinScale),
	MaxScale = cfg(A.MaxScale),
	ScreenMargin = cfg(A.ScreenMargin),
	ButtonSize = cfg(A.ButtonSize),
	ButtonGap = cfg(A.ButtonGap),
	RowGap = cfg(A.RowGap),
	TargetSpacing = cfg(A.TargetSpacing),
})

-- the key Kit.PhotoMode names under `field`; a name that is no key stops the script, naming the field
local function keyCode(field: string): Enum.KeyCode
	local name = cfg(field)
	local code = Enum.KeyCode:FromName(name)
	if code == nil then
		error(WARN .. field .. " " .. tostring(name) .. " is not a KeyCode")
	end
	return code
end
local KEY = keyCode(A.Key)
local UP, DOWN = keyCode(A.Up), keyCode(A.Down)
local SLOWER, FASTER = keyCode(A.Slower), keyCode(A.Faster)
local PAD_UP, PAD_DOWN = keyCode(A.PadUp), keyCode(A.PadDown)
local ATTRIBUTE: string, LIFT: string = cfg(A.Attribute), cfg(A.LiftAttribute)
local PRESENCE: string = look(LOOK.EdgePresence)
local JUMP: string = look(LOOK.EdgeJumpAttribute) -- the touch jump button's box, which the discs stand over
local COVER: string = look(LOOK.EdgeCoverAttribute) -- the disc a panel covering the rail keeps (EdgeSlot.shows)
local RADIUS: number, PITCH_MAX: number = cfg(A.Radius), math.rad(cfg(A.PitchMax))
local KEEP: { [string]: boolean } = {}
for _, name in string.split(cfg(A.Keep), ",") do
	KEEP[name] = true
end
table.freeze(KEEP)
-- the camera's fields photo mode records, in the order they are put back: CameraType last, so the camera's own
-- control starts from the recorded CFrame
local CAMERA = table.freeze({ "FieldOfView", "Focus", "CFrame", "CameraSubject", "CameraType" })
-- every core UI type but All
local CORE: { Enum.CoreGuiType } = {}
for _, t in Enum.CoreGuiType:GetEnumItems() do
	if t ~= Enum.CoreGuiType.All then
		table.insert(CORE, t)
	end
end
table.freeze(CORE)
local function setCore(t: Enum.CoreGuiType, on: boolean)
	StarterGui:SetCoreGuiEnabled(t, on)
end
local function getCore(t: Enum.CoreGuiType): boolean
	return StarterGui:GetCoreGuiEnabled(t)
end

-- ---------------------------------------------------------------- the look (Kit.Display, the shared components)
local RING_WIDTH = look(LOOK.RingWidth)
local CONTROL_H: number = cfg(A.KeyHeight) -- every control's slot in the controls row and the UP and DOWN plate
local ROW_GAP: number, SECTION_GAP: number, PAD_X: number = cfg(A.RowGap), cfg(A.SectionGap), cfg(A.ChipPaddingX)
local GROUP_PAD: number, UNIT: number = cfg(A.GroupPaddingX), cfg(A.Unit)
local CONTROL = HudText.Size.Control -- the controls row's words (Kit.Display.ControlTextSize)
local HINT = HudText.Size.Label -- the hints' words (Kit.Display.LabelTextSize)
local HAIRLINE = HudLook.number(HudLook.Name.Hairline) -- a rule's thickness (HudLines.rule)
-- a hint line's sizes: a line with key caps is a cap tall, one without a label line
local LINE: PhotoRules.LineSizes = table.freeze({ keyCap = cfg(A.KeyCapSize), label = cfg(A.LabelHeight) })
-- the top plate's sizes (PhotoRules.topHeight): every row a fixed height, so the plate is as tall as its content
local TOP: PhotoRules.PlateSizes = table.freeze({
	pad = SECTION_GAP,
	controls = CONTROL_H,
	gap = SECTION_GAP,
	rule = HAIRLINE,
	lineGap = ROW_GAP,
	keyCap = LINE.keyCap,
	label = LINE.label,
	extraRows = PhotoExtras.rowCount,
})
-- the marks the hints are written with, and the hints' lines (PhotoRules.hints of Kit's text)
local MARKS: PhotoRules.Marks =
	{ line = cfg(A.HintLine), unit = cfg(A.HintUnit), open = cfg(A.KeyOpen), close = cfg(A.KeyClose) }
local KEYS_LINES = PhotoRules.hints(cfg(A.KeysHint), MARKS)
local TOUCH_LINES = PhotoRules.hints(cfg(A.TouchHint), MARKS)

-- a clear Frame `name`d (when given), as large as `size` or its content
local function box(parent: Instance?, name: string?, size: UDim2, auto: Enum.AutomaticSize): Frame
	local f = Instance.new("Frame")
	if name ~= nil then
		f.Name = name
	end
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.AutomaticSize = auto
	f.Parent = parent
	return f
end

-- children of `parent` in a row or a column, `gap` apart, centred both ways
local function list(parent: Instance, direction: Enum.FillDirection, gap: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = direction
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, gap)
	l.Parent = parent
	return l
end

local function padding(parent: Instance, x: number, y: number)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, x), UDim.new(0, x)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, y), UDim.new(0, y)
	pad.Parent = parent
end

-- A control's slot: a clear Frame `width` x CONTROL_H at `order` in its row, the chip (HudChips) centred in it,
-- CONTROL_H tall with its words at the Control size, so the row's geometry (PhotoRules.group, calculations section 11)
-- holds.
local function control(
	parent: Instance,
	width: number,
	order: number,
	opts: HudChips.ChipOptions
): (HudChips.Chip, Frame)
	local slot = box(parent, nil, UDim2.fromOffset(width, CONTROL_H), Enum.AutomaticSize.None)
	slot.LayoutOrder = order
	opts.height, opts.size = CONTROL_H, CONTROL
	local chip = HudChips.chip(slot, opts)
	chip.root.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.root.Position = UDim2.fromScale(0.5, 0.5)
	return chip, slot
end

-- photo mode off (set below, with the state it puts back); restoreCamera false leaves the camera to the script
-- that took it
local leave: (boolean) -> ()

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = Names.Inst.Gui
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg(A.DisplayOrder)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- photo mode on (set below, with the state it records)
local enter: () -> ()
-- the PHOTO disc (EdgeDisc: the camera icon, its hover label ButtonText), sized in screen px by place; a press turns
-- photo mode on
local disc = EdgeDisc.new(gui, {
	name = cfg(A.EdgeSelf),
	icon = HudIcons.Name.camera,
	label = cfg(A.ButtonText),
	onActivated = function()
		enter()
	end,
})
disc.root.AnchorPoint = Vector2.new(1, 0.5)

-- the disc Unavailable (dimmed, no press) in a lift car, at rest elsewhere
local function dim()
	EdgeDisc.state(disc, if player:GetAttribute(LIFT) ~= nil then HudNames.State.Unavailable else HudNames.State.Rest)
end
dim()

-- the overlay (docs/ui-spec/moonlight-hud/docs/panels/15-photo.md): each piece on a plate, at the HUD scale
local overlay = box(nil, Names.Inst.Overlay, UDim2.fromScale(1, 1), Enum.AutomaticSize.None)
overlay.Visible = false
overlay.Parent = gui
-- a holder for plates, padded by RingWidth so a plate's edge line (drawn outside it) lies inside the holder on every
-- side; nothing above it clips
local function holder(name: string, anchor: Vector2, align: Enum.HorizontalAlignment): (Frame, UIScale)
	local f = box(overlay, name, UDim2.new(), Enum.AutomaticSize.XY)
	f.AnchorPoint = anchor
	list(f, Enum.FillDirection.Vertical, ROW_GAP).HorizontalAlignment = align
	padding(f, RING_WIDTH, RING_WIDTH)
	local scale = Instance.new("UIScale")
	scale.Parent = f
	return f, scale
end

-- A plate: a glass plate in the Solid plate role (Kit.Display.PlateSolid, near opaque), CornerRadius corners, `height`
-- px tall (its content's, padY above and below included) and as wide as its content with padX each side; a press on
-- it is not a tap on empty screen.
local function plate(parent: Instance, name: string, order: number, padX: number, padY: number, height: number): Frame
	local f = box(nil, name, UDim2.fromOffset(0, height), Enum.AutomaticSize.X)
	f.LayoutOrder = order
	f.Active = true
	HudText.plate(f, HudText.PlateRole.Solid)
	HudLook.corner(f, cfg(A.CornerRadius))
	padding(f, padX, padY)
	f.Parent = parent
	return f
end

-- a text at `size` in `role`, as wide as its words (or `width`, centred) and its parent's height, at `order`
local function words(
	parent: Instance,
	text: string,
	size: string,
	role: string,
	order: number,
	width: number?
): TextLabel
	local t = HudText.new("TextLabel", nil, { text = text, size = size, role = role })
	t.LayoutOrder = order
	if width ~= nil then
		t.Size = UDim2.new(0, width, 1, 0)
	else
		t.Size = UDim2.fromScale(0, 1)
		t.AutomaticSize = Enum.AutomaticSize.X
	end
	t.Parent = parent
	return t
end

-- the top: one plate at the top middle, the controls row, a rule and the keyboard's hint, SectionGap apart; as tall as
-- the controls row alone where the keyboard's hint is hidden (set on entering)
local TOP_KEYS, TOP_BARE = PhotoRules.topHeight(KEYS_LINES, TOP), PhotoRules.topHeight(nil, TOP)
local top, topScale = holder(Names.Inst.Top, Vector2.new(0.5, 0), Enum.HorizontalAlignment.Center)
local topPlate = plate(top, Names.Inst.Plate, 1, SECTION_GAP, SECTION_GAP, TOP_KEYS)
list(topPlate, Enum.FillDirection.Vertical, SECTION_GAP)
local bar = box(topPlate, Names.Inst.Controls, UDim2.fromOffset(0, CONTROL_H), Enum.AutomaticSize.X)
bar.LayoutOrder = 1
list(bar, Enum.FillDirection.Horizontal, SECTION_GAP)

-- a group's value at ValueFormat
local function valueText(value: number): string
	return string.format(cfg(A.ValueFormat), value)
end
-- the controls row's parts' widths in order, for the rule under it
local barWidths: { number } = {}
-- a vertical rule ControlRuleLength tall between the row's groups
local function divider(order: number)
	HudLines.rule(bar, { vertical = true, length = cfg(A.ControlRuleLength) }).LayoutOrder = order
	table.insert(barWidths, HAIRLINE)
end

-- EXIT in the cancel fill, as wide as its word with GroupPaddingX each side
local exitWidth = PhotoRules.valueWidth(HudText.width(cfg(A.ExitText), CONTROL), GROUP_PAD, UNIT)
table.insert(barWidths, exitWidth)
control(bar, exitWidth, 1, {
	text = cfg(A.ExitText),
	kind = PhotoRules.exitKind(),
	onActivated = function()
		leave(true)
	end,
})
divider(2)

-- A group's words: its label, its least and most values, and its value's width (Kit.PhotoMode's SpeedValueWidth or
-- FovValueWidth).
type GroupSpec = { label: string, least: number, most: number, valueW: number }

-- A SPEED or FOV group on the track fill: its label, a minus, its value (spec.valueW wide, its words centred) and a
-- plus, at PhotoRules.group's places; the minus and plus call step(-1) and step(1). Returns the value's text.
-- Its width joins barWidths. A widest value wider than valueW warns: its words would run into the buttons.
local function group(name: string, spec: GroupSpec, order: number, step: (number) -> ())
	local label, valueW = spec.label, spec.valueW
	local labelW = HudText.width(label, CONTROL)
	local widest = math.max(HudText.width(valueText(spec.least), CONTROL), HudText.width(valueText(spec.most), CONTROL))
	if widest > valueW then
		warn(WARN .. label .. "'s widest value is " .. widest .. " px, past its " .. valueW .. " px readout")
	end
	local at = PhotoRules.group(labelW, valueW, { padLeft = GROUP_PAD, gap = ROW_GAP, button = CONTROL_H })
	local g = box(bar, name, UDim2.fromOffset(at.width, CONTROL_H), Enum.AutomaticSize.None)
	table.insert(barWidths, at.width)
	g.BackgroundColor3 = look(LOOK.Led)
	g.BackgroundTransparency = HudLook.number(HudLook.Name.TrackFillTransparency)
	g.LayoutOrder = order
	HudLook.corner(g)
	words(g, label, CONTROL, HudText.Role.Primary, 0).Position = UDim2.fromOffset(at.labelX, 0)
	local _, minus = control(g, CONTROL_H, 0, {
		icon = HudIcons.Name.minus,
		kind = HudNames.ChipKind.Square,
		onActivated = function()
			step(-1)
		end,
	})
	minus.Position = UDim2.fromOffset(at.minusX, 0)
	local value = words(g, "", CONTROL, HudText.Role.Primary, 0, valueW)
	value.Position = UDim2.fromOffset(at.valueX, 0)
	local _, plus = control(g, CONTROL_H, 0, {
		icon = HudIcons.Name.plus,
		kind = HudNames.ChipKind.Square,
		onActivated = function()
			step(1)
		end,
	})
	plus.Position = UDim2.fromOffset(at.plusX, 0)
	return value
end
-- the speed and the FieldOfView (set on entering), and their readouts
local speed, fov = 0, 0
local speedText: TextLabel, fovText: TextLabel
local function readouts()
	HudText.text(speedText, valueText(speed))
	HudText.text(fovText, valueText(fov))
end
local SPEED_GROUP: GroupSpec =
	{ label = cfg(A.SpeedText), least = cfg(A.SpeedMin), most = cfg(A.SpeedMax), valueW = cfg(A.SpeedValueWidth) }
local FOV_GROUP: GroupSpec =
	{ label = cfg(A.FovText), least = cfg(A.FovMin), most = cfg(A.FovMax), valueW = cfg(A.FovValueWidth) }
speedText = group(Names.Inst.Speed, SPEED_GROUP, 3, function(by: number)
	speed = PhotoRules.step(speed, by * cfg(A.SpeedStep), cfg(A.SpeedMin), cfg(A.SpeedMax))
	readouts()
end)
divider(4)
fovText = group(Names.Inst.Fov, FOV_GROUP, 5, function(by: number)
	fov = PhotoRules.step(fov, by * cfg(A.FovStep), cfg(A.FovMin), cfg(A.FovMax))
	readouts()
end)

-- the rule under the controls row, as wide as the row (a fixed width, so no part of the plate is sized by the plate)
local topRule = HudLines.rule(topPlate)
topRule.Size = UDim2.fromOffset(PhotoRules.stack(barWidths, SECTION_GAP, 0), HAIRLINE)
topRule.LayoutOrder = 2 + PhotoExtras.rowCount

-- A hint (PhotoRules.hints' lines): its lines RowGap apart, each PhotoRules.lineHeights tall, each line's units
-- SectionGap apart with a vertical rule between, a unit's key caps (HudChips.key), gesture word (Primary) and action
-- (Secondary) RowGap apart. Every line and unit has a fixed height and grows only in width, so a word (its parent's
-- height) never feeds back into its line's height.
local function hintLine(parent: Instance, units: { PhotoRules.Hint }, order: number, height: number)
	local row = box(parent, nil, UDim2.fromOffset(0, height), Enum.AutomaticSize.X)
	row.LayoutOrder = order
	list(row, Enum.FillDirection.Horizontal, SECTION_GAP)
	for i, u in units do
		if i > 1 then
			HudLines.rule(row, { vertical = true }).LayoutOrder = 2 * i - 1
		end
		local cell = box(row, nil, UDim2.fromOffset(0, height), Enum.AutomaticSize.X)
		cell.LayoutOrder = 2 * i
		list(cell, Enum.FillDirection.Horizontal, ROW_GAP)
		for k, key in u.keys do
			HudChips.key(cell, key).root.LayoutOrder = k
		end
		if u.cue ~= nil then
			words(cell, u.cue, HINT, HudText.Role.Primary, #u.keys + 1)
		end
		if u.action ~= nil then
			words(cell, u.action, HINT, HudText.Role.Secondary, #u.keys + 2)
		end
	end
end
-- the hint's lines in `parent`, ROW_GAP apart
local function hint(parent: Instance, lines: { { PhotoRules.Hint } })
	list(parent, Enum.FillDirection.Vertical, ROW_GAP)
	local heights = PhotoRules.lineHeights(lines, LINE)
	for i, units in lines do
		hintLine(parent, units, i, heights[i])
	end
end
local keysHeight = PhotoRules.stack(PhotoRules.lineHeights(KEYS_LINES, LINE), ROW_GAP, 0)
local keysHint = box(topPlate, Names.Inst.Hint, UDim2.fromOffset(0, keysHeight), Enum.AutomaticSize.X)
keysHint.LayoutOrder = 3 + PhotoExtras.rowCount
hint(keysHint, KEYS_LINES)
-- the extras' rows (FILTER, FRAME) under the controls row, and the shot layer holding the frame and the stamp in gui,
-- which hiding the overlay and the HUD leave on
local extras = PhotoExtras.new({
	player = player,
	config = config,
	display = display,
	loadingName = PLACE.DisplayLoading,
	plate = topPlate,
	firstOrder = 2,
	gui = gui,
	rowHeight = CONTROL_H,
	rowGap = ROW_GAP,
	controlSize = CONTROL,
})

-- on touch, at the bottom right: UP over DOWN (FlyKeyWidth wide) on a plate, the touch hint on a plate under it
local flyPad, padScale = holder(Names.Inst.Fly, Vector2.new(1, 1), Enum.HorizontalAlignment.Right)
local flyHeight = PhotoRules.stack({ CONTROL_H, CONTROL_H }, ROW_GAP, SECTION_GAP)
local flyPlate = plate(flyPad, Names.Inst.Keys, 1, SECTION_GAP, SECTION_GAP, flyHeight)
list(flyPlate, Enum.FillDirection.Vertical, ROW_GAP)
local upKey: HudChips.Chip =
	control(flyPlate, cfg(A.FlyKeyWidth), 1, { text = cfg(A.UpText), kind = HudNames.ChipKind.Footer, key = cfg(A.Up) })
local downKey: HudChips.Chip = control(
	flyPlate,
	cfg(A.FlyKeyWidth),
	2,
	{ text = cfg(A.DownText), kind = HudNames.ChipKind.Footer, key = cfg(A.Down) }
)
-- a fly key lit while it is held, at rest otherwise
local function lit(k: HudChips.Chip, on: boolean)
	HudChips.state(k, if on then HudNames.State.Lit else HudNames.State.Rest)
end
local touchHeight = PhotoRules.stack(PhotoRules.lineHeights(TOUCH_LINES, LINE), ROW_GAP, PAD_X)
local touchHint = plate(flyPad, Names.Inst.TouchHint, 2, SECTION_GAP, PAD_X, touchHeight)
hint(touchHint, TOUCH_LINES)

gui.Parent = playerGui
HudViewport.confine(gui)

-- ---------------------------------------------------------------- the layout
-- the HUD scale now (SettingsRules.scale at HudViewport's screen height)
local function hudScale(): number
	return SettingsRules.scale(HudViewport.height(P.ReferenceHeight), P)
end

local active = false

local function place()
	local s = hudScale()
	local jump = EdgeBox.read(player, JUMP, gui.AbsolutePosition)
	local slot = EdgeSlot.place(
		look(LOOK.EdgeButtons),
		cfg(A.EdgeSelf),
		EdgeSlot.shown(player, PRESENCE),
		HudViewport.area(gui).Y,
		s,
		P,
		if jump ~= nil then jump.y else nil,
		HudViewport.safeRight(gui)
	)
	disc.root.Visible = slot ~= nil and not active and EdgeSlot.shows(cfg(A.EdgeSelf), player:GetAttribute(COVER))
	if slot ~= nil then
		disc.root.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.root.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	local margin = cfg(A.ScreenMargin) * s
	topScale.Scale, padScale.Scale = s, s
	extras.scale(s)
	top.Position = UDim2.new(0.5, 0, 0, margin)
	flyPad.Position = UDim2.new(1, -margin, 1, -margin)
end
-- script-lifetime: the presence attributes and this script's own GUI (ResetOnSpawn off) live for the whole session
EdgeSlot.watch(player, PRESENCE, place, JUMP, COVER)
gui:GetPropertyChangedSignal(PROP.AbsoluteSize):Connect(place)
HudViewport.watch(place)
local viewportWatch: RBXScriptConnection? = nil -- the current camera's, replaced with the camera
local function watchViewport()
	if viewportWatch ~= nil then
		viewportWatch:Disconnect()
		viewportWatch = nil
	end
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		viewportWatch = camera:GetPropertyChangedSignal(PROP.ViewportSize):Connect(place)
	end
	place()
end
watchViewport()

-- ---------------------------------------------------------------- state
local saved: { [string]: any } = {} -- the camera's recorded fields, by name
local hold: PhotoHold.Hold? = nil -- the HUD held off while photo mode is on
local coreWas: { [Enum.CoreGuiType]: boolean } = {} -- each core UI type: on
local promptsWere, mouseWas, iconWas = true, Enum.MouseBehavior.Default, true
local heldRoot: BasePart? = nil -- the root photo mode anchored, and how it was
local anchoredWas = false
local jumper: Humanoid? = nil -- the Humanoid whose jump photo mode turned off, and how it was
local jumpWas = true
local cameraWatch: RBXScriptConnection? = nil
local pos, yaw, pitch = Vector3.zero, 0, 0
-- the press turning the view: the input, whether it is the mouse's, when it began and how far it has moved
type Drag = { input: InputObject, mouse: boolean, at: number, moved: number }
local drag: Drag? = nil
local flying: { [InputObject]: number } = {} -- 1 or -1: touches holding UP or DOWN

-- a reason photo mode couldn't start, warned once each
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn(WARN .. reason)
	end
end

-- PlayerGui's children photo mode leaves alone: its own GUI, Keep's, and any class PhotoNames.Held doesn't name
local function skip(g: Instance): boolean
	local held = g:IsA(Names.Held.ScreenGui) or g:IsA(Names.Held.BillboardGui)
	return g == gui or KEEP[g.Name] == true or not held
end

local function showOverlay(on: boolean)
	overlay.Visible = on
	UserInputService.MouseIconEnabled = on
end

-- the living character's Humanoid and its root, or nil
local function bodyOf(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	if humanoid ~= nil and humanoid.Health > 0 and humanoid.RootPart ~= nil then
		return humanoid, humanoid.RootPart
	end
	return nil, nil
end

-- the vertical flight from the keys, a gamepad and the touch keys: 1 up, -1 down, 0 none
local function vertical(): number
	local v = 0
	if UserInputService:GetFocusedTextBox() == nil then
		if UserInputService:IsKeyDown(UP) then
			v += 1
		end
		if UserInputService:IsKeyDown(DOWN) then
			v -= 1
		end
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, PAD_UP) then
		v += 1
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, PAD_DOWN) then
		v -= 1
	end
	for _, d in flying do
		v += d
	end
	return math.clamp(v, -1, 1)
end

-- a gamepad's right stick past the deadzone, or nil
local function rightStick(): Vector3?
	if not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return nil
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			return if input.Position.Magnitude > cfg(A.PadDeadzone) then input.Position else nil
		end
	end
	return nil
end

-- the look's rate for `degrees` per unit at LookFov, at the current FieldOfView
local function rate(degrees: number): number
	return math.rad(degrees) * fov / cfg(A.LookFov)
end

-- photo mode is one of the edge panels, one open at a time (EdgeSlot.panel, set below): turning it on closes another
-- disc's panel, and another disc's panel opening turns it off
local edge: EdgeSlot.Panel

local function frame(dt: number)
	local camera = workspace.CurrentCamera
	local humanoid, root = bodyOf()
	if camera == nil or humanoid == nil or root == nil then
		-- the character dead or gone (its own events end photo mode too) or no camera: photo mode ends
		leave(true)
		return
	end
	local stick = rightStick()
	if stick ~= nil then
		yaw, pitch = PhotoRules.look(yaw, pitch, stick.X * dt, -stick.Y * dt, rate(cfg(A.PadLook)), PITCH_MAX)
	end
	local turn = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local move = humanoid.MoveDirection
	local dir = Vector3.new(PhotoRules.fly(move.X, move.Z, vertical()))
	local p, c = pos + dir * speed * dt, root.Position
	pos = Vector3.new(PhotoRules.clamp(p.X, p.Y, p.Z, c.X, c.Y, c.Z, RADIUS))
	camera.CFrame = CFrame.new(pos) * turn
	camera.Focus = CFrame.new(pos)
	camera.FieldOfView = fov
end

enter = function()
	local camera = workspace.CurrentCamera
	local humanoid, root = bodyOf()
	-- already on, or in a lift car (its disc dimmed, by design): nothing to start
	if active or player:GetAttribute(LIFT) ~= nil then
		return
	end
	if camera == nil or humanoid == nil or root == nil then
		warnOnce("photo mode needs a camera and a living character")
		return
	end
	active = true
	saved = PhotoRules.save(camera, CAMERA)
	local cf = camera.CFrame
	local rx, ry = cf:ToEulerAnglesYXZ()
	pos, yaw, pitch = cf.Position, ry, math.clamp(rx, -PITCH_MAX, PITCH_MAX)
	-- the camera's own FieldOfView in whole degrees (the readout's width holds whole values), within range
	fov = math.clamp(math.round(camera.FieldOfView), cfg(A.FovMin), cfg(A.FovMax))
	speed = cfg(A.Speed)
	camera.CameraType = Enum.CameraType.Scriptable
	extras.enter(camera)
	cameraWatch = camera:GetPropertyChangedSignal(PROP.CameraType):Connect(function()
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			leave(false)
		end
	end)
	-- the UI
	coreWas = PhotoRules.coreOff(CORE, getCore, setCore, Enum.CoreGuiType.All)
	hold = PhotoHold.start(playerGui, skip)
	promptsWere = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	mouseWas, iconWas = UserInputService.MouseBehavior, UserInputService.MouseIconEnabled
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	-- the character
	heldRoot, anchoredWas = root, root.Anchored
	root.Anchored = true
	jumper, jumpWas = humanoid, humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	player:SetAttribute(ATTRIBUTE, true)
	-- the overlay
	-- a keyboard reads the keys' hint under the controls; a touch screen without one reads the touch hint, and any
	-- touch screen has UP and DOWN
	local touch = HudViewport.touch(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	keysHint.Visible, topRule.Visible = not touch, not touch
	topPlate.Size = UDim2.fromOffset(0, if touch then TOP_BARE else TOP_KEYS)
	touchHint.Visible = touch
	flyPad.Visible = HudViewport.touch(UserInputService.TouchEnabled)
	readouts()
	place()
	showOverlay(true)
	RunService:BindToRenderStep(Names.RenderStep, Enum.RenderPriority.Camera.Value + cfg(A.RenderAfter), frame)
	edge.open()
end

leave = function(restoreCamera: boolean)
	if not active then
		return
	end
	active = false
	RunService:UnbindFromRenderStep(Names.RenderStep)
	if cameraWatch ~= nil then
		cameraWatch:Disconnect()
		cameraWatch = nil
	end
	drag = nil
	extras.leave()
	table.clear(flying)
	lit(upKey, false)
	lit(downKey, false)
	local holding = hold
	if holding ~= nil then
		hold = nil
		holding.stop()
	end
	PhotoRules.coreBack(coreWas, setCore)
	ProximityPromptService.Enabled = promptsWere
	UserInputService.MouseBehavior = mouseWas
	showOverlay(false)
	UserInputService.MouseIconEnabled = iconWas
	if heldRoot ~= nil then
		heldRoot.Anchored = anchoredWas
		heldRoot = nil
	end
	if jumper ~= nil then
		jumper:SetStateEnabled(Enum.HumanoidStateType.Jumping, jumpWas)
		jumper = nil
	end
	player:SetAttribute(ATTRIBUTE, nil)
	local camera = workspace.CurrentCamera
	if restoreCamera and camera ~= nil then
		-- a subject that has left the game (a respawn) is not put back, nor the view it was seen in
		local subject: Instance? = saved.CameraSubject
		if subject ~= nil and not subject:IsDescendantOf(game) then
			saved.CameraSubject, saved.CFrame, saved.Focus = nil, nil, nil
		end
		PhotoRules.restore(camera, saved, CAMERA)
	end
	place()
	edge.close()
end
edge = EdgeSlot.panel(player, look(LOOK.EdgeOpenAttribute), PRESENCE, cfg(A.EdgeSelf), function(open: boolean)
	if open then
		enter()
	else
		leave(true)
	end
end)

local function toggle()
	if active then
		leave(true)
	else
		enter()
	end
end

-- ---------------------------------------------------------------- input
-- Every input connection is script-lifetime: its GUI (ResetOnSpawn off) and UserInputService last the whole session.
-- UP and DOWN fly while a touch (or the mouse) holds them, lit meanwhile
for _, entry in { { k = upKey, d = 1 }, { k = downKey, d = -1 } } do
	entry.k.root.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if active and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
			flying[input] = entry.d
			lit(entry.k, true)
		end
	end)
end
local function released(input: InputObject)
	local d = flying[input]
	if d ~= nil then
		flying[input] = nil
		local still = false
		for _, other in flying do
			still = still or other == d
		end
		if not still then
			lit(if d > 0 then upKey else downKey, false)
		end
	end
end

local function isPress(t: Enum.UserInputType): boolean
	return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == KEY then
		toggle()
	elseif not active then
		return
	elseif input.KeyCode == SLOWER or input.KeyCode == FASTER then
		local by = if input.KeyCode == FASTER then cfg(A.SpeedStep) else -cfg(A.SpeedStep)
		speed = PhotoRules.step(speed, by, cfg(A.SpeedMin), cfg(A.SpeedMax))
		readouts()
	elseif isPress(input.UserInputType) and drag == nil then
		local mouse = input.UserInputType ~= Enum.UserInputType.Touch
		drag = { input = input, mouse = mouse, at = os.clock(), moved = 0 }
		if mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
	if not active then
		return
	end
	local turning = drag
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseWheel and not processed then
		local by = if input.Position.Z > 0 then -cfg(A.FovStep) else cfg(A.FovStep) -- wheel up narrows the view
		fov = PhotoRules.step(fov, by, cfg(A.FovMin), cfg(A.FovMax))
		readouts()
	elseif turning ~= nil and ((turning.mouse and t == Enum.UserInputType.MouseMovement) or input == turning.input) then
		local d = input.Delta
		turning.moved += d.Magnitude
		local k = rate(cfg(if turning.mouse then A.MouseLook else A.TouchLook))
		yaw, pitch = PhotoRules.look(yaw, pitch, d.X, d.Y, k, PITCH_MAX)
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	released(input)
	local turning = drag
	if not active or turning == nil then
		return
	end
	local ends = if turning.mouse then input.UserInputType == turning.input.UserInputType else input == turning.input
	if ends then
		local tap = PhotoRules.isTap(turning.moved, os.clock() - turning.at, cfg(A.TapSlop), cfg(A.TapTime))
		if turning.mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		drag = nil
		if tap then
			showOverlay(not overlay.Visible)
		end
	end
end)

-- ---------------------------------------------------------------- what ends it
-- script-lifetime, as the player's and the workspace's signals below; a Humanoid's Died ends with its character
player:GetAttributeChangedSignal(LIFT):Connect(function()
	if player:GetAttribute(LIFT) ~= nil then
		leave(true)
	end
	dim()
end)
local function watchCharacter(character: Model)
	leave(true)
	local humanoid = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	humanoid.Died:Connect(function()
		leave(true)
	end)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
	leave(true)
end)
if player.Character ~= nil then
	task.spawn(watchCharacter, player.Character)
end
workspace:GetPropertyChangedSignal(PROP.CurrentCamera):Connect(function()
	leave(false)
	watchViewport()
end)
