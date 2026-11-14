--!strict
-- ECLIPSE's LIGHTS cues (README "ECLIPSE LIGHTS", b4 features design item 1), on each client: shows the cue the server's
-- ClubLights publishes on ReplicatedStorage.ClubLife (ClubLightsNames.Attr: Kind, At, Until, and the own channels of
-- CONFETTI, ConfettiAt, and FOG BLAST, FogAt). It is the only runtime
-- writer of the rig's Cue attribute on the client (Build sets Music; ClubRig reads it each frame), and it writes it only
-- while a LIGHTS cue runs, handing the rig back to Music when the cue ends. What each kind shows (ClubLightsRules
-- decides when, on server time and the set's track time):
--   BLACKOUT DROP  Off until the next mapped drop's lead (CueLead and ClubLightsConfig.DropMargin before it), then Music,
--                  so ClubRig's drop fires everything at once; Music at its Until with no drop (the give-up);
--   STROBE BURST   Strobe for its span (ClubRig keeps the flash cap and reduce motion's steady glow);
--   LASER SWEEP    the local player's ClubLightsNames.Player.Sweep true for 8 bars at the track's tempo: RaveRig then
--                  runs at Rave at least with every laser group in unison (reduce motion keeps RaveRig's Normal);
--   FOG BLAST      its own channel, beside the running cue: each haze machine's nozzle emitter
--                  (ClubFixtures.machineOf) blows ClubLightsConfig.FogRate at FogSpeed for FogSeconds from the FogAt
--                  (ClubLightsRules.fog; a client arriving mid-puff blows for what is left, a new FogAt starts it
--                  again), then its own rate and speed again; a machine streaming in meanwhile joins; the cue goes on;
--   CONFETTI       the confetti burst, once per new ConfettiAt within ClubLightsConfig.ConfettiWindow
--                  (ClubLightsRules.confetti), through the hook below; the running cue goes on;
--   AUTO           nothing: the cue is cleared and the show is the music's.
-- It sets the local player's ClubLightsNames.Player.Running to the kind it shows while a cue runs (unset when it ends:
-- BLACKOUT DROP at its drop, LASER SWEEP after its bars), so the STAFF panel lights what the rig shows. A stadium's cues are
-- StadiumLightsCues', which writes Running too.
-- While a cue runs it steps each Heartbeat and writes only what changed, so a rig streaming back in (with Build's
-- Music) takes the cue again on the next frame; with no cue it is idle. The set's track (its key, TimePosition, cue
-- map, tempo) is the music source's (ClubMusic): ClubRig's ObjectValue Music's player and its Track, or while a player DJ
-- holds ECLIPSE's music (Kit.ClubLife.SoundZone) the deck on air and its key (PlayerOnAir.follow, made as the first rig
-- streams in, its watches in the script's own scope; a place without DalbitPlayer's MixOnAir warns once and follows the
-- house); its cue map and tempo ClubLife's CueMap_ and Tempo_ attributes.
-- Destroyed (a script sync), it hands everything back. Nothing it sets replicates.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubLightsRig. Mirror of
-- studio/club/client/ClubLightsRig.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubCues = require("./ClubCues")
local ClubMusic = require("./ClubMusic")
local ListenerClock = require("../DalbitMix/ListenerClock")
local PlayerOnAir = require("./PlayerOnAir")
local ClubFixtures = require("./ClubFixtures")
local ClubClientNames = require("./ClubClientNames")
local Names = require("./ClubLightsNames")
local Config = require("./ClubLightsConfig")
local Rules = require("./ClubLightsRules")
local RN = require("./RaveRigNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
-- the sound system's names, once its folder has replicated
ReplicatedStorage:WaitForChild(RN.Module.SoundFolder):WaitForChild(RN.Module.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")

local K, A, CUE = Names.Kind, Names.Attr, Names.RigCue
local WARN_PREFIX = "ClubLightsRig: "

-- CONFETTI's burst: ClubBlasts.confetti() (ReplicatedStorage.DalbitClub, ClubLightsNames.Module.ClubBlasts; no
-- arguments, it handles reduce motion and the wash colour itself); a nil hook warns once per CONFETTI
type Burst = () -> ()
local confettiBurst: Burst? = require("./ClubBlasts").confetti

local player = Players.LocalPlayer
local building = workspace:WaitForChild(RN.Place.Root):WaitForChild(RN.Place.Building)
local connections: { RBXScriptConnection } = {} -- the script's own, disconnected as it is destroyed

-- one warning per reason
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn(WARN_PREFIX .. message)
	end
end

-- what this client shows: the published cue as read, the rules' latch, the track record (filled each frame), the rig,
-- the haze machines and those a FOG BLAST holds (with their own rate and speed), the sweep flag
type Held = { rate: number, speed: NumberRange }
local published: Rules.Published = { kind = nil, at = nil, untilAt = nil }
local latch = Rules.newLatch()
local track: Rules.Track = { key = nil, pos = 0, cues = {}, lead = 0, bpm = nil, barBeats = 0 }
local names = { key = nil :: string?, map = "", tempo = "" } -- the track key's CueMap_ and Tempo_ attribute names
local mapText: string? = nil -- the cue map track.cues was parsed from
local rig: Model? = nil
local machines: { [ParticleEmitter]: true } = {}
local fogged: { [ParticleEmitter]: Held } = {}
-- cue: whether this script has set the rig's Cue; confetti: the last ConfettiAt this client took; running: the kind
-- published on the local player (Player.Running)
local show = { fog = false, sweep = false, cue = false, confetti = nil :: number?, running = nil :: string? }
local life: Instance? = nil
local lifeConn: RBXScriptConnection? = nil
local stepping: RBXScriptConnection? = nil
local fogEnd: thread? = nil -- the puff's end, while FOG BLAST blows
local air = Scope.new() -- the on-air source's watches, cleaned as the script is destroyed

-- a haze machine's emitter blowing hard, its own rate and speed kept
local function blow(e: ParticleEmitter)
	if fogged[e] == nil then
		fogged[e] = { rate = e.Rate, speed = e.Speed }
		e.Rate, e.Speed = Config.FogRate, NumberRange.new(Config.FogSpeed)
	end
end

-- FOG BLAST on or off: every machine streamed in blows hard, or takes its own rate and speed again
local function fog(on: boolean)
	if on == show.fog then
		return
	end
	show.fog = on
	if on then
		for e in machines do
			blow(e)
		end
		return
	end
	for e, held in fogged do
		e.Rate, e.Speed = held.rate, held.speed
	end
	table.clear(fogged)
end

-- LASER SWEEP on or off, for RaveRig
local function sweep(on: boolean)
	if on ~= show.sweep then
		show.sweep = on
		player:SetAttribute(Names.Player.Sweep, if on then true else nil)
	end
end

-- the kind running, published on the local player when it changes
local function running(kind: string?)
	if kind ~= show.running then
		show.running = kind
		player:SetAttribute(Names.Player.Running, kind)
	end
end

-- the rig's Cue, written when it differs (a rig streamed back in carries Build's Music)
local function cue(value: string)
	local r = rig
	if r ~= nil and r.Parent ~= nil and r:GetAttribute(RN.Live.Cue) ~= value then
		r:SetAttribute(RN.Live.Cue, value)
		show.cue = true
	end
