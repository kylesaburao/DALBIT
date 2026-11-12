--!strict
-- MixPanelView: draws the hall player DJ panel from MixPanelLayout's result and keeps it on the published HallMix state
-- (brief 61 items 89 to 93 and 114 to 132; the boards in docs/detail-notes/61/dj-ui/). Roblox glue; the arithmetic is
-- MixPanelLayout and MixPanelInputRules, every look value Kit.Display's through HudLook and every text HudText's.
--   MixPanelView.display() -> Display          the layout's Kit.Display values (HudLook)
--   MixPanelView.new(parent, scope, onCreate) -> View
--     view.layout(result)         places every element by its rect and role: frames are made once per element name, kept
--                                 (hidden when the layout drops them) and moved on each call; text sizes and corners follow
--                                 result.scale (MixPanelPieces: the panel's corners Kit.Display.CornerRadius, buttons round);
--                                 a Region is never drawn. Idempotent: a piece render() hid stays hidden, cells keep their state
--     view.render(state, now, extras)  puts the decoded state and the flags on the frames: knob and fader values (the DJ's
--                                 own held values first), hot cue pads lit, the PLAY and PHONES lit states, the deck name
--                                 rows (BPM, TEMPO, time, track title, air tag), LOAD AGAIN TO REPLACE while the flag's time
--                                 is ahead, the SYNC flash, the header's SONG and TURN CAP (hidden without a cap), the rating word, each jog (MixPanelJog: its ring lit on air,
--                                 MixPanelAir.onAir; unavailable on a deck another player holds). extras: Extras
--     view.frames[name]           the GuiObject of an element; onCreate(name, frame, entry) is called once as each is made
--     view.value(name)            the value shown on a knob or fader (0..1); before the state gives one, its default
--                                 (MixPanelPieces.defaultValue)
--     view.setValue(name, v)      a knob or fader's shown value (the DJ's drag)
--     view.holdPad(name, on, touch)  a hot cue pad pressed or let go (MixPanelInput): a held recall is tinted, and a touch
--                                 long press that would clear runs the pad's clear line (MixPanelPads)
--     view.setFocus(name?, side?) the gamepad focus outline (MixPanelFocus); on a jog, side (MixJogRules.Side) is the
--                                 focused half's ring. Buttons are inked by MixPanelInk through HudChips.dress (a tab by
--                                 its own look: no ring, the selected one tinted)
--     view.slots(ledDim) -> Slots the Frames MixWave draws into: per deck waveform, overview and the meter's cells (bottom
--                                 up), the phase meter and its readout. The Frames persist across layouts
--     view.destroy()
-- Slot Frames are never recreated, so a mounted MixWave keeps its Frames when the layout changes.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelView. Mirror of studio/player/client/MixPanelView.luau.
local Players = game:GetService("Players")

local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local MixPanelFocus = require("./MixPanelFocus")
local MixPanelPads = require("./MixPanelPads")
local MixPanelJog = require("./MixPanelJog")
local DeckMath = require("../DalbitMix/DeckMath")
local MixConfig = require("../DalbitMix/MixConfig")
local MixJogRules = require("../DalbitMix/MixJogRules")
local MixPanelAir = require("../DalbitMix/MixPanelAir")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelClientConfig = require("../DalbitMix/MixPanelClientConfig")
local MixPanelInputRules = require("../DalbitMix/MixPanelInputRules")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelInk = require("../DalbitMix/MixPanelInk")
local MixPanelPieces = require("../DalbitMix/MixPanelPieces")
local MixState = require("../DalbitMix/MixState")
local Scope = require("../DalbitShared/Scope")
local ShowTypes = require("../DalbitClub/Show/ShowTypes")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Kind, Role, Mode = MixPanelNames.Kind, MixPanelNames.Role, MixPanelNames.Mode
local Tone, Align = MixPanelNames.Tone, MixPanelNames.Align
local ALIGN: { [string]: Enum.TextXAlignment } = table.freeze({
	[Align.Left] = Enum.TextXAlignment.Left,
	[Align.Right] = Enum.TextXAlignment.Right,
	[Align.Center] = Enum.TextXAlignment.Center,
})
local Surface = MixPanelPieces.Surface
local Deck, Words = MixNames.Deck, MixNames.Words
local Name = HudLook.Name
local MODULE = "MixPanelView"
local SIZE_SUFFIX = "TextSize" -- Kit.Display's <size>TextSize, the way HudText names a text size
local PIECE_CHILD = table.freeze({ Dial = "Dial", Rail = "Rail", Handle = "Handle" }) -- the named parts a control piece keeps
local CLEAR = 1
local HALF = 0.5
local HANDLE_LAYER = 2 -- a fader's handle over its rail and centre mark

