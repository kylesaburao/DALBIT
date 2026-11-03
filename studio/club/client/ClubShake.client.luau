--!strict
-- ECLIPSE's camera shake (phase 6e), on each client, from the club signal ClubRig sets on its Rig model (Swell,
-- Beat, Drop). While the local character's root is in the club (the box ClubMin..ClubMax, not the vestibule
-- VestibuleMin..VestibuleMax) the camera takes a small turn and shift each frame: ShakeAngle degrees and ShakeMove
-- studs at full, along a wandering direction (noise at ShakeFreq per second), scaled by the strength and the pulse.
-- The strength is ShakeClub across the club, rising to ShakePit inside the dance pit's oval (PitCenter, semi-axes
-- PitRadii) and easing back over ShakeRim of the radii outside it; seated, it is ShakeClub. The pulse is the Beat
-- envelope, scaled from ShakeSwellMin at no swell to 1 at full swell, plus a jolt of ShakeDrop on each Drop that
-- falls over ShakeDropDecay seconds. The whole shake, beat pulse and drop jolt, is multiplied by the player's own
-- scale: the local player's ClubShakeScale attribute (a number the HUD's shake slider sets; unset, it is
-- ShakeSliderDefault), and 0 while the player's reduce motion setting is on (the player attribute ClubLife's
-- ReduceMotion names). The offset is taken back off before the camera's own update and laid on after it, so it
-- never accumulates; outside the club, at a scale of 0, or with no signal (below) it is zero.
-- The signal: with ReplicatedStorage.ClubLife's ShowBeatShake attribute true (Kit.ClubLife.ShowBeat.Shake), the
-- show's shared beat (ClubBeat over Show/TrackData, Kit.ClubLife's Tempo, BarBeats and ShowBeat, and ClubLife's
-- published CueMap_<key>; the song seconds DanceTempo.track's on the ECLIPSE AudioPlayer, DancePlay.musicOf's, on the
-- server clock): the Beat envelope is ShakeMath.gridBeat over the seconds since the last grid beat, with
-- Kit.ClubLife.Client.BeatDecay, the decay ClubRig's own Beat uses (published to it as ClubLife's BeatDecay); the
-- swell is the semantic stream's energy (ClubBeat.state); the jolt and the hands-up come on each peak event (a drop
-- cue, ClubBeat.isPeak) a ClubBeat follower crosses, so a join or seek replays none. That signal needs a playing
-- track, not the Rig. With the switch false, or no song position or ClubBeat Track for the key (each warned once),
-- or no AudioPlayer streamed in, the signal is the Rig's: ClubRig's Beat, Swell and Drop on its Rig model, and no
-- Rig, no shake.
-- The primary DJ's drop hands-up: on each Drop (or peak event), Anim_DjgHandsUp (authored for the deck spot; while
-- its id is 0, Anim_DjHandsUp; skipped while that is 0 too) plays once, locally, on the DJ in
-- Workspace.DalbitCrowd whose DjRole attribute (ClubLife's) is DjPrimary: Hina outside the club event, whoever holds
-- the deck in its B2B; when DjGear plays that DJ's drop action, the hands-up waits for the action's end (the
-- DjGearUntil attribute DjGear sets on the model, a server time), so the contact shows first. The hype DJs' drop move
-- is the server's (ClubLife, on the club's drop signal).
-- Values are ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client and the club geometry), read each frame
-- so they can be tuned live; the strength and pulse are ShakeMath's, the club test ClubZone's, every name
-- ClubClientNames'. Until ClubLife has published the values there is no shake, and a hands-up with no uploaded id or
-- no Animator is skipped; each warns once.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubShake. Mirror of
-- studio/club/client/ClubShake.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local ClubNames = require("./ClubNames")
local ClubZone = require("./ClubZone")
local ShakeMath = require("./ShakeMath")
local ClubWarn = require("./ClubWarn")
local ClubBeat = require("./ClubBeat")
local DanceTempo = require("./DanceTempo")
local RoomTypes = require("./Show/RoomTypes")
local TrackData = require("./Show/TrackData")
local Kit = require("../DalbitShared/Kit")
local C, G, RIG = N.Config, N.Geometry, N.Rig
local warnOnce = ClubWarn.new(script.Name, warn)

