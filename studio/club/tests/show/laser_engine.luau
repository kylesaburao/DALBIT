--!strict
-- Offline checks for the laser engine (studio/club/client/Show/Laser/LaserEngine.luau and its parts, brief 51 items 1,
-- 22, 46, 51, 59, 61, 69 and 92; brief 55 items 2, 3, 9, 18 and 19) on its logic, one check per rule the user answered
-- (item 88): the beam limits, the clearance and the rig, the still limit, bar-line changes, no random draw, the flash
-- cap, high energy lit, and each section class's level and cap (calm, groove, build, drop) with the calm sweep. The venues: the stadium's
-- input as the game builds it (LaserVenueInput.stadium on the real SeoulShowPlan and Kit) and
-- the fixture's "ECLIPSE built" case (its Booth and Walls sets Live, the fixture's anchors). The tracks: one EDM and
-- one techno track of each venue's lists (TrackData), not every track. Each check names the failure it catches. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_engine.luau kit studio/npc/tests/kit.luau \
--     studio/club/client/Show/Laser/LaserFrame.luau studio/club/client/Show/Laser/LaserDraw.luau \
--     studio/club/client/Show/Laser/LaserField.luau studio/club/client/Show/Laser/LaserNames.luau \
--     studio/club/client/Show/Laser/LaserAimWorld.luau studio/club/client/Show/Laser/LaserFanMoves.luau \
--     studio/club/client/Show/Laser/LaserGroupShapes.luau studio/club/client/Show/Laser/LaserVenueShapes.luau \
--     studio/club/client/Show/Laser/LaserHeadroom.luau studio/club/client/Show/Laser/SectionMap.luau \
--     studio/club/client/Show/BeatMap.luau studio/club/client/Show/Beat.luau studio/club/client/Show/Energy.luau \
--     studio/club/client/Show/RoomTypes.luau studio/club/client/Show/RoomNames.luau \
--     studio/club/client/Show/ShowNames.luau studio/club/client/Show/ShowTypes.luau studio/club/client/Show/Vec.luau \
--     studio/club/client/LaserScan.luau studio/club/client/RigTypes.luau \
--     studio/club/client/Show/Laser/LaserEngine.luau studio/club/client/Show/Laser/LaserPlan.luau \
--     studio/club/client/Show/Laser/LaserScore.luau studio/club/client/Show/KeyedRandom.luau \
--     studio/club/client/Show/Laser/EnergyStep.luau studio/club/client/Show/Laser/LaserFit.luau \
--     studio/club/client/Show/Laser/LaserFieldTypes.luau studio/club/client/Show/Laser/LaserFieldLayout.luau \
--     studio/club/client/Show/Laser/LaserFieldPut.luau studio/club/client/Show/Laser/LaserFieldTiming.luau \
--     studio/club/client/Show/Laser/LaserPlanRig.luau studio/club/client/Show/Laser/LaserPlanLayers.luau \
--     studio/club/client/Show/Laser/LaserPlanSteps.luau studio/club/client/Show/Laser/LaserPlanFallbacks.luau \
--     studio/club/client/Show/Laser/LaserPlanEpochs.luau studio/club/client/Show/Laser/LaserPlanOnsets.luau \
--     studio/club/client/Show/Laser/LaserChaseShapes.luau studio/club/client/Show/Laser/LaserSnapShapes.luau \
--     studio/club/client/Show/Laser/LaserFire.luau studio/club/client/Show/Laser/LaserSync.luau \
--     studio/club/client/Show/Laser/LaserChaseCommon.luau studio/club/client/Show/Laser/LaserChaseRuns.luau \
--     studio/club/client/Show/Laser/LaserChaseFalls.luau
-- The runner passes Kit's source, the Roblox stubs' host and those modules' texts in as `...` (SCANNED below names them
-- in that order). It prints one line per check, INFO lines with the measurements, and the totals; it exits with an
-- error when a check fails.
-- The frame checks sample each track a step of item 27's fast chase step apart (Kit.LaserEngine.Score.ChaseStep.Fast
-- of a bar), from its first downbeat to its end:
--   - beam limits (items 1, 51 and 92): beams lit at once at most the venue's cap (Engine.BeamCap) outside a peak
--     drop's burst bar and a drop downbeat's whole-rig hit (brief 76 item 17, Step.hit); every shape's members are the layout's (the live lasers, the core for a roof shape), the
--     halo's less each laser whose halo point opposite stands behind it (it can never light the halo; kept, the calm
--     rule's thinning picks it and a halo stretch can go dark, as StadiumDreamySynthHouse's opening did);
--   - clearance and the rig (items 46 and 69): every lit beam's target keeps LaserHeadroom's rule from its lens (over the
--     crowd's clearance, under the ring rig, a roof beam through a gap);
--   - the still limit (brief 55 item 19, with item 15: a hold ends by a step, never a blank): no lit beam still (its
--     direction exactly unchanged from sample to sample) longer than Score.HoldBeats; a layer dark by design at any
--     probe since the last sample (brief 76 item 3: the strobe lattice between flashes, LaserSnapShapes.darkByDesign,
--     probed every DARK_PROBE_BEATS) starts its runs again;
--   - high energy (brief 55 item 2): every frame of a build, a drop or a high bar lights a beam, but a build's dark beat,
--     a fired stretch's frames between its bursts (brief 76 item 2: LaserFire.isOn), the one off frame the engine keeps
--     between two bursts (brief 76 item 24: partedBursts) and a stretch whose hero is dark by design, its accent dark
--     with it (brief 76 item 14: the shockwave past its opening);
--   - calm sections (brief 55 items 3 and 9): every frame of a calm section, intro or rest lights a beam, at most
--     Engine.CalmBeams, at most one per laser (a venue-wide sheet or halo), and every such stretch turns once in
--     Shapes.TurnBars.Soft bars (a slow sheet's or halo's sweep);
--   - the groove (brief 55 item 18, brief 76 item 16): every frame of a main section lights a fan or group shape, either
--     at most Engine.GrooveBeams beams all from one neighbour group, or, for a fan move while Engine.MainAllLasers holds,
--     one beam per laser on lasers of every group (the cap above holding the count);
--   - builds (brief 55 item 18): a fan or group shape, within the cap (the beam limits above); drops alone may light a
--     venue-wide shape on every laser, to the cap;
--   - drops (items 1 and 29, brief 55 item 25), on every track of each venue's lists: a drop's hero lights beams, its
--     accent keeps within Engine.AccentShare of the cap, and a roof hero lights one beam per laser within the cap, as a
--     forced roof shape does (brief 55 item 27);
--   - bar lines (items 16, 41 and 92): the hero and accent shapes change only on bar lines (the burst's star to sunburst
--     on its second beat aside); Out.epoch changes only where the shapes may (bar lines and the burst's turn), and
--     wherever they do; BeamOut.layer names the layer that lit each beam; a STAFF force's start and end move the epoch;
--   - no random draw (item 59): no random source in LaserFrame's require graph, none but LaserScore's keyed pick in
--     LaserEngine's, and two compiles of one track give the same frames;
--   - the flash cap (item 61): REDUCE MOTION's frames hold no flash, a gate that refuses every onset leaves no flash,
--     and the onsets come in time order in the flash guard's form;
--   - firing (brief 76 items 1, 2, 5, 7, 17 and 24), on each venue's first track: the engine's flash floors are
--     LaserFire.floors at the track's fastest beat and every fired stretch's bursts hold at its own (HoldFrames, a drop's
--     first bar PeakHoldFrames) and keep the flash gap; REDUCE MOTION's frames are never chopped
--     dark; every white drop's downbeat is a white hit on every lit beam, on the whole rig's lasers that can aim (Step.hit,
--     built whenever Engine.DownbeatHitWholeRig and the stretch has a hero); no frame outside a drop flashes; through the flash guard's plan of the track's
--     onsets (FlashGuard, Kit.ClubLife.Show.Flash's MaxRate and Tolerance) and its gate, frames a 1/SUB_BEATS beat apart
--     show no laser lighting up again sooner than 1 / MaxRate after it last lit up, less one frame's length (the
--     sampling's own resolution), and a gate that refuses every onset leaves every fired stretch's chopped lasers dark;
--     with no room show (ctx.steady, brief 76 item 22) no fired stretch's laser is chopped dark, flashes or flares;
--   - slow frames (brief 76 item 24): the stadium techno track's first drop driven at 12, 17, 30 and 60 frames a second:
--     every laser it lights shows both lit and dark frames, and none stays lit longer than a burst gap, two frames and a
--     downbeat hit (the hit runs into the burst after it; one frame is slack for a flash of about 3 frames);
--   - group_chase's lone lasers (item 24): in EclipseTechnoPulse's group_chase build, a laser alone in its group shows
--     both lit and dark frames within every two chase steps;
--   - a STAFF force at the room level with no shape (item 21) draws each stretch's room shape and lights a beam.
local kitSrc, stubsSrc = ...
local scanned = { select(3, ...) }
local BeatMap = require("../../client/Show/BeatMap")
local CueMaps = require("../../client/CueMaps")
local FlashGuard = require("../../client/Show/FlashGuard")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserHeadroom = require("../../client/Show/Laser/LaserHeadroom")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserFrame = require("../../client/Show/Laser/LaserFrame")
local LaserSnapShapes = require("../../client/Show/Laser/LaserSnapShapes")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local LaserVenueShapes = require("../../client/Show/Laser/LaserVenueShapes")
local RigTypes = require("../../client/RigTypes")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Shapes = require("./fixtures/lasershapes")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Engine = LaserEngine.Engine
type Rig = LaserEngine.Rig

-- the modules passed in after Kit and the stubs, in the command's order, by their path under studio/club/client
local SCANNED = {
	"Show/Laser/LaserFrame",
	"Show/Laser/LaserDraw",
	"Show/Laser/LaserField",
	"Show/Laser/LaserNames",
	"Show/Laser/LaserAimWorld",
	"Show/Laser/LaserFanMoves",
	"Show/Laser/LaserGroupShapes",
	"Show/Laser/LaserVenueShapes",
	"Show/Laser/LaserHeadroom",
	"Show/Laser/SectionMap",
	"Show/BeatMap",
	"Show/Beat",
	"Show/Energy",
	"Show/RoomTypes",
	"Show/RoomNames",
	"Show/ShowNames",
	"Show/ShowTypes",
	"Show/Vec",
	"LaserScan",
	"RigTypes",
	"Show/Laser/LaserEngine",
	"Show/Laser/LaserPlan",
	"Show/Laser/LaserScore",
	"Show/KeyedRandom",
	"Show/Laser/EnergyStep",
	"Show/Laser/LaserFit",
	"Show/Laser/LaserFieldTypes",
	"Show/Laser/LaserFieldLayout",
	"Show/Laser/LaserFieldPut",
	"Show/Laser/LaserFieldTiming",
	"Show/Laser/LaserPlanRig",
	"Show/Laser/LaserPlanLayers",
	"Show/Laser/LaserPlanSteps",
	"Show/Laser/LaserPlanFallbacks",
	"Show/Laser/LaserPlanEpochs",
	"Show/Laser/LaserPlanOnsets",
	"Show/Laser/LaserChaseShapes",
	"Show/Laser/LaserSnapShapes",
	"Show/Laser/LaserFire",
	"Show/Laser/LaserSync",
	"Show/Laser/LaserChaseCommon",
	"Show/Laser/LaserChaseRuns",
	"Show/Laser/LaserChaseFalls",
}
-- the text a random source needs; the keyed pick (KeyedRandom) is allowed in compile's graph only (item 59)
local RANDOM_TEXT = { "math%.random", "Random%.new" }
local KEYED = "Show/KeyedRandom"

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local ENGINE = Kit.LaserEngine
local TUNING: LaserDraw.Tuning = ENGINE.Engine
local BAR_BEATS: number = ENGINE.Sections.BarBeats
-- the checks' sample step in beats: item 27's fast chase step (a share of a bar), the finest step a shape moves on
local STEP_BEATS: number = ENGINE.Score.ChaseStep.Fast * BAR_BEATS
local SNAP: LaserSnapShapes.Tuning = ENGINE.Shapes.Room.Snap
-- the still check's probe step for a layer dark by design between samples, in beats: half the strobe lattice's least
-- dark span, the share of its least gap (Lattice.EveryBeats) a flash leaves off (1 - Engine.Fire.OnShare: brief 76
-- item 24's hold lengthens a flash to at most OnShare of its gap), so no dark span falls between two probes
local DARK_PROBE_BEATS: number = SNAP.Lattice.EveryBeats * (1 - TUNING.Fire.OnShare) / 2
local LAYERS = LaserEngine.Layers
local GENRE = LaserNames.Genre
local LEVEL = LaserNames.Level
local SHAPE = LaserNames.Shape
local warned: { [string]: number } = {}
local function warn(reason: string, detail: string?)
	warned[reason] = (warned[reason] or 0) + 1
	local _ = detail
end

-- no random draw (item 59): the require graphs
do
	local texts: { [string]: string } = {}
	for k, path in SCANNED do
		texts[path] = scanned[k]
	end
	local function resolve(from: string, rel: string): string
		local parts = string.split(from, "/")
		table.remove(parts)
		for _, piece in string.split(rel, "/") do
			if piece == ".." then
				table.remove(parts)
			elseif piece ~= "." then
				table.insert(parts, piece)
			end
		end
		return table.concat(parts, "/")
	end
	-- every module reachable from root (paths), and the ones whose text wasn't passed in
	local function graph(root: string): ({ string }, { string })
		local seen, list, missing = {}, {}, {}
		local stack = { root }
		while #stack > 0 do
			local path = table.remove(stack) :: string
			if not seen[path] then
				seen[path] = true
				table.insert(list, path)
				local text = texts[path]
				if text == nil then
					table.insert(missing, path)
				else
					for rel in string.gmatch(text, 'require%("([^"]+)"%)') do
						table.insert(stack, resolve(path, rel))
					end
				end
			end
		end
		return list, missing
	end
	-- the modules of a graph holding a random source (the keyed pick counting as one unless allowed)
	local function random(list: { string }, keyed: boolean): { string }
		local out = {}
		for _, path in list do
			local found = path == KEYED and not keyed
			for _, pattern in RANDOM_TEXT do
				found = found or string.find(texts[path] or "", pattern) ~= nil
			end
			if found then
				table.insert(out, path)
			end
		end
		return out
	end
	local frameGraph, frameMissing = graph(SCANNED[1])
	local engineGraph, engineMissing = graph("Show/Laser/LaserEngine")
	local inFrame, inEngine = random(frameGraph, false), random(engineGraph, true)
	check(#frameMissing == 0, `every module LaserFrame requires is scanned {table.concat(frameMissing, ", ")}`)
	check(#engineMissing == 0, `every module LaserEngine requires is scanned {table.concat(engineMissing, ", ")}`)
	check(#inFrame == 0, `no random source in LaserFrame's require graph (item 59) {table.concat(inFrame, ", ")}`)
	check(
		#inEngine == 0,
		`no random draw in LaserEngine's graph but LaserScore's keyed pick (item 59) {table.concat(inEngine, ", ")}`
	)
end

-- each venue's case from the shapes fixture: today's live sets, real emitters, the fixture's anchors
local CASES: { [string]: Shapes.Case } = {}
for _, case in Shapes.cases(Kit, Plan, warn) do
	CASES[case.name] = case
end

type Venue = { id: string, name: string, rig: Rig, keys: { string } }
-- a Kit.ShowVenues entry's fields read here
type KitVenue = { Id: string, Lists: { Club: string, Hard: string } }

local function rigInput(venue: KitVenue, case: Shapes.Case, anchors: RigTypes.Anchors): LaserEngine.RigInput
	local layout = case.build()
	return {
		venue = venue.Id,
		emitters = layout.emitters,
		anchors = anchors,
		rig = layout.rig,
		names = Kit.LaserRigNames,
		spans = case.spans,
		shapes = ENGINE.Shapes,
		tuning = TUNING,
		barBeats = BAR_BEATS,
		warn = warn,
	}
end

local function rigOf(name: string, input: LaserEngine.RigInput): Rig
	local outcome = LaserEngine.rig(input)
	assert(outcome.ok, "the engine refused the venue " .. name)
	return outcome.value
end

-- one EDM and one techno track of the venue's lists (the first of each, in list order)
local function tracksOf(venue: KitVenue): { string }
	local keys, taken = {}, {}
	for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
		for _, key in list do
			local techno = string.find(key, Kit.LaserTracks.TechnoMarker, 1, true) ~= nil
			local genre = if techno then GENRE.Techno else GENRE.Edm
			if TrackData[key] ~= nil and not taken[genre] then
				taken[genre] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- the stadium's name in the checks' lines
local STADIUM_NAME = "stadium today"
local VENUES: { Venue } = {}
do
	local stadium, eclipse = Kit.ShowVenues.hanmadang, Kit.ShowVenues.eclipse
	local eCase = CASES["ECLIPSE built"]
	local eAnchors = eCase.build().anchors
	local sRig = rigOf(STADIUM_NAME, LaserVenueInput.stadium(SeoulShowPlan, Kit, stadium.Id, warn))
	local eRig = rigOf(eCase.name, rigInput(eclipse, eCase, eAnchors))
	table.insert(VENUES, { id = stadium.Id, name = STADIUM_NAME, rig = sRig, keys = tracksOf(stadium) })
	table.insert(VENUES, { id = eclipse.Id, name = eCase.name, rig = eRig, keys = tracksOf(eclipse) })
end

-- beam limits (items 1, 51 and 92): every shape's members are the layout's (the core for a roof shape), the halo's
-- less the lasers it is left out of, the most beams one lights its members' fan (1 for a one-beam shape). The left-out
-- rule, from the anchors here: a laser is left out of the halo when the halo's point opposite it (its fan's middle)
-- stands behind it (LaserField.ahead); the failure it catches is a halo candidate that can never light it, which the
-- calm rule's thinning can pick so the halo stretch stays dark, or a laser left out that can light it
local function haloAhead(layout: LaserField.Layout, i: number): boolean
	local halo, a = layout.anchors.halo, layout.azimuth[i] + math.pi
	return LaserField.ahead(layout, i, halo.centre.x + halo.rx * math.cos(a), halo.centre.y + halo.ry * math.sin(a))
end
local ROOF: { [string]: boolean }, ONE_BEAM: { [string]: boolean } = {}, {}
for shape in LaserVenueShapes.Roof do
	ROOF[shape] = true
end
for shape in LaserVenueShapes.OneBeam do
	ONE_BEAM[shape] = true
end
for _, venue in VENUES do
	local layout, ok, shapes = venue.rig.layout, true, 0
	local leftOut: { string } = {}
	for _, i in layout.order do
		if not haloAhead(layout, i) then
			table.insert(leftOut, layout.emitters[i].id)
		end
	end
	print(`INFO {venue.name}: left out of the halo, its point opposite behind them: {table.concat(leftOut, " ")}`)
	for _, found in venue.rig.members do
		shapes += 1
		local atVenue = found.level == LEVEL.Venue
		local want: { number } = if atVenue and ROOF[found.shape] then layout.core else layout.order
		if atVenue and found.shape == SHAPE.Halo then
			local kept: { number } = {}
			for _, i in want do
				if haloAhead(layout, i) then
					table.insert(kept, i)
				end
			end
			want = kept
		end
		local most = 0
		for _, i in want do
			local _, n = LaserField.fanBeams(layout, i)
			most = math.max(most, n)
		end
		-- a room shape lights one beam per laser too (brief 76 item 12: LaserDraw.oneBeam)
		if (atVenue and ONE_BEAM[found.shape]) or LaserDraw.oneBeam(found.shape) then
			most = math.min(most, 1)
		end
		ok = ok and table.concat(found.members, " ") == table.concat(want, " ") and found.perEmitter == most
	end
	check(
		ok and shapes > 0,
		`{venue.name}: every shape's members are the layout's, less the halo's left-out lasers, with its beams per laser`
	)
end

local CUE_PARAMS = CueMaps.params(Kit.ClubLife.Show.Cues)

local function compile(venue: Venue, key: string): Engine
	local analysis: ShowTypes.TrackAnalysis = TrackData[key]
	local map = BeatMap.fromAnalysis(analysis)
	assert(map.ok, "no beat map for " .. key)
	local peaks: { number } = {}
	for _, cue in TrackCues.fromAnalysis(analysis, CUE_PARAMS) do
		local beat = if cue.peak then BeatMap.beatAt(map.value, cue.t) else nil
		if beat ~= nil then
			table.insert(peaks, beat)
		end
	end
	local outcome = LaserEngine.compile({
		rig = venue.rig,
		analysis = analysis,
		bpm = BeatMap.meanBpm(analysis) or 0,
		peakBeats = peaks,
		tracks = Kit.LaserTracks,
		sections = ENGINE.Sections,
		score = ENGINE.Score,
		sweepBars = ENGINE.Score.ShapeBars.Default,
	})
	assert(outcome.ok, "compile refused " .. key)
	return outcome.value
end

local function isBarStart(engine: Engine, beat: number): boolean
	return table.find(engine.barStarts, beat) ~= nil
end

local function stepAt(engine: Engine, beat: number): LaserDraw.Step?
	for _, step in engine.steps do
		if beat >= step.startBeat and beat < step.endBeat then
			return step
		end
	end
	return nil
end

-- whether a beat is past the beam cap by rule: in a peak drop's burst bar, or a drop downbeat's whole-rig hit (brief 76
-- item 17: the stretch's hit layer, for its first HitBeats of a bar)
local function inBurst(engine: Engine, step: LaserDraw.Step?, beat: number): boolean
	if step == nil then
		return false
	end
	if step.star ~= nil and beat < engine.bars[step.startBar].endBeat then
		return true
	end
	local bar = engine.bars[BeatMap.bisectRight(engine.barStarts, beat)]
	return step.hit ~= nil and bar ~= nil and beat - bar.startBeat < engine.hitBeats
end

-- whether the frame just evaluated falls between a fired stretch's bursts (brief 76 item 2), its frame engine.frame
local function betweenBursts(engine: Engine, step: LaserDraw.Step): boolean
	return step.fire ~= nil and not LaserFire.isOn(TUNING.Fire, step.fire, engine.frame)
end

-- whether the frame just evaluated is the off frame the engine's shown-burst rule keeps between two bursts (brief 76
-- item 24: beams fire and cut off, so an off frame parts two bursts at any frame rate; LaserFrame's burstOn): the
-- previous frame showed a burst (shownBefore, Engine.lastBurst before the evaluate) and this fired frame shows none.
-- The rule clears after one off frame, so it allows exactly one between two bursts
local function partedBursts(engine: Engine, step: LaserDraw.Step?, shownBefore: number?): boolean
	return step ~= nil and step.fire ~= nil and shownBefore ~= nil and engine.lastBurst == nil
end

-- whether a shape is dark by its own rule (brief 76 items 3 and 14: the shockwave past its opening, the strobe lattice
-- between flashes; LaserSnapShapes.darkByDesign) at the frame just drawn, or back beats before it in its bar
local function darkByDesign(shape: string?, frame: LaserField.Frame, back: number): boolean
	if shape == nil or frame.beat < back then
		return false
	end
	local before = table.clone(frame)
	before.beat -= back
	return LaserSnapShapes.darkByDesign(shape, SNAP, before)
end

-- whether a shape went dark by its own rule at some point in the window beats before the frame just drawn, probed every
-- DARK_PROBE_BEATS (brief 76 item 24: a held lattice flash can outlast half a sample step, so one probe at the
-- midpoint misses the dark between two flashes)
local function darkWithin(shape: string?, frame: LaserField.Frame, window: number): boolean
	local back = DARK_PROBE_BEATS
	while back < window do
		if darkByDesign(shape, frame, back) then
			return true
		end
		back += DARK_PROBE_BEATS
	end
	return false
end

-- one track's measures over its samples
type Measure = {
	samples: number,
	maxBeams: number,
	overCap: number,
	stillOver: number,
	offBar: number,
	epochOffBar: number,
	epochMissed: number,
	epochs: number,
	badLayer: number,
	breaks: number,
	darkHigh: number,
	darkCalm: number,
	overCalm: number,
	groove: number,
	digest: { string },
}
-- a still run per beam: its direction, the beat it began and the hold it began under
type Still = { dx: number, dy: number, dz: number, beat: number, hold: number }

-- whether a lit beam keeps the clearance rule from its lens (a roof beam: one rising through a gap)
local function keeps(rig: Rig, i: number, b: LaserEngine.BeamOut): boolean
	local layout = rig.layout
	local e = layout.emitters[i]
	local p = e.position
	local roof = b.z > p.z and LaserHeadroom.threads(layout.bounds, p, b.x, b.y, b.z)
	return LaserHeadroom.holds(layout.bounds, p, b.x, b.y, b.z, e.stage, roof)
end

-- the frame's beams into the measure: the layers, the clearance, the holds and the frame's digest
local function beamsInto(
	m: Measure,
	engine: Engine,
	out: LaserEngine.Out,
	beat: number,
	hold: number,
	runs: { [string]: Still }
)
	local rig = engine.rig
	-- a layer whose shape went dark by design since the last sample (the lattice between its flashes, finer than the
	-- samples) starts its beams' still runs again
	local heroOff = darkWithin(out.hero, engine.frame, STEP_BEATS)
	local accentOff = darkWithin(out.accent, engine.frame, STEP_BEATS)
	for i, beams in out.beams do
		for k, b in beams do
			local id = `{i}:{k}`
			local run = runs[id]
			local named = b.layer == LAYERS.Hero or (b.layer == LAYERS.Accent and out.accent ~= nil)
			if b.lit ~= named then
				m.badLayer += 1
			end
			if not b.lit then
				runs[id] = nil
			else
				m.breaks += if keeps(rig, i, b) then 0 else 1
				-- still means exactly the same direction (item 22): no tolerance
				local off = if b.layer == LAYERS.Accent then accentOff else heroOff
				if run == nil or off or run.dx ~= b.dx or run.dy ~= b.dy or run.dz ~= b.dz then
					runs[id] = { dx = b.dx, dy = b.dy, dz = b.dz, beat = beat, hold = hold }
				elseif beat - run.beat > math.max(hold, run.hold) then
					m.stillOver += 1
					runs[id] = { dx = b.dx, dy = b.dy, dz = b.dz, beat = beat, hold = hold }
				end
				table.insert(m.digest, string.format("%d:%d:%.6f:%.6f:%.6f:%s", i, k, b.dx, b.dy, b.dz, b.colour))
			end
		end
	end
end

-- the phases of calm sections, intros and rests (brief 55 items 3 and 9)
local CALM_SET = { LaserNames.Phase.Calm, LaserNames.Phase.Intro, LaserNames.Phase.Rest }
local HIGH_SET = { LaserNames.Phase.Build, LaserNames.Phase.Drop }

-- whether some laser lights more than one beam in the frame
local function doubledIn(out: LaserEngine.Out): boolean
	for _, beams in out.beams do
		local lit = 0
		for _, b in beams do
			lit += if b.lit then 1 else 0
		end
		if lit > 1 then
			return true
		end
	end
	return false
end

-- the frame's lit beams into the measure: dark high-energy frames outside a dark beat, dark or crowded calm frames;
-- parted whether the engine's shown-burst rule kept the frame off between two bursts (partedBursts)
local function lightsInto(
	m: Measure,
	engine: Engine,
	step: LaserDraw.Step?,
	out: LaserEngine.Out,
	beat: number,
	parted: boolean
)
	if step == nil then
		return
	end
	local bar = engine.bars[BeatMap.bisectRight(engine.barStarts, beat)]
	local darkBeat = step.darkBeat
	local inDarkBeat = darkBeat ~= nil and beat >= darkBeat and beat < darkBeat + 1
	local high = table.find(HIGH_SET, step.phase) ~= nil or (step.phase == LaserNames.Phase.Main and bar.high)
	-- brief 76 items 3 and 14: a stretch whose every layer is dark by design (the shockwave past its opening) is dark;
	-- an accent goes dark with a hero dark by design, in sync (brief 76 item 4; LaserFrame's drawStep)
	local designed = darkByDesign(out.hero, engine.frame, 0)
	if high and not inDarkBeat and out.lit == 0 and not betweenBursts(engine, step) and not designed and not parted then
		m.darkHigh += 1
	end
	if table.find(CALM_SET, step.phase) ~= nil then
		m.darkCalm += if out.lit == 0 then 1 else 0
		m.overCalm += if out.lit > TUNING.CalmBeams or doubledIn(out) then 1 else 0
	end
	if step.phase == LaserNames.Phase.Main then
		local layout = engine.rig.layout
		local group: number? = nil
		local spread = false
		for i, beams in out.beams do
			for _, b in beams do
				if b.lit then
					spread = spread or (group ~= nil and group ~= layout.groupOf[i])
					group = layout.groupOf[i]
				end
			end
		end
		local hero = step.hero
		local venueLevel = hero ~= nil and hero.level == LEVEL.Venue
		local oneGroup = not spread and out.lit <= TUNING.GrooveBeams
		local everyLaser = TUNING.MainAllLasers and hero ~= nil and hero.level == LEVEL.Fan and not doubledIn(out)
		m.groove += if venueLevel or not (oneGroup or everyLaser) then 1 else 0
	end
end

-- brief 76 item 16: a main section's fan move takes every laser that can draw it, one beam each, up to the cap; the
-- main fan steps that don't, and how many main fan steps there are
local function mainFaults(rig: LaserDraw.Rig, engine: Engine): (number, number)
	local faults, count = 0, 0
	for _, step in engine.steps do
		local hero = step.hero
		if step.phase == LaserNames.Phase.Main and hero ~= nil and hero.level == LEVEL.Fan then
			count += 1
			local found = rig.members[LaserDraw.key(hero.level, hero.shape)]
			local want = math.min(#found.members, rig.cap)
			faults += if hero.oneBeam and #hero.members == want then 0 else 1
		end
	end
	return faults, count
end

-- a build's steps whose shape is at the venue level
local function buildFaults(engine: Engine): number
	local faults = 0
	for _, step in engine.steps do
		local hero = step.hero
		if step.phase == LaserNames.Phase.Build and hero ~= nil and hero.level == LEVEL.Venue then
			faults += 1
		end
	end
	return faults
end

local function measure(venue: Venue, engine: Engine): Measure
	local m: Measure = {
		samples = 0,
		maxBeams = 0,
		overCap = 0,
		stillOver = 0,
		offBar = 0,
		epochOffBar = 0,
		epochMissed = 0,
		epochs = 0,
		badLayer = 0,
		breaks = 0,
		darkHigh = 0,
		darkCalm = 0,
		overCalm = 0,
		groove = 0,
		digest = {},
	}
	local runs: { [string]: Still } = {}
	local lastShapes: string? = nil
	local lastEpoch: number? = nil
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local beat = engine.barStarts[1]
	while beat < engine.endBeat do
		ctx.beat = beat
		local shownBefore = engine.lastBurst
		local out = LaserEngine.evaluate(engine, ctx, nil)
		local step = stepAt(engine, beat)
		local parted = partedBursts(engine, step, shownBefore)
		m.samples += 1
		m.maxBeams = math.max(m.maxBeams, out.lit)
		if out.lit > venue.rig.cap and not inBurst(engine, step, beat) then
			m.overCap += 1
		end
		lightsInto(m, engine, step, out, beat, parted)
		local hold = engine.holdBeats
		beamsInto(m, engine, out, beat, hold, runs)
		local burstTurn = step ~= nil and step.star ~= nil and beat == engine.bars[step.startBar].startBeat + 1
		local onBar = isBarStart(engine, beat)
		local shapes = `{out.hero or ""}|{out.accent or ""}`
		local changed = out.hero ~= nil and lastShapes ~= nil and shapes ~= lastShapes
		if changed and not onBar and not burstTurn then
			m.offBar += 1
		end
		local mayChange = onBar or burstTurn
		if lastEpoch ~= nil and out.epoch ~= lastEpoch then
			m.epochs += 1
			m.epochOffBar += if mayChange then 0 else 1
		elseif changed and mayChange then
			-- the shapes changed (on a bar line or at the burst's turn) with the epoch held
			m.epochMissed += 1
		end
		if out.hero ~= nil then
			lastShapes = shapes
		end
		lastEpoch = out.epoch
		beat += STEP_BEATS
	end
	return m
end

local function named(list: { string }): string
	return if #list == 0 then "" else " (" .. table.concat(list, "; ") .. ")"
end

for _, venue in VENUES do
	local bad = {
		cap = {},
		still = {},
		bar = {},
		epoch = {},
		layer = {},
		clear = {},
		same = {},
		high = {},
		calm = {},
		sweep = {},
		groove = {},
		build = {},
		main = {},
	}
	local maxBeams, mainFans = 0, 0
	for _, key in venue.keys do
		local engine = compile(venue, key)
		local m = measure(venue, engine)
		maxBeams = math.max(maxBeams, m.maxBeams)
		if m.overCap > 0 then
			table.insert(bad.cap, `{key} ({m.overCap})`)
		end
		if m.stillOver > 0 then
			table.insert(bad.still, `{key} ({m.stillOver})`)
		end
		if m.offBar > 0 then
			table.insert(bad.bar, `{key} ({m.offBar})`)
		end
		if m.epochOffBar > 0 or m.epochMissed > 0 or m.epochs == 0 then
			table.insert(
				bad.epoch,
				`{key} ({m.epochOffBar} where the shapes may not change, {m.epochMissed} missed, {m.epochs} changes)`
			)
		end
		if m.badLayer > 0 then
			table.insert(bad.layer, `{key} ({m.badLayer})`)
		end
		if m.breaks > 0 then
			table.insert(bad.clear, `{key} ({m.breaks})`)
		end
		if m.darkHigh > 0 then
			table.insert(bad.high, `{key} ({m.darkHigh})`)
		end
		if m.darkCalm > 0 or m.overCalm > 0 then
			table.insert(bad.calm, `{key} ({m.darkCalm} dark, {m.overCalm} over)`)
		end
		if m.groove > 0 then
			table.insert(bad.groove, `{key} ({m.groove})`)
		end
		local mains, fans = mainFaults(venue.rig, engine)
		mainFans += fans
		if mains > 0 then
			table.insert(bad.main, `{key} ({mains} of {fans})`)
		end
		local builds = buildFaults(engine)
		if builds > 0 then
			table.insert(bad.build, `{key} ({builds})`)
		end
		local calmSteps, slow = 0, 0
		for _, step in engine.steps do
			if table.find(CALM_SET, step.phase) ~= nil then
				calmSteps += 1
				slow += if step.turnBars == ENGINE.Shapes.TurnBars.Soft then 1 else 0
			end
		end
		if slow ~= calmSteps then
			table.insert(bad.sweep, `{key} ({calmSteps - slow} of {calmSteps})`)
		end
		local again = measure(venue, compile(venue, key))
		if table.concat(again.digest, ";") ~= table.concat(m.digest, ";") or #m.digest == 0 then
			table.insert(bad.same, key)
		end
		print(
			`INFO {venue.name} {key}: {engine.genre}, {m.samples} frames, {#m.digest} lit beam samples, {m.epochs} epoch changes`
		)
	end
	print(`INFO {venue.name}: most beams lit at once {maxBeams}, cap {venue.rig.cap}`)
	check(#venue.keys == 2, `{venue.name}: one EDM and one techno track are checked ({table.concat(venue.keys, ", ")})`)
	check(#bad.cap == 0, `{venue.name}: beams lit at once stay within the cap outside a burst{named(bad.cap)}`)
	check(#bad.clear == 0, `{venue.name}: every lit beam keeps the crowd's clearance and the rig{named(bad.clear)}`)
	check(
		#bad.still == 0,
		`{venue.name}: no lit beam stays still past {ENGINE.Score.HoldBeats} beats: each hold ends by a step{named(
			bad.still
		)}`
	)
	check(#bad.high == 0, `{venue.name}: high energy is never dark but for a build's dark beat{named(bad.high)}`)
	check(
		#bad.calm == 0,
		`{venue.name}: calm sections are lit with at most {TUNING.CalmBeams} beams, one per laser{named(bad.calm)}`
	)
	check(
		#bad.groove == 0,
		`{venue.name}: a groove lights one group's fan or group shape, at most {TUNING.GrooveBeams} beams, or a fan move on every laser at one beam each{named(
			bad.groove
		)}`
	)
	check(#bad.build == 0, `{venue.name}: a build draws a fan or group shape{named(bad.build)}`)
	if TUNING.MainAllLasers then
		check(
			mainFans > 0 and #bad.main == 0,
			`{venue.name}: a main section's fan move takes every laser at one beam each, up to the cap ({mainFans} stretches){named(
				bad.main
			)}`
		)
	end
	check(
		#bad.sweep == 0,
		`{venue.name}: calm sections sweep once in {ENGINE.Shapes.TurnBars.Soft} bars{named(bad.sweep)}`
	)
	check(#bad.bar == 0, `{venue.name}: shapes change only on bar lines (the burst's turn aside){named(bad.bar)}`)
	check(#bad.epoch == 0, `{venue.name}: the epoch changes only where and wherever the shapes do{named(bad.epoch)}`)
	check(#bad.layer == 0, `{venue.name}: every lit beam names its layer and every dark one none{named(bad.layer)}`)
	check(
		#bad.same == 0,
		`{venue.name}: two compiles of a track give the same frames (no random draw){named(bad.same)}`
	)
end

-- every track of a venue's lists, in list order
local function allTracks(venue: Venue): { string }
	local kit: KitVenue = if venue.id == Kit.ShowVenues.hanmadang.Id
		then Kit.ShowVenues.hanmadang
		else Kit.ShowVenues.eclipse
	local keys, taken = {}, {}
	for _, list in { Kit.Sound.Playlists[kit.Lists.Club], Kit.Sound.Party[kit.Lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil and not taken[key] then
				taken[key] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- a drop's layers (items 1 and 29, brief 55 item 25), on every track of the venue's lists: the hero lights beams, the
-- accent keeps within AccentShare of the cap, and a roof hero (a whole-core shape) lights one beam per laser within
-- the cap; a drop step that breaks one is named
local function dropFaults(rig: Rig, engine: Engine, key: string, out: { string }): number
	local roofHeroes = 0
	for _, step in engine.steps do
		local hero, accent = step.hero, step.accent
		if step.phase == LaserNames.Phase.Drop and hero ~= nil then
			local accentBeams = 0
			if accent ~= nil then
				accentBeams = #accent.members * rig.members[LaserDraw.key(accent.level, accent.shape)].perEmitter
			end
			local roof = hero.level == LEVEL.Venue and ROOF[hero.shape] == true
			roofHeroes += if roof then 1 else 0
			local roofOk = not roof or (hero.oneBeam and #hero.members <= rig.cap)
			if #hero.members == 0 or accentBeams > TUNING.AccentShare * rig.cap or not roofOk then
				table.insert(out, `{key} {hero.shape}+{if accent ~= nil then accent.shape else "-"} @{step.startBeat}`)
			end
		end
	end
	return roofHeroes
end

for _, venue in VENUES do
	local bad: { string } = {}
	local drops, roofHeroes = 0, 0
	for _, key in allTracks(venue) do
		local engine = compile(venue, key)
		roofHeroes += dropFaults(venue.rig, engine, key, bad)
		-- a forced roof shape (brief 55 item 27) is one beam per laser of its core, within the cap
		for shape in ROOF do
			local forced = engine.forced[LaserDraw.key(LEVEL.Venue, shape)]
			if forced == nil or not forced.oneBeam or #forced.members == 0 or #forced.members > venue.rig.cap then
				table.insert(bad, `{key} forced {shape}`)
			end
		end
		for _, step in engine.steps do
			drops += if step.phase == LaserNames.Phase.Drop then 1 else 0
		end
	end
	print(`INFO {venue.name}: {drops} drop stretches, {roofHeroes} with a roof hero`)
	check(
		#bad == 0,
		`{venue.name}: a drop's hero lights beams, its accent within AccentShare of the cap, a roof hero or force one beam per laser{named(
			bad
		)}`
	)
end

-- the flash cap (item 61) and a force's epoch, on the stadium's first track
do
	local venue = VENUES[1]
	local key = venue.keys[1]
	local engine = compile(venue, key)
	local flashes, refused = 0, 0
	local calm: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = true, force = nil }
	local plain: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local function never(_: number): boolean
		return false
	end
	local beat = engine.barStarts[1]
	while beat < engine.endBeat do
		calm.beat, plain.beat = beat, beat
		for _, beams in LaserEngine.evaluate(engine, calm, nil).beams do
			for _, b in beams do
				flashes += if b.flash then 1 else 0
			end
		end
		for _, beams in LaserEngine.evaluate(engine, plain, never).beams do
			for _, b in beams do
				refused += if b.flash then 1 else 0
			end
		end
		beat += STEP_BEATS
	end
	check(flashes == 0, `REDUCE MOTION: no beam flashes on {key} ({flashes})`)
	check(refused == 0, `a flash gate that refuses every onset leaves no beam flashing on {key} ({refused})`)
	local onsets: { ShowTypes.Onset } = {}
	local n = LaserEngine.onsets(engine, engine.barStarts[1], engine.endBeat, function(b: number): number
		return b
	end, 1, onsets)
	local ordered = true
	for k = 2, #onsets do
		ordered = ordered and onsets[k].time >= onsets[k - 1].time
	end
	check(n == #onsets and ordered, `the onsets come in time order in the flash guard's form ({n} on {key})`)

	-- a force from a downbeat to a later one: its shape throughout, a new epoch at its start, the plan's own at its end
	local forced = engine.forced[LaserDraw.key(LEVEL.Venue, LaserNames.Shape.Sweep)]
	local at, untilBeat = engine.barStarts[3], engine.barStarts[5]
	local force: LaserEngine.Force =
		{ level = LEVEL.Venue, shape = LaserNames.Shape.Sweep, atBeat = at, untilBeat = untilBeat }
	local probe: LaserEngine.Context = { beat = at - STEP_BEATS, songTime = 0, reduceMotion = false, force = force }
	local before = LaserEngine.evaluate(engine, probe, nil).epoch
	probe.beat = at
	local startOut = LaserEngine.evaluate(engine, probe, nil)
	local during, startEpoch = startOut.hero, startOut.epoch
	probe.beat = untilBeat - STEP_BEATS
	local lastEpoch = LaserEngine.evaluate(engine, probe, nil).epoch
	probe.beat = untilBeat
	local afterEpoch = LaserEngine.evaluate(engine, probe, nil).epoch
	probe.force = nil
	local planEpoch = LaserEngine.evaluate(engine, probe, nil).epoch
	check(forced ~= nil and during == forced.shape, "a force draws its shape from its downbeat")
	check(
		startEpoch ~= before and lastEpoch == startEpoch and afterEpoch ~= startEpoch and afterEpoch == planEpoch,
		"a force's start and end move the epoch, constant between, the plan's own after"
	)

	-- a STAFF force at the room level that names no shape (brief 76 item 21): from each stretch's first downbeat it draws
	-- the stretch's room-level shape (Step.atLevel) and lights a beam; catches a room force that draws nothing
	local roomBad: { string } = {}
	for _, step in engine.steps do
		if step.phase ~= LaserNames.Phase.Between and step.startBar < #engine.barStarts then
			local from = engine.barStarts[step.startBar]
			local room: LaserEngine.Force =
				{ level = LEVEL.Room, shape = nil, atBeat = from, untilBeat = engine.barStarts[step.startBar + 1] }
			local roomCtx: LaserEngine.Context = { beat = from, songTime = 0, reduceMotion = false, force = room }
			local out = LaserEngine.evaluate(engine, roomCtx, nil)
			local hero = out.hero
			if hero == nil or LaserNames.LevelOf[hero :: LaserNames.Shape] ~= LEVEL.Room or out.lit == 0 then
				table.insert(roomBad, `{step.phase} at bar {step.startBar} ({tostring(hero)}, {out.lit} lit)`)
			end
		end
	end
	check(#roomBad == 0, `a room-level force with no shape draws the stretch's room shape on {key}{named(roomBad)}`)
end

-- the flash guard's plan of an engine's laser onsets over its whole track, timeOf giving each beat's song time
local function planOf(engine: Engine, timeOf: (beat: number) -> number): ShowTypes.Outcome<RoomTypes.FlashPlan>
	local onsets: { ShowTypes.Onset } = {}
	LaserEngine.onsets(engine, engine.barStarts[1], engine.endBeat, timeOf, 1, onsets)
	local requests: { RoomTypes.FlashRequest } = {}
	for _, o in onsets do
		table.insert(requests, {
			id = o.id,
			time = o.time,
			priority = o.priority,
			family = RoomNames.RoomFamily.Lasers,
			emitters = o.emitters,
		})
	end
	return FlashGuard.compile(requests, { maxRate = Kit.ClubLife.Show.Flash.MaxRate }, false)
end

-- firing (brief 76 items 1, 2, 5, 7, 17 and 24), on each venue's first track (the header)
do
	local FLASH = Kit.ClubLife.Show.Flash
	-- frames per beat for the edge scan: finer than the shortest burst the firing rule makes at the tracks' tempos
	local SUB_BEATS = 64
	local function lasersLit(out: LaserEngine.Out): number
		local n = 0
		for _, beams in out.beams do
			for _, b in beams do
				if b.lit then
					n += 1
					break
				end
			end
		end
		return n
	end
	-- the lasers of a layer's members that can light at all (an aim span), so a whole-rig hit counts the rig's
	local function lasersOf(engine: Engine, members: { number }): number
		local n = 0
		for _, i in members do
			n += if engine.rig.spans[i] ~= nil then 1 else 0
		end
		return n
	end
	for _, venue in VENUES do
		local key = venue.keys[1]
		local engine = compile(venue, key)
		local map = BeatMap.fromAnalysis(TrackData[key])
		assert(map.ok, "no beat map for " .. key)
		local timeOf = function(b: number): number
			return BeatMap.timeAt(map.value, b) or 0
		end
		-- brief 76 item 24: the engine's flash floors are the track's own, and every fired stretch's bursts hold at its
		-- own fastest beat (a drop's first bar at PeakHoldFrames, every other at HoldFrames)
		do
			local function fastestBeat(from: number, to: number): number
				local fastest = math.huge
				local b = from
				while b < to do
					local t0, t1 = timeOf(b), timeOf(b + 1)
					if t1 > t0 then
						fastest = math.min(fastest, t1 - t0)
					end
					b += 1
				end
				return fastest
			end
			local FIRE = TUNING.Fire
			local trackBeat = fastestBeat(engine.barStarts[1], engine.endBeat)
			local floorOn, floorGap = LaserFire.floors(FIRE, trackBeat)
			check(
				engine.flashOn == floorOn
					and engine.flashGap == LaserFire.halving(floorGap)
					and floorOn * trackBeat >= FIRE.HoldFrames / FIRE.FramesPerSecond - 1e-9,
				`{venue.name}: the engine's flash floors are the hold at the track's fastest beat on {key}`
			)
			local short = 0
			for _, step in engine.steps do
				local fire = step.fire
				if fire ~= nil then
					local beat = fastestBeat(step.startBeat, step.endBeat)
					for k = step.startBar, step.endBar do
						local every, on = LaserFire.grid(FIRE, fire, k - step.shapeBar)
						local peak = step.dropStart and k == step.startBar
						local frames = if peak then FIRE.PeakHoldFrames else FIRE.HoldFrames
						local need = frames / FIRE.FramesPerSecond
						short += if on * beat >= need - 1e-9 and every * beat >= 1 / FLASH.MaxRate - 1e-9 then 0 else 1
					end
				end
			end
			check(
				short == 0,
				`{venue.name}: every fired stretch's bursts hold and keep the flash gap on {key} ({short})`
			)
		end
		local plan = planOf(engine, timeOf)
		check(plan.ok, `{venue.name}: the flash guard takes the track's laser onsets on {key}`)
		if plan.ok then
			local gate = FlashGuard.gate(plan.value, RoomNames.RoomFamily.Lasers, FLASH.Tolerance)
			local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
			local calm: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = true, force = nil }
			local lastOn: { [number]: number } = {}
			local wasLit: { [number]: boolean } = {}
			-- no room show (brief 76 item 22): a steady frame through a gate that refuses every onset, as StadiumLasers
			-- evaluates with no room
			local steady: LaserEngine.Context =
				{ beat = 0, songTime = 0, reduceMotion = false, force = nil, steady = true }
			local function refuse(_: number): boolean
				return false
			end
			local tooSoon, reducedDark, whiteMissed, offDrop, hitThin = 0, 0, 0, 0, 0
			local steadyDark, steadyFlash = 0, 0
			local slack = 0
			local beat = engine.barStarts[1]
			while beat < engine.endBeat do
				ctx.beat, calm.beat = beat, beat
				local t = timeOf(beat)
				slack = math.max(slack, timeOf(beat + 1 / SUB_BEATS) - t)
				local out = LaserEngine.evaluate(engine, ctx, gate)
				local step = stepAt(engine, beat)
				for i, beams in out.beams do
					local lit = false
					for _, b in beams do
						lit = lit or b.lit
						if b.flash and (step == nil or step.phase ~= LaserNames.Phase.Drop) then
							offDrop += 1
						end
					end
					if lit and not wasLit[i] then
						local before = lastOn[i]
						if before ~= nil and t - before < 1 / FLASH.MaxRate - slack then
							tooSoon += 1
						end
						lastOn[i] = t
					end
					wasLit[i] = lit
				end
				if
					step ~= nil
					and step.phase == LaserNames.Phase.Drop
					and step.whiteHits
					and isBarStart(engine, beat)
				then
					local plain: LaserEngine.Context = { beat = beat, songTime = 0, reduceMotion = false, force = nil }
					local hit = LaserEngine.evaluate(engine, plain, nil)
					local allWhite = hit.lit > 0
					for _, beams in hit.beams do
						for _, b in beams do
							allWhite = allWhite and (not b.lit or (b.flash and b.colour == LaserNames.Colour.White))
						end
					end
					whiteMissed += if allWhite then 0 else 1
					local whole = step.hit
					local missing = TUNING.DownbeatHitWholeRig and step.hero ~= nil and whole == nil
					local thin = whole ~= nil and lasersLit(hit) < lasersOf(engine, whole.members)
					hitThin += if missing or thin then 1 else 0
				end
				if step ~= nil and step.fire ~= nil then
					local reduced = LaserEngine.evaluate(engine, calm, nil)
					reducedDark += if reduced.lit == 0 then 1 else 0
					steady.beat = beat
					local held = LaserEngine.evaluate(engine, steady, refuse)
					local layout = engine.rig.layout
					for _, i in layout.order do
						local drawn, shown = false, false
						for k, beam in layout.beams[i] do
							drawn = drawn or (beam.lit and (LaserDraw.aim(engine.rig, i, beam)))
							local b = held.beams[i][k]
							shown = shown or b.lit
							steadyFlash += if b.lit and (b.flash or (b.flare or 0) > 0) then 1 else 0
						end
						steadyDark += if drawn and not shown then 1 else 0
					end
				end
				beat += 1 / SUB_BEATS
			end
			check(
				tooSoon == 0,
				`{venue.name}: no laser lights up again within 1 / MaxRate s through the gate on {key} ({tooSoon})`
			)
			check(
				whiteMissed == 0,
				`{venue.name}: every white drop downbeat is a white hit on every lit beam on {key} ({whiteMissed})`
			)
			check(hitThin == 0, `{venue.name}: a drop downbeat's hit lights the whole rig on {key} ({hitThin})`)
			check(offDrop == 0, `{venue.name}: no beam flashes outside a drop on {key} ({offDrop})`)
			check(
				reducedDark == 0,
				`{venue.name}: REDUCE MOTION is never chopped dark in a fired stretch on {key} ({reducedDark})`
			)
			check(
				steadyDark == 0 and steadyFlash == 0,
				`{venue.name}: with no room show no laser is chopped dark, flashes or flares in a fired stretch on {key} ({steadyDark}, {steadyFlash})`
			)
		end
	end
end

-- slow frames (brief 76 item 24): a client drawing fewer frames a second than the drop has bursts still sees every laser
-- go off between its bursts: at each frame rate, each laser that lights in the stadium techno track's first drop shows
-- both lit and dark frames, and no lit run outlasts one burst gap, two frames and a downbeat hit
do
	local FLASH = Kit.ClubLife.Show.Flash
	local FPS = { 12, 17, 30, 60 }
	local venue = VENUES[1]
	local key = "StadiumPeakTimeTechno"
	local engine = compile(venue, key)
	local map = BeatMap.fromAnalysis(TrackData[key])
	assert(map.ok, "no beat map for " .. key)
	local timeOf = function(b: number): number
		return BeatMap.timeAt(map.value, b) or 0
	end
	local drop: LaserDraw.Step? = nil
	for _, step in engine.steps do
		if drop == nil and step.phase == LaserNames.Phase.Drop and step.dropStart and step.fire ~= nil then
			drop = step
		end
	end
	local plan = planOf(engine, timeOf)
	check(drop ~= nil and plan.ok, `{venue.name}: {key} has a fired drop to drive at slow frame rates`)
	if drop ~= nil and plan.ok then
		local gate = FlashGuard.gate(plan.value, RoomNames.RoomFamily.Lasers, FLASH.Tolerance)
		local fire = drop.fire
		assert(fire ~= nil, "a fired drop has its record")
		local start, stop = timeOf(drop.startBeat), timeOf(drop.endBeat)
		-- the longest gap between bursts in the stretch, in seconds
		local longestBeat = 0
		for b = drop.startBeat, drop.endBeat - 1 do
			longestBeat = math.max(longestBeat, timeOf(b + 1) - timeOf(b))
		end
		local longestEvery = 0
		for k = drop.startBar, drop.endBar do
			local every = LaserFire.grid(TUNING.Fire, fire, k - drop.shapeBar)
			longestEvery = math.max(longestEvery, every)
		end
		local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
		for _, fps in FPS do
			local frame = 1 / fps
			local ever: { [number]: boolean } = {}
			local seenOn: { [number]: boolean } = {}
			local seenOff: { [number]: boolean } = {}
			local run: { [number]: number } = {}
			local longest, longestAt = 0, ""
			for n = 0, math.floor((stop - start) * fps) - 1 do
				local beat = BeatMap.beatAt(map.value, start + n * frame)
				if beat == nil then
					continue
				end
				ctx.beat = beat
				local out = LaserEngine.evaluate(engine, ctx, gate)
				for i, beams in out.beams do
					local lit = false
					for _, b in beams do
						lit = lit or b.lit
					end
					ever[i] = ever[i] or lit
					if lit then
						seenOn[i] = true
						run[i] = (run[i] or 0) + frame
						if run[i] > longest then
							longest = run[i]
							longestAt =
								`laser {i} at beat {string.format("%.2f", beat)}, hero {tostring(out.hero)}, accent {tostring(
									out.accent
								)}`
						end
					else
						seenOff[i] = true
						run[i] = 0
					end
				end
			end
			local steady = 0
			for i in ever do
				steady += if seenOn[i] == true and seenOff[i] == true then 0 else 1
			end
			check(
				steady == 0,
				`{venue.name}: at {fps} frames a second every laser lit in {key}'s first drop also shows an off frame ({steady} stay lit)`
			)
			-- a lit run is at most one burst gap and a frame, and a downbeat's white hit (HitBeats), shown on top, may run
			-- into the burst that follows it; plus one frame's slack (item 24: a flash is "about 3 frames on", so a run
			-- may land a frame long at the frame rate)
			local bound = longestEvery * longestBeat + 2 * frame + engine.hitBeats * longestBeat
			print(`INFO {fps} frames a second: the longest lit run is {longest} s ({longestAt}), bound {bound}`)
			check(
				longest <= bound + 1e-9,
				`{venue.name}: at {fps} frames a second no laser stays lit longer than a burst gap, two frames and a downbeat hit ({longest} s, bound {bound})`
			)
		end
	end
end

-- group_chase's lone lasers (brief 76 item 24): on EclipseTechnoPulse's build whose hero is group_chase, a leading laser
-- alone in its group among the hero's drawing members, and its mirrored partner, show both lit and dark frames within
-- every two chase steps (it steps on and off on alternate steps instead of staying lit), outside the build's last bar
-- and dark beat
do
	local venue = VENUES[2]
	local key = "EclipseTechnoPulse"
	local engine = compile(venue, key)
	local layout = engine.rig.layout
	-- the build's beats, a sample of the track (the build whose hero is group_chase)
	local FROM, TO = 64, 88
	local SAMPLES_PER_STEP = 4
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local lone, windows, stuck = 0, 0, 0
	for _, step in engine.steps do
		local hero = step.hero
		if hero == nil or hero.shape ~= SHAPE.GroupChase or step.startBeat >= TO or step.endBeat <= FROM then
			continue
		end
		-- the drawing members, and the leaders among them (a mirrored shape draws each pair from one laser, the primary,
		-- or the only one drawing): a leader alone in its group leads one beam, and its partner mirrors it
		local inLayer: { [number]: boolean } = {}
		for _, i in hero.members do
			inLayer[i] = true
		end
		local function leads(i: number): boolean
			local j = layout.partner[i]
			return j == nil or not inLayer[j] or layout.primary[i]
		end
		local counts: { [number]: number } = {}
		for _, i in hero.members do
			if leads(i) then
				local g = layout.groupOf[i]
				counts[g] = (counts[g] or 0) + 1
			end
		end
		local alone: { number } = {}
		for _, i in hero.members do
			if leads(i) and counts[layout.groupOf[i]] == 1 then
				table.insert(alone, i)
				local j = layout.partner[i]
				if j ~= nil and inLayer[j] then
					table.insert(alone, j)
				end
			end
		end
		lone += #alone
		local base = engine.bars[step.shapeBar].startBeat
		local stepBeats = engine.chaseStep * BAR_BEATS
		local span = 2 * stepBeats
		local isBuild = step.phase == LaserNames.Phase.Build
		local lastBar = if isBuild then engine.bars[step.endBar].startBeat else step.endBeat
		local lo, hi = math.max(step.startBeat, FROM), math.min(lastBar, TO, step.endBeat)
		local seen: { [string]: { on: boolean, off: boolean, n: number } } = {}
		local beat = lo
		while beat < hi do
			ctx.beat = beat
			local fbBefore = warned[LaserFrame.Reason.Fallback] or 0
			local out = LaserEngine.evaluate(engine, ctx, nil)
			local fbDelta = (warned[LaserFrame.Reason.Fallback] or 0) - fbBefore
			local window = math.floor((beat - base) / span)
			-- a frame where the layer lights nothing draws a fallback instead (the header), and isn't counted
			if fbDelta == 0 and base + window * span >= lo and base + (window + 1) * span <= hi then
				for _, i in alone do
					local lit = false
					for _, b in out.beams[i] do
						lit = lit or b.lit
					end
					local id = `{i}:{window}`
					local mark = seen[id]
					if mark == nil then
						mark = { on = false, off = false, n = 0 }
						seen[id] = mark
					end
					mark.on, mark.off, mark.n = mark.on or lit, mark.off or not lit, mark.n + 1
				end
			end
			beat += stepBeats / SAMPLES_PER_STEP
		end
		-- only windows sampled whole, with the layer lighting in each frame, count (the build's edges cut some)
		for id, mark in seen do
			if mark.n < 2 * SAMPLES_PER_STEP then
				continue
			end
			windows += 1
			if not (mark.on and mark.off) then
				stuck += 1
				print(`INFO lone-group stuck: window {id} in {step.phase} bars {step.startBar} to {step.endBar}`)
			end
		end
	end
	check(
		lone > 0 and windows > 0,
		`{venue.name}: {key}'s group_chase build has lone-group lasers to check ({lone}, {windows} windows)`
	)
	check(stuck == 0, `{venue.name}: a lone-group laser steps on and off within every two chase steps ({stuck} stuck)`)
end

-- a drop's accent stays dark with its hero (brief 76 item 4: "in sync with it"): in a stretch whose hero is the strobe
-- lattice with an accent, every frame where the lattice is dark by its own rule lights no beam and warns no dark layer
do
	local venue = VENUES[1]
	local key = "StadiumEtherealHardstyle"
	local engine = compile(venue, key)
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local darkFrames, lit, warnedDark = 0, 0, 0
	for _, step in engine.steps do
		local hero = step.hero
		if
			hero == nil
			or hero.shape ~= SHAPE.StrobeLattice
			or step.accent == nil
			or step.phase ~= LaserNames.Phase.Drop
		then
			continue
		end
		local beat = step.startBeat
		while beat < step.endBeat do
			ctx.beat = beat
			local before = warned[LaserFrame.Reason.Dark] or 0
			local out = LaserEngine.evaluate(engine, ctx, nil)
			if LaserSnapShapes.darkByDesign(hero.shape, SNAP, engine.frame) then
				darkFrames += 1
				lit += out.lit
				warnedDark += (warned[LaserFrame.Reason.Dark] or 0) - before
			end
			beat += 1 / 4
		end
	end
	check(
		darkFrames > 0 and lit == 0 and warnedDark == 0,
		`{venue.name}: a drop's accent stays dark with its lattice hero between flashes on {key} ({darkFrames} frames, {lit} beams lit, {warnedDark} warned)`
	)
end

for reason, n in warned do
	print(`INFO warned {n}x: {reason}`)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
