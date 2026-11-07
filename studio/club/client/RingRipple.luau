--!strict
-- The stadium's rings' sine ripple (brief 46 item 77): how far each of the five top rings has fallen from its built height
-- at a song position, and what that drop does to what hangs from a ring or fires from one. Each ring stays flat and level.
-- Pure Luau, no Roblox API: StadiumRings is the glue, and StadiumHeads and LaserFan read the aim corrections here. Values are
-- Kit.ShowVenues.hanmadang.Ripple. Angles in radians, lengths in studs.
--   RingRipple.rate(values, energy) -> number
--     a bar's speed in cycles per bar: 1 / values.CalmBarsPerCycle at or under EnergyCalm, 1 / HighBarsPerCycle at or over
--     EnergyHigh, linear between
--   RingRipple.curve(energies, bars, values) -> Curve
--     a track's phase curve from each downbeat's energy: cycles[bar + 1] = cycles[bar] + rate(energy at bar's downbeat), so
--     the phase is continuous at every speed change. bars is the grid's whole length in bars from the first downbeat
--   RingRipple.curveOf(track, values) -> (Curve?, string?)
--     curve over a ClubBeat track, walking its downbeats through ClubBeat.timeAt and ClubBeat.state (Show/Energy's saved
--     curve, in the venue's energy steps). nil and why with no downbeats. Built once per track by its caller
--   RingRipple.phase(curve, bar, barPhase) -> number
--     the cycles run at bar (ClubBeat.sample's, 1-based; 0 before the first downbeat: 0) and barPhase
--   RingRipple.envelope(curve, bar, barPhase, easeBars) -> number
--     0 before the first downbeat and at the grid's end, 1 from easeBars into the song until easeBars before its end,
--     a cosine ease between
--   RingRipple.drop(phase, index, envelope, values) -> number
--     Travel / 2 * (1 - cos(2 pi (phase - index * LagCycles))) * envelope; index counts rings inner to outer from 0
--   RingRipple.order(rings) -> { number }
--     each plan ring's index inner to outer from 0, by its mean radius (the plan's own order isn't radius order)
--   RingRipple.ringAt(rings, radius) -> number?
--     the plan ring whose band holds a plan radius from the rings' centre, its faces included to FACE_TOLERANCE; nil: none
--   RingRipple.drops(curve, seconds, sample, order, values, out)
--     every plan ring's drop at a song position into out (no allocation), a pure function of seconds: all 0 for a nil curve
--     or a position that isn't finite. sample a ClubBeat.newSample buffer
--   RingRipple.slew(shown, target, most, step) -> number
--     the shown drop moved toward target by at most most; kept while under step from a target over 0, so nothing is written
--     for a move too small to see, and exactly 0 at a target of 0 under step
--   RingRipple.headTilt(tilt, drop, height) -> number
--     a head's tilt (0 level, negative down) lowered drop, keeping where its beam crosses the plane height under its built
--     pivot. Pan doesn't change. Beams at or above level and a drop of 0: tilt as it is
--   RingRipple.laserPitch(pitch, low, drop, rise) -> number
--     atan(tan(pitch) + drop / D), D the plan run to the laser wall on this yaw, read back from low (LaserScan.lowest of the
--     built height) and rise (the wall's height less the built lens's), so the beam crosses the wall where the built lens's
--     would. A lens at or past the wall (low 0) and a drop of 0: pitch as it is
--   RingRipple.member(length, upX, upY, upZ, dropA, dropB) -> (newLength, turnZ, turnY)
--     a member along its local X, ends A at -X and B at +X, whose ends fall dropA and dropB: up the world's up in its own
--     space. Its new length, and the turns about its local Z then Y (rest * Angles(0, 0, turnZ) * Angles(0, turnY, 0),
--     lowered by the ends' mean) that land both ends
-- Allocation: only curve and order; the rest none. State: none. ModuleScript at ReplicatedStorage.DalbitClub.RingRipple.
-- Mirror of studio/club/client/RingRipple.luau. Test: studio/club/tests/show/ring_ripple.luau.
local ClubBeat = require("./ClubBeat")
local RoomTypes = require("./Show/RoomTypes")

-- studs: the most a built end lies off a ring's face (the plan's rounding, seoul_production's PRECISION of 3 places, and
-- the same again for the part's frame), so a cross member trimmed to a face counts as in that band
local FACE_TOLERANCE = 0.01
local TAU = 2 * math.pi

export type Values = {
	Travel: number,
	LagCycles: number,
	CalmBarsPerCycle: number,
	HighBarsPerCycle: number,
	EnergyCalm: number,
	EnergyHigh: number,
	EaseBars: number,
	DropStep: number,
	SlewMax: number,
}
-- a plan ring's band (SeoulShowPlan's Production.Rings row)
export type Ring = { Id: string, InnerR: number, OuterR: number }
-- a track's cycles at each downbeat and each bar's rate, the grid's length in bars and the track it reads
export type Curve = { cycles: { number }, rates: { number }, bars: number, track: ClubBeat.Track? }
-- what StadiumRig reads of the ride (StadiumRings' record): this frame's drop per plan ring, each fixture key's plan ring,
-- the floor's world height, and the queue of every ring part's frame into the frame's one BulkMoveTo; rest takes every drop
-- to 0 first
export type Carry = {
	drops: { number },
	ringOf: { [string]: number },
	floorY: number,
	queue: (parts: { BasePart }, frames: { CFrame }) -> (),
	rest: (parts: { BasePart }, frames: { CFrame }) -> (),
}

local RingRipple = {}

function RingRipple.rate(values: Values, energy: number): number
	local calm, high = 1 / values.CalmBarsPerCycle, 1 / values.HighBarsPerCycle
	local share = math.clamp((energy - values.EnergyCalm) / (values.EnergyHigh - values.EnergyCalm), 0, 1)
	return calm + share * (high - calm)
end

function RingRipple.curve(energies: { number }, bars: number, values: Values): Curve
	local cycles: { number } = table.create(#energies)
	local rates: { number } = table.create(#energies)
	local run = 0
	for bar, energy in energies do
		local rate = RingRipple.rate(values, energy)
		cycles[bar], rates[bar] = run, rate
		run += rate
	end
	return { cycles = cycles, rates = rates, bars = bars, track = nil }
end

function RingRipple.curveOf(track: ClubBeat.Track, values: Values): (Curve?, string?)
	local clock: RoomTypes.BeatClock = track.clock
	local downbeats = clock.downbeats
	if #downbeats == 0 then
		return nil, "the track has no downbeats"
	end
	local state = ClubBeat.newState()
	local energies: { number } = table.create(#downbeats)
	for bar, beat in downbeats do
		local at = ClubBeat.timeAt(track, beat - track.zero)
		energies[bar] = if at ~= nil and ClubBeat.state(track, at, state) then state.energy else values.EnergyCalm
	end
	local times = clock.map.times
	local last = ClubBeat.beats(track, times[#times])
	local bars = if last ~= nil then last / clock.beatsPerBar else #downbeats
	local curve = RingRipple.curve(energies, bars, values)
	curve.track = track
	return curve, nil
end

function RingRipple.phase(curve: Curve, bar: number, barPhase: number): number
	if bar <= 0 then
		return 0
	end
	return curve.cycles[bar] + barPhase * curve.rates[bar]
end

function RingRipple.envelope(curve: Curve, bar: number, barPhase: number, easeBars: number): number
	if bar <= 0 then
		return 0
	end
	local at = bar - 1 + barPhase
	local share = math.clamp(math.min(at, curve.bars - at) / easeBars, 0, 1)
	return 0.5 - 0.5 * math.cos(math.pi * share)
end

function RingRipple.drop(phase: number, index: number, envelope: number, values: Values): number
	return values.Travel / 2 * (1 - math.cos(TAU * (phase - index * values.LagCycles))) * envelope
end

function RingRipple.order(rings: { Ring }): { number }
	local byRadius: { number } = table.create(#rings)
	for p in rings do
		byRadius[p] = p
	end
	local function mean(p: number): number
		return (rings[p].InnerR + rings[p].OuterR) / 2
	end
	table.sort(byRadius, function(a: number, b: number): boolean
		return mean(a) < mean(b)
	end)
	local order: { number } = table.create(#rings)
	for index, p in byRadius do
		order[p] = index - 1
	end
	return order
end

function RingRipple.ringAt(rings: { Ring }, radius: number): number?
	for p, ring in rings do
		if radius >= ring.InnerR - FACE_TOLERANCE and radius <= ring.OuterR + FACE_TOLERANCE then
			return p
		end
	end
	return nil
end

function RingRipple.drops(
	curve: Curve?,
	seconds: number,
	sample: RoomTypes.BeatSample,
	order: { number },
	values: Values,
	out: { number }
)
	local track = if curve ~= nil then curve.track else nil
	if curve == nil or track == nil or not ClubBeat.sample(track, seconds, sample) then
		for p in order do
			out[p] = 0
		end
		return
	end
	local phase = RingRipple.phase(curve, sample.bar, sample.barPhase)
	local envelope = RingRipple.envelope(curve, sample.bar, sample.barPhase, values.EaseBars)
	for p, index in order do
		out[p] = RingRipple.drop(phase, index, envelope, values)
	end
end

function RingRipple.slew(shown: number, target: number, most: number, step: number): number
	local gap = target - shown
	if math.abs(gap) < step then
		return if target == 0 then 0 else shown
	end
	return shown + math.clamp(gap, -most, most)
end

function RingRipple.headTilt(tilt: number, drop: number, height: number): number
	if drop == 0 or tilt >= 0 or tilt <= -math.pi or drop >= height then
		return tilt
	end
	return -math.atan2((height - drop) * math.sin(-tilt), height * math.cos(-tilt))
end

function RingRipple.laserPitch(pitch: number, low: number, drop: number, rise: number): number
	if drop == 0 or low == 0 or rise == 0 then
		return pitch
	end
	return math.atan(math.tan(pitch) + drop * math.tan(low) / rise)
end

function RingRipple.member(
	length: number,
	upX: number,
	upY: number,
	upZ: number,
	dropA: number,
	dropB: number
): (number, number, number)
	local fall = dropA - dropB
	local x, y, z = length + upX * fall, upY * fall, upZ * fall
	local across = math.sqrt(x * x + y * y)
	return math.sqrt(across * across + z * z), math.atan2(y, x), math.atan2(-z, across)
end

return table.freeze(RingRipple)
