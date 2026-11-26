--!strict
-- Offline tests for the coordinated-firing play recipes' windows and expected counts (brief 85 round 2;
-- ServerStorage.DalbitPlayKit.PlayKitRecipeCoordData's toS and want, and its NoPattern spans). On each venue's committed
-- track, every finest step (Kit.ShowCoord.Grid.StepBeats) of each case's run is resolved with the real patterns
-- (CoordPatterns over PatternValues.fromKit) and the resolver built as CoordVenue builds it, and the frame's Lasers layer is
-- drawn through LaserEngine.evaluate (as coord_prep drives it; the gate accepts every fire, which coord_prep proves the
-- room's own gate does). From those frames it derives what each case's recipe asserts and must equal what Data commits:
--   - heads: the most heads the Heads layer lights (every head at the level above 0) in the run;
--   - lasers: the most beams the engine lights; opensS (RUNWAY): the first second a beam lights;
--   - landing (ECLIPSE's CANOPY): the most landing lights, one per head lit up to Kit.ShowCoord.Landing.Budget and one
--     per par the Wash layer lights, at one step;
--   - peakSets (CAROUSEL's pointer): the distinct signatures of the heads lit brighter than the rest
--     (PlayKitRecipeCoordRules.peakSignature over the layer's levels); laserSets (KICK WAVE's firing): the distinct sets
--     of lit beams; strobeSets (CANOPY's pops): the distinct sets of strobes the Strobes layer lights or fires;
--   - toS: one beat after the earliest second by which every count of the case has reached its value for the whole run,
--     so the recipe's window holds every count it asserts (the stadium's RUNWAY lasers open at bar 5, past any fixed 8 s);
--   - RiserBurst: strobes (the most the Strobes layer lights before the black beat), and white (by family, the most
--     heads, beams and strobes in the white role in the drop's first beat); the black beat holds no lit head, beam or
--     strobe on any step;
--   - NoPattern: every step from the track's first beat to toS resolves to no frame, and the step at toS to one.
-- It catches a window that ends before what its recipe reads, and a committed count the pattern data no longer gives.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_recipe_windows.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BeatMap = require("../../client/Show/BeatMap")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local CoordVenueSites = require("../../client/CoordVenueSites")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local LAYER = CoordNames.Layer
local WHITE = LaserNames.Colour.White
local CASE = Data.Case
local STEP = Kit.ShowCoord.Grid.StepBeats
local PATTERNS = CoordPatterns.build(PatternValues.fromKit(Kit), function(message: string)
	error("coord_recipe_windows: " .. message)
end)
local GRID: SongGrid.Params = {
	BarBeats = Kit.ClubLife.BarBeats,
	PhraseBeats = Kit.ClubLife.PhraseBeats,
	StepBeats = STEP,
}
local LIT, DARK = "1", "0"
-- peakSignature's character for a head lit brighter than the rest: a pointer on it
local PEAK_HIGH = "2"
-- a window's bounds are committed times, each off its exact second by up to Data.Rounding: a bound is moved inward by two
-- of them (a drop less a beat), so a step on the exact boundary falls on its own side
local SLACK = 2 * Data.Rounding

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
local function quiet(_: string, _detail: string?) end
local function acceptAll(_: number): boolean
	return true
end

type VenueCase = { name: string, entry: any, manifest: ShowTypes.Manifest, plan: any, room: any }
-- one resolved step: its second, whether a frame played, and what each family shows
type Step = {
	t: number,
	framed: boolean,
	heads: number,
	whiteHeads: number,
	peaks: string,
	lasers: number,
	whiteLasers: number,
	laserSet: string,
	strobes: number,
	whiteStrobes: number,
	strobeSet: string,
	pars: number,
}
-- strobes: the layer that drives what the recipe reads as strobes (ECLIPSE's strobes; the stadium's LED bars, whose lens
-- lights StadiumStrobes flashes); pars: the layer whose fixtures each take a landing light (ECLIPSE's Wash, its
-- pars; nil at the stadium, whose washes are no landing light)
type Track = {
	engine: LaserEngine.Engine,
	map: BeatMap.BeatMap,
	grid: SongGrid.Grid,
	r: CoordResolve.Resolver,
	strobes: string,
	pars: string?,
}

local function trackOf(case: VenueCase, key: string, index: number): Track
	local id = case.entry.Id
	local engine, map = LaserHost.engine(case.room.laserHost, key, TrackData[key])
	assert(engine ~= nil and map ~= nil, case.name .. ": " .. key .. " has an engine")
	local grid = SongGrid.fromEngine(engine, GRID)
	assert(grid.ok, case.name .. ": " .. key .. "'s song grid")
	local hook = CoordVenueSites.hook(
		id,
		Kit.ShowVenues.eclipse.Id,
		Kit.ShowVenues.hanmadang.Id,
		case.plan,
		case.manifest,
		quiet
	)
	assert(hook ~= nil, case.name .. ": the venue has a sites hook")
	local sites = hook(engine.rig.layout.emitters)
	assert(sites.ok, case.name .. ": the venue's fixture sites")
	local bound = CoordVenueOrders.sites({
		venue = id,
		sites = sites.value,
		manifest = case.manifest,
		rules = Kit.ShowCoord.Orders[id],
		heads = Kit.ShowCoord.Heads,
	})
	assert(bound.ok, case.name .. ": the venue's orders")
	local r = CoordVenueOrders.resolver({
		venue = id,
		patterns = PATTERNS,
		orders = bound.value.orders,
		counts = bound.value.counts,
		barBeats = Kit.ClubLife.BarBeats,
		stepBeats = STEP,
		trackIndex = index,
	})
	local eclipse = id == Kit.ShowVenues.eclipse.Id
	local strobes = if eclipse then LAYER.Strobes else LAYER.LedBars
	local pars = if eclipse then LAYER.Wash else nil
	return { engine = engine, map = map, grid = grid.value, r = r, strobes = strobes, pars = pars }
end

-- a layer's lit count, white count and lit set (lit: level above 0, or a fire)
local function layerState(layer: CoordResolve.LayerOut?): (number, number, string)
	if layer == nil or not layer.active then
		return 0, 0, ""
	end
	local lit, white = 0, 0
	local set = table.create(layer.count)
	for i = 1, layer.count do
		local on = layer.level[i] > 0 or layer.fire[i]
		set[i] = if on then LIT else DARK
		lit += if on then 1 else 0
		white += if on and layer.colour[i] == WHITE then 1 else 0
	end
	return lit, white, table.concat(set)
end

local function headPeaks(layer: CoordResolve.LayerOut?): string
	if layer == nil or not layer.active then
		return ""
	end
	local lit, levels = table.create(layer.count), table.create(layer.count)
	for i = 1, layer.count do
		lit[i], levels[i] = layer.level[i] > 0, layer.level[i]
	end
	return Rules.peakSignature(lit, levels)
end

-- every finest step of the track in [from, to): resolved, and its Lasers layer drawn by the engine
local function scan(track: Track, from: number, to: number): { Step }
	local engine, map = track.engine, track.map
	local n = #engine.rig.layout.emitters
	local coord: LaserEngine.Coord = {
		looks = {},
		lookCount = 0,
		lookOf = table.create(n, 0),
		level = table.create(n, 0),
		colour = table.create(n, LaserNames.Colour.Hero),
		fire = table.create(n, false),
		fireTime = table.create(n, math.huge),
		value = table.create(n, 0),
	}
	local ctx: LaserEngine.Context =
		{ beat = 0, songTime = 0, reduceMotion = false, force = nil, steady = false, coord = coord }
	local sample: RoomTypes.BeatSample =
		{ beat = 0, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 }
	local pos = SongGrid.newPos()
	local out: { Step } = {}
	local beat = map.firstBeat
	local lastBeat = map.firstBeat + #map.times - 1
	while beat < lastBeat do
		local t = BeatMap.timeAt(map, beat)
		if t ~= nil and t >= from and t < to then
			sample.beat = beat
			local frame = if SongGrid.at(track.grid, sample, pos) then CoordResolve.frame(track.r, pos, false) else nil
			local s: Step = {
				t = t,
				framed = frame ~= nil,
				heads = 0,
				whiteHeads = 0,
				peaks = "",
				lasers = 0,
				whiteLasers = 0,
				laserSet = "",
				strobes = 0,
				whiteStrobes = 0,
				strobeSet = "",
				pars = 0,
			}
			if frame ~= nil then
				local heads = frame.layers[LAYER.Heads]
				s.heads, s.whiteHeads = layerState(heads)
				s.peaks = headPeaks(heads)
				s.strobes, s.whiteStrobes, s.strobeSet = layerState(frame.layers[track.strobes])
				s.pars = if track.pars ~= nil then layerState(frame.layers[track.pars]) else 0
				local layer = frame.layers[LAYER.Lasers]
				if layer ~= nil and layer.active then
					coord.looks, coord.lookCount = layer.looks, layer.lookCount
					for i = 1, layer.count do
						coord.level[i], coord.colour[i], coord.fire[i] = layer.level[i], layer.colour[i], layer.fire[i]
						coord.value[i], coord.lookOf[i] = layer.value[i], layer.lookOf[i]
						local at = if layer.fire[i] then BeatMap.timeAt(map, layer.fireBeat[i]) else nil
						coord.fireTime[i] = if at ~= nil then at else math.huge
					end
					ctx.beat, ctx.songTime = beat, t
					local drawn = LaserEngine.evaluate(engine, ctx, acceptAll)
					local set: { string } = {}
					for _, beams in drawn.beams do
						for _, b in beams do
							table.insert(set, if b.lit then LIT else DARK)
							s.whiteLasers += if b.lit and b.colour == WHITE then 1 else 0
						end
					end
					s.lasers, s.laserSet = drawn.lit, table.concat(set)
				end
			end
			table.insert(out, s)
		end
		beat += STEP
	end
	return out
end

-- a count over a run: its value, and the first second it reached each count k (at[k])
type Stat = { value: number, at: { [number]: number } }
local function stat(): Stat
	return { value = 0, at = {} }
end
local function most(s: Stat, value: number, t: number)
	for k = s.value + 1, value do
		s.at[k] = t
	end
	s.value = math.max(s.value, value)
end
-- the distinct signatures holding `mark` (a lit fixture; for the heads' peaks, one lit brighter)
local function distinct(steps: { Step }, of: (s: Step) -> string, mark: string): Stat
	local seen: { [string]: boolean } = {}
	local out = stat()
	for _, s in steps do
		local sig = of(s)
		if string.find(sig, mark, 1, true) ~= nil and seen[sig] == nil then
			seen[sig] = true
			most(out, out.value + 1, s.t)
		end
	end
	return out
end

-- the case's counts over its run, by the recipe's want keys
local function countsOf(steps: { Step }): { [string]: Stat }
	local heads, lasers, opens, landing = stat(), stat(), stat(), stat()
	for _, s in steps do
		most(heads, s.heads, s.t)
		most(landing, math.min(s.heads, Kit.ShowCoord.Landing.Budget) + s.pars, s.t)
		most(lasers, s.lasers, s.t)
		if s.lasers > 0 and opens.value == 0 then
			opens.value = Data.seconds(s.t)
			opens.at[opens.value] = s.t
		end
	end
	return {
		heads = heads,
		lasers = lasers,
		opensS = opens,
		landing = landing,
		peakSets = distinct(steps, function(s)
			return s.peaks
		end, PEAK_HIGH),
		laserSets = distinct(steps, function(s)
			return s.laserSet
		end, LIT),
		strobeSets = distinct(steps, function(s)
			return s.strobeSet
		end, LIT),
	}
end

-- the set counts the spec gives as a least (the firing's ranks, the pointer's stations, the strobes' steps): the pattern
-- data may show more distinct sets (one rank's tail over the next), never fewer
local AT_LEAST: { [string]: boolean } = { peakSets = true, laserSets = true, strobeSets = true }

local function checkCase(label: string, want: Data.Case, steps: { Step })
	local counts = countsOf(steps)
	local reached = want.startS
	local keys: { string } = {}
	local wants: Data.Want = want.want or {}
	for key in wants do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		local got = counts[key]
		local committed = (want.want :: Data.Want)[key]
		local value = if got ~= nil then got.value else nil
		local meets = value ~= nil
			and committed ~= nil
			and (value == committed or (AT_LEAST[key] and value > committed))
		check(
			meets,
			string.format(
				"%s: %s %s%s (the spec's), the pattern data gives %s",
				label,
				key,
				if AT_LEAST[key] then "at least " else "",
				tostring(committed),
				tostring(value)
			)
		)
		-- a count the data never reaches holds the window to the run's end
		local at = if meets and got ~= nil and committed ~= nil then got.at[committed] else nil
		reached = math.max(reached, if at ~= nil then at else want.endS)
	end
	local beatS = want.beatS
	local toS = Data.seconds(math.min(reached + beatS, want.endS))
	check(
		want.toS == toS,
		string.format("%s: toS %s, one beat past the last count reached gives %.3f", label, tostring(want.toS), toS)
	)
end

local function checkDrop(label: string, track: Track, want: Data.Case)
	local dropS, beatS = want.dropS :: number, want.beatS
	local before = scan(track, want.seekS, dropS - beatS - SLACK)
	local strobes = 0
	for _, s in before do
		strobes = math.max(strobes, s.strobes)
	end
	local black = scan(track, dropS - beatS - SLACK, dropS - SLACK)
	local lit = 0
	for _, s in black do
		lit = math.max(lit, s.heads + s.lasers + s.strobes)
	end
	check(#black > 0 and lit == 0, string.format("%s: the black beat lights nothing on any step (%d most)", label, lit))
	local hit = scan(track, dropS - SLACK, dropS + beatS - SLACK)
	local white: { [string]: number } = { heads = 0, lasers = 0, strobes = 0 }
	for _, s in hit do
		white.heads = math.max(white.heads, s.whiteHeads)
		white.lasers = math.max(white.lasers, s.whiteLasers)
		white.strobes = math.max(white.strobes, s.whiteStrobes)
	end
	-- the hit ends on the first step after the downbeat with no white head; from there to the drop's first bar's end
	-- no head shows white (BURST's heads bump in the track's colours)
	local bar = scan(track, dropS - SLACK, dropS + Kit.ClubLife.BarBeats * beatS - SLACK)
	local hitEnd: number? = nil
	local whiteAfter = 0
	for _, s in bar do
		if hitEnd == nil and s.t > dropS and s.whiteHeads == 0 then
			hitEnd = s.t
		end
		if hitEnd ~= nil then
			whiteAfter = math.max(whiteAfter, s.whiteHeads)
		end
	end
	local hitEndS = if hitEnd ~= nil then Data.seconds(hitEnd) else nil
	check(
		hitEndS ~= nil and want.hitEndS == hitEndS and whiteAfter == 0,
		string.format(
			"%s: the hit's white heads end at %s (the data gives %s) and none is white after it in the bar (%d)",
			label,
			tostring(want.hitEndS),
			tostring(hitEndS),
			whiteAfter
		)
	)
	local w: Data.Want = want.want or {}
	check(
		w.strobes == strobes,
		string.format("%s: strobes %s before the black beat, the data gives %d", label, tostring(w.strobes), strobes)
	)
	local committed: { [string]: number } = want.white or {}
	for fam, value in white do
		check(
			committed[fam] == value,
			string.format(
				"%s: white %s %s on the downbeat, the data gives %d",
				label,
				fam,
				tostring(committed[fam]),
				value
			)
		)
	end
end

-- the track's 0-based place in its venue's Kit playlist (CoordVenue's playlistIndex)
local function playlistIndex(venue: any, key: string): number
	local lists: { { string }? } = { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] }
	for _, list in lists do
		if list ~= nil then
			local at = table.find(list, key)
			if at ~= nil then
				return at - 1
			end
		end
	end
	return 0
end

local function runVenue(case: VenueCase)
	local id = case.entry.Id
	local venue = Data.Venues[id]
	local track = trackOf(case, venue.track, venue.index)
	for _, key in Data.Cases do
		local want = venue.cases[key]
		local label = string.format("%s %s", case.name, key)
		if key == CASE.RiserBurst then
			checkDrop(label, track, want)
		else
			-- the run's end is rounded to the millisecond (Data.seconds): a step within that rounding of it is the next
			-- run's first
			checkCase(label, want, scan(track, want.startS, want.endS - Data.Rounding))
		end
	end
	local quietRun = venue.noPattern
	local index = playlistIndex(case.entry, quietRun.track)
	check(
		quietRun.index == index,
		string.format(
			"%s no_pattern: %s's playlist place %d, the venue's lists give %d",
			case.name,
			quietRun.track,
			quietRun.index,
			index
		)
	)
	local spare = trackOf(case, quietRun.track, quietRun.index)
	local firstBeat = spare.map.firstBeat
	local beatS = Data.seconds(
		(BeatMap.timeAt(spare.map, firstBeat + 1) :: number) - (BeatMap.timeAt(spare.map, firstBeat) :: number)
	)
	check(
		quietRun.beatS == beatS,
		string.format(
			"%s no_pattern: beatS %s, the track's first beat gives %.3f",
			case.name,
			tostring(quietRun.beatS),
			beatS
		)
	)
	local steps = scan(spare, 0, quietRun.toS + quietRun.beatS)
	local framed, firstFramed = 0, math.huge
	for _, s in steps do
		if s.framed then
			framed += if s.t < quietRun.toS - SLACK then 1 else 0
			firstFramed = math.min(firstFramed, s.t)
		end
	end
	check(
		#steps > 0 and framed == 0 and Data.seconds(firstFramed) == quietRun.toS,
		string.format(
			"%s no_pattern: %s holds no pattern before %.3f s (%d framed steps; the first pattern at %.3f s)",
			case.name,
			quietRun.track,
			quietRun.toS,
			framed,
			firstFramed
		)
	)
end

runVenue({
	name = "ECLIPSE",
	entry = Kit.ShowVenues.eclipse,
	manifest = EclipseManifest.build(Plan, Kit),
	plan = Plan,
	room = EclipseRoom.build(Plan, Kit, quiet),
})
runVenue({
	name = "the stadium",
	entry = Kit.ShowVenues.hanmadang,
	manifest = SeoulManifest.build(SeoulPlan, Kit),
	plan = SeoulPlan,
	room = SeoulRoom.build(SeoulPlan, Kit, quiet),
})

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_recipe_windows: " .. failed .. " failed")
end
