--!strict
-- ECLIPSE's light rig: ClubRig's drops, peaks and bursts, from the music's level and the track's cue map.
--   ClubRigDrops.step(s)  -- this frame's s.burst, after the cue map and the detector
-- A drop: the level's DropFast average jumps over its DropSlow average by DropRatio (once the script has run DropSlow
-- seconds); then for DropTime seconds (and not again for DropCooldown) the heads flash where they are scanning, with the
-- strobes, and the club signal counts it (s.drops). A burst (s.burst, the club-wide signal): a drop, or a peak, where the
-- fast average is over the slow one by BurstRatio while the swell's lift is over BurstSwell (the set's louder half; once
-- the script has run DropSlow seconds); a peak holds for BurstHold seconds, and no new peak starts until BurstCool
-- seconds after that.
-- Cue maps (docs/detail-notes/eclipse-cues/README.md): while the set plays a track with a cue map (ClubLife's
-- CueMap_<key> for the player's Track attribute), ClubCues reads it against the player's TimePosition, skipping whatever a
-- seek or a track change passes (SeekJump); while the player carries PausedAt (the staff's pause) the reader is not
-- stepped, and on the resume it carries on from where it stopped (a seek there re-indexes it, as any seek does). The
-- reader follows the player under every cue, so a return to the default cue fires nothing it passed; its cues act under
-- the default cue only, without the detector's settling and cooldowns (those guard its own guesses). What ramps starts
-- CueLead seconds ahead of a cue and what is instant lands on the time itself: a drop cue's burst rises from CueLead
-- ahead and its flashes, wash cut and count come on the time; a burst cue starts a peak's burst CueLead ahead; a break
-- cue ends the drop and the burst on its time; a build cue does nothing. The detector then starts no drop of its own,
-- and no peak within CuePeakWindow of a burst cue's time; a track with no map (or before those values are here) keeps
-- the detector.
-- A player DJ's deck on air (ClubAir.deck under ClubRig's script, which RigClub publishes): the cue map is the deck's
-- track's, read against the deck's TimePosition and speed in place of the set's player; off air, the set's player as above.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigDrops. Mirror of studio/club/client/ClubRigDrops.luau in the
-- project folder.
local ClubAir = require("./ClubAir")
local ClubCues = require("./ClubCues")
local ClubNames = require("./ClubNames")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local BuildNames = require("../DalbitShared/BuildNames")
local SoundNames = require("../DalbitSound/SoundNames")

type State = ClubRigState.State

local KIND = ClubCues.KIND
local DEFAULT = BuildNames.Rig.CueDefault

local ClubRigDrops = {}

-- an attribute's value: any, as each holds its own kind
local function attr(x: Instance, name: string): any
	return x:GetAttribute(name)
end

-- a drop starts now: the heads flash where they are, with the strobes, for dropTime (the club signal counts it)
local function startDrop(s: State)
	s.dropUntil = s.clock + s.cfg.dropTime
	s.drops += 1
end

-- a peak's burst starts now, for burstHold
local function startPeak(s: State)
	s.peakUntil = s.clock + s.cfg.burstHold
end

-- the track's cue map (track the music's key): its early cues (the ramps) and due cues (the instant looks), under the default cue only
local function cueMap(s: State, music: AudioPlayer, track: string?, life: Instance)
	local pos, lead = music.TimePosition, attr(life, ClubNames.Config.CueLead)
	local map = if track ~= nil then attr(life, ClubRigNames.Life.CueMapPrefix .. track) else nil
	local early, due
	early, due, s.holdDrops, s.holdPeaks = ClubCues.step(
		s.cueReader,
		track,
		map,
		pos,
		s.cuePos,
		s.dt * music.PlaybackSpeed,
		lead,
		attr(life, ClubNames.Config.SeekJump),
		attr(life, ClubRigNames.Life.CuePeakWindow)
	)
	s.cuePos = pos
	if s.cue ~= DEFAULT then
		return
	end
	local clock = s.clock
	-- lead ahead, the ramps: a drop's burst rises until its time, a burst cue's peak starts
	for _, kind in early do
		if kind == KIND.drop then
			s.rampUntil = math.max(s.rampUntil, clock + lead)
		elseif kind == KIND.burst then
			startPeak(s)
		end
	end
	-- on the time, the instant looks: a drop starts (its flashes, the wash cut, the count); a break ends them all
	for _, kind in due do
		if kind == KIND.drop then
			startDrop(s)
		elseif kind == KIND["break"] then
			s.dropUntil, s.peakUntil = math.min(s.dropUntil, clock), math.min(s.peakUntil, clock)
			s.rampUntil = math.min(s.rampUntil, clock)
		end
	end
end

function ClubRigDrops.step(s: State)
	local c, life = s.cfg, s.life
	-- the deck on air, else the set's player and its Track
	local deck, deckKey = ClubAir.deck(s.script)
	local music = if deck ~= nil then deck else s.music
	s.holdDrops, s.holdPeaks = false, false
	-- the staff's pause: the reader is not stepped
	if
		music ~= nil
		and music:GetAttribute(SoundNames.Attr.PausedAt) == nil
		and life ~= nil
		and life:GetAttribute(ClubNames.Config.CueLead)
	then
		cueMap(s, music, if deck ~= nil then deckKey else attr(music, SoundNames.Attr.Track), life)
	end
	local clock, fast, slow, default = s.clock, s.fast, s.slow, s.cue == DEFAULT
	-- a drop may start, unless the track's cue map holds drops off, once the slow average has settled (joining mid-set
	-- is not a drop) and after the cooldown
	local settled = clock > c.dropSlow and clock > s.dropUntil + c.dropCool
	if default and not s.holdDrops and settled and slow > c.quiet and fast > slow * c.dropRatio then
		startDrop(s)
	end
	-- a peak may start, unless the track's cue map holds peaks off (near a burst cue), once the slow average has
	-- settled and BurstCool after the last peak's burst ended
	local peakReady = clock > c.dropSlow and clock > s.peakUntil + c.burstCool
	if default and not s.holdPeaks and peakReady and fast > slow * c.burstRatio and s.swellLift > c.burstSwell then
		startPeak(s)
	end
	-- the burst: a drop (or a mapped drop's rise), or a peak (the lasers fire on it)
	s.burst = clock < s.dropUntil or clock < s.peakUntil or clock < s.rampUntil
end

return table.freeze(ClubRigDrops)
