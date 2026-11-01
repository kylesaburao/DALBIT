-- Player dancing (phase 6e, README section 17; brief 18 item 34: every dance lives here, the DANCE disc shows
-- everywhere). A dance button on the right edge opens a panel with every dance on its tabs (Kit.Emotes.DanceTabs:
-- CLUB, HARD and MORE; each tab's dances are the entries of Kit.Emotes.List in its group, as published on
-- ReplicatedStorage.DalbitPlayer.Emotes: List and DanceTabs as JSON, each anim's id resolved, a dance not uploaded yet
-- left out), the shop's dances among them on their style's tab after the tab's own (Catalogue.Style: CLUB or HARD;
-- decision 25, brief 25 answer 4), each listed whether the player owns it or not: one the player may not use
-- (ReplicatedStorage.DalbitPlayer.ProfileState.playable: not owned and not STAFF, or no profile yet) shows dimmed (the
-- unavailable look below) with its price after its name on one row (TUTTING MOON 300), random mode passes it over, and
-- a tap on it opens the MOON panel's SHOP at that item (ProfileState.openShop; the MOON panel's opening closes this
-- one); the chips redraw on each State (ProfileState.changed), and a dance the player can no longer use stops. Under
-- the tabs, whatever the tab: a RANDOM chip for random mode (a random uploaded anim dance, then a different one every
-- RandomMin..RandomMax seconds, like the club's dancers; picking a dance, tapping RANDOM again or anything that stops a
-- dance ends it), a GLOWSTICKS toggle (gear, not a dance: a stick in each hand over whatever
-- dance plays, or none; it asks the server through Kit.Emotes.RemoteSticks and is lit while the server's Player
-- attribute Kit.Emotes.SticksAttribute is true; the sticks stay till toggled off, death or leaving) and a speed slider
-- (SliderMin..SliderMax: smooth, or in ECLIPSE notched, below). Below them the tab's dances scroll, and in ECLIPSE a camera-shake slider
-- (ShakeSliderMin..ShakeSliderMax in ShakeSliderStep steps, starting at the local player's attribute ClubShakeScale or,
-- unset, ShakeSliderDefault) that sets ClubShakeScale (a number; 0 is no shake; ClubShake reads it). Both sliders come
-- from one helper and look alike. A dance plays looped at Action priority on the character's Animator and keeps playing
-- while walking and jumping; every chip toggles, so tapping the playing dance (or RANDOM in random mode) stops it, and
-- so do sitting, dying or respawning. An anim dance plays its uploaded id; a default dance (an entry's emote, Roblox's
-- dance, dance2 and dance3) one of the Animation children of the StringValue of that name in the character's Animate
-- script. While a dance plays in ECLIPSE with a glass in the hand (the character's HeldKind is Kit.Bars.HeldKind: the
-- champagne tower's coupe, builder2's glasses), the GlassHold arm override plays over it (GlassHold, Kit.Bars.GlassHold,
-- read from ReplicatedStorage.DalbitShared.Kit), on as either starts and off as either ends.
-- A dance plays as ReplicatedStorage.DalbitPlayer.DancePlay says: in ECLIPSE a move with a beat at the step the
-- slider picks (0.5x, 1x, 1.5x and, for a double-time move, 2x of its own beats at the playing track's tempo; untouched,
-- the default notch: while hyped a double-time move's HardCycle, else 1x), started on the beat, the slider notched at
-- the steps and its label showing the step; elsewhere at its base tempo times the slider's smooth value (the slider
-- sets the player attribute Kit.Emotes.SpeedAttribute, unset until touched). In ECLIPSE is the LocalPlayer attribute InClubAttribute (Kit.ClubLife.Client), which
-- this script keeps: true while the local character's HumanoidRootPart is in the club (inside ClubMin..ClubMax and not
-- inside the vestibule VestibuleMin..VestibuleMax, checked every CheckInterval seconds).
-- The server is told the anim dance playing (the Playing remote on ReplicatedStorage.DalbitPlayer.Emotes), for the
-- paired Jumpstyle (Emotes.server): the pair entry (on HARD) dances the first half and offers the pair; when a player
-- joins, the server sets the second in front, and both start on the server's clock (Start), the joiner on the partner
-- half; when the other leaves, the server says Solo and the player swaps to the first half; Stop is the server ending
-- the dance. The pair's JOIN prompt on the player's own character is drawn by the others only (its Style is Custom here,
-- which draws nothing).
-- Look (ECLIPSE's own language, docs/detail-notes/6e-hud-design.md): near-black glass in the club's Black, thin
-- LedWhite hairlines like the halo's glow lines and the door's LED frame, every word through HudText
-- (studio/player/client/HudText.luau: the house UI kit's LabelFont, in capitals, in one of Kit.Display's text
-- roles: Primary lit, active or a value, Secondary at rest, Disabled while no dance can play), and UvViolet as the one
-- accent, for the active state only (the open tab, the playing dance). The button is an eclipse: a dark disc whose
-- ring rests as every edge disc's does (HudText's Rest ring role, its word Secondary) and lights, the accent at full
-- with its word Primary, only while active: its panel open, a dance playing or glowsticks on (brief 27 item 4). While
-- active in ECLIPSE the lit rim breathes with the club's Swell like the halo's glow (from the halo's own GlowMin on the
-- ClubRig script); elsewhere, or with no Rig streamed in, it stays full.
-- Place: the disc DANCE (EdgeName) at its place among the right-edge discs, from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot as every edge disc is placed (Kit.Display.EdgeButtons, the discs present
-- by Kit.Display.EdgePresence; DANCE is always present), re-placed when the screen or a disc's presence changes; its
-- panel opens to its left, centred on it as far as the screen's margins allow. One edge panel is open at a time
-- (EdgeSlot.panel), and it has no close button: its disc toggles it.
-- Spacing is the house spacing system's (Kit.Display, in steps of Unit): PanelPadding inside the panel, SectionGap
-- between its sections (an LED rule at the middle of some), RowGap between chips and rows; layouts (UIListLayout,
-- UIGridLayout, UIPadding) place everything, the chips are as wide as the longest name (a shop dance's name, RowGap and
-- its price) plus ChipPaddingX each side, in MoveColumns. The panel is as tall as its content, up to the screen's
-- height inside ScreenMargin; beyond that the tab's dances scroll under the tabs, the toggles and the speed slider,
-- which stay.
-- The GUI is built in code (ResetOnSpawn false) and scales with the viewport height. Every number and
-- colour comes from the attributes of ReplicatedStorage.ClubLife (Kit.ClubLife.Client; ClubLife publishes
-- them), the club box included; the dances and the pair's names are ReplicatedStorage.DalbitPlayer.Emotes'
-- (Kit.Emotes); the text roles, the rim's width and the edge discs' order are ReplicatedStorage.DalbitDisplay's
-- (Kit.Display). Mirror of studio/club/client/DanceHud.client.luau in the project folder; Rojo maps it to
-- ReplicatedStorage.DalbitClub.DanceHud (a Script, RunContext Client).
local HttpService = game:GetService("HttpService")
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
local EmotePages = require(playerFolder:WaitForChild("EmotePages"))
local ProfileState = require(playerFolder:WaitForChild("ProfileState"))
local MoonRules = require(playerFolder:WaitForChild("MoonRules"))
local DanceTempo = require(script.Parent:WaitForChild("DanceTempo"))
local GlassHold = require(script.Parent:WaitForChild("GlassHold"))
local emotes = playerFolder:WaitForChild("Emotes") -- Kit.Emotes, published
local function cfg(name: string): any
	return life:GetAttribute(name)
