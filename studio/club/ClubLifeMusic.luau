--!strict
-- A venue's music for its crowd (ClubLife): where the venue's set player is in its track, the DJs' tempo, the drop
-- signal and the player on air. State in the venue's ClubLifeState (S.config, S.onAir, S.djDownbeats, S.cues), S
-- first in every call.
--
--   ClubLifeMusic.player(S) -> Instance?
--       -- the venue's zone player, ClubLifeMusic.playerOf(S.dalbit, S.venue). Every lookup of a venue's player goes
--       -- through it (ClubDance's too, through its options)
--   ClubLifeMusic.playerOf(dalbit, venue) -> Instance?
--       -- a venue's zone player: Workspace.Dalbit.Building.Sound's Sound_<venue.zone> folder's player named
--       -- venue.player (its playlist's first key), found again after a Building swap; else, for a zone placed outside
--       -- the Building (a context venue's), the player carrying the music tag (Kit.Sound.Sync.tag) whose Zone
--       -- attribute is venue.zone and whose name is venue.player (studio/sound's Playlists tags each player and sets
--       -- its Zone); nil while neither is there
--   ClubLifeMusic.playingOf(p) -> Playing?   -- where player p's track is (playing's record), nil without a track
--   ClubLifeMusic.playing(S) -> Playing?
--       -- the venue's player (ClubLifeMusic.player) and where its track is: key, pos (seconds into it: Transport.at, GetServerTimeNow() -
--       -- TrackStart, or PausedAt while paused), now (the server time), paused, length (0 until loaded), start
--       -- (TrackStart) and nextStart (NextStart); nil without a track. While the zone is handed to a player DJ's decks
--       -- (ClubLifeHold.handed) it is the deck on air instead (ClubLifeHold.source: its speed with it, no nextStart; nil
--       -- while none is lit, with no fallback to the zone player, as VenueDance's hold)
--   ClubLifeMusic.cuesOf(S, key) -> { Cue }     -- a track's cues (its published map, <CueMapAttribute><key> on
--                                            -- ReplicatedStorage.ClubLife: its hand map, else its analysis's cues;
--                                            -- parsed once per key; an unknown or empty map has none)
--   ClubLifeMusic.beatOf(S, key) -> number?     -- a track's beat period for B2B: its published tempo (the BPM attribute
--       -- <TempoAttribute><key> on ReplicatedStorage.ClubLife) when there is one, else nil (B2B takes it from the cue
--       -- map, or NominalBpm)
--   The shared beat (the show's beat grid and semantic stream, ClubBeat through ClubLifeDeps.beatSource, brief 41 item
--   20): the Npcs and Djs switches are ReplicatedStorage.ClubLife's ShowBeatNpcs and ShowBeatDjs attributes (Kit's
--   ShowBeat as published, ClubLifeNames.Attr), read at each use on S.config, so flipping one in Studio switches the
--   server and the clients together; off, today's timing runs unchanged; on, a track the source has no Track for runs
--   today's timing too, warned once per track.
--   ClubLifeMusic.swapAt(S, p) -> (number?, number) -- the playing track's swap after its mix and the mix's end:
--       -- B2B.swapOn on ClubBeat.phrases with the Npcs switch on, else B2B.swapAt on its cues and beatOf
--   ClubLifeMusic.trackHandovers(S, p) -> { number } -- its handovers: B2B.trackHandoversOn on the phrases with the Npcs
--       -- switch on, else B2B.trackHandovers
--   The DJs' tempo, the rule every dancer plays by (DanceTempo, brief 18 item 33) at the track's BPM (its published
--   Tempo_<key>, else Kit.ClubLife.Tempo) and DanceTempo.hyped (the event on, or a hard track); ClubDance plays and
--   locks a hype DJ's dances itself, and an animation DanceBeats lacks plays at 1, unlocked. With the Djs switch on the
--   deck dances run on the shared grid: the Track's bpm and ClubBeat.beats at the song position (DanceTempo.positionAt,
--   steerAt) in place of the bpm, the seconds and the cue map's first downbeat:
--   ClubLifeMusic.djRate(S, moveName) -> number -- DanceTempo.rate, the speed of a one-shot (the DjReacts, the drop's
--                                            -- DropMove), played from its start
--   ClubLifeMusic.djStart(S, track, moveName)   -- plays a DJ's own loop (the DjLoops) at that rate from
--                                            -- DanceTempo.position, on the beat
--   ClubLifeMusic.djSteer(S, track, moveName)   -- every LockTick: sets it again and phase-locks it while hyped
--                                            -- (DanceTempo.steer)
--   ClubLifeMusic.djRecord(S, moveName) -> Record? -- with the clients playing the NPCs (ClubAnim.on, brief 61 item 242):
--                                            -- djStart's place and rate as the DJ's loop's record (DanceRecord) on the
--                                            -- song (the Music clock, its key and speed), or on the Server clock from
--                                            -- now with no track; nil when the move has no animation id
--   ClubLifeMusic.dropLoop(S)
--       -- the drop signal (Kit.ClubLife.DropSignal), till the ClubLife Script goes: each Tick the cue clock (CueClock)
--       -- takes the playing track's cues whose time this tick passed, and the signal fires once for each, in time
--       -- order (the clock reading the track's speed, ClubLifeMusic.playing's), with { track = its Kit.Sound.Assets key,
--       -- kind = "drop" | "break" | "build" | "burst", time = its
--       -- seconds, peak = a drop's peak flag, false for the rest }. A track with an empty map fires nothing. With the
--       -- Npcs switch on the fired cues come from the semantic stream instead (a ClubBeat follower, seek-safe: a join,
--       -- seek or new track replays nothing): each peak event crossed fires { track, kind = the drop kind, time = its
--       -- seconds, peak = ClubBeat.isMajor }; the listeners read only drops and the peak flag. The same
--       -- clock's track changes switch the player on air (DjOnAir, the other one at each new track, by DjOnAirChange: while
--       -- the zone is handed to a player DJ's decks a backward move by the same key is no new track), in every mode;
--       -- and each start publishes when its mix completes (DjMixEnd: TrackStart plus Gear.MixPhrases phrases,
--       -- B2B.swapAt, at the track's speed: DjMix.publishEnd), for the clients' DjGear
--   ClubLifeMusic.onDrop(S, cue)
--       -- the drop signal's listener: a hype DJ plays its drop move on each drop, from the drop's beat plus its own
--       -- lag (ClubDance.lag, as a moment's dancers): still to come, it waits for it; passed, it starts that far into
--       -- the move, and says its hype line as the move plays (ClubLifeSpeech.hype), but while the zone is handed to a
--       -- player DJ (ClubLifeHold.handed: the DJs animate only, item 190.1). With the clients playing the NPCs the move
--       -- is published at once as a Shot record on the song, starting at the drop's time plus the lag; as it starts the
--       -- line is said stamped with that server time (ClubLifeSpeech.hype's at), so each client sees both on its own
--       -- clock, and a DJ that has started walking since has its move stopped and says nothing
--   ClubLifeMusic.PLAYERS                    -- the two players (Kit.ClubLife.Client.DjPlayers): [1] the south's, A;
--                                            -- [2] the north's, B
-- Mirror of studio/club/ClubLifeMusic.luau in the project folder.
local CollectionService = game:GetService("CollectionService")

local D = require("./ClubLifeDeps")
local DjMix = require("./DjMix")
local DjOnAirChange = require("./DjOnAirChange")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Venue = require("./ClubLifeVenue")
local Rules = require("./ClubLifeRules")
local Speech = require("./ClubLifeSpeech")
local Hold = require("./ClubLifeHold")
local ClubAnim = require("./ClubAnim")
local DanceRecord = require("./DanceRecord")

local Kit, CueClock, B2B, ClubCues, Transport, ClubDance, DanceTempo, ClubBeat =
	D.Kit, D.CueClock, D.B2B, D.ClubCues, D.Transport, D.ClubDance, D.DanceTempo, D.ClubBeat
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local SECONDS_A_MINUTE = 60 -- a BPM's minute, for a beat period
local PLAYER_SEPARATOR = "," -- DjPlayers is a comma-joined list
local NO_CUES: D.Cues = table.freeze({}) -- the cue clock's cues while the drops come from the semantic stream
-- the switches, ReplicatedStorage.ClubLife's attributes: true, the shared beat; false, today's timing
local NPCS, DJS = N.Attr.ShowBeatNpcs, N.Attr.ShowBeatDjs
-- the warnings' reasons (with a track key: once per track)
local WARN = table.freeze({ NoBeat = "ShowBeatNoTrack" })

export type Playing = {
	key: string,
	pos: number,
	now: number,
	paused: boolean,
	length: number,
	start: number,
	nextStart: unknown, -- the NextStart attribute as published (the readers check it is a number)
	speed: number?, -- song seconds per server second (a player DJ's deck, DalbitMix's DeckPlaying); nil: 1, the house's
}

-- the drop signal's payload (dropLoop)
type DropCue = { track: string, kind: string, time: number, peak: boolean }
-- a cue the cue clock passed (CueClock.Cue's shape)
type ClockCue = { t: number, kind: string, peak: boolean? }
type BeatTrack = D.BeatTrack
type Follower = typeof(D.ClubBeat.follow())

type S = State.State
-- what a venue's mix's end reads (swapAt, cuesOf, beatOf): ECLIPSE's state or a show venue's own table (VenueStage)
export type MixVenue = {
	config: Configuration,
	beatSource: D.BeatSource,
	cues: { [string]: D.Cues },
	warned: { [string]: boolean },
}

local ClubLifeMusic = {}

ClubLifeMusic.PLAYERS = table.freeze(string.split(CL.DjPlayers, PLAYER_SEPARATOR))

-- the zone's player placed outside the Building: the tagged player of that zone and name
local function placedPlayer(venue: Venue.Venue): Instance?
	for _, p in CollectionService:GetTagged(Kit.Sound.Sync.tag) do
		if p.Name == venue.player and p:GetAttribute(N.Music.Zone) == venue.zone then
			return p
		end
	end
	return nil
end

function ClubLifeMusic.playerOf(dalbit: Instance, venue: Venue.Venue): Instance?
	local b = dalbit:FindFirstChild(N.Inst.Building)
	local sound = if b ~= nil then b:FindFirstChild(N.Inst.Sound) else nil
	local zone = if sound ~= nil then sound:FindFirstChild(N.Music.ZonePrefix .. venue.zone) else nil
	local found = if zone ~= nil then zone:FindFirstChild(venue.player) else nil
	if found ~= nil then
		return found
	end
	return placedPlayer(venue)
end

function ClubLifeMusic.player(S: S): Instance?
	return ClubLifeMusic.playerOf(S.dalbit, S.venue)
end

function ClubLifeMusic.playing(S: S): Playing?
	if Hold.handed(S) then
		return Hold.source(S)
	end
	local p = ClubLifeMusic.player(S)
	if p == nil then
		return nil
	end
	return ClubLifeMusic.playingOf(p)
end

function ClubLifeMusic.playingOf(p: Instance): Playing?
	local track, trackStart = p:GetAttribute(N.Music.Track), p:GetAttribute(N.Music.TrackStart)
	if track == nil or trackStart == nil then
		return nil
	end
	-- the player's attributes as Playlists publishes them: Track a key, TrackStart and PausedAt server times
	local key, start, paused = track :: string, trackStart :: number, p:GetAttribute(N.Music.PausedAt) :: number?
	local now = workspace:GetServerTimeNow()
	return {
		key = key,
		pos = Transport.at(start, paused, now),
		now = now,
		paused = paused ~= nil,
		length = (p :: Sound).TimeLength, -- the zone's player, a Sound named by its playlist's first key
		start = start,
		nextStart = p:GetAttribute(N.Music.NextStart),
	}
end

-- the track's published cue map (<CueMapAttribute><key> on ReplicatedStorage.ClubLife, ClubLifeSetup's), or nil
local function publishedMap(S: MixVenue, key: string): string?
	local map = S.config:GetAttribute(C.CueMapAttribute .. key)
	return if type(map) == "string" then map else nil
end

function ClubLifeMusic.cuesOf(S: MixVenue, key: string): D.Cues
	if S.cues[key] == nil then
		S.cues[key] = (ClubCues.parse(publishedMap(S, key)))
	end
	return S.cues[key]
end

-- the track's published BPM (<TempoAttribute><key> on ReplicatedStorage.ClubLife), or nil
local function publishedBpm(S: MixVenue, key: string): number?
	local bpm = S.config:GetAttribute(C.TempoAttribute .. key)
	return if type(bpm) == "number" and bpm > 0 then bpm else nil
end

function ClubLifeMusic.beatOf(S: MixVenue, key: string): number?
	local bpm = publishedBpm(S, key)
	return if bpm ~= nil then SECONDS_A_MINUTE / bpm else nil
end

-- track key's shared beat while the switch (an attribute of S.config) is true; nil for today's timing: the switch off,
-- or the source without a Track for key (warned once per track)
local function beatTrack(S: MixVenue, switch: string, key: string): BeatTrack?
	if S.config:GetAttribute(switch) ~= true then
		return nil
	end
	local track, reason = S.beatSource:track(key)
	if track == nil and Rules.firstTime(S.warned, WARN.NoBeat .. key) then
		warn(
			string.format(
				"ClubLifeMusic: no shared beat for track %s (%s): its DJs and drops run on today's timing",
				key,
				tostring(reason)
			)
		)
	end
	return track
end

function ClubLifeMusic.swapAt(S: MixVenue, p: Playing): (number?, number)
	local track = beatTrack(S, NPCS, p.key)
	if track ~= nil then
		return B2B.swapOn(p.length, ClubBeat.phrases(track), B, C.Gear.MixPhrases)
	end
	return B2B.swapAt(p.length, ClubLifeMusic.cuesOf(S, p.key), ClubLifeMusic.beatOf(S, p.key), B, C.Gear.MixPhrases)
end

function ClubLifeMusic.trackHandovers(S: S, p: Playing): { number }
	local track = beatTrack(S, NPCS, p.key)
	if track ~= nil then
		return B2B.trackHandoversOn(p.length, ClubBeat.phrases(track), B, C.Gear.MixPhrases)
	end
	local cues, beat = ClubLifeMusic.cuesOf(S, p.key), ClubLifeMusic.beatOf(S, p.key)
	return B2B.trackHandovers(p.length, cues, beat, B, C.Gear.MixPhrases)
end

-- the playing track's bpm, seconds into it, first downbeat (its cue map's first cue, kept per key) and the hype
local function djBeat(S: S, p: Playing?): (number?, number?, number, boolean)
	if p == nil then
		return nil, nil, 0, DanceTempo.hyped(S.eventOn, nil)
	end
	local key = p.key
	local bpm = publishedBpm(S, key)
	if bpm == nil then
		bpm = C.Tempo[key]
	end
	if S.djDownbeats[key] == nil then
		S.djDownbeats[key] = DanceTempo.downbeat(publishedMap(S, key))
	end
	return bpm, p.pos, S.djDownbeats[key], DanceTempo.hyped(S.eventOn, key)
end

-- the playing track's shared grid for the DJs (the Djs switch on and a Track): true, the Track's bpm, the beats since
-- its zero and the hype; false when they dance on djBeat
local function djGrid(S: S, p: Playing?): (boolean, number?, number?, boolean)
	local track = if p ~= nil then beatTrack(S, DJS, p.key) else nil
	if p == nil or track == nil then
		return false, nil, nil, false
	end
	return true, track.bpm, ClubBeat.beats(track, p.pos), DanceTempo.hyped(S.eventOn, p.key)
end

function ClubLifeMusic.djRate(S: S, moveName: string): number
	local p = ClubLifeMusic.playing(S)
	local onGrid, gridBpm, _, gridHyped = djGrid(S, p)
	if onGrid then
		return DanceTempo.rate(moveName, gridBpm, gridHyped)
	end
	local bpm, _, _, hyped = djBeat(S, p)
	return DanceTempo.rate(moveName, bpm, hyped)
end

-- a DJ's own loop now: its rate and its place on the beat (nil: no place), and the playing track
local function djPlace(S: S, moveName: string): (number, number?, Playing?)
	local p = ClubLifeMusic.playing(S)
	local onGrid, gridBpm, beats, gridHyped = djGrid(S, p)
	if onGrid then
		local rate = DanceTempo.rate(moveName, gridBpm, gridHyped)
		return rate, if beats ~= nil then DanceTempo.positionAt(moveName, gridBpm, beats, gridHyped) else nil, p
	end
	local bpm, seconds, downbeat, hyped = djBeat(S, p)
	local rate = DanceTempo.rate(moveName, bpm, hyped)
	return rate, if seconds ~= nil then DanceTempo.position(moveName, bpm, seconds, downbeat, hyped) else nil, p
end

function ClubLifeMusic.djStart(S: S, track: AnimationTrack, moveName: string)
	local rate, at = djPlace(S, moveName)
	track:AdjustSpeed(rate)
	if at ~= nil then
		track.TimePosition = at
	end
end

-- moveName's animation id (nil for none or 0)
local function idOf(moveName: string): number?
	local id = C.Anim[moveName]
	return if id ~= nil and id ~= 0 then id else nil
end

function ClubLifeMusic.djRecord(S: S, moveName: string): DanceRecord.Record?
	local id = idOf(moveName)
	if id == nil then
		return nil
	end
	local rate, at, p = djPlace(S, moveName)
	local names = ClubAnim.names()
	return DanceRecord.make({
		id = id,
		name = moveName,
		track = if p ~= nil then p.key else nil,
		clock = if p ~= nil then names.Clock.Music else names.Clock.Server,
		now = if p ~= nil then p.pos else workspace:GetServerTimeNow(),
		position = if at ~= nil then at else 0,
		rate = rate,
		speed = if p ~= nil then p.speed else nil,
		looped = true,
		priority = names.Priority.Action,
		fade = C.Fade,
	})
end

function ClubLifeMusic.djSteer(S: S, track: AnimationTrack, moveName: string)
	local p = ClubLifeMusic.playing(S)
	local onGrid, gridBpm, beats, gridHyped = djGrid(S, p)
	if onGrid then
		DanceTempo.steerAt(track, moveName, gridBpm, beats, gridHyped)
		return
	end
	local bpm, seconds, downbeat, hyped = djBeat(S, p)
	DanceTempo.steer(track, moveName, bpm, seconds, downbeat, hyped)
end

-- the drops this tick fires: the semantic stream's peaks the follower crossed (track on the shared beat), else the
-- cue clock's cues
local function fireDrops(S: S, key: string, cues: { ClockCue }, track: BeatTrack?, follower: Follower, p: Playing)
	local events = follower:step(track, p.pos, p.now, p.paused, CL.SeekJump)
	if track ~= nil then
		for _, e in events do
			if ClubBeat.isPeak(e) then
				S.dropSignal:Fire({ track = key, kind = ClubCues.KIND.drop, time = e.time, peak = ClubBeat.isMajor(e) })
			end
		end
		return
	end
	for _, cue in cues do
		S.dropSignal:Fire({ track = key, kind = cue.kind, time = cue.t, peak = cue.peak == true })
	end
end

-- one tick of the drop signal: the cues passed, the player on air at a new track, the mix's end at a new start
local function dropTick(S: S, clock: D.Clock, follower: Follower, mix: DjMix.Mix)
	local p = ClubLifeMusic.playing(S)
	if p == nil then
		return
	end
	local key = p.key
	local track = beatTrack(S, NPCS, key)
	local map = if track ~= nil then NO_CUES else ClubLifeMusic.cuesOf(S, key)
	local last = clock.track
	local cues, change = CueClock.step(clock, key, p.pos, p.now, p.paused, map, CL.SeekJump, p.speed)
	local mixDue = DjMix.step(mix, DjOnAirChange.of(change, last, key, Hold.handed(S)), p.start, p.paused)
	S.onAir = mix.onAir
	fireDrops(S, key, cues, track, follower, p)
	if mixDue then
		local _, mixEnd = ClubLifeMusic.swapAt(S, p)
		DjMix.publishEnd(mix, p.start, mixEnd, p.speed)
	end
end

function ClubLifeMusic.dropLoop(S: S)
	local clock = CueClock.new()
	local follower = ClubBeat.follow()
	local mix = DjMix.new({
		players = ClubLifeMusic.PLAYERS,
		onAir = S.onAir,
		names = { OnAir = CL.DjOnAir, MixEnd = CL.DjMixEnd },
		set = function(name: string, value: string | number)
			S.config:SetAttribute(name, value)
		end,
	})
	while S.script.Parent ~= nil do
		dropTick(S, clock, follower, mix)
		task.wait(C.Tick)
	end
end

-- a hype DJ's drop move, into seconds into it (nil: from its start)
local function playDrop(S: S, d: State.Npc, into: number?)
	if d.role == CL.DjHype and not d.moving and d.dropTrack ~= nil then
		local rate = ClubLifeMusic.djRate(S, B.DropMove)
		d.dropTrack:Play(C.Fade)
		d.dropTrack:AdjustSpeed(rate)
		if into ~= nil then
			d.dropTrack.TimePosition = into * rate
		end
		if not Hold.handed(S) then
			Speech.hype(S, d)
		end
	end
end

-- the clients' play (onDrop's header): d's drop move published to start at the drop's song time plus its lag (now on
-- the Server clock with no track); as it starts, its line stamped with the server time it starts at, or, the DJ walking
-- since, the move stopped
local function publishDrop(S: S, d: State.Npc, cue: DropCue, p: Playing?)
	local id = idOf(B.DropMove)
	if id == nil then
		return
	end
	local names = ClubAnim.names()
	local rate = ClubLifeMusic.djRate(S, B.DropMove)
	local now = workspace:GetServerTimeNow()
	local at = now
	local rec: DanceRecord.Record
	if p ~= nil then
		local begins = cue.time + ClubDance.lag(C, cue.track, cue.time, d.name)
		local speed = if p.speed ~= nil and p.speed > 0 then p.speed else 1
		at = p.now + (begins - p.pos) / speed
		rec = DanceRecord.make({
			id = id,
			name = B.DropMove,
			track = cue.track,
			clock = names.Clock.Music,
			now = begins,
			position = 0,
			rate = rate,
			speed = p.speed,
			looped = false,
			priority = names.Priority.Action2,
			fade = C.Fade,
		})
	else
		rec = DanceRecord.make({
			id = id,
			name = B.DropMove,
			clock = names.Clock.Server,
			now = now,
			position = 0,
			rate = rate,
			looped = false,
			priority = names.Priority.Action2,
			fade = C.Fade,
		})
	end
	ClubAnim.play(d, S.venue.id, names.Slot.Shot, rec)
	-- as the move starts: a DJ walking since stops it (the server-played path skips it), else the line, stamped
	task.delay(math.max(at - now, 0), function()
		if d.moving then
			ClubAnim.stop(d, names.Slot.Shot, C.Fade)
		elseif not Hold.handed(S) then
			Speech.hype(S, d, nil, at)
		end
	end)
end

function ClubLifeMusic.onDrop(S: S, payload: unknown)
	if type(payload) ~= "table" then
		if Rules.firstTime(S.warned, N.Warn.DropPayload) then
			warn("ClubLifeMusic: a drop signal without its cue table: the DJs' drop moves skip it")
		end
		return
	end
	local cue = payload :: DropCue -- the drop signal's table, as dropTick fires it
	if cue.kind ~= N.Cue.Drop then
		return
	end
	local p = ClubLifeMusic.playing(S)
	if ClubAnim.on() then
		for _, d in S.djs do
			if d.role == CL.DjHype and not d.moving and d.dropTrack ~= nil then
				publishDrop(S, d, cue, p)
			end
		end
		return
	end
	local seconds = if p ~= nil then p.pos else nil
	for _, d in S.djs do
		if d.role == CL.DjHype and not d.moving and d.dropTrack ~= nil then
			local late = if seconds ~= nil
				then seconds - (cue.time + ClubDance.lag(C, cue.track, cue.time, d.name))
				else nil
			if late ~= nil and late < 0 then
				task.delay(-late, playDrop, S, d, nil)
			else
				playDrop(S, d, late)
			end
		end
	end
end

return table.freeze(ClubLifeMusic)
