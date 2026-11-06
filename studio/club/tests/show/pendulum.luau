--!strict
-- Offline tests for the show core's pendulum pattern (studio/club/client/Show/Pendulum.luau and PendulumFamily.luau):
-- HYPNOSIS's heads row (archive docs/12) run through the family on ECLIPSE's 12 heads and on the synthetic rig cut to
-- 1, 2 and 5 heads (fixtures/wavescenes.luau). The checks: two compiles give the same intents in any evaluation
-- order; the swing fits docs/07's periodic bounds (Motion.sinusoidPeriod) and the emitted pan rate and acceleration
-- stay within the caps times the speed share, a slow head's swing shrunk and flagged Downgraded exactly when lowered;
-- the pendulum's own properties (p = p0 + A sin(psi + phi) about the centre aim on the floor centre, tilt held at a
-- reachable pose, opposed banks swinging +sin and -sin, a smooth reversal at rest, comfort scaling the swing); and
-- every Aim head aimed whatever the count; and the slot lag extra (none, half a cycle) setting the ripple, out-of-range
-- and foreign ones refused. Run from the repo root:
--     luau studio/club/tests/show/pendulum.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Aim = require("../../client/Show/Aim")
local Motion = require("../../client/Show/Motion")
local Vec = require("../../client/Show/Vec")
local Pendulum = require("../../client/Show/Pendulum")
local PendulumFamily = require("../../client/Show/PendulumFamily")
local WaveScenes = require("./fixtures/wavescenes")
local SpecExtras = require("./fixtures/specextras")
local Rig = require("./rig")

type Vec3 = ShowTypes.Vec3
type Limits = ShowTypes.Limits
type SceneSpec = ShowTypes.SceneSpec
type CompiledCue = SceneTypes.CompiledCue
type Venue = WaveScenes.Venue
type PendulumFixture = Pendulum.PendulumFixture

local REASON = ShowNames.Reason
local EXTRA = ShowNames.Extra
local SCENE = ShowNames.SceneId.Hypnosis
local runner = WaveScenes.runner()
local test = runner.test

