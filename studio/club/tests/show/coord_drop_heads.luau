--!strict
-- Offline tests for the pattern slot's heads and strobes across a build into its drop on the real tracks (brief 85, the
-- Play's case 9 and the director's ruling on it): each venue's committed riser_burst track (PlayKitRecipeCoordData), its
-- real section map (LaserHost's engine, SongGrid), the six patterns over the venue's real sites and orders
-- (CoordPatternSites, CoordVenueOrders), resolved frame by frame as CoordVenue resolves them, and the stadium's own
-- peak-drop moment (VenueHeadLevels on the track's cue list, ClubRave's moment State) as RigStadium reads it.
-- What each check catches:
--   - RISER's strobes not firing (ECLIPSE's Strobes layer, the stadium's LedBars: a strobe with no fire from the recipe's
--     seek to the black beat), or the last flash's hold (Kit.ClubLife.Show.Flash.OnSeconds) running into the black beat;
--   - RISER's black beat not black: a head, a laser or a strobe lit in the build's last beat;
--   - BURST's hit not white: a head the Heads layer leaves out, below full or in a colour role other than white, or a
--     strobe (ECLIPSE's Strobes layer, the stadium's LedBars) not in a fire on the downbeat;
--   - the heads under a special moment: the slot not holding them through the moment's lead (the black beat) and the
--     hit (CoordVenueHeads.overMoment), or holding them past the hit's stage, so the moment never takes them back;
--   - the drop's moment missing from the track, so the precedence above is never exercised (the stadium only: ECLIPSE's
--     heads' moment runs on the same rule in RaveRigCones);
--   - CAROUSEL's hot station not in the second colour role (or a lit head out of the hot station not in the first);
--   - a white colour role on the heads under REDUCE MOTION.
-- The renderers show each role in the lasers' colours (CoordVenue.heads' colourOf at the stadium, the bus's headRole
-- through ClubRigHeads in ECLIPSE); that glue is proved by a Play.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_drop_heads.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit (and the house Plan) from them. It prints one line per check and ends with the totals; it exits with an error when
-- a check fails.
local BeatMap = require("../../client/Show/BeatMap")
local ClubRave = require("../../client/ClubRave")
local ClubWarn = require("../../client/ClubWarn")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordVenueHeads = require("../../client/CoordVenueHeads")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local EclipseManifest = require("../../client/EclipseManifest")
local FlashGuard = require("../../client/Show/FlashGuard")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local RaveBuses = require("../../client/RaveBuses")
local RaveShow = require("../../client/RaveShow")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local VenueHeadLevels = require("../../client/VenueHeadLevels")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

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

local LAYER = CoordNames.Layer
local WHITE = LaserNames.Colour.White
local function noWarn(_: string, _detail: string?) end
local values = PatternValues.fromKit(Kit)
local venues = CoordPatternSites.venues(Kit, Plan)
local patterns = CoordPatterns.build(values, noWarn)
-- samples a beat is cut into when a window is scanned: finer than the finest fire (half a sixteenth)
local PER_BEAT = 32

type Venue = {
	id: string,
	sites: CoordPatternSites.Venue,
	manifest: ShowTypes.Manifest,
	input: any,
}

-- the venue's resolver, its track's grid and beat map, as CoordVenue binds them
local function bind(v: Venue): (CoordResolve.Resolver, SongGrid.Grid, BeatMap.BeatMap, Data.Venue)
	local made = CoordVenueOrders.sites({
		venue = v.id,
		sites = v.sites.sites,
		manifest = v.manifest,
		rules = Kit.ShowCoord.Orders[v.id],
		heads = Kit.ShowCoord.Heads,
	})
	assert(made.ok, v.id .. ": the bound sites")
	local data = Data.Venues[v.id]
	local host = LaserHost.new(v.input, Kit, noWarn)
	local engine, map = LaserHost.engine(host, data.track, TrackData[data.track])
	assert(engine ~= nil and map ~= nil, v.id .. ": the track's engine")
	local grid = SongGrid.fromEngine(engine, {
		BarBeats = Kit.ClubLife.BarBeats,
		PhraseBeats = Kit.ClubLife.PhraseBeats,
		StepBeats = Kit.ShowCoord.Grid.StepBeats,
	})
	assert(grid.ok, v.id .. ": the track's grid")
	local r = CoordVenueOrders.resolver({
		venue = v.id,
		patterns = patterns,
		orders = made.value.orders,
		counts = made.value.counts,
		barBeats = values.barBeats,
		stepBeats = values.stepBeats,
		trackIndex = data.index,
	})
	return r, grid.value, map, data
end

-- the frame at track beat `beat`, as CoordVenue.lasers resolves it
local function frameAt(r: CoordResolve.Resolver, grid: SongGrid.Grid, beat: number, calm: boolean): CoordResolve.Frame?
	local pos = SongGrid.newPos()
	SongGrid.at(
		grid,
		{ beat = beat, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 },
		pos
	)
	return CoordResolve.frame(r, pos, calm)
