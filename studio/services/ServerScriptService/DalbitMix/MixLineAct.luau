--!strict
-- MixLineAct: which MixLine act a request or a console prompt press is. Pure Luau, no Roblox API; requires MixLineArgs, MixLineNames,
-- MixNames and the MixLine type. The player is a user id.
--   MixLineAct.request(line, id, request)   the verb of a checked client request (MixLineArgs.parse) as the line's act; Verb.Leave
--                                           (the LEAVE THE DECKS? confirm's LEAVE, from the panel's disc or the deck prompt) is the
--                                           seat end SeatEnd.Asked, the one leave path CLOCK OUT's ShiftEnded shares
--   MixLineAct.promptVerb(line, id)         the verb a console prompt press is by the server's state: a stranger joins (JoinLine), a
--                                           waiting player leaves the line (LeaveLine), a called-up player takes the decks (TakeDecks);
--                                           nil for anyone on the decks (Action.LeaveDecks: the client opens the confirm, whose LEAVE
--                                           sends Verb.Leave)
--   MixLineAct.press(line, id, allow)       a press of the console prompt: runs promptVerb's verb when allow(MixLineArgs.actOf(verb))
--                                           says the sender's rate limit lets that act through, so a press is limited by the act it does;
--                                           every press, allowed or dropped, is then counted (line.pressed), so the player always sees an answer
-- ModuleScript at ServerScriptService.DalbitMix.MixLineAct. Tested through tests/mix_line.luau.
local MixLineArgs = require("./MixLineArgs")
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixLine = require("./MixLine")

type MixLine = MixLine.MixLine

local Verb, Action = MixNames.Verb, MixLineNames.Action

local MixLineAct = {}

function MixLineAct.request(line: MixLine, id: number, request: MixLineArgs.Request)
	local verb = request.verb
	if verb == Verb.JoinLine then
		line.join(id)
	elseif verb == Verb.LeaveLine then
		line.leaveLine(id)
	elseif verb == Verb.TakeDecks then
		line.takeDecks(id)
	elseif verb == Verb.Leave then
		line.seatEnded(id, MixLineNames.SeatEnd.Asked)
	elseif verb == Verb.Invite and request.guest ~= nil then
		line.invite(id, request.guest)
	elseif verb == Verb.Accept then
		line.accept(id)
	elseif verb == Verb.Decline then
		line.decline(id)
	elseif verb == Verb.VoteStart then
		line.voteStart(id)
	elseif verb == Verb.VoteYes then
		line.vote(id, true)
	elseif verb == Verb.VoteNo then
		line.vote(id, false)
	end
end

function MixLineAct.promptVerb(line: MixLine, id: number): string?
	local action = line.actionOf(id)
	if action == Action.Join then
		return Verb.JoinLine
	elseif action == Action.Leave then
		return Verb.LeaveLine
	elseif action == Action.Take then
		return Verb.TakeDecks
	end
	return nil
end

function MixLineAct.press(line: MixLine, id: number, allow: (act: string) -> boolean)
	local verb = MixLineAct.promptVerb(line, id)
	if verb ~= nil and allow(MixLineArgs.actOf(verb)) then
		MixLineAct.request(line, id, { verb = verb })
	end
	line.pressed(id)
end

return table.freeze(MixLineAct)
