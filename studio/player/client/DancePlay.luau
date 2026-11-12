--!strict
-- How a dance's animation runs on the local player, for the DANCE panel (Kit.Emotes), by the rule every dancer in the
-- club plays by (DanceTempo, brief 18 item 33). In a show venue (ECLIPSE or the stadium: env.inClub) a move with a beat
-- plays at one of DanceTempo.scales'
-- steps (Kit.ClubLife.SliderSteps: 0.5x, 1x, 1.5x and, for a double-time move, 2x) times the move's own beats at the
-- playing track's tempo (DanceTempo.speed), on club tracks and hyped alike: DanceTempo.scale picks the step nearest
-- the speed slider (the Player attribute Kit.Emotes.SpeedAttribute). Untouched (the attribute unset) the slider sits
-- at the default notch: while hyped (a hard track, or the event: DanceTempo.hyped) a double-time move's HardCycle
-- step (2x), so the player dances it as the crowd does; else 1x. It starts from DanceTempo.position at that step, so
-- its beat lands on the playing track's, and while hyped it is phase-locked there every LockTick
-- (DanceTempo.steer). Outside the venues it plays at its base tempo times the slider's value, continuous from SliderMin
-- to SliderMax (SpeedDefault when unset), from where it starts. A name DanceBeats lacks (Roblox's default dances,
-- dance to dance3) has no beat: it plays at the slider's value everywhere, with no beat start and no lock. The bpm
-- is the playing track's Tempo attribute on the venue's Configuration, the downbeat the first cue of its CueMap
-- attribute, and its time DanceTempo.track's (all read when a dance starts, again when the track or the event
-- changes, and at each lock). With the venue's ShowBeatDancers on and a shared-beat grid for the
-- track (env.tempo.grid, DanceTempo.grid: the venue's show beat), the bpm and the downbeat come from the shared beat instead:
-- the Track's nominal bpm, and the beats since the grid's zero as seconds at that bpm from a downbeat of 0; else from
-- the Tempo_<key> and CueMap_<key> attributes as above. A track with no tempo plays the move at its authored speed (its one step is 1x), and
-- with no tempo or no cue map the start stays where it is. A pair's dance also starts at the server time its pair began (sync.startedAt) when
-- the beat gives no place, and while it is a pair's it ignores the slider and takes the default (the two players'
-- sliders may differ, and the halves must stay together); a dance continues from a position (sync.position) when it
-- swaps halves.
-- A track loaded before its animation has arrived has Length 0: a once-off one played then ends at once, and a dance
-- placed then starts off its beat or its pair's place. DancePlay.loaded waits for the Length, at most a bound
-- (Kit.Emotes.LoadWait): the emote wheel waits on it before it plays, and follow() places a dance again once it has
-- loaded.
-- A change of venue mid-dance (env.venue's answer differs at a clubChanged) moves the dance's music watch to the new
-- venue's player and, inside a venue, lands the dance on its beat. Music that arrives in a venue after the dance
-- started (a player streaming in, seen at the lock's tick) is taken up the same way.
-- A player DJ's deck on air (brief 61 item 146): each dance session (follow, until its stop) asks env.onAir for the
-- composer of the player DJ zone of the venue it follows (env.zoneOf of env.venue's answer: ECLIPSE's
-- Kit.ClubLife.SoundZone while it follows ECLIPSE, none for another venue), and asks again, its last cleaned first, when
-- that zone changes (a change of venue);
-- the composer's watches live in a scope of the session's own (DancePlay.onAirOf), cleaned as the session stops. While
-- the composed source gives a player other than env.music()'s (the deck on air), the session's track key, its time and
-- tempo are the deck's: its key, its TimePosition, and the bpm, time and downbeat at the deck's PlaybackSpeed
-- (DancePlay.onTempo: bpm x speed, seconds / speed, so the dance keeps the deck's beat in wall time at any tempo); a deck
-- with no key places nothing. Otherwise, with no composer, or with the source dark (no deck lit), the music is
-- env.music()'s exactly as above. The lock's tick also re-places the dance when the deck on air or its key changes.
-- reading(name?, value?) is what the speed slider shows at `value` (the attribute when nil, maybe unset): for move
-- name in a venue (a move with a beat) the step it picks and the steps (its notches), else the value itself (or
-- SpeedDefault) and no steps; its track and tempo are the latest running dance session's (the deck on air while it
-- follows one, as the beat does). DancePlay.label(value) is its label text ("1.5×").
-- The pure plan and position are tested offline (studio/player/tests/dance.luau); new() reads the place through env:
--   tempo           ReplicatedStorage.DalbitClub.DanceTempo
--   life            ReplicatedStorage.ClubLife (LockTick; the Tempo and CueMap attributes when lifeHere is nil)
--   lifeHere()      optional: the Configuration of the venue env.venue names (the Tempo and CueMap attributes)
--   venue()         optional: the venue id whose music and beat a dance follows (the venue the player is in, else
--                   ECLIPSE), passed to env.tempo.grid; nil: ECLIPSE's, with no venue change
--   hard()          optional: that venue's own hard set for env.tempo.hyped, nil for the published ECLIPSE one
--   player          the LocalPlayer (the slider's attribute)
--   music()         the AudioPlayer of the venue env.venue names (VenueMusic.of's; nil env.venue: ECLIPSE's), or nil
--   inClub()        whether the player is in a show venue
--   clubChanged     a signal that fires when inClub() or venue() may have changed
--   eventOn()       whether that venue's event is on (ECLIPSE: DancePlay.eventOf's)
--   eventChanged    a signal that fires when it may have changed
--   now()           the server's clock
--   every           (seconds, fn) -> stop: runs fn every `seconds` until stop() (DancePlay.every when nil)
--   speedAttribute, speedDefault, tempoPrefix, cuePrefix, loadWait   Kit.Emotes'
--   wait, spawn     task.wait's and task.spawn's contracts (task.wait and task.spawn when nil)
--   names           the attribute names follow() reads (DancePlay.Names; DancePlay.names() when nil)
--   zoneOf          optional: (venueId?) -> zone?, the player DJ zone a dance in that venue follows (DancePlay.zoneOf
--                   when nil)
--   onAir           optional: (zone) -> (OnAir?, stop), a session's composer for that zone and its cleanup
--                   (DancePlay.onAirOf when nil)
-- Names, each from its owner, required only inside the functions that run in the place, so the offline test loads this
-- module alone: DancePlay.names() gives a playlist player's Track and TrackStart (ReplicatedStorage.DalbitSound's
-- SoundNames.Attr) and ClubLife's LockTick (ReplicatedStorage.DalbitClub's ClubNames.Config); eventOf reads SkySync
-- (ReplicatedStorage.DalbitSky's SkyNames.Inst) and ClubLife's EventAttribute (ClubNames.Config); musicOf finds the rig
-- by BuildNames' (ReplicatedStorage.DalbitShared.BuildNames: Templates.ClubRig, Rig.Model, Rig.Music) and the Building
-- (Root, Building) by PlaceNames', which it waits for in ReplicatedStorage.DalbitShared (PlayerNames.Shared); zoneOf
-- reads Kit.ClubLife's Venue and SoundZone (ReplicatedStorage.DalbitShared.Kit); onAirOf is MixOnAir.new (this
-- folder's) over a DalbitShared.Scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DancePlay. Mirror of studio/player/client/DancePlay.luau in the
-- project folder.
local PlayerNames = require("./PlayerNames")

-- the shared PlaceNames' type from its static path; musicOf waits for it by name at run time
type PlaceNamesT = typeof(require(game:GetService("ReplicatedStorage").DalbitShared.PlaceNames))

local DancePlay = {}

-- the attribute names follow() reads: a playlist player's Track and TrackStart, and ClubLife's LockTick
export type Names = { Track: string, TrackStart: string, LockTick: string }
-- the on-air music (MixOnAir's, by shape): a source gives the playing AudioPlayer and its track key; a composer takes the
-- house source and a prepare and gives the source to read
export type Source = () -> (AudioPlayer?, string?)
export type OnAir = (house: Source, prepare: (trackKey: string) -> boolean) -> Source

-- follow()'s attribute names from their owners (SoundNames.Attr, ClubNames.Config), required when called
function DancePlay.names(): Names
	local SoundNames = require("../DalbitSound/SoundNames")
	local ClubNames = require("../DalbitClub/ClubNames")
	return table.freeze({
		Track = SoundNames.Attr.Track,
		TrackStart = SoundNames.Attr.TrackStart,
		LockTick = ClubNames.Config.LockTick,
	})
end

-- the speed, start position (the animation's own seconds, or nil to start where it is) and step (nil outside the
-- venues or for a name with no beat) of a dance called name, with the slider at `slider` (nil when untouched: `default`
-- outside the venues, the default notch in one) and the club hyped or not; bpm, seconds (the track's time) and downbeat
-- are nil when unknown. Outside the venues, or for a name with no beat (tempo.base nil), the slider's speed from where
-- it is
function DancePlay.plan(
	tempo: any,
	inClub: boolean,
	name: string,
	slider: number?,
	default: number,
	hyped: boolean,
	bpm: number?,
	seconds: number?,
	downbeat: number?
): (number, number?, number?)
	if not inClub or tempo.base(name) == nil then
		return if slider ~= nil then slider else default, nil, nil
	end
	local scale = tempo.scale(name, bpm, slider, hyped)
	local speed = tempo.rate(name, bpm, hyped, scale)
	if bpm == nil or seconds == nil or downbeat == nil then
		return speed, nil, scale
	end
	return speed, tempo.position(name, bpm, seconds, downbeat, hyped, scale), scale
end

local LABEL = "%.2f" -- a value to the hundredth (the smooth slider's), a trailing 0 dropped below to one decimal

-- the speed slider's label text for `value`: "0.73×", "1.5×", "1.0×"
function DancePlay.label(value: number): string
	local text = string.gsub(string.format(LABEL, value), "(%.%d)0$", "%1")
	return text .. "×"
end

-- the bpm, time and downbeat of a song playing at PlaybackSpeed speed, in wall-time terms: bpm x speed, seconds / speed
-- and downbeat / speed (each nil kept), so a beat position and a rate taken from them match what is heard; as given at
-- speed 1 or a speed that isn't above 0
function DancePlay.onTempo(
	bpm: number?,
	seconds: number?,
	downbeat: number?,
	speed: number
): (number?, number?, number?)
	if speed == 1 or speed <= 0 then
		return bpm, seconds, downbeat
	end
	return if bpm ~= nil then bpm * speed else nil,
		if seconds ~= nil then seconds / speed else nil,
		if downbeat ~= nil then downbeat / speed else nil
end

-- the player DJ zone a dance in venue venueId follows: ECLIPSE's music zone (Kit.ClubLife.SoundZone) while the dance
-- follows ECLIPSE (Kit.ClubLife.Venue, or no venue), else nil (no on-air music for another venue's dances)
function DancePlay.zoneOf(venueId: string?): string?
	-- required here, not at the top: no require cycle, but the offline test loads this module alone and Kit's place path
	-- doesn't resolve there (the header's Names paragraph)
	local Kit = require("../DalbitShared/Kit")
	return if venueId == nil or venueId == Kit.ClubLife.Venue then Kit.ClubLife.SoundZone else nil
end

-- a dance session's on-air composer for zone (MixOnAir.new; nil for a zone no player DJ venue plays) and the cleanup of
-- its watches, which live in a scope of the session's own
function DancePlay.onAirOf(zone: string): (OnAir?, () -> ())
	-- required here, not at the top: no require cycle, but the offline test loads this module alone, where Scope's place
	-- path doesn't resolve and MixOnAir calls game:GetService as it loads (the header's Names paragraph)
	local Scope = require("../DalbitShared/Scope")
	local MixOnAir = require("./MixOnAir")
	local scope = Scope.new()
	return MixOnAir.new(zone, scope), function()
		scope:clean()
	end
end

-- runs fn every `seconds` (task.wait) until the returned stop()
function DancePlay.every(seconds: number, fn: () -> ()): () -> ()
	local on = true
	task.spawn(function()
		while on do
			task.wait(seconds)
			if on then
				fn()
			end
		end
	end)
	return function()
		on = false
	end
end

-- whether a track's animation has loaded (its Length over 0) within `bound` seconds: `wait` (task.wait's contract: it
-- yields and returns the seconds it took; task.wait when nil) is called until the Length is known or the waits add up
-- to bound
function DancePlay.loaded(track: AnimationTrack | { Length: number }, bound: number, wait: (() -> number)?): boolean
	local step: () -> number = if wait ~= nil then wait else task.wait
	local waited = 0
	while track.Length <= 0 and waited < bound do
		waited += step()
	end
	return track.Length > 0
end

-- the event's state for DancePlay.new: eventOn() and eventChanged from ReplicatedStorage.SkySync's attribute named by
-- life's EventAttribute (Kit.ClubLife.Client; SkyNames.Inst.SkySync, ClubNames.Config.EventAttribute)
function DancePlay.eventOf(life: Instance): (() -> boolean, RBXScriptSignal)
	local SkyNames = require("../DalbitSky/SkyNames")
	local ClubNames = require("../DalbitClub/ClubNames")
	local sync = game:GetService("ReplicatedStorage"):WaitForChild(SkyNames.Inst.SkySync)
	local attribute = life:GetAttribute(ClubNames.Config.EventAttribute)
	assert(
		type(attribute) == "string",
		"DancePlay: ReplicatedStorage.ClubLife has no EventAttribute, so no event state"
	)
	return function()
		return sync:GetAttribute(attribute) == true
	end, sync:GetAttributeChangedSignal(attribute)
end

-- the loop position of an animation of `length` seconds that began at server time startedAt and runs at speed
function DancePlay.position(startedAt: number, now: number, speed: number, length: number): number
	if length <= 0 then
		return 0
	end
	return math.max(0, now - startedAt) * speed % length
end

-- The ECLIPSE set's AudioPlayer: the Music value (BuildNames.Rig.Music) of the ClubRig script
-- (BuildNames.Templates.ClubRig) in the rig's Model (BuildNames.Rig.Model) under Workspace.Dalbit.Building (it streams
-- in and out whole), found on the first call and kept; nil while it is not there, warned once when the script is there
-- without its value. The Building it watches is kept with its DescendantAdded connection, which is disconnected when
-- that Building leaves the workspace (the next call finds the Building there then)
function DancePlay.musicOf(): () -> Instance?
	local SHARED = PlayerNames.Shared
	local shared = game:GetService("ReplicatedStorage"):WaitForChild(SHARED.Folder)
	local P = require(shared:WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
	local B = require("../DalbitShared/BuildNames")
	local rig: Instance? = nil
	local watched: Instance? = nil
	local added: RBXScriptConnection? = nil
	local warned = false
	local function take(d: Instance)
		local m = d.Parent
		if d.Name == B.Templates.ClubRig and m ~= nil and m:IsA("Model") and m.Name == B.Rig.Model then
			rig = d
		end
	end
	return function()
		if watched ~= nil and not watched:IsDescendantOf(workspace) then
			watched = nil
			if added ~= nil then
				added:Disconnect()
				added = nil
			end
		end
		if watched == nil then
			local dalbit = workspace:FindFirstChild(P.Root)
			local building = if dalbit ~= nil then dalbit:FindFirstChild(P.Building) else nil
			if building == nil then
				return nil
			end
			watched = building
			for _, d in building:GetDescendants() do
				take(d)
			end
			added = building.DescendantAdded:Connect(take)
		end
		if rig ~= nil and not rig:IsDescendantOf(workspace) then
			rig = nil
		end
		local value = if rig ~= nil then rig:FindFirstChild(B.Rig.Music) else nil
		if rig ~= nil and value == nil and not warned then
			warned = true
			warn("DancePlay: the rig's ClubRig script has no Music value, so dances do not follow the set's music")
		end
		return if value ~= nil then (value :: ObjectValue).Value else nil
	end
end

export type Sync = { startedAt: number?, position: number? }
export type Handle = { stop: () -> () }
-- new()'s place (the header lists each field)
export type Env = {
	tempo: any,
	life: Instance,
	lifeHere: (() -> Instance)?,
	venue: (() -> string)?,
	hard: (() -> { string }?)?,
	player: Player,
	music: () -> Instance?,
	inClub: () -> boolean,
	clubChanged: RBXScriptSignal,
	eventOn: () -> boolean,
	eventChanged: RBXScriptSignal,
	now: () -> number,
	every: ((seconds: number, fn: () -> ()) -> () -> ())?,
	speedAttribute: string,
	speedDefault: number,
	tempoPrefix: string,
	cuePrefix: string,
	loadWait: number,
	wait: (() -> number)?,
	spawn: ((fn: () -> ()) -> any)?,
	names: Names?,
	zoneOf: ((venueId: string?) -> string?)?,
	onAir: ((zone: string) -> (OnAir?, () -> ()))?,
}
-- a dance session's on-air link: its zone, the composed source (nil: none), its cleanup, and the deck and key it last
-- placed the dance on
type Air = {
	zone: string?,
	source: Source?,
	stop: (() -> ())?,
	deck: AudioPlayer?,
	key: string?,
}
export type Dance = {
	follow: (track: AnimationTrack, name: string, sync: Sync?) -> Handle,
	reading: (name: string?, value: number?) -> (number, { number }?),
}

function DancePlay.new(env: Env): Dance
	local names: Names = if env.names ~= nil then env.names else DancePlay.names()
	-- a warning naming the module, once per reason
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string)
		if warned[reason] == nil then
			warned[reason] = true
			warn("DancePlay: " .. reason)
		end
	end

	-- the venue the dance follows: nil, ECLIPSE's, with no env.venue
	local function venue(): string?
		return if env.venue ~= nil then env.venue() else nil
	end

	-- the house source an on-air composer falls back on: the venue's player (its key is read on today's path, never
	-- through the composer); a dance compiles nothing ahead, so its prepare has nothing to do
	local function house(): (AudioPlayer?, string?)
		return env.music() :: AudioPlayer?, nil
	end
	local function prepared(_trackKey: string): boolean
		return true
	end

	-- whether the playing track `key` has the venue at its hype
	local function isHyped(key: string?): boolean
		return env.tempo.hyped(env.eventOn(), key, if env.hard ~= nil then env.hard() else nil)
	end

	-- a track key's bpm, time (from seconds, the song's) and first downbeat; nil each when unknown. On the show's shared
	-- beat (the Dancers switch on and a beat for the track: tempo.grid) the time is the beats since the grid's zero as
	-- seconds at its nominal bpm (tempo.gridSeconds) from a downbeat of 0, so position and steer run on the shared beat
	local function beatOf(key: string, seconds: number?): (number?, number?, number?)
		local grid = if env.tempo.grid ~= nil then env.tempo.grid(key, venue()) else nil
		if grid ~= nil then
			local beats = if seconds ~= nil then grid.at(seconds) else nil
			return grid.bpm, if beats ~= nil then env.tempo.gridSeconds(grid.bpm, beats) else nil, 0
		end
		local life = if env.lifeHere ~= nil then env.lifeHere() else env.life
		local bpm = life:GetAttribute(env.tempoPrefix .. key)
		local map = life:GetAttribute(env.cuePrefix .. key)
		local downbeat = if type(map) == "string" and map ~= "" then env.tempo.downbeat(map) else nil
		return if type(bpm) == "number" then bpm else nil, seconds, downbeat
	end

	-- the deck on air a session's air gives and its key, or nil (no air, no composer, the house or no deck lit)
	local function deckOf(air: Air?): (AudioPlayer?, string?)
		local source = if air ~= nil then air.source else nil
		if source == nil then
			return nil, nil
		end
		local player, key = source()
		if player == nil or player == env.music() then
			return nil, nil
		end
		return player, key
	end

	-- the playing track's key, bpm, time and first downbeat; nil each when unknown: the deck on air's (its key and
	-- TimePosition, in wall-time terms at its PlaybackSpeed: DancePlay.onTempo), else the venue's player's
	local function context(air: Air?): (string?, number?, number?, number?)
		local deck, deckKey = deckOf(air)
		if deck ~= nil then
			if deckKey == nil then
				return nil, nil, nil, nil
			end
			local bpm, seconds, downbeat = beatOf(deckKey, deck.TimePosition)
			bpm, seconds, downbeat = DancePlay.onTempo(bpm, seconds, downbeat, deck.PlaybackSpeed)
			return deckKey, bpm, seconds, downbeat
		end
		local audio = env.music()
		if audio == nil then
			return nil, nil, nil, nil
		end
		local key, seconds = env.tempo.track(audio)
		if key == nil then
			return nil, nil, nil, nil
		end
		local bpm, at, downbeat = beatOf(key, seconds)
		return key, bpm, at, downbeat
	end

	-- the slider's value, nil while untouched and for a pair's dance (its default)
	local function slider(sync: Sync?): number?
		if sync ~= nil and sync.startedAt ~= nil then
			return nil
		end
		return env.player:GetAttribute(env.speedAttribute) :: number?
	end

	-- Sets the track's speed for the dance `name` and, with `place`, its position (the beat's, else sync's), on the
	-- session's air (the deck on air while there is one)
	local function apply(track: AnimationTrack, name: string, place: boolean, sync: Sync?, air: Air?)
		local key, bpm, seconds, downbeat = context(air)
		local inClub = env.inClub()
		local hyped = isHyped(key)
		local speed, offset =
			DancePlay.plan(env.tempo, inClub, name, slider(sync), env.speedDefault, hyped, bpm, seconds, downbeat)
		track:AdjustSpeed(speed)
		if not place then
			return
		end
		if offset == nil and sync ~= nil then
			if sync.position ~= nil then
				offset = sync.position
			elseif sync.startedAt ~= nil then
				offset = DancePlay.position(sync.startedAt, env.now(), speed, track.Length)
			end
		end
		if offset ~= nil then
			track.TimePosition = offset
		end
	end

	-- the phase lock: in the club while hyped, a dance with a beat has its speed nudged back onto the beat at its step
	local function lock(track: AnimationTrack, name: string, sync: Sync?, air: Air?)
		if not env.inClub() or env.tempo.base(name) == nil then
			return
		end
		local key, bpm, seconds, downbeat = context(air)
		if downbeat ~= nil and isHyped(key) then
			local scale = env.tempo.scale(name, bpm, slider(sync), true)
			env.tempo.steer(track, name, bpm, seconds, downbeat, true, scale)
		end
	end

	-- the latest dance session's on-air link, while it runs: the slider's reading reads the music through it
	local current: Air? = nil

	-- a session's on-air link let go: its composer's watches cleaned
	local function unbindAir(air: Air)
		local stop = air.stop
		air.zone, air.source, air.stop, air.deck, air.key = nil, nil, nil, nil, nil
		if stop ~= nil then
			stop()
		end
	end

	-- a session's on-air link bound to the followed venue's zone: a new composer (the last one's watches cleaned) when
	-- the zone changed, none for no zone; the deck it last placed on is kept, so the lock's tick sees a change
	local function bindAir(air: Air)
		local zoneOf: (venueId: string?) -> string? = if env.zoneOf ~= nil then env.zoneOf else DancePlay.zoneOf
		local zone = zoneOf(venue())
		if zone == air.zone and air.stop ~= nil then
			return
		end
		local deck, key = air.deck, air.key
		unbindAir(air)
		air.deck, air.key = deck, key
		if zone == nil then
			return
		end
		local onAirOf: (zone: string) -> (OnAir?, () -> ()) = if env.onAir ~= nil then env.onAir else DancePlay.onAirOf
		local onAir, stop = onAirOf(zone)
		air.zone, air.stop = zone, stop
		if onAir ~= nil then
			air.source = onAir(house, prepared)
		end
	end

	-- Applies the plan to a track that has just been played, and keeps it: placed again once its animation has loaded
	-- when it hadn't yet (DancePlay.loaded, within loadWait), the slider re-sets its speed (and, in a venue, re-lands it
	-- on the beat at its new step), leaving or entering the club too, a new track or the event's start or end in the
	-- club re-lands it on the beat, and the lock holds it there. A new venue moves the music's watch and, in a venue,
	-- re-lands it; so does music arriving after the start (the lock's tick). stop() lets go.
	local function follow(track: AnimationTrack, name: string, sync: Sync?): Handle
		-- the session's on-air link, bound to the followed venue's zone (bindAir) before the first placing
		local air: Air = { zone = nil, source = nil, stop = nil, deck = nil, key = nil }
		current = air
		bindAir(air)
		air.deck, air.key = deckOf(air)
		apply(track, name, true, sync, air)
		local held = true
		if track.Length <= 0 then
			local spawn: (() -> ()) -> any = if env.spawn ~= nil then env.spawn else task.spawn
			spawn(function()
				local isLoaded = DancePlay.loaded(track, env.loadWait, env.wait)
				if not held then
					return
				elseif isLoaded then
					apply(track, name, true, sync, air)
				else
					warnOnce(name .. "'s animation did not load within LoadWait, so it is not placed on its beat again")
				end
			end)
		end
		local connections = {}
		-- the music's Track and TrackStart watch, on the player it was last bound to
		local musicConnections: { RBXScriptConnection } = {}
		local bound: Instance? = nil
		local function bindMusic()
			for _, c in musicConnections do
				c:Disconnect()
			end
			table.clear(musicConnections)
			bound = env.music()
			local audio = bound
			if audio ~= nil then
				for _, attribute in { names.Track, names.TrackStart } do
					table.insert(
						musicConnections,
						audio:GetAttributeChangedSignal(attribute):Connect(function()
							apply(track, name, true, sync, air)
						end)
					)
				end
			end
		end
		local boundVenue = venue()
		table.insert(
			connections,
			env.player:GetAttributeChangedSignal(env.speedAttribute):Connect(function()
				apply(track, name, env.inClub(), sync, air)
			end)
		)
		table.insert(
			connections,
			env.clubChanged:Connect(function()
				local here = venue()
				if here == boundVenue then
					apply(track, name, false, sync, air)
					return
				end
				boundVenue = here
				bindMusic()
				bindAir(air)
				apply(track, name, env.inClub(), sync, air)
			end)
		)
		table.insert(
			connections,
			env.eventChanged:Connect(function()
				apply(track, name, true, sync, air)
			end)
		)
		bindMusic()
		local every: (number, () -> ()) -> () -> () = if env.every ~= nil then env.every else DancePlay.every
		local tick = env.life:GetAttribute(names.LockTick)
		local stopLock: (() -> ())? = nil
		if type(tick) == "number" then
			stopLock = every(tick, function()
				if env.venue ~= nil and env.inClub() then
					local audio = env.music()
					if audio ~= nil and audio ~= bound then
						bindMusic()
						apply(track, name, true, sync, air)
					end
				end
				-- the deck on air came, went or changed its track: placed on its beat again
				local deck, key = deckOf(air)
				if deck ~= air.deck or key ~= air.key then
					air.deck, air.key = deck, key
					apply(track, name, true, sync, air)
				end
				lock(track, name, sync, air)
			end)
		else
			warnOnce("ClubLife has no LockTick, so dances are not phase-locked to the beat")
		end
		return {
			stop = function()
				held = false
				if stopLock ~= nil then
					stopLock()
				end
				unbindAir(air)
				if current == air then
					current = nil
				end
				for _, c in connections do
					c:Disconnect()
				end
				table.clear(connections)
				for _, c in musicConnections do
					c:Disconnect()
				end
				table.clear(musicConnections)
			end,
		}
	end

	-- what the speed slider shows at `value` (the slider's attribute when nil) for move name: the step and the steps in
	-- a venue for a move with a beat, else the value (SpeedDefault when unset) and no steps
	local function reading(name: string?, value: number?): (number, { number }?)
		if value == nil then
			value = slider(nil)
		end
		local key, bpm = context(current)
		if name ~= nil and env.inClub() and env.tempo.base(name) ~= nil then
			return env.tempo.scale(name, bpm, value, isHyped(key)), env.tempo.scales(name, bpm)
		end
		return if value ~= nil then value else env.speedDefault, nil
	end

	return { follow = follow, reading = reading }
end

return DancePlay
