--!strict
-- Offline test of the hall lights' rules (DalbitMix/HallPulseRules.luau). Each test names the failure it catches. Run from the repo root
-- (luau_bundle, since HallPulseRules requires DalbitShared.BuildingFrame, a symlink plain luau does not resolve):
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/hall_pulse_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Params are the Kit values' roles
-- (any consistent set works: the rules read none of Kit); the tests read the design's numbers from HallPulseRules.Config.
local BuildingFrame = require("../../DalbitShared/BuildingFrame")
local HallPulseRules = require("../HallPulseRules")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")

local R, C = HallPulseRules, MixConfig.Lights
local params: HallPulseRules.Params = { flashOn = 0.05, capRate = 10, calmRate = 3, rest = 0.4, stripRest = 0.6 }
local BEAT = 0.5 -- seconds: a test tempo
local FRAME = 1 / 60

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-9)
end

test("bassFull is the 95th percentile of every value, not the max or the mean", function()
	local values = {}
	for i = 1, 100 do
		table.insert(values, i / 100)
	end
	values[100] = 5 -- an outlier above the percentile must not set it
	local full = R.bassFull({ values })
	expect(full ~= nil and near(full, 0.95), "got " .. tostring(full))
	expect(R.bassFull({ {}, {} }) == nil, "no values must be nil, not 0")
end)

test("crossed fires on a forward whole-beat step and nowhere else", function()
	expect(R.crossed(3.98, 4.01, 0.2), "a step over a whole beat must fire")
	expect(not R.crossed(3.2, 3.5, 0.2), "no whole number crossed")
	expect(not R.crossed(4.01, 3.98, 0.2), "a step back (a loop wrap) must not fire")
	expect(not R.crossed(3.5, 7.5, 0.2), "a jump (CUE, a hot cue, a load) must not fire")
	expect(not R.crossed(nil, 4.01, 0.2), "the first frame has no last position")
end)

test("a pulse rises over FLASH_ON then decays by a quarter-beat e-fold", function()
	local s = R.new()
	R.fire(s, 1, params, false)
	expect(near(R.pulse(s, BEAT, params), 0), "a pulse starts at 0 and rises")
	R.advance(s, params.flashOn)
	expect(near(R.pulse(s, BEAT, params), 1), "full height after FLASH_ON")
	R.advance(s, C.DecayBeats * BEAT)
	expect(near(R.pulse(s, BEAT, params), math.exp(-1), 1e-9), "one e-fold after a quarter beat")
	expect(R.pulse(R.new(), BEAT, params) == 0, "no pulse before any beat")
end)

test("pulses closer than 1/FLASH_CAP_RATE merge to the larger height; later ones start anew", function()
	local s = R.new()
	R.fire(s, 0.4, params, false)
	R.advance(s, 1 / params.capRate / 2)
	R.fire(s, 0.9, params, false)
	R.advance(s, 1 / params.capRate / 2 - 1e-6)
	R.fire(s, 0.1, params, false)
	expect(near(s.peak, 0.9), "the merged pulse takes the larger height, got " .. s.peak)
	R.advance(s, 2e-6)
	R.fire(s, 0.5, params, false)
	expect(near(s.peak, 0.5) and s.age == 0, "after the window a new pulse starts")
end)

test("two grids a flam apart show two pulses, in phase one", function()
	local function count(offset: number): number
		local s, n = R.new(), 0
		local last = s.age
		local t = 0
		for _ = 1, math.floor(BEAT * 4 / FRAME) do
			R.advance(s, FRAME)
			t += FRAME
			-- grid A fires on the beat, grid B at the offset
			for _, at in { BEAT, BEAT + offset } do
				if t - FRAME < at and t >= at then
					R.fire(s, 0.5, params, false)
				end
			end
			if s.age < last then
				n += 1
			end
			last = s.age
		end
		return n
	end
	expect(count(0.02) == 1, "a 20 ms flam is under the cap window: one pulse")
	expect(count(2 / params.capRate) >= 2, "a gap over the window is two pulses")
end)

test("reduce motion fires no pulse at all", function()
	local s = R.new()
	R.fire(s, 1, params, true)
	R.advance(s, params.flashOn)
	expect(R.pulse(s, BEAT, params) == 0, "pulse under reduce motion")
end)

