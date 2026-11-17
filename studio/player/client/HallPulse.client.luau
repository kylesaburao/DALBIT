--!strict
-- The entrance hall's lights follow the hall mix on this client (brief 61 items 119, 130 and 131;
-- docs/detail-notes/61/hall-lights.md). Thin wiring: HallPulseRules is the behaviour, HallPulseFixtures finds and writes the
-- fixtures. While the hall zone is handed to the decks (SoundSync's Handed_<zone>) it reads the published HallMix state
-- (decoded when an attribute changes, one decode per burst) through DeckMath, MixBeat and MixJudge, and follows the
-- server's held louder deck (MixState.louder, HallPulseRules.lead). While this client owns a hall deck the state it reads is
-- the DJ's own merged state (MixEngine.state of the hall's chain, MixLocalSession.lights), so the DJ's presses light the hall
-- at once (brief 61 item 193.5), read again on each MixEngine.changed of that chain; every other client reads the published
-- state; otherwise (no player
-- DJ, after a release, or no readable state) the hall zone's house track through MusicState (HallPulseRules.source). The
-- house track, and the decks while the house holds them, drive the heights at MixConfig.Lights.HouseScale. The house
-- track's bass (its L) and rms (whether it is audible, so whether it pulses) are taken at the hall zone's MusicRooms
-- level (the Volume MusicRooms sets on the zone's music fader on this client, HallPulseRules.roomLevel and houseWeight),
-- so it doesn't pulse where that fader is 0. With that fader missing the level reads as a gap (hold, then fall) and the
-- curve's rms decides the pulses.
-- It publishes the hall's beat for the lightsticks (ProfileFxClient): the attribute MixNames.Lights.Pulse on the Folder
-- MixNames.Lights.Folder it makes under the LocalPlayer (not PlayerGui, which a respawn clears, so the Folder lasts the
-- session), HallPulseRules.published (0..1, 1 on a full-weight beat; cleared while the lights are idle or outside the
-- gate). The Folder is local to this client; it writes nothing to the server.
-- When it runs: the player is on the main floor within Config.GateRadius of DJ_FRONT (checked every Config.GateCheckSeconds), the gate
-- fades the lights from and back to the built state over FadeSeconds, and one RenderStepped connection lives only while the gate
-- is open or fading. Each deck's beat number is looked up per frame (no allocation); the decks' levels and bass are sampled
-- every MixConfig.Judge.SampleSeconds and when the state changes.
-- Absent fixtures: nothing happens, with one warning after Config.StreamWarnSeconds inside the hall gate with no fixture streamed in.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.HallPulse. Mirror of studio/player/client/HallPulse.client.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildNames = require("../DalbitShared/BuildNames")
local DeckMath = require("../DalbitMix/DeckMath")
local HallPulseFixtures = require("./HallPulseFixtures")
local HallPulseRules = require("../DalbitMix/HallPulseRules")
local ListenerClock = require("../DalbitMix/ListenerClock")
local HallTrackData = require("../DalbitClub/HallTrackData")
local Kit = require("../DalbitShared/Kit")
local MixBeat = require("../DalbitMix/MixBeat")
local MixBound = require("./MixBound")
local MixConfig = require("../DalbitMix/MixConfig")
local MixEngine = require("./MixEngine")
local MixJudge = require("../DalbitMix/MixJudge")
local MixLocalSession = require("../DalbitMix/MixLocalSession")
local MixNames = require("../DalbitMix/MixNames")
local MixState = require("../DalbitMix/MixState")
local MusicState = require("../DalbitSound/MusicState")
local PlaceNames = require("../DalbitShared/PlaceNames")
local Plan = require("../DalbitShared/Plan")
local Scope = require("../DalbitShared/Scope")
local SoundNames = require("../DalbitSound/SoundNames")

local WARN = "DalbitPlayer.HallPulse: "
local HOUSE_DECK = "House" -- the one feed's id when the house track drives the lights
local Config = MixConfig.Lights
local Deck = MixNames.Deck
-- Roblox's names: the character's root part
local ROBLOX = table.freeze({ Root = "HumanoidRootPart" })
local HANDED = SoundNames.Prefix.Handed .. MixConfig.Audio.HallZone -- SoundSync's mark: the hall zone is handed to the decks
local HALL_PLAYLIST = (Kit.Sound.Playlists :: { [string]: { string } })[MixConfig.Audio.HallZone]
-- the hall zone's music fader, beside its player (Build's Systems.Sound; MusicRooms sets its Volume)
local ROOM_FADER = HALL_PLAYLIST[1] .. BuildNames.Sound.FaderSuffix

