--!strict
-- MixPanelPieces: how the hall player DJ panel draws each laid out element, pure (values passed in, no Roblox API); requires
-- MixConfig, MixNames, MixPanelClientConfig, MixPanelInputRules and MixPanelNames. MixPanelView (the client glue) applies
-- what these return. The boards: docs/detail-notes/61/dj-ui/ (Main, Tablet, PhoneCompact).
--   surface(name, kind) -> Surface    what an element's own frame is drawn as: Panel (the panel's glass, also a LOAD list's and the
--                                     guest picker's, as the board draws them), Opaque (another overlay's plate), Well (a
--                                     waveform lane or the tab track: a faint track), Rule (the mixer column's hairlines:
--                                     Led at Kit.Display.RuleTransparency),
--                                     None (a Region, never drawn) or Clear (the rest draw their own parts)
--   corner(name, kind, radii, scale) -> number?  an element's corner radius in screen px, nil for fully round: the panel
--                                     and the MORE menu Kit.Display.CornerRadius, the tab track TrackRadius, the LOAD list
--                                     and the guest picker ListRadius, a lane MixPanelClientConfig.Look.LaneRadiusUnits,
--                                     the hot cue pads, TOOLS and LOOP Look.PadRadius; other buttons, chips, the jog,
--                                     dials and tags are fully round
--   knob(size, metrics) -> KnobParts   a knob's dial and label rects inside its own rect: the label under the dial when the
--                                     rect is tall enough for both, else beside it on the left (HEADPHONE LEVEL), so the two
--                                     never overlap
--   knobMark(dial, metrics) -> KnobMarkParts  a knob's pointer inside its dial-sized swing (which turns about the dial's
--                                     centre) and its centre-click mark over the dial: the pointer Look.MarkWidth wide on
--                                     the line through the centre, from Look.MarkStart out to the ring's inner edge less
--                                     a unit; the click mark Look.KnobClickRise over the ring's inner edge. The ring is
--                                     drawn inside the dial
--   rail(size, thickness) -> Rect      a fader's rail: centred across its rect, its full length
--   handle(size, value, thickness) -> Rect  a fader's handle at value 0..1 (horizontal when wider than tall: 0 at the left;
--                                     vertical: 0 at the bottom), from its computed thickness, never a measured size
--   handleLook(name, mode, unit) -> (along, radius)  a fader handle's length along its travel and its corners, px at scale
--                                     1: Look.HandleUnits (the full panel) or HandleTabsUnits (the tabs) of unit; the
--                                     crossfader Look.CrossHandleFull, or on the tabs a MixConfig.Input.TouchTarget square
--   centreMark(name, mode) -> number?  a fader's centre mark length across it: a tempo fader's TempoMarkLength, the full
--                                     panel's crossfader's CrossMarkLength, else nil
--   defaultValue(name) -> number       a knob or fader's value before the state gives one (MixConfig.Defaults)
-- Rects are relative to the element's own top left, in screen px. ModuleScript at ReplicatedStorage.DalbitMix.MixPanelPieces.
-- Tested by tests/mix_panel_layout.luau and tests/mix_panel_knob.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixPanelClientConfig = require("./MixPanelClientConfig")
local MixPanelInputRules = require("./MixPanelInputRules")
local MixPanelNames = require("./MixPanelNames")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Kind, Mode = MixPanelNames.Kind, MixPanelNames.Mode
local Look = MixPanelClientConfig.Look
local Deck = MixNames.Deck
local Defaults = MixConfig.Defaults
local EPS = 1e-6

export type Rect = { x: number, y: number, w: number, h: number }
export type Size = { w: number, h: number }
export type Radii = { CornerRadius: number, TrackRadius: number, ListRadius: number, Unit: number }
export type KnobMetrics = { dial: number, labelRow: number, gap: number } -- screen px: the dial's size, a text row, a gap
export type KnobParts = { dial: Rect, label: Rect, beside: boolean }
-- screen px: the dial's ring as drawn (Kit.Display.RingWidth: a stroke the panel's scale leaves alone) and Kit.Display.Unit
-- at the panel's scale; scale turns the boards' px (Look) into screen px
export type KnobMarkMetrics = { ring: number, unit: number, scale: number }
export type KnobMarkParts = { mark: Rect, click: Rect } -- the mark in its swing, the click mark in its dial

local Surface =
	table.freeze({ Panel = "Panel", Opaque = "Opaque", Well = "Well", Rule = "Rule", Clear = "Clear", None = "None" })

-- Element names by what they are, made once from the deck ids.
local lanes: { [string]: boolean } = {}
local lists: { [string]: boolean } = { [Element.GuestPicker] = true }
local padShaped: { [string]: boolean } = {} -- the hot cue pads, TOOLS and LOOP: Look.PadRadius corners
local tempoFaders: { [string]: boolean } = {}
local defaults: { [string]: number } = { [Element.Crossfader] = Defaults.Crossfader }
for _, id in Deck.Ids do
	lanes[MixPanelNames.deck(id, DeckPart.Lane)] = true
	lists[MixPanelNames.deck(id, DeckPart.TrackList)] = true
	defaults[MixPanelNames.channel(id, ChannelPart.Fader)] = Defaults.Fader
	defaults[MixPanelNames.deck(id, DeckPart.TempoFader)] = MixPanelInputRules.faderFromTempo(Defaults.Tempo)
	for _, part in MixPanelNames.PadParts do
		padShaped[MixPanelNames.deck(id, part)] = true
	end
	tempoFaders[MixPanelNames.deck(id, DeckPart.TempoFader)] = true
	padShaped[MixPanelNames.deck(id, DeckPart.Tools)] = true
	padShaped[MixPanelNames.deck(id, DeckPart.Loop)] = true
