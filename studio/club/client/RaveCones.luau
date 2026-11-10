--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"; brief 18 items 39 to 42): the cones.
--   RaveCones.coneLook(s, P)    -- the cones' look now (never a laser look) and its look period
--   RaveCones.coneGrid(CL, C, beatLen, fastest)
--                               -- the cones' flash grid: its step in beats, and the steps between a group's flashes
--   RaveCones.conePeak(s, P, CL) -- the cones' flash peak now (the level's Peak by the track's energy)
--   RaveCones.cones(s, P, n, fastest)
--                               -- this frame's cones (fills s's cone arrays for n places)
--   RaveCones.coneLevel(s, P)   -- the cones' level values in state s (RaveDj and RaveMoments read them too)
-- ClubRave re-exports coneLook, coneGrid, conePeak and cones.
-- The moving heads (the halo's and its four floods) and the pars, as n places in order round the halo from the DJ's end
-- (RaveRig ranks them): with the cones' Mirror each place a cone and its partner mirrored across the rig's middle line
-- (one on the line is its own), so the rig runs as one half; without it each cone its own place. Each place has its own
-- level, aim and colour, the places in groups of the cones' GroupMin..GroupMax (alone or in pairs, a new split each
-- look) that flash and move as one, groups on their own. The cones run one look a look period (the level's LookBars),
-- the level's Looks in turn, passing over the lasers' look for the period, so the room runs two looks at once. A look's
-- flashes fall on the flash grid (coneGrid): a lit group snaps on to the flash peak (conePeak, the level's Peak by the
-- track's energy) at its step's start and fades to the Glow (the dim glow and faint beam between flashes, a share of
-- full) over Decay beats; an unlit group holds the Glow. At most Cap of the places flash in a step (the groups the step
-- ranks first). Each mapped drop: the cones dark from GapBeats before it, then every group flashes on its first step
-- from the drop, for HitBeats (at least a step), past the cap: the all-cone hit; then the looks again.
--   stabs      about Density of the groups flash each step; the groups snap to new aims every SnapBeats
--   alternate  the groups flash a step each in turn; each snaps to a new aim on the step it goes dark
--   chase      one group flashes a step, in order round the rig; each snaps to a new aim the step after its flash
--   scan       every group flashes; about half sweep across the pit, the rest hold their aim
--   cross      every group flashes, sweeping between its own end and the far end, so the mirrored halves cross
--   fan        every group flashes, its aim opening from the middle out to its place across the far half and back
-- A sweep takes SweepBeats there and back, each group its own phase (on the half-beat grid) and direction, so every
-- turn falls on a beat or half-beat; every snap falls on a step. An aim (ClubRave.cone's u, v, down) is across the
-- pit's width (u, -1 the west side .. 1 the DJ's east), along it (v, 1 the cone's own end .. -1 the far end: the
-- mirror) and up or down: a group's aims go down onto the floor for a look with chance Down, else up into the air at
-- Air of the heads' height, across the crowd (a snapped up aim over the middle to the far end).
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveCones. Mirror of studio/club/client/RaveCones.luau in the project
-- folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")
local RaveFrame = require("./RaveFrame")
local RaveShared = require("./RaveShared")
local RaveLasers = require("./RaveLasers")

type Params = RaveParams.Params
type Values = RaveParams.Values
type State = RaveFrame.State

local LOOK = N.LOOK
local share, tri = RaveShared.share, RaveShared.tri

local RaveCones = {}

-- a float guard, so a step starting on the drop (or on a look period's start) counts as from it
local STEP_GUARD = 1e-6

-- the cones' values in state s: the level's, Event's while the lasers take Event's (through a peak drop); nil at Normal
function RaveCones.coneLevel(s: State, P: Params): Values?
	if s.L ~= nil and s.L == P.levels[N.EVENT] then
		return P.cones.levels[N.EVENT]
	end
	return P.cones.levels[s.level]
end

-- the cones' look in state s and its look period: the level's Looks in turn, the first that is not a laser look now
function RaveCones.coneLook(s: State, P: Params): (string?, number)
	local CL = RaveCones.coneLevel(s, P)
	if CL == nil then
		return nil, 0
	end
	local period = math.floor(s.phrase / (CL.LookBars * P.BarBeats / P.PhraseBeats))
	local avoid = RaveLasers.laserLooks(s, P)
	for j = 0, #CL.looks - 1 do
		local look = RaveShared.lookAt(CL.looks, period + j, 1, 0)
		if not avoid[look] then
			return look, period
		end
	end
	return nil, period
end

-- The cones' flash grid at level values CL for a beat of beatLen seconds, `fastest` the least time between flashes
-- (RigCache.gap): its step in beats and the steps between one group's flashes. CapMode Rig (the cap on the whole
-- rig): the level's Step, doubled until a step lasts `fastest`, every group on every step. CapMode Cone (the cap on each
-- cone): the level's Step kept, each group flashing only every so many steps, its turn by its number, so no cone
-- flashes within `fastest` of its last flash (the rig's flashes spread over the steps between). Either way each cone
-- (every cone is in one group) flashes at most once in step * every beats, never under `fastest`: the per-emitter flash
-- limit (brief 55 items 6 and 7) at the venue's rate, as RigCache.gap passes it
function RaveCones.coneGrid(CL: Values, C: Values, beatLen: number, fastest: number): (number, number)
	local step, every = CL.Step, 1
	if C.CapMode == N.CAP_RIG then
		step = RaveShared.capStep(step, beatLen, fastest)
	else
		while every * step * beatLen < fastest do
			every += 1
		end
	end
	return step, every
end

-- the cones' group sizes: drawn from the hash's high bits (share), since its low bits round off to even for most keys
-- and an even span (alone or in pairs) would draw the smallest size nearly always
local function coneDraw(key: number, count: number, span: number): number
	return math.floor(share(key, count) * span)
end

-- the arrays a state's cones are written into, made once
local function coneArrays(s: State)
	if s.coneG == nil then
		s.coneG, s.coneU, s.coneV, s.coneDown, s.coneAccent, s.coneOn, s.coneGroupOf = {}, {}, {}, {}, {}, {}, {}
		s.coneGroups = { start = {}, size = {}, on = {}, prev = {} }
	end
end

-- whether each group flashes in its cycle `cycle` (one flash step of each group's), in `on`, under the cap: the look's
-- own rule, then at most Cap of the places (the groups the cycle ranks first)
local function coneCycle(
	s: State,
	CL: Values,
	C: Values,
	G: Values,
	count: number,
	n: number,
	look: string,
	cycle: number,
	on: { boolean }
): number
	local lit = 0
	for gi = 1, count do
		local f
		if look == LOOK.STABS then
			f = share(gi + C.Seed, cycle) < CL.Density
		elseif look == LOOK.ALTERNATE then
			f = (gi + cycle) % 2 == 0
		elseif look == LOOK.CHASE then
			f = cycle % count == (if s.dir > 0 then gi - 1 else count - gi)
		else
			f = true
		end
		on[gi] = f
		if f then
			lit += G.size[gi]
		end
	end
	return RaveShared.capGroups(
		{ on = on, size = G.size },
		count,
		lit,
		math.max(math.round(CL.Cap * n), C.GroupMax),
		cycle + n * n + C.Seed
	)
end

-- The cones' flash peak in state s at level values CL: the level's Peak by the track's energy, BreakPeak of it through
-- a break, rising with the build's progress from there to full on the drop, full through a drop (a peak's too), and
-- with no map (main) from SwellPeak of it at no swell to full at the swell's crest
function RaveCones.conePeak(s: State, P: Params, CL: Values): number
	local C = P.cones
	local energy = 1
	if s.section == N.BREAK then
		energy = C.BreakPeak
	elseif s.section == N.BUILD then
		energy = C.BreakPeak + (1 - C.BreakPeak) * s.buildProgress
	elseif s.section == N.MAIN then
		energy = C.SwellPeak + (1 - C.SwellPeak) * s.swell
	end
	return CL.Peak * energy
end

-- CapMode Cone (every > 1): the latest turn each place had in the last look period (its group's offset into the
-- cycle), or nil with every 1
local function lastTurns(s: State, C: Values, n: number, period: number, step: number, every: number): { number }?
	if every <= 1 then
		return nil
	end
	local found: RaveShared.Groups? = s.coneOld
	local old: RaveShared.Groups = if found ~= nil then found else { start = {}, size = {} }
	s.coneOld = old
	local lastTurn = {}
	for gi = 1, RaveShared.partition(old, n, period - 1 + C.Seed, C.GroupMin, C.GroupMax, coneDraw) do
		for k = old.start[gi], old.start[gi] + old.size[gi] - 1 do
			lastTurn[k] = ((gi - 1) % every) * step
		end
	end
	return lastTurn
end

-- the grid of this frame's cones: the step, the cycle and where the look period and the drop fall in it
type Grid = {
	step: number,
	every: number,
	cycleLen: number,
	cycle: number,
	periodStart: number,
	lastTurn: { number }?,
	gap: boolean,
	dropB: number?,
	window: number,
}

-- a group's level and whether it flashes this frame, given its offset into the cycle, its step's cycle `own` and the
-- step's start `from`
local function groupLevel(
	s: State,
	CL: Values,
	C: Values,
	grid: Grid,
	gi: number,
	start: number,
	size: number,
	offset: number,
	own: number,
	from: number
): (number, boolean)
	local G, b = s.coneGroups, s.b
	local on = (if own == grid.cycle then G.on else G.prev)[gi]
	local lastTurn = grid.lastTurn
	if from < grid.periodStart - STEP_GUARD then
		-- a step begun in the last look period: no flash of this period's in it
		on = false
	elseif lastTurn ~= nil and from < grid.periodStart + grid.cycleLen - STEP_GUARD then
		for k = start, start + size - 1 do
			on = on and offset >= lastTurn[k]
		end
	end
	local dropB = grid.dropB
	-- dark from GapBeats before a mapped drop; and when the drop came inside this step, dark until the group's first
	-- step from it
	if grid.gap or (dropB ~= nil and from < dropB - STEP_GUARD and s.dropAge < grid.window) then
		return 0, false
	elseif dropB ~= nil and from >= dropB - STEP_GUARD and from < dropB + grid.window - STEP_GUARD then
		s.coneHit, on = true, true
	end
	local glow = C.Glow
	return if on then glow + (s.conePeak - glow) * math.exp(-(b - from) / CL.Decay) else glow, on
end

-- a group's aim (u, v, down) and accent: up or down for the look; swept or snapped by the look
local function groupAim(
	s: State,
	P: Params,
	CL: Values,
	look: string,
	gi: number,
	count: number,
	n: number,
	period: number,
	own: number,
	place: number
): (number, number, boolean, boolean)
	local C, b, seed, P2 = P.cones, s.b, P.cones.Seed, CL.SweepBeats
	local down = share(gi + n, period + seed) < C.Down
	local off = math.floor(share(gi + 2 * n, period + seed) * P2 * 2) / 2
	local dir = (if share(gi + 3 * n, period + seed) < 1 / 2 then 1 else -1) * s.dir
	local swing = dir * tri((b + off) / P2)
	local key
	if look == LOOK.STABS then
		key = math.floor(b / CL.SnapBeats)
	elseif look == LOOK.ALTERNATE then
		key = math.floor((own + gi + 1) / 2)
	elseif look == LOOK.CHASE then
		key = math.floor((own - (if s.dir > 0 then gi - 1 else count - gi) - 1) / count)
	else
		key = period
	end
	local u = 2 * share(gi + 4 * n, key + seed) - 1
	local v = if down then 2 * share(gi + 5 * n, key + seed) - 1 else -share(gi + 5 * n, key + seed)
	if look == LOOK.CROSS then
		u, v = -place, swing
	elseif look == LOOK.FAN then
		local open = (1 + tri((b + off) / P2)) / 2
		u, v = -place * open, -open
	elseif look == LOOK.SCAN and share(gi + 6 * n, period + seed) < 1 / 2 then
		u = swing
	end
	local accent = s.allRed or share(gi + 7 * n, period + seed) < P.AccentLit
	return u, v, down, accent
end

-- the grid for this frame's cones (fills s.coneLit, s.coneStep, s.coneEvery and the groups' on and prev)
local function grid(
	s: State,
	P: Params,
	CL: Values,
	look: string,
	count: number,
	n: number,
	period: number,
	fastest: number
): Grid
	local C, G, b = P.cones, s.coneGroups, s.b
	local step, every = RaveCones.coneGrid(CL, C, s.beatLen, fastest)
	local cycleLen = step * every
	s.coneStep, s.coneEvery = step, every
	-- the cycle now: each group's flash comes at its own offset into it
	local cycle = math.floor(b / cycleLen)
	s.coneLit = coneCycle(s, CL, C, G, count, n, look, cycle, G.on) / n
	if every > 1 then
		coneCycle(s, CL, C, G, count, n, look, cycle - 1, G.prev)
	end
	-- CapMode Cone, a new look period: a group's step begun in the last period flashes nothing, and a place's group
	-- may take an earlier turn than its last group did, so a group skips its first step in the period if it comes
	-- before the latest turn any of its places had in the last period
	local lookPhrases = CL.LookBars * P.BarBeats / P.PhraseBeats
	return {
		step = step,
		every = every,
		cycleLen = cycleLen,
		cycle = cycle,
		periodStart = b - s.beat - (s.phrase - period * lookPhrases) * P.PhraseBeats,
		lastTurn = lastTurns(s, C, n, period, step, every),
		-- the drop: dark from GapBeats before a mapped one; from it (a drop or a burst) each group's first step on is
		-- the hit, for HitBeats or a cycle, whichever is longer
		gap = s.beatsToDrop > 0 and s.beatsToDrop <= C.GapBeats,
		dropB = if s.section == N.DROP then b - s.dropAge else nil,
		window = math.max(C.HitBeats, cycleLen),
	}
end

-- This frame's cones in state s (fills its cone arrays for n places, each by its place k): coneG (its level, 0..1 of
-- full), coneU, coneV, coneDown (its aim), coneAccent (the room's accent, else white), coneOn (flashing this step);
-- s.coneLook, s.conePeak (a flash's peak now), s.coneLit (the share of the places flashing this cycle), s.coneHit (the
-- all-cone hit).
-- `fastest` the least time between flashes, in seconds (RigCache.gap). Nil look at Normal.
function RaveCones.cones(s: State, P: Params, n: number, fastest: number)
	coneArrays(s)
	local C = P.cones
	local CL = RaveCones.coneLevel(s, P)
	local look, period = RaveCones.coneLook(s, P)
	s.coneLook, s.conePeriod, s.coneL = look, period, CL
	if CL == nil or look == nil then
		return
	end
	local G, b = s.coneGroups, s.b
	local count = RaveShared.partition(G, n, period + C.Seed, C.GroupMin, C.GroupMax, coneDraw)
	s.coneCount = count
	local g = grid(s, P, CL, look, count, n, period, fastest)
	s.coneHit = false
	s.conePeak = RaveCones.conePeak(s, P, CL)
	for gi = 1, count do
		local start, size = G.start[gi], G.size[gi]
		local place = if n > 1 then 2 * (start + (size - 1) / 2 - 1) / (n - 1) - 1 else 0
		-- the group's step: its offset into the cycle, its step's start and its cycle
		local offset = ((gi - 1) % g.every) * g.step
		local own = math.floor((b - offset) / g.cycleLen)
		local from = own * g.cycleLen + offset
		local level, on = groupLevel(s, CL, C, g, gi, start, size, offset, own, from)
		local u, v, down, accent = groupAim(s, P, CL, look, gi, count, n, period, own, place)
		for m = 0, size - 1 do
			local k = start + m
			s.coneGroupOf[k] = gi
			s.coneG[k], s.coneOn[k], s.coneU[k], s.coneV[k], s.coneDown[k], s.coneAccent[k] =
				level, on, u, v, down, accent
		end
	end
end

return table.freeze(RaveCones)
