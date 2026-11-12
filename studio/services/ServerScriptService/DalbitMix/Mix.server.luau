--!strict
-- Mix: the hall player DJ's server runtime, thin wiring (docs/detail-notes/61/dj-workflow.md, brief 61 items 77 to 93). It builds
-- MixDecks (the decks and the mixer) and MixLine (the line, the turns, B2B, the vote), claims the hall's DJ chip and binds
-- DalbitWork's DeckHooks (line: a press of the WORK chip's JOIN DJ LINE, remove: the staff tools' REMOVE DJ, stopped: a shift that
-- ended outside the line, fed to the line as SeatEnd.ShiftEnded; a player leaving the server is SeatEnd.Left), makes the console
-- prompt and the line's remote, publishes the strip and each player's view, and ticks the clocks and the hall's presence. The logic
-- is MixLine's (MixLineRules under it; MixLineSpot places the console prompt and where a player who takes the decks stands;
-- MixPresence the music zone a point is in); the glue modules are MixLinePrompt, MixLinePublish,
-- MixLineProbe and MixLineStand (which stands the DJ at DJ_SPOT and a back to back guest MixConfig.B2b.GuestOffsetStuds beside it).
-- The turn-end card's pay is MixLinePay's: Kit.Profile.Earn with the player's play multiplier (their Pass_ attributes and STAFF,
-- Kit.Store and Kit.Atmosphere.Staff), as the profile credits it.
-- MixDecks claims the hall itself (its Env's claimHall) and takes its requests on MixNames.Remote.Request; the line's verbs
-- (MixNames.Verb's JoinLine, LeaveLine, TakeDecks, Leave, Invite, Accept, Decline, VoteStart, VoteYes, VoteNo) arrive on that same
-- RemoteEvent, which MixDecks ignores them on, and run here one per MixLineArgs' gap per player.
-- The line's turn cap reads the longest length among the hall zone's Kit.Sound.Playlists tracks, through the decks' track reader
-- (HallTrackData); with none analysed it warns once and MixConfig.Turn.CapFallbackTrackSeconds stands in.
-- Presence: each tick, whether each player's character is in the hall's music zone (MixLineProbe.presence over the Building's
-- MusicRooms with DalbitSound's RoomAt, inside the Building's box from Plan) feeds the line (setInHall: the 60 s drop, the SKIP DJ
-- voters, the B2B guests) and the Player attribute Kit.DjLine.MusicAreaAttribute, the DJ LINE disc's presence (MixLineDisc.shown:
-- true while in a music area with a DJ line and off its decks, nil otherwise; cleared when the script goes).
-- Needs of other systems, each warned once and degraded: DalbitSound's Playlists with hand and release (without them MixDecks
-- cannot take the hall), the Building's MusicRooms (without it every player in the server counts as in the hall).
-- Publishes: ReplicatedStorage.HallMixLine (MixLineNames.Strip's attributes), the Player attributes MixLineNames.Mine names and
-- Kit.DjLine.MusicAreaAttribute, and under ServerStorage.DalbitMix the BindableEvents MixLineNames.Bus names: SetRated (player,
-- set word, zone: a GOOD or GREAT SET, the Goals bus) and Crowd (rating word: NPC guests near the booth raise a glass).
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
local MixConfig = require(ReplicatedStorage.DalbitMix.MixConfig)
local MixLineConfig = require(ReplicatedStorage.DalbitMix.MixLineConfig)
local MixLineDisc = require("../../ReplicatedStorage/DalbitMix/MixLineDisc")
local MixLineNames = require(ReplicatedStorage.DalbitMix.MixLineNames)
local MixLineRules = require(ReplicatedStorage.DalbitMix.MixLineRules)
local MixLineSpot = require(ReplicatedStorage.DalbitMix.MixLineSpot)
local MixNames = require(ReplicatedStorage.DalbitMix.MixNames)
local RoomAt = require(ReplicatedStorage.DalbitSound.RoomAt)
local MixDecks = require("./MixDecks")
local MixDecksEnv = require("./MixDecksEnv")
local MixLine = require("./MixLine")
local MixLineAct = require("./MixLineAct")
local MixLineArgs = require("./MixLineArgs")
local MixLineDecks = require("./MixLineDecks")
local MixLineProbe = require("./MixLineProbe")
local MixLinePrompt = require("./MixLinePrompt")
local MixLinePay = require("./MixLinePay")
local MixLinePublish = require("./MixLinePublish")
local MixLineStand = require("./MixLineStand")
local MixLineTypes = require("./MixLineTypes")
local MixPresence = require("./MixPresence")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))

local MODULE = "DalbitMix.Mix: "
local say = SayOnce.new(warn)
local scope = Scope.new()

local build = ServerStorage:WaitForChild(PlaceNames.Build)
local Kit = require(build:WaitForChild(PlaceNames.Kit)) :: KitT
local Plan = require(build:WaitForChild(PlaceNames.Plan)) :: PlanT
local ProfileApi =
	require(ServerScriptService:WaitForChild(WorkPaths.ProfileServer):WaitForChild(WorkPaths.ProfileApi)) :: ProfileApiT

-- the hall's DJ chip: the one chip a DJ line takes over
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
local zone = MixConfig.Audio.HallZone
if table.find(Kit.Profile.Counters, MixLineNames.Stat.GreatSets) == nil then
	say("stat", MODULE .. MixLineNames.Stat.GreatSets .. " is not in Kit.Profile.Counters: a good set counts nothing")
end

-- ---------------------------------------------------------------- what the clients and the other systems reach
local config = Instance.new("Configuration")
config.Name = MixLineNames.State.Name
config.Parent = ReplicatedStorage
scope:add(config)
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

