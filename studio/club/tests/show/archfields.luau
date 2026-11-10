--!strict
-- Offline tests for the architecture fields (studio/club/client/Show/ArchFields.luau and ArchLooks.luau): the domain
-- checks and layout, every field on a rig of two rings (different radii, opposite directions), an 8-sample path and a
-- 1-sample path (levels in [floor, intensity], accent shares in [0, 1] and all 1 under allAccent, deterministic and
-- seekable), ring wrap continuity, counter_rotation's opposite senses, barfill's monotone fill, alternate's banks by
-- index, the cue-edge fades, reduced motion, the flash gate, the onsets (naming the domains given), the wash, the strobe and the no-allocation
-- frame path. Run from the repo root:
--     luau studio/club/tests/show/archfields.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The params are the
-- tests' own, so the expectations don't move when the venue is tuned.
local ArchFields = require("../../client/Show/ArchFields")
local RoomMath = require("../../client/Show/RoomMath")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")

type ArchDomain = RoomTypes.ArchDomain
type ArchFrame = RoomTypes.ArchFrame
type ArchParams = RoomTypes.ArchParams
type ArchRow = RoomTypes.ArchRow
type ArchField = RoomTypes.ArchField
type RoomContext = RoomTypes.RoomContext
type Onset = RoomTypes.Onset
type ArchRig = ArchFields.ArchRig

local FIELD = RoomNames.ArchField
local ROLE = RoomNames.ColourRole
local RING: RoomTypes.DomainTopology = RoomNames.DomainTopology.Ring
local PATH: RoomTypes.DomainTopology = RoomNames.DomainTopology.Path

-- float slack for level and share comparisons
local EPS = 1e-9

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

local INNER, OUTER, STRIP, LEAK = "inner", "outer", "strip", "leak"

local function domains(): { ArchDomain }
	return {
		{ id = OUTER, topology = RING, sampleCount = 32, origin = 0.25, direction = -1, radius = 0.8 },
		{ id = INNER, topology = RING, sampleCount = 24, origin = 0, direction = 1, radius = 0.3 },
		{ id = STRIP, topology = PATH, sampleCount = 8, origin = 0, direction = 1, radius = 0.5 },
		{ id = LEAK, topology = PATH, sampleCount = 1, origin = 0, direction = 1, radius = 1 },
	}
end

local function params(): ArchParams
	return {
		floor = 0.05,
		accentShare = 0.7,
		fadeBeats = 2,
		calmShare = 0.5,
		strobe = true,
		strobeBeats = 0.25,
		lobeWidth = 0.08,
		cometTrail = 0.1,
		driftWidth = 0.2,
		driftContrast = 0.4,
		auroraLobes = 3,
		auroraWidth = 0.15,
		auroraSpread = 0.5,
		clockworkSteps = 8,
		clockworkGlide = 0.25,
		clockworkStrobe = true,
		alternateEvery = 1,
		alternateWidth = 0.5,
		alternateFlashes = true,
		gapShare = 0.3,
		gapEvery = 8,
		barfillEdge = 0.1,
		eclipseWidth = 0.05,
		eclipseDrift = 0.1,
		rippleSpeed = 1,
		rippleWidth = 0.1,
		impactPeriods = 1,
		impactDelay = 0.5,
		impactDecay = 0.5,
		sparkleDensity = 0.3,
		emberEvery = 4,
		emberStagger = 0.5,
		emberAttack = 0.1,
		emberDecay = 1,
		lockPhase = nil,
		holdAnchor = 8,
		holdBeats = 4,
		washAccentEnergy = 0.7,
	}
end

-- the cue: beats 16 to 48 at 120 BPM
local CUE_START, CUE_END, BEAT_SECONDS = 16, 48, 0.5

local function context(): RoomContext
	return {
		songTime = 0,
		beat = 0,
		beatSeconds = BEAT_SECONDS,
		cueStartBeat = CUE_START,
		cueEndBeat = CUE_END,
		variation = 0.2,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 0.5,
		reduceMotion = false,
		flashMaxRate = 3,
	}
