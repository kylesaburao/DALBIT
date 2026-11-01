--!strict
-- The right-edge disc's look rules (EdgeDisc, docs/detail-notes/36/hud-components.md "EdgeDisc"; the HUD spec's
-- design-system 5.8): pure Luau on plain values, no Roblox API, driven by the offline tests
-- (studio/player/tests/edge_disc.luau).
-- A disc is unavailable while its client says so (its ring and icon at the disabled strength, no hover, no motion);
-- else lit while its panel is open (its ring Lit, its icon Primary, no motion, and no hover label: the label stands
-- RowGap left of the disc, over the open panel's controls, and the spec's lit disc shows none, panel 02 column A);
-- else hovered by the mouse (its ring at the hover strength, its icon Primary, no motion, its label shown); else at
-- rest (its ring Rest, its icon in the resting text role), its ring glow breathing or pulsing by its motion unless the
-- player has reduce motion on.
-- API:
--   EdgeDiscRules.Ring.<r>    the ring's looks: Rest, Hover, Lit, Unavailable
--   EdgeDiscRules.look(state, hovered, motion, reduce) -> Look: { ring: Ring, icon: HudNames.State, motion, label }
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
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeDiscRules. Mirror of studio/player/client/EdgeDiscRules.luau in
-- the project folder.
local HudLayout = require("./HudLayout")
local HudNames = require("./HudNames")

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

EdgeDiscRules.Ring = Ring

function EdgeDiscRules.look(state: HudNames.State, hovered: boolean, motion: HudNames.Motion, reduce: boolean): Look
	if state == State.Unavailable then
		return { ring = Ring.Unavailable, icon = State.Unavailable, motion = Motion.Still, label = false }
	elseif state == State.Lit then
		return { ring = Ring.Lit, icon = State.Lit, motion = Motion.Still, label = false }
	elseif hovered then
		return { ring = Ring.Hover, icon = State.Lit, motion = Motion.Still, label = true }
	end
	return { ring = Ring.Rest, icon = State.Rest, motion = if reduce then Motion.Still else motion, label = false }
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
