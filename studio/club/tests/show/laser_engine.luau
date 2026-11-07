--!strict
-- Offline checks for the laser engine (studio/club/client/Show/Laser/LaserEngine.luau and its parts, brief 51 items 1,
-- 2, 22, 25, 29, 41, 52, 53, 61, 66 and 79) on today's rigs: the stadium's real SeoulShowPlan lasers (RigRows, through
-- fixtures/lasershapes.luau's "stadium today" case) and ECLIPSE's stacks (Plan.CLUB_LASERS, built in that fixture until
-- RigRows has ECLIPSE's adapter), the stadium's anchors from the client plan (Production.Anchors) and ECLIPSE's from
-- fixtures/laserrig.luau (its plan emits none yet). ECLIPSE today is declined (item 83: its stacks throw nothing, so it
-- keeps its own looks); the checks run on the fixture's "ECLIPSE built" case (Booth and Walls Live). With
-- every track each venue plays (its Lists.Club playlist and Lists.Hard party list that TrackData holds). Each check
-- names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_engine.luau kit studio/npc/tests/kit.luau \
--     studio/club/client/Show/Laser/LaserFrame.luau studio/club/client/Show/Laser/LaserDraw.luau \
--     studio/club/client/Show/Laser/LaserField.luau studio/club/client/Show/Laser/LaserNames.luau \
--     studio/club/client/Show/Laser/LaserAimWorld.luau studio/club/client/Show/Laser/LaserFanMoves.luau \
--     studio/club/client/Show/Laser/LaserGroupShapes.luau studio/club/client/Show/Laser/LaserVenueShapes.luau \
--     studio/club/client/Show/Laser/LaserHeadroom.luau studio/club/client/Show/Laser/LaserRay.luau \
--     studio/club/client/Show/Laser/SectionMap.luau studio/club/client/Show/BeatMap.luau \
--     studio/club/client/Show/Beat.luau studio/club/client/Show/Energy.luau studio/club/client/Show/RoomTypes.luau \
--     studio/club/client/Show/RoomNames.luau studio/club/client/Show/ShowNames.luau \
--     studio/club/client/Show/ShowTypes.luau studio/club/client/Show/Vec.luau studio/club/client/LaserScan.luau \
--     studio/club/client/RigTypes.luau studio/club/client/LaserClearance.luau
-- The runner passes Kit's source, the Roblox stubs' host and those modules' texts in as `...` (SCANNED below names them
-- in that order). It prints one line per check, INFO lines with the measurements, and the totals; it exits with an
-- error when a check fails.
-- The item 66 checks, sampled every Kit.LaserEngine.Engine.Check.StepBeats of every track:
--   - beams lit at once at most the venue's cap (Engine.BeamCap) outside a peak drop's burst bar;
--   - no lit beam still (its direction within Check.StillDegrees) longer than its genre hold (item 22): the hold of the
--     stretch it is in, or of the one its still run began in when that was longer (a techno drop's held sheet running on
--     into a main stretch blanks on the main stretch's grid);
--   - the hero and accent shapes change only on bar lines (the burst's star to sunburst on its second beat aside);
--   - lasers lit on at least 1 - Sections.DarkShare of a track's samples less a hold's blank share, and the measured
--     share per hard track (INFO);
--   - no random source anywhere in LaserFrame's require graph (every required module passed in and scanned);
--   - every lit ray, every Check.ClearanceBars bars, passes LaserClearance.check for its venue (StadiumClearance or
--     EclipseClearance) from its lens to its first hit (LaserRay.cast): no Crowd or RigBand finding; Blocked findings
--     (an obstacle the client set lacks) are counted and reported.
-- Also: today's throwers per shape and the fallbacks per venue (INFO), REDUCE MOTION's frames hold no flash, a force
-- draws its shape from its downbeat to its end, and the onsets come in time order in the flash guard's form.
local kitSrc, stubsSrc = ...
local scanned = { select(3, ...) }
local BeatMap = require("../../client/Show/BeatMap")
local CueMaps = require("../../client/CueMaps")
local EclipseClearance = require("./EclipseClearance")
local LaserClearance = require("../../client/LaserClearance")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserRay = require("../../client/Show/Laser/LaserRay")
local LaserSelect = require("../../client/Show/Laser/LaserSelect")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Shapes = require("./fixtures/lasershapes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumClearance = require("./StadiumClearance")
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
	"Show/Laser/LaserRay",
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
	"LaserClearance",
}
-- the text a random source needs
local RANDOM_TEXT = { "KeyedRandom", "math%.random", "Random%.new" }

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
local CHECK = TUNING.Check
local BAR_BEATS: number = ENGINE.Sections.BarBeats
local warned: { [string]: number } = {}
local function warn(reason: string, detail: string?)
	warned[reason] = (warned[reason] or 0) + 1
	local _ = detail
end

-- the random scan: LaserFrame's require graph, every module of it passed in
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
	local seen, missing, random = {}, {}, {}
	local stack = { SCANNED[1] }
	while #stack > 0 do
		local path = table.remove(stack) :: string
		if not seen[path] then
			seen[path] = true
			local text = texts[path]
			if text == nil then
				table.insert(missing, path)
			else
				for _, pattern in RANDOM_TEXT do
					if string.find(text, pattern) ~= nil then
						table.insert(random, path)
					end
				end
				for rel in string.gmatch(text, 'require%("([^"]+)"%)') do
					table.insert(stack, resolve(path, rel))
				end
			end
		end
	end
	check(#missing == 0, `every module LaserFrame requires is scanned {table.concat(missing, ", ")}`)
	check(#random == 0, `no random source in LaserFrame's require graph (item 66) {table.concat(random, ", ")}`)
end

-- each venue's case from the shapes fixture: today's live sets, real emitters, the fixture's anchors
local CASES: { [string]: Shapes.Case } = {}
for _, case in Shapes.cases(Kit, Plan, warn) do
	CASES[case.name] = case
end

type Venue = {
	id: string,
	name: string,
	rig: Rig,
	clearance: LaserClearance.Venue,
	keys: { string },
	hard: { [string]: boolean },
}

-- a Kit.ShowVenues entry's fields read here
type KitVenue = { Id: string, Lists: { Club: string, Hard: string } }

local function tracksOf(venue: KitVenue): ({ string }, { [string]: boolean })
	local keys, hard, seen = {}, {}, {}
	local function add(list: { string }?, isHard: boolean)
		if list == nil then
			return
		end
		for _, key in list do
			if TrackData[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
			hard[key] = hard[key] or isHard
		end
	end
	add(Kit.Sound.Playlists[venue.Lists.Club], false)
	add(Kit.Sound.Party[venue.Lists.Hard], true)
	return keys, hard
end

local function prepareInput(
	venue: KitVenue,
	case: Shapes.Case,
	anchors: RigTypes.Anchors,
	rays: LaserRay.Set
): LaserEngine.PrepareInput
	local layout = case.build()
	return {
		venue = venue.Id,
		emitters = layout.emitters,
		anchors = anchors,
		rig = layout.rig,
		names = Kit.LaserRigNames,
		spans = case.spans,
		rays = rays,
		shapes = ENGINE.Shapes,
		tuning = TUNING,
		shapeBars = ENGINE.Score.ShapeBars.Default,
		barBeats = BAR_BEATS,
		warn = warn,
	}
end

local function prepare(name: string, input: LaserEngine.PrepareInput): ShowTypes.Outcome<Rig>
	local started = os.clock()
	local outcome = LaserEngine.prepare(input)
	print(string.format("INFO %s: prepared in %.2f s", name, os.clock() - started))
	return outcome
end

local function prepared(name: string, input: LaserEngine.PrepareInput): Rig
	local outcome = prepare(name, input)
	assert(outcome.ok, "prepare refused " .. name)
	return outcome.value
end

-- the client plan's fields LaserRay reads, copied into its record
local function stadiumPlan(): LaserRay.StadiumPlan
	local P, dry = SeoulShowPlan.Production, SeoulShowPlan.Roof.DryZone
	local rings: { LaserRay.Ring } = {}
	for _, r in P.Rings do
		table.insert(rings, {
			Id = r.Id,
			Centre = { x = r.Centre.x, y = r.Centre.y },
			InnerR = r.InnerR,
			OuterR = r.OuterR,
			ZMin = r.ZMin,
			ZMax = r.ZMax,
		})
	end
	local pylons = {}
	for _, p in P.Pylons do
		local columns = {}
		for _, c in p.Columns do
			table.insert(columns, { x = c.x, y = c.y, z = c.z })
		end
		table.insert(pylons, { Index = p.Index, Columns = columns })
	end
	local boxes: { LaserRay.Box } = {}
	local floor = P.Spots.Floor
	for _, b in floor.Exclusions do
		table.insert(boxes, {
			Id = b.Id,
			C = { x = b.C.x, y = b.C.y, z = b.C.z },
			S = { x = b.S.x, y = b.S.y, z = b.S.z },
			Yaw = b.Yaw,
		})
	end
	local polygons = {}
	for _, polygon in dry.Polygons do
		local points = {}
		for _, q in polygon do
			table.insert(points, { x = q.x, y = q.y })
		end
		table.insert(polygons, points)
	end
	return {
		Production = {
			Rings = rings,
			Pylons = pylons,
			Spots = {
				Floor = {
					Centre = { x = floor.Centre.x, y = floor.Centre.y, z = floor.Centre.z },
					Z = floor.Z,
					Exclusions = boxes,
				},
			},
			LaserWall = { R = P.LaserWall.R, Z = P.LaserWall.Z },
		},
		Roof = { DryZone = { Polygons = polygons, ZMax = dry.ZMax, ZTop = dry.ZTop } },
	}
end

-- a spread preparation stepped to its outcome, and the steps it took
local function finish(job: LaserEngine.Job): (ShowTypes.Outcome<Rig>, number)
	local steps = 0
	while true do
		steps += 1
		local outcome = job.step()
		if outcome ~= nil then
			return outcome, steps
		end
	end
end

local VENUES: { Venue } = {}
do
	local stadium, eclipse = Kit.ShowVenues.hanmadang, Kit.ShowVenues.eclipse
	local sCase, eCase = CASES["stadium today"], CASES["ECLIPSE today"]
	local planned = SeoulShowPlan.Production.Anchors
	local sAnchors = RigRows.stadiumAnchors({
		Stage = planned.Stage,
		FloorCentre = planned.FloorCentre,
		Halo = planned.Halo,
		Ceiling = planned.Ceiling,
		RingGaps = planned.RingGaps,
		Stands = planned.Stands,
	})
	local eAnchors = eCase.build().anchors
	local sRays = LaserRay.stadium(stadiumPlan(), sAnchors, stadium.Rig.Clearance, stadium.Ripple.Travel)
	local eRays = LaserRay.eclipse(Plan, Kit.Detail, eclipse.Rig.Clearance)
	local sKeys, sHard = tracksOf(stadium)
	local eKeys, eHard = tracksOf(eclipse)
	table.insert(VENUES, {
		id = stadium.Id,
		name = sCase.name,
		rig = prepared(sCase.name, prepareInput(stadium, sCase, sAnchors, sRays)),
		clearance = StadiumClearance.venue(stadium.Rig, stadium.Ripple.Travel),
		keys = sKeys,
		hard = sHard,
	})
	-- ECLIPSE today (item 83): its stacks throw nothing, so the engine declines it and it keeps its own looks
	local today = prepare(eCase.name, prepareInput(eclipse, eCase, eAnchors, eRays))
	check(
		not today.ok and today.reason == ShowNames.Reason.Infeasible,
		"ECLIPSE today: the engine declines the venue (no live set throws a shape), which keeps its own looks"
	)
	-- ECLIPSE built: the fixture's Booth and Walls sets Live, so the engine is still tested there
	local built = CASES["ECLIPSE built"]
	local builtInput = prepareInput(eclipse, built, eAnchors, eRays)
	table.insert(VENUES, {
		id = eclipse.Id,
		name = built.name,
		rig = prepared(built.name, builtInput),
		clearance = EclipseClearance.venue(Plan, Kit.Detail, eclipse.Rig),
		keys = eKeys,
		hard = eHard,
	})
	-- the same preparation spread over frames reaches the same picks
	local job = LaserEngine.job(builtInput)
	local outcome, steps = finish(job)
	local same = false
	if outcome.ok then
		same = true
		local rig = outcome.value
		for key, pick in VENUES[2].rig.picks do
			same = same and table.concat(rig.picks[key].members, " ") == table.concat(pick.members, " ")
		end
	end
	check(same, `a preparation spread over frames reaches the same picks ({steps} steps on {built.name})`)
end

-- today's throwers per shape (INFO), and every pick's members live, partners together
for _, venue in VENUES do
	local parts, ok = {}, true
	local layout = venue.rig.layout
	for _, c in LaserSelect.candidates() do
		local pick = venue.rig.picks[LaserDraw.key(c.level, c.shape)]
		if #pick.members > 0 then
			table.insert(parts, `{c.level}:{c.shape} {#pick.members}`)
		end
		local inPick = {}
		for _, i in pick.members do
			inPick[i] = true
		end
		for _, i in pick.members do
			local j = layout.partner[i]
			ok = ok and layout.live[i] and (j == nil or inPick[j] == true)
		end
	end
	print(`INFO {venue.name} throws: {if #parts > 0 then table.concat(parts, ", ") else "nothing"}`)
	check(ok, `{venue.name}: every thrower is live and takes its shapes with its mirror partner`)
end

local CUE_PARAMS = CueMaps.params(Kit.ClubLife.Show.Cues)

local function compile(venue: Venue, key: string): Engine?
	local analysis: ShowTypes.TrackAnalysis = TrackData[key]
	local map = BeatMap.fromAnalysis(analysis)
	if not map.ok then
		return nil
	end
	local peaks: { number } = {}
	local cues = TrackCues.fromAnalysis(analysis, CUE_PARAMS)
	for _, cue in cues do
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
	return if outcome.ok then outcome.value else nil
end

-- the unit direction's angle to another, degrees
local function angle(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	return math.deg(math.acos(math.clamp(ax * bx + ay * by + az * bz, -1, 1)))
end

-- one track's item 66 measures over its samples
type Measure = {
	samples: number,
	lit: number,
	maxBeams: number,
	overCap: number,
	stillOver: number,
	offBar: number,
	flashes: number,
	segments: { LaserClearance.Segment },
	stillBy: { [string]: number },
}

local function isBarStart(engine: Engine, beat: number): boolean
	for _, s in engine.barStarts do
		if s == beat then
			return true
		end
	end
	return false
end

local function stepAt(engine: Engine, beat: number): LaserDraw.Step?
	for _, step in engine.steps do
		if beat >= step.startBeat and beat < step.endBeat then
			return step
		end
	end
	return nil
end

-- whether a beat is in a peak drop's burst bar
local function inBurst(engine: Engine, step: LaserDraw.Step?, beat: number): boolean
	return step ~= nil and step.star ~= nil and beat < engine.bars[step.startBar].endBeat
end

local function addSegments(venue: Venue, engine: Engine, out: LaserEngine.Out, list: { LaserClearance.Segment })
	local layout = venue.rig.layout
	for i, beams in out.beams do
		for _, b in beams do
			if b.lit then
				local e = layout.emitters[i]
				local d, hit = LaserRay.cast(venue.rig.rays, e.position, b.dx, b.dy, b.dz)
				if d ~= nil and hit ~= nil then
					local onRig = hit.kind == LaserRay.Kind.Halo or hit.kind == LaserRay.Kind.Corona
					local p = e.position
					table.insert(list, {
						emitter = e.id,
						from = p,
						to = { x = p.x + b.dx * d, y = p.y + b.dy * d, z = p.z + b.dz * d },
						ends = if onRig then LaserClearance.End.Rig else LaserClearance.End.Open,
					})
				end
			end
		end
	end
	local _ = engine
end

local function measure(venue: Venue, engine: Engine): Measure
	local m: Measure = {
		samples = 0,
		lit = 0,
		maxBeams = 0,
		overCap = 0,
		stillOver = 0,
		offBar = 0,
		flashes = 0,
		segments = {},
		stillBy = {},
	}
	local anchor: { [string]: { number } } = {}
	local lastHero: string? = nil
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local first = engine.barStarts[1]
	local beat = first
	local clearanceEvery = CHECK.ClearanceBars * BAR_BEATS
	while beat < engine.endBeat do
		ctx.beat = beat
		local out = LaserEngine.evaluate(engine, ctx, nil)
		local step = stepAt(engine, beat)
		m.samples += 1
		m.lit += if out.lit > 0 then 1 else 0
		m.maxBeams = math.max(m.maxBeams, out.lit)
		if out.lit > venue.rig.cap and not inBurst(engine, step, beat) then
			m.overCap += 1
		end
		local hold = (if step ~= nil then step.holdBars else ENGINE.Score.HoldBars.Edm) * BAR_BEATS
		for i, beams in out.beams do
			for k, b in beams do
				local id = `{i}:{k}`
				local a = anchor[id]
				if not b.lit then
					anchor[id] = nil
				elseif a == nil or angle(a[1], a[2], a[3], b.dx, b.dy, b.dz) >= CHECK.StillDegrees then
					anchor[id] = { b.dx, b.dy, b.dz, beat, hold }
				elseif beat - a[4] > math.max(hold, a[5]) then
					m.stillOver += 1
					local by = `{out.phase} {out.hero or "none"}/{out.accent or "none"}`
					m.stillBy[by] = (m.stillBy[by] or 0) + 1
					anchor[id] = { b.dx, b.dy, b.dz, beat, hold }
				end
				m.flashes += if b.flash then 1 else 0
			end
		end
		local hero = out.hero
		if hero ~= nil and lastHero ~= nil and hero ~= lastHero then
			local burstTurn = step ~= nil and step.star ~= nil and beat == engine.bars[step.startBar].startBeat + 1
			if not isBarStart(engine, beat) and not burstTurn then
				m.offBar += 1
			end
		end
		if hero ~= nil then
			lastHero = hero
		end
		if (beat - first) % clearanceEvery == 0 then
			addSegments(venue, engine, out, m.segments)
		end
		beat += CHECK.StepBeats
	end
	return m
end

local REDUCE_SHARE = TUNING.HoldBlankBeats / BAR_BEATS
local LIT_FLOOR = 1 - ENGINE.Sections.DarkShare - REDUCE_SHARE

for _, venue in VENUES do
	local started = os.clock()
	local bad = { cap = {}, still = {}, bar = {}, lit = {}, crowd = {}, compile = {} }
	local blocked, rays, maxBeams, fallbacks = 0, 0, 0, 0
	local unthrown: { [string]: number } = {}
	local blockers: { [string]: number } = {}
	local shares: { string } = {}
	for _, key in venue.keys do
		local engine = compile(venue, key)
		if engine == nil then
			table.insert(bad.compile, key)
			continue
		end
		for _, f in engine.fallbacks do
			fallbacks += 1
			local label = `{f.phase} {f.from}->{f.to or "dark"}`
			unthrown[label] = (unthrown[label] or 0) + 1
		end
		local m = measure(venue, engine)
		maxBeams = math.max(maxBeams, m.maxBeams)
		local share = m.lit / math.max(1, m.samples)
		if venue.hard[key] then
			table.insert(shares, string.format("%s %.2f", key, share))
		end
		if m.overCap > 0 then
			table.insert(bad.cap, key)
		end
		if m.stillOver > 0 then
			table.insert(bad.still, `{key} ({m.stillOver})`)
			for by, n in m.stillBy do
				print(`INFO {venue.name} still past its hold on {key}: {by} x{n}`)
			end
		end
		if m.offBar > 0 then
			table.insert(bad.bar, `{key} ({m.offBar})`)
		end
		if share < LIT_FLOOR then
			table.insert(bad.lit, string.format("%s %.2f", key, share))
		end
		rays += #m.segments
		for _, finding in LaserClearance.check(venue.clearance, m.segments) do
			local rule = finding.rule
			if rule == LaserClearance.Rule.Crowd or rule == LaserClearance.Rule.RigBand then
				table.insert(bad.crowd, `{key} {finding.emitter} {rule} {finding.id}`)
			elseif rule == LaserClearance.Rule.Blocked or rule == LaserClearance.Rule.BlockedLowest then
				blocked += 1
				local by = `{finding.kind} {rule}`
				blockers[by] = (blockers[by] or 0) + 1
			end
		end
	end
	local function named(list: { string }): string
		return if #list == 0 then "" else " (" .. table.concat(list, "; ", 1, math.min(#list, 6)) .. ")"
	end
	local labels: { string } = {}
	for label, n in unthrown do
		table.insert(labels, `{label} x{n}`)
	end
	table.sort(labels)
	print(`INFO {venue.name}: {#venue.keys} tracks, most beams lit at once {maxBeams}, {fallbacks} fallbacks`)
	print(`INFO {venue.name} fallbacks: {table.concat(labels, ", ")}`)
	print(`INFO {venue.name} lit share per hard track: {table.concat(shares, ", ")}`)
	local byKind: { string } = {}
	for by, n in blockers do
		table.insert(byKind, `{by} x{n}`)
	end
	table.sort(byKind)
	print(
		`INFO {venue.name}: {rays} rays checked for clearance, {blocked} Blocked findings ({table.concat(byKind, ", ")})`
	)
	print(string.format("INFO %s: tracks checked in %.1f s", venue.name, os.clock() - started))
	check(#bad.compile == 0, `{venue.name}: every track compiles{named(bad.compile)}`)
	check(#bad.cap == 0, `{venue.name}: beams lit at once stay within the cap outside a burst{named(bad.cap)}`)
	check(#bad.still == 0, `{venue.name}: no beam stays still past its genre's hold{named(bad.still)}`)
	check(#bad.bar == 0, `{venue.name}: shapes change only on bar lines (the burst's turn aside){named(bad.bar)}`)
	check(#bad.lit == 0, `{venue.name}: lasers lit on at least {LIT_FLOOR} of every track{named(bad.lit)}`)
	check(
		#bad.crowd == 0,
		`{venue.name}: no lit ray to its first hit dips into the crowd or the band{named(bad.crowd)}`
	)
end

-- REDUCE MOTION: no flash anywhere; a force: its shape from its downbeat to its end
do
	local venue = VENUES[1]
	local key = venue.keys[1]
	local engine = compile(venue, key) :: Engine
	local flashes = 0
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = true, force = nil }
	local beat = engine.barStarts[1]
	while beat < engine.endBeat do
		ctx.beat = beat
		local out = LaserEngine.evaluate(engine, ctx, nil)
		for _, beams in out.beams do
			for _, b in beams do
				flashes += if b.flash then 1 else 0
			end
		end
		beat += CHECK.StepBeats
	end
	check(flashes == 0, `REDUCE MOTION: no beam flashes on {key} ({flashes})`)
	local forced: string? = nil
	for k in engine.forced do
		forced = forced or k
	end
	if forced ~= nil then
		local layer = engine.forced[forced]
		local at = engine.barStarts[3]
		local untilBeat = engine.barStarts[5]
		local force: LaserEngine.Force = {
			level = layer.level :: LaserNames.Level,
			shape = layer.shape :: LaserNames.Shape,
			atBeat = at,
			untilBeat = untilBeat,
		}
		local probe: LaserEngine.Context = { beat = at, songTime = 0, reduceMotion = false, force = force }
		local during = LaserEngine.evaluate(engine, probe, nil).hero
		probe.beat = untilBeat
		local afterLit = LaserEngine.evaluate(engine, probe, nil).lit
		probe.force = nil
		local plain = LaserEngine.evaluate(engine, probe, nil).lit
		check(during == layer.shape, `a force draws its shape from its downbeat ({forced})`)
		check(afterLit == plain, "a force is over at its untilBeat: the frame is the plan's own")
	end
	local onsets: { ShowTypes.Onset } = {}
	local n = LaserEngine.onsets(engine, engine.barStarts[1], engine.endBeat, function(b: number): number
		return b
	end, 1, onsets)
	local ordered = true
	for k = 2, #onsets do
		ordered = ordered and onsets[k].time >= onsets[k - 1].time
	end
	check(n == #onsets and ordered, `the onsets come in time order in the flash guard's form ({n} on {key})`)
end

for reason, n in warned do
	print(`INFO warned {n}x: {reason}`)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
