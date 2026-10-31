-- Player dancing in ECLIPSE (phase 6e, README section 17): a dance button that shows only while the
-- local character's HumanoidRootPart is in the club (inside ClubMin..ClubMax and not inside the vestibule
-- VestibuleMin..VestibuleMax, checked every CheckInterval seconds; left as it is while the LocalPlayer's
-- PhotoAttribute is set, as photo mode hides and restores it); it opens a panel with the moves under a heading per move
-- set (Kit.Emotes.HudSets: Hard, Club, Arms; each set's moves are ClubLife's attribute Moves<Set>, and together they are
-- the Dances attribute), a
-- DANCE chip for random mode (a random uploaded move, then a different one every RandomMin..RandomMax
-- seconds, like the club's dancers; picking a move, tapping DANCE again or anything that stops a dance ends
-- it), a GLOWSTICKS toggle (gear, not a dance: a stick in each hand over whatever move plays, or none; it asks the
-- server through Kit.Emotes.RemoteSticks and is lit while the server's Player attribute Kit.Emotes.SticksAttribute
-- is true, as the emote wheel's CLUB page chip is; the sticks stay till toggled off, death or leaving), a speed slider (SliderMin..SliderMax in SliderStep steps) and a
-- camera-shake slider (ShakeSliderMin..ShakeSliderMax in ShakeSliderStep steps, starting at the local
-- player's attribute ClubShakeScale or, unset, ShakeSliderDefault) that sets ClubShakeScale (a number; 0 is
-- no shake; ClubShake reads it). Both sliders come from one helper and look alike. A move plays looped at
-- Action priority on the character's Animator and keeps playing while walking and jumping; every chip
-- toggles, so tapping the playing move (or DANCE in random mode) stops it, and so do sitting, leaving the
-- club or respawning. A dance whose Anim_<Name> id is 0 (not uploaded yet) is shown disabled with a hint.
-- A move plays as ReplicatedStorage.DalbitPlayer.DancePlay says: at the playing track's tempo times the speed slider (the
-- slider sets the player attribute Kit.Emotes.SpeedAttribute, which the emote wheel's dances read too), started on the
-- beat. The server is told the move playing (the Playing remote on ReplicatedStorage.DalbitPlayer.Emotes), for the
-- paired Jumpstyle. The panel is as tall as its content, up to the screen's height inside
-- ScreenMargin; beyond that it scrolls.
-- Look (ECLIPSE's own language, docs/detail-notes/6e-hud-design.md): near-black glass in the club's Black, thin
-- LedWhite hairlines like the halo's glow lines and the door's LED frame, every word through HudText
-- (studio/player/client/HudText.luau: the house UI kit's LabelFont, in capitals, in one of Kit.Display's text
-- roles: Primary lit, active or a value, Secondary at rest or a hint, Disabled while no move is uploaded), and
-- UvViolet as the one accent, for the active state only. The button is an eclipse: a dark disc with a bright rim
-- (the edge discs' RingWidth) that breathes with the club's Swell like the halo's glow (from the halo's own GlowMin
-- on the ClubRig script); with no Rig streamed in it stays full.
-- Place: the disc DANCE (EdgeName) at its place among the right-edge discs, from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot as every edge disc is placed (Kit.Display.EdgeButtons, the discs present
-- by Kit.Display.EdgePresence), re-placed when the screen or a disc's presence changes; its panel opens to its
-- left, centred on it as far as the screen's margins allow, and the hint stands under it. While the GUI shows, the
-- LocalPlayer's ShownAttribute is true (false otherwise), so the column counts it only then.
-- Spacing is the house spacing system's (Kit.Display, in steps of Unit): PanelPadding inside the panel,
-- SectionGap between its sections (an LED rule at the middle of some), RowGap between chips and rows;
-- layouts (UIListLayout, UIGridLayout, UIPadding) place everything, the chips are as wide as the longest move
-- name plus ChipPaddingX each side, and the panel's height follows its content.
-- The GUI is built in code (ResetOnSpawn false) and scales with the viewport height. Every number and
-- colour comes from the attributes of ReplicatedStorage.ClubLife (Kit.ClubLife.Client; ClubLife publishes
-- them), the club box and the animation ids included; the text roles, the rim's width and the edge discs' order
-- are ReplicatedStorage.DalbitDisplay's (Kit.Display). Mirror of studio/club/client/DanceHud.client.luau in the
-- project folder; Rojo maps it to ReplicatedStorage.DalbitClub.DanceHud (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local EdgeSlot = require(playerFolder:WaitForChild("EdgeSlot"))
local HudText = require(playerFolder:WaitForChild("HudText"))
local DancePlay = require(playerFolder:WaitForChild("DancePlay"))
local DanceTempo = require(script.Parent:WaitForChild("DanceTempo"))
local emotes = playerFolder:WaitForChild("Emotes") -- Kit.Emotes, published
local function cfg(name: string): any
	return life:GetAttribute(name)
end
local function kit(name: string): any
	return display:GetAttribute(name)
end

-- Display names for dances whose name reads better spaced or hyphenated; any other shows its own name.
local LABELS: { [string]: string } = {
	TwoStep = "Two-step",
	ArmSway = "Arm sway",
	FistPump = "Fist pump",
	HandsUpWave = "Hands-up wave",
	RunningMan = "Running man",
	TStep = "T-step",
	CuttingShapes = "Cutting shapes",
	BerlinSway = "Berlin sway",
}

-- The dances in picker order, by move set (Kit.Emotes.HudSets, each set's moves the attribute MovesPrefix .. set):
-- SETS holds each set's name and its MOVES; MOVES is all of them: Anim_<key> attribute, display name.
local SETS = {}
local MOVES = {}
for _, set in string.split(emotes:GetAttribute("HudSets"), ",") do
	local moves = {}
	for _, name in string.split(cfg(emotes:GetAttribute("MovesPrefix") .. set) or "", ",") do
		local move = { name, LABELS[name] or name }
		table.insert(moves, move)
		table.insert(MOVES, move)
	end
	table.insert(SETS, { name = set, moves = moves })
end

local clubMin: Vector3, clubMax: Vector3 = cfg("ClubMin"), cfg("ClubMax")
local vestMin: Vector3, vestMax: Vector3 = cfg("VestibuleMin"), cfg("VestibuleMax")
local panelColor: Color3, ledColor: Color3, accent: Color3 = cfg("PanelColor"), cfg("LedColor"), cfg("AccentColor")
local stroke: number = cfg("StrokeThickness")
local margin: number, buttonSize: number, buttonGap: number = cfg("ScreenMargin"), cfg("ButtonSize"), cfg("ButtonGap")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local labelH: number = cfg("LabelHeight")
local knobSize: number, hitH: number = cfg("KnobSize"), cfg("SliderHitHeight")
local SPEED_ATTRIBUTE: string = emotes:GetAttribute("SpeedAttribute")
player:SetAttribute(SPEED_ATTRIBUTE, cfg("SliderDefault"))
local playingRemote = emotes:WaitForChild(emotes:GetAttribute("RemotePlaying")) :: RemoteEvent
local sticksRemote = emotes:WaitForChild(emotes:GetAttribute("RemoteSticks")) :: RemoteEvent
local STICKS: string = emotes:GetAttribute("SticksAttribute")
local dimAlpha: number = cfg("DisabledTransparency")
local hairAlpha: number = cfg("HairlineTransparency")
local activeFill: number = cfg("ActiveFillTransparency")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills, ECLIPSE's halo and corona forms

local function animId(key: string): number
	return tonumber(life:GetAttribute("Anim_" .. key)) or 0
end

local function inBox(p: Vector3, lo: Vector3, hi: Vector3): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end
local function inside(p: Vector3): boolean
	return inBox(p, clubMin, clubMax) and not inBox(p, vestMin, vestMax)
end

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DanceHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- An LED hairline round inst (resting at HairlineTransparency).
local function hairline(inst: GuiObject): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = ledColor
	s.Thickness = stroke
	s.Transparency = hairAlpha
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- A label at the spacing system's LabelTextSize in `role`, on one line at a fixed size (HudText), so labels
-- share a baseline and nothing wraps or shrinks.
local function label(parent: Instance, text: string, size: UDim2, role: string): TextLabel
	local l = HudText.new("TextLabel", nil, { text = text, size = "Label", role = role })
	l.Size = size
	l.Parent = parent
	return l
end

-- A pill: clear glass with an LED hairline, its text at ChipTextSize (at rest, Secondary until refresh sets
-- its state), ChipPaddingX clear of each end.
local function pill(parent: Instance, text: string, size: UDim2): (TextButton, UIStroke)
	local b = HudText.new("TextButton", nil, { text = text, size = "Chip", role = "Secondary" })
	b.Size = size
	b.BackgroundColor3 = accent
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b)
end

local function tween(inst: Instance, goal: { [string]: any })
	TweenService:Create(inst, fade, goal):Play()
end

-- The eclipse button: at its EdgeSlot place on the right edge (set by rescale), clear of the thumbstick
-- (bottom left) and the jump button (bottom right). A dark disc, "DANCE" centred by a list, a bright rim (the
-- corona) as wide as the other edge discs' rings.
local toggle = HudText.new("TextButton")
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.BackgroundColor3 = panelColor
toggle.BackgroundTransparency = cfg("PanelTransparency")
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle)
rim.Thickness = kit("RingWidth")
rim.Transparency = 0
local toggleList = Instance.new("UIListLayout")
toggleList.HorizontalAlignment = Enum.HorizontalAlignment.Center
toggleList.VerticalAlignment = Enum.VerticalAlignment.Center
toggleList.SortOrder = Enum.SortOrder.LayoutOrder
toggleList.Parent = toggle
local toggleEn = label(toggle, "Dance", UDim2.new(), "Primary")
toggleEn.AutomaticSize = Enum.AutomaticSize.XY

local hint = label(gui, "Dances are not uploaded yet", UDim2.fromOffset(0, labelH), "Secondary")
hint.AutomaticSize = Enum.AutomaticSize.X
hint.AnchorPoint = Vector2.new(1, 0)
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.Visible = false

-- The chips' width: the longest move name as shown at ChipTextSize plus ChipPaddingX each side, rounded up
-- to the Unit; the panel's content is MoveColumns of them with RowGap between.
local columns: number = cfg("MoveColumns")
local unit: number = cfg("Unit")
local chipW = 0
for _, m in MOVES do
	chipW = math.max(chipW, HudText.width(m[2], "Chip"))
end
chipW = math.ceil((chipW + chipPadX * 2) / unit) * unit
local contentW = chipW * columns + rowGap * (columns - 1)

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness
-- so the sheet's border stroke is not clipped; its height follows the sheet's content. Left of the disc
-- (set by rescale).
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(contentW + (panelPad + stroke) * 2, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
local inset = Instance.new("UIPadding")
inset.PaddingLeft, inset.PaddingRight = UDim.new(0, stroke), UDim.new(0, stroke)
inset.PaddingTop, inset.PaddingBottom = UDim.new(0, stroke), UDim.new(0, stroke)
inset.Parent = panel

local glass = Instance.new("Frame")
glass.Size = UDim2.fromScale(1, 0) -- its height is set by rescale: the content's, or the screen's room
glass.BackgroundColor3 = panelColor
glass.BackgroundTransparency = cfg("PanelTransparency")
glass.BorderSizePixel = 0
corner(glass, UDim.new(0, cfg("CornerRadius")))
hairline(glass)
glass.Parent = panel
-- the sheet holds the content and scrolls when the glass is shorter than it
local sheet = Instance.new("ScrollingFrame")
sheet.Size = UDim2.fromScale(1, 1)
sheet.BackgroundTransparency = 1
sheet.BorderSizePixel = 0
sheet.CanvasSize = UDim2.new()
sheet.AutomaticCanvasSize = Enum.AutomaticSize.Y
sheet.ScrollingDirection = Enum.ScrollingDirection.Y
sheet.ScrollBarThickness = stroke
sheet.ScrollBarImageColor3 = ledColor
sheet.ScrollBarImageTransparency = hairAlpha
sheet.Parent = glass
local sheetPad = Instance.new("UIPadding")
sheetPad.PaddingLeft, sheetPad.PaddingRight = UDim.new(0, panelPad), UDim.new(0, panelPad)
sheetPad.PaddingTop, sheetPad.PaddingBottom = UDim.new(0, panelPad), UDim.new(0, panelPad)
sheetPad.Parent = sheet
local sheetList = Instance.new("UIListLayout")
sheetList.SortOrder = Enum.SortOrder.LayoutOrder
sheetList.Parent = sheet

-- The disc's place among the right-edge discs (EdgeSlot), in the GUI's own units (the scale 1 under the
-- UIScale), among the discs present by Kit.Display.EdgePresence.
local EDGE: string, DISC: string, PRESENCE: string = kit("EdgeButtons"), cfg("EdgeName"), kit("EdgePresence")
local SPACING = { ScreenMargin = margin, ButtonSize = buttonSize, ButtonGap = buttonGap, RowGap = rowGap }

-- The UIScale by the viewport's height; the disc where EdgeSlot puts it on this screen, the panel left of
-- it and centred on it but kept ScreenMargin inside the screen's top and bottom (centred on the screen when
-- taller than that), the hint under the disc.
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenH = gui.AbsoluteSize.Y / uiScale.Scale
	local slot = EdgeSlot.place(EDGE, DISC, EdgeSlot.shown(player, PRESENCE), screenH, 1, SPACING) :: EdgeSlot.Slot
	toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	hint.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise + slot.size / 2 + rowGap)
	-- the glass: as tall as its content and padding, but inside the screen's margins and the panel's own inset
	local room = screenH - 2 * (margin + stroke)
	glass.Size = UDim2.new(1, 0, 0, math.min(sheetList.AbsoluteContentSize.Y / uiScale.Scale + 2 * panelPad, room))
	local half = panel.AbsoluteSize.Y / uiScale.Scale / 2
	local reach = math.max(0, screenH / 2 - margin - half) -- how far the panel's centre may stand off the middle
	panel.Position = UDim2.new(1, -(slot.inset + slot.size + buttonGap), 0.5, -math.clamp(slot.rise, -reach, reach))
end

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section of the sheet: its rows stacked RowGap apart, its height following them.
local function section(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = sheet
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, rowGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	return f
end

-- The SectionGap between two sections, with an LED hairline across its middle when ruled.
local function gapBetween(ruled: boolean)
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = sheet
	if ruled then
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0, 0.5)
		r.Position = UDim2.fromScale(0, 0.5)
		r.Size = UDim2.new(1, 0, 0, stroke)
		r.BackgroundColor3 = ledColor
		r.BackgroundTransparency = hairAlpha
		r.BorderSizePixel = 0
		r.Parent = g
	end
end

-- A row of two labels at one size (so they share a baseline), each in its role: the left one a heading,
-- the right one beside it.
local function row(parent: Instance, left: string, leftRole: string, right: string, rightRole: string):
	(Frame, TextLabel, TextLabel)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = label(f, left, UDim2.fromScale(0.5, 1), leftRole)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local r = label(f, right, UDim2.fromScale(0.5, 1), rightRole)
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	return f, l, r
end

-- the title row: the club's name lit, what the panel is for quieter
row(section(), "Eclipse", "Primary", "Dance", "Secondary")
gapBetween(true)

-- one section per move set: its heading, then its moves in a grid of MoveColumns
local moveButtons = {}
for _, set in SETS do
	local box = section()
	row(box, set.name, "Secondary", "", "Secondary")
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = nextOrder()
	grid.Parent = box
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellPadding = UDim2.fromOffset(rowGap, rowGap)
	gridLayout.CellSize = UDim2.fromOffset(chipW, chipH)
	gridLayout.FillDirectionMaxCells = columns
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	for i, m in set.moves do
		local b, s = pill(grid, m[2], UDim2.new())
		b.LayoutOrder = i
		moveButtons[m[1]] = { button = b, stroke = s }
	end
	gapBetween(false)
end

local actions = section()
local randomButton, randomStroke = pill(actions, "Dance", UDim2.new(1, 0, 0, chipH))
randomButton.LayoutOrder = nextOrder()
local sticksButton, sticksStroke = pill(actions, "Glowsticks", UDim2.new(1, 0, 0, chipH))
sticksButton.LayoutOrder = nextOrder()
gapBetween(true)

-- A slider section: a quieter heading (Secondary) with its value lit (Primary, as "1.0×") on the right, RowGap
-- above a SliderHitHeight touch area with a dim LED rail, a brighter LED fill and a small eclipse knob. The rail
-- is inset by the knob's radius and rim at both ends, so the knob stays inside the panel at min and max, and at
-- the top, so the knob sits RowGap under the heading and the touch area reaches below the rail. Dragging snaps
-- to step within min..max and calls onChange with the new value; the knob is set directly so it follows the
-- pointer. The value shows as read(value) when read is given. Returns the function that shows a value.
local function slider(
	name: string,
	min: number,
	max: number,
	step: number,
	value: number,
	onChange: (number) -> (),
	read: ((number) -> number)?
): (number) -> ()
	local box = section()
	local _, _, valueLabel = row(box, name, "Secondary", "", "Primary")

	local track = HudText.new("TextButton")
	track.Size = UDim2.new(1, 0, 0, hitH)
	track.BackgroundTransparency = 1
	track.LayoutOrder = nextOrder()
	track.Parent = box
	local railInset = knobSize // 2 + stroke
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromOffset(railInset, railInset)
	rail.Size = UDim2.new(1, -railInset * 2, 0, stroke)
	rail.BackgroundColor3 = ledColor
	rail.BackgroundTransparency = dimAlpha
	rail.BorderSizePixel = 0
	rail.Parent = track
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = ledColor
	fill.BorderSizePixel = 0
	fill.Parent = rail
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(knobSize, knobSize)
	knob.BackgroundColor3 = panelColor
	knob.BorderSizePixel = 0
	corner(knob, ROUND)
	local knobRim = hairline(knob)
	knobRim.Transparency = 0
	knob.Parent = rail

	local function show(v: number)
		local fraction = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		HudText.text(valueLabel, string.format("%.1f×", if read then read(v) else v))
	end

	local dragging = false
	local function dragTo(x: number)
		local fraction = math.clamp((x - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		local v = math.clamp(math.round(fraction * (max - min) / step) * step + min, min, max)
		show(v)
		onChange(v)
	end
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	track.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = true
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPointer(input) then
			dragging = false
		end
	end)

	show(value)
	return show
end

-- State ----------------------------------------------------------------------------------------

local humanoid: Humanoid? = nil
local animator: Animator? = nil
local track_: AnimationTrack? = nil
local following: DancePlay.Handle? = nil -- the tempo's hold on track_
local showSpeed: ((number) -> ())? = nil -- the speed slider's value shown again (what it reads follows the move)
local reported = false -- whether the server has been told of the move playing
local playing: string? = nil
local randomOn = false
local randomRound = 0 -- bumped on each random pick, so only the latest pick's timer acts
local rng = Random.new()

-- Active (violet, its text Primary), resting (LED hairline, its text Secondary) or not uploaded (its ring
-- dimmed to the Disabled role's transparency, its text Disabled) look for a pill.
local function pillState(b: TextButton, s: UIStroke, active: boolean, ready: boolean)
	tween(s, { Color = active and accent or ledColor, Transparency = active and 0 or ready and hairAlpha or dimAlpha })
	tween(b, { BackgroundTransparency = active and activeFill or 1 })
	HudText.role(b, if not ready then "Disabled" elseif active then "Primary" else "Secondary", fade)
end

local edge: EdgeSlot.Panel -- the one edge panel open at a time (EdgeSlot.panel), set once showPanel is

local function refresh()
	local available = 0
	for _, m in MOVES do
		local entry = moveButtons[m[1]]
		local ready = animId(m[1]) ~= 0
		if ready then
			available += 1
		end
		entry.button.Active = ready
		pillState(entry.button, entry.stroke, playing == m[1] and not randomOn, ready)
	end
	local none = available == 0
	randomButton.Active = not none
	pillState(randomButton, randomStroke, randomOn, not none)
	pillState(sticksButton, sticksStroke, player:GetAttribute(STICKS) == true, true)
	hint.Visible = none and gui.Enabled
	toggle.Active = not none
	HudText.role(toggleEn, if none then "Disabled" else "Primary", fade)
	if none and edge then
		edge.close()
	end
	rim.Color = (panel.Visible or playing ~= nil) and accent or ledColor
	if showSpeed then
		showSpeed(player:GetAttribute(SPEED_ATTRIBUTE))
	end
end

local function showPanel(show: boolean)
	if show then
		panel.GroupTransparency = 1
		panel.Visible = true
		rescale()
		tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end

-- Stops the playing move only (random mode carries on to its next pick).
local function stopTrack()
	if following then
		following.stop()
		following = nil
	end
	if track_ then
		track_:Stop()
		track_:Destroy()
		track_ = nil
	end
	playing = nil
	if reported then
		reported = false
		playingRemote:FireServer(nil, false)
	end
end

-- Stops dancing altogether, random mode included.
local function stopDance()
	randomOn = false
	stopTrack()
	refresh()
end

local eventOn, eventChanged = DancePlay.eventOf(life)
local dance = DancePlay.new({
	tempo = DanceTempo,
	life = life,
	player = player,
	music = DancePlay.musicOf(),
	inClub = function()
		return gui.Enabled
	end,
	clubChanged = gui:GetPropertyChangedSignal("Enabled"),
	eventOn = eventOn,
	eventChanged = eventChanged,
	now = function()
		return workspace:GetServerTimeNow()
	end,
	speedAttribute = SPEED_ATTRIBUTE,
	speedDefault = cfg("SliderDefault"),
	tempoPrefix = emotes:GetAttribute("TempoPrefix"),
	cuePrefix = emotes:GetAttribute("CueMapPrefix"),
})

local function play(key: string)
	if playing == key then
		stopDance()
		return
	end
	local id = animId(key)
	if id == 0 or not animator or not animator.Parent then
		return
	end
	stopTrack()
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. id
	local t = animator:LoadAnimation(anim)
	anim:Destroy()
	t.Looped = true
	t.Priority = Enum.AnimationPriority.Action
	t:Play()
	track_ = t
	following = dance.follow(t, key)
	playing = key
	reported = true
	playingRemote:FireServer(key, false)
	refresh()
end

-- Random mode: play a random uploaded move other than the current one (or keep the current one when it is
-- the only one), then pick again after RandomMin..RandomMax seconds.
local function randomPick()
	local choices = {}
	for _, m in MOVES do
		if animId(m[1]) ~= 0 and m[1] ~= playing then
			table.insert(choices, m[1])
		end
	end
	if #choices > 0 then
		play(choices[rng:NextInteger(1, #choices)])
	end
	randomRound += 1
	local round = randomRound
	task.delay(rng:NextNumber(cfg("RandomMin"), cfg("RandomMax")), function()
		if randomOn and round == randomRound then
			randomPick()
		end
	end)
end

-- The speed slider (it sets the player's SPEED_ATTRIBUTE, which a playing move follows), then the camera-shake slider
-- (it sets the local player's ClubShakeScale, which ClubShake reads).
-- It reads the beat cycle it picks for the playing move while the club is hyped (DancePlay's reading), re-shown as
-- the move changes and every CheckInterval.
showSpeed = slider("Speed", cfg("SliderMin"), cfg("SliderMax"), cfg("SliderStep"), player:GetAttribute(SPEED_ATTRIBUTE),
	function(v)
		player:SetAttribute(SPEED_ATTRIBUTE, v)
	end, function(v)
		return dance.reading(playing, v)
	end)
gapBetween(false)
slider("Shake", cfg("ShakeSliderMin"), cfg("ShakeSliderMax"), cfg("ShakeSliderStep"),
	player:GetAttribute("ClubShakeScale") or cfg("ShakeSliderDefault"), function(v)
		player:SetAttribute("ClubShakeScale", v)
	end)

-- Input ----------------------------------------------------------------------------------------

for _, m in MOVES do
	moveButtons[m[1]].button.Activated:Connect(function()
		if randomOn then
			-- picking a move ends random mode; picking the move already playing keeps it on
			randomOn = false
			if playing == m[1] then
				refresh()
				return
			end
		end
		play(m[1])
	end)
end
-- the glowsticks toggle: the server's attribute lights it once it has them on or off
sticksButton.Activated:Connect(function()
	sticksRemote:FireServer(player:GetAttribute(STICKS) ~= true)
end)
player:GetAttributeChangedSignal(STICKS):Connect(refresh)
randomButton.Activated:Connect(function()
	if randomOn then
		stopDance()
	elseif randomButton.Active then
		randomOn = true
		randomPick()
		refresh()
	end
end)
-- the disc toggles its panel, another disc's panel closes it, and leaving the club (ShownAttribute false) does too
edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), PRESENCE, DISC, showPanel)
toggle.Activated:Connect(function()
	if toggle.Active then
		edge.toggle()
	end
end)

-- Character ------------------------------------------------------------------------------------

local charConnections = {}
local function bind(character: Model)
	for _, c in charConnections do
		c:Disconnect()
	end
	table.clear(charConnections)
	stopDance()
	humanoid = character:WaitForChild("Humanoid") :: Humanoid
	animator = (humanoid :: Humanoid):WaitForChild("Animator") :: Animator
	table.insert(charConnections, (humanoid :: Humanoid).Seated:Connect(function(active)
		if active then
			stopDance()
		end
	end))
	table.insert(charConnections, (humanoid :: Humanoid).Died:Connect(stopDance))
end

player.CharacterAdded:Connect(bind)
if player.Character then
	task.spawn(bind, player.Character)
end

-- The rim's breath -----------------------------------------------------------------------------

-- The club signal's owner: the ClubRig script in the Model named Rig (it streams in and out whole). The
-- rim glows like the halo's glow lines: the halo's GlowMin of full at no swell, full at full swell.
local clubRig: Instance? = nil
local function take(d: Instance)
	local m = d.Parent
	if d.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		clubRig = d
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

local breath: RBXScriptConnection? = nil
local function breathe(on: boolean)
	if breath then
		breath:Disconnect()
		breath = nil
	end
	if on then
		breath = RunService.Heartbeat:Connect(function()
			local s = clubRig
			if s and not s:IsDescendantOf(workspace) then
				clubRig, s = nil, nil
			end
			local rig = s and s.Parent
			local glowMin = s and s:GetAttribute("GlowMin")
			local swell = rig and rig:GetAttribute("Swell")
			rim.Transparency = (glowMin and swell) and (1 - glowMin) * (1 - swell) or 0
		end)
	end
end

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
EdgeSlot.watch(player, PRESENCE, rescale)
sheetList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale)
-- ShownAttribute follows the GUI's Enabled, and the disc is placed afresh as it shows
local function shown()
	player:SetAttribute(cfg("ShownAttribute"), gui.Enabled)
	rescale()
end
gui:GetPropertyChangedSignal("Enabled"):Connect(shown)
shown()
refresh()

task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local here = root ~= nil and inside((root :: BasePart).Position)
		local photo = cfg("PhotoAttribute")
		if here ~= gui.Enabled and not (photo and player:GetAttribute(photo)) then
			gui.Enabled = here
			breathe(here)
			if not here then
				edge.close()
				stopDance()
			end
			refresh()
		elseif here and showSpeed then
			showSpeed(player:GetAttribute(SPEED_ATTRIBUTE))
		end
		task.wait(cfg("CheckInterval"))
	end
end)
