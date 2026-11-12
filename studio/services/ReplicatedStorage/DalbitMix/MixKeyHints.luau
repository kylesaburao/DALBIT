--!strict
-- MixKeyHints: the hall DJ panel's key hint rows (brief 61 item 157 BC-DJ-19): on a keyboard the Main board's row (Z CUE A, X
-- PLAY A, C V NUDGE A, F G CROSSFADER, N M NUDGE B, , CUE B, . PLAY B, CTRL FINE), from the keys MixConfig.Keys binds; with a
-- gamepad the States board's (D-PAD MOVE, A PRESS, RS ADJUST, LT RT CROSSFADER, X CUE, Y PLAY, LB FINE, B CLOSE), the controls
-- MixPanelInput binds. Caps and action words only: no sentence, no hint text (item 165.9). A cap is one real control. Pure Luau,
-- no Roblox API; requires MixConfig and MixNames.
--   MixKeyHints.keyboard() -> { Token }   MixKeyHints.gamepad() -> { Token }
--   MixKeyHints.cap(keyName) -> string    a key's cap: KeyCaps' word for an Enum.KeyCode name, else the name itself
-- Token: { kind (TokenKind: Cap, Word), text }. Names: TokenKind, KeyCaps, Fine (the fine key MixPanelInput reads first),
-- Pad (the gamepad's controls by their Enum.KeyCode names). Tested by tests/mix_panel_access.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")

local Words, Verb, Deck = MixNames.Words, MixNames.Verb, MixNames.Deck

export type TokenKindName = "Cap" | "Word"
export type Token = { kind: TokenKindName, text: string }

local TokenKind = table.freeze({ Cap = "Cap" :: TokenKindName, Word = "Word" :: TokenKindName })
local Fine = "LeftControl" -- the fine key (MixPanelInput reads Control and Meta on either side)
-- the gamepad's controls the panel binds, by Enum.KeyCode name (the D-pad's four as one)
local Pad = table.freeze({
	DPad = "DPad",
	A = "ButtonA",
	B = "ButtonB",
	X = "ButtonX",
	Y = "ButtonY",
	LB = "ButtonL1",
	LT = "ButtonL2",
	RT = "ButtonR2",
	RS = "Thumbstick2",
})
-- a cap's words where the key's name isn't them
local KeyCaps: { [string]: string } = table.freeze({
	Comma = ",",
	Period = ".",
	[Fine] = "CTRL",
	[Pad.DPad] = "D-PAD",
	[Pad.A] = "A",
	[Pad.B] = "B",
	[Pad.X] = "X",
	[Pad.Y] = "Y",
	[Pad.LB] = "LB",
	[Pad.LT] = "LT",
	[Pad.RT] = "RT",
	[Pad.RS] = "RS",
})

local function cap(keyName: string): string
	return KeyCaps[keyName] or keyName
end

local function add(out: { Token }, keys: { string }, word: string)
	for _, key in keys do
		table.insert(out, { kind = TokenKind.Cap, text = cap(key) })
	end
	table.insert(out, { kind = TokenKind.Word, text = word })
end

local function action(word: string, id: string): string
	return string.format(Words.KeyAction, word, id)
end

local function keyboard(): { Token }
	local keys, out = MixConfig.Keys, {}
	local a, b = keys.Deck[Deck.A], keys.Deck[Deck.B]
	add(out, { a[Verb.Cue] }, action(Words.Cue, Deck.A))
	add(out, { a[Verb.Play] }, action(Words.Play, Deck.A))
	add(out, { a[Verb.NudgeDown], a[Verb.NudgeUp] }, action(Words.Nudge, Deck.A))
	add(out, { keys.Crossfader.Left, keys.Crossfader.Right }, Words.Crossfader)
	add(out, { b[Verb.NudgeDown], b[Verb.NudgeUp] }, action(Words.Nudge, Deck.B))
	add(out, { b[Verb.Cue] }, action(Words.Cue, Deck.B))
	add(out, { b[Verb.Play] }, action(Words.Play, Deck.B))
	add(out, { Fine }, Words.Fine)
	return out
end

local function gamepad(): { Token }
	local out = {}
	add(out, { Pad.DPad }, Words.Move)
	add(out, { Pad.A }, Words.Press)
	add(out, { Pad.RS }, Words.Adjust)
	add(out, { Pad.LT, Pad.RT }, Words.Crossfader)
	add(out, { Pad.X }, Words.Cue)
	add(out, { Pad.Y }, Words.Play)
	add(out, { Pad.LB }, Words.Fine)
	add(out, { Pad.B }, Words.Close)
	return out
end

return table.freeze({
	TokenKind = TokenKind,
	KeyCaps = KeyCaps,
	Fine = Fine,
	Pad = Pad,
	cap = cap,
	keyboard = keyboard,
	gamepad = gamepad,
})
