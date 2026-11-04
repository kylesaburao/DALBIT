--!strict
-- Offline tests for the show core's tidal pattern (studio/club/client/Show/Tide.luau and TidalFamily.luau): TIDAL and
-- AFTERGLOW's heads rows (archive docs/12) run through the family on ECLIPSE's 12 heads and on the synthetic rig cut to
-- 1, 2 and 5 heads (fixtures/wavescenes.luau). The checks: two compiles give the same intents in any evaluation
-- order; the emitted joint rates stay within the caps times the speed share outside PathRate's singular cone, a slow
-- head's wave shrunk and flagged Downgraded exactly when lowered, Unreachable frames nil; the tide's own properties
-- (the slots spread along the zone's long axis, the beam on the wave's target, the wave travelling in the cue's keyed
-- direction, the slow swell, the travel reversing at every keyed interval with position and rate continuous, a cue of
-- one interval never reversing inside); every Aim head aimed whatever the count; and the tide's extras (two cycles, no
-- swell, a wider reversal window) shaping the wave as Tide's header says, out-of-range and foreign ones refused. Run
-- from the repo root:
--     luau studio/club/tests/show/tidal.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Aim = require("../../client/Show/Aim")
local PathRate = require("../../client/Show/PathRate")
local Patterns = require("../../client/Show/Patterns")
local Vec = require("../../client/Show/Vec")
local Tide = require("../../client/Show/Tide")
local TidalFamily = require("../../client/Show/TidalFamily")
local WaveScenes = require("./fixtures/wavescenes")
local SpecExtras = require("./fixtures/specextras")
local Rig = require("./rig")

type Fixture = ShowTypes.Fixture
type Vec3 = ShowTypes.Vec3
type SceneSpec = ShowTypes.SceneSpec
type CompiledCue = SceneTypes.CompiledCue
type Venue = WaveScenes.Venue
type TideFixture = Tide.TideFixture

local REASON = ShowNames.Reason
local EXTRA = ShowNames.Extra
local SCENE = ShowNames.SceneId
-- the scenes by id: the suite passes them as text (fixtures/wavescenes.luau)
local SCENES: { string } = { SCENE.Tidal, SCENE.Afterglow }
local runner = WaveScenes.runner()
local test = runner.test

