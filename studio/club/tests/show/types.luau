--!strict
-- Offline tests for the show core's contract (studio/club/client/Show/ShowTypes.luau and ShowNames.luau): one record
-- of each exported type, built from the archive's example shapes and checked by the type checker, and the names
-- tables frozen with unique values. Run from the repo root:
--     luau studio/club/tests/show/types.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The records are
-- the tests' own small rig and track, so the expectations don't move when a venue is tuned.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Manifest = ShowTypes.Manifest
type TrackAnalysis = ShowTypes.TrackAnalysis
type ShowScore = ShowTypes.ShowScore
type TransportSnapshot = ShowTypes.TransportSnapshot
type FixtureIntent = ShowTypes.FixtureIntent
type ShowEvent = ShowTypes.ShowEvent
type ComfortPolicy = ShowTypes.ComfortPolicy
type Layer = ShowTypes.Layer
type Outcome<T> = ShowTypes.Outcome<T>

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	-- the wrapper returns one value, so pcall's second result is typed (the error, or nil on success)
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

local IDENTITY: Mat3 = { r00 = 1, r01 = 0, r02 = 0, r10 = 0, r11 = 1, r12 = 0, r20 = 0, r21 = 0, r22 = 1 }
local ORIGIN: Vec3 = { x = 0, y = 0, z = 0 }

local function fixture(): Fixture
	return {
		id = "head-00",
		family = ShowNames.Family.MovingHead,
		zoneId = "zone-00",
		bindingKey = "head-00",
		position = { x = 10, y = 8, z = 0 },
		rotation = IDENTITY,
		capabilities = {
			ShowNames.Capability.Intensity,
			ShowNames.Capability.Color,
			ShowNames.Capability.Aim,
			ShowNames.Capability.BeamWidth,
		},
		tags = { "bank-0" },
		coordinate = { ringPhase = 0 },
		phase = 0,
		limits = {
			panMin = -1.5 * math.pi,
			panMax = 1.5 * math.pi,
			tiltMin = -0.5 * math.pi,
			tiltMax = 0.5 * math.pi,
			panVelocity = 2 * math.pi,
			tiltVelocity = 1.5 * math.pi,
			panAcceleration = 10 * math.pi,
			tiltAcceleration = 10 * math.pi,
		},
		rest = { pan = 0, tilt = 0 },
	}
end

local function zone(): Zone
	return {
		id = "zone-00",
		center = ORIGIN,
		halfExtents = { x = 10, y = 8, z = 10 },
		topology = ShowNames.Topology.Ring,
		focusHeight = 0,
	}
end

local function analysis(): TrackAnalysis
	return {
		key = "TrackA",
		revision = 1,
		duration = 4,
		beats = { 0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5 },
		firstBeat = 0,
		downbeats = { 0, 4 },
		phrases = { 0 },
		sections = {
			{ startBeat = 0, endBeat = 4, label = ShowNames.SectionLabel.Intro, energy = 0.2, confidence = 1 },
			{
				startBeat = 4,
				endBeat = 8,
				label = ShowNames.SectionLabel.Unknown,
				confidence = 0,
				reason = ShowNames.Reason.Unknown,
			},
		},
		curves = { rms = { hop = 0.5, start = 0, values = { 0.1, 0.3, 0.6 }, units = "normalized" } },
		missing = { [ShowNames.Curve.Bass] = ShowNames.Reason.Unknown },
		reason = ShowNames.Reason.Unknown,
	}
end