end

local function at(ctx: RoomContext, beat: number): RoomContext
	ctx.beat = beat
	ctx.songTime = beat * BEAT_SECONDS
	return ctx
end

local function beatTime(beat: number): number
	return beat * BEAT_SECONDS
end

local function rig(): ArchRig
	local made = ArchFields.new(domains())
	if not made.ok then
		error("the test rig is invalid")
	end
	return made.value
end

local ALL_FIELDS: { ArchField } = {
	FIELD.BreathingHalo,
	FIELD.LunarDrift,
	FIELD.CounterRotation,
	FIELD.Aurora,
	FIELD.Clockwork,
	FIELD.Alternate,
	FIELD.BrokenOrbit,
	FIELD.Barfill,
	FIELD.Eclipse,
	FIELD.RadialRipple,
	FIELD.ConcentricImpact,
	FIELD.FallingEmbers,
	FIELD.PhaseLock,
	FIELD.HoldRelease,
}

local function row(field: ArchField): ArchRow
	return { field = field, intensity = 0.6, periodBeats = 8 }
end

local function frameOf(r: ArchRig, id: string): ArchFrame
	for _, frame in ArchFields.frames(r) do
		if frame.domainId == id then
			return frame
		end
	end
	error("no frame " .. id)
end

-- every level of every frame, in order
local function snapshot(r: ArchRig): { number }
	local out = {}
	for _, frame in ArchFields.frames(r) do
		for i = 1, #frame.levels do
			table.insert(out, frame.levels[i])
			table.insert(out, frame.accentShares[i])
		end
	end
	return out
end

local function eachLevel(r: ArchRig, fn: (level: number, share: number, id: string, index: number) -> ())
	for _, frame in ArchFields.frames(r) do
		for i = 1, #frame.levels do
			fn(frame.levels[i], frame.accentShares[i], frame.domainId, i)
		end
	end
end

-- the beats the field tests sample: before, across and after the cue, off the grid
local SAMPLE_BEATS: { number } = {}
for k = 0, 220 do
	table.insert(SAMPLE_BEATS, CUE_START - 2 + k * 0.17)
end

test("new rejects invalid domains", function()
	local cases: { (d: { ArchDomain }) -> () } = {
		function(d)
			d[2].id = OUTER
		end,
		function(d)
			d[1].sampleCount = 0
		end,
		function(d)
			d[1].sampleCount = 1.5
		end,
		function(d)
			d[1].origin = 1
		end,
		function(d)
			d[1].origin = -0.1
		end,
		function(d)
			d[1].direction = 0
		end,
		function(d)
			d[1].radius = 1.2
		end,
	}
	for i, mutate in cases do
		local d = domains()
		mutate(d)
		local made = ArchFields.new(d)
		check(not made.ok, "case " .. i .. " accepted")
		if not made.ok then
			check(made.reason == ShowNames.Reason.InvalidInput, "case " .. i .. " reason " .. made.reason)
		end
	end
end)

test("layout: ring u from origin and direction, path u (i-1)/(n-1), a single sample at 0.5", function()
	local r = rig()
	local outer = r.slots[1]
	check(math.abs(outer.u[1] - 0.25) < EPS, "outer sample 1")
	check(math.abs(outer.u[2] - (0.25 - 1 / 32)) < EPS, "outer runs backwards")
	check(math.abs(r.slots[2].u[24] - 23 / 24) < EPS, "inner last sample")
	for i = 1, 8 do
		check(math.abs(r.slots[3].u[i] - (i - 1) / 7) < EPS, "strip sample " .. i)
	end
	check(math.abs(r.slots[4].u[1] - 0.5) < EPS, "the single sample")
	check(r.slots[2].rank == 1 and r.slots[3].rank == 2 and r.slots[1].rank == 3, "radius ranks")
	check(r.slots[2].sense == -r.slots[1].sense, "neighbouring rings turn opposite")
end)

