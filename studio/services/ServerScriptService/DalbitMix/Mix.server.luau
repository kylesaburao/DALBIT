--!strict
-- Mix: the player DJ's server runtime, thin wiring (docs/detail-notes/61/dj-workflow.md, brief 61 items 77 to 93, 140 and 146 to
-- 148). It builds one MixVenue per enabled MixVenues entry (each venue's decks, line, strip, stand and console prompt: MixVenue's
-- header) and keeps what the venues share:
--   the line chip: the WORK config's chip with `line` (the hall's DJ chip, HallDj), the one DJ role every venue's line seats
--     through;
--   the line chip's deck's claim (DeckHooks.claimHall), counted over the venues (MixVenueShare.counted): held while any venue's
--     decks are taken, given back when the last lets go;
--   the limiter (one MixLineArgs gap per player) and the bus;
--   the request and rated RemoteEvents (MixDecksEnv.remotes, the names the hall's entry gives: MixNames.Remote): one router hands
--     each request to the venue MixVenueLine.venueOf picks (the venue whose line holds the player, else the one they stand in,
--     else the first, the hall), first to that venue's decks (MixDecks ignores the line's verbs) and then, for the line's verbs
--     (MixNames.Verb's JoinLine, LeaveLine, TakeDecks, Leave, Invite, Accept, Decline, VoteStart, VoteYes, VoteNo), to its line;
--   one DalbitWork DeckHooks.bind: line (a press of the WORK chip's JOIN DJ LINE) joins the hall's line, remove (the staff tools'
--     REMOVE DJ) removes the handed zone's current DJ or pair, stopped (a shift that ended outside the line) is SeatEnd.ShiftEnded at the player's
--     venue; a player leaving the server is SeatEnd.Left at every venue;
--   one DJ line at a time across venues (MixVenueLine.join, asked by each venue's join): refused while the player holds a turn at
--     another venue (Refusal.OtherVenue through the owning venue's line: LEAVE THE DECKS FIRST), else any other line they wait in
--     is left first;
--   each player's own Player attributes (MixLineNames.Mine, PanelMine) come from one venue's line at a time, the one their
--     requests go to (MixVenueLine.venueOf): a venue's line writes them only while it owns the player (MixLinePublish's owns),
--     and when the owner changes, at the tick, the old owner's are cleared (MixVenue's release, by MixVenueShare.owners) before the
--     new owner publishes;
--   presence, once per tick: each player's one venue (MixVenueProbe: the hall by its music rooms, MixLineProbe.presence over the
--     Building's MusicRooms with DalbitSound's RoomAt inside the Building's box from Plan (a plate region, the point taken
--     to the plate through Kit.Building); a show venue by VenueAt over its show
--     plan), kept by MixVenuePresence. Its changed event, once per change of venue, is the one in or out event each venue's line
--     hears (setInHall: out to the venue left, in to the venue entered; the line's rules end a deck holder present out of its
--     venue at that tick and any other place held out past the grace, and keep the SKIP DJ voters and the B2B guests); before
--     it, every venue's line hears whether the player is absent (setAbsent: MixLineAbsence's answer from the probe's character and
--     venue; MixAbsenceWatch tells it each death and removal), so a deck holder whose character died or was removed keeps the
--     grace until their new character is inside the area of the venue whose line holds their role, while a living character present outside it ends the role at once; the tick also sets the Player attribute
--     Kit.DjLine.MusicAreaAttribute, the DJ LINE disc's presence: the venue's id (a MixVenueNames.Id) while in a venue and off its
--     decks (MixLineDisc.shown), nil otherwise; cleared when the script goes;
--   each venue's closed feed (MixVenues.Entry.closed), filled here on the server's copy of the entries: ECLIPSE is closed while
--     the club event is on or a guest set is on (MixClubFeed over ServerStorage.<Kit.ClubLife.Event.folder>'s attributes
--     Kit.ClubLife.Event.event, which the staff's event mode sets and ClubLife reads, and DalbitClub's GuestSetFlag.Attr, which
--     ClubLife sets; no folder or no attribute is open, and Hina missing closes nothing); GuestSetFlag is found by name once at
--     start (ServerScriptService.<ClubNames.Inst.DalbitClub>), and while the club or the module is missing or fails to load
--     (warned once) a guest set never closes the line and this script loads as ever; the hall and HANMADANG have none (open
--     always);
--   the tick: each venue's closed feed polled (MixVenue's poll: its line paused or resumed on a change), then its line clocks.
-- The turn-end card's pay is MixLinePay's: Kit.Profile.Earn with the player's play multiplier (their Pass_ attributes and STAFF,
-- Kit.Store and Kit.Atmosphere.Staff), as the profile credits it.
-- Needs of other systems, each warned once and degraded: DalbitSound's Playlists with hand and release (without them MixDecks
-- cannot take the venue), the Building's MusicRooms (without it every player in the server counts as in the hall), a show
-- venue's plan module (without it nobody counts as in that venue).
-- Publishes: each venue's strip (ReplicatedStorage.HallMixLine for the hall: MixLineNames.Strip's attributes), the Player
-- attributes MixLineNames.Mine names, MixVenueNames.Attr.LineVenue and Kit.DjLine.MusicAreaAttribute, and under ServerStorage.DalbitMix the BindableEvents
-- MixLineNames.Bus names: SetRated (player, set word, zone, booking token, work-end timestamp: a GOOD or GREAT SET, the Goals bus; the venue's zone) and Crowd (rating
-- word, zone: the venue's zone, fired for every venue; a listener reacts only to its own zone).
-- Connections: every one is held in `scope`, cleaned when the script is destroyed.
-- Script (RunContext Legacy) at ServerScriptService.DalbitMix.Mix. Mirror of
-- studio/services/ServerScriptService/DalbitMix/Mix.server.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuildNames = require(ReplicatedStorage.DalbitShared.BuildNames)
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local DeckHooks = require(ServerScriptService.DalbitWork.DeckHooks)
local WorkPaths = require(ServerScriptService.DalbitWork.WorkPaths)
local MixLineConfig = require(ReplicatedStorage.DalbitMix.MixLineConfig)
local MixLineAbsence = require("../../ReplicatedStorage/DalbitMix/MixLineAbsence")
local MixLineDisc = require("../../ReplicatedStorage/DalbitMix/MixLineDisc")
local MixLineNames = require(ReplicatedStorage.DalbitMix.MixLineNames)
local MixLineRules = require(ReplicatedStorage.DalbitMix.MixLineRules)
local MixNames = require(ReplicatedStorage.DalbitMix.MixNames)
local MixVenueLine = require("../../ReplicatedStorage/DalbitMix/MixVenueLine")
local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenues = require("../../ReplicatedStorage/DalbitMix/MixVenues")
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)
local RoomAt = require(ReplicatedStorage.DalbitSound.RoomAt)
local MixAbsenceWatch = require("./MixAbsenceWatch")
local MixClubFeed = require("./MixClubFeed")
local MixDecksEnv = require("./MixDecksEnv")
local MixLine = require("./MixLine")
local MixLineAct = require("./MixLineAct")
local MixLineArgs = require("./MixLineArgs")
local MixPresence = require("./MixPresence")
local MixVenue = require("./MixVenue")
local MixVenuePresence = require("./MixVenuePresence")
local MixVenueProbe = require("./MixVenueProbe")
local MixVenueShare = require("./MixVenueShare")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type BuildingFrameT = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))
-- DalbitClub's guest set flag (a type only, never run: the module is found by name, below)
type GuestSetFlagT = typeof(require(ServerScriptService.DalbitClub.GuestSetFlag))