end

-- the lit members of a layer (0 for a layer the frame doesn't hold)
local function litOf(frame: CoordResolve.Frame, layer: string): number
	local out = frame.layers[layer]
	local lit = 0
	if out ~= nil and out.active then
		for i = 1, out.count do
			if out.level[i] > 0 then
				lit += 1
			end
		end
	end
	return lit
end

local cases: { Venue } = {
	{
		id = Kit.ShowVenues.eclipse.Id,
		sites = venues.eclipse,
		manifest = EclipseManifest.build(Plan, Kit),
		input = LaserVenueInput.eclipse(Plan, Kit, Kit.ShowVenues.eclipse.Id, noWarn),
	},
	{
		id = Kit.ShowVenues.hanmadang.Id,
		sites = venues.stadium,
		manifest = SeoulManifest.build(SeoulShowPlan, Kit),
		input = LaserVenueInput.stadium(SeoulShowPlan, Kit, Kit.ShowVenues.hanmadang.Id, noWarn),
	},
}
local strobeLayer = { [Kit.ShowVenues.eclipse.Id] = LAYER.Strobes, [Kit.ShowVenues.hanmadang.Id] = LAYER.LedBars }

for _, v in cases do
	local r, grid, map, data = bind(v)
	local case = data.cases[Data.Case.RiserBurst]
	local dropS = assert(case.dropS, "RiserBurst has a drop")
	local drop = BeatMap.beatAt(map, dropS) :: number
	local downbeat = math.floor(drop + 0.5)
	local heads = #v.manifest.fixtures

	-- the black beat: every sample of the build's last beat
	local black = true
	for k = 0, PER_BEAT - 1 do
		local f = frameAt(r, grid, downbeat - 1 + k / PER_BEAT, false)
		black = black
			and f ~= nil
			and f.pattern == case.pattern
			and litOf(f, LAYER.Heads) + litOf(f, LAYER.Lasers) + litOf(f, strobeLayer[v.id]) == 0
	end
	check(black, `{v.id}: RISER's last beat is black on the heads, the lasers and the strobes`)

	-- the build's strobes from the recipe's seek to the black beat: every strobe fires, and the last fire's flash
	-- (Kit.ClubLife.Show.Flash.OnSeconds from its start, the renderers' hold) ends before the black beat
	local from = BeatMap.beatAt(map, case.seekS) :: number
	local firedOnce: { [number]: boolean } = {}
	local lastFire = -math.huge
	local members = 0
	for k = 0, math.floor((downbeat - 1 - from) * PER_BEAT) do
		local f = frameAt(r, grid, from + k / PER_BEAT, false)
		local out = if f ~= nil then f.layers[strobeLayer[v.id]] else nil
		if out ~= nil and out.active then
			members = out.count
			for i = 1, out.count do
				if out.fire[i] then
					firedOnce[i] = true
					lastFire = math.max(lastFire, out.fireBeat[i])
				end
			end
		end
	end
	local all = members > 0
	for i = 1, members do
		all = all and firedOnce[i] == true
	end
	local blackAt = BeatMap.timeAt(map, downbeat - 1) :: number
	local flashEnds = (BeatMap.timeAt(map, lastFire) or math.huge) + Kit.ClubLife.Show.Flash.OnSeconds
	check(
		all and flashEnds <= blackAt,
		string.format(
			"%s: every one of the %d strobes fires in the build, the last flash ending %.3f s before the black beat",
			v.id,
			members,
			blackAt - flashEnds
		)
	)

	-- the hit: the downbeat's first sample
	local hit = frameAt(r, grid, downbeat, false)
	local headsOut = if hit ~= nil then hit.layers[LAYER.Heads] else nil
	local allWhite = hit ~= nil and hit.pattern == case.thenPattern and headsOut ~= nil and headsOut.count == heads
	if allWhite and headsOut ~= nil then
		for i = 1, headsOut.count do
			allWhite = allWhite and headsOut.level[i] == 1 and headsOut.colour[i] == WHITE
		end
	end
	check(allWhite, `{v.id}: BURST's hit lights every head at full in the white role ({heads} heads)`)
	local strobes = if hit ~= nil then hit.layers[strobeLayer[v.id]] else nil
	local fired = strobes ~= nil and strobes.active and strobes.count > 0
	if fired and strobes ~= nil then
		for i = 1, strobes.count do
			fired = fired and strobes.fire[i] and strobes.colour[i] == WHITE
		end
	end
	check(fired, `{v.id}: BURST's hit fires every strobe once in white on the downbeat`)

	-- the slot over a moment: through the lead and the hit's stage, not from the next stage on (the resolver reuses its
	-- frame, so each is read as it is made)
	local blackFrame = frameAt(r, grid, downbeat - 0.5, false)
	local inLead = blackFrame ~= nil and CoordVenueHeads.overMoment(blackFrame, false, 0)
	local hitFrame = frameAt(r, grid, downbeat, false)
	local onHit = hitFrame ~= nil and CoordVenueHeads.overMoment(hitFrame, true, 0)
	local wave = frameAt(r, grid, downbeat + 1, false)
	local afterHit = wave ~= nil
		and (CoordVenueHeads.overMoment(wave, true, 1) or CoordVenueHeads.overMoment(wave, false, values.phraseBeats))
	check(
		inLead and onHit and not afterHit and not CoordVenueHeads.overMoment(nil, false, 0),
		`{v.id}: the slot holds the heads over a moment's lead and the hit, the moment from the next stage and its ease`
	)

	-- CAROUSEL: the pointer's hot station in the second colour, the rest in the first (never white), over its case's
	-- first bar
	local carousel = data.cases[Data.Case.Carousel]
	local start = BeatMap.beatAt(map, carousel.startS) :: number
	local hot, roles = 0, true
	for k = 0, Kit.ClubLife.BarBeats * PER_BEAT - 1 do
		-- mid-sample, clear of the committed start's millisecond rounding
		local f = frameAt(r, grid, start + (k + 1 / 2) / PER_BEAT, false)
		local out = if f ~= nil and f.pattern == carousel.pattern then f.layers[LAYER.Heads] else nil
		roles = roles and out ~= nil
		if out ~= nil then
			for i = 1, out.count do
				if out.fire[i] then
					hot += 1
					roles = roles and out.colour[i] == LaserNames.Colour.Accent
				elseif out.level[i] > 0 then
					roles = roles and out.colour[i] == LaserNames.Colour.Hero
				end
			end
		end
	end
	check(
		roles and hot > 0,
		`{v.id}: CAROUSEL's hot heads take the second colour role and the others the first ({hot} hot head-samples)`
	)

	-- REDUCE MOTION: no white role on the heads over the build and the drop's first bar
	local quiet = true
	for k = -4 * PER_BEAT, Kit.ClubLife.BarBeats * PER_BEAT do
		local f = frameAt(r, grid, downbeat + k / PER_BEAT, true)
		local out = if f ~= nil then f.layers[LAYER.Heads] else nil
		if out ~= nil and out.active then
			for i = 1, out.count do
				quiet = quiet and not (out.level[i] > 0 and out.colour[i] == WHITE)
			end
		end
	end
	check(quiet, `{v.id}: under REDUCE MOTION no head is lit in the white role across the build and the drop`)
end

-- the stadium's own moment on the same drop: on through the black beat (its lead), on at the hit
do
	local venue = Kit.ShowVenues.hanmadang
	local show = Kit.ClubLife.Show
	local data = Data.Venues[venue.Id]
	local case = data.cases[Data.Case.RiserBurst]
	local dropS = assert(case.dropS, "RiserBurst has a drop")
	local hard: { [string]: boolean } = {}
	for _, key in Kit.Sound.Party[venue.Lists.Hard] do
		hard[key] = true
	end
	local manifest = SeoulManifest.build(SeoulShowPlan, nil)
	local levels = VenueHeadLevels.new({
		params = assert(ClubRave.params(Kit.ClubLife.Client), "the rave's params"),
		heads = #manifest.fixtures,
		hard = hard,
		tracks = TrackData,
		tempo = Kit.ClubLife.Tempo,
		cues = RaveShow.trackCues(show.Cues, ClubWarn.new("coord_drop_heads", noWarn)),
		flashMaxRate = show.Flash.MaxRate,
		emitters = FlashGuard.emitters(),
		calmRate = show.Flash.CalmRate,
		flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
		warn = noWarn,
	})
	local bus = RaveBuses.new()
	local function stateAt(t: number): ClubRave.State?
		VenueHeadLevels.write(levels, bus, data.track, t, 1, false, false)
		return VenueHeadLevels.state(levels)
	end
	-- from a bar before, so the cue State runs into the lead as it does in play
	local t = dropS - Kit.ClubLife.BarBeats * case.beatS
	while t < dropS - case.beatS / 2 do
		stateAt(t)
		t += case.beatS / PER_BEAT
	end
	-- the State is the levels' own record, read as each write leaves it
	local lead = stateAt(dropS - case.beatS / 2)
	local inLead = lead ~= nil and lead.momentBlend ~= nil and lead.momentOn ~= true
	local at = stateAt(dropS + case.beatS / 4)
	check(
		inLead and at ~= nil and at.momentOn == true,
		`{venue.Id}: the track's peak-drop moment is in its lead through the black beat and on at the hit`
	)
end

print(string.format("coord_drop_heads: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("coord_drop_heads: %d failed", failed))
end