type Feed = {
	id: string,
	track: MixBeat.Track?,
	gaps: { { startTime: number, endTime: number } }?,
	duration: number,
	bpm: number,
	pos: number,
	speed: number,
	level: number,
	bass: number,
	weight: number,
	last: number?,
	lastTime: number,
	phrase: number,
	beatSeconds: number,
}

local player = Players.LocalPlayer
-- the hall's chain (the MixVenues entry whose state is MixNames.State.Name), whose merged state MixEngine holds
local hallChain: string? = nil
for _, entry in MixBound.entries() do
	if entry.names.state == MixNames.State.Name then
		hallChain = entry.names.audio
	end
end
local params: HallPulseRules.Params = {
	flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
	capRate = Kit.Detail.FLASH_CAP_RATE,
	calmRate = Kit.Detail.FLASH_CALM_RATE,
	rest = Kit.HallLights.Rest,
	stripRest = Kit.HallLights.StripRest,
}
local gate = HallPulseRules.gate(Plan.DJ_FRONT[1], Plan.DJ_FRONT[2], Plan.Z_MAIN, Plan.Z_SOFFIT)
local scope = Scope.new()
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn(WARN .. message)
	end
end

-- Track cache: one MixBeat.Track per hall track key, built when first read.
type TrackEntry = {
	track: MixBeat.Track?,
	gaps: { { startTime: number, endTime: number } }?,
	duration: number,
	bpm: number,
}
local trackCache: { [string]: TrackEntry } = {}

local function trackOf(key: string): TrackEntry
	local cached = trackCache[key]
	if cached ~= nil then
		return cached
	end
	local analysis = HallTrackData[key]
	local entry: TrackEntry = { track = nil, gaps = nil, duration = 0, bpm = 1 }
	if analysis == nil then
		warnOnce("track " .. key, "no analysis for track " .. key .. ", the lights ignore it")
	else
		local curves = analysis.curves
		local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
		local problem = MixBeat.check(track)
		if problem ~= nil then
			warnOnce("track " .. key, "track " .. key .. " unreadable (" .. problem .. "), the lights ignore it")
		else
			entry.track, entry.duration, entry.bpm = track, analysis.duration, MixBeat.bpmOf(track)
			entry.gaps = if curves.bass ~= nil then curves.bass.gaps else nil
		end
	end
	trackCache[key] = entry
	return entry
end

-- BassFull: the 95th percentile of the hall tracks' bass, from HallTrackData.
local bassFull: number? = nil
do
	local lists: { { number } } = {}
	for _, key in HALL_PLAYLIST do
		local analysis = HallTrackData[key]
		if analysis ~= nil and analysis.curves.bass ~= nil then
			table.insert(lists, analysis.curves.bass.values)
		end
	end
	bassFull = HallPulseRules.bassFull(lists)
	if bassFull == nil or bassFull <= 0 then
		bassFull = nil
		warnOnce("bassFull", "no bass curves in the hall tracks, the lights ignore the room's level")
	end
end

local function newFeed(id: string): Feed
	return {
		id = id,
		track = nil,
		gaps = nil,
		duration = 0,
		bpm = 1,
		pos = 0,
		speed = 1,
		level = 0,
		bass = 0,
		weight = 0,
		last = nil,
		lastTime = 0,
		phrase = 0,
		beatSeconds = 1,
	}
end