local MODULE = "DalbitMix.Mix: "
local say = SayOnce.new(warn)
local scope = Scope.new()

local build = ServerStorage:WaitForChild(PlaceNames.Build)
local Kit = require(build:WaitForChild(PlaceNames.Kit)) :: KitT
local Plan = require(build:WaitForChild(PlaceNames.Plan)) :: PlanT
local BuildingFrame = require(build:WaitForChild(PlaceNames.BuildingFrame)) :: BuildingFrameT
local ProfileApi =
	require(ServerScriptService:WaitForChild(WorkPaths.ProfileServer):WaitForChild(WorkPaths.ProfileApi)) :: ProfileApiT

-- the hall's DJ chip: the one DJ chip every venue's line seats through
local chip: WorkConfig.Chip? = nil
for _, candidate in WorkConfig.build(Kit :: WorkConfig.KitView, Plan).Chips do
	if candidate.line == true then
		chip = candidate
	end
end
if chip == nil then
	warn(MODULE .. "the work config has no line chip, so the hall player DJ stays off")
	return
end
local lineChip = chip :: WorkConfig.Chip
if table.find(Kit.Profile.Counters, MixLineNames.Stat.GreatSets) == nil then
	say("stat", MODULE .. MixLineNames.Stat.GreatSets .. " is not in Kit.Profile.Counters: a good set counts nothing")
end

-- The attached seam carries an explicit legacy or candidate selection for every venue.
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
local work = DeckHooks.awaitWork(scope)
if work == nil then
	return
end
local bookings = work.bookings