-- the wandering direction's noise tracks: each axis its own, off the integer lattice (where math.noise is 0); they
-- pick the noise field's samples, not a look, so they are not Kit values
local NOISE = table.freeze({ moveX = 11.5, moveY = 23.5, turnX = 37.5, turnY = 41.5, turnZ = 53.5 })
-- the two render steps round the camera's own update
local BEFORE_CAMERA, AFTER_CAMERA = Enum.RenderPriority.Camera.Value - 1, Enum.RenderPriority.Camera.Value + 1

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
local building = workspace:WaitForChild(N.Inst.Dalbit):WaitForChild(N.Inst.Building)

-- an attribute of ReplicatedStorage.ClubLife: any, as attributes are (numbers, strings, vectors by name)
local function a(name: string): any
	return life:GetAttribute(name)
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
-- lives as long as this script (the player's session); undone with the render steps when the script goes
local rigWatch = building.DescendantAdded:Connect(take)

-- the primary's hands-up, its track loaded once per Animator, over the server's loops on it; weak keys, as nothing
-- stops or restores a track through it: a dropped entry only loads the track again on the next drop
local loaded: { [Animator]: { [number]: AnimationTrack } } = {}
setmetatable(loaded, { __mode = "k" })
local function trackOf(animator: Animator, id: number): AnimationTrack
	local set = loaded[animator]
	if set == nil then
		set = {}
		loaded[animator] = set
	end
	local known: AnimationTrack? = set[id]
	if known ~= nil then
		return known
	end
	local anim = Instance.new(N.Class.Animation) :: Animation
	anim.AnimationId = N.AssetPrefix .. id
	local track = animator:LoadAnimation(anim)
	track.Looped = false
	track.Priority = Enum.AnimationPriority.Action4
	set[id] = track
	return track
end

local function playOn(model: Model, id: number)
	local animator = model:FindFirstChildWhichIsA(N.Class.Animator, true) :: Animator?
	if animator == nil then
		warnOnce("no Animator on the primary DJ: hands-up skipped", model.Name)
		return
	end
	trackOf(animator, id):Play()
end

-- the hands-up's id: DjgHandsUp's, else DjHandsUp's while that is 0; nil when neither is uploaded
local function handsUpId(): number?
	for _, name in { N.Anim.DjgHandsUp, N.Anim.DjHandsUp } do
		local id = a(N.AnimPrefix .. name)
		if type(id) == "number" and id ~= 0 then
			return id
		end
	end
	return nil
end

local function djDrop()
	local crowd = workspace:FindFirstChild(a(C.CrowdFolder))
	local roleName, primary = a(C.DjRole), a(C.DjPrimary)
	if crowd == nil or roleName == nil then
		return
	end
	for _, m in crowd:GetChildren() do
		if m:IsA(N.Class.Model) and m:GetAttribute(roleName) == primary then
			local id = handsUpId()
			if id == nil then
				warnOnce("no hands-up animation uploaded: skipped")
				return
			end
			local after = m:GetAttribute(a(C.DjGearUntil))
			local delay = if type(after) == "number" then after - workspace:GetServerTimeNow() else 0
			if delay > 0 then
				task.delay(delay, playOn, m, id)
			else
				playOn(m, id)
			end
		end
	end
end

-- the shared beat's pieces, set once DalbitPlayer and DalbitSound have arrived (gridStart); nil until then
type Grid = {
	source: ClubBeat.Source,
	follower: ClubBeat.Follower,
	music: () -> Instance?,
	state: RoomTypes.SemanticState,
	pausedAt: string,
}
local grid: Grid? = nil

local jolt, applied = 0, CFrame.identity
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
			jolt = 1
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

-- the source's deps from the place: TrackData, Kit's tempos, bar and ShowBeat params, the published cue maps
local function gridDeps(cuePrefix: string): ClubBeat.Deps
	local showBeat = Kit.ClubLife.ShowBeat
	return {
		tracks = TrackData,
		tempo = Kit.ClubLife.Tempo,
		beatsPerBar = Kit.ClubLife.BarBeats,
		params = { energyStep = showBeat.EnergyStep, maxLate = showBeat.MaxLate, accent = nil },
		cuesOf = function(key: string): { ClubBeat.Cue }?
			local map = a(cuePrefix .. key)
			return (ClubBeat.parseCues(if type(map) == "string" then map else nil))
		end,
	}
end

-- builds the grid once its folders have arrived (a string require does not wait for replication)
local function gridStart()
	local emotes = ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer):WaitForChild(N.Inst.Emotes)
	ReplicatedStorage:WaitForChild(N.Inst.DalbitSound)
	local DancePlay = require("../DalbitPlayer/DancePlay")
	local SoundNames = require("../DalbitSound/SoundNames")
	local cuePrefix = emotes:GetAttribute(N.Emotes.CueMapPrefix)
	if type(cuePrefix) ~= "string" then
		warnOnce("no CueMapPrefix published: the shake stays on the Rig")
		return
	end
	grid = {
		source = ClubBeat.new(gridDeps(cuePrefix)),
		follower = ClubBeat.follow(),
		music = DancePlay.musicOf(),
		state = ClubBeat.newState(),
		pausedAt = SoundNames.Attr.PausedAt,
	}
