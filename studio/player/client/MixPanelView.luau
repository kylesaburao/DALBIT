--!strict
-- MixPanelView: draws the hall player DJ panel from MixPanelLayout's result and keeps it on the DJ's merged state
-- (MixEngine.state; brief 61 items 89 to 93 and 114 to 132; the boards in docs/detail-notes/61/dj-ui/). Roblox glue; the
-- arithmetic is MixPanelLayout and MixPanelInputRules, every look value Kit.Display's through HudLook and every text HudText's.
--   MixPanelView.display() -> Display          the layout's Kit.Display values (HudLook)
--   MixPanelView.rowWidth(tone?, words) -> number   the width at scale 1 a text row of that tone needs for `words` (as
--                                               shown) to show whole at any panel scale (MixPanelMake.RowText.width at
--                                               Kit.Display's tier sizes): the layout's measure for the header's title
--   MixPanelView.new(parent, scope, onCreate) -> View
--     view.layout(result)         places every element by its rect and role: frames are made once per element name, kept
--                                 (hidden when the layout drops them) and moved on each call; text sizes and corners follow
--                                 result.scale (MixPanelPieces: the panel's corners Kit.Display.CornerRadius, buttons round);
--                                 a Region is never drawn; each text row's words fit its rect (MixPanelMake.RowText: a
--                                 tier down, then cut to whole words before "...", never wrapped or engine-truncated, the
--                                 row's role kept); a knob's words are the layout's each time (HEADPHONE LEVEL or LEVEL by the
--                                 column), and an element the layout marks covered (under an open LOAD list) is hidden. Idempotent: a piece render() hid stays hidden, cells keep their state
--     view.build(result)          view.layout of an open result with the panel kept hidden: every piece made and placed
--                                 before the panel first opens, so the Panel frame has its real size when it first shows
--     view.render(state, now, extras)  puts the merged state and the flags on the frames: knob and fader values, hot cue
--                                 pads lit, the PLAY and PHONES lit states, the deck name
--                                 rows (BPM, TEMPO, time, track title, air tag (MixAirRule: playing, fader up, crossfader through); each row's words fitted as in layout),
--                                 each deck's LOOP words and lit state, SIZE value, QUANTIZE and BRAKE, KEY and TOOLS lit states (extras.grid and extras.tools: MixPanelPage), a button's words after a layout (setText's, else the layout's),
--                                 LOAD AGAIN TO REPLACE while the flag's time is ahead, the SYNC flash, the header's SONG and TURN CAP (hidden without a cap), a deck holder's line notice tag (extras.lineNotice; every element it lies over
--                                 hides while it shows, MixPanelHeader.covered, and comes back when it ends), the rating word, each jog (MixPanelJog: its ring lit on air,
--                                 MixPanelAir.onAir; unavailable on a deck another player holds). extras: Extras
--     view.frames[name]           the GuiObject of an element; onCreate(name, frame, entry) is called once as each is made
--     view.value(name)            the value shown on a knob or fader (0..1); before the state gives one, its default
--                                 (MixPanelPieces.defaultValue)
--     view.setValue(name, v)      a knob or fader's shown value (the DJ's drag)
--     view.setGhost(name, v?)     a knob's ghost stem (its mark's look, dimmed) pointing at value v, or hidden for nil
--     view.dial(name) -> Frame?   a knob's dial frame (its centre and radius are where a pointer aims)
--     view.holdPad(name, on, touch)  a hot cue pad or HYPE pressed or let go (MixPanelInput): a held recall and HYPE are
--                                 tinted (MixPanelInk.button), and a touch
--                                 long press that would clear runs the pad's clear line (MixPanelPads)
--     view.setFocus(name?, side?) the gamepad focus outline (MixPanelFocus); on a jog, side (MixJogRules.Side) is the
--                                 focused half's ring. Buttons are inked by MixPanelInk through HudChips.dress (a tab by
--                                 its own look: no ring, the selected one tinted)
--     view.setAccess(available)   the controls the player may use (MixPanelAccess.available, bound by the client): an
--                                 interactive element it refuses shows unavailable (a button in its role's Unavailable
--                                 look, MixPanelInk; a knob's or jog's ring Disabled, a knob's words and a fader's handle
--                                 ring Disabled); repainted at once and on each layout
--     view.slots(ledDim) -> Slots the Frames and labels MixWave draws into: per deck its wave strip lane, overview, tag and
--                                 phrase count labels and the meter's cells (bottom up), the phase meter and its readout, and
--                                 strip(): whether the layout is the full panel and its scale. The pieces persist across layouts
--     view.destroy()
-- Each piece is made once by MixPanelMake (a two-line button's inside is MixPanelStack's). Slot Frames are never recreated, so a mounted MixWave keeps its Frames when the
-- layout changes.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelView. Mirror of studio/player/client/MixPanelView.luau.
local Players = game:GetService("Players")

