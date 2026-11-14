--!strict
-- MixPanelAir: the words in a deck's name row, pure (values passed in, no Roblox API); requires MixNames. The air tag is the
-- rating word while one shows, else NEXT DJ for a locked deck, else LOADING while its track loads, else ON AIR for a deck on air
-- (MixAirRule: playing, its fader up, the crossfader letting it through; loudness plays no part, so a quiet passage stays ON AIR
-- and both decks of a blend read it), else IN MIX for a loaded deck that is not on air, else nothing (an empty deck). The words
-- follow the wave strip's lane ring (MixStripState.lane: Air, Mix, Empty), whose `loaded` input is the same fact. The notice takes the title's place: LOAD FAILED while a load has failed,
-- LOAD AGAIN TO REPLACE while that flag runs.
-- docs/detail-notes/61/dj-workflow.md "The panel", the States board.
--   MixPanelAir.word(input) -> string      Input = { deck, rated?, nextDj, load? (MixNames.LoadStatus), onAir (MixAirRule.onAir), loaded }
--   MixPanelAir.onAir(input) -> boolean    the deck is on air (the ON AIR word and the jog's lit ring, whatever word a rating or
--                                          NEXT DJ puts over it)
--   MixPanelAir.notice(load, loadAgain) -> string?
-- Types: Input. Tested by tests/mix_panel_air.luau.
local MixNames = require("./MixNames")

local Words, LoadStatus = MixNames.Words, MixNames.LoadStatus

export type Input = {
	deck: string,
	rated: string?,
	nextDj: boolean,
	load: string?,
	onAir: boolean, -- MixAirRule.onAir for the deck
	loaded: boolean, -- the deck holds a track (the strip lane's `loaded`)
}

local MixPanelAir = {}

function MixPanelAir.onAir(input: Input): boolean
	return input.onAir
end

function MixPanelAir.word(input: Input): string
	if input.rated ~= nil then
		return input.rated
	end
	if input.nextDj then
		return Words.NextDj
	end
	if input.load == LoadStatus.Loading then
		return Words.Loading
	end
	if MixPanelAir.onAir(input) then
		return Words.OnAir
	end
	if input.loaded then
		return Words.InMix
	end
	return ""
end

function MixPanelAir.notice(load: string?, loadAgain: boolean): string?
	if load == LoadStatus.Failed then
		return Words.LoadFailed
	end
	if loadAgain then
		return Words.LoadAgain
	end
	return nil
end

return table.freeze(MixPanelAir)