test("a pulse is never fired faster than FLASH_CAP_RATE however the beats arrive", function()
	local s, fired = R.new(), 0
	local last = s.age
	for _ = 1, 600 do -- 10 s of a beat every frame
		R.advance(s, FRAME)
		R.fire(s, 1, params, false)
		if s.age < last then
			fired += 1
		end
		last = s.age
	end
	expect(fired <= 10 * params.capRate, "fired " .. fired .. " in 10 s")
end)

test("height hands over with the weights and the level", function()
	local wa, wb = R.weights(0.8, 0.2)
	expect(near(wa, 0.8) and near(wb, 0.2), "shares of the level")
	local silentA, silentB = R.weights(0, 0)
	expect(silentA == 0 and silentB == 0, "neither audible: no pulses")
	local belowA, belowB = R.weights(MixConfig.Silence.Audible, MixConfig.Silence.Audible / 2)
	expect(belowA == 0 and belowB == 0, "an inaudible deck has no share")
	expect(
		near(R.height(1, 0, 1), C.HeightBase) and near(R.height(1, 1, 1), C.HeightBase + C.HeightLevel),
		"L scales the height"
	)
	expect(near(R.height(1, 1, C.HouseScale), (C.HeightBase + C.HeightLevel) * C.HouseScale), "the house halves it")
end)

test("L follows the target with the design's attack and release, and a LOW kill keeps it down", function()
	local s = R.new()
	for _ = 1, 3 / FRAME do
		R.setLevel(s, 1, FRAME, false, params)
	end
	expect(s.level > 0.99, "L reaches the bass within seconds")
	local before = s.level
	for _ = 1, 1 / FRAME do
		R.setLevel(s, 0, FRAME, false, params)
	end
	expect(near(s.level, before * math.exp(-1), 0.02), "release is a one second one-pole, got " .. s.level)
	local killed = R.new()
	for _ = 1, 8 * 4 * BEAT / FRAME do -- 8 bars with the LOW killed on the only deck
		R.setLevel(killed, 0.03, FRAME, false, params)
		expect(killed.level <= 0.1, "L over 0.1 with the LOW killed")
	end
end)

test("L attacks over a third of a second normally and over a second under reduce motion", function()
	local fast, slow = R.new(), R.new()
	for _ = 1, math.floor(1 / params.calmRate / FRAME) do
		R.setLevel(fast, 1, FRAME, false, params)
		R.setLevel(slow, 1, FRAME, true, params)
	end
	expect(near(fast.level, 1 - math.exp(-1), 0.03), "normal attack, got " .. fast.level)
	expect(slow.level < fast.level / 2, "reduce motion must attack slower")
end)

test("a curve gap holds L for two seconds then falls to 0 over one", function()
	local s = R.new()
	for _ = 1, 3 / FRAME do
		R.setLevel(s, 1, FRAME, false, params)
	end
	local held = s.level
	for _ = 1, math.floor(C.GapHoldSeconds / FRAME) do
		R.setLevel(s, nil, FRAME, false, params)
	end
	expect(near(s.level, held), "L must hold through the gap's first seconds")
	for _ = 1, math.ceil((C.GapFallSeconds + 0.1) / FRAME) do
		R.setLevel(s, nil, FRAME, false, params)
	end
	expect(s.level == 0, "L must reach 0 after the fall, got " .. s.level)
	R.setLevel(s, 0.5, FRAME, false, params)
	expect(s.gapSeconds == 0, "a known value ends the gap")
end)

test("the phrase lift rises, holds a bar, falls a bar, and a kerb segment starts later", function()
	local rise = math.max(C.LiftRiseBeats * BEAT, 1 / params.calmRate) / BEAT -- beats
	local bar = MixConfig.Takeback.BeatsPerBar
	expect(R.lift(-1, BEAT, 0, C.LiftRiseBeats, false, params) == 0, "no lift before the line")
	expect(near(R.lift(rise / 2, BEAT, 0, C.LiftRiseBeats, false, params), 0.5), "half way up")
	expect(R.lift(rise + bar / 2, BEAT, 0, C.LiftRiseBeats, false, params) == 1, "held for a bar")
	expect(near(R.lift(rise + bar + bar / 2, BEAT, 0, C.LiftRiseBeats, false, params), 0.5), "falling over a bar")
	expect(R.lift(rise + 2 * bar + 0.1, BEAT, 0, C.LiftRiseBeats, false, params) == 0, "gone after the fall")
	expect(R.lift(1, BEAT, 3 * C.RunStepBeats, C.RunRiseBeats, false, params) == 0, "a later segment has not started")
	expect(R.lift(1, BEAT, 0, C.RunRiseBeats, false, params) > 0, "the first segment has")
end)

