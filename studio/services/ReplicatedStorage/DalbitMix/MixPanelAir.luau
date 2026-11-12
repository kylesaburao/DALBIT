--!strict
-- MixPanelAir: the words in a deck's name row, pure (values passed in, no Roblox API); requires MixJudge, MixNames. The air tag is
-- the rating word while one shows, else NEXT DJ for a locked deck, else LOADING while its track loads, else ON AIR for the louder
-- deck and IN MIX for an audible deck that is not it, else nothing. The louder deck is the server's held one (MixState's louder,
-- the judge's reading once it holds Judge.HoldSeconds), so the panel agrees with the judge and the hall lights. The notice takes
-- the title's place: LOAD FAILED while a load has failed, LOAD AGAIN TO REPLACE while that flag runs.
-- docs/detail-notes/61/dj-workflow.md "The panel", the States board.
--   MixPanelAir.word(input) -> string      Input = { deck, rated?, nextDj, load? (MixNames.LoadStatus), levels (by deck id),
--                                          louder? (the server's held louder deck, nil with none) }
--   MixPanelAir.onAir(input) -> boolean    the deck is on air: audible and the server's held louder deck (the ON AIR word
--                                          and the jog's lit ring, whatever word a rating or NEXT DJ puts over it)
--   MixPanelAir.notice(load, loadAgain) -> string?
-- Types: Input. Tested by tests/mix_panel_air.luau.
local MixJudge = require("./MixJudge")
local MixNames = require("./MixNames")

local Words, LoadStatus = MixNames.Words, MixNames.LoadStatus

export type Input = {
	deck: string,
	rated: string?,
	nextDj: boolean,
	load: string?,
	levels: { [string]: number },
	louder: string?, -- the server's held louder deck (MixState.louder), nil with none
}

local MixPanelAir = {}

function MixPanelAir.onAir(input: Input): boolean
	local level = input.levels[input.deck]
	return level ~= nil and MixJudge.isAudible(level) and input.louder == input.deck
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
	local level = input.levels[input.deck]
	if level == nil or not MixJudge.isAudible(level) then
		return ""
	end
	return Words.InMix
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