test("checkParams accepts the test params and rejects out-of-range ones", function()
	check(ArchFields.checkParams(params()).ok, "test params rejected")
	local cases: { (p: ArchParams) -> () } = {
		function(p)
			p.floor = 1.5
		end,
		function(p)
			p.calmShare = 0
		end,
		function(p)
			p.lobeWidth = 0
		end,
		function(p)
			p.auroraLobes = 2.5
		end,
		function(p)
			p.clockworkGlide = 0
		end,
		function(p)
			p.alternateWidth = 2
		end,
		function(p)
			p.fadeBeats = -1
		end,
		function(p)
			p.emberDecay = 0 / 0
		end,
	}
	for i, mutate in cases do
		local p = params()
		mutate(p)
		check(not ArchFields.checkParams(p).ok, "case " .. i .. " accepted")
	end
end)

test("every field: levels in [floor, intensity], shares in [0, 1], all 1 under allAccent", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local r, ctx, ro = rig(), context(), row(field)
		for _, beat in SAMPLE_BEATS do
			for _, allAccent in { false, true } do
				ctx.allAccent = allAccent
				check(ArchFields.evaluate(r, ro, at(ctx, beat), p), field .. " rejected")
				eachLevel(r, function(level, share, id, i)
					local where = string.format("%s %s[%d] at %.2f", field, id, i, beat)
					check(level >= p.floor - EPS and level <= ro.intensity + EPS, where .. " level " .. level)
					check(share >= 0 and share <= 1, where .. " share " .. share)
					check(not allAccent or share == 1, where .. " share under allAccent")
				end)
			end
		end
	end
end)

test("every field is deterministic and seekable", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local walked, ctx, ro = rig(), context(), row(field)
		local seeks: { [number]: { number } } = {}
		for _, beat in SAMPLE_BEATS do
			ArchFields.evaluate(walked, ro, at(ctx, beat), p)
			seeks[beat] = snapshot(walked)
		end
		local jumped = rig()
		for k = #SAMPLE_BEATS, 1, -3 do
			local beat = SAMPLE_BEATS[k]
			ArchFields.evaluate(jumped, ro, at(ctx, beat), p)
			local got = snapshot(jumped)
			for j, v in seeks[beat] do
				check(got[j] == v, string.format("%s differs at beat %.2f entry %d", field, beat, j))
			end
		end
	end
end)

test("every field changes within the cue", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local r, ctx, ro = rig(), context(), row(field)
		local lo, hi = math.huge, -math.huge
		for _, beat in SAMPLE_BEATS do
			ArchFields.evaluate(r, ro, at(ctx, beat), p)
			eachLevel(r, function(level)
				lo = math.min(lo, level)
				hi = math.max(hi, level)
			end)
		end
		check(hi - lo > 0.05, field .. " never changes")
	end
end)

test("ring wrap continuity: neighbours, the last and first sample included, differ by the lobe's slope", function()
	local p = params()
	local lobeFields: { ArchField } = { FIELD.CounterRotation, FIELD.LunarDrift, FIELD.Clockwork, FIELD.PhaseLock }
	-- the steepest slope of a Gaussian lobe of width w is 1 / (w sqrt e)
	local slope = 1 / (math.min(p.lobeWidth, p.driftWidth) * math.sqrt(math.exp(1)))
	for _, field: ArchField in lobeFields do
		local r, ctx, ro = rig(), context(), row(field)
		for _, beat in SAMPLE_BEATS do
			ArchFields.evaluate(r, ro, at(ctx, beat), p)
			for d = 1, 2 do
				local slot, frame = r.slots[d], ArchFields.frames(r)[d]
				local n = slot.count
				for i = 1, n do
					local j = i % n + 1
					local gap = RoomMath.ringDistance(slot.u[i], slot.u[j])
					local bound = (ro.intensity - p.floor) * slope * gap + EPS
					check(math.abs(frame.levels[i] - frame.levels[j]) <= bound, field .. " jumps at " .. slot.id)
				end
			end
		end
	end
end)