export type Tracks = { [string]: ShowTypes.TrackAnalysis }
export type Extras = {
	tracks: Tracks,
	titles: { [string]: string }, -- a track key's title
	title: string?, -- the panel's title (HALL DECKS)
	song: string?, -- SONG's value (2 OF 3), nil while no turn runs
	cap: string?, -- TURN CAP's value (9:19), nil while none is known: TURN CAP is then hidden
	flags: { [string]: { loadAgainUntil: number, syncRefusedAt: number, nextDj: boolean } }, -- by deck id
	rated: { [string]: string }, -- the rating word each deck shows now
	phonesOn: { [string]: boolean },
	levels: { [string]: number }, -- each deck's level (MixWave's), empty while the waves are not mounted
	loads: { [string]: string? }, -- each deck's MixNames.LoadStatus from MixEngine, by deck id
	held: (name: string, published: number, now: number) -> number, -- the DJ's own value while it is held, else the published
}
export type View = {
	frames: { [string]: GuiObject },
	layout: (MixPanelLayout.Result) -> (),
	render: (MixState.MixState?, number, Extras) -> (),
	value: (string) -> number,
	setValue: (string, number) -> (),
	setFocus: (string?, MixJogRules.Side?) -> (),
	holdPad: (string, boolean, boolean) -> (),
	slots: (number?) -> Slots,
	destroy: () -> (),
}
export type Slots = {
	decks: { [string]: { waveform: Frame?, overview: Frame?, cells: { Frame } } },
	phaseMeter: Frame?,
	phaseReadout: TextLabel?,
}
type OnCreate = (string, GuiObject, MixPanelLayout.Entry) -> ()

local MixPanelView = {}

function MixPanelView.display(): MixPanelLayout.Display
	return {
		Unit = HudLook.number(Name.Unit),
		ScreenMargin = HudLook.number(Name.ScreenMargin),
		ButtonSize = HudLook.number(Name.ButtonSize),
		ButtonGap = HudLook.number(Name.ButtonGap),
		SectionGap = HudLook.number(Name.SectionGap),
		RowGap = HudLook.number(Name.RowGap),
		ChipPaddingX = HudLook.number(Name.ChipPaddingX),
		TrackPadding = HudLook.number(Name.TrackPadding),
		LabelTextSize = HudLook.number(HudText.Size.Label .. SIZE_SUFFIX),
		ChipTextSize = HudLook.number(HudText.Size.Chip .. SIZE_SUFFIX),
		TextAdvanceEstimate = HudLook.number(Name.TextAdvanceEstimate),
		ReferenceHeight = HudLook.number(Name.ReferenceHeight),
		MaxScale = HudLook.number(Name.MaxScale),
		Led = HudLook.color(Name.Led),
	}
end