-- the aim tolerance (brief 41: a forward aim within 1e-6 of the target direction)
local TOLERANCE = 1e-6
-- the renderer's frame, and how far a frame-difference ratio may pass 1 (the table is sampled, the frames finite)
local FRAME = 1 / 60
local RATE_SLACK = 0.05
-- caps shares: a slow head (its full wave can't fit) and a fast one (every wave fits)
local SLOW_SHARE = 0.02
local FAST_SHARE = 100
-- the test cue: two phrases, so a keyed interval of a phrase reverses once inside it
local CUE_BEATS = 64
local CUE_START = 32
-- variation keys searched for each keyed choice
local KEY_SEARCH = 64
-- a small step in beats for continuity checks, and the jump allowed across it
local EPSILON = 1e-4
local CONTINUITY = 1e-3
-- a non-default tide: two wave cycles, no swell (its floor full), reversals turning over a quarter of the interval
local SHAPED_CYCLES = 2
local SHAPED_SWELL_FLOOR = 1
local SHAPED_REVERSAL = 1 / 4
-- how far the shaped tide's aims must differ from the row's, summed over the sampled frames (radians)
local SHAPED_DIFFERENCE = 1e-3

local function venues(): { Venue }
	return { WaveScenes.eclipse(), WaveScenes.synthetic(1), WaveScenes.synthetic(2), WaveScenes.synthetic(5) }
end

local function near(a: number, b: number, what: string, tolerance: number?)
	local tol = if tolerance ~= nil then tolerance else TOLERANCE
	if not (math.abs(a - b) <= tol) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function compiled(scene: string, venue: Venue, key: string, motionScale: number): CompiledCue
	local spec = WaveScenes.spec(scene, venue.zoneId)
	assert(TidalFamily.valid(spec, venue.zones), "spec valid")
	local context = WaveScenes.context(scene, spec, venue, WaveScenes.map(Rig.BPM))
	local cue = WaveScenes.cue(scene, CUE_START, CUE_START + CUE_BEATS, key)
	return TidalFamily.prepare(context).compile(cue, motionScale)
end

-- the first variation key whose keyed choice satisfies want
local function keyWhere(want: (direction: number, reversalBeats: number) -> boolean, periodBeats: number): string
	for i = 1, KEY_SEARCH do
		local key = string.format("tide-%d", i)
		local direction, reversal = Tide.variation(key, periodBeats)
		if want(direction, reversal) then
			return key
		end
	end
	error("no key found")
end

-- the prepared tide of each Aim fixture of a venue, by manifest index
local function preparedOf(scene: string, venue: Venue, share: number): ({ [number]: TideFixture }, SceneSpec)
	local slowed = WaveScenes.slowed(venue, share)
	local spec = WaveScenes.spec(scene, slowed.zoneId)
	local context = WaveScenes.context(scene, spec, slowed, WaveScenes.map(Rig.BPM))
	local out: { [number]: TideFixture } = {}
	for i, f in slowed.fixtures do
		if context.aims[i] then
			out[i] =
				Tide.prepare(f, context.rests[i], context.grouped.slots[i].u, spec, context.zone, context.shortestBeat)
		end
	end
	return out, spec
end

test("two compiles give the same intents in any evaluation order", function()
	for _, venue in venues() do
		for _, scene in SCENES do
			local a = compiled(scene, venue, "det", 1)
			local b = compiled(scene, venue, "det", 1)
			local beats = { 40, 33.25, 90, 60.5, 32, 95.9 }
			local first: { [string]: string } = {}
			for _, beat in beats do
				for i = 1, #venue.fixtures do
					local pan, tilt, speed, reason = a.aim(i, 0, beat, 1)
					first[string.format("%d@%s", i, tostring(beat))] =
						string.format("%s %s %s %s", tostring(pan), tostring(tilt), tostring(speed), tostring(reason))
				end
			end
			for k = #beats, 1, -1 do
				local beat = beats[k]
				for i = #venue.fixtures, 1, -1 do
					local pan, tilt, speed, reason = b.aim(i, 0, beat, 1)
					local got =
						string.format("%s %s %s %s", tostring(pan), tostring(tilt), tostring(speed), tostring(reason))
					assert(
						got == first[string.format("%d@%s", i, tostring(beat))],
						venue.name .. " " .. scene .. " fixture " .. i .. " differs"
					)
				end
			end
		end
	end
end)

-- one fixture's emitted path over the cue at the shortest beat, sampled at the renderer's frame: the worst wrapped
-- rate ratio against the caps times the speed outside the singular cone, and how many frames were flagged
local function rates(prepared: TideFixture, cue: Tide.TideCue, motionScale: number): (number, number)
	local beatSeconds = 60 / Rig.BPM
	local limits = prepared.fixture.limits :: ShowTypes.Limits
	local worst, flagged = 0, 0
	local previousPan: number?, previousTilt: number? = nil, nil
	for i = 0, math.ceil(CUE_BEATS * beatSeconds / FRAME) do
		local beat = CUE_START + i * FRAME / beatSeconds
		local pan, tilt, speed, reason = Tide.aim(prepared, cue, beat, motionScale)
		local factor, lowered = Tide.amplitudeFactor(prepared, motionScale)
		assert(factor <= motionScale, "factor within the comfort scale")
		if pan == nil or tilt == nil then
			assert(pan == nil and tilt == nil and reason == REASON.Unreachable, "an unreachable frame is nil")
		else
			assert(lowered == (reason == REASON.Downgraded), "flagged exactly when shrunk")
		end
		flagged += if lowered then 1 else 0
		if pan ~= nil and tilt ~= nil and previousPan ~= nil and previousTilt ~= nil then
			local cone = PathRate.SINGULAR_COSINE
			if math.abs(math.cos(tilt)) >= cone and math.abs(math.cos(previousTilt)) >= cone then
				local panRate = math.abs(Aim.wrapAngle(pan - previousPan)) / FRAME
				local tiltRate = math.abs(tilt - previousTilt) / FRAME
				worst =
					math.max(worst, panRate / (limits.panVelocity * speed), tiltRate / (limits.tiltVelocity * speed))
			end
		end
		previousPan, previousTilt = pan, tilt
	end
	return worst, flagged
end

test("the wave stays within the caps times the speed share; a slow head's wave shrunk and flagged", function()
	local shrunk = 0
	for _, venue in venues() do
		for _, scene in SCENES do
			for _, share in { 1, SLOW_SHARE } do
				local prepared, spec = preparedOf(scene, venue, share)
				for _, motionScale in { 1, Rig.CALM } do
					local cue = Tide.compile(CUE_START, "limits", spec.periodBeats)
					local worstAll = 0
					for _, p in prepared do
						local worst, flagged = rates(p, cue, motionScale)
						worstAll = math.max(worstAll, worst)
						shrunk += flagged
					end
					print(
						string.format(
							"      %s %s caps x %.2f motion %.2f: worst %.3f x cap",
							venue.name,
							scene,
							share,
							motionScale,
							worstAll
						)
					)
					assert(worstAll <= 1 + RATE_SLACK, string.format("over the caps: %.3f", worstAll))
				end
			end
			local fast = preparedOf(scene, venue, FAST_SHARE)
			for _, p in fast do
				local _, lowered = Tide.amplitudeFactor(p, 1)
				assert(not lowered, venue.name .. " flagged with caps to spare")
			end
		end
	end
	assert(shrunk > 0, "some wave shrunk")
end)

test("the slots spread along the zone's long axis and each beam is on its wave's target", function()
	for _, venue in venues() do
		local prepared, spec = preparedOf(SCENE.Tidal, venue, FAST_SHARE)
		local zone = venue.zones[venue.zoneId]
		local c, h = zone.center, zone.halfExtents
		local alongX = h.x >= h.z
		local long = (if alongX then h.x else h.z) * spec.spreadShare
		local cue = Tide.compile(CUE_START, "aim", spec.periodBeats)
		for _, p in prepared do
			local along = if alongX then p.place.x - c.x else p.place.z - c.z
			near(along, long * (2 * p.u - 1), "slot place")
			near(p.place.y, c.y - h.y, "on the floor")
			for _, beat in { 33, 47.5, 70 } do
				local pan, tilt = Tide.aim(p, cue, beat, 1)
				if pan ~= nil and tilt ~= nil then
					local across = Tide.offset(p, cue, beat, 1)
					local target: Vec3 = if alongX
						then Vec.new(p.place.x, p.place.y, p.place.z + across)
						else Vec.new(p.place.x + across, p.place.y, p.place.z)
					local beam = Aim.toWorld(p.fixture.rotation, Aim.direction(pan, tilt))
					local want = Vec.unit(Vec.sub(target, p.fixture.position)) :: Vec3
					near(Vec.norm(Vec.sub(beam, want)), 0, venue.name .. " beam on target")
				end
			end
		end
	end
end)

test("the wave travels across the slots in the cue's keyed direction", function()
	local venue = WaveScenes.synthetic(1)
	local spec = WaveScenes.spec(SCENE.Tidal, venue.zoneId)
	local p = spec.periodBeats
	local f = venue.fixtures[1]
	local rest = f.rest :: ShowTypes.RestPose
	local zone = venue.zones[venue.zoneId]
	for _, d in { 1, -1 } do
		local key = keyWhere(function(direction: number, _r: number): boolean
			return direction == d
		end, p)
		local cue = Tide.compile(0, key, p)
		-- a crest at slot u at beat b sits at u + d delta / (P CYCLES) at beat b + delta (inside a forward run)
		local delta = 2
		local u0 = 0.2
		local at = Tide.prepare(f, rest, u0, spec, zone, 1)
		local later = Tide.prepare(f, rest, u0 + d * delta / (p * Tide.CYCLES), spec, zone, 1)
		local beat = 3
		local now = Patterns.travelingWave(at.u, d * Tide.travel(beat, cue.reversalBeats), p, Tide.CYCLES)
		local ahead = Patterns.travelingWave(later.u, d * Tide.travel(beat + delta, cue.reversalBeats), p, Tide.CYCLES)
		near(ahead, now, "the crest moved with direction " .. d)
		assert(math.abs(Tide.offset(at, cue, beat, 1)) <= at.amplitude + TOLERANCE, "within the amplitude")
	end
end)

test("the swell starts at its floor and is full after a period", function()
	local p = 32
	near(Tide.swell(0, p), Tide.SWELL_FLOOR, "floor at the cue start")
	near(Tide.swell(Tide.SWELL_PERIODS * p / 2, p), 1, "full")
	local previous = Tide.swell(0, p)
	for i = 1, 64 do
		local s = i * Tide.SWELL_PERIODS * p / 2 / 64
		local a = Tide.swell(s, p)
		assert(a >= previous - TOLERANCE, "rising to full")
		previous = a
	end
end)

test("the tide reverses at every keyed interval, continuous in position and rate", function()
	local p = 32
	local seen: { [number]: boolean } = {}
	for i = 1, KEY_SEARCH do
		local _, r = Tide.variation(string.format("tide-%d", i), p)
		seen[r] = true
	end
	assert(seen[p] and seen[p / 2], "both intervals keyed")
	for _, r in { p, p / 2 } do
		local h = r * Tide.REVERSAL_SHARE
		for mark = 1, 3 do
			local m = mark * r
			local sign = if mark % 2 == 1 then 1 else -1
			-- forward before the window, backward after it (or back again at an even mark)
			near((Tide.travel(m - h - EPSILON, r) - Tide.travel(m - h - 2 * EPSILON, r)) / EPSILON, sign, "rate before")
			near((Tide.travel(m + h + 2 * EPSILON, r) - Tide.travel(m + h + EPSILON, r)) / EPSILON, -sign, "rate after")
			near(Tide.travel(m + h, r), Tide.travel(m - h, r), "the window nets no travel")
			for _, edge in { m - h, m, m + h } do
				near(Tide.travel(edge + EPSILON, r), Tide.travel(edge - EPSILON, r), "position continuous", CONTINUITY)
				local rateIn = (Tide.travel(edge, r) - Tide.travel(edge - EPSILON, r)) / EPSILON
				local rateOut = (Tide.travel(edge + EPSILON, r) - Tide.travel(edge, r)) / EPSILON
				near(rateOut, rateIn, "rate continuous", CONTINUITY)
				assert(math.abs(rateIn) <= 1 + CONTINUITY, "the rate never passes 1")
			end
		end
	end
	-- a cue of one phrase keyed to the phrase interval only ever runs forward
	local previous = Tide.travel(0, p)
	for i = 1, 320 do
		local now = Tide.travel(i * (p - p * Tide.REVERSAL_SHARE) / 320, p)
		assert(now > previous, "forward through the phrase")
		previous = now
	end
	-- the emitted target is continuous through a reversal
	local venue = WaveScenes.synthetic(2)
	local prepared, spec = preparedOf(SCENE.Tidal, venue, FAST_SHARE)
	local key = keyWhere(function(_d: number, rr: number): boolean
		return rr == spec.periodBeats / 2
	end, spec.periodBeats)
	local cue = Tide.compile(0, key, spec.periodBeats)
	for _, pf in prepared do
		local m = cue.reversalBeats
		near(
			Tide.offset(pf, cue, m + EPSILON, 1),
			Tide.offset(pf, cue, m - EPSILON, 1),
			"offset continuous",
			CONTINUITY
		)
	end
end)

test("comfort shrinks the wave, never the phase", function()
	local venue = WaveScenes.eclipse()
	local prepared, spec = preparedOf(SCENE.Tidal, venue, FAST_SHARE)
	local cue = Tide.compile(0, "comfort", spec.periodBeats)
	for _, p in prepared do
		local fullFactor = Tide.amplitudeFactor(p, 1)
		local calmFactor = Tide.amplitudeFactor(p, Rig.CALM)
		for _, beat in { 5, 17.5, 29 } do
			local full = Tide.offset(p, cue, beat, fullFactor)
			local calm = Tide.offset(p, cue, beat, calmFactor)
			near(calm, full * Rig.CALM, "the calm wave is the full one scaled")
		end
	end
end)

test("every Aim head is aimed at any count, an odd one and a single head included", function()
	for _, venue in venues() do
		for _, scene in SCENES do
			for _, motionScale in { 1, Rig.CALM } do
				local cue = compiled(scene, venue, "count", motionScale)
				for i = 1, #venue.fixtures do
					for _, beat in { 32, 50, 80 } do
						local pan, tilt, _, reason = cue.aim(i, 0, beat, motionScale)
						assert(reason ~= REASON.MissingCapability, venue.name .. " head " .. i .. " unaimed")
						if pan == nil or tilt == nil then
							assert(reason == REASON.Unreachable, "only unreachable frames are nil")
						end
					end
				end
			end
		end
	end
end)

test("the tide's extras shape the wave; out-of-range or foreign ones are refused", function()
	local venue = WaveScenes.synthetic(5)
	local base = WaveScenes.spec(SCENE.Tidal, venue.zoneId)
	local shaped = SpecExtras.with(base, {
		[EXTRA.TideCycles] = SHAPED_CYCLES,
		[EXTRA.TideSwellFloor] = SHAPED_SWELL_FLOOR,
		[EXTRA.TideReversalShare] = SHAPED_REVERSAL,
	})
	assert(TidalFamily.valid(shaped, venue.zones), "the shaped spec is valid")
	local shape, defaults = Tide.shape(shaped), Tide.shape(base)
	near(defaults.cycles, Tide.CYCLES, "a missing key reads the default")
	near(shape.swellPeriods, Tide.SWELL_PERIODS, "an unset extra keeps its default")
	local p = base.periodBeats
	near(Tide.swell(0, p, shape), 1, "a full swell floor holds the wave full from the cue start")
	near(Tide.swell(0, p, defaults), Tide.SWELL_FLOOR, "the default swell starts at its floor")
	local h = p * SHAPED_REVERSAL
	near(Tide.travel(p, p, SHAPED_REVERSAL), p - h + 2 * h / math.pi, "the reversal turns over the shaped window")
	-- the offset is the full wave at the shaped cycles across the slots
	local slowed = WaveScenes.slowed(venue, FAST_SHARE)
	local context = WaveScenes.context(SCENE.Tidal, shaped, slowed, WaveScenes.map(Rig.BPM))
	local cue = Tide.compile(0, "shaped", p, shape)
	for i, f in slowed.fixtures do
		if context.aims[i] then
			local u = context.grouped.slots[i].u
			local fixture = Tide.prepare(f, context.rests[i], u, shaped, context.zone, context.shortestBeat)
			for _, beat in { 0, 3.5, 9, p } do
				local travel = cue.direction * Tide.travel(beat, cue.reversalBeats, SHAPED_REVERSAL)
				local wave = Patterns.travelingWave(u, travel, p, SHAPED_CYCLES)
				near(Tide.offset(fixture, cue, beat, 1), fixture.amplitude * wave, "the shaped offset")
			end
		end
	end
	-- through the family, the shaped tide aims differently from the row
	local function familyCue(spec: SceneSpec): CompiledCue
		local ctx = WaveScenes.context(SCENE.Tidal, spec, venue, WaveScenes.map(Rig.BPM))
		return TidalFamily.prepare(ctx).compile(WaveScenes.cue(SCENE.Tidal, CUE_START, CUE_START + CUE_BEATS, "x"), 1)
	end
	local a, b = familyCue(base), familyCue(shaped)
	local difference = 0
	for i = 1, #venue.fixtures do
		for _, beat in { 33, 40, 51 } do
			local panA = a.aim(i, 0, beat, 1)
			local panB = b.aim(i, 0, beat, 1)
			if panA ~= nil and panB ~= nil then
				difference += math.abs(panA - panB)
			end
		end
	end
	assert(difference > SHAPED_DIFFERENCE, "the extras change the motion")
	local refused: { { [string]: number } } = {
		{ [EXTRA.TideCycles] = 0 },
		{ [EXTRA.TideSwellFloor] = SHAPED_SWELL_FLOOR + SHAPED_REVERSAL },
		{ [EXTRA.TideSwellPeriods] = -1 },
		{ [EXTRA.TideReversalShare] = 0 },
		{ [EXTRA.TideReversalShare] = 2 * SHAPED_REVERSAL + SHAPED_REVERSAL },
		{ [EXTRA.TideCycles] = math.huge },
		{ [EXTRA.PendulumSlotLag] = SHAPED_REVERSAL },
	}
	for k, extras in refused do
		assert(not TidalFamily.valid(SpecExtras.with(base, extras), venue.zones), "refused case " .. k)
	end
end)

runner.finish()
