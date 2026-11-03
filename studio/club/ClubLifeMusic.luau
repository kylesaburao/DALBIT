--!strict
-- The club's music for its crowd (ClubLife): where the ECLIPSE set's player is in its track, the DJs' tempo, the drop
-- signal and the player on air. State in ClubLifeState (S.config, S.onAir, S.djDownbeats, S.cues).
--
--   ClubLifeMusic.playing() -> Playing?
--       -- the ECLIPSE set's player (Kit.ClubLife.SoundZone's, named by its playlist's first key), found again after a
--       -- Building swap, and where its track is: key, pos (seconds into it: Transport.at, GetServerTimeNow() -
--       -- TrackStart, or PausedAt while paused), now (the server time), paused, length (0 until loaded), start
--       -- (TrackStart) and nextStart (NextStart); nil without a track
--   ClubLifeMusic.cuesOf(key) -> { Cue }     -- a track's cues (its published map, <CueMapAttribute><key> on
--                                            -- ReplicatedStorage.ClubLife: its hand map, else its analysis's cues;
--                                            -- parsed once per key; an unknown or empty map has none)
--   ClubLifeMusic.beatOf(key) -> number?     -- a track's beat period for B2B: its published tempo (the BPM attribute
--       -- <TempoAttribute><key> on ReplicatedStorage.ClubLife) when there is one, else nil (B2B takes it from the cue
--       -- map, or NominalBpm)
--   The DJs' tempo, the rule every dancer plays by (DanceTempo, brief 18 item 33) at the track's BPM (its published
--   Tempo_<key>, else Kit.ClubLife.Tempo) and DanceTempo.hyped (the event on, or a hard track); ClubDance plays and
--   locks a hype DJ's dances itself, and an animation DanceBeats lacks plays at 1, unlocked:
--   ClubLifeMusic.djRate(moveName) -> number -- DanceTempo.rate, the speed of a one-shot (the DjReacts, the drop's
--                                            -- DropMove), played from its start
--   ClubLifeMusic.djStart(track, moveName)   -- plays a DJ's own loop (the DjLoops) at that rate from
--                                            -- DanceTempo.position, on the beat
--   ClubLifeMusic.djSteer(track, moveName)   -- every LockTick: sets it again and phase-locks it while hyped
--                                            -- (DanceTempo.steer)
--   ClubLifeMusic.dropLoop()
--       -- the drop signal (Kit.ClubLife.DropSignal), till the ClubLife Script goes: each Tick the cue clock (CueClock)
--       -- takes the playing track's cues whose time this tick passed, and the signal fires once for each, in time
--       -- order, with { track = its Kit.Sound.Assets key, kind = "drop" | "break" | "build" | "burst", time = its
--       -- seconds, peak = a drop's peak flag, false for the rest }. A track with an empty map fires nothing. The same
--       -- clock's track changes switch the player on air (DjOnAir, the other one at each new track), in every mode;
--       -- and each start publishes when its mix completes (DjMixEnd: TrackStart plus Gear.MixPhrases phrases,
--       -- B2B.swapAt), for the clients' DjGear
--   ClubLifeMusic.onDrop(cue)
--       -- the drop signal's listener: a hype DJ plays its drop move on each drop, from the drop's beat plus its own
--       -- lag (ClubDance.lag, as a moment's dancers): still to come, it waits for it; passed, it starts that far into
--       -- the move, and says its hype line as the move plays (ClubLifeSpeech.hype)
--   ClubLifeMusic.PLAYERS                    -- the two players (Kit.ClubLife.Client.DjPlayers): [1] the south's, A;
--                                            -- [2] the north's, B
-- Mirror of studio/club/ClubLifeMusic.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local S = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Speech = require("./ClubLifeSpeech")

local Kit, CueClock, B2B, ClubCues, Transport, ClubDance, DanceTempo =
	D.Kit, D.CueClock, D.B2B, D.ClubCues, D.Transport, D.ClubDance, D.DanceTempo
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local SECONDS_A_MINUTE = 60 -- a BPM's minute, for a beat period
local PLAYER_SEPARATOR = "," -- DjPlayers is a comma-joined list

export type Playing = {
	key: string,
	pos: number,
	now: number,
	paused: boolean,
	length: number,
	start: number,
	nextStart: unknown, -- the NextStart attribute as published (the readers check it is a number)
}

-- the drop signal's payload (dropLoop)
type DropCue = { track: string, kind: string, time: number, peak: boolean }

local ClubLifeMusic = {}

ClubLifeMusic.PLAYERS = table.freeze(string.split(CL.DjPlayers, PLAYER_SEPARATOR))

local SOUND_ZONE = C.SoundZone

function ClubLifeMusic.playing(): Playing?
	local b = S.dalbit:FindFirstChild(N.Inst.Building)
	local sound = if b ~= nil then b:FindFirstChild(N.Inst.Sound) else nil
	local zone = if sound ~= nil then sound:FindFirstChild(N.Music.ZonePrefix .. SOUND_ZONE) else nil
	local p = if zone ~= nil then zone:FindFirstChild(Kit.Sound.Playlists[SOUND_ZONE][1]) else nil
	if p == nil then
		return nil
	end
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
local function publishedMap(key: string): string?
	local map = S.config:GetAttribute(C.CueMapAttribute .. key)
	return if type(map) == "string" then map else nil
end

function ClubLifeMusic.cuesOf(key: string): D.Cues
	if S.cues[key] == nil then
		S.cues[key] = (ClubCues.parse(publishedMap(key)))
	end
	return S.cues[key]
end

-- the track's published BPM (<TempoAttribute><key> on ReplicatedStorage.ClubLife), or nil
local function publishedBpm(key: string): number?
	local bpm = S.config:GetAttribute(C.TempoAttribute .. key)
	return if type(bpm) == "number" and bpm > 0 then bpm else nil
end

function ClubLifeMusic.beatOf(key: string): number?
	local bpm = publishedBpm(key)
	return if bpm ~= nil then SECONDS_A_MINUTE / bpm else nil
end

-- the playing track's bpm, seconds into it, first downbeat (its cue map's first cue, kept per key) and the hype
local function djBeat(): (number?, number?, number, boolean)
	local p = ClubLifeMusic.playing()
	if p == nil then
		return nil, nil, 0, DanceTempo.hyped(S.eventOn, nil)
	end
	local key = p.key
	local bpm = publishedBpm(key)
	if bpm == nil then
		bpm = C.Tempo[key]
	end
	if S.djDownbeats[key] == nil then
		S.djDownbeats[key] = DanceTempo.downbeat(publishedMap(key))
	end
	return bpm, p.pos, S.djDownbeats[key], DanceTempo.hyped(S.eventOn, key)
end

function ClubLifeMusic.djRate(moveName: string): number
	local bpm, _, _, hyped = djBeat()
	return DanceTempo.rate(moveName, bpm, hyped)
end

function ClubLifeMusic.djStart(track: AnimationTrack, moveName: string)
	local bpm, seconds, downbeat, hyped = djBeat()
	track:AdjustSpeed(DanceTempo.rate(moveName, bpm, hyped))
	local at = if seconds ~= nil then DanceTempo.position(moveName, bpm, seconds, downbeat, hyped) else nil
	if at ~= nil then
		track.TimePosition = at
	end
end

function ClubLifeMusic.djSteer(track: AnimationTrack, moveName: string)
	local bpm, seconds, downbeat, hyped = djBeat()
	DanceTempo.steer(track, moveName, bpm, seconds, downbeat, hyped)
end

-- one tick of the drop signal: the cues passed, the player on air at a new track, the mix's end at a new start
local function dropTick(clock: D.Clock, mixFor: number?): number?
	local p = ClubLifeMusic.playing()
	if p == nil then
		return mixFor
	end
	local key = p.key
	local cues, change = CueClock.step(clock, key, p.pos, p.now, p.paused, ClubLifeMusic.cuesOf(key), CL.SeekJump)
	if change == N.Change.New then
		S.onAir = Rules.otherPlayer(ClubLifeMusic.PLAYERS, S.onAir)
		S.config:SetAttribute(CL.DjOnAir, S.onAir)
	end
	for _, cue in cues do
		S.dropSignal:Fire({ track = key, kind = cue.kind, time = cue.t, peak = cue.peak == true })
	end
	if not p.paused and p.start ~= mixFor then
		local _, mixEnd =
			B2B.swapAt(p.length or 0, ClubLifeMusic.cuesOf(key), ClubLifeMusic.beatOf(key), B, C.Gear.MixPhrases)
		S.config:SetAttribute(CL.DjMixEnd, p.start + mixEnd)
		return p.start
	end
	return mixFor
end

function ClubLifeMusic.dropLoop()
	local clock = CueClock.new()
	local mixFor = nil -- the TrackStart DjMixEnd was published for
	S.config:SetAttribute(CL.DjOnAir, S.onAir)
	while S.script.Parent ~= nil do
		mixFor = dropTick(clock, mixFor)
		task.wait(C.Tick)
	end
end

-- a hype DJ's drop move, into seconds into it (nil: from its start)
local function playDrop(d: S.Npc, into: number?)
	if d.role == CL.DjHype and not d.moving and d.dropTrack ~= nil then
		local rate = ClubLifeMusic.djRate(B.DropMove)
		d.dropTrack:Play(C.Fade)
		d.dropTrack:AdjustSpeed(rate)
		if into ~= nil then
			d.dropTrack.TimePosition = into * rate
		end
		Speech.hype(d)
	end
end

function ClubLifeMusic.onDrop(payload: unknown)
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
	local p = ClubLifeMusic.playing()
	local seconds = if p ~= nil then p.pos else nil
	for _, d in S.djs do
		if d.role == CL.DjHype and not d.moving and d.dropTrack ~= nil then
			local late = if seconds ~= nil
				then seconds - (cue.time + ClubDance.lag(C, cue.track, cue.time, d.name))
				else nil
			if late ~= nil and late < 0 then
				task.delay(-late, playDrop, d, nil)
			else
				playDrop(d, late)
			end
		end
	end
end

return table.freeze(ClubLifeMusic)