end
local function kit(name: string): any
	return display:GetAttribute(name)
end

-- The tabs in order, each with its dances (EmotePages: the List's slices in its group, in the List's order): TABS
-- holds each tab's group (key and name) and slices; SLICES is all of them; PAIR the pair entry, if it is uploaded.
local TABS = EmotePages.split(HttpService:JSONDecode(emotes:GetAttribute("List")),
	HttpService:JSONDecode(emotes:GetAttribute("DanceTabs")))
local SLICES = {}
for _, tab in TABS do
	table.move(tab.slices, 1, #tab.slices, #SLICES + 1, SLICES)
end
local PAIR = EmotePages.pair(TABS)

local clubMin: Vector3, clubMax: Vector3 = cfg("ClubMin"), cfg("ClubMax")
local vestMin: Vector3, vestMax: Vector3 = cfg("VestibuleMin"), cfg("VestibuleMax")
local panelColor: Color3, ledColor: Color3, accent: Color3 = cfg("PanelColor"), cfg("LedColor"), cfg("AccentColor")
local stroke: number = cfg("StrokeThickness")
local margin: number, buttonSize: number, buttonGap: number = cfg("ScreenMargin"), cfg("ButtonSize"), cfg("ButtonGap")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local labelH: number = cfg("LabelHeight")
local knobSize: number, hitH: number = cfg("KnobSize"), cfg("SliderHitHeight")
local IN_CLUB: string = cfg("InClubAttribute")
player:SetAttribute(IN_CLUB, false)
local SPEED_ATTRIBUTE: string = emotes:GetAttribute("SpeedAttribute")
player:SetAttribute(SPEED_ATTRIBUTE, nil) -- untouched: the slider's default notch (DancePlay)
local playingRemote = emotes:WaitForChild(emotes:GetAttribute("RemotePlaying")) :: RemoteEvent
local sticksRemote = emotes:WaitForChild(emotes:GetAttribute("RemoteSticks")) :: RemoteEvent
local STICKS: string = emotes:GetAttribute("SticksAttribute")
local PAIR_PROMPT: string = emotes:GetAttribute("PairPromptName")
local dimAlpha: number = cfg("DisabledTransparency")
local hairAlpha: number = cfg("HairlineTransparency")
local activeFill: number = cfg("ActiveFillTransparency")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills, ECLIPSE's halo and corona forms
local RANDOM_LABEL, STICKS_LABEL = "Random", "Glowsticks"

local function inBox(p: Vector3, lo: Vector3, hi: Vector3): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end
local function inside(p: Vector3): boolean
	return inBox(p, clubMin, clubMax) and not inBox(p, vestMin, vestMax)
end
local function inClub(): boolean
	return player:GetAttribute(IN_CLUB) == true
end

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DanceHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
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

local function padding(inst: Instance, top: number, side: number, bottom: number)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, top), UDim.new(0, bottom)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, side), UDim.new(0, side)
	pad.Parent = inst
