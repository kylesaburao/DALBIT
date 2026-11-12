--!strict
-- MixLinePublish: writes what the line shows to the clients (Roblox glue over MixLineView's plain data). The hall's strip is the
-- attributes MixLineNames.Strip names on one Configuration (MixLineNames.State: ReplicatedStorage.HallMixLine); each player's own
-- view is the Player attributes MixLineNames.Mine names. A value that did not change is not written, and a player who is no longer
-- in the view has their attributes cleared. Requires MixLineNames and MixLineView (types).
--   MixLinePublish.new(config, playerOf) -> (strip, mine) -> ()     config: the Configuration; playerOf: a user id's Player, nil when
--                                                                   they have left
-- ModuleScript at ServerScriptService.DalbitMix.MixLinePublish.
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")

local Strip, Mine = MixLineNames.Strip, MixLineNames.Mine

local MixLinePublish = {}

local function write(target: Instance, name: string, value: string | number | boolean?)
	if target:GetAttribute(name) ~= value then
		target:SetAttribute(name, value)
	end
end

local function writeStrip(config: Instance, strip: MixLineView.Strip)
	write(config, Strip.CanSkip, strip.canSkip)
	write(config, Strip.VoteText, strip.voteText)
	write(config, Strip.VoteEndsAt, strip.voteEndsAt)
	write(config, Strip.Result, strip.result)
	write(config, Strip.ResultEndsAt, strip.resultEndsAt)
	write(config, Strip.Played, strip.played)
end

local function writeMine(player: Instance, mine: MixLineView.Mine?)
	write(player, Mine.State, if mine ~= nil then mine.state else nil)
	write(player, Mine.Place, if mine ~= nil then mine.place else nil)
	write(player, Mine.Action, if mine ~= nil then MixLineView.actionWord(mine.action) else nil)
	write(player, Mine.CalledEndsAt, if mine ~= nil then mine.calledEndsAt else nil)
	write(player, Mine.CanVote, if mine ~= nil then mine.canVote else nil)
	write(player, Mine.Invite, if mine ~= nil then mine.invite else nil)
	write(player, Mine.InviteEndsAt, if mine ~= nil then mine.inviteEndsAt else nil)
	write(player, Mine.Notice, if mine ~= nil then mine.notice else nil)
	write(player, Mine.SetWord, if mine ~= nil then mine.setWord else nil)
	write(player, Mine.SetWordEndsAt, if mine ~= nil then mine.setWordEndsAt else nil)
	write(player, Mine.SetOutcome, if mine ~= nil then mine.setOutcome else nil)
	write(player, Mine.SetGrades, if mine ~= nil then mine.setGrades else nil)
	write(player, Mine.SetShift, if mine ~= nil then mine.setShift else nil)
	write(player, Mine.SetJobs, if mine ~= nil then mine.setJobs else nil)
	write(player, Mine.BarEndsAt, if mine ~= nil then mine.barEndsAt else nil)
end

function MixLinePublish.new(
	config: Instance,
	playerOf: (id: number) -> Player?
): (strip: MixLineView.Strip, mine: { [number]: MixLineView.Mine }) -> ()
	local shown: { [number]: boolean } = {}
	return function(strip, mine)
		writeStrip(config, strip)
		for id in shown do
			if mine[id] == nil then
				local player = playerOf(id)
				if player ~= nil then
					writeMine(player, nil)
				end
				shown[id] = nil
			end
		end
		for id, view in mine do
			local player = playerOf(id)
			if player ~= nil then
				writeMine(player, view)
				shown[id] = true
			end
		end
	end
end

return table.freeze(MixLinePublish)
