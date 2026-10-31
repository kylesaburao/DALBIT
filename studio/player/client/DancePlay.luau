-- How a dance's animation runs on the local player, for the DANCE panel (Kit.Emotes): in
-- ECLIPSE it plays at DanceTempo.lock(name, bpm, DanceTempo.hype(event, track)), the speed every dancer in the club
-- plays at (faster in the event or on a hard track), times the speed slider (the Player attribute
-- Kit.Emotes.SpeedAttribute, SpeedDefault when unset), and starts at DanceTempo.offset at the lock's speed so its beat
-- lands on the playing track's; outside ECLIPSE it plays at its base tempo times the slider, from where it starts. The bpm is the playing track's Tempo attribute on ReplicatedStorage.ClubLife,
-- the downbeat the first cue of its CueMap attribute, and its time DanceTempo.track's (all read when a dance starts, and
-- again when the track or the event changes). A track with no tempo (or no cue map) leaves the speed at the slider's and the start
-- where it is. A pair's dance also starts at the server time its pair began (sync.startedAt) when the beat gives no
-- place, and while it is a pair's it ignores the slider (the two players' sliders may differ, and the halves must stay
-- together); a dance continues from a position (sync.position) when it swaps halves.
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
--   speedAttribute, speedDefault, tempoPrefix, cuePrefix   Kit.Emotes'
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DancePlay. Mirror of studio/player/client/DancePlay.luau in the
-- project folder.
local DancePlay = {}

-- the speed and start position (the animation's own seconds, or nil to start where it is) of a dance called name, with
-- the slider at `slider` and DanceTempo.hype's target `hype`; bpm, seconds (the track's time) and downbeat are nil when
-- unknown
function DancePlay.plan(
	tempo: any,
	inClub: boolean,
	name: string,
	slider: number,
	hype: number,
	bpm: number?,
	seconds: number?,
	downbeat: number?
): (number, number?)
	if not inClub then
		return slider, nil
	end
	local locked = tempo.lock(name, bpm, hype)
	if not bpm or not seconds or not downbeat then
		return locked * slider, nil
	end
	return locked * slider, tempo.offset(name, bpm, seconds, downbeat, locked)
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

	-- Sets the track's speed for the dance `name` and, with `place`, its position (the beat's, else sync's)
	local function apply(track: AnimationTrack, name: string, place: boolean, sync: Sync?)
		local slider = env.player:GetAttribute(env.speedAttribute) or env.speedDefault
		if sync and sync.startedAt then
			slider = 1
		end
		local key, bpm, seconds, downbeat = context()
		local inClub = env.inClub()
		local hype = env.tempo.hype(env.eventOn(), key)
		local speed, offset = DancePlay.plan(env.tempo, inClub, name, slider, hype, bpm, seconds, downbeat)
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

	-- Applies the plan to a track that has just been played, and keeps it: the slider re-sets its speed, leaving or
	-- entering the club too, a new track or the event's start or end in the club re-lands it on the beat. stop() lets
	-- go.
	local function follow(track: AnimationTrack, name: string, sync: Sync?): Handle
		apply(track, name, true, sync)
		local connections = {}
		table.insert(connections, env.player:GetAttributeChangedSignal(env.speedAttribute):Connect(function()
			apply(track, name, false, sync)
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
		return {
			stop = function()
				for _, c in connections do
					c:Disconnect()
				end
				table.clear(connections)
			end,
		}
	end

	return { follow = follow }
end

return DancePlay
