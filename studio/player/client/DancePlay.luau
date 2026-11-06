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
-- reading(name?, value?) is what the speed slider shows at `value` (the attribute when nil, maybe unset): for move
-- name in a venue (a move with a beat) the step it picks and the steps (its notches), else the value itself (or
-- SpeedDefault) and no steps. DancePlay.label(value) is its label text ("1.5×").
-- The pure plan and position are tested offline (studio/player/tests/dance.luau); new() reads the place through env:
--   tempo           ReplicatedStorage.DalbitClub.DanceTempo
--   life            ReplicatedStorage.ClubLife (LockTick; the Tempo and CueMap attributes when lifeHere is nil)
--   lifeHere()      optional: the Configuration of the venue env.venue names (the Tempo and CueMap attributes)
--   venue()         optional: the venue id whose music and beat a dance follows (the venue the player is in, else
--                   ECLIPSE), passed to env.tempo.grid and env.tempo.hyped; nil: ECLIPSE's, with no venue change
--   player          the LocalPlayer (the slider's attribute)
--   music()         the AudioPlayer of the venue env.venue names (nil env.venue: ECLIPSE's), or nil
--   inClub()        whether the player is in a show venue
--   clubChanged     a signal that fires when inClub() or venue() may have changed
--   eventOn()       whether the event is on (DancePlay.eventOf's)
--   eventChanged    a signal that fires when it may have changed
--   now()           the server's clock
--   every           (seconds, fn) -> stop: runs fn every `seconds` until stop() (DancePlay.every when nil)
--   speedAttribute, speedDefault, tempoPrefix, cuePrefix, loadWait   Kit.Emotes'
--   wait, spawn     task.wait's and task.spawn's contracts (task.wait and task.spawn when nil)
--   names           the attribute names follow() reads (DancePlay.Names; DancePlay.names() when nil)
-- Names, each from its owner, required only inside the functions that run in the place, so the offline test loads this
-- module alone: DancePlay.names() gives a playlist player's Track and TrackStart (ReplicatedStorage.DalbitSound's
-- SoundNames.Attr) and ClubLife's LockTick (ReplicatedStorage.DalbitClub's ClubNames.Config); eventOf reads SkySync
-- (ReplicatedStorage.DalbitSky's SkyNames.Inst) and ClubLife's EventAttribute (ClubNames.Config); musicOf finds ECLIPSE's
-- rig by BuildNames' (ReplicatedStorage.DalbitShared.BuildNames: Templates.ClubRig, Rig.Model, Rig.Music) and the
-- Building (Root, Building) by PlaceNames', which it waits for in ReplicatedStorage.DalbitShared (PlayerNames.Shared),
-- and another venue's player by VenueNames.Default and Kit's Sound.PlacedTag, Sound.PlacedZoneAttribute and
-- ShowVenues[venue].Zone (ReplicatedStorage.DalbitShared.Kit).
--   DancePlay.musicOf(venue?) -> (reader, stop)
--       reader() is the venue's zone AudioPlayer now, nil while it isn't there, with no yield or allocation once found;
--       stop() ends its watch, and reader gives nil from then on. venue nil or ECLIPSE: ClubRig's Music value; any other
--       Kit.ShowVenues id: the zone's placed player (placedMusic). An unknown id is an error
--   DancePlay.placedMusic(tagged, added, removed, zoneAttribute, zone) -> (reader, stop)
--       the AudioPlayer whose zoneAttribute is zone among tagged (a tag's instances now) and as they come and go (added
--       and removed, the tag's signals: CollectionService's in the place, stand-ins offline)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DancePlay. Mirror of studio/player/client/DancePlay.luau in the
-- project folder.
local PlayerNames = require("./PlayerNames")

-- the shared PlaceNames' type from its static path; musicOf waits for it by name at run time
type PlaceNamesT = typeof(require(game:GetService("ReplicatedStorage").DalbitShared.PlaceNames))

local DancePlay = {}

-- the attribute names follow() reads: a playlist player's Track and TrackStart, and ClubLife's LockTick
export type Names = { Track: string, TrackStart: string, LockTick: string }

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

-- ECLIPSE's AudioPlayer: the Music value (BuildNames.Rig.Music) of the ClubRig script
-- (BuildNames.Templates.ClubRig) in the rig's Model (BuildNames.Rig.Model) under Workspace.Dalbit.Building (it streams
-- in and out whole), found on the first call and kept; nil while it is not there, warned once when the script is there
-- without its value. The Building it watches is kept with its DescendantAdded connection, which is disconnected when
-- that Building leaves the workspace (the next call finds the Building there then)
local function rigMusic(): (() -> Instance?, () -> ())
	local SHARED = PlayerNames.Shared
	local shared = game:GetService("ReplicatedStorage"):WaitForChild(SHARED.Folder)
	local P = require(shared:WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
	local B = require("../DalbitShared/BuildNames")
	local rig: Instance? = nil
	local watched: Instance? = nil
	local added: RBXScriptConnection? = nil
	local warned = false
	local stopped = false
	local function take(d: Instance)
		local m = d.Parent
		if d.Name == B.Templates.ClubRig and m ~= nil and m:IsA("Model") and m.Name == B.Rig.Model then
			rig = d
		end
	end
	local function read(): Instance?
		if stopped then
			return nil
		end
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
	return read, function()
		stopped = true
		if added ~= nil then
			added:Disconnect()
			added = nil
		end
	end
end

local AUDIO_PLAYER = "AudioPlayer"

function DancePlay.placedMusic(
	tagged: { Instance },
	added: RBXScriptSignal,
	removed: RBXScriptSignal,
	zoneAttribute: string,
	zone: string
): (() -> Instance?, () -> ())
	local music: Instance? = nil
	local function take(inst: Instance)
		if inst:IsA(AUDIO_PLAYER) and inst:GetAttribute(zoneAttribute) == zone then
			music = inst
		end
	end
	for _, inst in tagged do
		take(inst)
	end
	local connections = {
		added:Connect(take),
		removed:Connect(function(inst: Instance)
			if inst == music then
				music = nil
			end
		end),
	}
	return function(): Instance?
		return music
	end, function()
		music = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end

function DancePlay.musicOf(venue: string?): (() -> Instance?, () -> ())
	local VenueNames = require("../DalbitClub/VenueNames")
	if venue == nil or venue == VenueNames.Default then
		return rigMusic()
	end
	local Kit = require("../DalbitShared/Kit")
	local entry = Kit.ShowVenues[venue]
	if entry == nil then
		error("DancePlay: no venue " .. venue)
	end
	local Tags = game:GetService("CollectionService")
	local tag = Kit.Sound.PlacedTag
	return DancePlay.placedMusic(
		Tags:GetTagged(tag),
		Tags:GetInstanceAddedSignal(tag),
		Tags:GetInstanceRemovedSignal(tag),
		Kit.Sound.PlacedZoneAttribute,
		entry.Zone
	)
end

export type Sync = { startedAt: number?, position: number? }
export type Handle = { stop: () -> () }
-- new()'s place (the header lists each field)
export type Env = {
	tempo: any,
	life: Instance,
	lifeHere: (() -> Instance)?,
	venue: (() -> string)?,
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

	-- the playing track's key, bpm, time and first downbeat; nil each when unknown. On the show's shared beat (the
	-- Dancers switch on and a beat for the track: tempo.grid) the time is the beats since the grid's zero as seconds at
	-- its nominal bpm (tempo.gridSeconds) from a downbeat of 0, so position and steer run on the shared beat
	local function context(): (string?, number?, number?, number?)
		local audio = env.music()
		if audio == nil then
			return nil, nil, nil, nil
		end
		local key, seconds = env.tempo.track(audio)
		if key == nil then
			return nil, nil, nil, nil
		end
		local grid = if env.tempo.grid ~= nil then env.tempo.grid(key, venue()) else nil
		if grid ~= nil then
			local beats = if seconds ~= nil then grid.at(seconds) else nil
			return key, grid.bpm, if beats ~= nil then env.tempo.gridSeconds(grid.bpm, beats) else nil, 0
		end
		local life = if env.lifeHere ~= nil then env.lifeHere() else env.life
		local bpm = life:GetAttribute(env.tempoPrefix .. key)
		local map = life:GetAttribute(env.cuePrefix .. key)
		local downbeat = if type(map) == "string" and map ~= "" then env.tempo.downbeat(map) else nil
		return key, if type(bpm) == "number" then bpm else nil, seconds, downbeat
	end

	-- the slider's value, nil while untouched and for a pair's dance (its default)
	local function slider(sync: Sync?): number?
		if sync ~= nil and sync.startedAt ~= nil then
			return nil
		end
		return env.player:GetAttribute(env.speedAttribute) :: number?
	end

	-- Sets the track's speed for the dance `name` and, with `place`, its position (the beat's, else sync's)
	local function apply(track: AnimationTrack, name: string, place: boolean, sync: Sync?)
		local key, bpm, seconds, downbeat = context()
		local inClub = env.inClub()
		local hyped = env.tempo.hyped(env.eventOn(), key, venue())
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
	local function lock(track: AnimationTrack, name: string, sync: Sync?)
		if not env.inClub() or env.tempo.base(name) == nil then
			return
		end
		local key, bpm, seconds, downbeat = context()
		if downbeat ~= nil and env.tempo.hyped(env.eventOn(), key, venue()) then
			local scale = env.tempo.scale(name, bpm, slider(sync), true)
			env.tempo.steer(track, name, bpm, seconds, downbeat, true, scale)
		end
	end

	-- Applies the plan to a track that has just been played, and keeps it: placed again once its animation has loaded
	-- when it hadn't yet (DancePlay.loaded, within loadWait), the slider re-sets its speed (and, in a venue, re-lands it
	-- on the beat at its new step), leaving or entering the club too, a new track or the event's start or end in the
	-- club re-lands it on the beat, and the lock holds it there. A new venue moves the music's watch and, in a venue,
	-- re-lands it; so does music arriving after the start (the lock's tick). stop() lets go.
	local function follow(track: AnimationTrack, name: string, sync: Sync?): Handle
		apply(track, name, true, sync)
		local held = true
		if track.Length <= 0 then
			local spawn: (() -> ()) -> any = if env.spawn ~= nil then env.spawn else task.spawn
			spawn(function()
				local isLoaded = DancePlay.loaded(track, env.loadWait, env.wait)
				if not held then
					return
				elseif isLoaded then
					apply(track, name, true, sync)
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
							apply(track, name, true, sync)
						end)
					)
				end
			end
		end
		local boundVenue = venue()
		table.insert(
			connections,
			env.player:GetAttributeChangedSignal(env.speedAttribute):Connect(function()
				apply(track, name, env.inClub(), sync)
			end)
		)
		table.insert(
			connections,
			env.clubChanged:Connect(function()
				local here = venue()
				if here == boundVenue then
					apply(track, name, false, sync)
					return
				end
				boundVenue = here
				bindMusic()
				apply(track, name, env.inClub(), sync)
			end)
		)
		table.insert(
			connections,
			env.eventChanged:Connect(function()
				apply(track, name, true, sync)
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
						apply(track, name, true, sync)
					end
				end
				lock(track, name, sync)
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
		local key, bpm = context()
		if name ~= nil and env.inClub() and env.tempo.base(name) ~= nil then
			local hyped = env.tempo.hyped(env.eventOn(), key, venue())
			return env.tempo.scale(name, bpm, value, hyped), env.tempo.scales(name, bpm)
		end
		return if value ~= nil then value else env.speedDefault, nil
	end

	return { follow = follow, reading = reading }
end

return DancePlay