test("a rise is never faster than FLASH_CALM_RATE, at a fast tempo too", function()
	local fast = 0.2 -- a beat of 0.2 s: a quarter of the calm gap per beat
	local t = 1 / params.calmRate / 2 / fast -- beats: half the calm gap
	expect(R.lift(t, fast, 0, C.RunRiseBeats, false, params) <= 0.5 + 1e-9, "faster than the calm rate")
end)

test("reduce motion slows the lift to its fixed rise and fall", function()
	expect(near(R.lift(C.ReduceLiftSeconds / BEAT / 2, BEAT, 0, C.LiftRiseBeats, true, params), 0.5), "slow rise")
	local bar = MixConfig.Takeback.BeatsPerBar
	local end_ = (C.ReduceLiftSeconds + C.HoldBars * bar * BEAT + C.ReduceLiftSeconds) / BEAT
	expect(R.lift(end_ + 0.01, BEAT, 0, C.LiftRiseBeats, true, params) == 0, "slow fall ends")
end)

test("brightness: the built value at rest, never over the peak, and the kick wash and cans share it", function()
	local peak = 2
	expect(near(R.canBrightness(peak, 0, 0, params), peak * params.rest), "rest is the built value")
	expect(R.canBrightness(peak, 1, 1, params) <= peak, "never above the Kit peak")
	expect(
		near(R.canBrightness(peak, 0, 1, params), peak * (params.rest + C.DriveShare)),
		"a full pulse lifts by DriveShare"
	)
	expect(near(R.stripTransparency(0, params), params.stripRest), "a strip's rest is the built value")
	expect(near(R.stripTransparency(1, params), params.stripRest - C.StripDrive), "a strip's most")
	local base = 0.6 -- any panel base: a lift of 1 adds PanelLift of it
	expect(
		near(R.panelBrightness(base, 0), base) and near(R.panelBrightness(base, 1), base * (1 + C.PanelLift)),
		"panels rise by PanelLift"
	)
end)

test("the gate fades from and back to the built state over FadeSeconds", function()
	expect(near(R.fade(2, 5, 0), 2) and near(R.fade(2, 5, 1), 5) and near(R.fade(2, 5, 0.5), 3.5), "fade")
	local g = 0
	for _ = 1, math.floor(C.FadeSeconds / FRAME / 2) do
		g = R.stepGate(g, true, FRAME)
	end
	expect(near(g, 0.5, 0.02), "half a fade in half the time, got " .. g)
	for _ = 1, 2 * 60 do
		g = R.stepGate(g, false, FRAME)
	end
	expect(g == 0, "back to the built state")
end)

test("the gate is the main floor within the radius of DJ_FRONT", function()
	local gate: HallPulseRules.Gate = { frontX = 68, frontY = 22, zMin = 20, zMax = 68, radius = C.GateRadius }
	expect(R.inGate(68, 22, 25, gate), "at the booth")
	expect(not R.inGate(68, 22, 100, gate), "above the soffit")
	expect(not R.inGate(68, 22, 5, gate), "below the main floor")
	expect(not R.inGate(68 + C.GateRadius + 1, 22, 25, gate), "past the radius")
	expect(R.inGate(68 + C.GateRadius - 1, 22, 25, gate), "just inside the radius")
end)

test("a gap in a curve is found by its span", function()
	local gaps = { { startTime = 10, endTime = 12 } }
	expect(R.inGap(gaps, 10) and R.inGap(gaps, 11.9), "inside")
	expect(not R.inGap(gaps, 12) and not R.inGap(gaps, 9.9) and not R.inGap(nil, 11), "outside or no gaps")
end)

