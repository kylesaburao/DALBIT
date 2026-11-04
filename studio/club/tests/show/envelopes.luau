--!strict
-- Offline tests for the show core's intensity envelopes (studio/club/client/Show/Envelopes.luau): validation (VOID's
-- floor 0 included), the shared flash subdivision equal to Hammer.every, steady, breathing, rising and falling over
-- the cue, every pulsing envelope holding at floor under reduced motion, soft pulses never above the flash cap at 150
-- and 200 BPM, paired pulses equal to HAMMER's, alternating groups taking turns, event pulses on the mask (or every
-- beat) thinned so fired events never come closer than the subdivision, and impact's decay. Run from the repo root:
--     luau studio/club/tests/show/envelopes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Envelopes = require("../../client/Show/Envelopes")
local Hammer = require("../../client/Show/Hammer")
local Patterns = require("../../client/Show/Patterns")
local Rig = require("./rig")
local Specs = require("./specs")

type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type ComfortPolicy = ShowTypes.ComfortPolicy
type Envelope = ShowTypes.Envelope
type GroupSlot = SceneTypes.GroupSlot

local SCENE = ShowNames.SceneId
local ENVELOPE = ShowNames.Envelope
local NORMAL: ComfortPolicy = { flashMaxRate = 3, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
local TOLERANCE = 1e-9
-- the beat step the tests sample at
local STEP = 1 / 64
local SLOT_A: GroupSlot = { group = 1, groupCount = 2, u = 0.25 }
local SLOT_B: GroupSlot = { group = 2, groupCount = 2, u = 0.25 }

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOLERANCE then
		error(string.format("%s: expected %.9f, got %.9f", what, b, a), 2)
	end
end

local function cueOf(startBeat: number, endBeat: number): ScoreCue
	return {
		id = "1",
		sceneId = SCENE.Hammer,
		startBeat = startBeat,
		endBeat = endBeat,
		variation = 1,
		variationKey = "00000001",
	}
end

local function specWith(scene: ShowTypes.SceneId, envelope: Envelope): SceneSpec
	local spec = Specs.spec(scene, Rig.PIT)
	spec.envelope = envelope
	return spec
end

test("validation accepts the catalogue and rejects bad levels and widths", function()
	for _, scene: ShowTypes.SceneId in { SCENE.Rest, SCENE.Void, SCENE.Hammer, SCENE.Ignition, SCENE.Finale } do
		eq(Envelopes.valid(Specs.spec(scene, Rig.PIT)), true, scene)
	end
	local wide = Specs.spec(SCENE.Hammer, Rig.PIT)
	wide.pulseWidth = 2
	eq(Envelopes.valid(wide), false, "width over every")
	local inverted = Specs.spec(SCENE.Hammer, Rig.PIT)
	inverted.floor = 0.99
	eq(Envelopes.valid(inverted), false, "floor over peak")
	local still = Specs.spec(SCENE.Hammer, Rig.PIT)
	still.pulseEvery = 0
	eq(Envelopes.valid(still), false, "zero subdivision")
end)

test("the shared subdivision is Hammer.every's", function()
	local params = Rig.config({}).hammer
	for _, bpm in { 90, 128, 150, 174, 200, 240 } do
		for _, comfort in
			{ NORMAL, CALM, { flashMaxRate = 1, reduceMotion = false }, { flashMaxRate = 0, reduceMotion = false } }
		do
			local beat = 60 / bpm
			eq(Envelopes.subdivision(params.every, beat, comfort), Hammer.every(params, beat, comfort), "bpm " .. bpm)
		end
	end
	local spec = Specs.spec(SCENE.Hammer, Rig.PIT)
	eq(Envelopes.every(spec, 60 / 200, NORMAL), 2, "200 BPM at 3 a second slows to 2 beats")
	eq(Envelopes.every(spec, 60 / 128, CALM), nil, "reduced motion holds")
end)

test("steady, breathing, rising and falling over the cue", function()
	local cue = cueOf(32, 64)
	local steady = Envelopes.compile(specWith(SCENE.Rest, ENVELOPE.Steady), cue, nil)
	local breathing = Envelopes.compile(specWith(SCENE.Orbit, ENVELOPE.Breathing), cue, nil)
	local rising = Envelopes.compile(specWith(SCENE.Convergence, ENVELOPE.Rising), cue, nil)
	local falling = Envelopes.compile(specWith(SCENE.Finale, ENVELOPE.Falling), cue, nil)
	local up, down = -math.huge, math.huge
	local b = 32
	while b < 64 do
		eq(Envelopes.light(steady, SLOT_A, b, nil), steady.spec.peak, "steady at " .. b)
		local s = breathing.spec
		near(
			Envelopes.light(breathing, SLOT_A, b, 1),
			Patterns.breathing(b, s.periodBeats, 32, s.floor, s.peak),
			"breath"
		)
		local r, f = Envelopes.light(rising, SLOT_A, b, nil), Envelopes.light(falling, SLOT_A, b, nil)
		assert(r >= up and r >= rising.spec.floor and r <= rising.spec.peak, "rising at " .. b)
		assert(f <= down and f >= falling.spec.floor and f <= falling.spec.peak, "falling at " .. b)
		up, down = r, f
		b += STEP
	end
	near(Envelopes.light(rising, SLOT_A, 32, nil), rising.spec.floor, "rising starts at floor")
	near(Envelopes.light(falling, SLOT_A, 32, nil), falling.spec.peak, "falling starts at peak")
	near(Envelopes.light(rising, SLOT_A, 64, nil), rising.spec.peak, "rising ends at peak")
end)

test("every pulsing envelope holds at floor without a subdivision", function()
	local cue = cueOf(0, 16)
	for _, kind: Envelope in
		{ ENVELOPE.SoftPulse, ENVELOPE.Alternating, ENVELOPE.PairedPulse, ENVELOPE.EventPulse, ENVELOPE.Impact }
	do
		eq(Envelopes.pulsing(kind), true, kind)
		local env = Envelopes.compile(specWith(SCENE.Hammer, kind), cue, nil)
		local b = 0
		while b < 16 do
			eq(Envelopes.light(env, SLOT_B, b, nil), env.spec.floor, kind .. " at " .. b)
			b += STEP
		end
	end
	for _, kind: Envelope in { ENVELOPE.Steady, ENVELOPE.Breathing, ENVELOPE.Rising, ENVELOPE.Falling } do
		eq(Envelopes.pulsing(kind), false, kind)
	end
end)

-- the rig's rises through the floor-peak midpoint per second over the cue, a group a slot
local function onsetRate(kind: Envelope, bpm: number, slots: { GroupSlot }): number
	local beatSeconds = 60 / bpm
	local spec = specWith(SCENE.Hammer, kind)
	local env = Envelopes.compile(spec, cueOf(0, 64), nil)
	local every = Envelopes.every(spec, beatSeconds, NORMAL)
	assert(every ~= nil, "a subdivision")
	local mid = (spec.floor + spec.peak) / 2
	local rises = 0
	local previous: { number } = {}
	local b = 0
	while b < 64 do
		local any = false
		for i, slot in slots do
			local v = Envelopes.light(env, slot, b, every)
			if previous[i] ~= nil and previous[i] < mid and v >= mid then
				any = true
			end
			previous[i] = v
		end
		if any then
			rises += 1
		end
		b += STEP
	end
	return rises / (64 * beatSeconds)
end

test("pulses never pass the flash cap at 150 and 200 BPM", function()
	local slots = { SLOT_A, SLOT_B, { group = 3, groupCount = 4, u = 0 }, { group = 4, groupCount = 4, u = 0 } }
	for _, kind: Envelope in { ENVELOPE.SoftPulse, ENVELOPE.Alternating, ENVELOPE.PairedPulse, ENVELOPE.EventPulse } do
		for _, bpm in { 150, 200 } do
			local rate = onsetRate(kind, bpm, if kind == ENVELOPE.Alternating then slots else { SLOT_A, SLOT_B })
			assert(rate <= NORMAL.flashMaxRate + TOLERANCE, kind .. " at " .. bpm .. ": " .. rate)
		end
	end
end)

test("paired pulses are HAMMER's", function()
	local config = Rig.config({})
	local params = config.hammer
	local spec = Specs.spec(SCENE.Hammer, Rig.PIT)
	spec.floor, spec.peak, spec.pulseEvery, spec.pulseWidth = params.floor, params.peak, params.every, params.width
	local env = Envelopes.compile(spec, cueOf(8, 40), nil)
	for _, every in { 1, 2, 4 } do
		local b = 8
		while b < 40 do
			eq(Envelopes.light(env, SLOT_A, b, every), Hammer.light(params, Patterns.PairGroup.A, 8, b, every), "A")
			eq(Envelopes.light(env, SLOT_B, b, every), Hammer.light(params, Patterns.PairGroup.B, 8, b, every), "B")
			b += STEP
		end
	end
end)

test("alternating groups take turns, one group a subdivision", function()
	local spec = specWith(SCENE.Machine, ENVELOPE.Alternating)
	local env = Envelopes.compile(spec, cueOf(0, 32), nil)
	local slots: { GroupSlot } = {}
	for g = 1, 3 do
		slots[g] = { group = g, groupCount = 3, u = 0 }
	end
	local b = 0
	while b < 32 do
		local lit = 0
		for _, slot in slots do
			if Envelopes.light(env, slot, b, 1) > spec.floor then
				lit += 1
			end
		end
		assert(lit <= 1, "one group at " .. b)
		local n = math.floor(b)
		if b - n > 0 and b - n < spec.pulseWidth then
			assert(Envelopes.light(env, slots[n % 3 + 1], b, 1) > spec.floor, "group's turn at " .. b)
		end
		b += STEP
	end
end)

test("event pulses fire on the mask, thinned by the subdivision", function()
	local spec = specWith(SCENE.Fracture, ENVELOPE.EventPulse)
	local inside = 0.05
	local beats = Envelopes.compile(spec, cueOf(4, 12), nil)
	for k = 4, 11 do
		assert(Envelopes.light(beats, SLOT_A, k + inside, 1) > spec.floor, "beat " .. k)
	end
	local mask = { 1, 4.5, 5, 6.25, 7, 7.5, 11.75, 14 }
	local masked = Envelopes.compile(spec, cueOf(4, 12), mask)
	-- at a subdivision of 1 beat: 4.5, 6.25, 7.5 and 11.75 fire (5 and 7 come too soon after the last fired one)
	for _, e in { 4.5, 6.25, 7.5, 11.75 } do
		assert(Envelopes.light(masked, SLOT_A, e + inside, 1) > spec.floor, "event " .. e)
	end
	for _, e in { 5, 7 } do
		near(Envelopes.light(masked, SLOT_A, e + inside, 1), spec.floor, "too soon " .. e)
	end
	near(Envelopes.light(masked, SLOT_A, 4 + inside, 1), spec.floor, "no event at 4")
	-- at a subdivision of 2 beats: 4.5, 7 and 11.75
	for _, e in { 4.5, 7, 11.75 } do
		assert(Envelopes.light(masked, SLOT_A, e + inside, 2) > spec.floor, "fired " .. e)
	end
	for _, e in { 5, 6.25, 7.5 } do
		near(Envelopes.light(masked, SLOT_A, e + inside, 2), spec.floor, "thinned " .. e)
	end
	-- a subdivision past the cue keeps the first event alone
	assert(Envelopes.light(masked, SLOT_A, 4.5 + inside, 64) > spec.floor, "first event at a long subdivision")
	near(Envelopes.light(masked, SLOT_A, 11.75 + inside, 64), spec.floor, "nothing after it")
end)

test("impact hits peak on the subdivision and decays", function()
	local spec = specWith(SCENE.Ignition, ENVELOPE.Impact)
	local env = Envelopes.compile(spec, cueOf(0, 4), nil)
	for k = 0, 3 do
		near(Envelopes.light(env, SLOT_A, k, 1), spec.peak, "peak at " .. k)
		local a, b = Envelopes.light(env, SLOT_A, k + 0.25, 1), Envelopes.light(env, SLOT_A, k + 0.75, 1)
		assert(a < spec.peak and b < a and b > spec.floor, "decays after " .. k)
	end
	near(Envelopes.light(env, SLOT_A, 1, 2), Envelopes.light(env, SLOT_A, 3, 2), "every other beat at 2")
	assert(Envelopes.light(env, SLOT_A, 1, 2) < spec.peak, "no hit at 1 at a subdivision of 2")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " envelopes test(s) failed: " .. table.concat(failed, "; "))
end