end
table.freeze(padShaped)
table.freeze(tempoFaders)
table.freeze(lanes)
table.freeze(lists)
table.freeze(defaults)

local function surface(name: string, kind: string): string
	if kind == Kind.Region then
		return Surface.None
	elseif name == Element.Panel then
		return Surface.Panel
	elseif lists[name] == true then
		return Surface.Panel
	elseif kind == Kind.Overlay then
		return Surface.Opaque
	elseif name == Element.MixerRuleLeft or name == Element.MixerRuleRight then
		return Surface.Rule
	elseif lanes[name] == true or name == Element.Tabs then
		return Surface.Well
	end
	return Surface.Clear
end

local function corner(name: string, kind: string, radii: Radii, scale: number): number?
	if name == Element.Panel or name == Element.MoreMenu then
		return radii.CornerRadius * scale
	elseif name == Element.Tabs then
		return radii.TrackRadius * scale
	elseif lists[name] == true then
		return radii.ListRadius * scale
	elseif lanes[name] == true then
		return MixPanelClientConfig.Look.LaneRadiusUnits * radii.Unit * scale
	elseif padShaped[name] == true then
		return MixPanelClientConfig.Look.PadRadius * scale
	elseif kind == Kind.Container then
		return radii.CornerRadius * scale
	end
	return nil
end

local function knob(size: Size, m: KnobMetrics): KnobParts
	local dial = math.min(size.w, size.h, m.dial)
	if size.h + EPS >= dial + m.labelRow then
		return {
			dial = { x = (size.w - dial) / 2, y = 0, w = dial, h = dial },
			label = { x = 0, y = dial, w = size.w, h = size.h - dial },
			beside = false,
		}
	end
	local labelW = math.max(size.w - dial - m.gap, 0)
	return {
		dial = { x = size.w - dial, y = (size.h - dial) / 2, w = dial, h = dial },
		label = { x = 0, y = 0, w = labelW, h = size.h },
		beside = true,
	}
end

local function knobMark(dial: number, m: KnobMarkMetrics): KnobMarkParts
	local centre = dial / 2
	local width, start = Look.MarkWidth * m.scale, Look.MarkStart * m.scale
	local reach = centre - (m.ring + m.unit) -- the tip a unit inside the ring, as the boards draw it
	local clickW = Look.KnobClickWidth * m.scale
	return {
		mark = { x = centre - width / 2, y = centre - reach, w = width, h = reach - start },
		click = {
			x = centre - clickW / 2,
			y = m.ring - Look.KnobClickRise * m.scale,
			w = clickW,
			h = Look.KnobClickHeight * m.scale,
		},
	}
end

local function rail(size: Size, thickness: number): Rect
	if size.w > size.h then
		local t = math.min(thickness, size.h)
		return { x = 0, y = (size.h - t) / 2, w = size.w, h = t }
	end
	local t = math.min(thickness, size.w)
	return { x = (size.w - t) / 2, y = 0, w = t, h = size.h }
end

local function handle(size: Size, value: number, thickness: number): Rect
	local v = math.clamp(value, 0, 1)
	if size.w > size.h then
		local t = math.min(thickness, size.w)
		return { x = v * (size.w - t), y = 0, w = t, h = size.h }
	end
	local t = math.min(thickness, size.h)
	return { x = 0, y = (1 - v) * (size.h - t), w = size.w, h = t }
end

-- A fader's handle along its travel and its corners, px at scale 1 (unit: Kit.Display.Unit).
local function handleLook(name: string, mode: string, unit: number): (number, number)
	if name == Element.Crossfader then
		if mode == Mode.Tabs then
			return MixConfig.Input.TouchTarget, Look.CrossHandleTabsRadius
		end
		return Look.CrossHandleFull, Look.HandleRadiusUnits * unit
	end
	local units = if mode == Mode.Tabs then Look.HandleTabsUnits else Look.HandleUnits
	return units * unit, Look.HandleRadiusUnits * unit
end

-- A fader's centre mark across it, px at scale 1, or nil for none.
local function centreMark(name: string, mode: string): number?
	if tempoFaders[name] == true then
		return Look.TempoMarkLength
	elseif name == Element.Crossfader and mode == Mode.Full then
		return Look.CrossMarkLength
	end
	return nil
end

local function defaultValue(name: string): number
	local v = defaults[name]
	if v ~= nil then
		return v
	end
	return Defaults.Knob
end

return table.freeze({
	Surface = Surface,
	surface = surface,
	corner = corner,
	knob = knob,
	knobMark = knobMark,
	rail = rail,
	handle = handle,
	defaultValue = defaultValue,
	handleLook = handleLook,
	centreMark = centreMark,
})
