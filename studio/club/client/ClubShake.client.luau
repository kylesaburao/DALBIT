--!strict
-- The camera shake in each show venue (phase 6e, brief 46 item 42), on each client. Each frame the venue the local
-- character's root is in is VenueHere.at's (inside the venue's box ClubMin..ClubMax, not its vestibule
-- VestibuleMin..VestibuleMax); outside them all there is no shake. In one, the camera takes a small turn and shift each
-- frame: ShakeAngle degrees and ShakeMove studs at full, along a wandering direction (noise at ShakeFreq per second),
-- scaled by the strength and the pulse.
-- The strength is ShakeClub across the venue, rising to ShakePit inside the dance pit's oval (PitCenter, semi-axes
-- PitRadii) and easing back over ShakeRim of the radii outside it; seated, it is ShakeClub. The pulse is the Beat
-- envelope, scaled from ShakeSwellMin at no swell to 1 at full swell, plus a jolt of ShakeDrop on each Drop that
-- falls over ShakeDropDecay seconds. The whole shake, beat pulse and drop jolt, is multiplied by the player's own
-- scale: the local player's ClubShakeScale attribute (a number the HUD's shake slider sets; unset, it is
-- ShakeSliderDefault), and 0 while the player's reduce motion setting is on (the player attribute ClubLife's
-- ReduceMotion names). The offset is taken back off before the camera's own update and laid on after it, so it
-- never accumulates; outside the venues, at a scale of 0, or with no signal (below) it is zero.
-- A venue's values (the Shake* values, BeatDecay, SeekJump, ShowBeatShake and the geometry) are its Configuration's
-- attributes (VenueHere.config: ReplicatedStorage.ClubLife for ECLIPSE, VenueConfig's for any other), read each frame
-- so they can be tuned live; the player's own (ReduceMotion, ShakeSliderDefault) are ClubLife's.
-- The signal, a venue's beat: with its ShowBeatShake attribute true (Kit.ClubLife.ShowBeat.Shake), the show's shared
-- beat over that venue's own set, built on first use in a spawned setup (VenueSets): its source
-- (ClubBeatPlace.source(id)), its ClubBeat follower and state, and its AudioPlayer (VenueMusic.of), the song seconds
-- DanceTempo.track's on it on the server clock. The Beat envelope is ShakeMath.gridBeat over the seconds since the last
-- grid beat, with the venue's BeatDecay (the decay ClubRig's own Beat uses); the swell is the semantic stream's energy
-- (ClubBeat.state); the jolt comes on each peak event (a drop cue, ClubBeat.isPeak) the follower crosses, so a join or
-- seek replays none. That signal needs a playing track, not a Rig. A setup that fails, no song position or no ClubBeat
-- Track for the key warns once each, by venue where it can repeat.
-- ECLIPSE (VenueNames.Default): its set is built at the start and runs wherever the player is, so its jolt and hands-up
-- do too. With its switch false, or no set, no song position, no Track or no AudioPlayer streamed in, the signal is
-- the Rig's: ClubRig's Beat, Swell and Drop on its Rig model, and no Rig, no shake.
-- A player DJ's HYPE (ClubDeckNames.Attr.HypeAt on ReplicatedStorage.ClubLife, ClubDeck) gives ECLIPSE the same jolt.
-- Each peak (and each Rig jolt) plays the venue's primary DJ's hands-up (DjHandsUp over its Configuration).
-- Any other venue: its set runs only while the player is in it, and each entry starts it with a new follower and no
-- jolt, so nothing crossed while away replays (a follower that sees the track run on would fire all of it). It has no
-- Rig: with its switch false or no grid, no shake, warned once.
-- The strength and pulse are ShakeMath's, every name ClubClientNames'. Until ClubLife has published the values there
-- is no shake, warned once.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubShake. Mirror of
-- studio/club/client/ClubShake.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local ClubNames = require("./ClubNames")
local ShakeMath = require("./ShakeMath")
local ClubWarn = require("./ClubWarn")
local ClubDeckNames = require("./ClubDeckNames")
local ClubBeat = require("./ClubBeat")
local ClubBeatPlace = require("./ClubBeatPlace")
local DanceTempo = require("./DanceTempo")
local DjHandsUp = require("./DjHandsUp")
local VenueHere = require("./VenueHere")
local VenueMusic = require("./VenueMusic")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local RoomTypes = require("./Show/RoomTypes")
local Scope = require("../DalbitShared/Scope")
local C, G, RIG = N.Config, N.Geometry, N.Rig
local DEFAULT = VenueNames.Default
local warnOnce = ClubWarn.new(script.Name, warn)