-- the u of a ring frame's brightest sample
local function peakU(r: ArchRig, d: number): number
	local frame, best, bestU = ArchFields.frames(r)[d], -1, 0
	for i, level in frame.levels do
		if level > best then
			best, bestU = level, r.slots[d].u[i]
		end
	end
	return bestU
end

-- the signed shortest ring step from a to b
local function step(a: number, b: number): number
	local d = (b - a) % 1
	if d > 0.5 then
		d -= 1
	end
	return d
end

test("counter_rotation: the two rings turn in opposite senses round the ring", function()
	local r, ctx, ro, p = rig(), context(), row(FIELD.CounterRotation), params()
	ArchFields.evaluate(r, ro, at(ctx, 24), p)
	local outer0, inner0 = peakU(r, 1), peakU(r, 2)
	ArchFields.evaluate(r, ro, at(ctx, 25), p)
	local outer1, inner1 = peakU(r, 1), peakU(r, 2)
	local so, si = step(outer0, outer1), step(inner0, inner1)
	check(so ~= 0 and si ~= 0, "a ring stood still")
	check(so * si < 0, string.format("same sense: outer %.3f inner %.3f", so, si))
end)

test("barfill: every sample's level is non-decreasing through the cue", function()
	local p = params()
	p.fadeBeats = 0
	local r, ctx, ro = rig(), context(), row(FIELD.Barfill)
	local last: { number } = {}
	for k = 0, 320 do
		ArchFields.evaluate(r, ro, at(ctx, CUE_START + k * 0.1), p)
		local now = snapshot(r)
		for j = 1, #now, 2 do
			check(last[j] == nil or now[j] >= last[j] - EPS, "barfill fell at entry " .. j)
		end
		last = now
	end
	check(math.abs(frameOf(r, STRIP).levels[8] - 0.6) < EPS, "the path's end isn't full at the cue's end")
end)

test("alternate: the banks are the samples' index parity, switching each subdivision", function()
	local r, ctx, ro, p = rig(), context(), row(FIELD.Alternate), params()
	for k = 4, 7 do
		ArchFields.evaluate(r, ro, at(ctx, CUE_START + k + 0.25), p)
		for _, frame in ArchFields.frames(r) do
			for i, level in frame.levels do
				local lit = (i - 1) % 2 == k % 2
				check(lit == (level > p.floor + EPS), string.format("%s[%d] in subdivision %d", frame.domainId, i, k))
			end
		end
	end
end)

test("fades: every field sits at the floor at and outside the cue's edges", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local r, ctx, ro = rig(), context(), row(field)
		for _, beat in { CUE_START - 1, CUE_END, CUE_END + 1 } do
			ArchFields.evaluate(r, ro, at(ctx, beat), p)
			eachLevel(r, function(level)
				check(math.abs(level - p.floor) < EPS, field .. " off the floor at " .. beat)
			end)
		end
		if field ~= FIELD.ConcentricImpact then
			ArchFields.evaluate(r, ro, at(ctx, CUE_START), p)
			eachLevel(r, function(level)
				check(math.abs(level - p.floor) < EPS, field .. " off the floor at the cue's start")
			end)
		end
	end
end)

test("concentric_impact: the cue's start fires, outward by radius", function()
	local r, ctx, ro, p = rig(), context(), row(FIELD.ConcentricImpact), params()
	ArchFields.evaluate(r, ro, at(ctx, CUE_START + 0.2), p)
	local inner, outer = frameOf(r, INNER).levels[1], frameOf(r, OUTER).levels[1]
	check(inner > p.floor + 0.1, "no impact on the inner ring")
	check(outer == p.floor, "the outer ring lit before the impact reached it")
	ArchFields.evaluate(r, ro, at(ctx, CUE_START + 0.45), p)
	check(frameOf(r, OUTER).levels[1] > p.floor + 0.1, "the impact never reached the outer ring")
	check(frameOf(r, OUTER).accentShares[1] < p.accentShare, "the impact's peak isn't white")
end)

