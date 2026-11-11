--!strict
-- LineHudRules: the cook's HUD over a station (brief 61 item 52, docs/detail-notes/61/phase2-design.md "THE LINE") as
-- pure numbers: which band a hold or a ring is in, how far it has filled, where the bands sit, FLIP's bar from the grill's
-- own stage times, and whether a laid dish glints. No Roblox API; reads LineConfig and LineRules (the server's grading
-- tables, so the HUD can't disagree with the mark). The draw is studio/player/client/LineHudView, the colours LineHudLook.
-- ReplicatedStorage.DalbitLine.LineHudRules. Offline test: tests/linehud.luau.
--
--   LineHudRules.Band.<b>                    Neutral, Green, Amber, Red: the colour roles LineHudLook maps
--   LineHudRules.BAND_LIST                   the bands as a list
--   LineHudRules.holdBand(step, held)        the band `held` seconds into a held step (below greenFrom Neutral, green to
--                                            greenTo, amber to amberTo, Red after)
--   LineHudRules.holdFill(step, held)        0..1 of the step's cap
--   LineHudRules.holdTicks(step)             the band edges as shares 0..1 of the ring (greenFrom, greenTo, amberTo)
--   LineHudRules.ringBand(step, phase)       Green, Amber or Neutral at a cycling ring's phase
--   LineHudRules.ringTicks(step)             the band edges as shares of the ring (amberFrom, greenFrom)
--   LineHudRules.flipBar(cookSeconds)        the bar's segments in order, { stage, from, to } as shares 0..1 of its length,
--                                            and its length in seconds
--   LineHudRules.accepts(value)              the remote's payload is a well-formed State (step and kind agree with LineConfig.Kinds,
--                                            since a number, cookSeconds a positive number or nil, station an Instance or nil)
--   LineHudRules.layout(state)               what a State's HUD is made of, once: a Layout
--   LineHudRules.reading(state, layout, now, held)   band, fill for a State at server time `now` with the player's hold seconds
--                                            (0 when not holding): a hold's or ring's fill share, a gap's marker share
--   LineHudRules.glintWanted(attribute, seen)  a laid dish glints when its entry's attribute is true and it has not yet
-- Types: Segment, Layout.
local GrillPiece = require("../DalbitFood/GrillPiece")
local LineConfig = require("./LineConfig")
local LineNames = require("./LineNames")
local LineRules = require("./LineRules")

local Kind = LineNames.Kind

export type Segment = { stage: string, from: number, to: number }
export type Bands = { Neutral: string, Green: string, Amber: string, Red: string }
export type Layout = {
	kind: string,
	ticks: { number }, -- a ring's band edges as shares of the ring
	bar: { Segment }?, -- a gap's stages, when its cook seconds are known
	barSeconds: number, -- the bar's length in seconds (0 with no bar)
}

local LineHudRules = {}

local Band: Bands = table.freeze({ Neutral = "Neutral", Green = "Green", Amber = "Amber", Red = "Red" })
LineHudRules.Band = Band
LineHudRules.BAND_LIST = table.freeze({ Band.Neutral, Band.Green, Band.Amber, Band.Red }) :: { string }

local NO_TICKS: { number } = table.freeze({})

local function heldBand(step: string): LineConfig.HoldBand
	local band = LineRules.holdOf(step)
	if band == nil then
		error("LineHudRules: " .. tostring(step) .. " is not a held step", 3)
	end
	return band
end

function LineHudRules.holdBand(step: string, held: number): string
	local b = heldBand(step)
	if held < b.greenFrom then
		return Band.Neutral
	elseif held <= b.greenTo then
		return Band.Green
	elseif held <= b.amberTo then
		return Band.Amber
	end
	return Band.Red
end

function LineHudRules.holdFill(step: string, held: number): number
	return math.clamp(held / heldBand(step).capTo, 0, 1)
end

function LineHudRules.holdTicks(step: string): { number }
	local b = heldBand(step)
	return { b.greenFrom / b.capTo, b.greenTo / b.capTo, b.amberTo / b.capTo }
end

local function ringOf(step: string): LineConfig.RingBand
	local band = LineConfig.Rings[step]
	if band == nil then
		error("LineHudRules: " .. tostring(step) .. " is not a ring step", 3)
	end
	return band
end

function LineHudRules.ringBand(step: string, phase: number): string
	local b = ringOf(step)
	if phase >= b.greenFrom and phase <= b.greenTo then
		return Band.Green
	elseif phase >= b.amberFrom and phase < b.greenFrom then
		return Band.Amber
	end
	return Band.Neutral
end

function LineHudRules.ringTicks(step: string): { number }
	local b = ringOf(step)
	return { b.amberFrom, b.greenFrom }
end

-- the bar's whole length in seconds: the stage times to burnt, then the burnt stage's deepening
local function barSeconds(cookSeconds: number): (GrillPiece.Times, number)
	local cfg = LineRules.flipConfig(cookSeconds)
	local t = GrillPiece.times(LineConfig.FlipClass, cfg)
	return t, t.burnt + cfg.BurntDeepen
end

function LineHudRules.flipBar(cookSeconds: number): ({ Segment }, number)
	local t, total = barSeconds(cookSeconds)
	local STAGE = GrillPiece.STAGE
	return {
		{ stage = STAGE.Raw, from = 0, to = t.browning / total },
		{ stage = STAGE.Browning, from = t.browning / total, to = t.done / total },
		{ stage = STAGE.Done, from = t.done / total, to = t.burnt / total },
		{ stage = STAGE.Burnt, from = t.burnt / total, to = 1 },
	},
		total
end

function LineHudRules.accepts(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local step, kind, since, cook, station = value.step, value.kind, value.since, value.cookSeconds, value.station
	if type(step) ~= "string" or LineConfig.Kinds[step] ~= kind or type(since) ~= "number" then
		return false
	end
	if cook ~= nil and (type(cook) ~= "number" or cook <= 0) then
		return false
	end
	return station == nil or typeof(station) == "Instance"
end

function LineHudRules.layout(state: LineNames.State): Layout
	local kind = state.kind
	if kind == Kind.Hold then
		return { kind = kind, ticks = LineHudRules.holdTicks(state.step), bar = nil, barSeconds = 0 }
	elseif kind == Kind.Ring then
		return { kind = kind, ticks = LineHudRules.ringTicks(state.step), bar = nil, barSeconds = 0 }
	end
	local cook = state.cookSeconds
	if cook == nil then
		return { kind = kind, ticks = NO_TICKS, bar = nil, barSeconds = 0 }
	end
	local bar, total = LineHudRules.flipBar(cook)
	return { kind = kind, ticks = NO_TICKS, bar = bar, barSeconds = total }
end

-- allocates nothing: it runs every frame
function LineHudRules.reading(state: LineNames.State, layout: Layout, now: number, held: number): (string, number)
	local kind = state.kind
	if kind == Kind.Hold then
		return LineHudRules.holdBand(state.step, held), LineHudRules.holdFill(state.step, held)
	elseif kind == Kind.Ring then
		local phase = LineRules.ringPhase(now, state.since, ringOf(state.step).period)
		return LineHudRules.ringBand(state.step, phase), phase
	elseif layout.bar == nil then
		return Band.Neutral, 0
	end
	return Band.Neutral, math.clamp((now - state.since) / layout.barSeconds, 0, 1)
end

function LineHudRules.glintWanted(attribute: any, seen: boolean): boolean
	return attribute == true and not seen
end

return LineHudRules