local feeds: { Feed } = { newFeed(Deck.A), newFeed(Deck.B) }
local houseFeed = newFeed(HOUSE_DECK)
local houseActive: { Feed } = { houseFeed }
local active: { Feed } = feeds -- the feeds in use: both decks, or the house's one
local pulseState = HallPulseRules.new()
local music: MusicState.Music = { key = "", paused = true, now = 0 } :: MusicState.Music
local houseWatch: MusicState.Watch? = nil
local mixState: MixState.MixState? = nil
local config: Instance? = nil
local handed = false -- SoundSync's HANDED
local useDecks = false -- the decks drive the feeds (HallPulseRules.source), else the house track
local dirty = false
local reduce = false
local scale = 1
local levelTarget: number? = 0
local sampleAt = -math.huge
local frame: HallPulseFixtures.Frame = {
	level = 0,
	pulse = 0,
	phraseBeats = nil,
	beatSeconds = 1,
	reduce = false,
	scale = 1,
	gate = 0,
}
local fixtures: HallPulseFixtures.Fixtures? = nil
local pulseFolder: Folder? = nil
local publishedPulse: number? = nil
local gateValue = 0
local inside = false
local insideSince: number? = nil -- os.clock() when the player entered the gate, nil outside
local stepConnection: RBXScriptConnection? = nil

local function decodeState()
	dirty = false
	local current = config
	if current == nil then
		mixState = nil
		return
	end
	local decoded, problem = MixState.decode(current:GetAttributes())
	if decoded == nil then
		warnOnce(
			"decode " .. tostring(problem),
			"the HallMix state can't be read (" .. tostring(problem) .. "), the lights hold"
		)
		return
	end
	local chain = hallChain
	mixState = MixLocalSession.lights(if chain ~= nil then MixEngine.state(chain) else nil, decoded, player.UserId)
end

-- Points the feeds at the decks of the decoded state, or at the house's track.
local function selectFeeds(now: number)
	local state = mixState
	local anyPlayer = false
	if state ~= nil then
		for _, deck in state.decks do
			anyPlayer = anyPlayer or deck.owner ~= 0
		end
	end
	local decks, height = HallPulseRules.source(handed, state ~= nil, anyPlayer)
	if decks ~= useDecks then
		-- the other source's beat count is not this one's: start each feed fresh
		for _, feed in feeds do
			feed.last = nil
		end
		houseFeed.last = nil
	end
	useDecks, scale = decks, height
	if decks and state ~= nil then
		active = feeds
		for _, feed in feeds do
			local deck = state.decks[feed.id]
			local entry = trackOf(deck.track)
			if feed.track ~= entry.track then
				feed.last = nil
			end
			feed.track, feed.gaps, feed.duration, feed.bpm = entry.track, entry.gaps, entry.duration, entry.bpm
			feed.speed = DeckMath.speed(deck)
			feed.pos = DeckMath.position(
				deck,
				ListenerClock.floorAtAnchor(now, deck.anchor, ListenerClock.isListener()),
				entry.duration
			)
		end
		return
	end
	active = houseActive
	local watch = houseWatch
	local current = if watch ~= nil then watch.read(now, music) else nil
	if current == nil or current.paused or current.seconds == nil then
		houseFeed.track, houseFeed.last = nil, nil
		return
	end
	local entry = trackOf(current.key)
	if houseFeed.track ~= entry.track then
		houseFeed.last = nil
	end
	houseFeed.track, houseFeed.gaps, houseFeed.duration, houseFeed.bpm =
		entry.track, entry.gaps, entry.duration, entry.bpm
	houseFeed.speed, houseFeed.pos = 1, current.seconds
end

-- The hall zone's MusicRooms level on this client, nil while its fader isn't there.
local function roomLevel(): number?
	local watch = houseWatch
	local source = if watch ~= nil then watch.player() else nil
	local zone = if source ~= nil then source.Parent else nil
	local fader = if zone ~= nil then zone:FindFirstChild(ROOM_FADER) else nil
	if fader == nil or not fader:IsA("AudioFader") then
		warnOnce(
			"room",
			"the hall zone's music fader " .. ROOM_FADER .. " isn't there, the house track's level is unknown"
		)
		return nil
	end
	return fader.Volume
end

