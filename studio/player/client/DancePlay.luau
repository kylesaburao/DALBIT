-- How a dance's animation runs on the local player, for the DANCE panel (Kit.Emotes), by the rule every dancer in the
-- club plays by (DanceTempo, brief 18 item 33). In ECLIPSE on a normal night's club track it plays at DanceTempo.rate,
-- the track's tempo, times the speed slider (the Player attribute Kit.Emotes.SpeedAttribute, SpeedDefault when unset),
-- from DanceTempo.position so its beat lands on the playing track's. While hyped (a hard track, or the event:
-- DanceTempo.hyped) the slider picks a beat cycle instead: DanceTempo.scale snaps it to one of DanceTempo.scales: half
-- time, the move's HardCycle (the slider's middle) and, for a double-time move only, double time, as far as they are
-- whole beats within MaxRate; the dance starts on the beat at that cycle and is phase-locked every LockTick (DanceTempo.steer). Outside ECLIPSE it plays at its base tempo
-- times the slider, from where it starts. A name DanceBeats lacks (Roblox's default dances, dance to dance3) has no
-- beat: it plays at the slider's speed everywhere, with no beat start and no lock. The bpm is the playing track's
-- Tempo attribute on ReplicatedStorage.ClubLife, the downbeat the first cue of its CueMap attribute, and its time
-- DanceTempo.track's (all read when a dance starts, again when the track or the event changes, and at each lock). A
-- track with no tempo (or no cue map) leaves the speed at the slider's and the start where it is. A pair's dance also
-- starts at the server time its pair began (sync.startedAt) when the beat gives no
-- place, and while it is a pair's it ignores the slider (the two players' sliders may differ, and the halves must stay
-- together); a dance continues from a position (sync.position) when it swaps halves.
-- reading(name?, value?) is what the speed slider reads: the beat-cycle multiple it picks for move name while hyped
-- in ECLIPSE (a move with a beat), else its own value.
-- The pure plan and position are tested offline (studio/player/tests/dance.luau); new() reads the place through env:
--   tempo           ReplicatedStorage.DalbitClub.DanceTempo
--   life            ReplicatedStorage.ClubLife (the Tempo and CueMap attributes)
--   player          the LocalPlayer (the slider's attribute)
--   music()         the ECLIPSE set's AudioPlayer, or nil
--   inClub()        whether the player is in ECLIPSE
--   clubChanged     a signal that fires when inClub() may have changed
--   eventOn()       whether the event is on (DancePlay.eventOf's)
--   eventChanged    a signal that fires when it may have changed
--   now()           the server's clock
--   every           (seconds, fn) -> stop: runs fn every `seconds` until stop() (DancePlay.every when nil)
--   speedAttribute, speedDefault, tempoPrefix, cuePrefix   Kit.Emotes'
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DancePlay. Mirror of studio/player/client/DancePlay.luau in the
-- project folder.
local DancePlay = {}

-- the speed, start position (the animation's own seconds, or nil to start where it is) and beat-cycle multiple (nil
-- unless hyped) of a dance called name, with the slider at `slider` and the club hyped or not; bpm, seconds (the
-- track's time) and downbeat are nil when unknown. Outside ECLIPSE, or for a name with no beat (tempo.base nil), the
-- slider's speed from where it is
function DancePlay.plan(
	tempo: any,
	inClub: boolean,
	name: string,
	slider: number,
	hyped: boolean,
	bpm: number?,
	seconds: number?,
	downbeat: number?
): (number, number?, number?)
	if not inClub or not tempo.base(name) then
		return slider, nil, nil
	end
	local scale = if hyped then tempo.scale(name, bpm, slider) else nil
	local speed = if hyped then tempo.rate(name, bpm, true, scale) else tempo.rate(name, bpm, false) * slider
	if not bpm or not seconds or not downbeat then
		return speed, nil, scale
	end
	return speed, tempo.position(name, bpm, seconds, downbeat, hyped, scale), scale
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

-- the event's state for DancePlay.new: eventOn() and eventChanged from ReplicatedStorage.SkySync's attribute named by
-- life's EventAttribute (Kit.ClubLife.Client)
function DancePlay.eventOf(life: Instance): (() -> boolean, RBXScriptSignal)
	local sync = game:GetService("ReplicatedStorage"):WaitForChild("SkySync")
	local attribute: string = life:GetAttribute("EventAttribute")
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

-- The ECLIPSE set's AudioPlayer: the Music value of the ClubRig script in the Model named Rig under
-- Workspace.Dalbit.Building (it streams in and out whole), found on the first call and kept; nil while it is not there
function DancePlay.musicOf(): () -> Instance?
	local rig: Instance? = nil
	local watching = false
	local function take(d: Instance)
		local m = d.Parent
		if d.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
			rig = d
		end
	end
	return function()
		if not watching then
			local dalbit = workspace:FindFirstChild("Dalbit")
			local building = dalbit and dalbit:FindFirstChild("Building")
			if not building then
				return nil
			end
			watching = true
			for _, d in building:GetDescendants() do
				take(d)
			end
			building.DescendantAdded:Connect(take)
		end
		if rig and not rig:IsDescendantOf(workspace) then
			rig = nil
		end
		local value = rig and rig:FindFirstChild("Music")
		return value and (value :: ObjectValue).Value
	end
end

export type Sync = { startedAt: number?, position: number? }
export type Handle = { stop: () -> () }

function DancePlay.new(env: any)
	-- the playing track's key, bpm, time and first downbeat; nil each when unknown
	local function context(): (string?, number?, number?, number?)
		local audio = env.music()
		if not audio then
			return nil, nil, nil, nil
		end
		local key, seconds = env.tempo.track(audio)
		if not key then
			return nil, nil, nil, nil
		end
		local bpm = env.life:GetAttribute(env.tempoPrefix .. key)
		local map = env.life:GetAttribute(env.cuePrefix .. key)
		local downbeat = if type(map) == "string" and map ~= "" then env.tempo.downbeat(map) else nil
		return key, if type(bpm) == "number" then bpm else nil, seconds, downbeat
	end

	local function slider(sync: Sync?): number
		return if sync and sync.startedAt then 1 else env.player:GetAttribute(env.speedAttribute) or env.speedDefault
	end

	-- Sets the track's speed for the dance `name` and, with `place`, its position (the beat's, else sync's)
	local function apply(track: AnimationTrack, name: string, place: boolean, sync: Sync?)
		local key, bpm, seconds, downbeat = context()
		local inClub = env.inClub()
		local hyped = env.tempo.hyped(env.eventOn(), key)
		local speed, offset = DancePlay.plan(env.tempo, inClub, name, slider(sync), hyped, bpm, seconds, downbeat)
		track:AdjustSpeed(speed)
		if not place then
			return
		end
		if offset == nil and sync then
			if sync.position then
				offset = sync.position
			elseif sync.startedAt then
				offset = DancePlay.position(sync.startedAt, env.now(), speed, track.Length)
			end
		end
		if offset then
			track.TimePosition = offset
		end
	end

	-- the phase lock: in the club while hyped, a dance with a beat has its speed nudged back onto the beat at its cycle
	local function lock(track: AnimationTrack, name: string, sync: Sync?)
		if not env.inClub() or not env.tempo.base(name) then
			return
		end
		local key, bpm, seconds, downbeat = context()
		if downbeat and env.tempo.hyped(env.eventOn(), key) then
			local scale = env.tempo.scale(name, bpm, slider(sync))
			env.tempo.steer(track, name, bpm, seconds, downbeat, true, scale)
		end
	end

	-- Applies the plan to a track that has just been played, and keeps it: the slider re-sets its speed (and, while
	-- hyped, re-lands it on the beat at its new cycle), leaving or entering the club too, a new track or the event's
	-- start or end in the club re-lands it on the beat, and the lock holds it there. stop() lets go.
	local function follow(track: AnimationTrack, name: string, sync: Sync?): Handle
		apply(track, name, true, sync)
		local connections = {}
		table.insert(connections, env.player:GetAttributeChangedSignal(env.speedAttribute):Connect(function()
			local key = context()
			apply(track, name, env.tempo.hyped(env.eventOn(), key), sync)
		end))
		table.insert(connections, env.clubChanged:Connect(function()
			apply(track, name, false, sync)
		end))
		table.insert(connections, env.eventChanged:Connect(function()
			apply(track, name, true, sync)
		end))
		local audio = env.music()
		if audio then
			for _, attribute in { "Track", "TrackStart" } do
				table.insert(connections, audio:GetAttributeChangedSignal(attribute):Connect(function()
					apply(track, name, true, sync)
				end))
			end
		end
		local stopLock = (env.every or DancePlay.every)(env.life:GetAttribute("LockTick"), function()
			lock(track, name, sync)
		end)
		return {
			stop = function()
				stopLock()
				for _, c in connections do
					c:Disconnect()
				end
				table.clear(connections)
			end,
		}
	end

	-- what the speed slider reads at `value` (the slider's attribute when nil) for move name (none, or one with no beat:
	-- its own value)
	local function reading(name: string?, value: number?): number
		value = value or slider(nil)
		local key, bpm = context()
		if name and env.inClub() and env.tempo.base(name) and env.tempo.hyped(env.eventOn(), key) then
			return env.tempo.scale(name, bpm, value)
		end
		return value
	end

	return { follow = follow, reading = reading }
end

return DancePlay
