--!strict
-- MixJogRules: the hall DJ panel jog's marks, pure (values passed in, no Roblox API); requires MixNames, MixPanelNames.
-- The jog is drawn as the approved boards draw Jog A and Jog B (docs/detail-notes/61/dj-ui/Main.dc.html, States.dc.html;
-- cdj-booth.md "Jog centre"; brief 61 item 156): the ring (lit while the deck is on air, MixPanelAir.onAir), the ticked
-- band (a tick every JogTickDegrees), the centre lines top and bottom, the - and + labels on the lower diagonals (the
-- held side lit, the band filled while a nudge is held), the centre display (the deck letter over the time left; the
-- house crescent on an empty deck), the cue notch at the cue point's angle and the position notch, one turn per
-- JogTurnSeconds of play time, so the two notches meet at the cue. A deck the player does not hold (a B2B partner's) is
-- unavailable: the ring and ticks at the disabled tier, no fill, no marks and no words (the States board's "Jog B,
-- unavailable"). On a pad each half of the jog is its own focus stop, and A holds that half's nudge.
-- Sizes are Kit.Display's: the band and the centre are px at the Main board's JogSize and scale with the jog; the notches,
-- texts and hairlines are px at ReferenceHeight and scale with the panel.
--   MixJogRules.Name                      the Kit.Display names the jog reads (its Jog* values, and LabelTextSize and
--                                         LineHeight, which HudLook.Name does not list)
--   MixJogRules.Side, MixJogRules.Text    the two halves (Minus, Plus) and their labels
--   MixJogRules.tickAngles(look) -> { number }        the band's tick angles, degrees clockwise from the top
--   MixJogRules.turnAngle(seconds, look) -> number    a song time's angle on the jog, 0..360
--   MixJogRules.geometry(size, scale, look, lineHeight) -> Geometry  every mark's box in a size px jog at panel scale
--                                         `scale`; lineHeight is Kit.Display.LineHeight (a text row's height per px of size)
--   MixJogRules.turned(mark, size, degrees) -> Mark   a mark turned clockwise about the jog's centre
--   MixJogRules.face(input, look) -> Face             what the jog shows for one deck
--   MixJogRules.entrySide(dx) -> Side, step(side, dx) -> Side?, nudge(side) -> number   the pad's half focus stops: dx
--                                         is -1 for left, 1 for right, 0 for up or down; step's nil leaves the jog
-- Types: Look, Mark, Geometry, Input, Face, Side. Tested by tests/mix_jog_rules.luau.
local MixNames = require("./MixNames")
local MixPanelNames = require("./MixPanelNames")

local Words = MixNames.Words
local FULL_TURN = 360
local HALF = 0.5
local CLEAR = 1 -- a fill's transparency when there is none

export type Side = "Minus" | "Plus"

local Side = table.freeze({ Minus = "Minus" :: Side, Plus = "Plus" :: Side })

-- the labels at the ends of the halves (the boards' small - and +)
local Text = table.freeze({ Minus = "-", Plus = "+", Remain = "-" })

local Name = table.freeze({
	JogSize = "JogSize",
	JogTickDegrees = "JogTickDegrees",
	JogTurnSeconds = "JogTurnSeconds",
	JogTickTransparency = "JogTickTransparency",
	JogTickDisabledTransparency = "JogTickDisabledTransparency",
	JogFillTransparency = "JogFillTransparency",
	JogHeldFillTransparency = "JogHeldFillTransparency",
	JogLineTransparency = "JogLineTransparency",
	JogCentre = "JogCentre",
	JogCentreEdgeTransparency = "JogCentreEdgeTransparency",
	JogCentreSize = "JogCentreSize",
	JogBandInset = "JogBandInset",
	JogBandWidth = "JogBandWidth",
	JogLabelAngle = "JogLabelAngle",
	JogCentreGap = "JogCentreGap",
	JogLetterMinSize = "JogLetterMinSize",
	JogCueNotchWidth = "JogCueNotchWidth",
	JogCueNotchLength = "JogCueNotchLength",
	JogCueNotchOut = "JogCueNotchOut",
	JogPositionNotchWidth = "JogPositionNotchWidth",
	JogPositionNotchLength = "JogPositionNotchLength",
	JogPositionNotchRadius = "JogPositionNotchRadius",
	JogFocusGap = "JogFocusGap",
	LabelTextSize = "LabelTextSize",
	LineHeight = "LineHeight",
})

-- Kit.Display's values the arithmetic reads, by their Kit names
export type Look = {
	JogSize: number,
	JogTickDegrees: number,
	JogTurnSeconds: number,
	JogTickTransparency: number,
	JogTickDisabledTransparency: number,
	JogFillTransparency: number,
	JogHeldFillTransparency: number,
	JogCentreSize: number,
	JogBandInset: number,
	JogBandWidth: number,
	JogLabelAngle: number,
	JogCentreGap: number,
	JogLetterMinSize: number,
	JogCueNotchWidth: number,
	JogCueNotchLength: number,
	JogCueNotchOut: number,
	JogPositionNotchWidth: number,
	JogPositionNotchLength: number,
	Hairline: number,
	RingWidth: number,
	LabelTextSize: number,
	ChipTextSize: number,
	IconMedium: number,
}

-- a box by its centre (x, y px from the jog's top left), its size and its turn in degrees about that centre
export type Mark = { x: number, y: number, w: number, h: number, rotation: number }

export type Geometry = {
	size: number,
	bandInner: number, -- the band's radii, px
	bandOuter: number,
	ticks: { Mark },
	lines: { Mark }, -- top, then bottom
	minus: Mark,
	plus: Mark,
	centre: Mark,
	letter: Mark?, -- nil on a jog under JogLetterMinSize: the time alone (the Tablet and PhoneCompact boards)
	time: Mark,
	crescent: number, -- the house crescent's icon px
	cueNotch: Mark, -- at the top; turned to its angle
	positionNotch: Mark,
}

export type Input = {
	deck: string, -- MixNames.Deck id: the centre's letter
	owned: boolean, -- the player holds this deck (false: a B2B partner's)
	loaded: boolean, -- a track is on the deck
	position: number, -- the song time now (DeckMath.position)
	duration: number?, -- the track's length, nil until its analysis is known
	cue: number, -- the cue point's song time
	nudge: number, -- the held nudge: -1, 0 or 1 (MixState's)
}

export type Face = {
	unavailable: boolean,
	marks: boolean, -- the centre lines and the - and + labels show
	fill: number, -- the band's fill transparency
	ticks: number, -- the ticks' transparency
	minusLit: boolean,
	plusLit: boolean,
	letter: string?,
	time: string?,
	crescent: boolean,
	cueAngle: number?,
	positionAngle: number?,
}

local MixJogRules = {}
MixJogRules.Name = Name
MixJogRules.Side = Side
MixJogRules.Text = Text

function MixJogRules.tickAngles(look: Look): { number }
	local out: { number } = {}
	local count = math.round(FULL_TURN / look.JogTickDegrees)
	for i = 0, count - 1 do
		table.insert(out, i * look.JogTickDegrees)
	end
	return out
end

function MixJogRules.turnAngle(seconds: number, look: Look): number
	return (seconds / look.JogTurnSeconds * FULL_TURN) % FULL_TURN
end

function MixJogRules.turned(mark: Mark, size: number, degrees: number): Mark
	local c = size * HALF
	local a = math.rad(degrees)
	local dx, dy = mark.x - c, mark.y - c
	return {
		x = c + dx * math.cos(a) - dy * math.sin(a),
		y = c + dx * math.sin(a) + dy * math.cos(a),
		w = mark.w,
		h = mark.h,
		rotation = mark.rotation + degrees,
	}
end

local function box(x: number, y: number, w: number, h: number): Mark
	return { x = x, y = y, w = w, h = h, rotation = 0 }
end

-- the centre display's rows: the letter over the time, centred together, or the time alone
local function centreRows(
	c: number,
	scale: number,
	look: Look,
	lineHeight: number,
	withLetter: boolean,
	width: number
): (Mark?, Mark)
	local letterH = look.LabelTextSize * lineHeight * scale
	local timeH = look.ChipTextSize * lineHeight * scale
	if not withLetter then
		return nil, box(c, c, width, timeH)
	end
	local gap = look.JogCentreGap * scale
	local top = c - (letterH + gap + timeH) * HALF
	return box(c, top + letterH * HALF, width, letterH), box(c, top + letterH + gap + timeH * HALF, width, timeH)
end

function MixJogRules.geometry(size: number, scale: number, look: Look, lineHeight: number): Geometry
	local c = size * HALF
	local grow = size / look.JogSize -- the band and the centre scale with the jog
	local outer = c - look.JogBandInset * grow
	local inner = outer - look.JogBandWidth * grow
	local rim = look.JogCentreSize * grow * HALF
	local tickTop = box(c, c - (inner + outer) * HALF, look.Hairline, outer - inner)
	local ticks: { Mark } = {}
	for _, angle in MixJogRules.tickAngles(look) do
		table.insert(ticks, MixJogRules.turned(tickTop, size, angle))
	end
	local lineFrom = look.RingWidth * scale
	local lineH = c - rim - lineFrom
	local labelR = (inner + rim) * HALF
	local a = math.rad(look.JogLabelAngle)
	local labelBox = look.LabelTextSize * lineHeight * scale
	local letter, time = centreRows(c, scale, look, lineHeight, size / scale >= look.JogLetterMinSize, rim * 2)
	local cueH = look.JogCueNotchLength * scale
	local posH = look.JogPositionNotchLength * scale
	return {
		size = size,
		bandInner = inner,
		bandOuter = outer,
		ticks = ticks,
		lines = {
			box(c, lineFrom + lineH * HALF, look.Hairline, lineH),
			box(c, size - lineFrom - lineH * HALF, look.Hairline, lineH),
		},
		minus = box(c - labelR * math.cos(a), c + labelR * math.sin(a), labelBox, labelBox),
		plus = box(c + labelR * math.cos(a), c + labelR * math.sin(a), labelBox, labelBox),
		centre = box(c, c, rim * 2, rim * 2),
		letter = letter,
		time = time,
		crescent = look.IconMedium * scale,
		cueNotch = box(c, c - rim - look.JogCueNotchOut * scale + cueH * HALF, look.JogCueNotchWidth * scale, cueH),
		positionNotch = box(c, c - rim + posH * HALF, look.JogPositionNotchWidth * scale, posH),
	}
end

local function clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format(Words.Clock, whole // 60, whole % 60)
end

function MixJogRules.face(input: Input, look: Look): Face
	if not input.owned then
		return {
			unavailable = true,
			marks = false,
			fill = CLEAR,
			ticks = look.JogTickDisabledTransparency,
			minusLit = false,
			plusLit = false,
			letter = nil,
			time = nil,
			crescent = false,
			cueAngle = nil,
			positionAngle = nil,
		}
	end
	local held = input.nudge ~= 0
	local time: string? = nil
	if input.loaded then
		time = if input.duration ~= nil
			then Text.Remain .. clock((input.duration :: number) - input.position)
			else MixPanelNames.Text.EmptyReadout
	end
	return {
		unavailable = false,
		marks = true,
		fill = if held then look.JogHeldFillTransparency else look.JogFillTransparency,
		ticks = look.JogTickTransparency,
		minusLit = input.nudge < 0,
		plusLit = input.nudge > 0,
		letter = if input.loaded then input.deck else nil,
		time = time,
		crescent = not input.loaded,
		cueAngle = if input.loaded then MixJogRules.turnAngle(input.cue, look) else nil,
		positionAngle = if input.loaded then MixJogRules.turnAngle(input.position, look) else nil,
	}
end

function MixJogRules.entrySide(dx: number): Side
	return if dx < 0 then Side.Plus else Side.Minus
end

function MixJogRules.step(side: Side, dx: number): Side?
	if dx > 0 and side == Side.Minus then
		return Side.Plus
	elseif dx < 0 and side == Side.Plus then
		return Side.Minus
	end
	return nil
end

function MixJogRules.nudge(side: Side): number
	return if side == Side.Minus then -1 else 1
end

return table.freeze(MixJogRules)