end
task.spawn(gridStart)

-- the grid's beat and swell this frame, and a jolt (and the DJ's hands-up) on a peak event; nil when the grid has no
-- playing track to follow (warned once, but for no AudioPlayer), so the Rig's signal stands in
local function readGrid(g: Grid, decay: number, seekJump: number): (number?, number?)
	local audio = g.music()
	-- the AudioPlayer streams in with the Rig: without it the Rig's signal is none too, so nothing the player sees
	-- changes and nothing warns
	if audio == nil then
		return nil, nil
	end
	local key, seconds = DanceTempo.track(audio)
	if key == nil or seconds == nil then
		warnOnce("no song position: the shake stays on the Rig", key)
		return nil, nil
	end
	local track, why = g.source:track(key)
	if track == nil then
		warnOnce("no ClubBeat track: the shake stays on the Rig", if why ~= nil then key .. ": " .. why else key)
		g.follower:step(nil, seconds, workspace:GetServerTimeNow(), false, seekJump)
		return nil, nil
	end
	local paused = type(audio:GetAttribute(g.pausedAt)) == "number"
	for _, e in g.follower:step(track, seconds, workspace:GetServerTimeNow(), paused, seekJump) do
		if ClubBeat.isPeak(e) then
			jolt = 1
			djDrop()
			break
		end
	end
	local beats = ClubBeat.beats(track, seconds)
	local at = if beats ~= nil then ClubBeat.timeAt(track, math.floor(beats)) else nil
	local beat = if at ~= nil then ShakeMath.gridBeat(seconds - at, decay) else 0
	local swell = if ClubBeat.state(track, seconds, g.state) then g.state.energy else 0
	return beat, swell
end

-- this frame's signal: the grid's while ShowBeatShake is on and it has a track, else the Rig's; live is false with
-- neither (no shake)
local function readSignal(r: Model?): (number, number, boolean)
	local g = grid
	if a(C.ShowBeatShake) == true and g ~= nil then
		-- SeekJump is published with the values the apply step waits for (ShakeDropDecay), so it is here
		local beat, swell = readGrid(g, Kit.ClubLife.Client.BeatDecay, a(ClubNames.Config.SeekJump))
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

-- this frame's offset for the shake at k (strength times pulse times scale)
local function offset(k: number): CFrame
	local t = (os.clock() - start) * a(C.ShakeFreq)
	local angle, move = math.rad(a(C.ShakeAngle)) * k, a(C.ShakeMove) * k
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
	jolt = ShakeMath.decay(jolt, dt, decay)
	local beat, swell, live = readSignal(r)
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(N.Character.RootPart) else nil
	local scale = playerScale()
	if camera == nil or not live or root == nil or not root:IsA(N.Class.BasePart) or scale <= 0 then
		return
	end
	local p = (root :: BasePart).Position
	if not ClubZone.inClub(p, a(G.ClubMin), a(G.ClubMax), a(G.VestibuleMin), a(G.VestibuleMax)) then
		return
	end
	local humanoid = (character :: Model):FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
	local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
	local strength =
		ShakeMath.strength(p, seated, a(G.PitCenter), a(G.PitRadii), a(C.ShakeClub), a(C.ShakePit), a(C.ShakeRim))
	local pulse = ShakeMath.pulse(beat, swell, jolt, a(C.ShakeSwellMin), a(C.ShakeDrop))
	local k = strength * pulse * scale
	if k <= 0 then
		return
	end
	applied = offset(k)
	camera.CFrame *= applied
end)

script.Destroying:Connect(function()
	rigWatch:Disconnect()
	RunService:UnbindFromRenderStep(N.Bind.Undo)
	RunService:UnbindFromRenderStep(N.Bind.Apply)
end)
