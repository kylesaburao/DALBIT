--!strict
-- Offline tests for the laser generator (studio/club/client/Show/Lasers.luau and LaserLooks.luau): every look under
-- every relationship on a rig of two 7-ray projectors, a 1-ray and a 0-ray one (deterministic and seekable, lit rays
-- inside the domain, the active share's ceiling and its stable representatives), mirrored symmetry, counterphase's
-- half period, ring_chase's lag by coordinate, the roof sweep's tilt, inverted masks, the cue-edge fade, allAccent,
-- reduced motion, a rejecting flash gate, the onsets (naming the projectors given), two
-- rigs evaluated interleaved, invalid input, and that evaluation allocates nothing. Run from the repo root:
--     luau studio/club/tests/show/lasers.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own small parameters, so the expectations don't move when the venue's Kit is tuned.
local Lasers = require("../../client/Show/Lasers")
local LaserLooks = require("../../client/Show/LaserLooks")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")

type LaserRig = Lasers.LaserRig
type LaserRow = RoomTypes.LaserRow
type LaserParams = RoomTypes.LaserParams
type LaserLook = RoomTypes.LaserLook
type Relationship = RoomTypes.Relationship
type RoomContext = RoomTypes.RoomContext
type Projector = RoomTypes.Projector
type Onset = RoomTypes.Onset
type FlashGate = RoomTypes.FlashGate

local LOOK = RoomNames.LaserLook
local REL = RoomNames.Relationship
local ROLE = RoomNames.ColourRole

local TOLERANCE = 1e-9
-- the tests' tempo: seconds a beat, and the cue they evaluate
local BEAT_SECONDS = 0.5
local CUE_START = 16
local CUE_END = 48
-- the projector ids an onsets call is given to name
local PROJECTOR_IDS = { "laser_1", "laser_2" }
-- the beats every per-look test samples, inside the cue
local SAMPLE_STEP = 0.37
-- the allocation check's evaluations and its margin in KB
local ALLOC_RUNS = 2000
local ALLOC_MARGIN_KB = 1

local ALL_LOOKS: { LaserLook } = {
	LOOK.NegativeSpace,
	LOOK.Curtain,
	LOOK.Pendulum,
	LOOK.CounterSweep,
	LOOK.Lattice,
	LOOK.Scissors,
	LOOK.FragmentedChase,
	LOOK.ProgressiveStack,
	LOOK.CollapseBloom,
	LOOK.Fan,
	LOOK.Tunnel,
	LOOK.RhythmicGate,
	LOOK.RoofSweep,
}
local ALL_RELATIONSHIPS: { Relationship } =
	{ REL.Identical, REL.Mirrored, REL.Inverted, REL.Counterphase, REL.Independent, REL.RingChase }
local PULSED: { LaserLook } = { LOOK.Lattice, LOOK.FragmentedChase, LOOK.Fan, LOOK.Tunnel, LOOK.RhythmicGate }
-- looks whose geometry depends only on the phase (not on progress), for the counterphase check
local PHASE_ONLY: { LaserLook } = {
	LOOK.NegativeSpace,
	LOOK.Curtain,
	LOOK.Pendulum,
	LOOK.CounterSweep,
	LOOK.Lattice,
	LOOK.Scissors,
	LOOK.Fan,
	LOOK.Tunnel,
	LOOK.RhythmicGate,
	LOOK.RoofSweep,
}

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function params(): LaserParams
	local widths: { [LaserLook]: number } = {}
	for _, look: LaserLook in ALL_LOOKS do
		widths[look] = 1
	end
	return {
		fadeBeats = 2,
		floor = 0.2,
		peak = 0.9,
		spreadShare = 0.5,
		curtainSpread = 0.1,
		scanAmplitude = 0.3,
		driftAmplitude = 0.1,
		baseTilt = 0.2,
		tiltAmplitude = 0.3,
		fanClosing = 0.5,
		latticeCrossing = 0.3,
		tunnelRadius = 0.3,
		tunnelCenterY = 0.5,
		gateStepBeats = 1,
		gateWidthBeats = 0.5,
		stabAttackBeats = 0.25,
		stabDecayBeats = 1,
		heartbeatSpacingBeats = 0.5,
		chaseGroupSize = 2,
		stackEdge = 0.25,
		bloomStartShare = 0.1,
		bloomEndShare = 0.6,
		calmShare = 0.5,
		onsetPriority = 3,
		widths = widths,
	}
end

local function projectors(): { Projector }
	return {
		{ id = "right", rayCount = 7, coordinate = 0.8, side = 1 },
		{ id = "left", rayCount = 7, coordinate = 0.2, side = -1 },
		{ id = "solo", rayCount = 1, coordinate = 0.5, side = 1 },
		{ id = "empty", rayCount = 0, coordinate = 0.6, side = -1 },
	}
end

local function rig(list: { Projector }?): LaserRig
	local made = Lasers.new(if list ~= nil then list else projectors())
	if not made.ok then
		error("rig: " .. made.reason)
	end
	return made.value
end

local function context(beat: number): RoomContext
	return {
		songTime = beat * BEAT_SECONDS,
		beat = beat,
		beatSeconds = BEAT_SECONDS,
		cueStartBeat = CUE_START,
		cueEndBeat = CUE_END,
		variation = 7,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 0.5,
		reduceMotion = false,
		flashMaxRate = 3,
	}
end

local function row(look: LaserLook, relationship: Relationship, share: number, period: number?): LaserRow
	return { look = look, relationship = relationship, periodBeats = period or 8, activeShare = share }
end

local function beatTime(beat: number): number
	return beat * BEAT_SECONDS
end

local function frameOf(r: LaserRig, id: string): RoomTypes.LaserFrame
	for _, f in Lasers.frames(r) do
		if f.projectorId == id then
			return f
		end
	end
	error("no frame " .. id)
end

-- every number the rig's frames hold, in order
local function snapshot(r: LaserRig): { number | string | boolean }
	local out: { number | string | boolean } = {}
	for _, f in Lasers.frames(r) do
		table.insert(out, f.projectorId)
		table.insert(out, f.brightness)
		table.insert(out, f.width)
		for _, ray in f.rays do
			table.insert(out, ray.x)
			table.insert(out, ray.y)
			table.insert(out, ray.intensity)
			table.insert(out, ray.role)
			table.insert(out, ray.valid)
		end
	end
	return out
end

local function sameSnapshot(a: { number | string | boolean }, b: { number | string | boolean }, what: string)
	check(#a == #b, what .. ": different sizes")
	for i = 1, #a do
		check(a[i] == b[i], what .. ": entry " .. i .. " differs")
	end
end

local function sampleBeats(): { number }
	local beats = {}
	local b = CUE_START
	while b < CUE_END do
		table.insert(beats, b)
		b += SAMPLE_STEP
	end
	return beats
end

local function litCount(r: LaserRig): number
	local n = 0
	for _, f in Lasers.frames(r) do
		for _, ray in f.rays do
			if ray.intensity > 0 then
				n += 1
			end
		end
	end
	return n
end

local function evaluate(r: LaserRig, lr: LaserRow, ctx: RoomContext, p: LaserParams, gate: FlashGate?)
	check(Lasers.evaluate(r, lr, ctx, p, gate), "evaluate failed")
end

test("new validates, orders by coordinate then id, and allocates heterogeneous frames", function()
	local bad: { { Projector } } = {
		{
			{ id = "a", rayCount = 1, coordinate = 0.5, side = 1 },
			{ id = "a", rayCount = 1, coordinate = 0.4, side = 1 },
		},
		{ { id = "a", rayCount = 1.5, coordinate = 0.5, side = 1 } },
		{ { id = "a", rayCount = -1, coordinate = 0.5, side = 1 } },
		{ { id = "a", rayCount = 1, coordinate = 1.2, side = 1 } },
		{ { id = "a", rayCount = 1, coordinate = 0.5, side = 0 } },
	}
	for i, list in bad do
		check(not Lasers.new(list).ok, "bad rig " .. i .. " accepted")
	end
	local r = rig()
	local frames = Lasers.frames(r)
	local order = { "left", "solo", "empty", "right" }
	local counts = { 7, 1, 0, 7 }
	for i, f in frames do
		check(f.projectorId == order[i], "order " .. i)
		check(#f.rays == counts[i], "ray count " .. i)
	end
end)

test("every look under every relationship: deterministic, seekable, in the domain, under the share ceiling", function()
	local p = params()
	local share = 0.4
	local ceiling = math.floor(share * 15)
	for _, look: LaserLook in ALL_LOOKS do
		for _, rel: Relationship in ALL_RELATIONSHIPS do
			local r = rig()
			local lr = row(look, rel, share)
			for _, beat in sampleBeats() do
				evaluate(r, lr, context(beat), p)
				local first = snapshot(r)
				evaluate(r, lr, context(beat + 5), p)
				evaluate(r, lr, context(beat), p)
				sameSnapshot(snapshot(r), first, look .. "/" .. rel .. " at " .. beat)
				check(litCount(r) <= ceiling, look .. "/" .. rel .. ": over the ceiling")
				for _, f in Lasers.frames(r) do
					for _, ray in f.rays do
						if ray.intensity > 0 then
							check(ray.valid, "a lit ray is invalid")
							check(ray.x >= -1 and ray.x <= 1 and ray.y >= 0 and ray.y <= 1, "a lit ray outside")
							check(ray.intensity <= p.peak + TOLERANCE, "above peak")
						end
					end
				end
			end
		end
	end
end)

test("the share's representatives are stable within a cue and spatially spread", function()
	local p = params()
	local r = rig()
	local lr = row(LOOK.Curtain, REL.Identical, 0.4)
	local first: { boolean }? = nil
	for _, beat in sampleBeats() do
		evaluate(r, lr, context(beat), p)
		local set: { boolean } = {}
		for _, f in Lasers.frames(r) do
			for _, ray in f.rays do
				table.insert(set, ray.intensity > 0)
			end
		end
		if first == nil then
			first = set
		else
			for i = 1, #set do
				check(set[i] == first[i], "the lit set moved at beat " .. beat)
			end
		end
	end
	check(litCount(r) == 6, "0.4 of 15 rays lights 6")
	-- each 7-ray unit lights 3 rays, never two neighbours
	for _, id in { "left", "right" } do
		local f = frameOf(r, id)
		local n = 0
		for i, ray in f.rays do
			if ray.intensity > 0 then
				n += 1
				if i > 1 then
					check(f.rays[i - 1].intensity == 0, "neighbours lit in " .. id)
				end
			end
		end
		check(n == 3, id .. " lights 3")
	end
	evaluate(r, row(LOOK.NegativeSpace, REL.Identical, 0.08), context(30), p)
	check(litCount(r) == 1, "0.08 of 15 rays lights 1")
	evaluate(r, row(LOOK.NegativeSpace, REL.Identical, 0), context(30), p)
	check(litCount(r) == 0, "share 0 is dark")
end)

test("mirrored is symmetric across the two banks", function()
	local p = params()
	for _, look: LaserLook in ALL_LOOKS do
		for _, share in { 0.4, 1 } do
			local r = rig()
			for _, beat in sampleBeats() do
				evaluate(r, row(look, REL.Mirrored, share), context(beat), p)
				local a, b = frameOf(r, "right"), frameOf(r, "left")
				for i = 1, 7 do
					near(b.rays[i].x, -a.rays[i].x, look .. " x " .. i)
					near(b.rays[i].y, a.rays[i].y, look .. " y " .. i)
					near(b.rays[i].intensity, a.rays[i].intensity, look .. " intensity " .. i)
				end
			end
		end
	end
end)

test("counterphase puts side -1 half a period after side +1", function()
	local p = params()
	local period = 8
	for _, look: LaserLook in PHASE_ONLY do
		local r = rig()
		local lr = row(look, REL.Counterphase, 1, period)
		for _, beat in { 20, 23.5, 30.25 } do
			evaluate(r, lr, context(beat), p)
			local left = frameOf(r, "left")
			local xs, ys = {}, {}
			for i = 1, 7 do
				xs[i], ys[i] = left.rays[i].x, left.rays[i].y
			end
			evaluate(r, lr, context(beat + period / 2), p)
			local right = frameOf(r, "right")
			for i = 1, 7 do
				near(xs[i], right.rays[i].x, look .. " x " .. i)
				near(ys[i], right.rays[i].y, look .. " y " .. i)
			end
		end
	end
end)

test("inverted negates x and inverts a masked look's mask on side -1", function()
	local p = params()
	local r = rig()
	evaluate(r, row(LOOK.ProgressiveStack, REL.Inverted, 1), context(30), p)
	local a, b = frameOf(r, "right"), frameOf(r, "left")
	local partial = false
	for i = 1, 7 do
		near(b.rays[i].x, -a.rays[i].x, "x " .. i)
		near(b.rays[i].intensity, p.peak - a.rays[i].intensity, "mask " .. i)
		partial = partial or (a.rays[i].intensity > 0 and a.rays[i].intensity < p.peak)
	end
	check(partial or a.rays[1].intensity ~= a.rays[7].intensity, "the stack shows no edge mid-cue")
	-- the lattice's alternating planes swap on side -1
	evaluate(r, row(LOOK.Lattice, REL.Inverted, 1), context(30.25), p)
	a, b = frameOf(r, "right"), frameOf(r, "left")
	for i = 1, 7 do
		check((a.rays[i].intensity > p.floor) ~= (b.rays[i].intensity > p.floor), "lattice groups didn't swap " .. i)
	end
end)

test("independent is keyed by the variation", function()
	local p = params()
	local r = rig()
	local lr = row(LOOK.Pendulum, REL.Independent, 1)
	evaluate(r, lr, context(30), p)
	local a = snapshot(r)
	local ctx = context(30)
	ctx.variation = 8
	evaluate(r, lr, ctx, p)
	local b = snapshot(r)
	evaluate(r, lr, context(30), p)
	sameSnapshot(snapshot(r), a, "the same variation")
	local differs = false
	for i = 1, #a do
		differs = differs or a[i] ~= b[i]
	end
	check(differs, "another variation changed nothing")
end)

test("a cue fades in over its first fadeBeats and out over its last", function()
	local p = params()
	local r = rig()
	local lr = row(LOOK.Curtain, REL.Identical, 1)
	evaluate(r, lr, context(CUE_START), p)
	near(frameOf(r, "right").brightness, 0, "at the start")
	evaluate(r, lr, context(CUE_START + p.fadeBeats / 2), p)
	near(frameOf(r, "right").brightness, 0.5, "half way in")
	evaluate(r, lr, context(CUE_START + p.fadeBeats), p)
	near(frameOf(r, "right").brightness, 1, "faded in")
	evaluate(r, lr, context(CUE_END - p.fadeBeats / 2), p)
	near(frameOf(r, "right").brightness, 0.5, "half way out")
	evaluate(r, lr, context(CUE_END), p)
	near(frameOf(r, "right").brightness, 0, "at the end")
	near(frameOf(r, "empty").brightness, 0, "the empty frame too")
end)

test("allAccent turns every lit ray to accent, impact white included", function()
	local p = params()
	for _, look: LaserLook in ALL_LOOKS do
		local r = rig()
		for _, beat in sampleBeats() do
			local ctx = context(beat)
			ctx.allAccent = true
			evaluate(r, row(look, REL.Identical, 1, 4), ctx, p)
			for _, f in Lasers.frames(r) do
				for _, ray in f.rays do
					check(ray.intensity == 0 or ray.role == ROLE.Accent, look .. ": a lit ray not accent")
				end
			end
		end
	end
	local r = rig()
	local white = false
	for _, beat in sampleBeats() do
		evaluate(r, row(LOOK.Fan, REL.Identical, 1, 4), context(beat), p)
		white = white or frameOf(r, "right").rays[1].role == ROLE.ImpactWhite
	end
	check(white, "the fan's stab never shows impact white")
end)

test("reduced motion holds every pulse at floor and scales motion by calmShare", function()
	local p = params()
	for _, look: LaserLook in PULSED do
		local r = rig()
		local brighter = false
		for _, beat in sampleBeats() do
			local ctx = context(beat)
			ctx.reduceMotion = true
			evaluate(r, row(look, REL.Identical, 1, 8), ctx, p)
			for _, f in Lasers.frames(r) do
				for _, ray in f.rays do
					check(ray.intensity <= p.floor + TOLERANCE, look .. ": a pulse above floor")
				end
			end
			evaluate(r, row(look, REL.Identical, 1, 8), context(beat), p)
			for _, f in Lasers.frames(r) do
				for _, ray in f.rays do
					brighter = brighter or ray.intensity > p.floor + TOLERANCE
				end
			end
		end
		check(brighter, look .. " never pulses above floor normally")
	end
	-- the pendulum's sweep from its rest pose at the cue start shrinks by calmShare
	local r = rig()
	local lr = row(LOOK.Pendulum, REL.Identical, 1, 8)
	evaluate(r, lr, context(CUE_START), p)
	local rest = frameOf(r, "right").rays[3].x
	evaluate(r, lr, context(CUE_START + 1.5), p)
	local full = frameOf(r, "right").rays[3].x - rest
	local ctx = context(CUE_START + 1.5)
	ctx.reduceMotion = true
	evaluate(r, lr, ctx, p)
	near(frameOf(r, "right").rays[3].x - rest, p.calmShare * full, "calm sweep")
	check(math.abs(full) > TOLERANCE, "the pendulum didn't move")
end)

test("a gate that rejects holds pulses at floor, and is asked at the onsets' times", function()
	local p = params()
	for _, look: LaserLook in PULSED do
		local r = rig()
		local lr = row(look, REL.Identical, 1, 8)
		local out: { Onset } = {}
		Lasers.onsets(lr, p, CUE_START, CUE_END, beatTime, out)
		local asked: { number } = {}
		local function reject(time: number): boolean
			table.insert(asked, time)
			return false
		end
		for _, beat in sampleBeats() do
			evaluate(r, lr, context(beat), p, reject)
			for _, f in Lasers.frames(r) do
				for _, ray in f.rays do
					check(ray.intensity <= p.floor + TOLERANCE, look .. ": a rejected pulse above floor")
				end
			end
		end
		check(#asked > 0, look .. ": the gate was never asked")
		for _, t in asked do
			local found = false
			for _, o in out do
				found = found or math.abs(o.time - t) <= TOLERANCE
			end
			check(found, look .. ": asked about a time that is no onset")
		end
	end
end)

test("onsets: stable ids inside the cue, none for smooth looks", function()
	local p = params()
	local expected: { [LaserLook]: number } = {
		[LOOK.RhythmicGate] = 32,
		[LOOK.FragmentedChase] = 32,
		[LOOK.Lattice] = 32,
		[LOOK.Fan] = 4,
		[LOOK.Tunnel] = 8,
	}
	for _, look: LaserLook in ALL_LOOKS do
		local lr = row(look, REL.Independent, 1, 8)
		local a: { Onset } = {}
		local b: { Onset } = { { id = "earlier", time = 0, priority = 0 } }
		local n = Lasers.onsets(lr, p, CUE_START, CUE_END, beatTime, a, PROJECTOR_IDS)
		check(Lasers.onsets(lr, p, CUE_START, CUE_END, beatTime, b) == n, "the count moved")
		check(n == #a and #b == n + 1, "the count is what was appended")
		local want = expected[look]
		check(n == (if want ~= nil then want else 0), look .. ": " .. n .. " onsets")
		local seen: { [string]: boolean } = {}
		for i, o in a do
			check(o.id == b[i + 1].id and o.time == b[i + 1].time, "unstable onset")
			check(seen[o.id] == nil, "duplicate id " .. o.id)
			seen[o.id] = true
			check(o.time >= beatTime(CUE_START) and o.time < beatTime(CUE_END), "outside the cue")
			check(o.priority == p.onsetPriority, "priority")
			check(o.emitters == PROJECTOR_IDS and b[i + 1].emitters == nil, "the emitters named")
			check(i == 1 or o.time > a[i - 1].time, "not in time order")
		end
	end
end)

test("a 1-ray projector sits at the centre and a 0-ray one stays empty", function()
	local p = params()
	local r = rig()
	evaluate(r, row(LOOK.Fan, REL.Identical, 1), context(30), p)
	near(frameOf(r, "solo").rays[1].x, 0, "the single ray is centred")
	check(#frameOf(r, "empty").rays == 0, "the empty frame has rays")
end)

test("a forbidden direction is dark and invalid, never clamped", function()
	local p = params()
	p.tunnelRadius = 0.6
	local r = rig()
	evaluate(r, row(LOOK.Tunnel, REL.Identical, 1), context(30), p)
	local invalidSeen = false
	for _, ray in frameOf(r, "right").rays do
		if ray.y < 0 or ray.y > 1 or ray.x < -1 or ray.x > 1 then
			check(not ray.valid and ray.intensity == 0, "an outside ray stayed lit")
			invalidSeen = true
		end
	end
	check(invalidSeen, "no ray went outside")
end)

test("invalid input darkens every frame and returns false", function()
	local r = rig()
	local p = params()
	evaluate(r, row(LOOK.Curtain, REL.Identical, 1), context(30), p)
	local badRows: { LaserRow } = { row(LOOK.Curtain, REL.Identical, 1.5), row(LOOK.Curtain, REL.Identical, 1, 0) }
	for _, lr in badRows do
		check(not Lasers.evaluate(r, lr, context(30), p), "a bad row accepted")
	end
	local ctx = context(30)
	ctx.cueEndBeat = ctx.cueStartBeat
	check(not Lasers.evaluate(r, row(LOOK.Curtain, REL.Identical, 1), ctx, p), "an empty cue accepted")
	local q = params()
	q.gateWidthBeats = 2
	check(not Lasers.evaluate(r, row(LOOK.Curtain, REL.Identical, 1), context(30), q), "bad params accepted")
	for _, f in Lasers.frames(r) do
		check(f.brightness == 0, "a frame stayed bright")
		for _, ray in f.rays do
			check(ray.intensity == 0 and not ray.valid, "a ray stayed lit")
		end
	end
	local out: { Onset } = {}
	check(Lasers.onsets(row(LOOK.Fan, REL.Identical, 1, 0), p, CUE_START, CUE_END, beatTime, out) == 0, "onsets")
end)

test("two rigs built from different inputs evaluate independently", function()
	local p = params()
	local other: { Projector } = {
		{ id = "north", rayCount = 5, coordinate = 0.1, side = 1 },
		{ id = "south", rayCount = 3, coordinate = 0.9, side = -1 },
	}
	local lr = row(LOOK.FragmentedChase, REL.Independent, 0.6)
	local function solo(list: { Projector }?, variation: number): { { number | string | boolean } }
		local r = rig(list)
		local out = {}
		for _, beat in { 20, 21.3, 33 } do
			local ctx = context(beat)
			ctx.variation = variation
			evaluate(r, lr, ctx, p)
			table.insert(out, snapshot(r))
		end
		return out
	end
	local wantA, wantB = solo(nil, 3), solo(other, 9)
	local a, b = rig(), rig(other)
	for i, beat in { 20, 21.3, 33 } do
		local ca, cb = context(beat), context(beat)
		ca.variation, cb.variation = 3, 9
		evaluate(a, lr, ca, p)
		evaluate(b, lr, cb, p)
		sameSnapshot(snapshot(a), wantA[i], "rig A interleaved")
		sameSnapshot(snapshot(b), wantB[i], "rig B interleaved")
	end
end)

test("evaluate allocates nothing: the same frame tables, and the heap stays flat", function()
	local p = params()
	local r = rig()
	local frames = Lasers.frames(r)
	local rays = frames[1].rays
	local ray = rays[1]
	local function accept(_time: number): boolean
		return true
	end
	local rows: { LaserRow } = {}
	for _, look: LaserLook in ALL_LOOKS do
		table.insert(rows, row(look, REL.Independent, 0.7, 8))
	end
	local ctx = context(CUE_START)
	evaluate(r, rows[1], ctx, p, accept)
	local before = gcinfo()
	for i = 1, ALLOC_RUNS do
		ctx.beat = CUE_START + (i % 300) * 0.1
		ctx.songTime = ctx.beat * BEAT_SECONDS
		Lasers.evaluate(r, rows[(i % #rows) + 1], ctx, p, accept)
	end
	local after = gcinfo()
	check(after - before <= ALLOC_MARGIN_KB, string.format("the heap grew %.2f KB", after - before))
	check(Lasers.frames(r) == frames and frames[1].rays == rays and rays[1] == ray, "the frame tables changed")
end)

test("ring_chase lags each projector by its coordinate, whatever its side, and leaves the onsets alone", function()
	local p = params()
	local period = 8
	-- right sits a share of the ring past left, so it plays what left played that share of a period earlier
	local lag = (0.8 - 0.2) * period
	for _, look: LaserLook in PHASE_ONLY do
		local r = rig()
		local lr = row(look, REL.RingChase, 1, period)
		for _, beat in { 20, 23.5, 30.25 } do
			evaluate(r, lr, context(beat), p)
			local left = frameOf(r, "left")
			local xs, ys = {}, {}
			for i = 1, 7 do
				xs[i], ys[i] = left.rays[i].x, left.rays[i].y
			end
			evaluate(r, lr, context(beat + lag), p)
			local right = frameOf(r, "right")
			for i = 1, 7 do
				near(xs[i], right.rays[i].x, look .. " x " .. i)
				near(ys[i], right.rays[i].y, look .. " y " .. i)
			end
		end
	end
	local function times(rel: Relationship): { number }
		local out: { RoomTypes.Onset } = {}
		Lasers.onsets(row(LOOK.Lattice, rel, 1, period), p, 0, 32, function(beat: number): number
			return beat
		end, out)
		local list: { number } = {}
		for i, onset in out do
			list[i] = onset.time
		end
		return list
	end
	local chased, identical = times(REL.RingChase), times(REL.Identical)
	check(#chased > 0 and #chased == #identical, "ring_chase changed the onset count")
	for i, t in chased do
		near(t, identical[i], "onset " .. i)
	end
end)

test("ring_chase runs one wave round the ring in a period: a whole turn of coordinate is the same phase", function()
	local p = params()
	local made = Lasers.new({
		{ id = "start", rayCount = 3, coordinate = 0, side = 1 },
		{ id = "half", rayCount = 3, coordinate = 0.5, side = 1 },
		{ id = "end", rayCount = 3, coordinate = 1, side = -1 },
	})
	assert(made.ok, "the rig")
	local r = made.value
	local lr = row(LOOK.Pendulum, REL.RingChase, 1, 8)
	evaluate(r, lr, context(22), p)
	local frames = Lasers.frames(r)
	near(frames[1].rays[2].x, frames[3].rays[2].x, "a whole turn apart")
	-- half a turn round is the other end of the swing
	near(frames[1].rays[2].x, -frames[2].rays[2].x, "half a turn apart")
end)

test("roof_sweep holds y in [1 - tiltAmplitude, 1] and starts at the top", function()
	local p = params()
	local r = rig()
	local lr = row(LOOK.RoofSweep, REL.Identical, 1, 8)
	local top = 1 - p.tiltAmplitude
	for k = 0, 80 do
		evaluate(r, lr, context(CUE_START + k * 0.1), p)
		for _, frame in Lasers.frames(r) do
			for _, ray in frame.rays do
				check(ray.valid, "a roof sweep ray left the domain")
				check(ray.y >= top - TOLERANCE and ray.y <= 1 + TOLERANCE, "y " .. ray.y)
			end
		end
	end
	evaluate(r, lr, context(CUE_START), p)
	near(frameOf(r, "left").rays[1].y, 1, "the top at the period's start")
end)

test("accentRest: every ray accent but an accepted stab's or heartbeat's, which is impact white", function()
	local p = params()
	p.accentRest = true
	local r = rig()
	local function roleAt(
		look: LaserLook,
		period: number,
		beat: number,
		allAccent: boolean,
		gate: RoomTypes.FlashGate?
	): string
		local ctx = context(beat)
		ctx.allAccent = allAccent
		Lasers.evaluate(r, row(look, REL.Identical, 1, period), ctx, p, gate)
		return frameOf(r, "left").rays[1].role
	end
	local function refuse(_time: number): boolean
		return false
	end
	for _, look: LaserLook in ALL_LOOKS do
		if look ~= LOOK.Fan and look ~= LOOK.Tunnel then
			check(roleAt(look, 8, CUE_START + 8.1, false) == ROLE.Accent, look .. " at rest")
			check(roleAt(look, 8, CUE_START + 8.1, true) == ROLE.Accent, look .. " under allAccent")
		end
	end
	check(roleAt(LOOK.Fan, 4, CUE_START + 8.2, true) == ROLE.ImpactWhite, "a stab under allAccent")
	check(roleAt(LOOK.Fan, 4, CUE_START + 8.2, false, refuse) == ROLE.Accent, "a refused stab")
	check(roleAt(LOOK.Fan, 4, CUE_START + 11, false) == ROLE.Accent, "between stabs")
	check(roleAt(LOOK.Tunnel, 8, CUE_START + 8.1, false) == ROLE.ImpactWhite, "a heartbeat")
	check(roleAt(LOOK.Tunnel, 8, CUE_START + 12, false) == ROLE.Accent, "between heartbeats")
	-- nil keeps each look's own use
	p.accentRest = nil
	check(roleAt(LOOK.Pendulum, 8, CUE_START + 8.1, false) == ROLE.Base, "a plain look without accentRest")
end)

test("the modules and their names are frozen", function()
	check(table.isfrozen(Lasers) and table.isfrozen(LaserLooks), "modules not frozen")
	check(table.isfrozen(LaserLooks.PulseKind) and table.isfrozen(LaserLooks.AccentUse), "names not frozen")
	for _, look: LaserLook in ALL_LOOKS do
		check(LaserLooks.spec(look) ~= nil, "no spec for " .. look)
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " laser test(s) failed: " .. table.concat(failed, "; "))
end