-- ---------------------------------------------------------------- what the other systems reach
local bus = Instance.new("Folder")
bus.Name = MixLineNames.Bus.Folder
local setRatedBus = Instance.new("BindableEvent")
setRatedBus.Name = MixLineNames.Bus.SetRated
setRatedBus.Parent = bus
local crowdBus = Instance.new("BindableEvent")
crowdBus.Name = MixLineNames.Bus.Crowd
crowdBus.Parent = bus
bus.Parent = ServerStorage
scope:add(bus)

-- ---------------------------------------------------------------- the venues
local limiter = Limiter.new(MixLineArgs.gaps(), say)

local function allowed(player: Player, verb: string): boolean
	return limiter.allow(player, MixLineArgs.actOf(verb), os.clock())
end

local function playerOf(id: number): Player?
	return Players:GetPlayerByUserId(id)
end

local entries = MixVenues.enabled(MixVenues.build(Kit :: MixVenues.KitView))
-- the guest set flag's attribute name, from DalbitClub's GuestSetFlag found by name once: nil (warned) while the club or the
-- module is missing or fails to load, so the club never stops this script loading
local GUEST_SET_FLAG = "GuestSetFlag" -- the module's name in ServerScriptService.DalbitClub: its one definition here
local function guestFlagName(): string?
	local ok, found = pcall(function(): string?
		local ClubNames = require(ReplicatedStorage.DalbitClub.ClubNames)
		local club = ServerScriptService:FindFirstChild(ClubNames.Inst.DalbitClub)
		local module = if club ~= nil then club:FindFirstChild(GUEST_SET_FLAG) else nil
		if module == nil then
			return nil
		end
		return (require(module :: ModuleScript) :: GuestSetFlagT).Attr
	end)
	local name = if ok and type(found) == "string" then found else nil
	if name == nil then
		say(
			"guestFlag",
			MODULE
				.. "DalbitClub's GuestSetFlag was not found ("
				.. tostring(found)
				.. "): a guest set never pauses ECLIPSE's line"
		)
	end
	return name
end

-- each venue's closed feed, server only: ECLIPSE's reads the club event's and the guest set's attributes (MixClubFeed); a
-- missing folder means ClubLife is not running, so there is neither and the line stays open
local clubEvent = Kit.ClubLife.Event
local clubFeed: MixClubFeed.Names = { event = clubEvent.event, guest = guestFlagName() }
local closedFeeds: { [MixVenueNames.VenueId]: () -> boolean } = {
	[MixVenueNames.Id.Eclipse] = function(): boolean
		local clubState = ServerStorage:FindFirstChild(clubEvent.folder)
		if clubState == nil then
			return MixClubFeed.closed(nil, clubFeed)
		end
		return MixClubFeed.closed(function(name: string): unknown
			return clubState:GetAttribute(name)
		end, clubFeed)
	end,
}
for _, entry in entries do
	entry.closed = closedFeeds[entry.id]
end
-- the shared request and rated remotes, by the names an entry gives (the hall's: MixNames.Remote's); the other venues use them
local requestName, ratedName = MixNames.Remote.Request, MixNames.Remote.Rated
for _, entry in entries do
	local request, rated = entry.names.request, entry.names.rated
	if request ~= nil and rated ~= nil then
		requestName, ratedName = request, rated
		break
	end
end
local remotes = MixDecksEnv.remotes(requestName, ratedName)
scope:add(remotes.request)
scope:add(remotes.rated)

-- each venue's share of the request remote, by venue id (MixDecks' handler), set as each venue's decks connect
local deckHandlers: { [MixVenueNames.VenueId]: (player: Player, raw: unknown) -> () } = {}
-- the built venues, in MixVenues' order, and by id
local order: { MixVenueNames.VenueId } = {}
local linesByZone: { [string]: MixLine.MixLine } = {}
local venues: { [MixVenueNames.VenueId]: MixVenue.Venue } = {}

local function statusAt(venue: MixVenue.Venue, id: number): MixVenueLine.Status
	return { venue = venue.id, state = venue.line.stateOf(id), phase = venue.line.seatOf(id).phase }
end

-- the venue a player's request goes to (set once the venues and presence are built)
local venueOf: (id: number) -> MixVenue.Venue? = function(_id: number): MixVenue.Venue?
	return nil
end