local HudLook = require("./HudLook")
local HudText = require("./HudText")
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local MixPanelFocus = require("./MixPanelFocus")
local MixPanelMake = require("./MixPanelMake")
local MixPanelPads = require("./MixPanelPads")
local MixPanelStack = require("./MixPanelStack")
local MixPanelJog = require("./MixPanelJog")
local DeckMath = require("../DalbitMix/DeckMath")
local MixAirRule = require("../DalbitMix/MixAirRule")
local MixConfig = require("../DalbitMix/MixConfig")
local MixJogRules = require("../DalbitMix/MixJogRules")
local MixPanelAir = require("../DalbitMix/MixPanelAir")
local MixPanelDeckView = require("../DalbitMix/MixPanelDeckView")
local MixPanelHeader = require("../DalbitMix/MixPanelHeader")
local MixGridRules = require("../DalbitMix/MixGridRules")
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
local Kind, Mode = MixPanelNames.Kind, MixPanelNames.Mode
local Deck, Words = MixNames.Deck, MixNames.Words
local Name = HudLook.Name
local MODULE = "MixPanelView"
local SIZE_SUFFIX = "TextSize" -- Kit.Display's <size>TextSize, the way HudText names a text size
local PIECE_CHILD = MixPanelMake.Child
local CLEAR = 1
local JUMP_PARTS = table.freeze({ DeckPart.JumpBack, DeckPart.JumpFwd })
local HALF = 0.5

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
	loads: { [string]: string? }, -- each deck's MixNames.LoadStatus from MixEngine, by deck id
	deckWords: { [string]: string }?, -- each deck's name row (MixPanelAccess.deckWord: DECK B JOON), by deck id
	grid: { [string]: MixGridRules.Settings }?, -- each deck's shared size and QUANTIZE (MixPanelPage), by deck id
	tools: { [string]: boolean }?, -- each deck whose TOOLS page is open (MixPanelPage), by deck id
	lineNotice: string?, -- a deck holder's line notice (MixPanelHeader.lineNotice): the header's tag; nil hides it
}
export type View = {
	frames: { [string]: GuiObject },
	layout: (MixPanelLayout.Result) -> (),
	build: (MixPanelLayout.Result) -> (),
	render: (MixState.MixState?, number, Extras) -> (),
	value: (string) -> number,
	setValue: (string, number) -> (),
	setGhost: (string, number?) -> (),
	dial: (string) -> Frame?,
	setFocus: (string?, MixJogRules.Side?) -> (),
	holdPad: (string, boolean, boolean) -> (),
	setAccess: ((string) -> boolean) -> (),
	slots: (number?) -> Slots,
	destroy: () -> (),
}
export type Slots = {
	decks: { [string]: { lane: Frame?, overview: Frame?, tag: TextLabel?, count: TextLabel?, cells: { Frame } } },
	phaseMeter: Frame?,
	phaseReadout: TextLabel?,
	strip: () -> (boolean, number),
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
		TargetSpacing = HudLook.number(Name.TargetSpacing),
		Hairline = HudLook.number(Name.Hairline),
		TextAdvanceEstimate = HudLook.number(Name.TextAdvanceEstimate),
		ReferenceHeight = HudLook.number(Name.ReferenceHeight),
		MaxScale = HudLook.number(Name.MaxScale),
		Led = HudLook.color(Name.Led),
	}
end

-- a knob's stem turns (v - the centre) x the sweep from the top: the mark and its ghost share it
local function swingRotation(v: number): number
	return (v - HALF) * MixPanelClientConfig.Look.KnobSweepDegrees
end

