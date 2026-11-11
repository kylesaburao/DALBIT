--!strict
-- MixDecksFade: the hand-back of the decks to the house when a DJ leaves mid-blend with no guest, or a skip vote passes
-- (docs/detail-notes/61/dj-workflow.md section 4 case 1). Requires the pure DalbitMix modules; no Roblox API.
--   Fade.plan(core, target, now)  -- the plan for the target (the louder) deck: its EQ and filter knobs go flat over
--                                    Takeback.FlatBars bars at its effective tempo (Takeback.ChannelSeconds when it has none), its loop
--                                    is released when they are flat, its fader and the crossfader come to it over Takeback.ChannelSeconds
--                                    and the other deck's fader goes to zero over Takeback.OtherFadeSeconds
--   Fade.step(core, plan, now)    -- moves each ramp to its value at `now` (and releases the loop once due, at its due time); true
--                                    when all are done
--   Fade.crossfaderToward(deck)   -- the crossfader's end for a deck: A at 0, B at 1
-- Types are MixDecksTypes'.
local DeckMath = require("../../ReplicatedStorage/DalbitMix/DeckMath")
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local Core = require("./MixDecksCore")
local Types = require("./MixDecksTypes")

local Control, Deck, Verb = MixNames.Control, MixNames.Deck, MixNames.Verb

type Core<P> = Types.Core<P>
type Ramp = Types.Ramp

local SECONDS_PER_MINUTE = 60
local CROSSFADER_A, CROSSFADER_B = 0, 1 -- the crossfader's ends, deck A at 0 (MixState)
local KNOBS: { string } = { Control.Low, Control.Mid, Control.High, Control.Filter }

local Fade = {}

local function newRamp(
	deck: MixNames.DeckId,
	control: string?,
	from: number,
	to: number,
	startAt: number,
	seconds: number
): Ramp
	return { deck = deck, control = control, from = from, to = to, startAt = startAt, seconds = seconds }
end

function Fade.crossfaderToward(deck: MixNames.DeckId): number
	return if deck == Deck.A then CROSSFADER_A else CROSSFADER_B
end

function Fade.plan<P>(core: Core<P>, target: MixNames.DeckId, now: number): Types.FadePlan
	local T = MixConfig.Takeback
	local other = if target == Deck.A then Deck.B else Deck.A
	local bpm = Core.bpmOf(core, target)
	local flatSeconds = T.ChannelSeconds
	if bpm ~= nil and bpm > 0 then
		flatSeconds = T.FlatBars * T.BeatsPerBar * SECONDS_PER_MINUTE / bpm
	else
		core.say(
			"fadebpm",
			Core.MODULE .. "the handed-back deck has no tempo, so its EQ goes flat over " .. T.ChannelSeconds .. " s"
		)
	end
	local channel = core.state.channels[target]
	local ramps: { Ramp } = {}
	for _, control in KNOBS do
		table.insert(
			ramps,
			newRamp(target, control, Core.getControl(channel, control), MixConfig.Defaults.Knob, now, flatSeconds)
		)
	end
	table.insert(ramps, newRamp(target, Control.Fader, channel.fader, MixConfig.Defaults.Fader, now, T.ChannelSeconds))
	table.insert(
		ramps,
		newRamp(target, nil, core.state.crossfader, Fade.crossfaderToward(target), now, T.ChannelSeconds)
	)
	table.insert(ramps, newRamp(other, Control.Fader, core.state.channels[other].fader, 0, now, T.OtherFadeSeconds))
	return { ramps = ramps, loopExitAt = now + flatSeconds, loopDeck = target }
end

local function apply<P>(core: Core<P>, ramp: Ramp, now: number): boolean
	local share = math.clamp((now - ramp.startAt) / ramp.seconds, 0, 1)
	local value = ramp.from + (ramp.to - ramp.from) * share
	if ramp.control == nil then
		core.state.crossfader = value
	else
		Core.setControl(core.state.channels[ramp.deck], ramp.control, value)
	end
	return share >= 1
end

function Fade.step<P>(core: Core<P>, plan: Types.FadePlan, now: number): boolean
	local done = true
	for _, ramp in plan.ramps do
		if not apply(core, ramp, now) then
			done = false
		end
	end
	local deck = core.state.decks[plan.loopDeck]
	if now >= plan.loopExitAt then
		if deck.loop ~= nil then
			-- released at its due time, so the deck's end is the one MixDecks.endsAt gave for it
			local at = math.max(plan.loopExitAt, deck.anchor)
			core.state.decks[plan.loopDeck] = DeckMath.reanchor(deck, at, { verb = Verb.LoopExit })
		end
	else
		done = false
	end
	return done
end

return table.freeze(Fade)
