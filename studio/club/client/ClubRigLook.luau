--!strict
-- ECLIPSE's light rig: the frame's shared looks, which the heads, the haze, the pars, the strobes, the walls and the
-- lasers each draw from.
--   ClubRigLook.flashes(s)  -- the flashes: the strobes (s.strobeLit by place) and the heads (s.headOn, s.headLit by
--       place) flash on a drop and under the "Strobe" cue, each cfg.flashOn seconds long; none with reduce motion on (the
--       heads hold their wash instead). Each lamp has its own limit (brief 55 items 6, 7 and 23): FlashGuard.emitter on
--       s.emitters under the lamp's key (s.strobeKeys, s.headKeys) at flashRate, a strict gap of 1 / flashRate from
--       the lamp's last accepted flash, so no lamp's flash takes another's turn and a head and a strobe may start on
--       the same frame. A start's own frame is always lit. s.down, s.strobing, s.flashing, s.headsDown, s.headStrobing
--       and s.headFlashing say whether any strobe or head is. Under the rave's Rave_OwnAll (ClubRigHook) RaveRig's beat
--       flashes join them: one a lamp's limit holds back is left out, so the heads never go dark for it, and those it
--       starts (not a drop's or the Strobe cue's) light the heads and strobes FlashBoost times as bright (s.raveBoost,
--       s.headBoost). While the bus carries headDown (Kit.ClubLife.Show.Heads, RaveRig's timing of the heads' own drop
--       and beat flashes), the heads flash on it and on the "Strobe" cue in place of this script's drops and RaveRig's
--       beat flashes: a beat flash (the bus's headBoost set) the head's limit holds back is left out, and lights the
--       heads headBoost times as bright; the strobes keep this script's drops and RaveRig's beat flashes, or follow the
--       bus's strobe while the room's families are set. While the bus's slotHeads says the pattern slot holds the heads
--       (brief 85 item 24: one drop clock), the heads flash on the "Strobe" cue alone, at no boost: neither this script's
--       drops, RaveRig's beat flashes nor the bus's headDown flash them. While the pattern slot's Strobes layer plays (s.lamps,
--       CoordVenueLamps), each strobe flashes once per fire of its own (its model's number the layer's index:
--       CoordVenueLamps.wish), through the same limiter, an accepted flash recorded (s.strobeFire) and lit at its
--       fire's level (s.strobeLevel, by place) for cfg.flashOn or for as long as the frame holds that fire lit, whichever
--       is longer (BURST's hit: its eighth note); the "Strobe" cue still flashes them, and none flash with reduce motion on.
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
--       other cues hold it. The rave's accent takes its place, and the bus's wash (from, to, mix by role,
--       ClubRigHook.wash) while set.
--       s.washColor and s.lensColor are the lights' and lenses' colour, s.washSeq its ColorSequence when it changed this
--       frame; the colour goes to ClubLife's StickWashAttribute (on this client only) for the glowsticks
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLook. Mirror of studio/club/client/ClubRigLook.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local ClubRigHook = require("./ClubRigHook")
local ClubRigState = require("./ClubRigState")
local CoordNames = require("./Show/Coord/CoordNames")
local CoordVenueLamps = require("./CoordVenueLamps")
local FlashGuard = require("./Show/FlashGuard")
local BuildNames = require("../DalbitShared/BuildNames")

type State = ClubRigState.State

local TURN = 2 * math.pi -- a full turn, in radians
local CUE = ClubNames.Cue
local STROBES = CoordNames.Layer.Strobes
local DEFAULT = BuildNames.Rig.CueDefault

local ClubRigLook = {}

-- an attribute's value: any, as each holds its own kind
local function attr(x: Instance, name: string): any
	return x:GetAttribute(name)
end

-- the frame's gap for the beat flashes' holds: rampGap with reduce motion on, else flashGap
local function gapOf(s: State): number
	return if s.calm then s.cfg.rampGap else s.cfg.flashGap
end

-- x moved toward target by at most step
local function approach(x: number, target: number, step: number): number
	return x + math.clamp(target - x, -step, step)
end

-- the seconds since the lamp's last accepted flash (math.huge before its first)
local function sinceFlash(s: State, key: string): number
	local last = s.emitters[key]
	return if last ~= nil then s.clock - last else math.huge
end

-- whether a RaveRig beat flash flashes the lamp: when its limiter lets one start, or while one is lit
local function raveDownOf(s: State, key: string, gap: number): boolean
	local since = sinceFlash(s, key)
	return s.raveFlash and (since >= gap or since < s.cfg.flashOn)
end

-- whether a flashing lamp is lit this frame: a start its limiter accepts now (at flashRate: no lamp flashes with
-- reduce motion on), or its last start within flashOn
local function litOf(s: State, key: string): boolean
	return FlashGuard.emitter(s.emitters, key, s.clock, s.cfg.flashRate) or sinceFlash(s, key) < s.cfg.flashOn
end

-- whether strobe n's fire is one it has flashed and the frame still holds lit (BURST's hit, an eighth note): one limiter
-- start per fire, so the flash cap holds; the staff's Strobe cue keeps its own single flashes
local function heldFire(s: State, layer: CoordVenueLamps.LampLayer, n: number?): boolean
	local level = CoordVenueLamps.level(layer, n)
	if s.cue == CUE.Strobe or n == nil or level == nil or level <= 0 then
		return false
	end
	return layer.fire[n] == true and s.strobeFire[n] == layer.fireBeat[n]
