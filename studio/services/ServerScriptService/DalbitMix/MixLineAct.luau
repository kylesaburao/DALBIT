--!strict
-- MixLineAct: which MixLine act a request or a console prompt press is. Pure Luau, no Roblox API; requires MixLineArgs, MixLineNames,
-- MixNames and the MixLine type. The player is a user id.
--   MixLineAct.request(line, id, request)   the verb of a checked client request (MixLineArgs.parse) as the line's act
--   MixLineAct.prompt(line, id)             a press of the console prompt: by the server's state, a stranger joins, a waiting player
--                                           leaves the line, a called-up player takes the decks, and anyone on the decks does nothing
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
		line.leaveDecks(id)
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

function MixLineAct.prompt(line: MixLine, id: number)
	local action = line.actionOf(id)
	if action == Action.Join then
		line.join(id)
	elseif action == Action.Leave then
		line.leaveLine(id)
	elseif action == Action.Take then
		line.takeDecks(id)
	end
end

return table.freeze(MixLineAct)