end

local function stack(inst: Instance): UIListLayout
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = inst
	return list
end

-- The eclipse button: at its EdgeSlot place on the right edge (set by rescale), clear of the thumbstick
-- (bottom left) and the jump button (bottom right). A dark disc, "DANCE" centred by a list, a ring (the corona) in
-- the edge discs' Rest role until the disc is active (refresh, toggleLook).
local toggle = HudText.new("TextButton")
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.BackgroundColor3 = panelColor
toggle.BackgroundTransparency = cfg("PanelTransparency")
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = HudText.ring(toggle, "Rest")
local toggleList = Instance.new("UIListLayout")
toggleList.HorizontalAlignment = Enum.HorizontalAlignment.Center
toggleList.VerticalAlignment = Enum.VerticalAlignment.Center
toggleList.SortOrder = Enum.SortOrder.LayoutOrder
toggleList.Parent = toggle
local toggleEn = label(toggle, "Dance", UDim2.new(), "Secondary")
toggleEn.AutomaticSize = Enum.AutomaticSize.XY

-- The chips' width: the longest dance name (or RANDOM, GLOWSTICKS) as shown at ChipTextSize, or a shop dance's name,
-- RowGap and its price at LabelTextSize on one row (MoonRules.pricedWidth), plus ChipPaddingX each side, rounded up
-- to the Unit, over every tab, so the panel keeps its width from tab to tab; the panel's content is MoveColumns of
-- them with RowGap between.
local columns: number = cfg("MoveColumns")
local unit: number = cfg("Unit")
local CHIP = { ChipPaddingX = chipPadX, Unit = unit, RowGap = rowGap } -- MoonRules' chip sizing, in this HUD's values
local textW = math.max(HudText.width(RANDOM_LABEL, "Chip"), HudText.width(STICKS_LABEL, "Chip"))
local pricedW = 0
for _, slice in SLICES do
	local nameW = HudText.width(slice.name, "Chip")
	textW = math.max(textW, nameW)
	if slice.price then
		pricedW = math.max(pricedW,
			MoonRules.pricedWidth(nameW, HudText.width(ProfileState.price(slice.price), "Label"), CHIP))
	end
end
local chipW = math.max(MoonRules.chipWidth(textW, CHIP), pricedW)
-- and wide enough that the tab row's pills (each its longest name plus ChipPaddingX each side) fit across the content
local tabW = 0
for _, tab in TABS do
	tabW = math.max(tabW, HudText.width(tab.group.name, "Chip") + chipPadX * 2)
