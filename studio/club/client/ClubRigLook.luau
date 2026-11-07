--!strict
-- ECLIPSE's light rig: the frame's shared looks, which the heads, the haze, the pars, the strobes, the walls and the
-- lasers each draw from.
--   ClubRigLook.flashes(s)  -- the flashes: the strobes (s.strobing, s.flashing) and the heads (s.headStrobing,
--       s.headFlashing) flash on a drop and under the "Strobe" cue, at most one a flash gap (one gate for both,
--       s.lastFlash), each FlashOn seconds long; none with reduce motion on (the heads hold their wash instead). The gate
--       keeps the frame's overshoot: s.lastFlash moves on by whole gaps, never past s.clock, so at any frame rate the starts
--       average the gap's rate over a run and stay within one start of it; two in a row are more than the gap less the
--       earlier one's frame apart, and only one lands in each gap counted from the run's first. A start more than its own
--       frame late (the flashes were idle, or a frame outlasted the gap) sets s.lastFlash to s.clock, so what comes after
--       it waits a whole gap. A start's own frame is always lit. Under
--       the rave's Rave_OwnAll (ClubRigHook) RaveRig's beat flashes join them: one the cap holds back is left out, so the
--       heads never go dark for it, and those it starts (not a drop's or the Strobe cue's) light the heads and strobes
--       FlashBoost times as bright (s.raveBoost, s.headBoost). While the bus carries headDown (Kit.ClubLife.Show.Heads,
--       RaveRig's timing of the heads' own drop and beat flashes), the heads flash on it and on the "Strobe" cue in place
--       of this script's drops and RaveRig's beat flashes: a beat flash (the bus's headBoost set) the cap holds back is
--       left out, and lights the heads headBoost times as bright; the strobes keep this script's drops and RaveRig's
--       beat flashes, or follow the bus's strobe while the room's families are set.
--   ClubRigLook.levels(s)   -- the cue's looks: s.off, s.hold, s.steady ("Hold" or "Scan"); s.glow, every light's
--       brightness (dark under "Off", full under "Hold" and "Scan", else the level); the lasers' fan s.fan (dark under
--       "Off"; under the default cue full through a burst, else dark; on under the other cues; it rises over a rampGap,
--       or LaserFade with reduce motion on, and falls over LaserFade, each a linear ramp shown through a cosine ease as
--       s.open, the heads' and the wash's opening); the head beams' level s.beamLvl (full with the fan, BeamSoft while
--       the swell's lift is over BeamSwell, else none; rising over a rampGap to full, otherwise easing over BeamEase)
--       shown as s.shaft; the wash's breath with the swell s.breath (as the halo's glow: GlowMin of full to full); the
--       heads' and lasers' spread s.spread (SpreadMin to full with the motion)
--   ClubRigLook.wash(s)     -- the wash's colour (item 17): one colour fills the club at a time, WashA (violet) or WashB
--       (blue). Under the default cue it changes on a drop's start (a cut; a crossfade with reduce motion on), on a
--       burst's start once it has held PhraseMin seconds, or after PhraseMax (a crossfade over WashFade seconds); the
--       other cues hold it. The rave's accent takes its place, and the bus's wash (from, to, mix by role) while set.
--       s.washColor and s.lensColor are the lights' and lenses' colour, s.washSeq its ColorSequence when it changed this
--       frame; the colour goes to ClubLife's StickWashAttribute (on this client only) for the glowsticks
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLook. Mirror of studio/club/client/ClubRigLook.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local ClubRigHook = require("./ClubRigHook")
local ClubRigState = require("./ClubRigState")
local BuildNames = require("../DalbitShared/BuildNames")

type State = ClubRigState.State

local TURN = 2 * math.pi -- a full turn, in radians
local CUE = ClubNames.Cue
local DEFAULT = BuildNames.Rig.CueDefault

local ClubRigLook = {}

-- an attribute's value: any, as each holds its own kind
local function attr(x: Instance, name: string): any
	return x:GetAttribute(name)
end

-- the frame's flash gap: rampGap with reduce motion on, else flashGap
local function gapOf(s: State): number
	return if s.calm then s.cfg.rampGap else s.cfg.flashGap
end

-- x moved toward target by at most step
local function approach(x: number, target: number, step: number): number
	return x + math.clamp(target - x, -step, step)
end

-- the heads' flashes under the bus's headDown: (headsDown, headBoost)
local function busFlashes(s: State, busDown: boolean): (boolean, number)
	local c, cones, cue = s.cfg, s.cones, s.cue
	local busBeat = if cones ~= nil then cones.headBoost else nil
	local since = s.clock - s.lastFlash
	local held = busBeat ~= nil and since < gapOf(s) and since >= c.flashOn
	local headsDown = cue == CUE.Strobe or busDown and not held
	return headsDown, if busBeat ~= nil and cue ~= CUE.Strobe then busBeat else 1
end

-- whether a flash starts on this frame, the gate moved on if so
local function startFlash(s: State, gap: number): boolean
	local late = s.clock - s.lastFlash - gap
	if late < 0 then
		return false
	end
	s.lastFlash = if late < s.dt and late < gap then s.lastFlash + gap else s.clock
	return true
end