end

-- the strobe at place i under the pattern slot's Strobes layer (the header's): whether it is down, flashing and lit
local function patternStrobe(
	s: State,
	layer: CoordVenueLamps.LampLayer,
	i: number,
	key: string
): (boolean, boolean, boolean)
	local n = s.fx.strobes[i].number
	local wish = CoordVenueLamps.wish(layer, n, s.strobeFire)
	local down = s.cue == CUE.Strobe or wish
	local on = down and not s.calm
	local accepted = on and FlashGuard.emitter(s.emitters, key, s.clock, s.cfg.flashRate)
	if accepted then
		s.strobeLevel[i] = if wish then CoordVenueLamps.level(layer, n) else nil
		if wish then
			CoordVenueLamps.flashed(layer, n, s.strobeFire)
		end
	end
	local lit = not s.calm and (accepted or heldFire(s, layer, n) or sinceFlash(s, key) < s.cfg.flashOn)
	if not lit then
		s.strobeLevel[i] = nil
	end
	return down, on, lit
end

-- each strobe's flash this frame (strobeLit); returns whether any strobe is down, flashing and lit
local function strobes(s: State, ownDown: boolean, gap: number): (boolean, boolean, boolean)
	local roomStrobe = if s.room ~= nil then s.room.strobe else nil
	local layer = CoordVenueLamps.layerOf(s.lamps, STROBES)
	local anyDown, anyOn, anyLit = false, false, false
	for i, key in s.strobeKeys do
		local down, on, lit
		if layer ~= nil then
			down, on, lit = patternStrobe(s, layer, i, key)
		else
			down = ownDown or raveDownOf(s, key, gap)
			if roomStrobe ~= nil then
				down = s.cue == CUE.Strobe or roomStrobe
			end
			on = down and not s.calm
			lit = on and litOf(s, key)
		end
		s.strobeLit[i] = lit
		anyDown, anyOn, anyLit = anyDown or down, anyOn or on, anyLit or lit
	end
	return anyDown, anyOn, anyLit
end

-- whether the head's flashes are down: under the bus's headDown its drops and beats (a beat flash its limiter holds
-- back left out) and the Strobe cue, else this script's drops and RaveRig's beat flashes
local function headDownOf(s: State, key: string, ownDown: boolean, gap: number): boolean
	local cones = s.cones
	if cones ~= nil and cones.slotHeads == true then
		-- the pattern slot holds the heads: one drop clock, the slot's (brief 85 item 24); the staff's Strobe cue outranks it
		return s.cue == CUE.Strobe
	end
	local busDown = if cones ~= nil then cones.headDown else nil
	if cones == nil or busDown == nil then
		return ownDown or raveDownOf(s, key, gap)
	end
	local since = sinceFlash(s, key)
	local held = cones.headBoost ~= nil and since < gap and since >= s.cfg.flashOn
	return s.cue == CUE.Strobe or busDown and not held
end

-- each head's flash this frame (headOn, headLit); returns whether any head is down, flashing and lit
local function heads(s: State, ownDown: boolean, gap: number): (boolean, boolean, boolean)
	local anyDown, anyOn, anyLit = false, false, false
	for i, key in s.headKeys do
		local down = headDownOf(s, key, ownDown, gap)
		local on = down and not s.calm
		local lit = on and litOf(s, key)
		s.headOn[i], s.headLit[i] = on, lit
		anyDown, anyOn, anyLit = anyDown or down, anyOn or on, anyLit or lit
	end
	return anyDown, anyOn, anyLit
end

function ClubRigLook.flashes(s: State)
	local cue, gap = s.cue, gapOf(s)
	local ownDown = cue == CUE.Strobe or (cue == DEFAULT and s.clock < s.dropUntil)
	local boostAt = s.boostAt
	local raveBoost = if s.raveFlash and not ownDown and boostAt ~= nil then boostAt else 1
	local cones = s.cones
	local headBoost = raveBoost
	if cones ~= nil and cones.slotHeads == true then
		headBoost = 1
	elseif cones ~= nil and cones.headDown ~= nil then
		local busBeat = cones.headBoost
		headBoost = if busBeat ~= nil and cue ~= CUE.Strobe then busBeat else 1
	end
	s.down, s.strobing, s.flashing = strobes(s, ownDown, gap)
	s.headsDown, s.headStrobing, s.headFlashing = heads(s, ownDown, gap)
	s.headBoost, s.raveBoost = headBoost, raveBoost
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
	return ClubRigHook.wash(s, wash, washColor, lensColor)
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