-- the wandering direction's noise tracks: each axis its own, off the integer lattice (where math.noise is 0); they
-- pick the noise field's samples, not a look, so they are not Kit values
local NOISE = table.freeze({ moveX = 11.5, moveY = 23.5, turnX = 37.5, turnY = 41.5, turnZ = 53.5 })
-- the two render steps round the camera's own update
local BEFORE_CAMERA, AFTER_CAMERA = Enum.RenderPriority.Camera.Value - 1, Enum.RenderPriority.Camera.Value + 1

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
local building = workspace:WaitForChild(N.Inst.Dalbit):WaitForChild(N.Inst.Building)

-- everything this script connects, cleaned when it goes
local scope = Scope.new()
local djDrop = DjHandsUp.new(life, warnOnce)

-- an attribute of a venue's Configuration: any, as attributes are (numbers, strings, vectors by name)
local function attr(config: Instance, name: string): any
	return config:GetAttribute(name)
end

-- an attribute of ReplicatedStorage.ClubLife
local function a(name: string): any
	return attr(life, name)
end

-- the Rig: the Model named Rig holding the ClubRig script; it streams in and out whole
local rig: Model? = nil
local lastDrop = 0
local function take(inst: Instance)
	local m = inst.Parent
	if inst.Name == N.Inst.ClubRig and m ~= nil and m:IsA(N.Class.Model) and m.Name == N.Inst.Rig then
		rig = m :: Model
		-- a new Rig's drop count starts afresh: no jolt on first sight
		local drop = m:GetAttribute(RIG.Drop)
		lastDrop = if type(drop) == "number" then drop else 0
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
scope:add(building.DescendantAdded:Connect(take))

-- what a venue says when its grid can't give a signal: ECLIPSE falls back on its Rig, any other has no shake
type Words = { noSong: string, noTrack: string }
local WORDS: { [boolean]: Words } = {
	[true] = table.freeze({
		noSong = "no song position: the shake stays on the Rig",
		noTrack = "no ClubBeat track: the shake stays on the Rig",
	}),
	[false] = table.freeze({
		noSong = "no song position: no shake",
		noTrack = "no ClubBeat track: no shake",
	}),
}

-- one venue's shared beat pieces (the header's set)
type Grid = {
	id: string,
	source: ClubBeat.Source,
	follower: ClubBeat.Follower,
	music: () -> Instance?,
	state: RoomTypes.SemanticState,
	pausedAt: string,
	words: Words,
	handsUp: () -> (),
}

-- builds a venue's set once its folders have arrived (a string require does not wait for replication)
local function buildGrid(id: string): Grid
	ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer)
	ReplicatedStorage:WaitForChild(N.Inst.DalbitSound)
	local SoundNames = require("../DalbitSound/SoundNames")
	local source = ClubBeatPlace.source(id)
	local config = VenueHere.config(id)
	if config == nil then
		error("its Configuration has not arrived")
	end
	return {
		id = id,
		source = source,
		follower = ClubBeat.follow(),
		music = VenueMusic.of(id, scope),
		state = ClubBeat.newState(),
		pausedAt = SoundNames.Attr.PausedAt,
		words = WORDS[id == DEFAULT],
		handsUp = if id == DEFAULT then djDrop else DjHandsUp.new(config, warnOnce),
	}
end
local grids = VenueSets.new(buildGrid, function(fn: () -> ())
	task.spawn(fn)
end, warnOnce, "no shared beat source: ECLIPSE's shake stays on the Rig, any other venue's is off")
grids.get(DEFAULT)

