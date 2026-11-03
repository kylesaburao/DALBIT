--!strict
-- The room's atmosphere (brief 41 item 19): the haze density presets on the archive's single-zone scalar model
-- (docs/10 "Single-zone density" and "Atmospheric presets", docs/12 each scene's "Atmosphere uses"), seekable in song
-- time, and the puff bursts as one-shot events.
--
-- The model. The field density obeys d(rho)/dt = source - loss * rho with a constant source and loss on each
-- segment. compile walks the track once from song time 0 with the exact update (RoomMath.densityAt), storing the
-- density at every segment start, so density(t) is densityAt(checkpoint, source, loss, t - segmentStart): the same
-- value however t is reached (a seek, a join, every frame). A row's loss is 1 / responseSeconds, the model's own time
-- constant: a steady source of target * loss then settles exactly on the target, and no further calibration value is
-- needed (the venue's shapes absorb the rest). target is the preset's shape.target times row.multiplier, and every
-- source is clamped to [0, params.sourceCap]. Per preset (compared through RoomNames.AtmospherePreset):
--   - clear, veil, velvet, pulse_clouds, impact_plume: steady, source target * loss * (shape.sourceScale or 1). They
--     differ by the venue's shapes (clear's low target, velvet's slow drift) and the row's response;
--   - pressure: feed-forward, RoomMath.preparationSource from the span's starting density to the next span's target by
--     the next span's start (its own target when the next span is a BASELINE, a gap or the end); a negative need is
--     clamped to 0, never negative fog, and a need above the cap is clamped to the cap;
--   - residual: source 0, so the density decays at the row's loss;
--   - fade_out: params.fadeSteps constant-source steps, from the source that holds the starting density down a
--     quintic smoothstep (Motion.smooth5) to the steady source of the span's own target, the baseline it returns to.
-- A BASELINE span (row nil), a gap between spans and the time after the last span carry no intent: sample returns
-- false there, so the adapter runs its own code, but the density still advances by the residual rule (source 0,
-- loss 1 / params.baselineResponseSeconds) so the next span starts from a decayed, sensible value. Song times before
-- 0 read as 0.
--
-- A sample: a zone's density is max(0, field * zone.weight + zone.bias). patchPhase in cycles is the drift phase
-- (each span's shape.drift integrated over song time, continuous across spans) plus params.noiseDepth times seekable
-- value noise keyed by the zone id at params.noiseInterval: the same knots as Patterns.smoothNoise, precomputed at
-- compile over the track so a sample formats no knot key. lift and mistShare come from the span's shape, crossing
-- from the previous scene's over params.transitionSeconds when the previous span is adjacent and has a row. role is
-- the caller's: the atmosphere doesn't pick the accent, it copies the role it is given into the sample.
--
-- Puffs: compiled once. pulse_clouds spans may puff on their puffTimes inside the span, each picked when
-- KeyedRandom.unit of (seed key, span index, ordinal) is below params.puffs.share; impact_plume spans puff at their
-- start. The candidates, in (time, id) order, pass one forward filter: the per-song cap and the cooldown since the
-- last kept puff. Each is a RoomEvent of family Puffs, id "puffs:<span index>:<ordinal>" (ordinal 0 the impact, 1..n
-- the span's puffTimes), recovery skip_on_seek, maxLate, duration and emitters from params, intensity the pulse or
-- impact share of the venue's calibrated burst (the adapter turns it into a count), and seed KeyedRandom.hash of
-- (seed key, id). params.puffs.enabled false gives no puffs. Puffs are bursts, not flashes: no flash rule applies.
--
-- API:
--   Atmosphere.compile(input: CompileInput) -> Outcome<AtmosphereTrack>
--       InvalidInput for spans that aren't finite, start before 0, are empty or overlap, or list a puffTime outside
--       the span; a row whose preset has no shape, a negative or non-finite multiplier, a responseSeconds <= 0; a
--       non-finite or out-of-range param or shape value; a zone with an empty or repeated id, a negative or
--       non-finite weight, a non-finite bias
--   Atmosphere.newSample() -> AtmosphereSample                      a fresh buffer for sample to fill
--   Atmosphere.sample(track, zoneIndex, songTime, role, out) -> boolean
--       fills out for zones[zoneIndex] at songTime and returns true; false (out unchanged) under a BASELINE span, a
--       gap, after the last span, or for a non-integer or out-of-range zoneIndex or a non-finite songTime. The caller
--       owns the warning. Allocates nothing.
--   Atmosphere.density(track, songTime) -> number                   the field density (tests and diagnostics); a
--                                                                   non-finite songTime reads as 0
--   Atmosphere.puffs(track) -> { RoomEvent }                         the compiled puffs in (time, id) order, frozen
-- Pure: no Roblox API, no Kit, no venue names; every value is passed in. No module-level mutable state: two venues
-- share only frozen constants, and each track holds everything compiled from its own inputs. Requires RoomMath,
-- RoomNames, RoomTypes, ShowNames, ShowTypes, BeatMap, KeyedRandom and Motion. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Atmosphere. Mirror of studio/club/client/Show/Atmosphere.luau.
local BeatMap = require("./BeatMap")
local KeyedRandom = require("./KeyedRandom")
local Motion = require("./Motion")
local RoomMath = require("./RoomMath")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type AtmosphereRow = RoomTypes.AtmosphereRow
type AtmosphereSpan = RoomTypes.AtmosphereSpan
type AtmosphereZone = RoomTypes.AtmosphereZone
type AtmosphereParams = RoomTypes.AtmosphereParams
type AtmosphereSample = RoomTypes.AtmosphereSample
type PresetShape = RoomTypes.PresetShape
type PuffParams = RoomTypes.PuffParams
type RoomEvent = RoomTypes.RoomEvent
type ColourRole = RoomTypes.ColourRole

export type CompileInput = { spans: { AtmosphereSpan }, zones: { AtmosphereZone }, params: AtmosphereParams }

-- the compiled track. Segment k starts at times[k] (times[1] = 0) with density checkpoints[k], source sources[k] and
-- loss losses[k], drift phase phases[k] and drift drifts[k], and belongs to span spanOf[k] (0: no intent). Span i
-- starts at spanStarts[i] with lift and mistShare crossing from fromLift[i], fromMist[i] to toLift[i], toMist[i].
-- knots[z][j + 1] is zone z's noise knot j. Built only by compile, frozen.
export type AtmosphereTrack = {
	times: { number },
	checkpoints: { number },
	sources: { number },
	losses: { number },
	phases: { number },
	drifts: { number },
	spanOf: { number },
	spanStarts: { number },
	fromLift: { number },
	toLift: { number },
	fromMist: { number },
	toMist: { number },
	zones: { AtmosphereZone },
	knots: { { number } },
	noiseInterval: number,
	noiseDepth: number,
	transitionSeconds: number,
	puffs: { RoomEvent },
}

-- one stretch of the walk: a span (index > 0) or a stretch with no intent (index 0); finish is nil for the open end
type Piece = { start: number, finish: number?, index: number }

-- a puff before the cap and cooldown filter
type Candidate = { time: number, id: string, intensity: number }

-- what a preset's source rule reads: the starting density, the loss, the span's target, its seconds, the next
-- span's target and the source cap
type SourceInput = {
	initial: number,
	loss: number,
	target: number,
	seconds: number,
	nextTarget: number,
	cap: number,
	shape: PresetShape,
	steps: number,
}

-- a preset's source rule: the constant sources of the span's equal-length steps, in order
type SourceRule = (input: SourceInput) -> { number }

-- a share and an intensity are fractions in [0, 1]
local SHARE_MAX = 1
-- a steady preset feeds its whole steady source unless its shape scales it
local FULL_SOURCE = 1
-- the ordinal of a span's impact puff; its puffTimes are 1..n
local IMPACT_ORDINAL = 0
-- a puff id's field separator
local ID_SEPARATOR = ":"
-- song time starts at 0
local SONG_START = 0
-- a span with no puffTimes
local NO_TIMES: { number } = table.freeze({})

local Atmosphere = {}

local function finite(x: number): boolean
	return BeatMap.isFinite(x)
end

local function nonNegative(x: number): boolean
	return x >= 0 and finite(x)
end

local function positive(x: number): boolean
	return x > 0 and finite(x)
end

local function share(x: number): boolean
	return x >= 0 and x <= SHARE_MAX
end

local function isCount(x: number): boolean
	return nonNegative(x) and x == math.floor(x)
end

local function clampSource(source: number, cap: number): number
	return math.clamp(source, 0, cap)
end

local function steadyRule(input: SourceInput): { number }
	local scale = if input.shape.sourceScale ~= nil then input.shape.sourceScale else FULL_SOURCE
	return { clampSource(input.target * input.loss * scale, input.cap) }
end

local function pressureRule(input: SourceInput): { number }
	return {
		RoomMath.preparationSource(input.initial, input.nextTarget, input.loss, input.seconds, input.cap),
	}
end

local function residualRule(_input: SourceInput): { number }
	return { 0 }
end

local function fadeRule(input: SourceInput): { number }
	local hold = clampSource(input.initial * input.loss, input.cap)
	local rest = clampSource(input.target * input.loss, input.cap)
	local out = table.create(input.steps)
	for k = 1, input.steps do
		out[k] = hold + (rest - hold) * Motion.smooth5(k / input.steps)
	end
	return out
end

local PRESET = RoomNames.AtmospherePreset
local RULES: { [RoomTypes.AtmospherePreset]: SourceRule } = table.freeze({
	[PRESET.Clear] = steadyRule,
	[PRESET.Veil] = steadyRule,
	[PRESET.Velvet] = steadyRule,
	[PRESET.PulseClouds] = steadyRule,
	[PRESET.ImpactPlume] = steadyRule,
	[PRESET.Pressure] = pressureRule,
	[PRESET.Residual] = residualRule,
	[PRESET.FadeOut] = fadeRule,
})

local function validShape(shape: PresetShape): boolean
	local scale = shape.sourceScale
	return nonNegative(shape.target)
		and finite(shape.drift)
		and share(shape.lift)
		and share(shape.mistShare)
		and (scale == nil or nonNegative(scale))
end

local function validPuffs(puffs: PuffParams): boolean
	return share(puffs.share)
		and isCount(puffs.maxPerSong)
		and nonNegative(puffs.cooldown)
		and nonNegative(puffs.maxLate)
		and nonNegative(puffs.duration)
		and share(puffs.pulseIntensity)
		and share(puffs.impactIntensity)
end

local function validParams(params: AtmosphereParams): boolean
	for _, shape in params.presets do
		if not validShape(shape) then
			return false
		end
	end
	return nonNegative(params.sourceCap)
		and nonNegative(params.initialDensity)
		and positive(params.baselineResponseSeconds)
		and isCount(params.fadeSteps)
		and params.fadeSteps >= 1
		and nonNegative(params.transitionSeconds)
		and positive(params.noiseInterval)
		and finite(params.noiseDepth)
		and validPuffs(params.puffs)
end

local function validRow(row: AtmosphereRow, params: AtmosphereParams): boolean
	return params.presets[row.preset] ~= nil and nonNegative(row.multiplier) and positive(row.responseSeconds)
end

local function validSpans(spans: { AtmosphereSpan }, params: AtmosphereParams): boolean
	local reached = SONG_START
	for _, span in spans do
		if not (finite(span.startTime) and finite(span.endTime)) then
			return false
		end
		if span.startTime < reached or span.endTime <= span.startTime then
			return false
		end
		if span.row ~= nil and not validRow(span.row, params) then
			return false
		end
		local puffTimes: { number } = if span.puffTimes ~= nil then span.puffTimes else NO_TIMES
		for _, t in puffTimes do
			if not (t >= span.startTime and t < span.endTime) then
				return false
			end
		end
		reached = span.endTime
	end
	return true
end

local function validZones(zones: { AtmosphereZone }): boolean
	local ids: { [string]: boolean } = {}
	for _, zone in zones do
		if zone.id == "" or ids[zone.id] ~= nil or not nonNegative(zone.weight) or not finite(zone.bias) then
			return false
		end
		ids[zone.id] = true
	end
	return true
end

-- the walk's pieces in time order: the spans, the gaps before and between them, and the open stretch after the last
local function piecesOf(spans: { AtmosphereSpan }): { Piece }
	local pieces: { Piece } = {}
	local reached = SONG_START
	for i, span in spans do
		if span.startTime > reached then
			table.insert(pieces, { start = reached, finish = span.startTime, index = 0 })
		end
		table.insert(pieces, { start = span.startTime, finish = span.endTime, index = i })
		reached = span.endTime
	end
	table.insert(pieces, { start = reached, finish = nil, index = 0 })
	return pieces
end

local function targetOf(row: AtmosphereRow, params: AtmosphereParams): number
	return params.presets[row.preset].target * row.multiplier
end

-- the target pressure prepares for: the next span's when it starts where this one ends and has a row, else its own
local function nextTargetOf(spans: { AtmosphereSpan }, i: number, params: AtmosphereParams): number
	local span, nextSpan = spans[i], spans[i + 1]
	local row = span.row :: AtmosphereRow
	if nextSpan ~= nil and nextSpan.startTime == span.endTime and nextSpan.row ~= nil then
		return targetOf(nextSpan.row, params)
	end
	return targetOf(row, params)
end

type Builder = {
	times: { number },
	checkpoints: { number },
	sources: { number },
	losses: { number },
	phases: { number },
	drifts: { number },
	spanOf: { number },
}

local function newBuilder(): Builder
	return { times = {}, checkpoints = {}, sources = {}, losses = {}, phases = {}, drifts = {}, spanOf = {} }
end

-- appends one segment and returns the density and the drift phase at its end (unchanged for the open end)
local function addSegment(
	b: Builder,
	start: number,
	seconds: number,
	state: { density: number, phase: number },
	source: number,
	loss: number,
	drift: number,
	index: number
)
	table.insert(b.times, start)
	table.insert(b.checkpoints, state.density)
	table.insert(b.sources, source)
	table.insert(b.losses, loss)
	table.insert(b.phases, state.phase)
	table.insert(b.drifts, drift)
	table.insert(b.spanOf, index)
	state.density = RoomMath.densityAt(state.density, source, loss, seconds)
	state.phase += drift * seconds
end

local function walkSpan(
	b: Builder,
	spans: { AtmosphereSpan },
	piece: Piece,
	state: { density: number, phase: number },
	params: AtmosphereParams
)
	local span = spans[piece.index]
	local row = span.row :: AtmosphereRow
	local shape = params.presets[row.preset]
	local seconds = span.endTime - span.startTime
	local loss = 1 / row.responseSeconds
	local sources = RULES[row.preset]({
		initial = state.density,
		loss = loss,
		target = targetOf(row, params),
		seconds = seconds,
		nextTarget = nextTargetOf(spans, piece.index, params),
		cap = params.sourceCap,
		shape = shape,
		steps = params.fadeSteps,
	})
	local step = seconds / #sources
	for k, source in sources do
		local start = span.startTime + (k - 1) * step
		local length = if k == #sources then span.endTime - start else step
		addSegment(b, start, length, state, source, loss, shape.drift, piece.index)
	end
end

local function walk(spans: { AtmosphereSpan }, params: AtmosphereParams): Builder
	local b = newBuilder()
	local state = { density = params.initialDensity, phase = 0 }
	local baselineLoss = 1 / params.baselineResponseSeconds
	for _, piece in piecesOf(spans) do
		local span = if piece.index > 0 then spans[piece.index] else nil
		if span ~= nil and span.row ~= nil then
			walkSpan(b, spans, piece, state, params)
		else
			local seconds = if piece.finish ~= nil then piece.finish - piece.start else 0
			addSegment(b, piece.start, seconds, state, 0, baselineLoss, 0, 0)
		end
	end
	return b
end

-- each span's start and its lift and mistShare crossing (a span with no row holds 0, never read)
local function crossings(spans: { AtmosphereSpan }, params: AtmosphereParams)
	local starts, fromLift, toLift, fromMist, toMist = {}, {}, {}, {}, {}
	for i, span in spans do
		starts[i] = span.startTime
		local row = span.row
		local shape = if row ~= nil then params.presets[row.preset] else nil
		toLift[i] = if shape ~= nil then shape.lift else 0
		toMist[i] = if shape ~= nil then shape.mistShare else 0
		local previous = spans[i - 1]
		local adjacent = previous ~= nil and previous.row ~= nil and previous.endTime == span.startTime
		fromLift[i] = if adjacent then toLift[i - 1] else toLift[i]
		fromMist[i] = if adjacent then toMist[i - 1] else toMist[i]
	end
	return starts, fromLift, toLift, fromMist, toMist
end

-- each zone's noise knots over [0, the last span's end], the values Patterns.smoothNoise reads for the zone id
local function noiseKnots(zones: { AtmosphereZone }, spans: { AtmosphereSpan }, interval: number): { { number } }
	local last = spans[#spans]
	local finish = if last ~= nil then last.endTime else SONG_START
	local count = math.floor(finish / interval) + 2
	local knots = table.create(#zones)
	for z, zone in zones do
		local keyed = KeyedRandom.extend(KeyedRandom.EMPTY, zone.id)
		local values = table.create(count)
		for j = 0, count - 1 do
			values[j + 1] = KeyedRandom.toUnit(KeyedRandom.extend(keyed, KeyedRandom.fromInt(j)))
		end
		knots[z] = table.freeze(values)
	end
	return knots
end

local function puffId(spanIndex: number, ordinal: number): string
	return RoomNames.EventFamily.Puffs
		.. ID_SEPARATOR
		.. KeyedRandom.fromInt(spanIndex)
		.. ID_SEPARATOR
		.. KeyedRandom.fromInt(ordinal)
end

local function spanCandidates(span: AtmosphereSpan, i: number, puffs: PuffParams, out: { Candidate })
	local row = span.row
	if row == nil then
		return
	end
	if row.preset == PRESET.ImpactPlume then
		table.insert(out, { time = span.startTime, id = puffId(i, IMPACT_ORDINAL), intensity = puffs.impactIntensity })
	elseif row.preset == PRESET.PulseClouds and span.puffTimes ~= nil then
		for ordinal, t in span.puffTimes do
			local pick = KeyedRandom.unit({ puffs.seedKey, KeyedRandom.fromInt(i), KeyedRandom.fromInt(ordinal) })
			if pick < puffs.share then
				table.insert(out, { time = t, id = puffId(i, ordinal), intensity = puffs.pulseIntensity })
			end
		end
	end
end

local function compilePuffs(spans: { AtmosphereSpan }, puffs: PuffParams): { RoomEvent }
	local events: { RoomEvent } = {}
	if not puffs.enabled then
		return table.freeze(events)
	end
	local candidates: { Candidate } = {}
	for i, span in spans do
		spanCandidates(span, i, puffs, candidates)
	end
	table.sort(candidates, function(a: Candidate, b: Candidate): boolean
		if a.time ~= b.time then
			return a.time < b.time
		end
		return a.id < b.id
	end)
	local emitters = table.freeze(table.clone(puffs.emitterIds))
	local lastTime: number? = nil
	for _, c in candidates do
		local cooled = lastTime == nil or c.time - lastTime >= puffs.cooldown
		if #events < puffs.maxPerSong and cooled then
			table.insert(events, {
				id = c.id,
				time = c.time,
				maxLate = puffs.maxLate,
				recovery = ShowNames.Recovery.SkipOnSeek,
				family = RoomNames.EventFamily.Puffs,
				emitterIds = emitters,
				duration = puffs.duration,
				intensity = c.intensity,
				seed = KeyedRandom.hash({ puffs.seedKey, c.id }),
			})
			lastTime = c.time
		end
	end
	return table.freeze(events)
end

function Atmosphere.compile(input: CompileInput): Outcome<AtmosphereTrack>
	local spans, zones, params = input.spans, input.zones, input.params
	if not (validParams(params) and validSpans(spans, params) and validZones(zones)) then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local b = walk(spans, params)
	local starts, fromLift, toLift, fromMist, toMist = crossings(spans, params)
	local track: AtmosphereTrack = {
		times = table.freeze(b.times),
		checkpoints = table.freeze(b.checkpoints),
		sources = table.freeze(b.sources),
		losses = table.freeze(b.losses),
		phases = table.freeze(b.phases),
		drifts = table.freeze(b.drifts),
		spanOf = table.freeze(b.spanOf),
		spanStarts = table.freeze(starts),
		fromLift = table.freeze(fromLift),
		toLift = table.freeze(toLift),
		fromMist = table.freeze(fromMist),
		toMist = table.freeze(toMist),
		zones = table.freeze(table.clone(zones)),
		knots = table.freeze(noiseKnots(zones, spans, params.noiseInterval)),
		noiseInterval = params.noiseInterval,
		noiseDepth = params.noiseDepth,
		transitionSeconds = params.transitionSeconds,
		puffs = compilePuffs(spans, params.puffs),
	}
	return { ok = true, value = table.freeze(track) }
end

function Atmosphere.newSample(): AtmosphereSample
	return { density = 0, lift = 0, patchPhase = 0, mistShare = 0, role = RoomNames.ColourRole.Base }
end

-- the segment a song time falls in and the seconds into it; a time before 0 reads as 0
local function segmentAt(track: AtmosphereTrack, songTime: number): (number, number)
	local t = math.max(songTime, SONG_START)
	local k = math.max(BeatMap.bisectRight(track.times, t), 1)
	return k, t - track.times[k]
end

local function fieldAt(track: AtmosphereTrack, k: number, seconds: number): number
	return RoomMath.densityAt(track.checkpoints[k], track.sources[k], track.losses[k], seconds)
end

function Atmosphere.density(track: AtmosphereTrack, songTime: number): number
	local k, seconds = segmentAt(track, if finite(songTime) then songTime else SONG_START)
	return fieldAt(track, k, seconds)
end

-- the zone's value noise at a time inside the knots' span, the quintic blend of its two knots
local function noiseAt(track: AtmosphereTrack, zoneIndex: number, t: number): number
	local values = track.knots[zoneIndex]
	local index = math.min(math.floor(t / track.noiseInterval), #values - 2)
	local a, b = values[index + 1], values[index + 2]
	return a + (b - a) * Motion.smooth5(t / track.noiseInterval - index)
end

function Atmosphere.sample(
	track: AtmosphereTrack,
	zoneIndex: number,
	songTime: number,
	role: ColourRole,
	out: AtmosphereSample
): boolean
	local zone = track.zones[zoneIndex]
	if zone == nil or zoneIndex ~= math.floor(zoneIndex) or not finite(songTime) then
		return false
	end
	local k, seconds = segmentAt(track, songTime)
	local span = track.spanOf[k]
	if span == 0 then
		return false
	end
	local t = track.times[k] + seconds
	local transition = track.transitionSeconds
	local cross = if transition > 0 then Motion.smooth5((t - track.spanStarts[span]) / transition) else SHARE_MAX
	out.density = math.max(0, fieldAt(track, k, seconds) * zone.weight + zone.bias)
	out.lift = track.fromLift[span] + (track.toLift[span] - track.fromLift[span]) * cross
	out.mistShare = track.fromMist[span] + (track.toMist[span] - track.fromMist[span]) * cross
	out.patchPhase = track.phases[k] + track.drifts[k] * seconds + track.noiseDepth * noiseAt(track, zoneIndex, t)
	out.role = role
	return true
end

function Atmosphere.puffs(track: AtmosphereTrack): { RoomEvent }
	return track.puffs
end

return table.freeze(Atmosphere)
