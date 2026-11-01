--!strict
-- Tipsy's effects as numbers (6b3-D D2 and D3; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md): pure Luau, no Roblox
-- API, every time passed in. Its rules are Kit.Food.Tipsy (`rules`: the gates Effects, the Steps, Fx for the drinker's
-- own screen and Look for the cheeks). The client script TipsyFx draws the screen from it and TipsyLook the cheeks;
-- whether an effect shows at all is Tipsy.effects' (the gates and REDUCE MOTION). Driven by the offline tests
-- (studio/player/tests/tipsy_fx.luau).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyFxRules. Mirror of studio/player/client/TipsyFxRules.luau in the
-- project folder.
--
-- API:
--   grow(rules, gate, level) -> number                the share of an effect's gate amount at `level`: 1 at the gate,
--                                                     Grow more each level above it
--   targets(rules, level, sway, swirl) -> (number, number)   the sway and swirl amounts to ease toward (0 when off)
--   approach(current, target, dt, ease) -> number     one frame's ease toward target (exponential, ease seconds)
--   angles(rules, sway, swirl, t) -> (pitch, yaw, roll)      the camera's turn in radians at time t (seconds) for
--                                                     amounts sway and swirl (targets' units, eased)
--   swayPhase(rules, t) -> number                     the sway's side-to-side phase at time t, -1 to 1 (its roll's
--                                                     sine): what the muffle breathes with (TipsyMuffleRules.breathe)
--   edge(rules, level) -> number?                     the edge bands' transparency at the screen's edge at `level`
--                                                     (one minus Fx.EdgePeak's); nil below Fx.EdgeFrom. REDUCE
--                                                     MOTION's switch is the caller's (Tipsy.effects)
--   edgeDepth(rules, level) -> number?                the edge bands' depth at `level`, px at Kit.Display's
--                                                     ReferenceHeight (Fx.EdgeDepth's); nil below Fx.EdgeFrom
--   cheeks(rules, level) -> number?                   each cheek layer's transparency; nil below the Cheeks gate
local TipsyFxRules = {}

export type Fx = {
	SwayRoll: number,
	SwayYaw: number,
	SwayPitch: number,
	SwayPeriod: number,
	SwirlCircle: number,
	SwirlPeriod: number,
	SwirlRoll: number,
	SwirlRollPeriod: number,
	Grow: number,
	Ease: number,
	EdgeFrom: number,
	EdgeDepth: { number },
	EdgePeak: { number },
}

export type Look = { Transparency: number, Step: number }

export type Rules = {
	Steps: { number },
	Effects: { Cheeks: number, Sway: number, Blur: number, Swirl: number },
	Fx: Fx,
	Look: Look,
}

local TAU = 2 * math.pi

function TipsyFxRules.grow(rules: Rules, gate: number, level: number): number
	local top = math.min(level, #rules.Steps)
	return 1 + rules.Fx.Grow * math.max(top - gate, 0)
end

function TipsyFxRules.targets(rules: Rules, level: number, sway: boolean, swirl: boolean): (number, number)
	local e = rules.Effects
	local a = if sway and level >= e.Sway then TipsyFxRules.grow(rules, e.Sway, level) else 0
	local b = if swirl and level >= e.Swirl then TipsyFxRules.grow(rules, e.Swirl, level) else 0
	return a, b
end

function TipsyFxRules.approach(current: number, target: number, dt: number, ease: number): number
	if ease <= 0 or dt <= 0 then
		return if ease <= 0 then target else current
	end
	return target + (current - target) * math.exp(-dt / ease)
end

function TipsyFxRules.angles(rules: Rules, sway: number, swirl: number, t: number): (number, number, number)
	local fx = rules.Fx
	local s = TAU * t / fx.SwayPeriod
	local pitch = fx.SwayPitch * sway * math.sin(2 * s)
	local yaw = fx.SwayYaw * sway * math.sin(s + math.pi / 2)
	local roll = fx.SwayRoll * sway * TipsyFxRules.swayPhase(rules, t)
	local c = TAU * t / fx.SwirlPeriod
	pitch += fx.SwirlCircle * swirl * math.sin(c)
	yaw += fx.SwirlCircle * swirl * math.cos(c)
	roll += fx.SwirlRoll * swirl * math.sin(TAU * t / fx.SwirlRollPeriod)
	return math.rad(pitch), math.rad(yaw), math.rad(roll)
end

function TipsyFxRules.swayPhase(rules: Rules, t: number): number
	return math.sin(TAU * t / rules.Fx.SwayPeriod)
end

local function stepped(gate: number, level: number, top: number, at: number, step: number): number?
	if level < gate then
		return nil
	end
	return math.clamp(at - step * (math.min(level, top) - gate), 0, 1)
end

-- the level's entry in a per-level list (levels past the top read the top's); nil below the edge's gate
local function perLevel(rules: Rules, list: { number }, level: number): number?
	if level < rules.Fx.EdgeFrom then
		return nil
	end
	return list[math.min(math.floor(level), #rules.Steps)]
end

function TipsyFxRules.edge(rules: Rules, level: number): number?
	local peak = perLevel(rules, rules.Fx.EdgePeak, level)
	return if peak ~= nil then math.clamp(1 - peak, 0, 1) else nil
end

function TipsyFxRules.edgeDepth(rules: Rules, level: number): number?
	return perLevel(rules, rules.Fx.EdgeDepth, level)
end

function TipsyFxRules.cheeks(rules: Rules, level: number): number?
	local look = rules.Look
	return stepped(rules.Effects.Cheeks, level, #rules.Steps, look.Transparency, look.Step)
end

return table.freeze(TipsyFxRules)