test(
	"the house track drives the lights whenever the players don't hold the hall, the decks only while they do",
	function()
		-- the HallMix state is published for the server's whole life, so its presence must not choose the decks
		local decks, scale = R.source(false, true, false)
		expect(not decks and scale == C.HouseScale, "no player DJ: the house track at HouseScale, not the idle decks")
		decks, scale = R.source(false, true, true)
		expect(not decks and scale == C.HouseScale, "released (a stale owner in the state): the house track")
		decks, scale = R.source(true, true, true)
		expect(decks and scale == 1, "a player holds the hall: the decks at full height")
		decks, scale = R.source(true, true, false)
		expect(decks and scale == C.HouseScale, "the house holds the decks (fadeToHouse): the decks at HouseScale")
		decks, scale = R.source(true, false, true)
		expect(not decks and scale == C.HouseScale, "handed but the state unreadable: the house track")
		decks = R.source(false, false, false)
		expect(not decks, "nothing published: the house track")
	end
)

test("changed writes only past the share of the range", function()
	expect(not R.changed(1, 1 + C.WriteStep * 0.5, 1), "a small move is not written")
	expect(R.changed(1, 1 + C.WriteStep * 1.01, 1), "a move past the step is")
end)

test(
	"the lead feed is the server's held louder deck (MixState.louder) by its id, and none with none (the lights picked their own louder deck from this client's levels and flipped before the judge's hold)",
	function()
		local a, b = MixNames.Deck.A, MixNames.Deck.B
		expect(R.lead(a, a, b) == 1, "the louder deck A is not the lead")
		expect(R.lead(b, a, b) == 2, "the louder deck B is not the lead")
		expect(R.lead(nil, a, b) == nil, "a lead with no louder deck")
	end
)

local function frameOf(level: number, pulse: number, scale: number, gate: number): HallPulseRules.Frame
	return {
		level = level,
		pulse = pulse,
		phraseBeats = nil,
		beatSeconds = BEAT,
		reduce = false,
		scale = scale,
		gate = gate,
	}
end

test(
	"the house scale halves the pulse heights only, never L in a can's or the wash's brightness (BC-LIGHTS-2)",
	function()
		local peak = 2
		local built = peak * params.rest
		for _, level in { 0, 0.4, 1 } do
			local full = R.lightValue(peak, built, frameOf(level, 0, 1, 1), 0, params)
			local house = R.lightValue(peak, built, frameOf(level, 0, C.HouseScale, 1), 0, params)
			expect(
				near(house, full),
				("at L %s the house track's brightness %s is not the decks' %s"):format(
					tostring(level),
					tostring(house),
					tostring(full)
				)
			)
			expect(near(full, R.canBrightness(peak, level, 0, params)), "the level term is not L")
		end
		local half = R.lightValue(peak, built, frameOf(1, 0, 1, 0.5), 0, params)
		expect(
			near(half, R.fade(built, R.canBrightness(peak, 1, 0, params), 0.5)),
			"the gate does not fade from the built state"
		)
	end
)

test("the house track's bass (its L) follows the MusicRooms level (BC-LIGHTS-3)", function()
	expect(R.roomLevel(0.8, 0) == 0, "a muted hall zone still drives the lights")
	expect(near(R.roomLevel(0.8, 0.5), 0.4), "a half-level hall zone drives full level")
	expect(near(R.roomLevel(0.8, 1), 0.8), "the hall at full level is not the curve")
	expect(near(R.roomLevel(0.8, 2), 0.8) and R.roomLevel(0.8, -1) == 0, "the room level is not held to 0..1")
end)

test("a world point is tested on the gate in plan space, the gate's radius MixConfig's (BC-LIGHTS-1)", function()
	local y0 = 600
	local raised: BuildingFrame.Frame = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = y0 }
	local gate = R.gate(68, 22, 20, 68)
	expect(gate.radius == C.GateRadius, "the gate's radius is not Config.GateRadius")
	-- plan (x, y, z) is world (x, z + y0, -y) in an unturned frame
	expect(R.inGateWorld(68, y0 + 25, -22, raised, gate), "a stick at the booth is outside the gate")
	-- plan y 22 less (radius + 1) is outside; read as +Z it would be inside
	expect(not R.inGateWorld(68, y0 + 25, C.GateRadius + 1 - 22, raised, gate), "plan y is not world -Z")
	expect(not R.inGateWorld(68, y0 + 5, -22, raised, gate), "a stick on the lower floor is inside the gate")
	expect(not R.inGateWorld(68 + C.GateRadius + 1, y0 + 25, -22, raised, gate), "a stick past the radius is inside")