function ClubRigLook.flashes(s: State)
	local c, cue, clock = s.cfg, s.cue, s.clock
	local gap = gapOf(s)
	local down = cue == CUE.Strobe or (cue == DEFAULT and clock < s.dropUntil)
	local ownDown = down
	local raveDown = s.raveFlash and (clock - s.lastFlash >= gap or clock - s.lastFlash < c.flashOn)
	down = down or raveDown
	local boostAt = s.boostAt
	local raveBoost = if s.raveFlash and not ownDown and boostAt ~= nil then boostAt else 1
	local cones, room = s.cones, s.room
	local busDown = if cones ~= nil then cones.headDown else nil
	local headsDown, headBoost = down, raveBoost
	if busDown ~= nil then
		headsDown, headBoost = busFlashes(s, busDown)
	end
	if room ~= nil and room.strobe ~= nil then
		down = cue == CUE.Strobe or room.strobe
	end
	local strobing = down and not s.calm
	local headStrobing = headsDown and not s.calm
	local started = strobing and startFlash(s, gap)
	if headStrobing and startFlash(s, gap) then
		started = true
	end
	local lit = started or clock - s.lastFlash < c.flashOn
	s.down, s.headsDown, s.headBoost, s.raveBoost = down, headsDown, headBoost, raveBoost
	s.strobing, s.flashing = strobing, strobing and lit
	s.headStrobing, s.headFlashing = headStrobing, headStrobing and lit
end

function ClubRigLook.levels(s: State)
	local c, cue, dt = s.cfg, s.cue, s.dt
	local off, hold = cue == CUE.Off, cue == CUE.Hold
	s.off, s.hold, s.steady = off, hold, hold or cue == CUE.Scan
	s.glow = if off then 0 elseif hold or cue == CUE.Scan then 1 else s.lvl
	local fanOn = cue ~= DEFAULT or s.burst
	s.fanOn = fanOn
	local fanStep = dt / (if fanOn and not s.calm then c.rampGap else c.laserFade)
	s.fan = if off then 0 else approach(s.fan, if fanOn then 1 else 0, fanStep)
	-- item 17: the burst's opening, eased as the lasers' fade is
	s.open = (1 - math.cos(TURN / 2 * s.fan)) / 2
	local beamTarget = if off then 0 elseif fanOn then 1 elseif s.swellLift > c.beamSwell then c.beamSoft else 0
	local beamRise = beamTarget == 1 and s.beamLvl < 1 and not s.calm
	s.beamLvl = approach(s.beamLvl, beamTarget, dt / (if beamRise then c.rampGap else c.beamEase))
	s.shaft = (1 - math.cos(TURN / 2 * s.beamLvl)) / 2
	-- the wash's breath with the swell (as the halo's glow)
	s.breath = if off then 0 elseif hold then 1 else c.glowMin + (1 - c.glowMin) * s.swellLift
	local energy = if off then 0 elseif s.steady then 1 else s.move
	s.spread = c.spreadMin + (1 - c.spreadMin) * energy
end

-- the bus's wash (from, to, mix by role) over the room's own colour, while set
local function busWash(s: State, washColor: Color3, lensColor: Color3): (Color3, Color3)
	local room = s.room
	local wash = if room ~= nil then room.wash else nil
	if wash == nil then
		return washColor, lensColor
	end
	local accent, accentLens = s.raveAccent, s.raveAccentLens
	local fromC, fromL = ClubRigHook.roleColor(s, wash.from, washColor, lensColor, accent, accentLens)
	local toC, toL = ClubRigHook.roleColor(s, wash.to, washColor, lensColor, accent, accentLens)
	if fromC ~= nil and fromL ~= nil and toC ~= nil and toL ~= nil then
		local m = math.clamp(wash.mix, 0, 1)
		return fromC:Lerp(toC, m), fromL:Lerp(toL, m)
	end
	return washColor, lensColor
end

-- the wash's mix (0 = WashA .. 1 = WashB) at time t
local function mixAt(s: State, t: number): number
	return s.washFrom + (s.washTo - s.washFrom) * math.clamp((t - s.fadeAt) / s.cfg.washFade, 0, 1)
end

function ClubRigLook.wash(s: State)
	local c, t = s.cfg, s.t
	local phraseAt = s.phraseAt or t
	local dropping, bursting = s.clock < s.dropUntil, s.burst
	local mixNow = mixAt(s, t)
	if s.cue == DEFAULT then
		if dropping and not s.wasDrop and not s.calm then
			-- cut to the colour the room is not mostly in now
			s.washTo = if mixNow < 1 / 2 then 1 else 0
			s.washFrom, s.fadeAt, phraseAt = s.washTo, -math.huge, t
		elseif (bursting and not s.wasBurst and t - phraseAt >= c.phraseMin) or t - phraseAt >= c.phraseMax then
			s.washFrom, s.washTo, s.fadeAt, phraseAt = mixNow, 1 - s.washTo, t, t
		end
	end
	s.phraseAt = phraseAt
	s.wasDrop, s.wasBurst = dropping, bursting
	local mix = mixAt(s, t)
	mix = (1 - math.cos(TURN / 2 * mix)) / 2
	local washColor, lensColor = c.washA:Lerp(c.washB, mix), c.lensA:Lerp(c.lensB, mix)
	local accent, accentLens = s.raveAccent, s.raveAccentLens
	if accent ~= nil and accentLens ~= nil then
		washColor, lensColor = accent, accentLens
	end
	washColor, lensColor = busWash(s, washColor, lensColor)
	s.washColor, s.lensColor = washColor, lensColor
	if washColor ~= s.washLast then
		-- the glowsticks' one source (StickColor): the wash, a client-local ClubLife attribute, any cue
		local clubLife = s.clubLife
		clubLife:SetAttribute(attr(clubLife, ClubNames.Config.StickWashAttribute), washColor)
		s.washLast, s.washSeq = washColor, ColorSequence.new(washColor)
	else
		s.washSeq = nil
	end
end

return table.freeze(ClubRigLook)
