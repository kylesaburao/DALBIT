--!strict
-- MixPanelAir: the words in a deck's name row, pure (values passed in, no Roblox API); requires MixJudge, MixNames. The air tag is
-- the rating word while one shows, else NEXT DJ for a locked deck, else LOADING while its track loads, else ON AIR for the louder
-- deck and IN MIX for the other when it is audible too, else nothing. ON AIR is MixJudge.louderOf, the server's own rule. The
-- notice takes the title's place: LOAD FAILED while a load has failed, LOAD AGAIN TO REPLACE while that flag runs.
-- docs/detail-notes/61/dj-workflow.md "The panel", the States board.
--   MixPanelAir.word(input) -> string      Input = { deck, rated?, nextDj, load? (MixNames.LoadStatus), levels (by deck id) }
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
}

local MixPanelAir = {}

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
	local level = input.levels[input.deck]
	if level == nil or not MixJudge.isAudible(level) then
		return ""
	end
	if MixJudge.louderOf(input.levels[MixNames.Deck.A] or 0, input.levels[MixNames.Deck.B] or 0) == input.deck then
		return Words.OnAir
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
