--!strict
-- MixLinePublish: writes what the line shows to the clients (Roblox glue over MixLineView's plain data). The hall's strip is the
-- attributes MixLineNames.Strip names on one Configuration (MixLineNames.State: ReplicatedStorage.HallMixLine); each player's own
-- view is the Player attributes MixLineNames.Mine names. A value that did not change is not written, and a player who is no longer
-- in the view has their attributes cleared. The DJ LINE panel's part (MixLinePanel.Published) is the attributes
-- MixLineNames.PanelHall names on the same Configuration and PanelMine names on each Player: the bar and turn result go with the
-- view, and a player's disc mark (MarkAt) stays written while they are in the server. Requires MixLineNames, MixLinePanel and
-- MixLineView (types).
--   MixLinePublish.new(config, playerOf) -> (strip, mine, panel) -> ()     config: the Configuration; playerOf: a user id's Player,
--                                                                          nil when they have left
-- ModuleScript at ServerScriptService.DalbitMix.MixLinePublish.
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")

local Strip, Mine = MixLineNames.Strip, MixLineNames.Mine
local PanelHall, PanelMine = MixLineNames.PanelHall, MixLineNames.PanelMine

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
	write(config, Strip.CapEndsAt, strip.capEndsAt)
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

local function writeExtra(player: Instance, extra: MixLinePanel.Extra?)
	write(player, PanelMine.Place, if extra ~= nil then extra.place else nil)
	write(player, PanelMine.Voted, if extra ~= nil and extra.voted then true else nil)
	write(player, PanelMine.Locked, if extra ~= nil and extra.locked then true else nil)
	write(player, PanelMine.BarredUntil, if extra ~= nil then extra.barredUntil else nil)
	write(player, PanelMine.TurnResult, if extra ~= nil then extra.turnResult else nil)
	write(player, PanelMine.TurnResultEndsAt, if extra ~= nil then extra.turnResultEndsAt else nil)
end

-- the panel's hall part, and every player's disc mark (never cleared here: a mark goes with its player)
local function writePanel(config: Instance, panel: MixLinePanel.Published, playerOf: (id: number) -> Player?)
	write(config, PanelHall.NextName, panel.hall.nextName)
	write(config, PanelHall.NextMore, panel.hall.nextMore)
	write(config, PanelHall.OnDecks, panel.hall.onDecks)
	write(config, PanelHall.SkipRefusal, panel.hall.skipRefusal)
	write(config, PanelHall.SkipOpensAt, panel.hall.skipOpensAt)
	for id, mark in panel.marks do
		local player = playerOf(id)
		if player ~= nil then
			write(player, PanelMine.MarkAt, mark.at)
			write(player, PanelMine.MarkEndsAt, mark.endsAt)
		end
	end
end

function MixLinePublish.new(
	config: Instance,
	playerOf: (id: number) -> Player?
): (
	strip: MixLineView.Strip,
	mine: { [number]: MixLineView.Mine },
	panel: MixLinePanel.Published
) -> ()
	local shown: { [number]: boolean } = {}
	return function(strip, mine, panel)
		writeStrip(config, strip)
		for id in shown do
			if mine[id] == nil then
				local player = playerOf(id)
				if player ~= nil then
					writeMine(player, nil)
					writeExtra(player, nil)
				end
				shown[id] = nil
			end
		end
		for id, view in mine do
			local player = playerOf(id)
			if player ~= nil then
				writeMine(player, view)
				writeExtra(player, panel.mine[id])
				shown[id] = true
			end
		end
		writePanel(config, panel, playerOf)
	end
end

return table.freeze(MixLinePublish)
