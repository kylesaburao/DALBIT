--!strict
-- MixPanelInk: how the hall DJ panel inks each button, pure (values passed in, no Roblox API); requires MixConfig,
-- MixNames, MixPanelInputRules and MixPanelNames.
-- MixPanelView paints what these return through HudChips.dress (Kit.Display's button roles) and HudText. The boards:
-- docs/detail-notes/61/dj-ui/ (Main, Tablet, Phone, States).
--   MixPanelInk.button(role, flags) -> Look   a MixPanelNames.Role's look in a state: Plain the Secondary role (55% words
--       and the resting ring, lit: the Led ring and words), Danger and Tertiary their own roles, Strong Secondary always lit
--       (HYPE, the DECKS disc); Unavailable over everything; a Pad held on a set cue (a recall) and a Strong button held (HYPE
--       pressed, shown at once on the DJ's own client: brief 61 item 193.5) the Led tint; a tab no ring
--       and no role, the selected one the tint with Primary words, the others Secondary words
--   MixPanelInk.pad(index, cue?, opts) -> Pad   a hot cue pad's words: its number (ChipTextSize) and, set in the full panel,
--       its cue time (MixNames.Words.Clock, whole seconds); progress: the clear line runs (a touch press held on a pad whose
--       long press clears: MixPanelInputRules.padVerb's HotCueErase)
--   MixPanelInk.air(word, onAir) -> Air   the air tag's pill (BC-DJ-13; the Main board): on air the lit ring and Primary
--       words, else the resting ring and Secondary words; no ring while the tag has no word
--   MixPanelInk.knob(name, value) -> Knob   an EQ or filter knob (MixPanelNames.KnobOrder): its ring lit while off centre
--       (anywhere but MixConfig.Eq.CentreKnob, where a reset puts it), its centre-click mark lit (click) while centred;
--       any other knob (HEADPHONE LEVEL) a resting ring and no click (nil)
--   MixPanelInk.tempoCentred(tempo) -> boolean   the tempo fader's centre mark is lit: the readout reads 0.0%
--   MixPanelInk.focusRect(size, gap, radius?) -> (Rect, number?)   the focus outline's rect, gap px outside a control of
--       size (relative to its top left), and its corner (the control's grown by gap; nil for a round one)
-- Names: ButtonRole (HudNames.ButtonRole's names it uses), State (HudNames.State's), TextRole (HudText.Role's).
-- Types: Flags, Look, Rect, PadOptions, Pad, Air, Knob. ModuleScript at ReplicatedStorage.DalbitMix.MixPanelInk. Tested by tests/mix_panel_ink.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixPanelInputRules = require("./MixPanelInputRules")
local MixPanelNames = require("./MixPanelNames")

local Role = MixPanelNames.Role
local MINUTE = 60
local PERCENT = 100
local HALF_STEP = 0.05 -- half the readout's last digit (MixPanelClientConfig.Format.Tempo's one decimal of a percent)

-- the house button roles, states and text roles this module names (Kit.Display's ButtonRoles, the HUD's chip states and
-- TextRoles; the client passes them to HudChips.dress and HudText.role)
local ButtonRole = table.freeze({ Secondary = "Secondary", Tertiary = "Tertiary", Danger = "Danger" })
local State = table.freeze({ Rest = "Rest", Lit = "Lit", Unavailable = "Unavailable" })
local TextRole = table.freeze({ Primary = "Primary", Secondary = "Secondary" })

export type Flags = {
	lit: boolean, -- on: PLAY playing, a set hot cue, a lit loop, HEADPHONE on
	unavailable: boolean, -- not the player's to press
	held: boolean, -- pressed now
}
export type Look = {
	buttonRole: string?, -- a ButtonRole name; nil for a tab, which takes no button role
	state: string, -- a State name
	ring: boolean, -- a ring shows
	tint: boolean, -- the Led tint at Kit.Display.SelectedFillTransparency
	text: string?, -- a tab's text role; nil: the button role's own (HudChips.dress returns it)
}
export type Rect = { x: number, y: number, w: number, h: number }
export type PadOptions = {
	full: boolean, -- the full panel (the Main board shows a set pad's time; the tabs' pads are too narrow)
	playing: boolean, -- the deck plays
	held: boolean, -- the pad is pressed now
	longPress: boolean, -- by touch, where a long press clears (MixConfig.HotCue.ClearHoldSeconds)
}
export type Pad = { number: string, time: string?, progress: boolean }

local ROLE_OF: { [string]: string } = table.freeze({
	[Role.Plain] = ButtonRole.Secondary,
	[Role.Strong] = ButtonRole.Secondary,
	[Role.Pad] = ButtonRole.Secondary,
	[Role.Danger] = ButtonRole.Danger,
	[Role.Tertiary] = ButtonRole.Tertiary,
})

local MixPanelInk = { ButtonRole = ButtonRole, State = State, TextRole = TextRole }

function MixPanelInk.button(role: string, flags: Flags): Look
	if role == Role.Tab or role == Role.TabSelected then
		local selected = role == Role.TabSelected
		return {
			buttonRole = nil,
			state = State.Rest,
			ring = false,
			tint = selected,
			text = if selected then TextRole.Primary else TextRole.Secondary,
		}
	end
	local buttonRole = ROLE_OF[role] or ButtonRole.Secondary
	local state = State.Rest
	if flags.unavailable then
		state = State.Unavailable
	elseif flags.lit or role == Role.Strong then
		state = State.Lit
	end
	return {
		buttonRole = buttonRole,
		state = state,
		ring = true,
		tint = (role == Role.Pad or role == Role.Strong) and state == State.Lit and flags.held,
		text = nil,
	}
end

export type Air = { ring: string?, text: string }
export type Knob = { ring: string, click: boolean? }

-- the knobs with a centre click: each channel's EQ and filter knobs
local clicked: { [string]: boolean } = {}
for _, id in MixNames.Deck.Ids do
	for _, part in MixPanelNames.KnobOrder do
		clicked[MixPanelNames.channel(id, part)] = true
	end
end
table.freeze(clicked)

function MixPanelInk.knob(name: string, value: number): Knob
	if clicked[name] ~= true then
		return { ring = State.Rest, click = nil }
	end
	local centred = value == MixConfig.Eq.CentreKnob -- the centre a reset (a double click) puts it at
	return { ring = if centred then State.Rest else State.Lit, click = centred }
end

function MixPanelInk.air(word: string, onAir: boolean): Air
	if word == "" then
		return { ring = nil, text = TextRole.Secondary }
	end
	return {
		ring = if onAir then State.Lit else State.Rest,
		text = if onAir then TextRole.Primary else TextRole.Secondary,
	}
end

function MixPanelInk.tempoCentred(tempo: number): boolean
	return math.abs(tempo * PERCENT) < HALF_STEP
end

function MixPanelInk.focusRect(size: { w: number, h: number }, gap: number, radius: number?): (Rect, number?)
	local rect = { x = -gap, y = -gap, w = size.w + 2 * gap, h = size.h + 2 * gap }
	return rect, if radius ~= nil then radius + gap else nil
end

function MixPanelInk.pad(index: number, cue: number?, opts: PadOptions): Pad
	local time: string? = nil
	if cue ~= nil and opts.full then
		local whole = math.max(0, math.floor(cue))
		time = string.format(MixNames.Words.Clock, whole // MINUTE, whole % MINUTE)
	end
	local clears = MixPanelInputRules.padVerb(cue ~= nil, opts.playing, true) == MixNames.Verb.HotCueErase
	return { number = tostring(index), time = time, progress = opts.held and opts.longPress and clears }
end

return table.freeze(MixPanelInk)