-- one DJ line at a time across venues (MixVenueLine.join): refused while the player holds a turn elsewhere (the refusal
-- Refusal.OtherVenue reaches them through the line that owns their own attributes, venueOf's: LEAVE THE DECKS FIRST), else every
-- other line they wait in is left first
local function mayJoin(target: MixVenueNames.VenueId, id: number): boolean
	local others: { MixVenueLine.Status } = {}
	for _, venueId in order do
		if venueId ~= target then
			table.insert(others, statusAt(venues[venueId], id))
		end
	end
	local join = MixVenueLine.join(target, others)
	if join.refusedBy ~= nil then
		say(
			"join:" .. target,
			MODULE
				.. tostring(id)
				.. " holds a turn at "
				.. join.refusedBy
				.. ", so "
				.. target
				.. "'s line refuses them"
		)
		local owner = venueOf(id)
		if owner ~= nil then
			owner.line.refuse(id, MixLineNames.Refusal.OtherVenue)
		end
		return false
	end
	for _, venueId in join.leave do
		venues[venueId].line.leaveLine(id)
	end
	return true
end

-- the line chip's deck's one claim, held while any venue's decks hold theirs
local claim = MixVenueShare.counted(DeckHooks.claimHall)

local plans: { [MixVenueNames.VenueId]: unknown } = {}
for _, entry in entries do
	local plan = MixVenueProbe.plan(entry, say)
	if plan ~= nil then
		plans[entry.id] = plan
	end
end
for _, entry in entries do
	local plan = plans[entry.id]
	local venue = MixVenue.build(entry, {
		kit = Kit,
		plan = Plan,
		show = if plan ~= nil then plan :: MixVenues.ShowPlan else nil,
		profile = ProfileApi,
		bookings = bookings,
		say = say,
		limiter = limiter,
		setRated = setRatedBus,
		crowd = crowdBus,
		remotes = remotes,
		connect = function(venueId, handler)
			deckHandlers[venueId] = handler
			return function()
				if deckHandlers[venueId] == handler then
					deckHandlers[venueId] = nil
				end
			end
		end,
		mayJoin = mayJoin,
		claim = claim,
		owns = function(venueId, id)
			local owner = venueOf(id)
			return owner ~= nil and owner.id == venueId
		end,
	}, lineChip)
	if venue ~= nil then
		table.insert(order, venue.id)
		venues[venue.id] = venue
		linesByZone[entry.zone] = venue.line
		scope:add(venue.destroy)
	end
end
local hall = venues[MixVenueNames.Id.Hall]
if hall == nil then
	warn(MODULE .. "the hall's venue was not built, so the hall player DJ stays off")
	scope:clean()
	return
end

-- ---------------------------------------------------------------- presence, once per tick
local presence = MixVenuePresence.new()
local absence = MixLineAbsence.new()
MixAbsenceWatch.bind(absence, scope)
scope:add(presence.connect(function(player: Player, from: MixVenueNames.VenueId?, to: MixVenueNames.VenueId?)
	local left = if from ~= nil then venues[from] else nil
	if left ~= nil then
		left.line.setInHall(player.UserId, false)
	end
	local entered = if to ~= nil then venues[to] else nil
	if entered ~= nil then
		entered.line.setInHall(player.UserId, true)
	end
end))
local builtEntries: { MixVenues.Entry } = {}
for _, entry in entries do
	if venues[entry.id] ~= nil then
		table.insert(builtEntries, entry)
	end
end
local venueAt = MixVenueProbe.new(builtEntries, workspace, say, {
	inside = RoomAt.inside,
	rooms = RoomAt.rooms,
	box = MixPresence.building(function(p: Vector3): (number, number, number)
		return BuildingFrame.toPlate(Kit.Building, p)
	end, Plan),
	path = { PlaceNames.Root, PlaceNames.Building, BuildNames.Sound.Folder, BuildNames.Templates.MusicRooms },
	names = BuildNames.MusicRooms,
}, plans)

-- the venue a player's request goes to: the one whose line holds them, else the one they stand in, else the first
venueOf = function(id: number): MixVenue.Venue?
	local player = playerOf(id)
	local routed = MixVenueLine.venueOf(order, function(venueId)
		return MixVenueLine.holds(statusAt(venues[venueId], id))
	end, if player ~= nil then presence.of(player) else nil)
	return if routed ~= nil then venues[routed] else nil
end

-- ---------------------------------------------------------------- the player's requests
scope:add(remotes.request.OnServerEvent:Connect(function(player: Player, payload: unknown)
	local venue = venueOf(player.UserId)
	if venue == nil then
		return
	end
	-- the decks' verbs are MixDecks' to check
	local decksHandler = deckHandlers[venue.id]
	if decksHandler ~= nil then
		decksHandler(player, payload)
	end
	local request, why = MixLineArgs.parse(payload)
	if request == nil then
		-- a verb that is not the line's is MixDecks' to check
		if why ~= MixNames.Reject.Verb then
			say(
				"request:" .. tostring(why),
				MODULE .. player.Name .. " sent a bad line request (" .. tostring(why) .. ")"
			)
		end
		return
	end
	if request.guest ~= nil and playerOf(request.guest) == nil then
		say("guest", MODULE .. player.Name .. " invited a player who is not in the server")
		return
	end
	if allowed(player, request.verb) then
		MixLineAct.request(venue.line, player.UserId, request)
	end
end))

-- ---------------------------------------------------------------- the WORK chip and the staff tools
scope:add(DeckHooks.bind({
	voteShift = function(player, leave)
		if bookings ~= nil then
			return false
		end
		local id = player.UserId
		for _, venueId in order do
			local line = venues[venueId].line
			if line.pendingVote(id) then
				if leave then
					line.seatEnded(id, MixLineRules.SeatEnd.Asked)
				end
				return true
			end
		end
		return false
	end,
	line = function(player)
		if allowed(player, MixNames.Verb.JoinLine) then
			hall.line.join(player.UserId)
		end
	end,
	remove = function(_staff, bar, zone, tenure)
		local sync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
		local handed = sync ~= nil and sync:GetAttribute(SoundNames.Prefix.Handed .. zone) == true
		if not MixLine.removeAt(linesByZone, zone, handed, tenure, bar) then
			say("expiredDj", MODULE .. "staff DJ removal expired before it reached the selected set")
		end
	end,
	stopped = function(player, token)
		if bookings ~= nil then
			if token ~= nil and bookings.matches(token, player) then
				for _, venueId in order do
					venues[venueId].line.seatEnded(player.UserId, MixLineRules.SeatEnd.ShiftEnded, token)
				end
			end
			return
		elseif token ~= nil then
			return
		end
		local venue = venueOf(player.UserId)
		if venue ~= nil then
			venue.line.seatEnded(player.UserId, MixLineRules.SeatEnd.ShiftEnded)
		end
	end,
}))

-- ---------------------------------------------------------------- the clocks and the venues
local areaAttribute = Kit.DjLine.MusicAreaAttribute

-- the DJ LINE disc's presence attribute: the venue's id while in a venue off its decks, nil (cleared) otherwise
local function showArea(player: Player, venueId: MixVenueNames.VenueId?)
	local venue = if venueId ~= nil then venues[venueId] else nil
	local value = if venue ~= nil and MixLineDisc.shown(true, venue.line.stateOf(player.UserId)) then venue.id else nil
	if player:GetAttribute(areaAttribute) ~= value then
		player:SetAttribute(areaAttribute, value)
	end
end
-- the venue whose line writes each player's own attributes; as it changes the old one's are cleared
local owners = MixVenueShare.owners(function(was: MixVenueNames.VenueId, id: number)
	venues[was].release(id)
end)
local function syncOwner(id: number)
	local venue = venueOf(id)
	owners.sync(id, if venue ~= nil then venue.id else nil)
end
scope:add(Players.PlayerRemoving:Connect(function(player: Player)
	local current = playerOf(player.UserId)
	if bookings ~= nil and current ~= nil and current ~= player then
		limiter.forget(player)
		return
	end
	owners.forget(player.UserId)
	for _, venueId in order do
		local venue = venues[venueId]
		local token = venue.line.seatOf(player.UserId).token
		if bookings == nil then
			venue.line.seatEnded(player.UserId, MixLineRules.SeatEnd.Left)
		elseif token == nil or bookings.matches(token, player) then
			venue.line.seatEnded(player.UserId, MixLineRules.SeatEnd.Left, token)
		end
		venue.forget(player)
	end
	presence.forget(player)
	limiter.forget(player)
end))
local ticking = task.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			local at, placed = venueAt(player)
			local role: MixVenueNames.VenueId? = nil -- the venue whose line holds this player's role
			for _, venueId in order do
				if MixVenueLine.holds(statusAt(venues[venueId], player.UserId)) then
					role = venueId
					break
				end
			end
			local absent = absence.absent(player.UserId, placed, at, role)
			for _, venueId in order do
				venues[venueId].line.setAbsent(player.UserId, absent)
			end
			presence.set(player, at)
			syncOwner(player.UserId)
			showArea(player, at)
		end
		for _, venueId in order do
			local venue = venues[venueId]
			venue.poll()
			venue.line.tick()
		end
		task.wait(MixLineConfig.Tick.Seconds)
	end
end)
scope:add(function()
	task.cancel(ticking)
	for _, player in Players:GetPlayers() do
		showArea(player, nil)
	end
end)
