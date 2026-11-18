--!strict
-- ECLIPSE's light rig: ClubRig's music, its clock and the club signal.
--   ClubRigLevels.analyzer(script, music) -> AudioAnalyzer
--       an AudioAnalyzer (its spectrum on, for the Beat's low band) wired off the set's AudioPlayer, under script: it
--       reads the level before distance and muffling
--   ClubRigLevels.feed(script, music)   -- the analyzer's input at runtime: the Wire analyzer() made under script takes
--       music as its source (a player DJ's deck on air, ClubAir's, or the set's player again), written only when it
--       changes; a script with no such Wire warns
--   ClubRigLevels.clock(s)  -- the frame-time clock: s.clock counts the frames' seconds, s.t drifts toward
--       ListenerClock.now() over ClockResync seconds, so every player sees about the same scan and a re-sync
--       never steps it
--   ClubRigLevels.step(s)   -- the level (s.level) over its running peak (falling by PeakFall per second; full while the
--       level stays under Quiet, no music), smoothed over LevelSmooth into s.lvl (every light's brightness), over
--       MotionSmooth into s.move (the heads' and lasers' speed and spread) and over LedSmooth into s.ledLvl (the LED
--       walls); the swell, the raw level smoothed twice in turn over half of SwellTau each (from LevelLo, so joining
--       mid-set swells in), and s.swellLift, how far it is from LevelLo to LevelHi (0..1); the drop averages s.fast and
--       s.slow over DropFast and DropSlow, both from the first level heard
--   ClubRigLevels.beat(s)   -- the Beat (0..1, a bass-pulse envelope): 1 on an onset of the low band (the spectrum's bins
--       under BeatHz, the bins evenly spaced to SpectrumTopHz; the RMS level when the analyzer gives no spectrum),
--       falling over BeatDecay; an onset is the band's BeatFast average over its BeatSlow average by BeatRatio, at most
--       one each BeatGap. Its values come from ReplicatedStorage.ClubLife (Kit.ClubLife.Client); until they are here
--       the Beat stays 0
--   ClubRigLevels.signal(s) -- the club signal on the rig model, for the club's other client scripts: Swell (the
--       swell's lift), Beat, Burst (the burst) and Drop (the drops so far)
--   ClubRigLevels.rest(s)   -- ClubRig's frames stop (the camera is far from the rig): the club signal's Swell and Beat
--       to 0 and Burst to false on the rig model, so nothing reads a stale pulse; Drop stays
--   ClubRigLevels.resume(s) -- ClubRig's frames start again: the join-mid-set path. The clock re-anchors to the shared
--       clock at once (offset), and the drop averages and the Beat's band averages start again at the first level
--       heard (heard, bandHeard), so the time away is not a drop
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLevels. Mirror of studio/club/client/ClubRigLevels.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local ListenerClock = require("../DalbitMix/ListenerClock")

type State = ClubRigState.State

local L = ClubRigNames.Life
-- the wire's class: analyzer() makes the one Wire under ClubRig's script, and feed() finds it by it
local WIRE = "Wire"

local ClubRigLevels = {}

-- ClubLife's value name: any, as each holds its own kind
local function lifeValue(life: Instance, name: string): any
	return life:GetAttribute(name)
end

function ClubRigLevels.analyzer(script: Instance, music: Instance?): AudioAnalyzer
	local analyzer = Instance.new("AudioAnalyzer")
	analyzer.SpectrumEnabled = true -- the Beat's low band
	analyzer.Parent = script
	local wire = Instance.new(WIRE) :: Wire
	if music ~= nil then
		wire.SourceInstance = music
	else
		warn("ClubRigLevels: the rig's Music names no AudioPlayer; the lights hear silence")
	end
	wire.TargetInstance = analyzer
	wire.Parent = script
	return analyzer
end

function ClubRigLevels.feed(script: Instance, music: Instance)
	local found = script:FindFirstChildOfClass(WIRE)
	if found == nil then
		warn("ClubRigLevels: " .. script.Name .. " has no analyzer Wire; the lights hear the set's player")
		return
	end
	local wire = found :: Wire
	if wire.SourceInstance ~= music then
		wire.SourceInstance = music
	end
end

function ClubRigLevels.clock(s: State)
	local dt = s.dt
	s.clock += dt
	local now = ListenerClock.now()
	local offset = s.offset or now - s.clock
	offset += (now - s.clock - offset) * (1 - math.exp(-dt / s.cfg.resync))
	s.offset = offset
	s.t = s.clock + offset
end

function ClubRigLevels.step(s: State)
	local c, dt = s.cfg, s.dt
	local level = s.analyzer.RmsLevel
	s.level = level
	s.peak = math.max(level, s.peak * (1 - c.fall) ^ dt)
	local beat = if s.peak < c.quiet then 1 else level / s.peak
	s.lvl += (beat - s.lvl) * (1 - math.exp(-dt / c.smooth))
	s.move += (beat - s.move) * (1 - math.exp(-dt / c.moveSmooth))
	s.ledLvl += (beat - s.ledLvl) * (1 - math.exp(-dt / c.ledSmooth))
	-- the swell: the raw level smoothed twice, each over half of swellTau, whatever the cue
	local swellEase = 1 - math.exp(-dt / (c.swellTau / 2))
	s.settle += (level - s.settle) * swellEase
	s.swell += (s.settle - s.swell) * swellEase
	s.swellLift = math.clamp((s.swell - c.levelLo) / (c.levelHi - c.levelLo), 0, 1)
	-- both drop averages start at the first level heard, so joining mid-set is not a drop
	if not s.heard then
		s.heard, s.fast, s.slow = true, level, level
	end
	s.fast += (level - s.fast) * (1 - math.exp(-dt / c.dropFast))
	s.slow += (level - s.slow) * (1 - math.exp(-dt / c.dropSlow))
end

-- the low band's level this frame: the power under BeatHz, or the RMS level with no spectrum
local function band(s: State, life: Instance): number
	local spec = s.analyzer:GetSpectrum()
	if #spec == 0 then
		return s.level
	end
	local top = math.max(1, math.floor(lifeValue(life, L.BeatHz) / (lifeValue(life, L.SpectrumTopHz) / #spec)))
	local power = 0
	for i = 1, math.min(top, #spec) do
		power += spec[i] * spec[i]
	end
	return math.sqrt(power)
end

function ClubRigLevels.beat(s: State)
	local life = s.life
	if life == nil or not life:GetAttribute(L.BeatHz) then
		return
	end
	local dt = s.dt
	local b = band(s, life)
	if not s.bandHeard then
		s.bandHeard, s.bandFast, s.bandSlow = true, b, b
	end
	s.bandFast += (b - s.bandFast) * (1 - math.exp(-dt / lifeValue(life, L.BeatFast)))
	s.bandSlow += (b - s.bandSlow) * (1 - math.exp(-dt / lifeValue(life, L.BeatSlow)))
	local bandFast, bandSlow = s.bandFast, s.bandSlow
	if
		bandSlow > s.cfg.quiet
		and bandFast > bandSlow * lifeValue(life, L.BeatRatio)
		and s.clock - s.lastOnset >= lifeValue(life, L.BeatGap)
	then
		s.lastOnset, s.beatEnv = s.clock, 1
	else
		s.beatEnv *= math.exp(-dt / lifeValue(life, L.BeatDecay))
	end
end

function ClubRigLevels.rest(s: State)
	local rig = s.rig
	rig:SetAttribute(ClubNames.Signal.Swell, 0)
	rig:SetAttribute(ClubNames.Signal.Beat, 0)
	rig:SetAttribute(ClubNames.Signal.Burst, false)
end

function ClubRigLevels.resume(s: State)
	s.offset, s.heard, s.bandHeard = nil, false, false
end

function ClubRigLevels.signal(s: State)
	local rig = s.rig
	rig:SetAttribute(ClubNames.Signal.Swell, s.swellLift)
	rig:SetAttribute(ClubNames.Signal.Beat, s.beatEnv)
	rig:SetAttribute(ClubNames.Signal.Burst, s.burst)
	rig:SetAttribute(ClubNames.Signal.Drop, s.drops)
end

return table.freeze(ClubRigLevels)