local function clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format(Words.Clock, whole // 60, whole % 60)
end

local function rect(frame: GuiObject, r: MixPanelLayout.Rect)
	frame.Position = UDim2.fromOffset(r.x, r.y)
	frame.Size = UDim2.fromOffset(r.w, r.h)
end

-- A fader handle's length along its travel and its corners at scale 1 in a mode: a cap (the boards), not a pill.
local function handleLook(name: string, mode: string): (number, number)
	return MixPanelPieces.handleLook(name, mode, HudLook.number(Name.Unit))
end

local radii = MixPanelMake.radii

type Piece = MixPanelMake.Piece
type PadInfo = { index: number, cue: number?, playing: boolean }
-- what a text row last showed: its words as given, its rect's width and the panel's scale (a row fits again on a change)
type RowFit = { words: string, width: number, scale: number }

local ROW_TEXT = MixPanelMake.RowText

-- a text tier's px at scale 1: Kit.Display's Tier<Name>Size, a text size name, and its <size>TextSize
local function tierPx(tier: HudNames.Tier): number
	return HudLook.number(HudLook.tier(tier).size .. SIZE_SUFFIX)
end

function MixPanelView.rowWidth(tone: string?, words: string): number
	return ROW_TEXT.width(tone, words, tierPx)
end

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
	local rowWords: { [string]: string } = {} -- each text row's words as last given (setText), before the fit
	local rowFits: { [string]: RowFit } = {} -- each text row's last fit, dropped when its label is made again
	for _, id in Deck.Ids do
		hidden[MixPanelNames.deck(id, DeckPart.Notice)] = true
	end
	hidden[Element.LineNotice] = true
	local focused: string? = nil
	local scale = 1
	local warned: { [string]: boolean } = {}
	local ringRole = HudText.RingRole
	local unavailable: { [string]: boolean } = {} -- a jog on a deck another player holds (a B2B partner's); a jump arrow at its track's end
	local held: { [string]: boolean } = {} -- a pad pressed now (view.holdPad)
	local longPress: { [string]: boolean } = {} -- the press is a touch, whose long press clears
	local padInfo: { [string]: PadInfo } = {} -- each pad's cue and its deck's play, at the last render
	local padRole: { [string]: string } = {} -- each pad's text role, from its look
	local mode = Mode.Full
	local me = Players.LocalPlayer.UserId
	local jogLook = MixPanelJog.look()
	local flashUntil: { [string]: number } = {}
	local seenRefusal: { [string]: number } = {}
	local access: (string) -> boolean = function(_name: string): boolean
		return true
	end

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
		local off = unavailable[name] == true or (entry.interactive and not access(name))
		if entry.kind ~= Kind.Button then
			local role = if off then ringRole.Disabled elseif lit[name] == true then ringRole.Lit else ringRole.Rest
			HudText.ringRole(ring, role)
			return
		end
		local look = MixPanelInk.button(entry.role, {
			lit = lit[name] == true,
			unavailable = off,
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
			if piece.stack ~= nil then
				MixPanelStack.role(piece.stack, textRole)
			end
		end
		MixPanelMake.tintArrow(piece, scale)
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

	-- a knob's words and a fader's handle ring in the access's look: Disabled while the player may not use it (a button's
	-- words and ring are its role's Unavailable look, paintRing's)
	local function paintAccess(name: string)
		local piece, entry = pieces[name], entries[name]
		if piece == nil or entry == nil or not entry.interactive or entry.kind == Kind.Button then
			return
		end
		local off = not access(name)
		local label = piece.label
		if label ~= nil then
			HudText.role(label, if off then HudText.Role.Disabled else HudText.Role.Secondary)
		end
		local handleRing = piece.handleRing
		if handleRing ~= nil then
			HudText.ringRole(handleRing, if off then ringRole.Disabled else ringRole.Lit)
		end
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

	local make: MixPanelMake.Deps = {
		scope = scope,
		shown = function(): boolean
			return root.Visible
		end,
		warn = function(reason: string)
			warnOnce(reason)
		end,
	}

	-- A text row's words fitted to its rect at the panel's scale (MixPanelMake.RowText over HudTypeRules.fit): its tone's
	-- tier where they fit, else one tier down, then cut to whole words before the ellipsis, so they never overrun the row
	-- and the engine never truncates them. Its text size follows the tier shown; its role stays render's (the flash, the
	-- air tag). Fitted again only when its words, its width or the scale change.
	local function fitRow(name: string)
		local piece, entry = pieces[name], entries[name]
		if piece == nil or entry == nil or piece.label == nil or entry.kind ~= Kind.Text then
			return
		end
		local given = rowWords[name]
		local text = if given ~= nil then given elseif entry.text ~= nil then entry.text else ""
		local last = rowFits[name]
		if last ~= nil and last.words == text and last.width == entry.rect.w and last.scale == scale then
			return
		end
		rowFits[name] = { words = text, width = entry.rect.w, scale = scale }
		local label = piece.label :: TextLabel
		local tier: HudNames.Tier, shown = ROW_TEXT.fit(entry.tone, HudText.upper(text), entry.rect.w, scale, tierPx)
		HudText.scale(label, scale * tierPx(tier) / tierPx(ROW_TEXT.tier(entry.tone)))
		HudText.text(label, shown)
	end

	local function ensure(name: string, entry: MixPanelLayout.Entry): Piece
		local existing = pieces[name]
		if existing ~= nil then
			if entry.kind ~= Kind.Text or existing.tone == entry.tone then
				return existing
			end
			-- a row whose tone changed with the mode (a track title is a Value on the tabs) is made again in its tone
			existing.frame:Destroy()
			pieces[name], frames[name] = nil, nil
		end
		local piece = MixPanelMake.piece(name, entry, make)
		rowFits[name] = nil
		piece.frame.Name = name
		piece.frame.Parent = root
		pieces[name] = piece
		frames[name] = piece.frame
		onCreate(name, piece.frame, entry)
		return piece
	end

	-- The dial and its label from MixPanelPieces.knob: the label under the dial, or beside it when the rect is one row.
	local function arrangeKnob(name: string, piece: Piece, entry: MixPanelLayout.Entry)
		local r = entry.rect
		local unit = HudLook.number(Name.Unit) * scale
		local parts = MixPanelPieces.knob({ w = r.w, h = r.h }, {
			dial = MixConfig.Input.TouchTarget * scale,
			labelRow = (HudLook.number(HudText.Size.Label .. SIZE_SUFFIX) + 2 * HudLook.number(Name.Unit)) * scale,
			gap = HudLook.number(Name.RowGap) * scale,
		})
		local dial = piece.frame:FindFirstChild(PIECE_CHILD.Dial) :: Frame
		rect(dial, parts.dial)
		-- the pointer in its swing and the centre-click mark over the dial (MixPanelPieces.knobMark)
		local marks =
			MixPanelPieces.knobMark(parts.dial.w, { ring = HudLook.number(Name.RingWidth), unit = unit, scale = scale })
		rect(piece.mark :: Frame, marks.mark)
		if piece.ghost ~= nil then
			rect(piece.ghost, marks.mark)
		end
		local click = piece.click
		if click ~= nil then
			rect(click, marks.click)
		end
		local label = piece.label :: TextLabel
		rect(label, parts.label)
		-- the words the layout chose for this size (HEADPHONE LEVEL or LEVEL), as a layout after a resize changes them
		local words = if rowWords[name] ~= nil then rowWords[name] else entry.text
		if words ~= nil then
			HudText.text(label, words)
		end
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
		if entry.kind == Kind.Knob and piece.swing ~= nil then
			local dial = piece.frame:FindFirstChild(PIECE_CHILD.Dial) :: Frame
			local swing = piece.swing :: Frame
			swing.Rotation = swingRotation(v)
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

	-- a button's words: what render gave it (a LOOP's number, a SIZE) else the layout's (TOOLS or BACK on the same button)
	local function showButtonWords(name: string, piece: Piece, entry: MixPanelLayout.Entry)
		if entry.kind ~= Kind.Button or piece.pad ~= nil or piece.arrow ~= nil then
			return
		end
		local words = if rowWords[name] ~= nil then rowWords[name] else entry.text
		if words == nil then
			return
		elseif piece.stack ~= nil then
			MixPanelStack.text(piece.stack, words)
		else
			HudText.text(piece.frame, words)
		end
	end

	local function place(result: MixPanelLayout.Result, shown: boolean)
		scale = result.scale
		mode = result.mode
		root.Visible = shown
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
			piece.frame.Visible = hidden[name] ~= true and entry.covered ~= true
			piece.frame.ZIndex = index
			rect(piece.frame, entry.rect)
			local radius = MixPanelPieces.corner(name, entry.kind, panelRadii, scale)
			if piece.corner ~= nil and radius ~= nil then
				piece.corner.CornerRadius = UDim.new(0, radius)
			end
			if entry.kind == Kind.Knob then
				arrangeKnob(name, piece, entry)
			elseif entry.kind == Kind.Fader then
				arrangeFader(name, piece, entry.rect)
			elseif entry.kind == Kind.Meter then
				arrangeMeter(piece, entry.rect, entry)
			elseif piece.jog ~= nil then
				piece.jog.layout(entry.rect.w, scale)
			elseif entry.kind == Kind.Text then
				fitRow(name)
				MixPanelMake.align(piece.label :: TextLabel, entry)
			elseif piece.label ~= nil then
				HudText.scale(piece.label, scale)
			end
			if entry.kind == Kind.Button then
				HudText.scale(piece.frame, scale)
			end
			if piece.pad ~= nil then
				MixPanelPads.layout(piece.pad, scale)
			end
			if piece.stack ~= nil then
				MixPanelStack.layout(piece.stack, scale)
			end
			showButtonWords(name, piece, entry)
			paintRing(name)
			paintAccess(name)
			if focused == name then
				paintFocus(name, true) -- the gap follows the scale
			end
			showValue(name)
		end
	end

	local function layout(result: MixPanelLayout.Result)
		place(result, result.open)
	end

	local function build(result: MixPanelLayout.Result)
		place(result, false)
	end

	local function setText(name: string, text: string)
		local piece = pieces[name]
		if piece == nil then
			return
		end
		local button = entries[name]
		if piece.label == nil then
			rowWords[name] = text
			if button ~= nil then
				showButtonWords(name, piece, button)
			end
			return
		end
		rowWords[name] = text
		local entry = entries[name]
		if entry == nil then
			rowFits[name] = nil -- dropped by the layout: its words fit when a layout shows it again
		elseif entry.kind == Kind.Text then
			fitRow(name)
		else
			HudText.text(piece.label, text)
		end
	end

	local function setVisible(name: string, shown: boolean)
		hidden[name] = not shown
		local piece = pieces[name]
		local entry = entries[name]
		local visible = shown and not (entry ~= nil and entry.covered == true)
		if piece ~= nil and entry ~= nil and piece.frame.Visible ~= visible then
			piece.frame.Visible = visible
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

	local function setPublished(name: string, v: number)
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

	-- the air tag: a pill (a ring round its words, fully round) lit on air, at rest for IN MIX and the other words, none without a word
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

	-- ON AIR follows MixAirRule over the deck, its channel and the crossfader
	local function renderDeck(id: string, now: number, extras: Extras, state: MixState.MixState)
		local deck = state.decks[id]
		local words = extras.deckWords
		local deckName = if words ~= nil and words[id] ~= nil
			then words[id]
			elseif id == Deck.A then Words.DeckA
			else Words.DeckB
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
			onAir = MixAirRule.onAir(id, deck, state.channels[id], state.crossfader),
			loaded = deck.track ~= MixNames.Encoding.NoTrack,
		}
		local onAir = MixPanelAir.onAir(air)
		renderAir(MixPanelNames.deck(id, DeckPart.Air), MixPanelAir.word(air), onAir)
		renderJog(id, deck, pos, duration, onAir)
		for _, part in JUMP_PARTS do
			local name = MixPanelNames.deck(id, part)
			local blocked = MixPanelDeckView.jumpBlocked(part, pos, duration)
			if unavailable[name] ~= blocked then
				unavailable[name] = blocked
				paintRing(name)
			end
		end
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
		local grid = if extras.grid ~= nil then extras.grid[id] else nil
		if grid ~= nil then
			setLit(MixPanelNames.deck(id, DeckPart.Loop), deck.loop ~= nil)
			setText(MixPanelNames.deck(id, DeckPart.Loop), MixPanelDeckView.loopWord(grid.size))
			setText(MixPanelNames.deck(id, DeckPart.Size), tostring(grid.size))
			setLit(MixPanelNames.deck(id, DeckPart.Quantize), grid.quantize)
		end
		setLit(MixPanelNames.deck(id, DeckPart.Tools), extras.tools ~= nil and extras.tools[id] == true)
		setLit(MixPanelNames.deck(id, DeckPart.Back), true)
		setLit(MixPanelNames.deck(id, DeckPart.Brake), deck.braked)
		setLit(MixPanelNames.deck(id, DeckPart.Key), deck.keyLock)
		setText(MixPanelNames.deck(id, DeckPart.BrakeLength), MixPanelInputRules.brakeLengthWord(deck.brakeBeats))
		for index, part in MixPanelNames.PadParts do
			local name = MixPanelNames.deck(id, part)
			setLit(name, deck.hotCues[index] ~= nil)
			padInfo[name] = { index = index, cue = deck.hotCues[index], playing = deck.playing }
			renderPad(name)
		end
		setLit(MixPanelNames.channel(id, ChannelPart.Headphone), extras.phonesOn[id] == true)
	end

	local underTag: { [string]: boolean } = {} -- the elements the line notice's tag hid at the last render
	local function render(state: MixState.MixState?, now: number, extras: Extras)
		if state == nil then
			return
		end
		for _, id in Deck.Ids do
			renderDeck(id, now, extras, state)
			local channel = state.channels[id]
			for _, part in MixPanelInputRules.listOf(MixPanelNames.ChannelPart) do
				local v = channelValue(channel, part)
				if v ~= nil then
					setPublished(MixPanelNames.channel(id, part), v)
				end
			end
			setCentred(MixPanelNames.deck(id, DeckPart.TempoFader), MixPanelInk.tempoCentred(state.decks[id].tempo))
			setPublished(
				MixPanelNames.deck(id, DeckPart.TempoFader),
				MixPanelInputRules.faderFromTempo(state.decks[id].tempo)
			)
		end
		setPublished(Element.Crossfader, state.crossfader)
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
		-- a deck holder's line notice: the header's tag; it hides every element it lies over (MixPanelHeader.covered: a deck tab's
		-- track title, the mixer tab's SONG and its label) while it shows, and each comes back when it ends
		local notice = extras.lineNotice
		if notice ~= nil then
			setText(Element.LineNotice, notice)
		end
		setVisible(Element.LineNotice, notice ~= nil)
		local under: { [string]: boolean } = {}
		if notice ~= nil and entries[Element.LineNotice] ~= nil then
			for _, name in MixPanelHeader.covered(Element.LineNotice, entries) do
				under[name] = true
			end
		end
		for name in under do
			setVisible(name, false)
		end
		for name in underTag do
			if under[name] ~= true then
				setVisible(name, true)
			end
		end
		underTag = under
	end

	local function holdPad(name: string, on: boolean, touch: boolean)
		if on then
			held[name] = true
		else
			held[name] = nil
		end
		if on and touch then
			longPress[name] = true
		else
			longPress[name] = nil
		end
		paintRing(name)
		renderPad(name)
	end

	local function setValue(name: string, v: number)
		values[name] = v
		showValue(name)
	end

	local function setGhost(name: string, v: number?)
		local piece = pieces[name]
		if piece == nil or piece.ghostSwing == nil then
			return
		end
		piece.ghostSwing.Visible = v ~= nil
		if v ~= nil then
			piece.ghostSwing.Rotation = swingRotation(v)
		end
	end

	local function dial(name: string): Frame?
		local piece = pieces[name]
		if piece == nil or piece.swing == nil then
			return nil
		end
		return piece.frame:FindFirstChild(PIECE_CHILD.Dial) :: Frame?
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
			local frame = frames[name]
			local host = if frame then frame.Parent else nil
			if frame and host and host:IsA("ScrollingFrame") then
				local y = frame.Position.Y.Offset
				local bottom = y + frame.Size.Y.Offset
				local current = host.CanvasPosition.Y
				host.CanvasPosition = Vector2.new(0, math.min(y, math.max(current, bottom - host.AbsoluteSize.Y)))
			end
		end
	end

	local function setAccess(available: (string) -> boolean)
		access = available
		for name in entries do
			paintRing(name)
			paintAccess(name)
		end
	end

	local function slots(ledDim: number?): Slots
		local out: Slots = {
			decks = {},
			phaseMeter = nil,
			phaseReadout = nil,
			strip = function(): (boolean, number)
				return mode == Mode.Full, scale
			end,
		}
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
			local lane = pieces[MixPanelNames.deck(id, DeckPart.Lane)]
			local over = pieces[MixPanelNames.deck(id, DeckPart.Overview)]
			local tag = pieces[MixPanelNames.deck(id, DeckPart.LaneTag)]
			local phrase = pieces[MixPanelNames.deck(id, DeckPart.PhraseCount)]
			out.decks[id] = {
				lane = if lane ~= nil then lane.frame :: Frame else nil,
				overview = if over ~= nil then over.frame :: Frame else nil,
				tag = if tag ~= nil then tag.label else nil,
				count = if phrase ~= nil then phrase.label else nil,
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
		build = build,
		render = render,
		value = function(name: string): number
			local v = values[name]
			if v == nil then
				return MixPanelPieces.defaultValue(name)
			end
			return v
		end,
		setValue = setValue,
		setGhost = setGhost,
		dial = dial,
		setFocus = setFocus,
		holdPad = holdPad,
		setAccess = setAccess,
		slots = slots,
		destroy = function()
			root:Destroy()
		end,
	}
end

MixPanelView.new = newView

return MixPanelView
