--!strict
-- The DJs at the gear (brief 18 items 52 to 57; per venue, brief 46 item 53), on each client: the DJ models in the
-- current venue's Workspace.<CrowdFolder> play the gear animations (Anim_<name> on ReplicatedStorage.ClubLife, the same
-- ids on every venue's Configuration; DjGearTimes' names; an id of 0 or none skips that step)
-- locally at Action3, over the server's DjLoops and dances (ClubLife's, the base layer) and under ClubShake's drop
-- hands-up (Action4), timed on the shared clock (ListenerClock.now()) by DjPlan's schedule, in every club mode:
--   * the deck DJ (DjRole DjPrimary, DjSlot DjDeck): the mix sequence into the player not on air (DjOnAir), PLAY's
--     contact exactly on the ECLIPSE player's NextStart (Playlists'); after each start the fader and EQ work until the
--     mix completes (DjMixEnd); a filter twist through each build cue; on each drop of the track's cue map
--     (CueMap_<key>) its drop action, the contact on the drop (DjPlan.dropAction; the action's end is set locally on
--     the model as DjGearUntil, which ClubShake's hands-up waits for); otherwise the idle chain (DjPlan.idle: the
--     weighted pool, the free deck's prep and the crate dig; hyped by DanceTempo.hyped; with company in the booth,
--     another DJ with a DjRole, no free-deck prep and no dig);
--   * the upcoming B2B DJ (DjNext, at a waiting spot): its prep on the free control from its side (DjPlan.prep),
--     yielding to the server's drop move round each drop; nothing reachable free, nothing here (it hypes);
--   * every other DJ (the third, a walking or leaving one): nothing here.
-- A one-shot starts at its event less its hit; a client that comes to it late starts it that far in, and skips it once
-- past its hit (DjPlan.late; the mix's CUE and PLAY are never skipped). Every gear animation (and the idle's dances)
-- is preloaded (ContentProvider) and loaded on each DJ's Animator as the DJ appears, so no first use waits on the
-- asset; a one-shot whose track is still loading is placed once it has loaded, at the shared clock's seconds into
-- its step then. A new plan (a track change, a new NextStart) fades out a one-shot it no longer has. A loop (the idle,
-- the prep, the filter) plays at DanceTempo.rate from DanceTempo.position and is steered every LockTick (brief 18 item
-- 33's rule) for a name DanceBeats has; else at its authored speed. Paused music: the deck DJ idles. Reduce motion
-- leaves these alone (they are character animations). A failed preload, or an upcoming DJ whose DjSlot is no side,
-- warns once.
-- The current venue: every GearScan seconds, the one the local character stands in (VenueHere.at), else ECLIPSE
-- (VenueSets.scanVenue, as the bounce's). Its pieces are DjGearVenue's, built on first use in a spawned setup (VenueSets);
-- until they are built, or for good if that failed (warned once), the last venue stays current. A change of venue stops
-- what this client's DJs show and starts the plan afresh, the old venue's DJs back on the server's loops alone. In the
-- stadium the deck DJ is the DJ playing while it stands at its stand (VenueStage), and a walk or a swap takes its role, so
-- it shows nothing here; its other DJs have no slot and show nothing here; nobody carries DjNext. Each venue's deck DJ
-- plans with its Gear.times (DjGearVenue: the stadium's DJs use the gear in front of their stand).
-- The shared beat: with the venue's ShowBeatDjs true (Kit.ClubLife.ShowBeat.Djs) and a ClubBeat Track for the playing
-- key (the venue's client source, ClubBeatPlace.source), the
-- idle chain and the crate dig take their bars from the track's beat map (DjPlan.idleOn and digOn on DjPlan.gridFrom,
-- song seconds from TrackStart), the loops play at the Track's bpm from DanceTempo.positionAt and are steered by
-- DanceTempo.steerAt at ClubBeat.beats of the song seconds, and the upcoming DJ's yield counts the Track's bpm. The mix
-- and the drop actions stay on NextStart and the cue map (the cues the shared beat's peak events come from). With the
-- switch false, no source (warned once) or no Track for the key (warned once a key), today's timing: Tempo_<key> and the cue map's first
-- downbeat.
-- Values are Configuration attributes (Kit.ClubLife.Client: the Gear* ones from Kit.ClubLife.Gear), read by
-- DjGearConfig.Life's names: those that differ between venues (DjOnAir, DjMixEnd, ShowBeatDjs, CrowdFolder, each track's
-- tempo and cue map) on the current venue's, the rest on ReplicatedStorage.ClubLife, the same on every venue. The music
-- player's attributes are SoundNames', the Emotes configuration's EmoteNames'. A venue other than ECLIPSE with no
-- AudioPlayer streamed in warns once; its deck DJ idles.
-- The music is the venue's song (Gear.song, VenueMusic.song's). While a player DJ holds the venue's music it is the deck
-- on air: its key, its TimePosition (the shared beat's song seconds) and, in wall time at its PlaybackSpeed
-- (DancePlay.onTempo), the tempo, seconds and downbeat the loops play and steer at; paused while it isn't playing. A deck
-- has no TrackStart or NextStart, so the deck DJ shows no mix, build or drop then and idles (IdleRest), and the upcoming
-- DJ's prep yields to no drop.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DjGear. Mirror of studio/club/client/DjGear.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local ClubNames = require("./ClubNames")
local ClientNames = require("./ClubClientNames")
local DjGearConfig = require("./DjGearConfig")
local ListenerClock = require("../DalbitMix/ListenerClock")
local CLASS, BODY = ClientNames.Class, ClientNames.Character

-- the folders and modules found outside this script's own folder, and ReplicatedStorage.ClubLife
local PLACE = table.freeze({
	Life = ClubNames.Inst.ClubLife,
	PlayerFolder = "DalbitPlayer",
	EmoteNames = "EmoteNames",
	SoundFolder = "DalbitSound",
	SoundNames = "SoundNames",
})
local LIFE = DjGearConfig.Life
local ANIM_PREFIX = ClubNames.AnimPrefix
-- the Emotes configuration's attributes (Kit.Emotes' keys): the prefixes of a track's tempo and cue map on ClubLife
local EMOTES = table.freeze({ TempoPrefix = "TempoPrefix", CueMapPrefix = "CueMapPrefix" })
local ASSET_PREFIX = "rbxassetid://"

local DanceTempo = require("./DanceTempo")
local ClubCues = require("./ClubCues")
local DjPlan = require("./DjPlan")
local ClubBeat = require("./ClubBeat")
local VenueHere = require("./VenueHere")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local ClubWarn = require("./ClubWarn")
local TIMES: DjPlan.Times = require("./DjGearTimes")
-- the player system's and the sound system's modules, once their folders have replicated
local playerFolder = ReplicatedStorage:WaitForChild(PLACE.PlayerFolder)
playerFolder:WaitForChild(PLACE.EmoteNames)
local EmoteNames = require("../DalbitPlayer/EmoteNames")
playerFolder:WaitForChild(EmoteNames.Module.DancePlay)
local DancePlay = require("../DalbitPlayer/DancePlay")
ReplicatedStorage:WaitForChild(PLACE.SoundFolder):WaitForChild(PLACE.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")
local Scope = require("../DalbitShared/Scope")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(PLACE.Life)
local emotes = playerFolder:WaitForChild(EmoteNames.Config) -- Kit.Emotes, published

-- a ClubLife attribute: any, as each holds its own kind (a number, a string or a list joined in one)
local function a(name: string): any
	return life:GetAttribute(name)
end

local warnGear = ClubWarn.new(script.Name, warn)

local TEMPO_PREFIX: string = emotes:GetAttribute(EMOTES.TempoPrefix)
local CUE_PREFIX: string = emotes:GetAttribute(EMOTES.CueMapPrefix)
local PLAYERS = DjGearConfig.players(a)
local eventOn = DancePlay.eventOf(life)
-- required here: DalbitSky has arrived, as eventOf has required from it
local DjGearVenue = require("./DjGearVenue")
-- everything the venues' pieces connect, cleaned when this script goes
local scope = Scope.new()

local cfg = DjGearConfig.read(a)
local FADE: number = a(LIFE.Fade)
local IDLE_REST: string = a(LIFE.IdleRest)

-- the Animation for each name played here (DjGearTimes' and the idle's dances), made once; none for an id of 0 or no
-- id. Looped: DjGearTimes' loop, else an idle dance's (a loop)
local anims: { [string]: Animation } = {}
local looped: { [string]: boolean } = {}
do
	local names: { [string]: boolean } = {}
	for name, t in TIMES do
		names[name] = t.loop
	end
	for name in cfg.idle do
		if TIMES[name] == nil and name ~= DjPlan.FREE_DECK then
			names[name] = true
		end
	end
	for name, loop in names do
		local id = a(ANIM_PREFIX .. name)
		if type(id) == "number" and id ~= 0 then
			local anim = Instance.new(CLASS.Animation) :: Animation
			anim.AnimationId = ASSET_PREFIX .. id
			anims[name], looped[name] = anim, loop
		end
	end
	local list = {}
	for _, anim in anims do
		table.insert(list, anim)
	end
	task.spawn(function()
		local ok, err = pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		if not ok then
			warnGear("the gear animations' preload failed; each loads on first use", tostring(err))
		end
	end)
end

-- each animator's gear tracks by name, loaded once at Action3 (false for an id of 0 or no id); weak keys, as nothing
-- stops a track through it (showing holds the playing one): a dropped entry only loads the tracks again
local loaded: { [Animator]: { [string]: AnimationTrack | false } } = {}
setmetatable(loaded, { __mode = "k" })
local function trackFor(model: Model, name: string): AnimationTrack?
	local animator = model:FindFirstChildWhichIsA(CLASS.Animator, true) :: Animator?
	if animator == nil then
		return nil
	end
	local set = loaded[animator]
	if set == nil then
		set = {}
		loaded[animator] = set
	end
	local found: (AnimationTrack | false)? = set[name]
	if found ~= nil then
		return if found then found else nil
	end
	local anim: Animation? = anims[name]
	if anim == nil then
		set[name] = false
		return nil
	end
	local track = animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action3
	track.Looped = looped[name]
	set[name] = track
	return track
end

-- every track loaded on a DJ's Animator up front, as the scan first finds it (weak keys: a dropped entry only warms
-- the model again from loaded)
local warmed: { [Model]: boolean } = {}
setmetatable(warmed, { __mode = "k" })
local function warm(model: Model)
	if warmed[model] or model:FindFirstChildWhichIsA(CLASS.Animator, true) == nil then
		return
	end
	warmed[model] = true
	for name in anims do
		trackFor(model, name)
	end
end

-- what a DJ model shows: the step's key (its name and start, or the loop's name), its track and name; a one-shot,
-- whether its track has been placed at its seconds in (not while its asset is loading: Length 0)
type Showing = { key: string?, track: AnimationTrack?, name: string?, loop: boolean, placed: boolean? }
-- strong keys: an entry holds the playing track that stop() fades out, so it must last as long as the model shows it.
-- Only the deck DJ and the upcoming one (deckDj, nextDj) ever have an entry, and scan stops (and so forgets) every
-- other model, a retired or removed one at the next GearScan, so it holds at most two
local showing: { [Model]: Showing } = {}
local skipped: { [string]: boolean } = {} -- the one-shots this client came to too late

local function stop(model: Model)
	local s = showing[model]
	if s ~= nil and s.track ~= nil then
		s.track:Stop(FADE)
	end
	showing[model] = nil
end

-- the music's place: key, seconds into the track, its TrackStart and NextStart, whether paused, the tempo and the
-- first downbeat (the seconds, tempo and downbeat in wall time at the song's speed); beat, the track's shared beat
-- (ClubBeat's Track) while ShowBeatDjs is on (its bpm the tempo then), and beats, the beats since its zero at the song's
-- seconds (nil off the shared beat or with no seconds)
type Music = {
	key: string?,
	seconds: number?,
	start: number?,
	nextStart: number?,
	paused: boolean,
	bpm: number?,
	downbeat: number,
	cues: { ClubCues.Cue },
	beat: ClubBeat.Track?,
	beats: number?,
}
-- an attribute of the venue's Configuration: any, as a() is
local function live(gear: DjGearVenue.Gear, name: string): any
	return gear.config:GetAttribute(name)
end

-- a track's cues on the venue (ClubCues.parse; ClubRig warns of the entries it can't read)
local function cuesOf(gear: DjGearVenue.Gear, key: string): { ClubCues.Cue }
	local cues = gear.cues[key]
	if cues == nil then
		local map = live(gear, CUE_PREFIX .. key)
		cues = (ClubCues.parse(if type(map) == "string" then map else nil))
		gear.cues[key] = cues
	end
	return cues
end
-- the key's shared beat while the venue's ShowBeatDjs is on; nil (today's timing) when it is off, with no source, or with
-- no Track (warned once)
local function beatOf(gear: DjGearVenue.Gear, key: string): ClubBeat.Track?
	local source = gear.source
	if live(gear, LIFE.ShowBeat) ~= true or source == nil then
		return nil
	end
	local track, why = source:track(key)
	if track == nil and not gear.beatless[key] then
		gear.beatless[key] = true -- said once a key, so a frame allocates nothing
		warnGear("no ClubBeat track: the DJs keep the cue map's tempo", if why ~= nil then key .. ": " .. why else key)
	end
	return track
end

local function readMusic(gear: DjGearVenue.Gear): Music?
	local audio, key, seconds, speed, paused = gear.song()
	if audio == nil then
		-- ECLIPSE's streams in with its Rig, and its DJs with it
		if gear.id ~= VenueNames.Default then
			warnGear("no AudioPlayer streamed in: the deck DJ idles", gear.id)
		end
		return nil
	end
	if key == nil then
		return nil
	end
	local start, nextStart =
		audio:GetAttribute(SoundNames.Attr.TrackStart), audio:GetAttribute(SoundNames.Attr.NextStart)
	local bpm = live(gear, TEMPO_PREFIX .. key)
	local cues = cuesOf(gear, key)
	local beat = beatOf(gear, key)
	if beat ~= nil then
		bpm = beat.bpm
	end
	local wallBpm, wallSeconds, downbeat = DancePlay.onTempo(
		if type(bpm) == "number" and bpm > 0 then bpm else nil,
		seconds,
		if cues[1] ~= nil then cues[1].t else 0,
		speed
	)
	return {
		key = key,
		seconds = wallSeconds,
		start = if type(start) == "number" then start else nil,
		nextStart = if type(nextStart) == "number" then nextStart else nil,
		paused = paused,
		bpm = wallBpm,
		downbeat = if downbeat ~= nil then downbeat else 0,
		cues = cues,
		beat = beat,
		beats = if beat ~= nil and seconds ~= nil then ClubBeat.beats(beat, seconds) else nil,
	}
end

-- the venue the DJs are in now (set by the scan, which starts first; nil until its pieces are built), and whether its key
-- is hyped
local current: DjGearVenue.Gear? = nil
local function hypedNow(key: string?): boolean
	local gear = current
	return gear ~= nil and gear.hyped(key)
end

-- play a loop on model: at DanceTempo's rate from its position (on the beat) for a DanceBeats name, else from `into`
local function showLoop(model: Model, name: string, m: Music?, into: number)
	local s = showing[model]
	if s ~= nil and s.key == name then
		return
	end
	stop(model)
	local track = trackFor(model, name)
	showing[model] = { key = name, track = track, name = name, loop = true, placed = true } -- placed on the beat below
	if track ~= nil then
		local key = if m ~= nil then m.key else nil
		local bpm = if m ~= nil then m.bpm else nil
		local hyped = hypedNow(key)
		track:Play(FADE, 1, DanceTempo.rate(name, bpm, hyped))
		local at: number? = nil
		if m ~= nil and m.beat ~= nil then
			local beats = m.beats
			at = if beats ~= nil then DanceTempo.positionAt(name, bpm, beats, hyped) else nil
		elseif m ~= nil and m.seconds ~= nil then
			at = DanceTempo.position(name, bpm, m.seconds, m.downbeat, hyped)
		end
		track.TimePosition = if at ~= nil then at else into % math.max(track.Length, FADE)
	end
end

-- play a step on model; a one-shot first reached past DjPlan.late is skipped (nothing shows for it)
local function showStep(model: Model, step: DjPlan.Step, elapsed: number, m: Music?): boolean
	local key = DjPlan.key(step)
	local s = showing[model]
	if s ~= nil and s.key == key then
		-- a one-shot whose asset was loading: placed now, at the shared clock's seconds into its step
		local track = s.track
		if not s.loop and not s.placed and track ~= nil and track.Length > 0 then
			track.TimePosition = math.min(elapsed, track.Length)
			s.placed = true
		end
		return true
	end
	if skipped[key] then
		return false
	end
	if step.loop then
		showLoop(model, step.name, m, elapsed)
		local now = showing[model]
		if now ~= nil then
			now.key = key
		end
		return true
	end
	if DjPlan.late(step, elapsed, cfg) then
		skipped[key] = true
		return false
	end
	stop(model)
	local track = trackFor(model, step.name)
	local placed = track ~= nil and track.Length > 0
	showing[model] = { key = key, track = track, name = step.name, loop = false, placed = placed }
	if track ~= nil then
		track:Play(FADE)
		if placed then
			track.TimePosition = elapsed
		end
		if step.prio == DjPlan.PRIO.drop then
			model:SetAttribute(a(LIFE.GearUntil), step.start + step.length)
		end
	end
	return true
end

-- the deck DJ's plan, made again when its inputs change; the player on air is the one the last mix played into once
-- its track has started (DjPlan.onAirFor), so a change holds its PLAY whichever of TrackStart and DjOnAir arrives first
local planKey: string?, plan: { DjPlan.Step }, shown: { DjPlan.Step }, planTrack: string? = nil, {}, {}, nil
local company = false -- another DJ in the booth (a DjRole on a model besides the deck DJ's), found by the scan
local mixes: { DjPlan.Mixed } = {} -- the latest mixes first
local MIXES_KEPT = 2 -- the mix into the playing track and the one coming

-- the plan's inputs, joined (a change makes the plan again)
local function planInputs(m: Music, onAir: string, into: string, mixEnd: unknown, hyped: boolean): string
	return table.concat({
		if m.key ~= nil then m.key else "",
		tostring(m.start),
		tostring(m.nextStart),
		onAir,
		into,
		tostring(mixEnd),
		tostring(hyped),
		tostring(company),
		tostring(m.beat ~= nil),
	}, "|")
end

-- the deck DJ's steps (the mix, builds and drops) and those with the idle chain under them, for m
local function makePlan(m: Music, times: DjPlan.Times, onAir: string, into: string, mixEnd: number?, hyped: boolean)
	plan = DjPlan.deck({
		nextStart = m.nextStart,
		trackStart = m.start,
		mixEnd = mixEnd,
		onAir = onAir,
		into = into,
		players = PLAYERS,
		key = m.key,
		cues = m.cues,
		times = times,
		cfg = cfg,
	})
	shown = table.clone(plan)
	local state: DjPlan.IdleState = {
		trackStart = m.start,
		nextStart = m.nextStart,
		mixEnd = mixEnd,
		downbeat = m.downbeat,
		bpm = m.bpm,
		key = m.key,
		cues = m.cues,
		onAir = onAir,
		players = PLAYERS,
		hyped = hyped,
		company = company,
		times = times,
		cfg = cfg,
	}
	-- on the shared beat, the idle's bars are the beat map's (its song seconds from TrackStart)
	local beat, start = m.beat, m.start
	local idle
	if beat ~= nil and start ~= nil then
		idle = DjPlan.idleOn(
			state,
			DjPlan.gridFrom(start, function(seconds: number): number?
				return ClubBeat.beats(beat, seconds)
			end, function(beats: number): number?
				return ClubBeat.timeAt(beat, beats)
			end)
		)
	else
		idle = DjPlan.idle(state)
	end
	for _, x in idle do
		table.insert(shown, x)
	end
end

-- returns the plan (the mix, builds and drops: the upcoming DJ's prep yields to these) and what the deck DJ shows
-- (those and the idle chain under them), and whether it was made again this frame
local function deckPlan(gear: DjGearVenue.Gear, m: Music?): ({ DjPlan.Step }, { DjPlan.Step }, boolean)
	if m == nil or m.paused then
		return {}, {}, false
	end
	local onAir = DjPlan.onAirFor(mixes, m.start, live(gear, LIFE.OnAir), a(LIFE.SeekJump))
	local into = DjPlan.intoFor(mixes, m.nextStart, onAir, PLAYERS)
	local mixEnd = live(gear, LIFE.MixEnd)
	local hyped = hypedNow(m.key)
	local key = planInputs(m, onAir, into, mixEnd, hyped)
	if key == planKey then
		return plan, shown, false
	end
	planKey = key
	if m.key ~= planTrack then
		planTrack = m.key
		table.clear(skipped) -- a step's key carries its start, so the skips of one track never match another's
	end
	if m.nextStart ~= nil and not (mixes[1] ~= nil and mixes[1].start == m.nextStart) then
		table.insert(mixes, 1, { into = into, start = m.nextStart })
		mixes[MIXES_KEPT + 1] = nil
	end
	makePlan(m, gear.times, onAir, into, if type(mixEnd) == "number" then mixEnd else nil, hyped)
	return plan, shown, true
end

-- each venue's pieces, ECLIPSE's from the start
local gears = VenueSets.new(function(id: string): DjGearVenue.Gear
	return DjGearVenue.new(id, { eventOn = eventOn, scope = scope, warn = warnGear })
end, function(fn: () -> ())
	task.spawn(fn)
end, warnGear, "a venue's pieces failed to build: its DJs show no gear")
gears.get(VenueNames.Default)

-- the DJ models: the deck DJ and the upcoming one, found every GearScan seconds
local deckDj: Model?, nextDj: Model? = nil, nil
local stopped = false
-- the venue the local character stands in, else ECLIPSE
local function scanVenue(): string
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(BODY.RootPart) else nil
	local here = if root ~= nil and root:IsA(CLASS.BasePart) then VenueHere.at((root :: BasePart).Position) else nil
	return VenueSets.scanVenue(here, VenueNames.Default)
end
-- gear becomes the current venue: what the DJs show stops and the plan starts afresh
local function enter(gear: DjGearVenue.Gear)
	for model in pairs(showing) do
		stop(model)
	end
	planKey, plan, shown, planTrack = nil, {}, {}, nil
	table.clear(mixes)
	table.clear(skipped)
	company = false
	deckDj, nextDj = nil, nil
	current = gear
end
local function retire(old: Model?, deck: Model?, upcoming: Model?)
	if old ~= nil and old ~= deck and old ~= upcoming then
		stop(old)
	end
end
local function scan()
	local entered = gears.get(scanVenue())
	if entered ~= nil and entered ~= current then
		enter(entered)
	end
	local gear = current
	if gear == nil then
		return
	end
	local crowd = workspace:FindFirstChild(live(gear, LIFE.CrowdFolder))
	local models: { Instance } = if crowd ~= nil then crowd:GetChildren() else {}
	local deck: Model?, upcoming: Model?, roles = nil, nil, 0
	for _, child in models do
		if child:IsA(CLASS.Model) then
			local model = child :: Model
			local slot = model:GetAttribute(a(LIFE.Slot))
			if model:GetAttribute(a(LIFE.Role)) ~= nil then
				roles += 1
				warm(model)
			end
			if model:GetAttribute(a(LIFE.Role)) == a(LIFE.Primary) and slot == a(LIFE.Deck) then
				deck = model
			elseif model:GetAttribute(a(LIFE.Next)) == true and type(slot) == "number" then
				upcoming = model
			elseif showing[model] ~= nil then
				stop(model)
			end
		end
	end
	retire(deckDj, deck, upcoming)
	retire(nextDj, deck, upcoming)
	deckDj, nextDj = deck, upcoming
	company = roles > 1
end
task.spawn(function()
	while not stopped do
		scan()
		task.wait(a(LIFE.Scan))
	end
end)

-- the upcoming DJ's prep on the free control from its side, yielding to the deck's steps and round each drop
local drops: { number } = {} -- this frame's drop times, kept between frames
local function prepNext(gear: DjGearVenue.Gear, dj: Model, steps: { DjPlan.Step }, m: Music?, now: number)
	table.clear(drops)
	if m ~= nil and m.start ~= nil then
		for _, c in m.cues do
			if c.kind == ClubCues.KIND.drop then
				table.insert(drops, m.start + c.t)
			end
		end
	end
	local side = dj:GetAttribute(a(LIFE.Slot))
	if type(side) ~= "number" then
		warnGear("the upcoming DJ's DjSlot is no side; it shows no prep until the next scan")
		stop(dj)
		return
	end
	local name = DjPlan.prep({
		side = side,
		onAir = DjPlan.onAirFor(mixes, if m ~= nil then m.start else nil, live(gear, LIFE.OnAir), a(LIFE.SeekJump)),
		players = PLAYERS,
		deckSteps = steps,
		drops = drops,
		bpm = if m ~= nil then m.bpm else nil,
		now = now,
		times = gear.times,
		cfg = cfg,
	})
	if name ~= nil then
		showLoop(dj, name, m, 0)
	else
		stop(dj)
	end
end

-- the loops' lock (DanceTempo.steer) every LockTick
local nextLock = 0
local function lock(m: Music?)
	if os.clock() < nextLock or m == nil or m.seconds == nil then
		return
	end
	nextLock = os.clock() + a(LIFE.LockTick)
	local hyped = hypedNow(m.key)
	local beats = m.beats
	for _, s in pairs(showing) do
		local track = s.track
		if s.loop and track ~= nil and s.name ~= nil and track.IsPlaying then
			if m.beat ~= nil then
				DanceTempo.steerAt(track, s.name, m.bpm, beats, hyped)
			else
				DanceTempo.steer(track, s.name, m.bpm, m.seconds, m.downbeat, hyped)
			end
		end
	end
end

local function onHeartbeat()
	local gear = current
	if gear == nil or (deckDj == nil and nextDj == nil) then
		return
	end
	local now = ListenerClock.now()
	local m = readMusic(gear)
	local steps, all, fresh = deckPlan(gear, m)
	-- a new plan: a one-shot it no longer has fades out (a held drop action across a skip, a seek)
	local deck = deckDj
	local held = if deck ~= nil then showing[deck] else nil
	if fresh and deck ~= nil and held ~= nil and not held.loop and not DjPlan.has(all, held.key :: string) then
		stop(deck)
	end
	if deck ~= nil then
		local step, elapsed = DjPlan.at(all, now)
		if not (step ~= nil and showStep(deck, step, elapsed, m)) then
			showLoop(deck, IDLE_REST, m, 0)
		end
	end
	local upcoming: Model? = nextDj
	if upcoming ~= nil then
		prepNext(gear, upcoming, steps, m, now)
	end
	lock(m)
end
local heartbeat = RunService.Heartbeat:Connect(onHeartbeat)

-- destroyed (a script sync): the frame's work, the scan and the venues' watches stop
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	heartbeat:Disconnect()
	stopped = true
	scope:clean()
end)
