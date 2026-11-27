--!strict
-- MixLinePublish: writes what the line shows to the clients (Roblox glue over MixLineView's plain data). The hall's strip is the
-- attributes MixLineNames.Strip names on one Configuration (MixLineNames.State: ReplicatedStorage.HallMixLine); each player's own
-- view is the Player attributes MixLineNames.Mine names. A value that did not change is not written, and a player who is no longer
-- in the view has their attributes cleared. The DJ LINE panel's part (MixLinePanel.Published) is the attributes
-- MixLineNames.PanelHall names on the same Configuration and PanelMine names on each Player: the bar and turn result go with the
-- view, and a player's disc mark (MarkAt) stays written while they are in the server. Requires MixLineNames, MixLinePanel and
-- MixLineView (types).
-- Every venue's line writes the same Player attributes, so each player's come from one line at a time: the one `owns` says owns
-- them (Mix.server's: the venue MixVenueLine.venueOf routes the player to). A line writes a player's own view, panel part and disc
-- mark only while it owns them; one that no longer owns a player it wrote leaves their attributes alone (the owner writes them)
-- until release clears them, and clears them itself, as before, only when it still owns them and they left its view.
--   MixLinePublish.new(config, playerOf, owns?, venue?) -> (publish, release)
--       config: the Configuration; playerOf: a user id's Player, nil when they have left; owns(id): whether this line writes the
--       player's attributes now (nil: every player, the one-venue build); venue: { id, holds(id) } (nil: none written): with
--       each player's view the Player attribute MixVenueNames.Attr.LineVenue, venue.id while holds(id) (the line holds the
--       player: MixVenueLine.holds), else nil. publish(strip, mine, panel) writes; release(id) clears the player's attributes
--       this line wrote and forgets them (Mix.server calls it as the player's owner changes, before the new owner's next
--       publish)
-- ModuleScript at ServerScriptService.DalbitMix.MixLinePublish.
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")
local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")

local Strip, Mine = MixLineNames.Strip, MixLineNames.Mine
local PanelHall, PanelMine = MixLineNames.PanelHall, MixLineNames.PanelMine
local LineVenue = MixVenueNames.Attr.LineVenue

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
	write(config, Strip.Closed, strip.closed)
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
	write(player, Mine.Answered, if mine ~= nil then mine.answered else nil)
	write(player, Mine.SetWord, if mine ~= nil then mine.setWord else nil)
	write(player, Mine.SetWordEndsAt, if mine ~= nil then mine.setWordEndsAt else nil)
	write(player, Mine.SetOutcome, if mine ~= nil then mine.setOutcome else nil)
	write(player, Mine.SetGrades, if mine ~= nil then mine.setGrades else nil)
	write(player, Mine.SetShift, if mine ~= nil then mine.setShift else nil)
	write(player, Mine.SetJobs, if mine ~= nil then mine.setJobs else nil)
	write(player, Mine.BarEndsAt, if mine ~= nil then mine.barEndsAt else nil)
	write(player, Mine.Closed, if mine ~= nil then mine.closed else nil)
end

local function writeExtra(player: Instance, extra: MixLinePanel.Extra?)
	write(player, PanelMine.Place, if extra ~= nil then extra.place else nil)
	write(player, PanelMine.Voted, if extra ~= nil and extra.voted then true else nil)
	write(player, PanelMine.Locked, if extra ~= nil and extra.locked then true else nil)
	write(player, PanelMine.BarredUntil, if extra ~= nil then extra.barredUntil else nil)
	write(player, PanelMine.TurnResult, if extra ~= nil then extra.turnResult else nil)
	write(player, PanelMine.TurnResultEndsAt, if extra ~= nil then extra.turnResultEndsAt else nil)
end

local function writeMark(player: Instance, mark: MixLinePanel.PublishedMark?)
	write(player, PanelMine.MarkAt, if mark ~= nil then mark.at else nil)
	write(player, PanelMine.MarkEndsAt, if mark ~= nil then mark.endsAt else nil)
end

-- the panel's hall part, and the disc mark of every player this line owns (never cleared here: a mark goes with its player)
local function writePanel(
	config: Instance,
	panel: MixLinePanel.Published,
	playerOf: (id: number) -> Player?,
	owns: (id: number) -> boolean
)
	write(config, PanelHall.NextName, panel.hall.nextName)
	write(config, PanelHall.NextMore, panel.hall.nextMore)
	write(config, PanelHall.OnDecks, panel.hall.onDecks)
	write(config, PanelHall.SkipRefusal, panel.hall.skipRefusal)
	write(config, PanelHall.SkipOpensAt, panel.hall.skipOpensAt)
	for id, mark in panel.marks do
		local player = playerOf(id)
		if player ~= nil and owns(id) then
			writeMark(player, mark)
		end
	end
end

-- the venue a line publishes as the players' LineVenue: its id, and whether its line holds a player
export type Venue = { id: string, holds: (id: number) -> boolean }

local function everyone(_id: number): boolean
	return true
end

export type Publish = (
	strip: MixLineView.Strip,
	mine: { [number]: MixLineView.Mine },
	panel: MixLinePanel.Published
) -> ()

function MixLinePublish.new(
	config: Instance,
	playerOf: (id: number) -> Player?,
	owns: ((id: number) -> boolean)?,
	venue: Venue?
): (Publish, (id: number) -> ())
	-- the player's LineVenue: this venue's id while its line holds them (nil clears it)
	local function writeVenue(player: Instance, id: number?)
		if venue ~= nil then
			write(player, LineVenue, if id ~= nil and venue.holds(id) then venue.id else nil)
		end
	end
	local isOwned: (id: number) -> boolean = if owns ~= nil then owns else everyone
	local shown: { [number]: boolean } = {} -- the players whose attributes this line wrote
	local marked: { [number]: boolean } = {} -- the players whose disc mark this line wrote
	local function publish(
		strip: MixLineView.Strip,
		mine: { [number]: MixLineView.Mine },
		panel: MixLinePanel.Published
	)
		writeStrip(config, strip)
		for id in shown do
			if mine[id] == nil and isOwned(id) then
				local player = playerOf(id)
				if player ~= nil then
					writeMine(player, nil)
					writeExtra(player, nil)
					writeVenue(player, nil)
				end
				shown[id] = nil
			end
		end
		for id, view in mine do
			local player = playerOf(id)
			if player ~= nil and isOwned(id) then
				writeMine(player, view)
				writeExtra(player, panel.mine[id])
				writeVenue(player, id)
				shown[id] = true
			end
		end
		for id in panel.marks do
			if isOwned(id) then
				marked[id] = true
			end
		end
		writePanel(config, panel, playerOf, isOwned)
	end
	local function release(id: number)
		local player = playerOf(id)
		if player ~= nil and shown[id] == true then
			writeMine(player, nil)
			writeExtra(player, nil)
			writeVenue(player, nil)
		end
		if player ~= nil and marked[id] == true then
			writeMark(player, nil)
		end
		shown[id], marked[id] = nil, nil
	end
	return publish, release
end

return table.freeze(MixLinePublish)