-- each venue's drop jolt
local jolts: { [string]: number } = { [DEFAULT] = 0 }
-- a player DJ's HYPE on ECLIPSE's deck (ClubDeck: the shift server sets Attr.HypeAt on the club's Configuration): the jolt a
-- drop gives, so the strength, the player's own scale and reduce motion apply as they do to any jolt
scope:add(life:GetAttributeChangedSignal(ClubDeckNames.Attr.HypeAt):Connect(function()
	if type(life:GetAttribute(ClubDeckNames.Attr.HypeAt)) == "number" then
		jolts[DEFAULT] = 1
	end
end))
local applied = CFrame.identity
local lastHere: string? = nil
local start = os.clock()

-- the player's own scale: the HUD's shake slider, 0 with reduce motion on (the player attribute ReduceMotion names)
local function playerScale(): number
	local calm = a(C.ReduceMotion)
	if calm ~= nil and player:GetAttribute(calm) == true then
		return 0
	end
	local scale = player:GetAttribute(N.Player.ClubShakeScale)
	return if type(scale) == "number" then scale else a(C.ShakeSliderDefault)
end

-- the Rig's beat and swell this frame, and a jolt (and the DJ's hands-up) on a new drop
local function readRig(r: Model): (number, number)
	local drop = r:GetAttribute(RIG.Drop)
	if type(drop) == "number" then
		if drop > lastDrop then
			jolts[DEFAULT] = 1
			djDrop()
		end
		lastDrop = drop
	end
	local beat, swell = r:GetAttribute(RIG.Beat), r:GetAttribute(RIG.Swell)
	return if type(beat) == "number" then beat else 0, if type(swell) == "number" then swell else 0
end

-- keeps the Rig's drop count current while the beat runs off the grid, so a switch back jolts on no old drop
local function syncDrop(r: Model)
	local drop = r:GetAttribute(RIG.Drop)
	if type(drop) == "number" then
		lastDrop = drop
	end
end

-- the grid's beat and swell this frame, and a jolt and the venue's hands-up on a peak event; nil when the grid has no
-- playing track to follow (warned once; for ECLIPSE, not for no AudioPlayer)
local function readGrid(g: Grid, decay: number, seekJump: number): (number?, number?)
	local audio = g.music()
	if audio == nil then
		-- ECLIPSE's AudioPlayer streams in with the Rig: without it the Rig's signal is none too, so nothing the player
		-- sees changes and nothing warns
		if g.id ~= DEFAULT then
			warnOnce("no AudioPlayer streamed in: no shake", g.id)
		end
		return nil, nil
	end
	local key, seconds = DanceTempo.track(audio)
	if key == nil or seconds == nil then
		warnOnce(g.words.noSong, key)
		return nil, nil
	end
	local track, why = g.source:track(key)
	if track == nil then
		warnOnce(g.words.noTrack, if why ~= nil then key .. ": " .. why else key)
		g.follower:step(nil, seconds, workspace:GetServerTimeNow(), false, seekJump)
		return nil, nil
	end
	local paused = type(audio:GetAttribute(g.pausedAt)) == "number"
	for _, e in g.follower:step(track, seconds, workspace:GetServerTimeNow(), paused, seekJump) do
		if ClubBeat.isPeak(e) then
			jolts[g.id] = 1
			g.handsUp()
			break
		end
	end
	local beats = ClubBeat.beats(track, seconds)
	local at = if beats ~= nil then ClubBeat.timeAt(track, math.floor(beats)) else nil
	local beat = if at ~= nil then ShakeMath.gridBeat(seconds - at, decay) else 0
	local swell = if ClubBeat.state(track, seconds, g.state) then g.state.energy else 0
	return beat, swell
end

-- ECLIPSE's signal this frame: the grid's while ShowBeatShake is on and it has a track, else the Rig's; live is false
-- with neither (no shake)
local function readSignal(r: Model?): (number, number, boolean)
	local g = grids.get(DEFAULT)
	if a(C.ShowBeatShake) == true and g ~= nil then
		-- SeekJump is published with the values the apply step waits for (ShakeDropDecay), so it is here
		local beat, swell = readGrid(g, a(C.BeatDecay), a(ClubNames.Config.SeekJump))
		if beat ~= nil and swell ~= nil then
			if r ~= nil then
				syncDrop(r)
			end
			return beat, swell, true
		end
	end
	if r == nil then
		return 0, 0, false
	end
	local beat, swell = readRig(r)
	return beat, swell, true