end

-- the set's music: the house set (ClubRig's ObjectValue Music under the rig's script), and once a rig streams in the
-- player DJ's deck on air through it (follow)
local house = ClubMusic.house(function(): Instance?
	local r = rig
	return if r ~= nil then r:FindFirstChild(RN.Rig.Script) else nil
end, SoundNames.Attr.Track)
local source: ClubMusic.Source = house
local following = false
local function follow()
	if not following then
		following = true
		source = PlayerOnAir.follow(Kit.ClubLife.SoundZone, air, house, ClubMusic.prepared, warn)
	end
end

local function take(inst: Instance)
	local found = ClubFixtures.rigOf(inst)
	local machine = if found == nil then ClubFixtures.machineOf(inst) else nil
	if found ~= nil then
		rig = found
		follow()
	elseif machine ~= nil then
		machines[machine] = true
		if show.fog then
			blow(machine)
		end
	end
end

-- a machine streamed out: forgotten
local function drop(inst: Instance)
	if inst:IsA(ClubClientNames.Class.ParticleEmitter) then
		local e = inst :: ParticleEmitter
		machines[e], fogged[e] = nil, nil
	end
end

-- the track's cue map and tempo now (its attribute names made once per key)
local function trackValues(lf: Instance, key: string?)
	if key ~= names.key then
		names.key = key
		names.map = if key ~= nil then RN.Life.CueMapPrefix .. key else ""
		names.tempo = if key ~= nil then RN.Life.TempoPrefix .. key else ""
	end
	local map = if key ~= nil then lf:GetAttribute(names.map) else nil
	local text = if type(map) == "string" then map else nil
	if text ~= mapText then
		mapText = text
		track.cues = (ClubCues.parse(text))
	end
	local tempo = if key ~= nil then lf:GetAttribute(names.tempo) else nil
	track.bpm = if type(tempo) == "number" then tempo else nil
end