local function clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format(Words.Clock, whole // 60, whole % 60)
end

local function rect(frame: GuiObject, r: MixPanelLayout.Rect)
	frame.Position = UDim2.fromOffset(r.x, r.y)
	frame.Size = UDim2.fromOffset(r.w, r.h)
end

local function glass(frame: GuiObject)
	frame.BackgroundColor3 = HudLook.color(Name.Button)
	frame.BackgroundTransparency = HudLook.number(Name.ButtonTransparency)
	frame.BorderSizePixel = 0
end

-- A fader handle's length along its travel and its corners at scale 1 in a mode: a cap (the boards), not a pill.
local function handleLook(name: string, mode: string): (number, number)
	return MixPanelPieces.handleLook(name, mode, HudLook.number(Name.Unit))
end

-- The corner radii MixPanelPieces.corner reads (Kit.Display's, at scale 1).
local function radii(): MixPanelPieces.Radii
	return {
		CornerRadius = HudLook.number(Name.CornerRadius),
		TrackRadius = HudLook.number(Name.TrackRadius),
		ListRadius = HudLook.number(Name.ListRadius),
		Unit = HudLook.number(Name.Unit),
	}
end

type Piece = {
	frame: GuiObject,
	ring: UIStroke?,
	mark: Frame?,
	handle: Frame?,
	rail: Frame?,
	label: TextLabel?,
	corner: UICorner?, -- a plate's or handle's corners, sized again on each layout as the scale changes
	jog: MixPanelJog.Jog?,
	focus: MixPanelFocus.Outline?, -- the focus outline, made the first time the piece takes the focus
	centre: Frame?, -- a fader's centre mark
	click: Frame?, -- a knob's centre-click mark
	pad: MixPanelPads.Pad?, -- a hot cue pad's words and clear line
}
type PadInfo = { index: number, cue: number?, playing: boolean }

local function newView(parent: Instance, scope: Scope.Scope, onCreate: OnCreate): View
	local root = Instance.new("Frame")
	root.BackgroundTransparency = CLEAR
	root.Size = UDim2.fromScale(1, 1)
	root.Active = false
	root.Parent = parent
	scope:add(root)

	local pieces: { [string]: Piece } = {}
	local frames: { [string]: GuiObject } = {}
	local values: { [string]: number } = {}
	local entries: { [string]: MixPanelLayout.Entry } = {}
	local lit: { [string]: boolean } = {}
	-- pieces render() shows and hides (a notice in its time); layout keeps them as render left them, hidden until it shows one
	local hidden: { [string]: boolean } = {}
	for _, id in Deck.Ids do
		hidden[MixPanelNames.deck(id, DeckPart.Notice)] = true
	end
	local focused: string? = nil
	local scale = 1
	local warned: { [string]: boolean } = {}
	local ringRole = HudText.RingRole
	local unavailable: { [string]: boolean } = {} -- a jog on a deck another player holds (a B2B partner's)
	local held: { [string]: boolean } = {} -- a pad pressed now (view.holdPad)
	local longPress: { [string]: boolean } = {} -- the press is a touch, whose long press clears
	local padInfo: { [string]: PadInfo } = {} -- each pad's cue and its deck's play, at the last render
	local padRole: { [string]: string } = {} -- each pad's text role, from its look
	local mode = Mode.Full
	local me = Players.LocalPlayer.UserId
	local jogLook = MixPanelJog.look()
	local flashUntil: { [string]: number } = {}
	local seenRefusal: { [string]: number } = {}

	local function warnOnce(reason: string)
		if not warned[reason] then
			warned[reason] = true
			warn(`{MODULE}: {reason}`)
		end
	end

	-- A button's face, ring and words from its role and state (MixPanelInk over Kit.Display's button roles); a knob's dial
	-- and a jog take a ring role. The focus never changes them: it is the outline outside (MixPanelFocus).
	local function paintRing(name: string)
		local piece = pieces[name]
		local entry = entries[name]
		if piece == nil or piece.ring == nil or entry == nil then
			return
		end
		local ring = piece.ring :: UIStroke
		if entry.kind ~= Kind.Button then
			local role = if unavailable[name] == true
				then ringRole.Disabled
				elseif lit[name] == true then ringRole.Lit
				else ringRole.Rest
			HudText.ringRole(ring, role)
			return
		end
		local look = MixPanelInk.button(entry.role, {
			lit = lit[name] == true,
			unavailable = unavailable[name] == true,
			held = held[name] == true,
		})
		local button = piece.frame :: TextButton
		ring.Enabled = look.ring
		local textRole = look.text
		if look.buttonRole ~= nil then
			textRole =
				HudChips.dress(button, ring, look.buttonRole :: HudNames.ButtonRole, look.state :: HudNames.State)
		else
			button.BackgroundTransparency = CLEAR
		end
		if look.tint then
			button.BackgroundColor3 = HudLook.color(Name.Led)
			button.BackgroundTransparency = HudLook.number(Name.SelectedFillTransparency)
		end
		if textRole ~= nil then
			HudText.role(button, textRole)
			if piece.pad ~= nil then
				padRole[name] = textRole
			end
		end
	end

	local function setLit(name: string, on: boolean)
		if lit[name] ~= on then
			lit[name] = on
			paintRing(name)
		end
	end

	-- a pad's words and clear line (MixPanelInk.pad) from its last rendered cue and the press on it
	local function renderPad(name: string)
		local piece, info = pieces[name], padInfo[name]
		if piece == nil or piece.pad == nil or info == nil then
			return
		end
		local words = MixPanelInk.pad(info.index, info.cue, {
			full = mode == Mode.Full,
			playing = info.playing,
			held = held[name] == true,
			longPress = longPress[name] == true,
		})
		MixPanelPads.render(piece.pad, words, padRole[name] or HudText.Role.Secondary)
	end

	-- the focus outline round the focused piece (a knob's dial), in its role's Focus colour; a jog shows its half's ring
	local function paintFocus(name: string, on: boolean)
		local piece, entry = pieces[name], entries[name]
		if piece == nil or entry == nil or entry.kind == Kind.Jog then
			return
		end
		if not on then
			MixPanelFocus.hide(piece.focus)
			return
		end
		local host: GuiObject = piece.frame
		if entry.kind == Kind.Knob then
			host = piece.frame:FindFirstChild(PIECE_CHILD.Dial) :: Frame
		end
		local look = MixPanelInk.button(entry.role, { lit = false, unavailable = false, held = false })
		local colour = if look.buttonRole ~= nil
			then HudLook.role(look.buttonRole :: HudNames.ButtonRole).focus
			else HudLook.color(Name.Led)
		piece.focus = MixPanelFocus.show(
			host,
			piece.focus,
			colour,
			scale,
			MixPanelPieces.corner(name, entry.kind, radii(), scale)
		)
	end

	local function makeKnob(entry: MixPanelLayout.Entry): Piece
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = CLEAR
		frame.Active = true
		local dial = Instance.new("Frame")
		glass(dial)
		HudLook.corner(dial)
		local ring = HudText.ring(dial, ringRole.Rest)
		local mark = Instance.new("Frame")
		mark.BackgroundColor3 = HudLook.color(Name.Led)
		mark.BorderSizePixel = 0
		mark.AnchorPoint = Vector2.new(HALF, 1)
		mark.Parent = dial
		-- the centre-click mark over the dial (an EQ or filter knob's; MixPanelInk.knob), shown by showValue
		local click = Instance.new("Frame")
		click.BackgroundColor3 = HudLook.color(Name.Led)
		click.BorderSizePixel = 0
		click.AnchorPoint = Vector2.new(HALF, 0)
		click.Visible = false
		click.Parent = dial
		dial.Name = PIECE_CHILD.Dial
		dial.Parent = frame
		local label = HudText.new(
			"TextLabel",
			frame,
			{ text = entry.text, size = HudText.Size.Label, role = HudText.Role.Secondary }
		)
		label.TextXAlignment = Enum.TextXAlignment.Center
		return { frame = frame, ring = ring, mark = mark :: Frame, label = label, click = click }
	end

	local function makeFader(): Piece
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = CLEAR
		frame.Active = true
		-- the Main board's fader: a slider rail (its fill and border) with a glass cap ringed in Led riding on it
		local rail = Instance.new("Frame")
		rail.BackgroundColor3 = HudLook.color(Name.Led)
		rail.BackgroundTransparency = HudLook.number(Name.RailFillTransparency)
		rail.BorderSizePixel = 0
		HudLook.corner(rail)
		HudLook.stroke(
			rail,
			HudLook.color(Name.Led),
			HudLook.number(Name.RailBorderTransparency),
			HudLook.number(Name.Hairline)
		)
		rail.Name = PIECE_CHILD.Rail
		rail.Parent = frame
		local handle = Instance.new("Frame")
		glass(handle)
		local corner = HudLook.corner(handle)
		HudText.ring(handle, ringRole.Lit)
		handle.Name = PIECE_CHILD.Handle
		handle.Parent = frame
		handle.ZIndex = HANDLE_LAYER
		-- the centre mark across the rail (MixPanelPieces.centreMark), under the handle
		local centre = Instance.new("Frame")
		centre.BackgroundColor3 = HudLook.color(Name.Led)
		centre.BackgroundTransparency = HudLook.number(Name.RingTransparency)
		centre.BorderSizePixel = 0
		centre.AnchorPoint = Vector2.new(HALF, HALF)
		centre.Position = UDim2.fromScale(HALF, HALF)
		centre.Visible = false
		centre.Parent = frame
		return { frame = frame, handle = handle, rail = rail, corner = corner, centre = centre }
	end

	local function makeMeter(entry: MixPanelLayout.Entry): Piece
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = CLEAR
		local cells = entry.cells
		if cells == nil then
			warnOnce("a meter was laid out with no cell count")
			cells = 0
		end
		for index = 1, cells :: number do
			local cell = Instance.new("Frame")
			cell.Name = tostring(index)
			cell.BorderSizePixel = 0
			cell.BackgroundColor3 = HudLook.color(Name.Led)
			cell.BackgroundTransparency = CLEAR
			cell.Parent = frame
		end
		return { frame = frame }
	end

	-- A track well: Led at TrackFillTransparency in a Hairline TrackBorder line (a lane, the phase meter, the tab track).
	local function well(frame: Frame, name: string, kind: string): UICorner
		frame.BackgroundColor3 = HudLook.color(Name.Led)
		frame.BackgroundTransparency = HudLook.number(Name.TrackFillTransparency)
		HudLook.stroke(
			frame,
			HudLook.color(Name.Led),
			HudLook.number(Name.TrackBorderTransparency),
			HudLook.number(Name.Hairline)
		)
		return HudLook.corner(frame, MixPanelPieces.corner(name, kind, radii(), 1))
	end

	-- A waveform lane or the phase meter sits in a faint track well (the Main board); the overview has no plate. Their
	-- contents are MixWave's.
	local function makeGraphic(name: string, entry: MixPanelLayout.Entry): Piece
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = CLEAR
		frame.BorderSizePixel = 0
		frame.ClipsDescendants = true
		if MixPanelPieces.surface(name, entry.kind) == Surface.Well then
			return { frame = frame, corner = well(frame, name, entry.kind) }
		end
		return { frame = frame }
	end

	local function makeButton(name: string, entry: MixPanelLayout.Entry): Piece
		local button = HudText.new("TextButton", nil, { text = entry.text, size = HudText.Size.Label })
		glass(button)
		HudLook.corner(button)
		local piece: Piece = { frame = button, ring = HudText.ring(button, ringRole.Rest) }
		if entry.role == Role.Pad then
			piece.pad = MixPanelPads.new(button)
		end
		if name == Element.DecksDisc then
			local icon = HudIcons.new(button, HudIcons.Name.note)
			icon.AnchorPoint = Vector2.new(HALF, HALF)
			icon.Position = UDim2.fromScale(HALF, HALF)
		end
		return piece
	end

	local function makePiece(name: string, entry: MixPanelLayout.Entry): Piece
		local k = entry.kind
		if k == Kind.Knob then
			return makeKnob(entry)
		elseif k == Kind.Fader then
			return makeFader()
		elseif k == Kind.Meter then
			return makeMeter(entry)
		elseif k == Kind.Graphic then
			return makeGraphic(name, entry)
		elseif k == Kind.Button then
			return makeButton(name, entry)
		elseif k == Kind.Jog then
			local jog = MixPanelJog.new(scope, function(): boolean
				return root.Visible
			end)
			return { frame = jog.frame, ring = jog.ring, jog = jog }
		elseif k == Kind.Text then
			-- one row: a long title is cut at its own field's end, never run into the next field
			local label = HudText.new("TextLabel", nil, {
				text = entry.text,
				size = if entry.tone == Tone.Value then HudText.Size.Chip else HudText.Size.Label,
				role = if entry.tone == Tone.Label then HudText.Role.Secondary else HudText.Role.Primary,
			})
			label.TextXAlignment = ALIGN[entry.align or Align.Left]
			label.TextTruncate = Enum.TextTruncate.AtEnd
			label.ClipsDescendants = true
			return { frame = label, label = label }
		end
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = CLEAR
		frame.BorderSizePixel = 0
		local look = MixPanelPieces.surface(name, k)
		if look == Surface.Well then
			return { frame = frame, corner = well(frame, name, k) }
		end
		if look == Surface.Panel or look == Surface.Solid then
			HudText.plate(frame, if look == Surface.Panel then HudText.PlateRole.Panel else HudText.PlateRole.Solid)
			local corner = HudLook.corner(frame, MixPanelPieces.corner(name, k, radii(), 1))
			if entry.text ~= nil then
				local label = HudText.new("TextLabel", frame, { text = entry.text, size = HudText.Size.Label })
				label.Size = UDim2.fromScale(1, 1)
				label.TextTruncate = Enum.TextTruncate.AtEnd
				return { frame = frame, label = label, corner = corner }
			end
			return { frame = frame, corner = corner }
		end
		return { frame = frame }
	end

	local function ensure(name: string, entry: MixPanelLayout.Entry): Piece
		local piece = pieces[name]
		if piece == nil then
			piece = makePiece(name, entry)
			piece.frame.Name = name
			piece.frame.Parent = root
			pieces[name] = piece
			frames[name] = piece.frame
			onCreate(name, piece.frame, entry)
		end
		return piece
	end

	-- The dial and its label from MixPanelPieces.knob: the label under the dial, or beside it when the rect is one row.
	local function arrangeKnob(piece: Piece, r: MixPanelLayout.Rect)
		local unit = HudLook.number(Name.Unit) * scale
		local parts = MixPanelPieces.knob({ w = r.w, h = r.h }, {
			dial = MixConfig.Input.TouchTarget * scale,
			labelRow = (HudLook.number(HudText.Size.Label .. SIZE_SUFFIX) + 2 * HudLook.number(Name.Unit)) * scale,
			gap = HudLook.number(Name.RowGap) * scale,
		})
		local dial = piece.frame:FindFirstChild(PIECE_CHILD.Dial) :: Frame
		rect(dial, parts.dial)
		local mark = piece.mark :: Frame
		mark.Size = UDim2.fromOffset(MixPanelClientConfig.Look.MarkUnits * unit, parts.dial.w / 2 - unit)
		mark.Position = UDim2.fromScale(HALF, HALF)
		local look, click = MixPanelClientConfig.Look, piece.click
		if click ~= nil then
			click.Size = UDim2.fromOffset(look.KnobClickWidth * scale, look.KnobClickHeight * scale)
			click.Position = UDim2.new(HALF, 0, 0, -look.KnobClickRise * scale)
		end
		local label = piece.label :: TextLabel
		rect(label, parts.label)
		label.TextXAlignment = if parts.beside then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
		HudText.scale(label, scale)
	end

	local function arrangeFader(name: string, piece: Piece, r: MixPanelLayout.Rect)
		rect(piece.rail :: Frame, MixPanelPieces.rail({ w = r.w, h = r.h }, HudLook.number(Name.RailHeight) * scale))
		local _, radius = handleLook(name, mode)
		if piece.corner ~= nil then
			piece.corner.CornerRadius = UDim.new(0, radius * scale)
		end
		local centre, length = piece.centre, MixPanelPieces.centreMark(name, mode)
		if centre ~= nil then
			centre.Visible = length ~= nil
			if length ~= nil then
				local thick = HudLook.number(Name.RingWidth) * scale
				centre.Size = if r.w > r.h
					then UDim2.fromOffset(thick, length * scale)
					else UDim2.fromOffset(length * scale, thick)
			end
		end
	end

	-- a tempo fader's centre mark lit while its readout reads 0.0% (MixPanelInk.tempoCentred), at the resting ring's
	-- strength otherwise
	local function setCentred(name: string, centred: boolean)
		local piece = pieces[name]
		if piece ~= nil and piece.centre ~= nil then
			piece.centre.BackgroundTransparency =
				HudLook.number(if centred then Name.RingLitTransparency else Name.RingTransparency)
		end
	end

	local function arrangeMeter(piece: Piece, r: MixPanelLayout.Rect, entry: MixPanelLayout.Entry)
		local count = entry.cells or 0
		if count == 0 then
			return
		end
		local gap = HudLook.number(Name.Hairline)
		local cellH = (r.h - (count - 1) * gap) / count
		for index = 1, count do
			local cell = piece.frame:FindFirstChild(tostring(index)) :: Frame
			cell.Size = UDim2.fromOffset(r.w, cellH)
			cell.Position = UDim2.fromOffset(0, r.h - index * cellH - (index - 1) * gap)
		end
	end

	local function showValue(name: string)
		local piece, entry = pieces[name], entries[name]
		if piece == nil or entry == nil then
			return
		end
		local v = values[name]
		if v == nil then
			v = MixPanelPieces.defaultValue(name) -- before the state gives one: the control's own default, never 0
		end
		if entry.kind == Kind.Knob and piece.mark ~= nil then
			local sweep = MixPanelClientConfig.Look.KnobSweepDegrees
			local dial = piece.frame:FindFirstChild(PIECE_CHILD.Dial) :: Frame
			local mark = piece.mark :: Frame
			mark.Rotation = (v - HALF) * sweep
			dial.Rotation = 0
			-- the ring lit off centre, the centre-click mark lit at centre (MixPanelInk.knob)
			local knob = MixPanelInk.knob(name, v)
			setLit(name, knob.ring == MixPanelInk.State.Lit)
			local click = piece.click
			if click ~= nil then
				click.Visible = knob.click ~= nil
				click.BackgroundTransparency = HudLook.number(
					if knob.click == true then Name.RingLitTransparency else Name.RingDisabledTransparency
				)
			end
		elseif entry.kind == Kind.Fader and piece.handle ~= nil then
			-- from the handle's computed thickness, not its AbsoluteSize (0 until the GUI has laid it out)
			local along = handleLook(name, mode)
			local thickness = along * scale
			rect(piece.handle :: Frame, MixPanelPieces.handle({ w = entry.rect.w, h = entry.rect.h }, v, thickness))
		end
	end

	local function layout(result: MixPanelLayout.Result)
		scale = result.scale
		mode = result.mode
		root.Visible = result.open
		for name, piece in pieces do
			if result.elements[name] == nil then
				piece.frame.Visible = false
				entries[name] = nil -- dropped: render() must not show it again
			end
		end
		local panelRadii = radii()
		for index, name in result.order do
			local entry = result.elements[name]
			if entry.kind == Kind.Region then
				continue -- kept clear for another system (the chat window), never drawn
			end
			local piece = ensure(name, entry)
			entries[name] = entry
			piece.frame.Visible = hidden[name] ~= true
			piece.frame.ZIndex = index
			rect(piece.frame, entry.rect)
			local radius = MixPanelPieces.corner(name, entry.kind, panelRadii, scale)
			if piece.corner ~= nil and radius ~= nil then
				piece.corner.CornerRadius = UDim.new(0, radius)
			end
			if entry.kind == Kind.Knob then
				arrangeKnob(piece, entry.rect)
			elseif entry.kind == Kind.Fader then
				arrangeFader(name, piece, entry.rect)
			elseif entry.kind == Kind.Meter then
				arrangeMeter(piece, entry.rect, entry)
			elseif piece.jog ~= nil then
				piece.jog.layout(entry.rect.w, scale)
			elseif piece.label ~= nil then
				HudText.scale(piece.label, scale)
			end
			if entry.kind == Kind.Button then
				HudText.scale(piece.frame, scale)
			end
			if piece.pad ~= nil then
				MixPanelPads.layout(piece.pad, scale)
			end
			paintRing(name)
			if focused == name then
				paintFocus(name, true) -- the gap follows the scale
			end
			showValue(name)
		end
	end

	local function setText(name: string, text: string)
		local piece = pieces[name]
		if piece ~= nil and piece.label ~= nil then
			HudText.text(piece.label, text)
		end
	end

	local function setVisible(name: string, shown: boolean)
		hidden[name] = not shown
		local piece = pieces[name]
		if piece ~= nil and entries[name] ~= nil and piece.frame.Visible ~= shown then
			piece.frame.Visible = shown
		end
	end

	local function channelValue(channel: MixState.ChannelState, part: string): number?
		if part == ChannelPart.High then
			return channel.high
		elseif part == ChannelPart.Mid then
			return channel.mid
		elseif part == ChannelPart.Low then
			return channel.low
		elseif part == ChannelPart.Filter then
			return channel.filter
		elseif part == ChannelPart.Fader then
			return channel.fader
		end
		return nil
	end

	local function setPublished(name: string, published: number, now: number, extras: Extras)
		local v = extras.held(name, published, now)
		if values[name] ~= v then
			values[name] = v
			showValue(name)
		end
	end

	-- a deck's jog: lit on air, the MixJogRules face of its state; unavailable on a deck another player holds
	local function renderJog(id: string, deck: MixState.DeckState, pos: number, duration: number?, onAir: boolean)
		local name = MixPanelNames.deck(id, DeckPart.Jog)
		local piece = pieces[name]
		if piece == nil or piece.jog == nil then
			return
		end
		local owned = deck.owner == me
		if unavailable[name] ~= not owned then
			unavailable[name] = not owned
			paintRing(name)
		end
		setLit(name, owned and onAir)
		local face = MixJogRules.face({
			deck = id,
			owned = owned,
			loaded = deck.track ~= MixNames.Encoding.NoTrack,
			position = pos,
			duration = duration,
			cue = deck.cue,
			nudge = deck.nudge,
		}, jogLook)
		piece.jog.render(face, { deck = deck, duration = duration })
	end

	-- the air tag: a pill (a ring round its words, fully round) lit on air, at rest otherwise, none without a word
	local function renderAir(name: string, word: string, onAir: boolean)
		local piece = pieces[name]
		if piece == nil or piece.label == nil then
			return
		end
		local label = piece.label :: TextLabel
		if piece.ring == nil then
			piece.ring = HudText.ring(label, ringRole.Rest)
			HudLook.corner(label)
		end
		setText(name, word)
		local look = MixPanelInk.air(word, onAir)
		local ring = piece.ring :: UIStroke
		ring.Enabled = look.ring ~= nil
		setLit(name, look.ring == MixPanelInk.State.Lit)
		HudText.role(label, look.text)
	end

	-- louder: the server's held louder deck (MixState.louder), which ON AIR follows
	local function renderDeck(id: string, now: number, extras: Extras, deck: MixState.DeckState, louder: string?)
		local deckName = if id == Deck.A then Words.DeckA else Words.DeckB
		setText(MixPanelNames.deck(id, DeckPart.Name), deckName)
		local flags = extras.flags[id]
		local analysis = if deck.track ~= MixNames.Encoding.NoTrack then extras.tracks[deck.track] else nil
		local title = extras.titles[deck.track]
		setText(MixPanelNames.deck(id, DeckPart.TrackRow), if title ~= nil then title else "")
		local bpm = if analysis ~= nil
			then MixPanelInputRules.readoutBpm(analysis.beats, deck.tempo, deck.nudge)
			else nil
		local fmt = MixPanelClientConfig.Format
		local bpmValue = if bpm ~= nil then string.format(fmt.Bpm, bpm) else MixPanelNames.Text.EmptyReadout
		setText(MixPanelNames.deck(id, DeckPart.Bpm), bpmValue)
		setText(MixPanelNames.deck(id, DeckPart.Tempo), string.format(fmt.Tempo, deck.tempo * 100))
		local duration = if analysis ~= nil then analysis.duration else nil
		local pos = DeckMath.position(deck, now, duration)
		local timeText = clock(pos)
		if duration ~= nil then
			timeText ..= ` / -{clock(math.max(0, duration - pos))}`
		end
		setText(MixPanelNames.deck(id, DeckPart.Time), timeText)
		local load = extras.loads[id]
		local air: MixPanelAir.Input = {
			deck = id,
			rated = extras.rated[id],
			nextDj = flags ~= nil and flags.nextDj,
			load = load,
			levels = extras.levels,
			louder = louder,
		}
		local onAir = MixPanelAir.onAir(air)
		renderAir(MixPanelNames.deck(id, DeckPart.Air), MixPanelAir.word(air), onAir)
		renderJog(id, deck, pos, duration, onAir)
		local notice = MixPanelNames.deck(id, DeckPart.Notice)
		local noticeWord = MixPanelAir.notice(load, flags ~= nil and flags.loadAgainUntil > now)
		if noticeWord ~= nil then
			setText(notice, noticeWord)
		end
		setVisible(notice, noticeWord ~= nil and pieces[notice] ~= nil)
		if flags ~= nil and flags.syncRefusedAt ~= seenRefusal[id] then
			if seenRefusal[id] ~= nil and flags.syncRefusedAt > 0 then
				flashUntil[id] = now + MixPanelClientConfig.Look.FlashSeconds
			end
			seenRefusal[id] = flags.syncRefusedAt
		end
		local bpmPiece = pieces[MixPanelNames.deck(id, DeckPart.Bpm)]
		if bpmPiece ~= nil and bpmPiece.label ~= nil then
			local flashing = (flashUntil[id] or 0) > now
			HudText.role(bpmPiece.label, if flashing then HudText.Role.Inverted else HudText.Role.Primary)
		end
		setLit(MixPanelNames.deck(id, DeckPart.Play), deck.playing and not deck.preview)
		setLit(MixPanelNames.deck(id, DeckPart.Cue), deck.preview)
		local loopBeats = if analysis ~= nil then DeckMath.loopCount(deck.loop, analysis.beats) else nil
		setLit(MixPanelNames.deck(id, DeckPart.Loop4), loopBeats == MixConfig.Loop.Short)
		setLit(MixPanelNames.deck(id, DeckPart.Loop8), loopBeats == MixConfig.Loop.Long)
		for index, part in MixPanelNames.PadParts do
			local name = MixPanelNames.deck(id, part)
			setLit(name, deck.hotCues[index] ~= nil)
			padInfo[name] = { index = index, cue = deck.hotCues[index], playing = deck.playing }
			renderPad(name)
		end
		setLit(MixPanelNames.channel(id, ChannelPart.Headphone), extras.phonesOn[id] == true)
	end

	local function render(state: MixState.MixState?, now: number, extras: Extras)
		if state == nil then
			return
		end
		for _, id in Deck.Ids do
			renderDeck(id, now, extras, state.decks[id], state.louder)
			local channel = state.channels[id]
			for _, part in MixPanelInputRules.listOf(MixPanelNames.ChannelPart) do
				local v = channelValue(channel, part)
				if v ~= nil then
					setPublished(MixPanelNames.channel(id, part), v, now, extras)
				end
			end
			setCentred(MixPanelNames.deck(id, DeckPart.TempoFader), MixPanelInk.tempoCentred(state.decks[id].tempo))
			setPublished(
				MixPanelNames.deck(id, DeckPart.TempoFader),
				MixPanelInputRules.faderFromTempo(state.decks[id].tempo),
				now,
				extras
			)
		end
		setPublished(Element.Crossfader, state.crossfader, now, extras)
		if extras.title ~= nil then
			setText(Element.Title, extras.title)
		end
		local song = extras.song
		setText(Element.Song, if song ~= nil then song else MixPanelNames.Text.EmptyReadout)
		local cap = extras.cap
		if cap ~= nil then
			setText(Element.Cap, cap)
		end
		setVisible(Element.Cap, cap ~= nil)
		setVisible(Element.CapLabel, cap ~= nil)
	end

	local function holdPad(name: string, on: boolean, touch: boolean)
		held[name] = if on then true else nil
		longPress[name] = if on and touch then true else nil
		paintRing(name)
		renderPad(name)
	end

	local function setValue(name: string, v: number)
		values[name] = v
		showValue(name)
	end

	local function setFocus(name: string?, side: MixJogRules.Side?)
		local before = focused
		focused = name
		if before ~= nil then
			paintFocus(before, false)
			local jog = if pieces[before] ~= nil then pieces[before].jog else nil
			if jog ~= nil then
				jog.focus(nil)
			end
		end
		local jog = if name ~= nil and pieces[name] ~= nil then pieces[name].jog else nil
		if jog ~= nil then
			jog.focus(if side ~= nil then side else MixJogRules.Side.Minus)
		end
		if name ~= nil then
			paintFocus(name, true)
		end
	end

	local function slots(ledDim: number?): Slots
		local out: Slots = { decks = {}, phaseMeter = nil, phaseReadout = nil }
		for _, id in Deck.Ids do
			local cells: { Frame } = {}
			local meter = pieces[MixPanelNames.channel(id, ChannelPart.Meter)]
			local count = if entries[MixPanelNames.channel(id, ChannelPart.Meter)] ~= nil
				then entries[MixPanelNames.channel(id, ChannelPart.Meter)].cells
				else nil
			if meter ~= nil and count ~= nil then
				for index = 1, count do
					local cell = meter.frame:FindFirstChild(tostring(index))
					if cell ~= nil and cell:IsA("Frame") then
						-- only a cell nothing has drawn yet: a later call must not undo the cells MixWave lit
						if ledDim ~= nil and cell.BackgroundTransparency == CLEAR then
							cell.BackgroundTransparency = ledDim
						end
						table.insert(cells, cell)
					end
				end
			end
			local wave = pieces[MixPanelNames.deck(id, DeckPart.Waveform)]
			local over = pieces[MixPanelNames.deck(id, DeckPart.Overview)]
			out.decks[id] = {
				waveform = if wave ~= nil then wave.frame :: Frame else nil,
				overview = if over ~= nil then over.frame :: Frame else nil,
				cells = cells,
			}
		end
		local phase = pieces[Element.PhaseMeter]
		local readout = pieces[Element.PhaseReadout]
		out.phaseMeter = if phase ~= nil then phase.frame :: Frame else nil
		out.phaseReadout = if readout ~= nil and readout.label ~= nil then readout.label else nil
		return out
	end

	return {
		frames = frames,
		layout = layout,
		render = render,
		value = function(name: string): number
			local v = values[name]
			if v == nil then
				return MixPanelPieces.defaultValue(name)
			end
			return v
		end,
		setValue = setValue,
		setFocus = setFocus,
		holdPad = holdPad,
		slots = slots,
		destroy = function()
			root:Destroy()
		end,
	}
end

MixPanelView.new = newView

return MixPanelView