end)

test("a world point is tested on the gate in the building frame, turned and raised (brief 66)", function()
	local turned: BuildingFrame.Frame =
		{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
	local gate = R.gate(68, 22, 20, 68)
	local function world(x: number, y: number, z: number): (number, number, number)
		return BuildingFrame.plateToWorld(turned, x, y, z)
	end
	local wx, wy, wz = world(68, 22, 25)
	expect(R.inGateWorld(wx, wy, wz, turned, gate), "a stick at the booth is outside the gate")
	expect(not R.inGateWorld(68, 25 + 12, -22, turned, gate), "the plate point is read as the world point")
	-- just inside and just outside the radius along the plate's own y, which the frame turns off the world axes
	wx, wy, wz = world(68, 22 - (C.GateRadius - 0.5), 25)
	expect(R.inGateWorld(wx, wy, wz, turned, gate), "a stick inside the radius is outside the gate")
	wx, wy, wz = world(68, 22 - (C.GateRadius + 0.5), 25)
	expect(not R.inGateWorld(wx, wy, wz, turned, gate), "a stick past the radius is inside")
	wx, wy, wz = world(68, 22, 5)
	expect(not R.inGateWorld(wx, wy, wz, turned, gate), "a stick on the lower floor is inside the gate")
end)

test("the hall's beat is published only while the lights run with a lead feed (BC-LIGHTS-1)", function()
	local published = R.published(frameOf(0.5, 0.7, 1, 1), true)
	expect(published ~= nil and published > 0, "the pulse is not what is published")
	expect(R.published(frameOf(0.5, 0, 1, 1), true) == 0, "a lead between beats is not 0")
	expect(R.published(frameOf(0.5, 0.7, 1, 1), false) == nil, "an idle hall (no lead) dims the lightsticks")
	expect(R.published(frameOf(0.5, 0.7, 1, 0), true) == nil, "outside the gate the beat is still published")
end)

test("the house track pulses only where the hall zone's MusicRooms level makes it audible (item 162.1)", function()
	local rms = MixConfig.Silence.Audible * 4 -- a curve well above the judge's audible floor
	expect(R.houseWeight(rms, 0) == 0, "a muted hall zone still pulses")
	expect(R.houseWeight(rms, 1) == 1, "the hall at full level does not pulse")
	expect(R.houseWeight(rms, 1 / 8) == 0, "a room level that takes the rms under the floor still pulses")
	expect(R.houseWeight(rms, 2) == 1 and R.houseWeight(rms, -1) == 0, "the room level is not held to 0..1")
	expect(R.houseWeight(rms, nil) == 1, "with the fader missing the curve's rms does not decide")
	expect(R.houseWeight(MixConfig.Silence.Audible / 2, 1) == 0, "an inaudible curve pulses")
end)

test(
	"the published beat peaks at 1 under the house track and the decks, as ECLIPSE's Beat does (item 162.3)",
	function()
		for _, level in { 0, 0.5, 1 } do
			for _, scale in { 1, C.HouseScale } do
				local top = R.height(1, level, scale)
				local value = R.published(frameOf(level, top, scale, 1), true)
				expect(
					value ~= nil and near(value, 1),
					("a beat at L %s and scale %s publishes %s, not 1"):format(
						tostring(level),
						tostring(scale),
						tostring(value)
					)
				)
				local half = R.published(frameOf(level, top / 2, scale, 1), true)
				expect(half ~= nil and near(half, 0.5), "the envelope is not kept in proportion")
			end
		end
		local over = R.published(frameOf(0, R.height(1, 1, 1), C.HouseScale, 1), true)
		expect(over == 1, "a pulse fired at a larger scale than it is read at is not held to 1")
		expect(R.published(frameOf(1, 0, C.HouseScale, 1), true) == 0, "between beats is not 0")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("FAIL: " .. table.concat(failed, ", "))
end