-- The decks' levels and the room's bass, at the judge's sample rate and on a state change.
local function sampleLevels(now: number)
	local state = if useDecks then mixState else nil
	local room = if state == nil and houseFeed.track ~= nil then roomLevel() else nil
	local bassSum, known = 0, true
	for _, feed in active do
		feed.level, feed.bass = 0, 0
		local track = feed.track
		if track == nil then
			continue
		end
		local curves = MixBeat.curvesAt(track, feed.pos)
		if state ~= nil then
			local deck, channel = state.decks[feed.id], state.channels[feed.id]
			local levels = MixJudge.deckLevels(feed.id, deck, curves, channel, state.crossfader)
			feed.level, feed.bass = levels.level, levels.bass
		else
			feed.level = curves.rms
			if room ~= nil then
				feed.bass = HallPulseRules.roomLevel(curves.bass, room)
			else
				known = false
			end
		end
		bassSum += feed.bass
		if HallPulseRules.inGap(feed.gaps, feed.pos) then
			known = false
		end
	end
	if state ~= nil then
		feeds[1].weight, feeds[2].weight = HallPulseRules.weights(feeds[1].level, feeds[2].level)
	else
		houseFeed.weight = HallPulseRules.houseWeight(houseFeed.level, room)
	end
	local full = bassFull
	levelTarget = if full == nil then 0 elseif known then bassSum / full else nil
	sampleAt = now
end

-- The louder feed: the one whose phrase and tempo the fixtures follow. With the decks, the server's held louder deck (the
-- judge's), so the lights agree with the judge and the DJ panel.
local function louder(): Feed?
	if not useDecks then
		return if houseFeed.weight > 0 then houseFeed else nil
	end
	local state = mixState
	local index = HallPulseRules.lead(if state ~= nil then state.louder else nil, feeds[1].id, feeds[2].id)
	return if index ~= nil then feeds[index] else nil
end

local function beats(feed: Feed, now: number)
	local track = feed.track
	if track == nil then
		feed.last = nil
		return
	end
	feed.beatSeconds = HallPulseRules.beatSeconds(feed.bpm, feed.speed)
	local number = MixBeat.beatNumberAt(track, feed.pos)
	local maxStep = Config.StepSlack * math.max(now - feed.lastTime, 0) / feed.beatSeconds
	if feed.weight > 0 and HallPulseRules.crossed(feed.last, number, maxStep) then
		HallPulseRules.fire(pulseState, HallPulseRules.height(feed.weight, pulseState.level, scale), params, reduce)
	end
	feed.last, feed.lastTime = number, now
end

-- The hall's beat for the lightsticks, written when it appears, goes or moves by WriteStep.
local function publish(value: number?)
	local folder = pulseFolder
	local last = publishedPulse
	if folder == nil or value == last then
		return
	end
	if value ~= nil and last ~= nil and not HallPulseRules.changed(last, value, 1) then
		return
	end
	publishedPulse = value
	folder:SetAttribute(MixNames.Lights.Pulse, value)
end

-- Outside the gate nothing runs, so the pulse and every feed's last beat start fresh on the next entry.
local function disconnectStep()
	local connection = stepConnection
	if connection ~= nil then
		connection:Disconnect()
		stepConnection = nil
	end
	pulseState = HallPulseRules.new()
	for _, feed in feeds do
		feed.last = nil
	end
	houseFeed.last = nil
	publish(nil)
end

local function step(dt: number)
	local current = fixtures
	gateValue = HallPulseRules.stepGate(gateValue, inside, dt)
	if gateValue <= 0 and not inside then
		disconnectStep()
		if current ~= nil then
			current:restore()
		end
		return
	end
	if current == nil then
		return
	end
	local now = ListenerClock.now()
	local changed = dirty
	if changed then
		decodeState()
	end
	selectFeeds(now)
	if changed or now - sampleAt >= MixConfig.Judge.SampleSeconds then
		sampleLevels(now)
	end
	HallPulseRules.setLevel(pulseState, levelTarget, dt, reduce, params)
	local lead = louder()
	for _, feed in active do
		beats(feed, now)
	end
	HallPulseRules.advance(pulseState, dt)
	frame.level, frame.scale, frame.reduce, frame.gate = pulseState.level, scale, reduce, gateValue
	frame.pulse = HallPulseRules.pulse(pulseState, if lead ~= nil then lead.beatSeconds else 1, params)
	if lead ~= nil and lead.track ~= nil then
		frame.beatSeconds = lead.beatSeconds
		frame.phraseBeats = MixBeat.phrasePosition(lead.track, lead.pos, HallPulseRules.PhraseUnit)
	else
		frame.phraseBeats = nil
	end
	current:write(frame)
	publish(HallPulseRules.published(frame, lead ~= nil))