end

-- the signal of a venue other than ECLIPSE this frame, only while the player is in it: its jolt falling, and on entry a
-- new follower and no jolt; live is false without a grid (no shake)
local function readVenue(id: string, config: Instance, dt: number, entered: boolean): (number, number, boolean)
	local g = grids.get(id)
	if entered and g ~= nil then
		g.follower = ClubBeat.follow()
	end
	jolts[id] = ShakeMath.decay(if entered then 0 else jolts[id], dt, attr(config, C.ShakeDropDecay))
	if attr(config, C.ShowBeatShake) ~= true then
		warnOnce("the venue's ShowBeatShake is off and it has no Rig: no shake", id)
		return 0, 0, false
	end
	if g == nil then
		return 0, 0, false
	end
	local beat, swell = readGrid(g, attr(config, C.BeatDecay), attr(config, ClubNames.Config.SeekJump))
	if beat == nil or swell == nil then
		return 0, 0, false
	end
	return beat, swell, true
end

-- this frame's offset for the shake at k (strength times pulse times scale), on the venue's values
local function offset(config: Instance, k: number): CFrame
	local t = (os.clock() - start) * attr(config, C.ShakeFreq)
	local angle, move = math.rad(attr(config, C.ShakeAngle)) * k, attr(config, C.ShakeMove) * k
	return CFrame.new(math.noise(t, NOISE.moveX) * move, math.noise(t, NOISE.moveY) * move, 0)
		* CFrame.Angles(
			math.noise(t, NOISE.turnX) * angle,
			math.noise(t, NOISE.turnY) * angle,
			math.noise(t, NOISE.turnZ) * angle
		)
end

-- before the camera's update: take last frame's offset back off
RunService:BindToRenderStep(N.Bind.Undo, BEFORE_CAMERA, function()
	local camera = workspace.CurrentCamera
	if camera ~= nil and applied ~= CFrame.identity then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
end)

-- after the camera's update: lay this frame's offset on
RunService:BindToRenderStep(N.Bind.Apply, AFTER_CAMERA, function(dt: number)
	local camera = workspace.CurrentCamera
	-- the values come with the Configuration's attributes: none yet, no shake
	local decay = a(C.ShakeDropDecay)
	if decay == nil then
		warnOnce("ClubLife's values not published yet: no shake")
		return
	end
	local r = rig
	if r ~= nil and not r:IsDescendantOf(workspace) then
		r = nil
		rig = nil
	end
	jolts[DEFAULT] = ShakeMath.decay(jolts[DEFAULT], dt, decay)
	local beat, swell, live = readSignal(r)
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(N.Character.RootPart) else nil
	local p = if root ~= nil and root:IsA(N.Class.BasePart) then (root :: BasePart).Position else nil
	local here = if p ~= nil then VenueHere.at(p) else nil
	local entered = VenueSets.entered(lastHere, here, DEFAULT)
	lastHere = here
	local config = if here ~= nil then VenueHere.config(here) else nil
	if p == nil or here == nil or config == nil then
		return
	end
	if here ~= DEFAULT then
		beat, swell, live = readVenue(here, config, dt, entered)
	end
	local scale = playerScale()
	if camera == nil or not live or scale <= 0 then
		return
	end
	local humanoid = (character :: Model):FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
	local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
	local strength = ShakeMath.strength(
		p,
		seated,
		attr(config, G.PitCenter),
		attr(config, G.PitRadii),
		attr(config, C.ShakeClub),
		attr(config, C.ShakePit),
		attr(config, C.ShakeRim)
	)
	local pulse = ShakeMath.pulse(beat, swell, jolts[here], attr(config, C.ShakeSwellMin), attr(config, C.ShakeDrop))
	local k = strength * pulse * scale
	if k <= 0 then
		return
	end
	applied = offset(config, k)
	camera.CFrame *= applied
end)

script.Destroying:Connect(function()
	scope:clean()
	RunService:UnbindFromRenderStep(N.Bind.Undo)
	RunService:UnbindFromRenderStep(N.Bind.Apply)
end)
