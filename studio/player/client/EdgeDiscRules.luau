--!strict
-- The right-edge disc's look rules (EdgeDisc, docs/detail-notes/36/hud-components.md "EdgeDisc"; the HUD spec's
-- design-system 5.8): pure Luau on plain values, no Roblox API, driven by the offline tests
-- (studio/player/tests/edge_disc.luau).
-- A disc is unavailable while its client says so (its ring and icon at the disabled strength, no hover, no motion);
-- else lit while its panel is open (its ring Lit, its icon Primary, no motion, and no hover label: the label stands
-- RowGap left of the disc, over the open panel's controls, and the spec's lit disc shows none, panel 02 column A);
-- else hovered by the mouse (its ring at the hover strength, its icon Primary, no motion, its label shown); else at
-- rest (its ring Rest, its icon Primary on the rail, Secondary off it), its ring glow breathing or pulsing by its motion unless the
-- player has reduce motion on.
-- API:
--   EdgeDiscRules.Ring.<r>    the ring's looks: Rest, Hover, Lit, Unavailable
--   EdgeDiscRules.look(state, hovered, motion, reduce, rail?) -> Look: { ring: Ring, icon: HudNames.State, motion, label }
--                             state a HudNames.State (Rest, Lit, Unavailable); icon the icon's state (Lit Primary,
--                             Rest Secondary, Unavailable Disabled); motion the one the glow runs now: Still unless at
--                             rest with Breathe or Pulse and reduce off; label whether the hover label shows: only
--                             hovered at rest
--   EdgeDiscRules.hoverable(state, visible, inGame) -> boolean: whether the disc may be (or stay) hovered: not
--                             Unavailable, its root Visible and in the DataModel (a hidden or removed root gets no
--                             MouseLeave, so its hover is cleared instead)
--   EdgeDiscRules.period(motion, breathe, pulse) -> number?: seconds of one glow cycle for a motion (breathe for Breathe,
--                             pulse for Pulse; nil for Still), with Kit.Display's BreathePeriod and PulsePeriod passed in
--   EdgeDiscRules.driven(state, hovered, reduce) -> boolean: whether an outside level (EdgeDisc.level) drives the ring
--                             and glow now: at rest or lit, not hovered, reduce off (never unavailable)
--   EdgeDiscRules.ringFloor(state, rest, dim) -> number: the main ring's transparency at level 0: `rest` (its resting
--                             look) at rest, `dim` (a dimmer lit ring) while lit; with Kit.Display's strengths passed in
--   EdgeDiscRules.glowAt(level, rest, lit, clear, peak) -> (ring, glow): the main ring's and the glow ring's
--                             transparency for a level 0..1 (held to 0..1): the ring from `rest` (0) to `lit` (1), the
--                             glow from `clear` (0) to `peak` (1), with Kit.Display's strengths passed in
--   EdgeDiscRules.labelWidth(words, px) -> number: the hover label's box width, px: HudTypeRules.box of its words in
--                             capitals (HudFontMetrics), never the engine's exact AutomaticSize fit
--   EdgeDiscRules.labelShown(shown, fading) -> boolean: whether the hover label's pill is Visible: while shown, or
--                             while it fades out; a hidden label is not on screen, so it covers nothing under it
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeDiscRules. Mirror of studio/player/client/EdgeDiscRules.luau in
-- the project folder.
local HudFontMetrics = require("./HudFontMetrics")
local HudLayout = require("./HudLayout")
local HudNames = require("./HudNames")
local HudTypeRules = require("./HudTypeRules")

local Motion = HudNames.Motion

local State = HudNames.State

export type Ring = "Rest" | "Hover" | "Lit" | "Unavailable"

local Ring: { Rest: Ring, Hover: Ring, Lit: Ring, Unavailable: Ring } = table.freeze({
	Rest = "Rest" :: Ring,
	Hover = "Hover" :: Ring,
	Lit = "Lit" :: Ring,
	Unavailable = "Unavailable" :: Ring,
})

export type Look = { ring: Ring, icon: HudNames.State, motion: HudNames.Motion, label: boolean }

local EdgeDiscRules = {}

-- Both the rail and the drawing use the same whole-pixel outer diameter.
function EdgeDiscRules.diameter(pixels: number, diameter: number): number
	return math.min(math.floor(pixels), diameter)
end

-- The drawing's UIScale cancels the ancestor scale (physical hit box
-- divided by its local size). Cap it by the same whole pixel slot in all GUIs.
function EdgeDiscRules.artScale(localSize: number, pixels: number, design: number, diameter: number): number
	return EdgeDiscRules.diameter(pixels, diameter) * localSize / (design * pixels)
end

-- A face-relative fraction moves a pill the measured physical distance to
-- the inner column, independent of the disc and its GUI's scales.
function EdgeDiscRules.labelAnchor(distance: number, faceWidth: number): number
	return if faceWidth > 0 then 1 - distance / faceWidth else 1
end

function EdgeDiscRules.labelWidth(words: string, px: number): number
	return HudTypeRules.box(string.upper(words), px, HudFontMetrics.width)
end

function EdgeDiscRules.labelShown(shown: boolean, fading: boolean): boolean
	return shown or fading
end

EdgeDiscRules.Ring = Ring

function EdgeDiscRules.look(
	state: HudNames.State,
	hovered: boolean,
	motion: HudNames.Motion,
	reduce: boolean,
	rail: boolean?
): Look
	if state == State.Unavailable then
		return { ring = Ring.Unavailable, icon = State.Unavailable, motion = Motion.Still, label = false }
	elseif state == State.Lit then
		return { ring = Ring.Lit, icon = State.Lit, motion = Motion.Still, label = false }
	elseif hovered then
		return { ring = Ring.Hover, icon = State.Lit, motion = Motion.Still, label = true }
	end
	return {
		ring = Ring.Rest,
		icon = if rail then State.Lit else State.Rest,
		motion = if reduce then Motion.Still else motion,
		label = false,
	}
end

function EdgeDiscRules.hoverable(state: HudNames.State, visible: boolean, inGame: boolean): boolean
	return state ~= State.Unavailable and visible and inGame
end

function EdgeDiscRules.period(motion: HudNames.Motion, breathe: number, pulse: number): number?
	if motion == Motion.Breathe then
		return breathe
	elseif motion == Motion.Pulse then
		return pulse
	end
	return nil
end

function EdgeDiscRules.driven(state: HudNames.State, hovered: boolean, reduce: boolean): boolean
	return (state == State.Rest or state == State.Lit) and not hovered and not reduce
end

function EdgeDiscRules.ringFloor(state: HudNames.State, rest: number, dim: number): number
	return if state == State.Lit then dim else rest
end

function EdgeDiscRules.glowAt(level: number, rest: number, lit: number, clear: number, peak: number): (number, number)
	local v = HudLayout.clamp01(level)
	return rest + (lit - rest) * v, clear + (peak - clear) * v
end

return table.freeze(EdgeDiscRules)
