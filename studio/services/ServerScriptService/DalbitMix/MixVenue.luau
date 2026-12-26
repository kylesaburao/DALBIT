--!strict
-- MixVenue: one venue's player DJ, built from its MixVenues entry (brief 61 items 140 and 146 to 148): its decks (MixDecks over
-- MixDecksEnv with the venue's state name, beat analysis and claim), its line (MixLine over MixLineDecks, publishing on the venue's
-- strip Configuration), where a player who takes its decks stands (MixLineSpot.stand over the entry's booth, MixLineStand), its
-- console prompt (the JOIN point's part, and a second at the decks where the booth has a deck prompt: one press handler for
-- both), and the seams by user id. Roblox glue; Mix.server keeps what the venues share (the limiter, the bus, DeckHooks'
-- one bind, the request router, presence and the tick) and builds one MixVenue per enabled entry.
--   MixVenue.build(entry, shared, chip) -> Venue?   chip: the WorkConfig chip the line seats (its id and word: the one DJ chip,
--       HallDj, for every venue); nil, said once, when the entry's booth cannot be derived (its show plan is missing). The venue's
--       line is MixLine's, with join first asking shared.mayJoin (one DJ line at a time across venues: MixVenueLine.join). The
--       turn cap reads the longest length among the venue zone's Kit.Sound.Playlists tracks through the decks' track reader;
--       with none analysed it warns once and MixConfig.Turn.CapFallbackTrackSeconds stands in. SetRated fires with the venue's
--       zone. Per entry:
--       - the seat: the entry's retiresNpc (MixLine's Deps; false, every DJ books beside the chip's NPC DJ) and the shift's
--         word shown as a seat ends (entry.djWord, else the chip's);
--       - the claim: shared.claim, the line chip's deck's one claim (DeckHooks.claimHall, counted over the venues), held while
--         any venue's decks are taken;
--       - a CLEAN's HYPE: the entry's hype (MixVenues: the hall's DeckHooks.hype; HANMADANG and ECLIPSE have none, by design);
--       - the crowd bus: every venue's crowd fires it with the rating word and the venue's zone (MixVenues.crowd);
--       - the pause: entry.closed (the server's feed, Mix.server's; nil: open always) read by poll, which pauses or resumes the
--         line (MixLine.setClosed) only when its answer changes (MixVenues.closedPoll);
--       - the booth's points (stand, exit, prompt, deckPrompt) mapped to the world by the venue's place: a Room venue (the hall, ECLIPSE: the
--         Building's music rooms, MixVenueNames.Presence.Room) through the building frame (BuildingFrame.toWorld in
--         Kit.Building), a show venue (HANMADANG, on the site) by Kit.world;
--       - the stand: MixLineSpot.stand over the booth, a guest booth.side aside (else MixConfig.B2b.GuestOffsetStuds); a seat
--         that ends (MixLine's carryOff) carries the player to booth.exit when the booth has one;
--       - the players' own attributes: written only while shared.owns(venue, id) (MixLinePublish's owns), cleared by release,
--         with MixVenueNames.Attr.LineVenue the venue's id while its line holds the player (MixVenueLine.holds);
--       - the show deck (entry.showDeck): MixShowDeckFeed fed on each tick of the decks (MixDecks' sampled), reset as each
--         turn takes the decks, its ShowDeck (a MixNames.Deck id, nil for none) and ShowAt (server time) set on the decks'
--         state Configuration (entry.names.state) when they change.
--   Venue: id, line (the guarded MixLine), release(id) (the line's player attributes cleared: MixLinePublish's release),
--       forget(player) (the decks forget a player who left), poll() (the closed feed read, once per Mix.server tick), destroy()
-- Types: Venue, Shared. ModuleScript at ServerScriptService.DalbitMix.MixVenue. Runtime only: its parts are tested on their own
-- (tests/mix_line.luau, mix_decks.luau, mix_presence.luau, ReplicatedStorage's mix_venues.luau and mix_line_stand.luau).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame) -- Kit's sibling (shared.kit is DalbitBuild's)

local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local HallDj = require(ReplicatedStorage.DalbitSky.HallDj)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local DeckHooks = require(ServerScriptService.DalbitWork.DeckHooks)
local MixConfig = require(ReplicatedStorage.DalbitMix.MixConfig)
local MixLineNames = require(ReplicatedStorage.DalbitMix.MixLineNames)
local MixLineRules = require(ReplicatedStorage.DalbitMix.MixLineRules)
local MixLineSpot = require(ReplicatedStorage.DalbitMix.MixLineSpot)
local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixShowDeckFeed = require("../../ReplicatedStorage/DalbitMix/MixShowDeckFeed")
local MixState = require("../../ReplicatedStorage/DalbitMix/MixState")
local MixVenueLine = require("../../ReplicatedStorage/DalbitMix/MixVenueLine")
local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenues = require("../../ReplicatedStorage/DalbitMix/MixVenues")
local MixDecks = require("./MixDecks")
local MixDecksEnv = require("./MixDecksEnv")
local MixLine = require("./MixLine")
local MixLineAct = require("./MixLineAct")
local MixLineDecks = require("./MixLineDecks")
local MixLinePay = require("./MixLinePay")
local MixLinePrompt = require("./MixLinePrompt")
local MixLineProbe = require("./MixLineProbe")
local MixLinePublish = require("./MixLinePublish")
local MixLineStand = require("./MixLineStand")
local MixLineTypes = require("./MixLineTypes")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))

export type Shared = {
	bookings: typeof(DeckHooks.bookings()),
	kit: KitT,
	plan: PlanT,
	show: MixVenues.ShowPlan?, -- the entry's show plan (MixVenueProbe.plan), nil for the hall
	profile: ProfileApiT,
	say: SayOnce.Say,
	limiter: Limiter.Limiter<Player>,
	setRated: BindableEvent,
	crowd: BindableEvent,
	remotes: MixDecksEnv.Remotes,
	-- the venue's share of the request remote: Mix.server's router calls handler for the players it routes to the venue
	connect: (venue: MixVenueNames.VenueId, handler: (player: Player, raw: unknown) -> ()) -> () -> (),
	-- one DJ line at a time: whether the player may join this venue's line now (any other line they wait in is left first)
	mayJoin: (venue: MixVenueNames.VenueId, id: number) -> boolean,
	-- the line chip's deck's claim, counted over the venues (DeckHooks.claimHall while any holds); returns the unclaim
	claim: () -> () -> (),
	-- whether this venue's line writes the player's own attributes now (the venue their requests go to)
	owns: (venue: MixVenueNames.VenueId, id: number) -> boolean,
}
export type Venue = {
	id: MixVenueNames.VenueId,
	line: MixLine.MixLine,
	release: (id: number) -> (),
	forget: (player: Player) -> (),
	poll: () -> (),
	destroy: () -> (),
}

local MODULE = "DalbitMix.MixVenue: "

local MixVenue = {}

-- ---------------------------------------------------------------- the seams, by user id
local function playerOf(id: number): Player?
	return Players:GetPlayerByUserId(id)
end

local function nameOf(id: number): string
	local player = playerOf(id)
	if player == nil then
		return tostring(id)
	end
	return string.upper(player.DisplayName)
end

local function idsOf(players: { Player }): { number }
	local ids: { number } = {}
	for _, player in players do
		table.insert(ids, player.UserId)
	end
	return ids
end

-- DeckHooks.renew (a rollover's fresh shift) is optional: the line unseats and seats again while it is absent
type RenewHooks = { renew: ((player: Player) -> boolean)? }
local renewHooks = DeckHooks :: typeof(DeckHooks) & RenewHooks

local hooks: MixLine.Hooks = {
	seat = function(id, chipId, retireNpc, apart)
		local player = playerOf(id)
		return player ~= nil and DeckHooks.bookings() == nil and DeckHooks.seat(player, chipId, retireNpc, apart)
	end,
	unseat = function(id, lineWord, outcome)
		local player = playerOf(id)
		if player ~= nil then
			DeckHooks.unseat(player, lineWord, outcome)
		end
	end,
	job = function(id)
		local player = playerOf(id)
		return player ~= nil and DeckHooks.job(player)
	end,
	busy = function(id)
		local player = playerOf(id)
		return player ~= nil and DeckHooks.busy(player)
	end,
	may = function(id)
		local player = playerOf(id)
		if player == nil then
			return false
		end
		-- DeckHooks.may can yield for Work's attach: a player who left meanwhile is no longer asked about
		return DeckHooks.may(player, MixLineNames.Role.Dj) and playerOf(id) ~= nil
	end,
	renew = if renewHooks.renew ~= nil
		then function(id)
			local player = playerOf(id)
			local renew = renewHooks.renew
			return player ~= nil and renew ~= nil and renew(player)
		end
		else nil,
}

-- the venue's beat analysis by its MixVenues selector, required only for a venue that is built
local function analysisOf(entry: MixVenues.Entry): MixDecksEnv.Analysis
	if entry.analysis == MixVenueNames.Analysis.Show then
		return require(ReplicatedStorage.DalbitClub.Show.TrackData)
	end
	return require(ReplicatedStorage.DalbitClub.HallTrackData)
end

-- the show deck: fed on each tick of the decks, its changes set on the decks' state Configuration
local function showDeckFeed(
	entry: MixVenues.Entry,
	say: SayOnce.Say,
	track: (key: string) -> MixDecks.TrackInfo?
): (MixShowDeckFeed.Feed, (mix: MixState.MixState, now: number) -> ())
	local feed = MixShowDeckFeed.new()
	local Attr = MixVenueNames.Attr
	local function trackOf(key: string): MixBeat.Track?
		local info = track(key)
		return if info ~= nil then info.analysis else nil
	end
	return feed,
		function(mix: MixState.MixState, now: number)
			local change = MixShowDeckFeed.sample(feed, mix, now, trackOf)
			if change == nil then
				return
			end
			local state = ReplicatedStorage:FindFirstChild(entry.names.state)
			if state == nil then
				say(
					"showdeck:" .. entry.id,
					MODULE .. entry.names.state .. " is missing, so the show deck is not published"
				)
				return
			end
			state:SetAttribute(Attr.ShowDeck, change.showDeck)
			state:SetAttribute(Attr.ShowAt, change.showAt)
		end
end

function MixVenue.build(entry: MixVenues.Entry, shared: Shared, chip: WorkConfig.Chip): Venue?
	local Kit, say, zone = shared.kit, shared.say, entry.zone
	local booth = entry.booth(shared.plan, shared.show)
	if booth == nil then
		say("booth:" .. entry.id, MODULE .. entry.id .. " has no booth in its show plan, so its player DJ stays off")
		return nil
	end
	local scope = Scope.new()

	-- what the clients reach: the line's strip
	local config = Instance.new("Configuration")
	config.Name = entry.names.line
	config.Parent = ReplicatedStorage
	scope:add(config)

	-- the booth's plan points to the world: a Room venue's on the Building, through its frame; a show venue's on the site
	local onBuilding = entry.presence == MixVenueNames.Presence.Room
	local function world(x: number, y: number, z: number): Vector3
		if onBuilding then
			return BuildingFrame.toWorld(Kit.Building, x, y, z)
		end
		return Kit.world(x, y, z)
	end
	local spot = world(booth.stand.DJ_SPOT[1], booth.stand.DJ_SPOT[2], booth.stand.Z_MAIN)

	-- a player who takes the decks stands at the booth's spot facing the decks, a back to back guest beside it, and at a
	-- handover the outgoing pair steps back to the booth's rear (MixLineSpot.stand, MixLineStand)
	local standAt = MixLineStand.new(world)
	local side = if booth.side ~= nil then booth.side else MixConfig.B2b.GuestOffsetStuds
	local standOffsets = { side = side, rear = MixConfig.Handover.RearStuds }
	local place: MixLineTypes.Place = function(id, slot)
		local player = playerOf(id)
		if player ~= nil then
			standAt(player, MixLineSpot.stand(booth.stand, slot, standOffsets))
		end
	end
	-- any seat end leaves the booth: the player is carried to the booth's exit, when it has one
	local exit = booth.exit
	local carryOff = if exit ~= nil
		then function(id: number)
			local player = playerOf(id)
			if player ~= nil then
				standAt(player, exit)
			end
		end
		else nil
	local function distanceToSpot(id: number): number?
		local player = playerOf(id)
		local character = if player ~= nil then player.Character else nil
		local root = if character ~= nil then character.PrimaryPart else nil
		if root == nil then
			return nil
		end
		local away = root.Position - spot
		return Vector3.new(away.X, 0, away.Z).Magnitude
	end

	-- MixDecks' callbacks reach the line through this, set below once both exist
	local line: MixLine.MixLine? = nil

	-- the venue zone's playlist tracks
	local zoneKeys: { string }? = (Kit :: WorkConfig.KitView).Sound.Playlists[zone]

	-- the next shuffle track of the venue's zone, for the house's fill
	local function nextTrack(): string?
		local keys = zoneKeys
		if keys == nil or #keys == 0 then
			say(
				"tracks",
				MODULE .. "Kit.Sound.Playlists has no tracks for " .. zone .. ", so the house cannot fill silence"
			)
			return nil
		end
		return keys[math.random(#keys)]
	end

	local env = MixDecksEnv.runtime({
		playlists = MixLineProbe.playlists(ServerScriptService, zone, say),
		nextTrack = nextTrack,
		state = entry.names.state,
		analysis = analysisOf(entry),
		claim = shared.claim,
		remotes = shared.remotes,
		connect = function(handler)
			return shared.connect(entry.id, handler)
		end,
		hype = entry.hype,
	})
	local feed, sampled = nil, nil
	if entry.showDeck then
		feed, sampled = showDeckFeed(entry, say, env.track)
	end

	-- the turn cap's longest track: the longest length among the venue zone's playlist tracks the decks can load
	local function longestTrack(): number?
		local keys: { string } = if zoneKeys ~= nil then zoneKeys else {}
		local longest = MixLineRules.longestTrack(keys, function(key)
			local info = env.track(key)
			return if info ~= nil then info.duration else nil
		end)
		if longest == nil then
			say(
				"longest",
				MODULE
					.. "no Kit.Sound.Playlists."
					.. zone
					.. " track has an analysis, so the turn cap uses MixConfig.Turn.CapFallbackTrackSeconds"
			)
		end
		return longest
	end

	local bookings = shared.bookings
	local realDecks = MixDecks.new({
		env = env,
		onRated = function(deckId, rating, owners)
			if line ~= nil then
				if bookings ~= nil then
					for _, player in owners do
						local token = line.seatOf(player.UserId).token
						if token == nil or not bookings.matches(token, player) then
							return
						end
					end
				end
				line.onRated(deckId, rating, idsOf(owners))
			end
		end,
		onLouder = function(deckId)
			if line ~= nil then
				line.onLouder(deckId)
			end
		end,
		onFilled = function(deckId)
			if line ~= nil then
				line.onFilled(deckId)
			end
		end,
		onRequest = function(player)
			if line ~= nil then
				line.onRequest(player.UserId)
			end
		end,
		sampled = sampled,
	})
	scope:add(function()
		realDecks:destroy()
	end)
	local decks = MixLineDecks.wrap(realDecks, playerOf, say)
	local showFeed = feed
	if showFeed ~= nil then
		-- each turn's take starts the show deck afresh
		local take = decks.take
		decks = table.clone(decks)
		decks.take = function(self, owner)
			local taken = take(self, owner)
			if taken then
				MixShowDeckFeed.reset(showFeed)
			end
			return taken
		end
	end
	local publish, release = MixLinePublish.new(config, playerOf, function(id)
		return shared.owns(entry.id, id)
	end, {
		id = entry.id,
		holds = function(id: number): boolean
			local current = line
			return current ~= nil
				and MixVenueLine.holds({
					venue = entry.id,
					state = current.stateOf(id),
					phase = current.seatOf(id).phase,
				})
		end,
	})

	-- SoundSync already drives the staff row's refresh. Only Mix owns its tenure.
	local attribute = HallDj.TenurePrefix .. zone
	local function publishTenure(value: number?)
		local sync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
		if sync ~= nil and sync:GetAttribute(attribute) ~= value then
			sync:SetAttribute(attribute, value)
		end
	end
	scope:add(function()
		publishTenure(nil)
	end)
	local real = MixLine.new({
		candidate = if bookings ~= nil then MixLineTypes.bind(bookings, zone, playerOf) else nil,
		mint = function()
			return HttpService:GenerateGUID(false)
		end,
		decks = decks,
		hooks = hooks,
		outcomes = DeckHooks.Outcome,
		pay = MixLinePay.new({
			store = Kit.Store,
			earn = Kit.Profile.Earn,
			staffAttribute = Kit.Atmosphere.Staff.attribute,
			attribute = function(id, name)
				local player = playerOf(id)
				return if player ~= nil then player:GetAttribute(name) else nil
			end,
		}),
		chipId = chip.id,
		lineWord = if entry.djWord ~= nil then entry.djWord else chip.word,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		nameOf = nameOf,
		bump = function(id, stat, source)
			local player = playerOf(id)
			return player ~= nil and shared.profile.bump(player, stat, 1, source)
		end,
		setRated = function(id, setWord, source)
			local player = playerOf(id)
			if player ~= nil then
				shared.setRated:Fire(player, setWord, zone, source.token, source.at)
			end
		end,
		crowd = MixVenues.crowd(entry, function(rating, crowdZone)
			shared.crowd:Fire(rating, crowdZone)
		end),
		distanceToSpot = distanceToSpot,
		place = place,
		publish = function(strip, mine, panel)
			local current = line
			publishTenure(if current ~= nil then current.tenure() else nil)
			publish(strip, mine, panel)
		end,
		say = say,
		longestTrackSeconds = longestTrack(),
		retiresNpc = entry.retiresNpc,
		carryOff = carryOff,
	})
	-- one DJ line at a time: every join (the remote's, the prompt's and the WORK chip's) asks first
	local guarded = table.clone(real)
	guarded.join = function(id: number)
		if shared.mayJoin(entry.id, id) then
			real.join(id)
		end
	end
	line = guarded
	local mixLine = guarded

	-- the console prompt stands at the booth's prompt point and, where the booth has one, at its deck prompt point too, each
	-- mapped to the world as the venue's other points, with one press handler
	local console = Instance.new("Folder")
	console.Name = entry.names.console
	console.Parent = workspace
	scope:add(console)
	local function onPress(player: Player)
		MixLineAct.press(mixLine, player.UserId, function(act: string): boolean
			return shared.limiter.allow(player, act, os.clock())
		end)
	end
	local Console = MixLineNames.Console
	local points: { { name: string, at: MixVenues.Point3 } } = { { name = Console.Part, at = booth.prompt } }
	if booth.deckPrompt ~= nil then
		table.insert(points, { name = Console.DeckPart, at = booth.deckPrompt })
	end
	for _, point in points do
		scope:add(MixLinePrompt.create(console, point.name, world(point.at[1], point.at[2], point.at[3]), onPress))
	end

	return {
		id = entry.id,
		line = mixLine,
		release = release,
		forget = function(player: Player)
			realDecks:forget(player)
		end,
		poll = MixVenues.closedPoll(entry, mixLine.setClosed),
		destroy = function()
			if bookings ~= nil then
				mixLine.shutdown()
			end
			scope:clean()
		end,
	}
end

return table.freeze(MixVenue)
