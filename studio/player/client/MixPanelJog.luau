--!strict
-- MixPanelJog: draws one deck's jog in the hall DJ panel (brief 61 item 156; the Main and States boards in
-- docs/detail-notes/61/dj-ui/). Roblox glue over MixJogRules, which says what each mark is and where it sits; every
-- look value is Kit.Display's through HudLook, every text HudText's, the crescent HudIcons' moon.
--   MixPanelJog.look() -> MixJogRules.Look      the jog's Kit.Display values
--   MixPanelJog.new(scope, isShown) -> Jog       isShown() says whether the panel shows (the notch turns only then)
--     jog.frame                  the jog's own Frame (Active: MixPanelInput's hold and drag land on it); MixPanelView
--                                places it
--     jog.ring                   its ring (a HudText ring role: MixPanelView lights it on air, dims it unavailable)
--     jog.layout(size, scale)    places every mark in a size px jog at panel scale `scale`
--     jog.render(face, motion?)  shows a MixJogRules.Face; motion (the deck's state and track length) lets the position
--                                notch turn every frame while the deck plays
--     jog.focus(side?)           the pad's half focus ring round one half, or none
-- Every mark is made once; a RenderStepped connection on `scope` turns the position notch's arm (one Rotation write a
-- frame, nothing allocated) only while the deck plays and the panel shows.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelJog. Mirror of studio/player/client/MixPanelJog.luau.
local RunService = game:GetService("RunService")

local DeckMath = require("../DalbitMix/DeckMath")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixJogRules = require("../DalbitMix/MixJogRules")
local MixState = require("../DalbitMix/MixState")
local Scope = require("../DalbitShared/Scope")

local Name, JogName = HudLook.Name, MixJogRules.Name
local Side, Label = MixJogRules.Side, MixJogRules.Text
local CLEAR, OPAQUE, HALF = 1, 0, 0.5
-- the draw order inside the jog: the band's ticks and lines, the labels and the centre, its words, the notches on top
local LAYER = table.freeze({ Band = 1, Centre = 2, Words = 3, Notch = 4 })

export type Motion = { deck: MixState.DeckState, duration: number? }
export type Jog = {
	frame: Frame,
	ring: UIStroke,
	layout: (number, number) -> (),
	render: (MixJogRules.Face, Motion?) -> (),
	focus: (MixJogRules.Side?) -> (),
}

local MixPanelJog = {}

function MixPanelJog.look(): MixJogRules.Look
	local n = HudLook.number
	return {
		JogSize = n(JogName.JogSize),
		JogTickDegrees = n(JogName.JogTickDegrees),
		JogTurnSeconds = n(JogName.JogTurnSeconds),
		JogTickTransparency = n(JogName.JogTickTransparency),
		JogTickDisabledTransparency = n(JogName.JogTickDisabledTransparency),
		JogFillTransparency = n(JogName.JogFillTransparency),
		JogHeldFillTransparency = n(JogName.JogHeldFillTransparency),
		JogCentreSize = n(JogName.JogCentreSize),
		JogBandInset = n(JogName.JogBandInset),
		JogBandWidth = n(JogName.JogBandWidth),
		JogLabelAngle = n(JogName.JogLabelAngle),
		JogCentreGap = n(JogName.JogCentreGap),
		JogLetterMinSize = n(JogName.JogLetterMinSize),
		JogCueNotchWidth = n(JogName.JogCueNotchWidth),
		JogCueNotchLength = n(JogName.JogCueNotchLength),
		JogCueNotchOut = n(JogName.JogCueNotchOut),
		JogPositionNotchWidth = n(JogName.JogPositionNotchWidth),
		JogPositionNotchLength = n(JogName.JogPositionNotchLength),
		Hairline = n(Name.Hairline),
		RingWidth = n(Name.RingWidth),
		LabelTextSize = n(JogName.LabelTextSize),
		ChipTextSize = n(Name.ChipTextSize),
		IconMedium = n(Name.IconMedium),
	}
end