test("one record of each type", function()
	local manifest: Manifest = {
		schemaVersion = 1,
		venueId = "venue-test",
		revision = 1,
		units = { name = "meter", metersPerUnit = 1 },
		fixtures = { fixture() },
		zones = { zone() },
	}
	local track = analysis()
	local score: ShowScore = {
		trackKey = track.key,
		seed = 39017,
		analysisRevision = track.revision,
		venueRevision = manifest.revision,
		presetRevision = 1,
		compilerVersion = 1,
		cues = {
			{
				id = "cue-000",
				sceneId = ShowNames.SceneId.Orbit,
				startBeat = 0,
				endBeat = 4,
				variation = 0,
				variationKey = "39017/0/orbit",
			},
		},
	}
	local transport: TransportSnapshot = {
		sessionId = "session-test",
		epoch = 1,
		revision = 1,
		serverAnchor = 1000,
		songAnchor = 0,
		rate = 1,
		paused = false,
		discontinuity = true,
		trackKey = track.key,
		showDigest = "digest-test",
		venueRevision = manifest.revision,
	}
	local intent: FixtureIntent = {
		fixtureId = manifest.fixtures[1].id,
		intensity = 0,
		valid = false,
		reason = ShowNames.Reason.Unreachable,
	}
	local event: ShowEvent = { id = "flash-1", time = 2, maxLate = 0.1, recovery = ShowNames.Recovery.SkipOnSeek }
	local comfort: ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
	local layer: Layer = { id = "comfort", priority = 10, op = ShowNames.LayerOp.Cap, value = 0.5 }

	eq(#manifest.fixtures, 1, "fixtures")
	eq(manifest.fixtures[1].family, ShowNames.Family.MovingHead, "family")
	eq(manifest.zones[1].topology, ShowNames.Topology.Ring, "topology")
	eq(#track.beats, 8, "beats")
	eq(track.confidence, nil, "unknown confidence is nil")
	eq(track.missing[ShowNames.Curve.Bass], ShowNames.Reason.Unknown, "missing curve's reason")
	eq(track.sections[2].energy, nil, "unknown energy is nil")
	eq(score.cues[1].sceneId, ShowNames.SceneId.Orbit, "scene")
	eq(transport.epoch, 1, "epoch")
	eq(intent.pan, nil, "no aim on a failed intent")
	eq(event.recovery, ShowNames.Recovery.SkipOnSeek, "recovery")
	eq(comfort.flashMaxRate, 3, "flash cap")
	eq(layer.op, ShowNames.LayerOp.Cap, "layer op")
end)

test("an outcome is a value or a reason", function()
	local function half(x: number): Outcome<number>
		if x ~= x then
			return { ok = false, reason = ShowNames.Reason.InvalidInput }
		end
		return { ok = true, value = x / 2 }
	end
	local good, bad = half(4), half(0 / 0)
	if good.ok then
		eq(good.value, 2, "value")
	else
		error("expected a value")
	end
	if bad.ok then
		error("expected a failure")
	else
		eq(bad.reason, ShowNames.Reason.InvalidInput, "reason")
	end
end)

-- the table is frozen and no two of its keys share a value
local function namesTable<V>(t: { [string]: V }, what: string)
	eq(table.isfrozen(t), true, what .. " frozen")
	local seen: { [V]: string } = {}
	local count = 0
	for k, v in t do
		local other = seen[v]
		if other ~= nil then
			error(string.format("%s: %s and %s share a value", what, other, k), 2)
		end
		seen[v] = k
		count += 1
	end
	if count == 0 then
		error(what .. ": empty", 2)
	end
end

test("the names tables are frozen with unique values", function()
	eq(table.isfrozen(ShowNames), true, "ShowNames frozen")
	eq(table.isfrozen(ShowTypes), true, "ShowTypes frozen")
	eq(next(ShowTypes), nil, "ShowTypes holds no values")
	namesTable(ShowNames.Family, "Family")
	namesTable(ShowNames.Capability, "Capability")
	namesTable(ShowNames.Topology, "Topology")
	namesTable(ShowNames.SectionLabel, "SectionLabel")
	namesTable(ShowNames.Curve, "Curve")
	namesTable(ShowNames.SceneId, "SceneId")
	namesTable(ShowNames.Recovery, "Recovery")
	namesTable(ShowNames.LayerOp, "LayerOp")
	namesTable(ShowNames.Reason, "Reason")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show types test(s) failed: " .. table.concat(failed, "; "))
end