local spot = Kit.world(Plan.DJ_SPOT[1], Plan.DJ_SPOT[2], Plan.Z_MAIN)

-- a player who takes the decks stands at DJ_SPOT facing the decks, a back to back guest beside it, and at a handover the outgoing
-- pair steps back to the booth's rear (MixLineSpot.stand, MixLineStand)
local standAt = MixLineStand.new(Kit.world)
local standOffsets = { side = MixConfig.B2b.GuestOffsetStuds, rear = MixConfig.Handover.RearStuds }
local place: MixLineTypes.Place = function(id, side)
	local player = playerOf(id)
	if player ~= nil then
		standAt(player, MixLineSpot.stand(Plan, side, standOffsets))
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

-- MixDecks' callbacks reach the line through this, set below once both exist
local line: MixLine.MixLine? = nil

local function idsOf(players: { Player }): { number }
	local ids: { number } = {}
	for _, player in players do
		table.insert(ids, player.UserId)
	end
	return ids
end

-- the hall zone's playlist tracks
local hallKeys: { string }? = (Kit :: WorkConfig.KitView).Sound.Playlists[zone]

-- the next shuffle track of the hall's zone, for the house's fill
local function nextTrack(): string?
	local keys = hallKeys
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
})

-- the turn cap's longest track: the longest length among the hall zone's playlist tracks the decks can load
local function longestHallTrack(): number?
	local keys: { string } = if hallKeys ~= nil then hallKeys else {}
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
				.. " track has a hall analysis, so the turn cap uses MixConfig.Turn.CapFallbackTrackSeconds"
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

local publish = MixLinePublish.new(config, playerOf)
line = MixLine.new({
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
	chipId = lineChip.id,
	lineWord = lineChip.word,
	now = function()
		return workspace:GetServerTimeNow()
	end,
	nameOf = nameOf,
	bump = function(id, stat)
		local player = playerOf(id)
		return player ~= nil and ProfileApi.bump(player, stat, 1)
	end,
	setRated = function(id, setWord)
		local player = playerOf(id)
		if player ~= nil then
			setRatedBus:Fire(player, setWord, zone)
		end
	end,
	crowd = function(rating)
		crowdBus:Fire(rating)
	end,
	distanceToSpot = distanceToSpot,
	place = place,
	publish = publish,
	say = say,
	longestTrackSeconds = longestHallTrack(),
})
local mixLine = line :: MixLine.MixLine

-- ---------------------------------------------------------------- the player's requests
local limiter = Limiter.new(MixLineArgs.gaps(), say)

local function allowed(player: Player, verb: string): boolean
	return limiter.allow(player, MixLineArgs.actOf(verb), os.clock())
end

local remote = ReplicatedStorage:WaitForChild(MixNames.Remote.Parent):WaitForChild(MixNames.Remote.Request)
if remote:IsA("RemoteEvent") then
	scope:add(remote.OnServerEvent:Connect(function(player: Player, payload: unknown)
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
			MixLineAct.request(mixLine, player.UserId, request)
		end
	end))
else
	warn(MODULE .. MixNames.Remote.Request .. " is not a RemoteEvent, so the line's requests are never heard")
end

-- ---------------------------------------------------------------- the console, the WORK chip and the staff tools
local console = Instance.new("Folder")
console.Name = MixLineNames.Console.Folder
console.Parent = workspace
scope:add(console)
-- the prompt stands on the console's hall side at a standing player's middle (MixLineSpot); Kit.world maps it to the world
local promptAt = MixLineSpot.prompt(Plan, MixLineConfig.Prompt.FrontGap)
scope:add(MixLinePrompt.create(console, Kit.world(promptAt[1], promptAt[2], promptAt[3]), function(player)
	if limiter.allow(player, MixLineArgs.Act.JoinLeave, os.clock()) then
		MixLineAct.prompt(mixLine, player.UserId)
	end
end))

scope:add(DeckHooks.bind({
	line = function(player)
		if allowed(player, MixNames.Verb.JoinLine) then
			mixLine.join(player.UserId)
		end
	end,
	remove = function(_staff, bar)
		mixLine.remove(bar)
	end,
	stopped = function(player)
		mixLine.seatEnded(player.UserId, MixLineRules.SeatEnd.ShiftEnded)
	end,
}))

-- ---------------------------------------------------------------- the clocks and the hall
local inZone = MixLineProbe.presence(workspace, say, {
	inside = RoomAt.inside,
	box = MixPresence.building(Kit.world, Plan),
	path = { PlaceNames.Root, PlaceNames.Building, BuildNames.Sound.Folder, BuildNames.Templates.MusicRooms },
	names = BuildNames.MusicRooms,
})
local areaAttribute = Kit.DjLine.MusicAreaAttribute

-- the DJ LINE disc's presence attribute: true while in the area off the decks, nil (cleared) otherwise
local function showArea(player: Player, inArea: boolean)
	local value = if MixLineDisc.shown(inArea, mixLine.stateOf(player.UserId)) then true else nil
	if player:GetAttribute(areaAttribute) ~= value then
		player:SetAttribute(areaAttribute, value)
	end
end
scope:add(Players.PlayerRemoving:Connect(function(player: Player)
	mixLine.seatEnded(player.UserId, MixLineRules.SeatEnd.Left)
	realDecks:forget(player)
	limiter.forget(player)
end))
local ticking = task.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			local inHall = inZone(player, zone)
			mixLine.setInHall(player.UserId, inHall)
			showArea(player, inHall)
		end
		mixLine.tick()
		task.wait(MixLineConfig.Tick.Seconds)
	end
end)
scope:add(function()
	task.cancel(ticking)
	for _, player in Players:GetPlayers() do
		showArea(player, false)
	end
end)
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