test("reduce motion: no impact above the floor and no strobe", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local r, ctx, ro = rig(), context(), row(field)
		ctx.reduceMotion = true
		for _, beat in SAMPLE_BEATS do
			ArchFields.evaluate(r, ro, at(ctx, beat), p)
			if field == FIELD.ConcentricImpact or field == FIELD.Alternate then
				eachLevel(r, function(level)
					check(level == p.floor, field .. " above the floor at " .. beat)
				end)
			end
			check(ArchFields.strobe(ro, ctx, p) == 0, field .. " strobes under reduce motion")
		end
	end
end)

test("a rejected onset holds the impact at the floor; the gate sees the onsets' times", function()
	local p = params()
	for _, field: ArchField in { FIELD.ConcentricImpact, FIELD.Alternate } do
		local list: { Onset } = {}
		ArchFields.onsets(row(field), p, CUE_START, CUE_END, beatTime, list)
		local r, ctx, ro = rig(), context(), row(field)
		local function reject(time: number): boolean
			local known = false
			for _, onset in list do
				known = known or math.abs(time - onset.time) < EPS
			end
			check(known, field .. " asked about a time not in its onsets: " .. time)
			return false
		end
		for _, beat in SAMPLE_BEATS do
			ArchFields.evaluate(r, ro, at(ctx, beat), p, reject)
			eachLevel(r, function(level)
				check(level == p.floor, field .. " lit by a rejected onset at " .. beat)
			end)
			check(ArchFields.strobe(ro, ctx, p, reject) == 0, field .. " strobes on a rejected onset")
		end
	end
end)