-- the set's track now, or nil (no rig streamed in, no player, ClubLife's values not here yet)
local function trackNow(): Rules.Track?
	local r, lf = rig, life
	local audio: AudioPlayer?, key: string? = nil, nil
	if r ~= nil and r.Parent ~= nil then
		audio, key = source()
	end
	if audio == nil or lf == nil then
		return nil
	end
	local lead, bar = lf:GetAttribute(Names.Life.CueLead), lf:GetAttribute(ClubClientNames.Config.BarBeats)
	if type(lead) ~= "number" or type(bar) ~= "number" then
		warnOnce(
			"values",
			"ClubLife's CueLead or BarBeats missing: BLACKOUT DROP gives up at its end, LASER SWEEP "
				.. "runs its set span"
		)
		return nil
	end
	track.key = key
	track.pos, track.lead, track.barBeats = audio.TimePosition, lead, bar
	trackValues(lf, track.key)
	return track
end

local function burst()
	local fire = confettiBurst
	if fire ~= nil then
		fire()
	else
		warnOnce("confetti", "CONFETTI not shown: no confetti burst (ClubBlasts)")
	end
end

-- hands the rig back and goes idle (a FOG BLAST puff, its own channel, blows on)
local function stop()
	sweep(false)
	running(nil)
	if show.cue then
		cue(CUE.Music)
		show.cue = false
	end
	if stepping ~= nil then
		stepping:Disconnect()
		stepping = nil
	end
end

-- one frame of the running cue
local function step()
	local shown, kind = Rules.step(latch, published, ListenerClock.now(), trackNow(), Config)
	cue(shown)
	sweep(kind == K.Sweep)
	running(kind)
	if kind == nil then
		stop()
	end
end

-- the published cue read again; a cue that may run starts the frame steps
local function read()
	local lf = life
	local kind = if lf ~= nil then lf:GetAttribute(A.Kind) else nil
	local at = if lf ~= nil then lf:GetAttribute(A.At) else nil
	local untilAt = if lf ~= nil then lf:GetAttribute(A.Until) else nil
	published.kind = if type(kind) == "string" then kind else nil
	published.at = if type(at) == "number" then at else nil
	published.untilAt = if type(untilAt) == "number" then untilAt else nil
	if stepping == nil and published.kind ~= nil then
		stepping = RunService.Heartbeat:Connect(step)
	end
	step()
end

-- CONFETTI's channel read again: a new ConfettiAt within its window fires the burst once
local function readConfetti()
	local lf = life
	local value = if lf ~= nil then lf:GetAttribute(A.ConfettiAt) else nil
	local at = if type(value) == "number" then value else nil
	if Rules.confetti(show.confetti, at, ListenerClock.now(), Config) then
		burst()
	end
	show.confetti = at
end

-- FOG BLAST's channel read again: the machines blow hard for what is left of the puff, then stop
local function readFog()
	local lf = life
	local value = if lf ~= nil then lf:GetAttribute(A.FogAt) else nil
	local left = Rules.fog(if type(value) == "number" then value else nil, ListenerClock.now(), Config)
	if fogEnd ~= nil then
		task.cancel(fogEnd)
		fogEnd = nil
	end
	fog(left ~= nil)
	if left ~= nil then
		fogEnd = task.delay(left, function()
			fogEnd = nil
			fog(false)
		end)
	end
end

-- ClubLife (made again when ClubLife.server restarts): its cue attributes followed
local function hookLife(inst: Instance)
	if inst.Name ~= ClubClientNames.Inst.ClubLife or inst == life then
		return
	end
	life = inst
	if lifeConn ~= nil then
		lifeConn:Disconnect()
	end
	lifeConn = inst.AttributeChanged:Connect(function(name: string)
		if name == A.Kind or name == A.At or name == A.Until then
			read()
		elseif name == A.ConfettiAt then
			readConfetti()
		elseif name == A.FogAt then
			readFog()
		end
	end)
	read()
	readConfetti()
	readFog()
end

for _, d in building:GetDescendants() do
	take(d)
end
table.insert(connections, building.DescendantAdded:Connect(take))
table.insert(connections, building.DescendantRemoving:Connect(drop))
table.insert(connections, ReplicatedStorage.ChildAdded:Connect(hookLife))
local found = ReplicatedStorage:FindFirstChild(ClubClientNames.Inst.ClubLife)
if found ~= nil then
	hookLife(found)
end

-- destroyed (a script sync): its connections off and the rig, the machines and the sweep handed back
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	for _, conn in connections do
		conn:Disconnect()
	end
	if lifeConn ~= nil then
		lifeConn:Disconnect()
	end
	if fogEnd ~= nil then
		task.cancel(fogEnd)
		fogEnd = nil
	end
	air:clean()
	stop()
	fog(false)
end)
