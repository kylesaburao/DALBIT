--!strict
-- MixVenue: one venue's player DJ, built from its MixVenues entry (brief 61 items 140 and 146 to 148): its decks (MixDecks over
-- MixDecksEnv with the venue's state name, beat analysis and claim), its line (MixLine over MixLineDecks, publishing on the venue's
-- strip Configuration), where a player who takes its decks stands (MixLineSpot.stand over the entry's booth, MixLineStand), its
-- console prompt, and the seams by user id. Roblox glue; Mix.server keeps what the venues share (the limiter, the bus, DeckHooks'
-- one bind, the request router, presence and the tick) and builds one MixVenue per enabled entry.
--   MixVenue.build(entry, shared, chip) -> Venue?   chip: the WorkConfig chip the line seats (its id and word); nil, said once,
--       when the entry's booth cannot be derived (its show plan is missing). The venue's line is MixLine's, with join first asking
--       shared.mayJoin (one DJ line at a time across venues: MixVenueLine.join). The turn cap reads the longest length among the
--       venue zone's Kit.Sound.Playlists tracks through the decks' track reader; with none analysed it warns once and
--       MixConfig.Turn.CapFallbackTrackSeconds stands in. SetRated fires with the venue's zone.
--   Venue: id, line (the guarded MixLine), forget(player) (the decks forget a player who left), destroy()
-- Types: Venue, Shared. ModuleScript at ServerScriptService.DalbitMix.MixVenue. Runtime only: its parts are tested on their own
-- (tests/mix_line.luau, mix_decks.luau, mix_presence.luau, ReplicatedStorage's mix_venues.luau and mix_line_stand.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local DeckHooks = require(ServerScriptService.DalbitWork.DeckHooks)
local MixConfig = require(ReplicatedStorage.DalbitMix.MixConfig)
local MixLineNames = require(ReplicatedStorage.DalbitMix.MixLineNames)
local MixLineRules = require(ReplicatedStorage.DalbitMix.MixLineRules)
local MixLineSpot = require(ReplicatedStorage.DalbitMix.MixLineSpot)
local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenues = require("../../ReplicatedStorage/DalbitMix/MixVenues")
local MixDecks = require("./MixDecks")
local MixDecksEnv = require("./MixDecksEnv")
local MixLine = require("./MixLine")
local MixLineAct = require("./MixLineAct")
local MixLineArgs = require("./MixLineArgs")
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
}
export type Venue = {
	id: MixVenueNames.VenueId,
	line: MixLine.MixLine,
	forget: (player: Player) -> (),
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
	seat = function(id, chipId, retireNpc)
		local player = playerOf(id)
		return player ~= nil and DeckHooks.seat(player, chipId, retireNpc)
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

-- the venue's claim: the hall's DJ chips stand aside for the hall's line only
local function claimOf(entry: MixVenues.Entry): () -> () -> ()
	return if entry.id == MixVenueNames.Id.Hall then DeckHooks.claimHall else MixDecksEnv.noClaim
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

	local spot = Kit.world(booth.stand.DJ_SPOT[1], booth.stand.DJ_SPOT[2], booth.stand.Z_MAIN)

	-- a player who takes the decks stands at the booth's spot facing the decks, a back to back guest beside it, and at a
	-- handover the outgoing pair steps back to the booth's rear (MixLineSpot.stand, MixLineStand)
	local standAt = MixLineStand.new(Kit.world)
	local standOffsets = { side = MixConfig.B2b.GuestOffsetStuds, rear = MixConfig.Handover.RearStuds }
	local place: MixLineTypes.Place = function(id, side)
		local player = playerOf(id)
		if player ~= nil then
			standAt(player, MixLineSpot.stand(booth.stand, side, standOffsets))
		end
	end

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
		claim = claimOf(entry),
		remotes = shared.remotes,
		connect = function(handler)
			return shared.connect(entry.id, handler)
		end,
	})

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

	local realDecks = MixDecks.new({
		env = env,
		onRated = function(deckId, rating, owners)
			if line ~= nil then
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
	})
	scope:add(function()
		realDecks:destroy()
	end)
	local decks = MixLineDecks.wrap(realDecks, playerOf, say)

	local real = MixLine.new({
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
		lineWord = chip.word,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		nameOf = nameOf,
		bump = function(id, stat)
			local player = playerOf(id)
			return player ~= nil and shared.profile.bump(player, stat, 1)
		end,
		setRated = function(id, setWord)
			local player = playerOf(id)
			if player ~= nil then
				shared.setRated:Fire(player, setWord, zone)
			end
		end,
		crowd = function(rating)
			shared.crowd:Fire(rating)
		end,
		distanceToSpot = distanceToSpot,
		place = place,
		publish = MixLinePublish.new(config, playerOf),
		say = say,
		longestTrackSeconds = longestTrack(),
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

	-- the console prompt stands at the booth's prompt point; Kit.world maps it to the world
	local console = Instance.new("Folder")
	console.Name = entry.names.console
	console.Parent = workspace
	scope:add(console)
	scope:add(
		MixLinePrompt.create(console, Kit.world(booth.prompt[1], booth.prompt[2], booth.prompt[3]), function(player)
			if shared.limiter.allow(player, MixLineArgs.Act.JoinLeave, os.clock()) then
				MixLineAct.prompt(mixLine, player.UserId)
			end
		end)
	)

	return {
		id = entry.id,
		line = mixLine,
		forget = function(player: Player)
			realDecks:forget(player)
		end,
		destroy = function()
			scope:clean()
		end,
	}
end

return table.freeze(MixVenue)
