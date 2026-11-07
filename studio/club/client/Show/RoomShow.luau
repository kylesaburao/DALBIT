--!strict
-- RoomShow: the room composer (brief 41 item 19). It ties the room families (lasers, architecture with its wash and
-- strobes, atmosphere, the special-effect events) to one track's score, compiled once per track, and evaluates the
-- frame's room outputs from a song time. Pure Luau: no Roblox API, no Kit and no venue names. Each family keeps its own
-- params, which the venue adapter fills from its Kit and passes in the config; the composer adds no tuning of its own.
--
--   RoomShow.compile(config: RoomConfig) -> Outcome<RoomShow>
--       builds, once per track, in this order:
--         - the cues: RoomCue.new(config.score, config.clock.map, config.rows);
--         - the semantic stream: Semantic.build of the analysis, clock, score, the track's cues and config.semantic.
--           Its peak events become RoomEvents' PeakMarks (energy the peak's, 0 when unknown);
--         - the rigs: Lasers.new(projectors) and ArchFields.new(domains), with ArchFields.checkParams on the arch params;
--         - the atmosphere: Atmosphere.compile over one span per cue of non-zero length (row nil for a cue with no
--           room row), each span's puffTimes the song times of config.atmosphere.puffBeats that fall inside it;
--         - the events: RoomEvents.compile over the cues' event rows and the peaks;
--         - the laser patterns: with lasers.params.patterns, PatternPlan.compile over the cues, the clock, the semantic
--           stream's major drops and config.hard (nil params: no plan, every cue plays its own look);
--         - the flash plan: every family's onsets (Lasers.onsets and ArchFields.onsets per cue with a row, at the beat
--           map's times, a pattern's span's own in place of its cue's look's over it; RoomEvents.onsets;
--           config.headOnsets, the heads' own, tagged heads) as FlashRequests to
--           FlashGuard.compile with config.flash. A request's id is its family and its onset's id (REQUEST_ID), so two
--           families' onset ids never collide. A second plan is compiled under reduced motion (nothing flashes);
--         - the gates, one per family: FlashGuard.gate(plan, family, config.flashTolerance) for the lasers, the
--           architecture (its evaluate and strobe) and the heads (headsGate, for the adapter to pass the heads'
--           evaluate). flashTolerance absorbs the gap between an onset's planned time
--           (the beat map's time of its beat) and the time a family rebuilds per frame from the frame's local beat
--           period; the adapter sets it under half the flash params' cluster window;
--         - events, the RoomEvents the guard accepts (RoomEvents.accept), and calmEvents, those under reduced motion
--           (no flash family's events); puffs, the atmosphere's. The adapter plays each list through EventCursor with
--           RoomEvents.cursorEvents and RoomEvents.byId, and picks events or calmEvents by its reduce-motion setting.
--       It fails with the first failing step's reason (Reason.InvalidInput for invalid input).
--   RoomShow.evaluate(show: RoomShow, songTime: number, inputs: RoomInputs) -> RoomRow?
--       fills show.output for the frame and returns the cue's room row, nil meaning no room intent this frame (a
--       BASELINE cue, a scene with no row, or a time outside the score): every has* flag is then false and strobe 0,
--       and the venue's own code runs. With a row it fills the context (RoomCue.fill), the laser frames
--       (Lasers.evaluate), the architecture frames (ArchFields.evaluate), the wash (ArchFields.wash), the strobe
--       strength (ArchFields.strobe) and one atmosphere sample per zone (Atmosphere.sample, role the wash's role, or
--       base when the wash has none; hasAtmosphere false for a venue with no zones). A has* flag is false when its family returned false on a row: an invalid row
--       or params, which the adapter warns about. Where the plan has a pattern at the frame's beat, its row is the one
--       the lasers evaluate. It allocates nothing (beyond what a family documents) and reads
--       and writes only what show holds, so two venues' shows evaluate independently.
--   RoomShow.requestId(family: RoomFamily, onsetId: string) -> string
--       the flash request id compile gives a family's onset, so FlashGuard.accepted(show.flash, id) reads its fate.
-- No module-level mutable state: everything mutable (the rigs, the output buffers) lives in the RoomShow compile
-- returns. ModuleScript at ReplicatedStorage.DalbitClub.Show.RoomShow. Mirror of studio/club/client/Show/RoomShow.luau.
local ArchFields = require("./ArchFields")
local Atmosphere = require("./Atmosphere")
local BeatMap = require("./BeatMap")
local FlashGuard = require("./FlashGuard")
local Lasers = require("./Lasers")
local PatternPlan = require("./PatternPlan")
local RoomCue = require("./RoomCue")
local RoomEvents = require("./RoomEvents")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local Semantic = require("./Semantic")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")
local TrackCues = require("./TrackCues")

type Outcome<T> = ShowTypes.Outcome<T>
type SceneId = ShowTypes.SceneId
type RoomRow = RoomTypes.RoomRow
type RoomCues = RoomTypes.RoomCues
type RoomInputs = RoomTypes.RoomInputs
type RoomContext = RoomTypes.RoomContext
type RoomFamily = RoomTypes.RoomFamily
type RoomEvent = RoomTypes.RoomEvent
type Onset = RoomTypes.Onset
type FlashRequest = RoomTypes.FlashRequest
type FlashPlan = RoomTypes.FlashPlan
type PeakMark = RoomTypes.PeakMark
type SemanticStream = RoomTypes.SemanticStream
type AtmosphereSpan = RoomTypes.AtmosphereSpan
type AtmosphereSample = RoomTypes.AtmosphereSample
type LaserFrame = RoomTypes.LaserFrame
type ArchFrame = RoomTypes.ArchFrame
type WashSample = RoomTypes.WashSample
type LaserRig = Lasers.LaserRig
type ArchRig = ArchFields.ArchRig
type AtmosphereTrack = Atmosphere.AtmosphereTrack

-- the venue's laser projectors and the laser looks' params
export type LaserConfig = { projectors: { RoomTypes.Projector }, params: RoomTypes.LaserParams }
-- the venue's architecture domains and the fields' params (checked at compile)
export type ArchConfig = { domains: { RoomTypes.ArchDomain }, params: RoomTypes.ArchParams }
-- the venue's atmosphere zones, its calibration, and the beat numbers a pulse_clouds puff may land on (the adapter
-- passes its clock's phrase or bar starts)
export type AtmosphereConfig = {
	zones: { RoomTypes.AtmosphereZone },
	params: RoomTypes.AtmosphereParams,
	puffBeats: { number },
}
-- the venue's event emitters and the event families' params
export type EventConfig = { emitters: RoomTypes.EventEmitters, params: RoomTypes.EventParams }

-- one track's composer input: the track's key, analysis, beat clock (Beat.build), score and track cues (nil: no drops,
-- so no peaks), each scene's room row, the semantic params, each family's venue values, the flash guard's params and
-- the gates' tolerance in seconds, and the heads' flash onsets from the heads' own compiler. hard: the track is in the
-- venue's hard set (nil: no), which the laser patterns read
export type RoomConfig = {
	trackKey: string,
	analysis: ShowTypes.TrackAnalysis,
	clock: RoomTypes.BeatClock,
	score: ShowTypes.ShowScore,
	trackCues: { TrackCues.Cue }?,
	rows: { [SceneId]: RoomRow },
	semantic: RoomTypes.SemanticParams,
	lasers: LaserConfig,
	arch: ArchConfig,
	atmosphere: AtmosphereConfig,
	events: EventConfig,
	flash: RoomTypes.FlashParams,
	flashTolerance: number,
	headOnsets: { ShowTypes.Onset },
	hard: boolean?,
}

-- the frame's room outputs, filled in place by evaluate: the context every family read, the laser and architecture
-- frames (the rigs' own tables), the wash, the strobe strength, one atmosphere sample per zone (in zone order), and
-- whether each family has intent this frame
export type RoomOutput = {
	context: RoomContext,
	lasers: { LaserFrame },
	arch: { ArchFrame },
	wash: WashSample,
	strobe: number,
	atmosphere: { AtmosphereSample },
	hasLasers: boolean,
	hasArch: boolean,
	hasWash: boolean,
	hasAtmosphere: boolean,
}

-- a compiled track, built only by compile. onsets[family] lists that family's flash onsets as compiled (before the
-- guard); flash and calmFlash are the guard's plans in normal and reduced motion
export type RoomShow = {
	cues: RoomCues,
	semantic: SemanticStream,
	flash: FlashPlan,
	calmFlash: FlashPlan,
	onsets: { [RoomFamily]: { Onset } },
	events: { RoomEvent },
	calmEvents: { RoomEvent },
	puffs: { RoomEvent },
	laserRig: LaserRig,
	archRig: ArchRig,
	atmosphereTrack: AtmosphereTrack,
	laserParams: RoomTypes.LaserParams,
	archParams: RoomTypes.ArchParams,
	patterns: PatternPlan.Plan?,
	laserGate: RoomTypes.FlashGate,
	archGate: RoomTypes.FlashGate,
	headsGate: RoomTypes.FlashGate,
	output: RoomOutput,
}

-- Data-only room payload. Rig templates contain static geometry and initial scratch, never live output.
export type PreparedRoom = {
	cues: RoomCues,
	semantic: SemanticStream,
	flash: FlashPlan,
	calmFlash: FlashPlan,
	onsets: { [RoomFamily]: { Onset } },
	events: { RoomEvent },
	calmEvents: { RoomEvent },
	puffs: { RoomEvent },
	laserRig: LaserRig,
	archRig: ArchRig,
	atmosphereTrack: AtmosphereTrack,
	laserParams: RoomTypes.LaserParams,
	archParams: RoomTypes.ArchParams,
	patterns: PatternPlan.Plan?,
	flashTolerance: number,
}

local FAMILY = RoomNames.RoomFamily
-- a flash request's id: its family, then its onset's id
local REQUEST_ID = "%s/%s"

local RoomShow = {}

-- a failed outcome of another type, carrying its reason
local function failWith<T>(reason: ShowTypes.Reason): Outcome<T>
	return { ok = false, reason = reason }
end

local function invalid<T>(): Outcome<T>
	return failWith(ShowNames.Reason.InvalidInput)
end

-- the semantic stream's peak events as RoomEvents' peaks
local function peakMarks(stream: SemanticStream): { PeakMark }
	local marks: { PeakMark } = {}
	for _, ev in Semantic.events(stream) do
		if ev.kind == RoomNames.SemanticKind.Peak then
			table.insert(marks, {
				time = ev.time,
				beat = ev.beat,
				energy = if ev.peak ~= nil then ev.peak else 0,
				major = ev.major == true,
				selected = ev.selected == true,
			})
		end
	end
	return marks
end

-- one span per cue of non-zero length, with the puff beats' times inside it
local function atmosphereSpans(cues: RoomCues, map: BeatMap.BeatMap, puffBeats: { number }): { AtmosphereSpan }
	local spans: { AtmosphereSpan } = {}
	for _, entry in cues.entries do
		if entry.endTime > entry.startTime then
			local times: { number } = {}
			for _, beat in puffBeats do
				local t = BeatMap.timeAt(map, beat)
				if t ~= nil and t >= entry.startTime and t < entry.endTime then
					table.insert(times, t)
				end
			end
			table.insert(spans, {
				startTime = entry.startTime,
				endTime = entry.endTime,
				row = if entry.row ~= nil then entry.row.atmosphere else nil,
				puffTimes = if #times > 0 then times else nil,
			})
		end
	end
	return spans
end

local function eventCues(cues: RoomCues): { RoomEvents.EventCue }
	local list: { RoomEvents.EventCue } = {}
	for _, entry in cues.entries do
		table.insert(list, {
			startBeat = entry.startBeat,
			endBeat = entry.endBeat,
			variation = entry.variation,
			row = if entry.row ~= nil then entry.row.events else nil,
		})
	end
	return list
end

-- the beat map's time of a beat; the cues' beats are finite (RoomCue.new), so a time always exists
local function beatTimeOf(map: BeatMap.BeatMap): (beat: number) -> number
	return function(beat: number): number
		local t = BeatMap.timeAt(map, beat)
		assert(t ~= nil, "RoomShow: a cue beat has no time")
		return t
	end
end

-- the lasers' onsets of a cue under the plan: its look's outside the plan's spans, each span's inside them
local function laserOnsets(
	config: RoomConfig,
	entry: RoomTypes.RoomCueEntry,
	own: RoomTypes.LaserRow,
	plan: PatternPlan.Plan,
	beatTime: (beat: number) -> number,
	out: { Onset }
)
	local params = config.lasers.params
	local listed: { Onset } = {}
	Lasers.onsets(own, params, entry.startBeat, entry.endBeat, beatTime, listed)
	local inside: { RoomTypes.LaserSpan } = {}
	for _, s in plan.spans do
		local span = s.row.span
		if span ~= nil and span.startBeat < entry.endBeat and span.endBeat > entry.startBeat then
			table.insert(inside, span)
			Lasers.onsets(s.row, params, span.startBeat, span.endBeat, beatTime, out)
		end
	end
	for _, onset in listed do
		local kept = true
		for _, span in inside do
			kept = kept and not (onset.time >= beatTime(span.startBeat) and onset.time < beatTime(span.endBeat))
		end
		if kept then
			table.insert(out, onset)
		end
	end
end

-- each family's onsets: the lasers' and the architecture's per cue with a row, the events', and the heads' passed in
local function familyOnsets(
	config: RoomConfig,
	cues: RoomCues,
	events: { RoomEvent },
	plan: PatternPlan.Plan?
): { [RoomFamily]: { Onset } }
	local beatTime = beatTimeOf(config.clock.map)
	local lasers: { Onset }, arch: { Onset }, eventOnsets: { Onset } = {}, {}, {}
	for _, entry in cues.entries do
		local row = entry.row
		if row ~= nil then
			if plan ~= nil then
				laserOnsets(config, entry, row.laser, plan, beatTime, lasers)
			else
				Lasers.onsets(row.laser, config.lasers.params, entry.startBeat, entry.endBeat, beatTime, lasers)
			end
			ArchFields.onsets(row.arch, config.arch.params, entry.startBeat, entry.endBeat, beatTime, arch)
		end
	end
	RoomEvents.onsets(events, config.events.params, eventOnsets)
	local heads: { Onset } = {}
	for _, onset in config.headOnsets do
		table.insert(heads, { id = onset.id, time = onset.time, priority = onset.priority })
	end
	return table.freeze({
		[FAMILY.Heads] = table.freeze(heads),
		[FAMILY.Lasers] = table.freeze(lasers),
		[FAMILY.Architecture] = table.freeze(arch),
		[FAMILY.Events] = table.freeze(eventOnsets),
	})
end

function RoomShow.requestId(family: RoomFamily, id: string): string
	return string.format(REQUEST_ID, family, id)
end
local requestId = RoomShow.requestId

local function flashRequests(onsets: { [RoomFamily]: { Onset } }): { FlashRequest }
	local requests: { FlashRequest } = {}
	for family: RoomFamily, list in onsets do
		for _, onset in list do
			table.insert(
				requests,
				{ time = onset.time, family = family, priority = onset.priority, id = requestId(family, onset.id) }
			)
		end
	end
	return requests
end

-- the events the plan accepts: every non-flash event, and a flash family's when its request was accepted
local function acceptedEvents(events: { RoomEvent }, params: RoomTypes.EventParams, plan: FlashPlan): { RoomEvent }
	local ids: { [string]: boolean } = {}
	for _, ev in events do
		if FlashGuard.accepted(plan, requestId(FAMILY.Events, ev.id)) then
			ids[ev.id] = true
		end
	end
	return RoomEvents.accept(events, params, ids)
end

local function newOutput(laserRig: LaserRig, archRig: ArchRig, zoneCount: number): RoomOutput
	local samples: { AtmosphereSample } = {}
	for _ = 1, zoneCount do
		table.insert(samples, Atmosphere.newSample())
	end
	return {
		context = {
			songTime = 0,
			beat = 0,
			beatSeconds = 0,
			cueStartBeat = 0,
			cueEndBeat = 0,
			variation = 0,
			accent = RoomNames.Accent.AccentA,
			allAccent = false,
			energy = 0,
			reduceMotion = false,
			flashMaxRate = 0,
		},
		lasers = Lasers.frames(laserRig),
		arch = ArchFields.frames(archRig),
		wash = { role = RoomNames.ColourRole.Base, mix = 0 },
		strobe = 0,
		atmosphere = samples,
		hasLasers = false,
		hasArch = false,
		hasWash = false,
		hasAtmosphere = false,
	}
end

-- the track's parts that don't depend on the flash plan
type Parts = {
	cues: RoomCues,
	semantic: SemanticStream,
	laserRig: LaserRig,
	archRig: ArchRig,
	archParams: RoomTypes.ArchParams,
	atmosphereTrack: AtmosphereTrack,
	events: { RoomEvent },
	patterns: PatternPlan.Plan?,
}

-- the semantic stream's major drops' beats
local function majorBeats(stream: SemanticStream): { number }
	local beats: { number } = {}
	for _, ev in Semantic.events(stream) do
		if ev.kind == RoomNames.SemanticKind.Peak and ev.major == true then
			table.insert(beats, ev.beat)
		end
	end
	return beats
end

local function compileParts(config: RoomConfig): Outcome<Parts>
	local cues = RoomCue.new(config.score, config.clock.map, config.rows)
	if not cues.ok then
		return failWith(cues.reason)
	end
	local semantic = Semantic.build({
		analysis = config.analysis,
		clock = config.clock,
		score = config.score,
		cues = config.trackCues,
		params = config.semantic,
	})
	if not semantic.ok then
		return failWith(semantic.reason)
	end
	local laserRig = Lasers.new(config.lasers.projectors)
	local archRig = ArchFields.new(config.arch.domains)
	local archParams = ArchFields.checkParams(config.arch.params)
	if not laserRig.ok then
		return failWith(laserRig.reason)
	elseif not archRig.ok then
		return failWith(archRig.reason)
	elseif not archParams.ok then
		return failWith(archParams.reason)
	end
	local a = config.atmosphere
	local track = Atmosphere.compile({
		spans = atmosphereSpans(cues.value, config.clock.map, a.puffBeats),
		zones = a.zones,
		params = a.params,
	})
	if not track.ok then
		return failWith(track.reason)
	end
	local events = RoomEvents.compile({
		trackKey = config.trackKey,
		cues = eventCues(cues.value),
		peaks = peakMarks(semantic.value),
		emitters = config.events.emitters,
		params = config.events.params,
	})
	if not events.ok then
		return failWith(events.reason)
	end
	local patterns: PatternPlan.Plan? = nil
	local patternParams = config.lasers.params.patterns
	if patternParams ~= nil then
		local plan = PatternPlan.compile({
			analysis = config.analysis,
			clock = config.clock,
			cues = cues.value,
			peakBeats = majorBeats(semantic.value),
			hard = config.hard == true,
			params = patternParams,
			maxRate = config.flash.maxRate,
		})
		if not plan.ok then
			return failWith(plan.reason)
		end
		patterns = plan.value
	end
	return {
		ok = true,
		value = {
			cues = cues.value,
			semantic = semantic.value,
			laserRig = laserRig.value,
			archRig = archRig.value,
			archParams = archParams.value,
			atmosphereTrack = track.value,
			events = events.value,
			patterns = patterns,
		},
	}
end

function RoomShow.compile(config: RoomConfig): Outcome<RoomShow>
	if not (BeatMap.isFinite(config.flashTolerance) and config.flashTolerance >= 0) then
		return invalid()
	end
	local made = compileParts(config)
	if not made.ok then
		return failWith(made.reason)
	end
	local parts = made.value
	local onsets = familyOnsets(config, parts.cues, parts.events, parts.patterns)
	local requests = flashRequests(onsets)
	local plan = FlashGuard.compile(requests, config.flash, false)
	local calmPlan = FlashGuard.compile(requests, config.flash, true)
	if not plan.ok then
		return failWith(plan.reason)
	elseif not calmPlan.ok then
		return failWith(calmPlan.reason)
	end
	local tolerance = config.flashTolerance
	local show: RoomShow = {
		cues = parts.cues,
		semantic = parts.semantic,
		flash = plan.value,
		calmFlash = calmPlan.value,
		onsets = onsets,
		events = acceptedEvents(parts.events, config.events.params, plan.value),
		calmEvents = acceptedEvents(parts.events, config.events.params, calmPlan.value),
		puffs = Atmosphere.puffs(parts.atmosphereTrack),
		laserRig = parts.laserRig,
		archRig = parts.archRig,
		atmosphereTrack = parts.atmosphereTrack,
		laserParams = config.lasers.params,
		archParams = parts.archParams,
		patterns = parts.patterns,
		laserGate = FlashGuard.gate(plan.value, FAMILY.Lasers, tolerance),
		archGate = FlashGuard.gate(plan.value, FAMILY.Architecture, tolerance),
		headsGate = FlashGuard.gate(plan.value, FAMILY.Heads, tolerance),
		output = newOutput(parts.laserRig, parts.archRig, #config.atmosphere.zones),
	}
	return { ok = true, value = table.freeze(show) }
end

function RoomShow.prepare(config: RoomConfig): Outcome<PreparedRoom>
	local made = RoomShow.compile(config)
	if not made.ok then
		return failWith(made.reason)
	end
	return { ok = true, value = RoomShow.export(made.value, config.flashTolerance) }
end

function RoomShow.export(r: RoomShow, flashTolerance: number): PreparedRoom
	return {
		cues = r.cues,
		semantic = r.semantic,
		flash = r.flash,
		calmFlash = r.calmFlash,
		onsets = r.onsets,
		events = r.events,
		calmEvents = r.calmEvents,
		puffs = r.puffs,
		laserRig = r.laserRig,
		archRig = r.archRig,
		atmosphereTrack = r.atmosphereTrack,
		laserParams = r.laserParams,
		archParams = r.archParams,
		patterns = r.patterns,
		flashTolerance = flashTolerance,
	}
end

local function freshLaser(template: LaserRig): LaserRig
	local rig = table.clone(template)
	rig.frames = {}
	for i, frame in template.frames do
		local copy = table.clone(frame)
		copy.rays = {}
		copy.shape = nil
		for j, ray in frame.rays do
			copy.rays[j] = table.clone(ray)
		end
		rig.frames[i] = copy
	end
	rig.shapes = {}
	for j, shape in template.shapes do
		rig.shapes[j] = table.clone(shape)
	end
	rig.litCounts = table.clone(template.litCounts)
	rig.extras = table.clone(template.extras)
	rig.phaseOffsets = table.clone(template.phaseOffsets)
	rig.swaps = table.clone(template.swaps)
	rig.chaseOffsetsShared = table.clone(template.chaseOffsetsShared)
	rig.chaseStridesShared = table.clone(template.chaseStridesShared)
	rig.chaseOffsetsOwn = table.clone(template.chaseOffsetsOwn)
	rig.chaseStridesOwn = table.clone(template.chaseStridesOwn)
	rig.policy = table.clone(template.policy)
	rig.sample = table.clone(template.sample)
	rig.state = table.clone(template.state)
	return rig
end

local function freshArch(template: ArchRig): ArchRig
	local rig = table.clone(template)
	rig.state = table.clone(template.state)
	rig.frames = {}
	for i, frame in template.frames do
		rig.frames[i] = {
			domainId = frame.domainId,
			levels = table.clone(frame.levels),
			accentShares = table.clone(frame.accentShares),
		}
	end
	return rig
end

function RoomShow.hydrate(data: PreparedRoom): RoomShow
	local laserRig, archRig = freshLaser(data.laserRig), freshArch(data.archRig)
	return table.freeze({
		cues = data.cues,
		semantic = data.semantic,
		flash = data.flash,
		calmFlash = data.calmFlash,
		onsets = data.onsets,
		events = data.events,
		calmEvents = data.calmEvents,
		puffs = data.puffs,
		laserRig = laserRig,
		archRig = archRig,
		atmosphereTrack = data.atmosphereTrack,
		laserParams = data.laserParams,
		archParams = data.archParams,
		patterns = data.patterns,
		laserGate = FlashGuard.gate(data.flash, FAMILY.Lasers, data.flashTolerance),
		archGate = FlashGuard.gate(data.flash, FAMILY.Architecture, data.flashTolerance),
		headsGate = FlashGuard.gate(data.flash, FAMILY.Heads, data.flashTolerance),
		output = newOutput(laserRig, archRig, #data.atmosphereTrack.zones),
	})
end

local function noIntent(out: RoomOutput)
	out.hasLasers = false
	out.hasArch = false
	out.hasWash = false
	out.hasAtmosphere = false
	out.strobe = 0
end

function RoomShow.evaluate(show: RoomShow, songTime: number, inputs: RoomInputs): RoomRow?
	local out = show.output
	local row = RoomCue.fill(show.cues, songTime, inputs, out.context)
	if row == nil then
		noIntent(out)
		return nil
	end
	local ctx = out.context
	local arch = show.archParams
	local plan = show.patterns
	local pattern = if plan ~= nil then PatternPlan.rowAt(plan, ctx.beat) else nil
	local laser = if pattern ~= nil then pattern else row.laser
	out.hasLasers = Lasers.evaluate(show.laserRig, laser, ctx, show.laserParams, show.laserGate)
	out.hasArch = ArchFields.evaluate(show.archRig, row.arch, ctx, arch, show.archGate)
	out.hasWash = ArchFields.wash(row.arch, ctx, arch, out.wash)
	out.strobe = ArchFields.strobe(row.arch, ctx, arch, show.archGate)
	local role: RoomTypes.ColourRole = if out.hasWash then out.wash.role else RoomNames.ColourRole.Base
	local all = #out.atmosphere > 0
	for z, sample in out.atmosphere do
		if not Atmosphere.sample(show.atmosphereTrack, z, songTime, role, sample) then
			all = false
		end
	end
	out.hasAtmosphere = all
	return row
end

return table.freeze(RoomShow)