-- the aim tolerance (brief 41: a forward aim within 1e-6 of the target direction)
local TOLERANCE = 1e-6
-- the renderer's frame, and how far a frame-difference ratio may pass 1 (the frames are finite differences)
local FRAME = 1 / 60
local RATE_SLACK = 0.01
-- caps shares: a slow head (its full swing can't fit) and a fast one (every swing fits)
local SLOW_SHARE = 0.02
local FAST_SHARE = 100
-- the test cue: one phrase
local CUE_BEATS = 32
local CUE_START = 32
-- a small step in beats for the turning point's rate
local EPSILON = 1e-4
-- a non-default lag across the slots: half a cycle
local SHAPED_LAG = 1 / 2

local function venues(): { Venue }
	return { WaveScenes.eclipse(), WaveScenes.synthetic(1), WaveScenes.synthetic(2), WaveScenes.synthetic(5) }
end

local function eq(a: unknown, b: unknown)
	if a ~= b then
		error(string.format("expected %s, got %s", tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string, tolerance: number?)
	local tol = if tolerance ~= nil then tolerance else TOLERANCE
	if not (math.abs(a - b) <= tol) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function compiled(venue: Venue, key: string, motionScale: number): CompiledCue
	local spec = WaveScenes.spec(SCENE, venue.zoneId)
	assert(PendulumFamily.valid(spec, venue.zones), "spec valid")
	local context = WaveScenes.context(SCENE, spec, venue, WaveScenes.map(Rig.BPM))
	local cue = WaveScenes.cue(SCENE, CUE_START, CUE_START + CUE_BEATS, key)
	return PendulumFamily.prepare(context).compile(cue, motionScale)
end

-- the prepared pendulum of each Aim fixture of a venue at caps times share, by manifest index, with its group
local function preparedOf(venue: Venue, share: number): ({ [number]: PendulumFixture }, SceneSpec, { [number]: number })
	local slowed = WaveScenes.slowed(venue, share)
	local spec = WaveScenes.spec(SCENE, slowed.zoneId)
	local context = WaveScenes.context(SCENE, spec, slowed, WaveScenes.map(Rig.BPM))
	local out: { [number]: PendulumFixture } = {}
	local groups: { [number]: number } = {}
	for i, f in slowed.fixtures do
		if context.aims[i] then
			local slot = context.grouped.slots[i]
			out[i] = Pendulum.prepare(f, context.rests[i], slot, spec, context.zone, context.shortestBeat)
			groups[i] = slot.group
		end
	end
	return out, spec, groups
end

test("two compiles give the same intents in any evaluation order", function()
	for _, venue in venues() do
		local a = compiled(venue, "det", 1)
		local b = compiled(venue, "det", 1)
		local beats = { 40, 33.25, 60.5, 32, 63.9 }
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
					venue.name .. " fixture " .. i .. " differs"
				)
			end
		end
	end
end)

test(
	"the swing fits the periodic bounds and the caps times the speed share; a slow head's shrunk and flagged",
	function()
		local beatSeconds = 60 / Rig.BPM
		local shrunk = 0
		for _, venue in venues() do
			for _, share in { 1, SLOW_SHARE } do
				local prepared, spec = preparedOf(venue, share)
				local period = spec.periodBeats * beatSeconds
				local cue = Pendulum.compile(CUE_START, "limits", spec.periodBeats)
				for _, motionScale in { 1, Rig.CALM } do
					local worstRate, worstAccel = 0, 0
					for _, p in prepared do
						local limits = p.fixture.limits :: Limits
						local a, lowered = Pendulum.amplitude(p, motionScale)
						assert(a <= p.wanted * motionScale + TOLERANCE, "never above the wanted swing")
						shrunk += if lowered then 1 else 0
						local needed = Motion.sinusoidPeriod(
							a,
							limits.panVelocity * motionScale,
							limits.panAcceleration,
							limits.jerk
						)
						assert(needed.ok and needed.value <= period * (1 + TOLERANCE), "the periodic bound holds")
						local pans: { number } = {}
						for i = 0, math.ceil(CUE_BEATS * beatSeconds / FRAME) do
							local beat = CUE_START + i * FRAME / beatSeconds
							local pan, tilt, speed, reason = Pendulum.aim(p, cue, beat, motionScale)
							assert(pan ~= nil and tilt ~= nil, "the swing is reachable")
							eq(speed, motionScale)
							assert(
								(reason == REASON.Downgraded) == (lowered or p.fallback),
								"flagged exactly when lowered"
							)
							table.insert(pans, pan)
							local n = #pans
							if n >= 2 then
								worstRate = math.max(
									worstRate,
									math.abs(pans[n] - pans[n - 1]) / FRAME / (limits.panVelocity * motionScale)
								)
							end
							if n >= 3 then
								local accel = math.abs(pans[n] - 2 * pans[n - 1] + pans[n - 2]) / (FRAME * FRAME)
								worstAccel = math.max(worstAccel, accel / limits.panAcceleration)
							end
						end
					end
					print(
						string.format(
							"      %s caps x %.2f motion %.2f: worst rate %.3f, acceleration %.3f x cap",
							venue.name,
							share,
							motionScale,
							worstRate,
							worstAccel
						)
					)
					assert(worstRate <= 1 + RATE_SLACK, string.format("rate over the caps: %.3f", worstRate))
					assert(worstAccel <= 1 + RATE_SLACK, string.format("acceleration over the caps: %.3f", worstAccel))
				end
			end
			local fast = preparedOf(venue, FAST_SHARE)
			for _, p in fast do
				local _, lowered = Pendulum.amplitude(p, 1)
				assert(not lowered, venue.name .. " flagged with caps to spare")
			end
		end
		assert(shrunk > 0, "some swing shrunk")
	end
)

test("each head swings in pan about its centre aim on the floor centre, tilt held", function()
	for _, venue in venues() do
		local prepared, spec = preparedOf(venue, FAST_SHARE)
		local zone = venue.zones[venue.zoneId]
		local c, h = zone.center, zone.halfExtents
		local floorCentre = Vec.new(c.x, c.y - h.y, c.z)
		local cue = Pendulum.compile(0, "shape", spec.periodBeats)
		for _, p in prepared do
			assert(not p.fallback, venue.name .. " centre reachable")
			local beam = Aim.toWorld(p.fixture.rotation, Aim.direction(p.centre.pan, p.centre.tilt))
			local want = Vec.unit(Vec.sub(floorCentre, p.fixture.position)) :: Vec3
			near(Vec.norm(Vec.sub(beam, want)), 0, venue.name .. " centre aim on the floor centre")
			local a = Pendulum.amplitude(p, 1)
			assert(a > 0, "a real swing")
			for _, beat in { 0, 3.3, 7.9, 12 } do
				local pan, tilt = Pendulum.aim(p, cue, beat, 1)
				assert(pan ~= nil and tilt ~= nil, "aimed")
				local phase = beat / spec.periodBeats + Pendulum.SLOT_LAG * p.u
				near(pan, p.centre.pan + p.side * cue.direction * a * math.sin(2 * math.pi * phase), "p0 + A sin")
				near(tilt, p.centre.tilt, "tilt held")
				local limits = p.fixture.limits :: Limits
				assert(tilt >= limits.tiltMin and tilt <= limits.tiltMax, "tilt bounded")
			end
		end
	end
end)

test("opposed banks swing +sin and -sin", function()
	local venue = WaveScenes.eclipse()
	local prepared, _, groups = preparedOf(venue, FAST_SHARE)
	local sides: { [number]: boolean } = {}
	for i, p in prepared do
		eq(p.side, if groups[i] % 2 == 1 then 1 else -1)
		sides[p.side] = true
	end
	assert(sides[1] and sides[-1], "both banks present")
	local one = preparedOf(WaveScenes.synthetic(1), FAST_SHARE)
	eq(one[1].side, 1)
end)

test("the swing reverses smoothly: at rest at each turn", function()
	local venue = WaveScenes.synthetic(2)
	local prepared, spec = preparedOf(venue, FAST_SHARE)
	local cue = Pendulum.compile(0, "turn", spec.periodBeats)
	for _, p in prepared do
		local a = Pendulum.amplitude(p, 1)
		-- the turns are where the phase is a quarter or three quarters of a cycle
		for _, quarter in { 0.25, 0.75 } do
			local beat = (quarter - Pendulum.SLOT_LAG * p.u) * spec.periodBeats
			local before = Pendulum.aim(p, cue, beat - EPSILON, 1) :: number
			local at = Pendulum.aim(p, cue, beat, 1) :: number
			local after = Pendulum.aim(p, cue, beat + EPSILON, 1) :: number
			near(math.abs(at - p.centre.pan), a, "at full swing")
			near((after - before) / (2 * EPSILON), 0, "at rest at the turn", 1e-6)
		end
	end
end)

test("comfort scales the swing and never raises it", function()
	for _, venue in venues() do
		local prepared = preparedOf(venue, FAST_SHARE)
		for _, p in prepared do
			local full = Pendulum.amplitude(p, 1)
			local calm = Pendulum.amplitude(p, Rig.CALM)
			near(calm, full * Rig.CALM, "the calm swing is the full one scaled")
		end
	end
end)

test("every Aim head is aimed at any count, an odd one and a single head included", function()
	for _, venue in venues() do
		for _, motionScale in { 1, Rig.CALM } do
			local cue = compiled(venue, "count", motionScale)
			for i = 1, #venue.fixtures do
				for _, beat in { 32, 41, 60 } do
					local pan, tilt, _, reason = cue.aim(i, 0, beat, motionScale)
					assert(reason ~= REASON.MissingCapability, venue.name .. " head " .. i .. " unaimed")
					assert(pan ~= nil and tilt ~= nil, venue.name .. " head " .. i .. " aimed")
				end
			end
		end
	end
end)

test("the slot lag extra sets the ripple across the slots; out-of-range ones are refused", function()
	local venue = WaveScenes.synthetic(5)
	local slowed = WaveScenes.slowed(venue, FAST_SHARE)
	local base = WaveScenes.spec(SCENE, slowed.zoneId)
	for _, lag in { 0, SHAPED_LAG } do
		local spec = SpecExtras.with(base, { [EXTRA.PendulumSlotLag] = lag })
		assert(PendulumFamily.valid(spec, slowed.zones), "the shaped spec is valid")
		local context = WaveScenes.context(SCENE, spec, slowed, WaveScenes.map(Rig.BPM))
		local cue = Pendulum.compile(0, "lag", spec.periodBeats)
		for i, f in slowed.fixtures do
			if context.aims[i] then
				local slot = context.grouped.slots[i]
				local p = Pendulum.prepare(f, context.rests[i], slot, spec, context.zone, context.shortestBeat)
				near(p.slotLag, lag, "the prepared lag is the spec's")
				local a = Pendulum.amplitude(p, 1)
				for _, beat in { 0, 2.5, 7 } do
					local pan = Pendulum.aim(p, cue, beat, 1) :: number
					local phase = beat / spec.periodBeats + lag * p.u
					near(
						pan,
						p.centre.pan + p.side * cue.direction * a * math.sin(2 * math.pi * phase),
						"the lagged swing"
					)
				end
			end
		end
	end
	local refused: { { [string]: number } } = {
		{ [EXTRA.PendulumSlotLag] = -SHAPED_LAG },
		{ [EXTRA.PendulumSlotLag] = 1 + SHAPED_LAG },
		{ [EXTRA.PendulumSlotLag] = 0 / 0 },
		{ [EXTRA.TideCycles] = 1 },
	}
	for k, extras in refused do
		assert(not PendulumFamily.valid(SpecExtras.with(base, extras), slowed.zones), "refused case " .. k)
	end
end)

test("a footprint: the swing is sized for the head's own area, its centre aim at that area's middle", function()
	local venue = WaveScenes.synthetic(5)
	local plain = venue.fixtures[1]
	local f = table.clone(plain)
	local zone = venue.zones[venue.zoneId]
	local c, h = zone.center, zone.halfExtents
	local floor = Vec.new(plain.position.x + 2, c.y - h.y, plain.position.z - 1)
	local scale = 1 / 2
	f.footprint = { pivot = c, centre = floor, scale = scale }
	local spec = WaveScenes.spec(SCENE, venue.zoneId)
	local slot = WaveScenes.context(SCENE, spec, venue, WaveScenes.map(Rig.BPM)).grouped.slots[1]
	local rest = f.rest :: ShowTypes.RestPose
	local p = Pendulum.prepare(f, rest, slot, spec, zone, WaveScenes.shortestBeat(WaveScenes.map(Rig.BPM)))
	local long = math.max(h.x, h.z) * spec.spreadShare * scale
	near(p.wanted, math.atan(long / Vec.norm(Vec.sub(floor, f.position))), "the wanted swing")
	local direct = Aim.aimAtWorld(plain, floor, rest)
	assert(direct.ok, "direct")
	near(p.centre.pan, direct.value.pan, "the centre pan")
	near(p.centre.tilt, direct.value.tilt, "the centre tilt")
end)

runner.finish()