end
local tabRow = tabW * #TABS + rowGap * (#TABS - 1)
chipW = math.max(chipW, math.ceil((tabRow - rowGap * (columns - 1)) / columns / unit) * unit)
local contentW = chipW * columns + rowGap * (columns - 1)

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness
-- so the sheet's border stroke is not clipped; its height follows the glass. Left of the disc (set by rescale).
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(contentW + (panelPad + stroke) * 2, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
padding(panel, stroke, stroke, stroke)

local glass = Instance.new("Frame")
glass.Size = UDim2.fromScale(1, 0) -- its height is set by rescale: the head's and the body's
glass.BackgroundColor3 = panelColor
glass.BackgroundTransparency = cfg("PanelTransparency")
glass.BorderSizePixel = 0
corner(glass, UDim.new(0, cfg("CornerRadius")))
hairline(glass)
glass.Parent = panel
stack(glass)
-- the head stays: the tabs, the toggles and the speed slider
local head = Instance.new("Frame")
head.BackgroundTransparency = 1
head.Size = UDim2.fromScale(1, 0)
head.AutomaticSize = Enum.AutomaticSize.Y
head.LayoutOrder = 1
head.Parent = glass
padding(head, panelPad, panelPad, 0)
stack(head)
-- the body holds the tab's dances (and, in ECLIPSE, the shake slider) and scrolls when the glass has no room for it
local body = Instance.new("ScrollingFrame")
body.Size = UDim2.fromScale(1, 0) -- its height is set by rescale
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.CanvasSize = UDim2.new()
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.ScrollingDirection = Enum.ScrollingDirection.Y
body.ScrollBarThickness = stroke
body.ScrollBarImageColor3 = ledColor
body.ScrollBarImageTransparency = hairAlpha
body.LayoutOrder = 2
body.Parent = glass
padding(body, 0, panelPad, panelPad)
local bodyList = stack(body)

-- The disc's place among the right-edge discs (EdgeSlot), in the GUI's own units (the scale 1 under the
-- UIScale), among the discs present by Kit.Display.EdgePresence.
local EDGE: string, DISC: string, PRESENCE: string = kit("EdgeButtons"), cfg("EdgeName"), kit("EdgePresence")
local SPACING = { ScreenMargin = margin, ButtonSize = buttonSize, ButtonGap = buttonGap, RowGap = rowGap }

-- The UIScale by the viewport's height; the disc where EdgeSlot puts it on this screen, the panel left of
-- it and centred on it but kept ScreenMargin inside the screen's top and bottom (centred on the screen when
-- taller than that).
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenH = gui.AbsoluteSize.Y / uiScale.Scale
	local slot = EdgeSlot.place(EDGE, DISC, EdgeSlot.shown(player, PRESENCE), screenH, 1, SPACING) :: EdgeSlot.Slot
	toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	-- the glass: the head, then as much of the body (its content and bottom padding) as the screen's margins and the
	-- panel's own inset leave room for
	local room = screenH - 2 * (margin + stroke)
	local headH = head.AbsoluteSize.Y / uiScale.Scale
	local bodyH = math.max(0, math.min(bodyList.AbsoluteContentSize.Y / uiScale.Scale + panelPad, room - headH))
	body.Size = UDim2.new(1, 0, 0, bodyH)
	glass.Size = UDim2.new(1, 0, 0, headH + bodyH)
	local half = panel.AbsoluteSize.Y / uiScale.Scale / 2
	local reach = math.max(0, screenH / 2 - margin - half) -- how far the panel's centre may stand off the middle
	panel.Position = UDim2.new(1, -(slot.inset + slot.size + buttonGap), 0.5, -math.clamp(slot.rise, -reach, reach))