local function place(gui: GuiObject, m: MixJogRules.Mark)
	gui.Position = UDim2.fromOffset(m.x, m.y)
	gui.Size = UDim2.fromOffset(m.w, m.h)
	gui.Rotation = m.rotation
end

local function mark(parent: Instance, layer: number, transparency: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(HALF, HALF)
	f.BackgroundColor3 = HudLook.color(Name.Led)
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Active = false
	f.ZIndex = layer
	f.Parent = parent
	return f
end

-- a clear Frame the jog's size about its centre, turned to carry a notch round it
local function arm(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(HALF, HALF)
	f.Position = UDim2.fromScale(HALF, HALF)
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = CLEAR
	f.Active = false
	f.ZIndex = LAYER.Notch
	f.Parent = parent
	return f
end

local function word(parent: Instance, text: string, size: string, role: string, layer: number): TextLabel
	local label = HudText.new("TextLabel", parent, { text = text, size = size, role = role })
	label.AnchorPoint = Vector2.new(HALF, HALF)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.ZIndex = layer
	return label
end

-- a pad's focus ring round one half: a ring RingWidth wide, JogFocusGap outside the jog, clipped to that half
local function halfRing(parent: Instance): (Frame, Frame)
	local clip = Instance.new("Frame")
	clip.BackgroundTransparency = CLEAR
	clip.ClipsDescendants = true
	clip.Active = false
	clip.Visible = false
	clip.ZIndex = LAYER.Band
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(HALF, HALF)
	circle.BackgroundTransparency = CLEAR
	circle.Active = false
	HudLook.corner(circle)
	HudLook.stroke(circle, HudLook.color(Name.Led), OPAQUE, HudLook.number(Name.RingWidth))
	circle.Parent = clip
	clip.Parent = parent
	return clip, circle
end

local function newJog(scope: Scope.Scope, isShown: () -> boolean): Jog
	local look = MixPanelJog.look()
	local lineHeight = HudLook.number(JogName.LineHeight)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = HudLook.color(Name.Led)
	frame.BackgroundTransparency = look.JogFillTransparency
	frame.BorderSizePixel = 0
	frame.Active = true
	HudLook.corner(frame)
	local ring = HudText.ring(frame, HudText.RingRole.Rest)
	local ticks: { Frame } = {}
	for _ in MixJogRules.tickAngles(look) do
		table.insert(ticks, mark(frame, LAYER.Band, look.JogTickTransparency))
	end
	local lineTransparency = HudLook.number(JogName.JogLineTransparency)
	local lines = { mark(frame, LAYER.Band, lineTransparency), mark(frame, LAYER.Band, lineTransparency) }
	local minus = word(frame, Label.Minus, HudText.Size.Label, HudText.Role.Secondary, LAYER.Centre)
	local plus = word(frame, Label.Plus, HudText.Size.Label, HudText.Role.Secondary, LAYER.Centre)
	local centre = mark(frame, LAYER.Centre, OPAQUE)
	centre.BackgroundColor3 = HudLook.color(JogName.JogCentre)
	HudLook.corner(centre)
	local edgeTransparency = HudLook.number(JogName.JogCentreEdgeTransparency)
	local edge = HudLook.stroke(centre, HudLook.color(Name.Led), edgeTransparency, look.Hairline)
	local letter = word(frame, "", HudText.Size.Label, HudText.Role.Secondary, LAYER.Words)
	local time = word(frame, "", HudText.Size.Chip, HudText.Role.Primary, LAYER.Words)
	local cueArm, posArm = arm(frame), arm(frame)
	local cueNotch = mark(cueArm, LAYER.Notch, OPAQUE)
	local posNotch = mark(posArm, LAYER.Notch, OPAQUE)
	HudLook.corner(posNotch, HudLook.number(JogName.JogPositionNotchRadius))
	local focusClip, focusCircle = halfRing(frame)
	local focusGap = HudLook.number(JogName.JogFocusGap)
	local ringWidth = HudLook.number(Name.RingWidth)

	local crescent: Frame? = nil
	local crescentPx = 0
	local geometry: MixJogRules.Geometry? = nil
	local face: MixJogRules.Face? = nil
	local motion: Motion? = nil
	local focusSide: MixJogRules.Side? = nil

	local function placeFocus()
		local g = geometry
		focusClip.Visible = focusSide ~= nil and g ~= nil
		if focusSide == nil or g == nil then
			return
		end
		local outer = g.size + 2 * focusGap
		focusClip.Size = UDim2.fromOffset(outer * HALF, outer)
		local left = focusSide == Side.Minus
		focusClip.Position = UDim2.fromOffset(if left then -focusGap else g.size * HALF, -focusGap)
		-- the stroke lies outside the circle's box, so the box is a ring's width in from the clip on every side
		local across = outer - 2 * ringWidth
		focusCircle.Size = UDim2.fromOffset(across, across)
		focusCircle.Position = UDim2.fromOffset(if left then outer * HALF else 0, outer * HALF)
	end

	local function show()
		local f, g = face, geometry
		if f == nil or g == nil then
			return
		end
		frame.BackgroundTransparency = f.fill
		for _, t in ticks do
			t.BackgroundTransparency = f.ticks
		end
		for _, l in lines do
			l.Visible = f.marks
		end
		minus.Visible, plus.Visible = f.marks, f.marks
		HudText.role(minus, if f.minusLit then HudText.Role.Primary else HudText.Role.Secondary)
		HudText.role(plus, if f.plusLit then HudText.Role.Primary else HudText.Role.Secondary)
		edge.Transparency = if f.unavailable then HudLook.number(Name.RingDisabledTransparency) else edgeTransparency
		letter.Visible = f.letter ~= nil and g.letter ~= nil
		HudText.text(letter, f.letter or "")
		time.Visible = f.time ~= nil
		HudText.text(time, f.time or "")
		if crescent ~= nil then
			crescent.Visible = f.crescent
		end
		cueArm.Visible = f.cueAngle ~= nil
		posArm.Visible = f.positionAngle ~= nil
		cueArm.Rotation = f.cueAngle or 0
		posArm.Rotation = f.positionAngle or 0
	end

	local function layout(size: number, scale: number)
		local g = MixJogRules.geometry(size, scale, look, lineHeight)
		geometry = g
		for i, tick in ticks do
			place(tick, g.ticks[i])
		end
		place(lines[1], g.lines[1])
		place(lines[2], g.lines[2])
		place(minus, g.minus)
		place(plus, g.plus)
		HudText.scale(minus, scale)
		HudText.scale(plus, scale)
		place(centre, g.centre)
		if g.letter ~= nil then
			place(letter, g.letter)
		end
		HudText.scale(letter, scale)
		place(time, g.time)
		HudText.scale(time, scale)
		place(cueNotch, g.cueNotch)
		place(posNotch, g.positionNotch)
		if crescent == nil or crescentPx ~= g.crescent then
			if crescent ~= nil then
				crescent:Destroy()
			end
			local icon = HudIcons.new(frame, HudIcons.Name.moon, { size = g.crescent, role = HudText.Role.Primary })
			icon.AnchorPoint = Vector2.new(HALF, HALF)
			icon.Position = UDim2.fromScale(HALF, HALF)
			icon.ZIndex = LAYER.Words
			icon.Visible = false
			crescent, crescentPx = icon, g.crescent
		end
		placeFocus()
		show()
	end

	scope:add(RunService.RenderStepped:Connect(function()
		local m = motion
		if m == nil or not m.deck.playing or not posArm.Visible or not isShown() then
			return
		end
		local at = DeckMath.position(m.deck, workspace:GetServerTimeNow(), m.duration)
		posArm.Rotation = MixJogRules.turnAngle(at, look)
	end))

	return {
		frame = frame,
		ring = ring,
		layout = layout,
		render = function(shown: MixJogRules.Face, deckMotion: Motion?)
			face, motion = shown, deckMotion
			show()
		end,
		focus = function(side: MixJogRules.Side?)
			focusSide = side
			placeFocus()
		end,
	}
end

MixPanelJog.new = newJog

return table.freeze(MixPanelJog)