test("onsets: stable ids inside the cue, only for flashing fields, naming the domains given", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local a, b = {}, {}
		local na = ArchFields.onsets(row(field), p, CUE_START, CUE_END, beatTime, a)
		local nb = ArchFields.onsets(row(field), p, CUE_START, CUE_END, beatTime, b)
		check(na == nb and na == #a, field .. " counts differ")
		local seen: { [string]: boolean } = {}
		for i, onset in a do
			check(onset.id == b[i].id and onset.time == b[i].time, field .. " ids unstable")
			check(seen[onset.id] == nil, field .. " repeats an id")
			seen[onset.id] = true
			check(
				onset.time >= beatTime(CUE_START) and onset.time < beatTime(CUE_END),
				field .. " onset outside the cue"
			)
		end
		local flashes = field == FIELD.ConcentricImpact or field == FIELD.Alternate or field == FIELD.Clockwork
		check(flashes == (na > 0), field .. " onsets " .. na)
	end
	check(
		ArchFields.onsets(row(FIELD.ConcentricImpact), p, CUE_START, CUE_END, beatTime, {}) == 4,
		"one impact a period"
	)
	local named: { Onset } = {}
	local ids = { "ring_a", "ring_b" }
	ArchFields.onsets(row(FIELD.ConcentricImpact), p, CUE_START, CUE_END, beatTime, named, ids)
	check(#named > 0, "no impact onsets")
	for _, onset in named do
		check(onset.emitters == ids, "an onset doesn't name the domains it was given")
	end
	p.strobe = false
	check(ArchFields.onsets(row(FIELD.Clockwork), p, CUE_START, CUE_END, beatTime, {}) == 0, "clockwork without strobe")
end)

test("strobe: the field's intensity on an accepted onset, 0 between and for other fields", function()
	local p, ctx = params(), context()
	check(ArchFields.strobe(row(FIELD.ConcentricImpact), at(ctx, CUE_START + 0.1), p) == 0.6, "no impact strobe")
	check(ArchFields.strobe(row(FIELD.ConcentricImpact), at(ctx, CUE_START + 1), p) == 0, "strobe between impacts")
	check(ArchFields.strobe(row(FIELD.Clockwork), at(ctx, CUE_START + 1.1), p) == 0.6, "no clockwork step strobe")
	check(ArchFields.strobe(row(FIELD.Aurora), at(ctx, CUE_START + 0.1), p) == 0, "aurora strobes")
	check(ArchFields.strobe(row(FIELD.ConcentricImpact), at(ctx, CUE_END + 0.1), p) == 0, "strobe after the cue")
	p.strobe = false
	check(ArchFields.strobe(row(FIELD.ConcentricImpact), at(ctx, CUE_START + 0.1), p) == 0, "strobe while disabled")
end)

test("wash: role and mix in range, steady within a phrase", function()
	local p, ctx = params(), context()
	local out: RoomTypes.WashSample = { role = ROLE.Base, mix = 0 }
	local ro = row(FIELD.Aurora)
	check(ArchFields.wash(ro, at(ctx, CUE_START), p, out), "wash rejected")
	local role, mix = out.role, out.mix
	check(role == ROLE.Base and mix >= 0 and mix <= 1, "base wash")
	for k = 0, 15 do
		ArchFields.wash(ro, at(ctx, CUE_START + k + 0.37), p, out)
		check(out.role == role and out.mix == mix, "the wash moved within the phrase")
	end
	ctx.energy = 0.9
	ArchFields.wash(ro, ctx, p, out)
	check(out.role == ROLE.Accent, "no accent at high energy")
	ctx.energy, ctx.allAccent = 0.1, true
	ArchFields.wash(ro, ctx, p, out)
	check(out.role == ROLE.Accent, "no accent under allAccent")
	ctx.allAccent = false
	ArchFields.wash({ field = FIELD.Eclipse, intensity = 0.04, periodBeats = 16 }, ctx, p, out)
	check(out.role == ROLE.Ambient, "no ambient at the floor")
end)

test("eclipse lights one domain; radial_ripple is uniform round each domain", function()
	local p = params()
	local r, ctx = rig(), context()
	ArchFields.evaluate(r, row(FIELD.Eclipse), at(ctx, 30), p)
	local lit: { [string]: boolean } = {}
	local count = 0
	eachLevel(r, function(level, _, id)
		if level > p.floor + EPS and lit[id] == nil then
			lit[id] = true
			count += 1
		end
	end)
	check(count == 1, "eclipse lit " .. count .. " domains")
	ArchFields.evaluate(r, row(FIELD.RadialRipple), at(ctx, 30), p)
	for _, frame in ArchFields.frames(r) do
		for _, level in frame.levels do
			check(level == frame.levels[1], "ripple varies round " .. frame.domainId)
		end
	end
end)

test("hold_release freezes at its anchor and resumes without a jump", function()
	local r, ctx, ro, p = rig(), context(), row(FIELD.HoldRelease), params()
	local anchor, release = CUE_START + p.holdAnchor, CUE_START + p.holdAnchor + p.holdBeats
	ArchFields.evaluate(r, ro, at(ctx, anchor + 0.5), p)
	local held = snapshot(r)
	ArchFields.evaluate(r, ro, at(ctx, release - 0.5), p)
	local still = snapshot(r)
	for j, v in held do
		check(math.abs(still[j] - v) < EPS, "moved during the hold")
	end
	ArchFields.evaluate(r, ro, at(ctx, release - 1e-6), p)
	local before = snapshot(r)
	ArchFields.evaluate(r, ro, at(ctx, release + 1e-6), p)
	local after = snapshot(r)
	for j, v in before do
		check(math.abs(after[j] - v) < 1e-3, "jumped at the release")
	end
end)

test("phase_lock follows the formation's phase when given", function()
	local r, ctx, ro, p = rig(), context(), row(FIELD.PhaseLock), params()
	p.lockPhase = 0.1
	ArchFields.evaluate(r, ro, at(ctx, 20), p)
	local a = snapshot(r)
	ArchFields.evaluate(r, ro, at(ctx, 30), p)
	local b = snapshot(r)
	for j, v in a do
		check(b[j] == v, "a locked phase moved with the beat")
	end
	p.lockPhase = 0.35
	ArchFields.evaluate(r, ro, at(ctx, 30), p)
	local moved = false
	for j, v in snapshot(r) do
		moved = moved or v ~= b[j]
	end
	check(moved, "the lobe ignored the formation's phase")
end)

test("an invalid row returns false and clears the frames", function()
	local r, ctx, p = rig(), context(), params()
	ArchFields.evaluate(r, row(FIELD.Aurora), at(ctx, 30), p)
	check(not ArchFields.evaluate(r, { field = FIELD.Aurora, intensity = 2, periodBeats = 8 }, ctx, p), "accepted")
	check(not ArchFields.evaluate(r, { field = FIELD.Aurora, intensity = 0.5, periodBeats = 0 }, ctx, p), "accepted")
	eachLevel(r, function(level, share)
		check(level == 0 and share == 0, "frames not cleared")
	end)
end)

test("no per-frame allocation: the same frame tables and a flat heap (gcinfo)", function()
	local p = params()
	for _, field: ArchField in ALL_FIELDS do
		local r, ctx, ro = rig(), context(), row(field)
		local frames = ArchFields.frames(r)
		local first = frames[1].levels
		ArchFields.evaluate(r, ro, at(ctx, CUE_START + 1), p, function(): boolean
			return true
		end)
		local gate = function(): boolean
			return true
		end
		local before = gcinfo()
		for k = 1, 200 do
			ArchFields.evaluate(r, ro, at(ctx, CUE_START + 1 + k * 0.004), p, gate)
			ArchFields.strobe(ro, ctx, p, gate)
		end
		local after = gcinfo()
		check(after == before, string.format("%s allocated %.3f KB over 200 frames", field, after - before))
		check(ArchFields.frames(r) == frames and frames[1].levels == first, field .. " replaced a frame table")
	end
end)

test("two rigs from different inputs evaluate independently when interleaved", function()
	local other: { ArchDomain } = {
		{ id = STRIP, topology = PATH, sampleCount = 5, origin = 0, direction = 1, radius = 0.1 },
		{ id = OUTER, topology = RING, sampleCount = 12, origin = 0.5, direction = 1, radius = 0.9 },
	}
	local p, q = params(), params()
	q.gapEvery, q.emberEvery, q.floor = 2, 3, 0.1
	for _, field: ArchField in ALL_FIELDS do
		local function fresh(d: { ArchDomain }): ArchRig
			local made = ArchFields.new(d)
			if not made.ok then
				error("rig rejected")
			end
			return made.value
		end
		local a, b = fresh(domains()), fresh(other)
		local ca, cb = context(), context()
		cb.variation, cb.cueStartBeat = 0.7, CUE_START + 3
		local alone: { { number } } = {}
		local solo = fresh(other)
		for k, beat in SAMPLE_BEATS do
			ArchFields.evaluate(solo, row(field), at(cb, beat + 0.5), q)
			alone[k] = snapshot(solo)
		end
		local soloA = fresh(domains())
		for k, beat in SAMPLE_BEATS do
			ArchFields.evaluate(a, row(field), at(ca, beat), p)
			ArchFields.evaluate(b, row(field), at(cb, beat + 0.5), q)
			ArchFields.evaluate(soloA, row(field), ca, p)
			local got, want = snapshot(a), snapshot(soloA)
			for j, v in want do
				check(got[j] == v, field .. " rig A disturbed at " .. beat)
			end
			for j, v in alone[k] do
				check(snapshot(b)[j] == v, field .. " rig B disturbed at " .. beat)
			end
		end
	end
end)

test("the module and its looks are frozen", function()
	check(table.isfrozen(ArchFields), "ArchFields not frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " architecture field test(s) failed: " .. table.concat(failed, "; "))
end