end

local function connectStep()
	if stepConnection == nil then
		stepConnection = RunService.RenderStepped:Connect(step)
	end
end
scope:add(disconnectStep)

local function insideGate(): boolean
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(ROBLOX.Root) else nil
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local p = root.Position
	return HallPulseRules.inGateWorld(p.X, p.Y, p.Z, Kit.Building, gate)
end

local function checkGate()
	inside = insideGate()
	if not inside then
		insideSince = nil
	else
		local since = insideSince or os.clock()
		insideSince = since
		local held = fixtures
		if held ~= nil and held:count() == 0 and os.clock() - since >= Config.StreamWarnSeconds then
			warnOnce("fixtures", "no hall light fixtures found under the Building, the lights stay as built")
		end
	end
	if inside or gateValue > 0 then
		connectStep()
	end
end

local function watchConfig(child: Instance)
	if child.Name ~= MixNames.State.Name then
		return
	end
	config = child
	dirty = true
	scope:add(child.AttributeChanged:Connect(function()
		dirty = true
	end))
end

local function watchSoundSync(child: Instance)
	if child.Name ~= SoundNames.Inst.SoundSync then
		return
	end
	handed = child:GetAttribute(HANDED) == true
	scope:add(child:GetAttributeChangedSignal(HANDED):Connect(function()
		handed = child:GetAttribute(HANDED) == true
	end))
end

local function start()
	local folder = Instance.new("Folder")
	folder.Name = MixNames.Lights.Folder
	folder.Parent = player
	pulseFolder = folder
	scope:add(function()
		pulseFolder = nil
		folder:Destroy()
	end)
	local reduceName = Kit.House.ReduceMotion
	reduce = player:GetAttribute(reduceName) == true
	scope:add(player:GetAttributeChangedSignal(reduceName):Connect(function()
		reduce = player:GetAttribute(reduceName) == true
	end))
	houseWatch = MusicState.watch(MixConfig.Audio.HallZone)
	scope:add(function()
		local watch = houseWatch
		if watch ~= nil then
			watch.destroy()
		end
	end)
	scope:add(ReplicatedStorage.ChildAdded:Connect(function(child)
		watchConfig(child)
		watchSoundSync(child)
	end))
	scope:add(MixEngine.changed:Connect(function(chain: string)
		if chain == hallChain then
			dirty = true
		end
	end))
	scope:add(ReplicatedStorage.ChildRemoved:Connect(function(child)
		if child == config then
			config, mixState, dirty = nil, nil, false
		end
	end))
	local soundSync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
	if soundSync ~= nil then
		watchSoundSync(soundSync)
	end
	local existing = ReplicatedStorage:FindFirstChild(MixNames.State.Name)
	if existing ~= nil then
		watchConfig(existing)
	end
	scope:add(player.CharacterAdded:Connect(function()
		checkGate()
	end))
	-- the gate is polled at a slow rate: the player's place has no event
	local cancelled = false
	scope:add(function()
		cancelled = true
	end)
	local function poll()
		if cancelled then
			return
		end
		checkGate()
		task.delay(Config.GateCheckSeconds, poll)
	end
	poll()
end

-- Fixtures: found under Workspace.Dalbit.Building as they stream in.
task.spawn(function()
	local root = workspace:WaitForChild(PlaceNames.Root)
	local building = root:WaitForChild(PlaceNames.Building)
	fixtures = HallPulseFixtures.new(building, params, scope)
end)

start()