end

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section of `parent`: its rows stacked RowGap apart, its height following them.
local function section(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	stack(f).Padding = UDim.new(0, rowGap)
	return f
end

-- The SectionGap between two sections of `parent`, with an LED hairline across its middle when ruled.
local function gapBetween(parent: Instance, ruled: boolean)
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = parent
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

-- A grid of chips in `parent`, MoveColumns of chipW, RowGap apart.
local function grid(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellPadding = UDim2.fromOffset(rowGap, rowGap)
	gridLayout.CellSize = UDim2.fromOffset(chipW, chipH)
	gridLayout.FillDirectionMaxCells = columns
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = f
	return f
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

-- the tabs: one pill each, side by side across the content's width, RowGap apart
local tabButtons = {}
do
	local box = section(head)
	box.AutomaticSize = Enum.AutomaticSize.None
	box.Size = UDim2.new(1, 0, 0, chipH)
	local list = box:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	list.FillDirection = Enum.FillDirection.Horizontal
	local w = (contentW - rowGap * (#TABS - 1)) / #TABS
	for i, tab in TABS do
		local b, s = pill(box, tab.group.name, UDim2.fromOffset(w, chipH))
		b.LayoutOrder = i
		tabButtons[i] = { button = b, stroke = s }
	end
end
gapBetween(head, false)
-- the toggles, under the tabs whatever the tab
local actions = grid(head)
local randomButton, randomStroke = pill(actions, RANDOM_LABEL, UDim2.new())
randomButton.LayoutOrder = 1
local sticksButton, sticksStroke = pill(actions, STICKS_LABEL, UDim2.new())
sticksButton.LayoutOrder = 2
gapBetween(head, false)

-- A slider section in `parent`: a quieter heading (Secondary) with its value lit (Primary, DancePlay.label's "1.5×")
-- on the right, RowGap above a SliderHitHeight touch area with a dim LED rail, a brighter LED fill and a small eclipse
-- knob. The rail is inset by the knob's radius and rim at both ends, so the knob stays inside the panel at min and
-- max, and at the top, so the knob sits RowGap under the heading and the touch area reaches below the rail. Dragging
-- snaps to step within min..max (smooth with no step) and calls onChange with the new value; the knob is set
-- directly so it follows the pointer. With read, a value (nil when unset) shows as read's first result, and read's
-- second, a list of values, are the rail's notches: a drag snaps to the nearest (read's pick) and each shows as a
-- full-bright LED tick across the rail, KnobSize / 2 tall so the knob covers the one it sits on. Returns the
-- function that shows a value.
local function slider(
	parent: Instance,
	name: string,
	min: number,
	max: number,
	step: number?,
	value: number?,
	onChange: (number) -> (),
	read: ((number?) -> (number, { number }?))?
): (number?) -> ()
	local box = section(parent)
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
	knob.ZIndex = fill.ZIndex + 1 -- over the rail's notch ticks, made later at the fill's
	knob.BackgroundColor3 = panelColor
	knob.BorderSizePixel = 0
	corner(knob, ROUND)
	local knobRim = hairline(knob)
	knobRim.Transparency = 0
	knob.Parent = rail

	local ticks: { Frame } = {}
	local function notch(values: { number })
		for i, v in values do
			local tick = ticks[i]
			if not tick then
				tick = Instance.new("Frame")
				tick.AnchorPoint = Vector2.new(0.5, 0.5)
				tick.Size = UDim2.fromOffset(stroke, knobSize // 2)
				tick.BackgroundColor3 = ledColor
				tick.BorderSizePixel = 0
				tick.Parent = rail
				ticks[i] = tick
			end
			tick.Position = UDim2.fromScale((v - min) / (max - min), 0.5)
			tick.Visible = true
		end
		for i = #values + 1, #ticks do
			ticks[i].Visible = false
		end
	end

	local function show(v: number?)
		local shown: number, notches: { number }? = v :: number, nil
		if read then
			shown, notches = read(v)
		end
		local fraction = (shown - min) / (max - min)
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		notch(notches or {})
		HudText.text(valueLabel, DancePlay.label(shown))
	end

	local dragging = false
	local function dragTo(x: number)
		local fraction = math.clamp((x - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		local v = fraction * (max - min) + min
		if step then
			v = math.clamp(math.round(fraction * (max - min) / step) * step + min, min, max)
		end
		if read then
			v = (read(v))
		end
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

-- the body: one grid per tab, only the open tab's shown
local moveButtons = {} -- slice -> its chip
local tabGrids = {}
for i, tab in TABS do
	local g = grid(body)
	g.Visible = i == 1
	tabGrids[i] = g
	for j, slice in tab.slices do
		if slice.item then
			-- a shop dance: its name, then RowGap and its smaller price on the same row (the price shown while dimmed),
			-- the two centred together by a list
			local b, s = pill(g, "", UDim2.new())
			local lines = Instance.new("UIListLayout")
			lines.FillDirection = Enum.FillDirection.Horizontal
			lines.Padding = UDim.new(0, rowGap)
			lines.HorizontalAlignment = Enum.HorizontalAlignment.Center
			lines.VerticalAlignment = Enum.VerticalAlignment.Center
			lines.SortOrder = Enum.SortOrder.LayoutOrder
			lines.Parent = b
			local name = HudText.new("TextLabel", b, { text = slice.name, size = "Chip", role = "Secondary" })
			name.AutomaticSize = Enum.AutomaticSize.XY
			name.LayoutOrder = 1
			local price = HudText.new("TextLabel", b, { text = ProfileState.price(slice.price), size = "Label",
				role = "Disabled" })
			price.AutomaticSize = Enum.AutomaticSize.XY
			price.LayoutOrder = 2
			b.LayoutOrder = j
			moveButtons[slice] = { button = b, stroke = s, texts = { name, price }, price = price }
		else
			local b, s = pill(g, slice.name, UDim2.new())
			b.LayoutOrder = j
			moveButtons[slice] = { button = b, stroke = s }
		end
	end
end
-- in ECLIPSE: the camera-shake slider (it sets the local player's ClubShakeScale, which ClubShake reads)
local shakeBox = section(body)
shakeBox.Visible = false
local shakeList = shakeBox:FindFirstChildOfClass("UIListLayout") :: UIListLayout
shakeList.Padding = UDim.new() -- the gap and the slider as the head's are, SectionGap apart
gapBetween(shakeBox, true)
slider(shakeBox, "Shake", cfg("ShakeSliderMin"), cfg("ShakeSliderMax"), cfg("ShakeSliderStep"),
	player:GetAttribute("ClubShakeScale") or cfg("ShakeSliderDefault"), function(v)
		player:SetAttribute("ClubShakeScale", v)
	end)

-- State ----------------------------------------------------------------------------------------

local humanoid: Humanoid? = nil
local animator: Animator? = nil
local track_: AnimationTrack? = nil
local following: DancePlay.Handle? = nil -- the tempo's hold on track_
local showSpeed: ((number) -> ())? = nil -- the speed slider's value shown again (what it reads follows the dance)
local reported = false -- whether the server has been told of the dance playing
local playing = nil -- the slice playing, or nil
local mirrored = false -- whether it plays the pair's partner half
local randomOn = false
local randomRound = 0 -- bumped on each random pick, so only the latest pick's timer acts
local rng = Random.new()
local tabIndex = 1

-- a drink in hand while dancing (6b2, decision 22; GlassHold, Kit.Bars.GlassHold from the shared Kit): its values and
-- the character's holder (made as it binds)
local glass = (function()
	local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
	local G = Kit.Bars.GlassHold
	return { id = G.Anim, priority = (Enum.AnimationPriority :: any)[G.Priority], fade = G.Fade, kind = Kit.Bars.HeldKind,
		attr = Kit.Food.Eat.HeldKindAttribute, holder = nil :: any }
end)()

-- the glass arm over the dance: on while a dance plays in ECLIPSE with a glass in the hand, else off
local function syncGlass()
	local character = humanoid and humanoid.Parent
	if glass.holder then
		glass.holder.sync(GlassHold.wants(track_ ~= nil, inClub(), character and character:GetAttribute(glass.attr),
			glass.kind), glass.fade)
	end
end

-- the anim dances random mode draws from: every solo one (the pair needs a partner), of which randomChoices keeps
-- those the player may play
local RANDOM = {}
for _, slice in SLICES do
	if slice.dance and not slice.pair then
		table.insert(RANDOM, slice)
	end
end
-- a dance the player may play: a free one, or a shop dance they may use (ProfileState)
local function playable(slice): boolean
	return ProfileState.playable(slice)
end
local function randomChoices(): { any }
	local choices = {}
	for _, slice in RANDOM do
		if playable(slice) then
			table.insert(choices, slice)
		end
	end
	return choices
end

-- Active (violet, its text Primary), resting (LED hairline, its text Secondary) or unavailable (its ring
-- dimmed to the Disabled role's transparency, its text Disabled) look for a pill; `texts` its words when they are
-- labels of their own (a shop dance's name and price), else the button's own.
local function pillState(b: TextButton, s: UIStroke, active: boolean, ready: boolean, texts: { TextLabel }?)
	tween(s, { Color = active and accent or ledColor, Transparency = active and 0 or ready and hairAlpha or dimAlpha })
	tween(b, { BackgroundTransparency = active and activeFill or 1 })
	local role = if not ready then "Disabled" elseif active then "Primary" else "Secondary"
	for _, t in texts or { b } do
		HudText.role(t, role, fade)
	end
end

-- The disc's look: lit (the accent at full, DANCE Primary) while active, else the edge discs' resting ring and
-- Secondary word; the breath (below) dims a lit rim with the club's swell
local function active(): boolean
	return panel.Visible or playing ~= nil or player:GetAttribute(STICKS) == true
end
local function toggleLook()
	if active() then
		rim.Color, rim.Transparency = accent, 0
		HudText.role(toggleEn, "Primary", fade)
	else
		HudText.ringRole(rim, "Rest", fade)
		HudText.role(toggleEn, "Secondary", fade)
	end
end

local function refresh()
	for slice, entry in moveButtons do
		local ready = playable(slice)
		pillState(entry.button, entry.stroke, playing == slice and not randomOn, ready, entry.texts)
		if entry.price then
			entry.price.Visible = not ready
		end
	end
	for i, entry in tabButtons do
		pillState(entry.button, entry.stroke, i == tabIndex, true)
	end
	local canRandom = #randomChoices() > 0
	randomButton.Active = canRandom
	pillState(randomButton, randomStroke, randomOn, canRandom)
	pillState(sticksButton, sticksStroke, player:GetAttribute(STICKS) == true, true)
	toggleLook()
	if showSpeed then
		showSpeed(player:GetAttribute(SPEED_ATTRIBUTE))
	end
end

local function showTab(i: number)
	tabIndex = i
	for j, g in tabGrids do
		g.Visible = j == i
	end
	body.CanvasPosition = Vector2.zero
	refresh()
end

-- opening shows the tab of the dance playing, if any
local function showPanel(show: boolean)
	if show then
		for i, tab in TABS do
			if playing and table.find(tab.slices, playing) then
				showTab(i)
			end
		end
		panel.GroupTransparency = 1
		panel.Visible = true
		rescale()
		tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end

-- Stops the playing dance only (random mode carries on to its next pick); quiet when the server asked for it or is
-- changing it itself, so nothing is reported back.
local function stopTrack(quiet: boolean?)
	if following then
		following.stop()
		following = nil
	end
	if track_ then
		track_:Stop()
		track_:Destroy()
		track_ = nil
	end
	playing, mirrored = nil, false
	syncGlass()
	if reported then
		reported = false
		if not quiet then
			playingRemote:FireServer(nil, false)
		end
	end
end

-- Stops dancing altogether, random mode included.
local function stopDance(quiet: boolean?)
	randomOn = false
	stopTrack(quiet)
	refresh()
end

local eventOn, eventChanged = DancePlay.eventOf(life)
local dance = DancePlay.new({
	tempo = DanceTempo,
	life = life,
	player = player,
	music = DancePlay.musicOf(),
	inClub = inClub,
	clubChanged = player:GetAttributeChangedSignal(IN_CLUB),
	eventOn = eventOn,
	eventChanged = eventChanged,
	now = function()
		return workspace:GetServerTimeNow()
	end,
	speedAttribute = SPEED_ATTRIBUTE,
	speedDefault = cfg("SliderDefault"),
	tempoPrefix = emotes:GetAttribute("TempoPrefix"),
	cuePrefix = emotes:GetAttribute("CueMapPrefix"),
	loadWait = emotes:GetAttribute("LoadWait"),
})

-- the name a slice's dance plays under (DancePlay's): the pair's partner half when mirror, an anim dance's key, or a
-- default dance's emote
local function nameOf(slice, mirror: boolean): string
	return if mirror then slice.pair else slice.key or slice.emote
end

-- the Animation a slice plays and whether it is this script's own: an anim dance's (its id; the pair's partner half
-- when mirror), or a default dance's, one of the Animation children of the StringValue named for it in the character's
-- Animate script (none, or no Animate script: nil)
local function animationOf(slice, mirror: boolean): (Animation?, boolean)
	if slice.id then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. (if mirror then slice.pairId else slice.id)
		return animation, true
	end
	local character = humanoid and humanoid.Parent
	local animate = character and character:FindFirstChild("Animate")
	local entry = animate and animate:FindFirstChild(slice.emote)
	local options = {}
	if entry then
		for _, child in entry:GetChildren() do
			if child:IsA("Animation") then
				table.insert(options, child)
			end
		end
	end
	return options[rng:NextInteger(1, math.max(#options, 1))], false
end

-- Plays a slice (the pair's partner half when mirror; sync: where a pair's dance starts, DancePlay.Sync) in place of
-- whatever plays, quietly; true when it plays.
local function start(slice, mirror: boolean, sync: DancePlay.Sync?): boolean
	stopTrack(true)
	if not animator or not animator.Parent then
		return false
	end
	local anim, own = animationOf(slice, mirror)
	if not anim then
		return false
	end
	local t = (animator :: Animator):LoadAnimation(anim)
	if own then
		anim:Destroy()
	end
	t.Looped = slice.loop
	t.Priority = Enum.AnimationPriority.Action
	t:Play()
	track_ = t
	following = dance.follow(t, nameOf(slice, mirror), sync)
	playing, mirrored = slice, mirror
	syncGlass()
	return true
end

-- A pick: plays the slice and tells the server the anim dance (and that it offers the pair), or tells it of none.
local function pick(slice)
	if playing == slice then
		stopDance()
		return
	end
	local had = reported
	reported = false
	if start(slice, false, nil) and slice.dance then
		reported = true
		playingRemote:FireServer(slice.key, slice.pair ~= nil)
	elseif had then
		playingRemote:FireServer(nil, false)
	end
	refresh()
end

-- The server's call to play a half of the pair: the server already has this player's dance, so nothing is reported,
-- except when it cannot be played here.
local function replay(slice, mirror: boolean, sync: DancePlay.Sync?)
	randomOn = false
	reported = false
	if start(slice, mirror, sync) then
		reported = true
	else
		playingRemote:FireServer(nil, false)
	end
	refresh()
end

-- Random mode: play a random anim dance other than the current one (or keep the current one when it is the only
-- one), then pick again after RandomMin..RandomMax seconds.
local function randomPick()
	local choices = {}
	for _, slice in randomChoices() do
		if slice ~= playing then
			table.insert(choices, slice)
		end
	end
	if #choices > 0 then
		pick(choices[rng:NextInteger(1, #choices)])
	end
	randomRound += 1
	local round = randomRound
	task.delay(rng:NextNumber(cfg("RandomMin"), cfg("RandomMax")), function()
		if randomOn and round == randomRound then
			randomPick()
		end
	end)
end

-- The speed slider, last in the head (it sets the player's SPEED_ATTRIBUTE, which a playing dance follows), then the
-- rule over the body. Smooth from SliderMin to SliderMax; in ECLIPSE, for a playing dance with a beat, it has a notch
-- per step the move offers (Kit.ClubLife.SliderSteps, DanceTempo.scales) and snaps to them, showing the step the dance
-- plays at: while untouched, the default notch (DancePlay's reading), re-shown as the dance changes and every
-- CheckInterval.
showSpeed = slider(head, "Speed", cfg("SliderMin"), cfg("SliderMax"), nil,
	player:GetAttribute(SPEED_ATTRIBUTE), function(v)
		player:SetAttribute(SPEED_ATTRIBUTE, v)
	end, function(v)
		return dance.reading(playing and nameOf(playing, mirrored), v)
	end)
gapBetween(head, true)

-- Input ----------------------------------------------------------------------------------------

for slice, entry in moveButtons do
	entry.button.Activated:Connect(function()
		-- a dimmed shop dance opens the MOON panel's SHOP at it, and plays nothing
		if not playable(slice) then
			ProfileState.openShop(slice.item)
			return
		end
		if randomOn then
			-- picking a dance ends random mode; picking the one already playing keeps it on
			randomOn = false
			if playing == slice then
				refresh()
				return
			end
		end
		pick(slice)
	end)
end
for i, entry in tabButtons do
	entry.button.Activated:Connect(function()
		showTab(i)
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
-- the disc toggles its panel, and another disc's panel closes it
local edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), PRESENCE, DISC, showPanel)
-- each State: a dance the player can no longer use stops; the chips redraw
ProfileState.changed:Connect(function()
	if playing and not playable(playing) then
		stopDance()
	else
		refresh()
	end
end)
toggle.Activated:Connect(edge.toggle)

-- the pair (Emotes.server): it began, so the joiner (mirror) plays the partner half and the picker, already dancing,
-- is set to the start
local remoteStart = emotes:WaitForChild(emotes:GetAttribute("RemoteStart")) :: RemoteEvent
local remoteSolo = emotes:WaitForChild(emotes:GetAttribute("RemoteSolo")) :: RemoteEvent
local remoteStop = emotes:WaitForChild(emotes:GetAttribute("RemoteStop")) :: RemoteEvent
remoteStart.OnClientEvent:Connect(function(mirror: boolean, startedAt: number)
	if not PAIR then
		return
	end
	if mirror then
		replay(PAIR, true, { startedAt = startedAt })
	elseif playing == PAIR and track_ then
		if following then
			following.stop()
		end
		following = dance.follow(track_, PAIR.key, { startedAt = startedAt })
	end
end)
-- the other left: the partner half swaps to the first, from where it is; the first carries on under the slider again
remoteSolo.OnClientEvent:Connect(function()
	if not (PAIR and playing == PAIR and track_) then
		return
	end
	if mirrored then
		replay(PAIR, false, { position = track_.TimePosition })
	else
		if following then
			following.stop()
		end
		following = dance.follow(track_, PAIR.key, nil)
	end
end)
-- the server ended the dance
remoteStop.OnClientEvent:Connect(function()
	stopDance(true)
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
	if glass.holder then
		glass.holder.reset()
	end
	local bound = animator :: Animator
	glass.holder = GlassHold.new(function()
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. glass.id
		local t = bound:LoadAnimation(anim)
		anim:Destroy()
		t.Priority = glass.priority
		t.Looped = true
		return t
	end)
	table.insert(charConnections, character:GetAttributeChangedSignal(glass.attr):Connect(syncGlass))
	table.insert(charConnections, (humanoid :: Humanoid).Seated:Connect(function(active)
		if active then
			stopDance()
		end
	end))
	table.insert(charConnections, (humanoid :: Humanoid).Died:Connect(function()
		stopDance()
	end))
	-- a jump leaves the pair (offering or paired): the stop reaches the server, which hands the partner Solo
	table.insert(charConnections, (humanoid :: Humanoid).StateChanged:Connect(function(_, new)
		if PAIR and playing == PAIR and new == Enum.HumanoidStateType.Jumping then
			stopDance()
		end
	end))
	-- the pair's JOIN prompt on this character is for the others
	local function hideOwn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == PAIR_PROMPT then
			inst.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	for _, d in character:GetDescendants() do
		hideOwn(d)
	end
	table.insert(charConnections, character.DescendantAdded:Connect(hideOwn))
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
	toggleLook()
	if on then
		breath = RunService.Heartbeat:Connect(function()
			if not active() then
				return -- at rest the ring keeps the edge discs' Rest look
			end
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
head:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
bodyList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale)
EdgeSlot.watch(player, PRESENCE, rescale)
refresh()

-- in ECLIPSE (IN_CLUB): the tempo follows the music (DancePlay), the rim breathes and the shake slider shows
local function clubChanged()
	local here = inClub()
	breathe(here)
	shakeBox.Visible = here
	syncGlass()
end
player:GetAttributeChangedSignal(IN_CLUB):Connect(clubChanged)
clubChanged()
task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local here = root ~= nil and inside((root :: BasePart).Position)
		if here ~= inClub() then
			player:SetAttribute(IN_CLUB, here)
		end
		if showSpeed then
			showSpeed(player:GetAttribute(SPEED_ATTRIBUTE))
		end
		task.wait(cfg("CheckInterval"))
	end
end)
