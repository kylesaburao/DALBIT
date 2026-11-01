--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the lasers' looks (RaveNames' LOOK, described there).
--   RaveLasers.lasers(s, P, n)  -- this frame's lasers (fills s's beam arrays for a unit of n beams); while s.unison
--                               -- (the staff's LASER SWEEP, set by RaveRig) every group is lit and sweeps together:
--                               -- one swing, tilt and period for all, each group keeping its place, past the level's Cap
--   RaveLasers.beam(s, i, k, n) -- laser unit i's beam k of n in state s: how lit (0..1), its yaw (-1..1 of the span
--                               -- either side of the unit's aim), its tilt (0..1, from LaserRise to LaserTilt) and
--                               -- whether it takes the accent (else white)
--   RaveLasers.laserLooks(s, P) -- the lasers' looks now (a set)
-- ClubRave re-exports all three. Pure: plain numbers and tables.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveLasers. Mirror of studio/club/client/RaveLasers.luau in the project
-- folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")
local RaveFrame = require("./RaveFrame")
local RaveShared = require("./RaveShared")

type Params = RaveParams.Params
type State = RaveFrame.State

local LOOK = N.LOOK
local hash, share, tri, pulse = RaveShared.hash, RaveShared.share, RaveShared.tri, RaveShared.pulse

local RaveLasers = {}

-- the arrays a state's lasers are written into, made once
local function arrays(s: State)
	if s.beamG == nil then
		s.beamG, s.beamYaw, s.beamTilt, s.groupOf, s.beamAccent = {}, {}, {}, {}, {}
		s.groups = { start = {}, size = {}, look = {}, on = {}, g = {}, accent = {} }
	end
end

-- a group's motion this look period: its swing (-1..1), its tilt (0..1) and its sweep's phase and period in beats, by
-- the level's values L (of which it reads SpeedSteps, SweepBeats and TiltBeats)
local function motion(
	s: State,
	L: { SpeedSteps: number, SweepBeats: number, TiltBeats: number },
	gi: number,
	n: number,
	period: number,
	doublings: number
)
	local b = s.b
	-- the group's own phase (on the half-beat grid), sweep period (whole beats) and direction
	local r = hash(gi, period + 1) % (2 * L.SpeedSteps + 1) - L.SpeedSteps
	local P2 = math.max(1, math.floor(L.SweepBeats * 2 ^ r / 2 ^ doublings))
	local off = math.floor(share(gi, period) * P2 * 2) / 2
	local dir = (if share(gi + n, period) < 1 / 2 then 1 else -1) * s.dir
	local swing = dir * tri((b + off) / P2)
	local tiltOff = math.floor(share(gi + 2 * n, period) * L.TiltBeats * 2) / 2
	local tilt = (1 + tri((b + tiltOff) / L.TiltBeats)) / 2
	return swing, tilt, off, P2
end

-- a group's on, level and angle in a drop for its look (or the peak's all-on, or the drop's fan); peakAll true while
-- every beam is lit
local function inDrop(
	s: State,
	P: Params,
	gi: number,
	count: number,
	look: string,
	place: number,
	swing: number,
	env: number,
	off: number,
	P2: number,
	period: number
): (boolean, number, number, boolean)
	local L, b, beat = s.L, s.b, math.floor(s.b)
	if s.lpeak and s.ldropAge < P.PeakAllBeats then
		return true, 1, place / 2 + swing / 2, true
	elseif s.ldropAge < L.DropFanBeats then
		return true, env, place / 2 + swing / 2, false
	elseif look == LOOK.CROSS then
		return true, 1, place / 4 + swing * 3 / 4, false
	elseif look == LOOK.FAN then
		return true, 1, place * (1 + tri((b + off) / P2)) / 2, false
	elseif look == LOOK.ALTERNATE then
		return (gi + beat) % 2 == 0, 1, place / 3 + swing * 2 / 3, false
	elseif look == LOOK.SCAN then
		local angle = if share(gi, period + 2) < 1 / 2 then place / 4 + swing * 3 / 4 else place
		return true, 1, angle, false
	elseif look == LOOK.STABS then
		return share(gi, beat) < L.Density, env, place / 2 + swing / 2, false
	end
	local on = beat % count == (if s.dir > 0 then gi - 1 else count - gi)
	return on, 1, place * 2 / 3 + swing / 3, false
end

-- a group's on, level and angle outside a drop: the build's rising stabs, else the level's low fire (if any)
local function outsideDrop(s: State, gi: number, place: number, swing: number, env: number): (boolean, number, number)
	local L, beat = s.L, math.floor(s.b)
	if s.lsection == N.BUILD then
		local on = share(gi, beat) < L.Density * (1 + s.lbuildProgress) / 2
		return on, env * (1 + s.lbuildProgress) / 2, place / 2 + swing / 2
	elseif L.LowFireBeats > 0 then
		local on = beat % L.LowFireBeats == 0 and share(gi, beat) < L.LowShare
		return on, env, place / 2 + swing / 2
	end
	return false, 1, place
end

function RaveLasers.lasers(s: State, P: Params, n: number)
	arrays(s)
	local L, b, G = s.L, s.b, s.groups
	local beat, peakAll = math.floor(b), false
	-- the look period: LookBars bars of the phrases; its groups and its looks
	local lookPhrases = L.LookBars * P.BarBeats / P.PhraseBeats
	local period = math.floor(s.phrase / lookPhrases)
	local count = RaveShared.partition(G, n, period, P.GroupMin, P.GroupMax)
	s.groupCount, s.lookPeriod = count, period
	for gi = 1, count do
		G.look[gi] = RaveShared.lookAt(L.looks, period, P.LooksAtOnce, (gi - 1) % P.LooksAtOnce)
	end
	-- the build's ramp halves the sweep's period RampDoublings times into the drop
	local doublings = if s.lsection == N.BUILD
		then math.min(math.floor(s.lbuildProgress * (L.RampDoublings + 1)), L.RampDoublings)
		else 0
	local env = 1 / 2 + pulse(L, b - beat) / 2
	local lit = 0
	local unison = s.unison == true
	for gi = 1, count do
		local start, size = G.start[gi], G.size[gi]
		local place = if n > 1 then 2 * (start + (size - 1) / 2 - 1) / (n - 1) - 1 else 0
		-- in unison every group moves as the first does
		local swing, tilt, off, P2 = motion(s, L, if unison then 1 else gi, n, period, doublings)
		local on, g, angle = false, 1, place
		if unison then
			on, g, angle = true, 1, place / 4 + swing * 3 / 4
		elseif s.lsection == N.DROP then
			local all
			on, g, angle, all = inDrop(s, P, gi, count, G.look[gi], place, swing, env, off, P2, period)
			peakAll = peakAll or all
		else
			on, g, angle = outsideDrop(s, gi, place, swing, env)
		end
		-- the group's colour this look period: the accent for about AccentLit of the groups, else white; all accent
		-- through a peak's red
		G.on[gi], G.g[gi] = on, g
		G.accent[gi] = s.allRed or share(gi, period + 3 * n) < P.AccentLit
		if on then
			lit += size
		end
		for m = 0, size - 1 do
			local k = start + m
			s.groupOf[k] = gi
			s.beamYaw[k] = math.clamp(angle + (m - (size - 1) / 2) * P.GroupSpacing, -1, 1)
			s.beamTilt[k] = tilt
		end
	end
	-- the cap: the lit groups the beat ranks first, while they fit (all of them only on a peak drop's first beats and in
	-- unison)
	local cap = if peakAll or unison then n else math.max(math.round(L.Cap * n), P.GroupMax)
	lit = RaveShared.capGroups(G, count, lit, cap, beat + n * n)
	s.litShare = lit / n
	for k = 1, n do
		local gi = s.groupOf[k]
		s.beamG[k] = if G.on[gi] then G.g[gi] else 0
		s.beamAccent[k] = G.accent[gi]
	end
end

function RaveLasers.beam(s: State, i: number, k: number, n: number): (number, number, number, boolean)
	-- the second unit mirrors the first: its beam k is the first's beam n + 1 - k, turned the other way, in its colour
	if i % 2 == 0 then
		local m = n + 1 - k
		return s.beamG[m], -s.beamYaw[m], s.beamTilt[m], s.beamAccent[m]
	end
	return s.beamG[k], s.beamYaw[k], s.beamTilt[k], s.beamAccent[k]
end

-- the lasers' looks in state s (a set: their look period's LooksAtOnce looks; none at Club, where ClubRig runs them)
function RaveLasers.laserLooks(s: State, P: Params): { [string]: boolean }
	local found: { [string]: boolean }? = s.laserSet
	local set: { [string]: boolean } = if found ~= nil then found else {}
	s.laserSet = set
	table.clear(set)
	local L = s.L
	if L ~= nil then
		local period = math.floor(s.phrase / (L.LookBars * P.BarBeats / P.PhraseBeats))
		for j = 0, P.LooksAtOnce - 1 do
			set[RaveShared.lookAt(L.looks, period, P.LooksAtOnce, j)] = true
		end
	end
	return set
end

return table.freeze(RaveLasers)
