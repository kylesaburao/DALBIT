--!strict
-- MixAirRule: when a deck is on air, one pure rule (values passed in, no Roblox API; requires DeckMath, MixConfig, MixNames and
-- MixState (types)). A deck is on air while it plays out (not paused, not a CUE preview), its channel fader is above
-- MixConfig.OnAir.FaderFloor and the crossfader's gain for it is above MixConfig.OnAir.GainFloor. Loudness plays no part, so a
-- quiet passage of a song stays on air. The ON AIR word and the jog's lit ring (MixPanelAir) and the deck the lights follow
-- (MixShowDeck) all read it.
--   MixAirRule.through(playing, fader, gain) -> boolean              the rule over a deck's play state, its channel fader and the
--       crossfader's gain for it
--   MixAirRule.onAir(id, deck, channel, crossfader) -> boolean       through over the mix's deck, channel and crossfader position
--       (DeckMath.crossfaderGains)
-- Tested by tests/mix_air_rule.luau.
local DeckMath = require("./DeckMath")
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

local MixAirRule = {}

function MixAirRule.through(playing: boolean, fader: number, gain: number): boolean
	local floor = MixConfig.OnAir
	return playing and fader > floor.FaderFloor and gain > floor.GainFloor
end

function MixAirRule.onAir(
	id: MixNames.DeckId,
	deck: MixState.DeckState,
	channel: MixState.ChannelState,
	crossfader: number
): boolean
	local gainA, gainB = DeckMath.crossfaderGains(crossfader)
	local gain = if id == MixNames.Deck.A then gainA else gainB
	return MixAirRule.through(deck.playing and not deck.preview, channel.fader, gain)
end

return table.freeze(MixAirRule)
