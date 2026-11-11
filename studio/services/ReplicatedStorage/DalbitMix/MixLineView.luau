--!strict
-- MixLineView: what the line shows, as plain data from a Line (docs/detail-notes/61/dj-workflow.md sections 1 and 2): the hall's
-- strip (ON THE DECKS MINA, NEXT JOON +2, SKIP DJ, the vote's tally, the result) and each player's own view (their place, what
-- the console prompt does for them, their call-up, the vote they may cast, the B2B invite they hold). Pure Luau, no Roblox API;
-- requires MixConfig, MixLineNames, MixLineRules and MixNames. Time and names are passed in; nothing is kept.
--   MixLineView.strip(line, now, nameOf, result) -> Strip
--   MixLineView.mine(line, id, now, nameOf) -> Mine
--   MixLineView.actionOf(line, id) -> a MixLineNames.Action name: Join for a stranger, Leave for a waiting player, Take for a
--       called-up one, None for anyone on the decks
--   MixLineView.actionWord(action) -> the prompt's words (MixNames.Words), "" for None
-- Types: Strip, Mine, Result.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineView. Tested through the server's tests/mix_line.luau.
local MixConfig = require("./MixConfig")
local MixLineNames = require("./MixLineNames")
local MixLineRules = require("./MixLineRules")
local MixNames = require("./MixNames")

export type Result = { word: string, endsAt: number }
export type Strip = {
	onDecks: string?, -- ON THE DECKS MINA
	next: string?, -- NEXT JOON +2
	canSkip: boolean, -- a vote may start now (SKIP DJ)
	voteText: string?, -- YES 2 OF 4 NEEDED, while a vote runs
	voteEndsAt: number?,
	result: string?, -- DJ SKIPPED or VOTE FAILED, until resultEndsAt
	resultEndsAt: number?,
}
export type Mine = {
	state: string?, -- a MixNames.LineState name, nil for a stranger
	place: string?, -- YOU ARE 3RD
	action: string, -- a MixLineNames.Action name
	calledEndsAt: number?,
	canVote: boolean, -- a vote runs, the player is a voter and has not voted
	invite: string?, -- the host's name, while a B2B invite is pending for the player
	inviteEndsAt: number?,
	notice: string?, -- a refusal's words (UNLOCK), set by the caller
}
type Line = MixLineRules.Line

local Action, Words, LineState = MixLineNames.Action, MixNames.Words, MixNames.LineState
local WORDS: { [string]: string } = table.freeze({
	[Action.Join] = Words.JoinLine,
	[Action.Leave] = Words.LeaveLine,
	[Action.Take] = Words.TakeDecks,
	[Action.None] = "",
})

local MixLineView = {}

function MixLineView.actionOf(line: Line, id: number): string
	local state = MixLineRules.stateOf(line, id)
	if state == nil then
		return Action.Join
	elseif state == LineState.Waiting then
		return Action.Leave
	elseif state == LineState.CalledUp then
		return Action.Take
	end
	return Action.None
end

function MixLineView.actionWord(action: string): string
	return WORDS[action] or ""
end

local function nextText(line: Line, nameOf: (number) -> string): string?
	local first: number? = nil
	local extra = 0
	for _, id in line.queue do
		if id ~= MixLineRules.djOf(line) and id ~= MixLineRules.guestOf(line) then
			if first == nil then
				first = id
			else
				extra += 1
			end
		end
	end
	if first == nil then
		return nil
	elseif extra == 0 then
		return string.format(MixLineNames.Words.NextOne, nameOf(first))
	end
	return string.format(Words.NextInLine, nameOf(first), extra)
end

function MixLineView.strip(line: Line, now: number, nameOf: (number) -> string, result: Result?): Strip
	local dj = MixLineRules.djOf(line)
	local tally = MixLineRules.tally(line)
	local canSkip = MixLineRules.canStartVote(line, now)
	local strip: Strip = {
		onDecks = if dj ~= nil then string.format(Words.OnTheDecks, nameOf(dj)) else nil,
		next = nextText(line, nameOf),
		canSkip = canSkip,
		voteText = MixLineRules.tallyText(line),
		voteEndsAt = if tally ~= nil then tally.endsAt else nil,
		result = nil,
		resultEndsAt = nil,
	}
	if result ~= nil and now < result.endsAt then
		strip.result, strip.resultEndsAt = result.word, result.endsAt
	end
	return strip
end

function MixLineView.mine(line: Line, id: number, now: number, nameOf: (number) -> string): Mine
	local entry = line.entries[id]
	local turn = line.turn
	local vote = if turn ~= nil then turn.vote else nil
	local invite = if turn ~= nil then turn.invite else nil
	local mine: Mine = {
		state = MixLineRules.stateOf(line, id),
		place = MixLineRules.placeText(line, id),
		action = MixLineView.actionOf(line, id),
		calledEndsAt = nil,
		canVote = vote ~= nil and vote.voters[id] == true and vote.ballots[id] == nil,
		invite = nil,
		inviteEndsAt = nil,
		notice = nil,
	}
	if entry ~= nil and entry.calledAt ~= nil then
		mine.calledEndsAt = entry.calledAt + MixConfig.Line.CallUpSeconds
	end
	if turn ~= nil and invite ~= nil and invite.guest == id and now < invite.expiresAt then
		mine.invite, mine.inviteEndsAt = nameOf(turn.dj), invite.expiresAt
	end
	return mine
end

return table.freeze(MixLineView)
