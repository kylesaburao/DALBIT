--!strict
-- Offline tests for the pattern slot's lamps (brief 85 items 4 and 7; studio/club/client/CoordVenueLamps.luau) and the
-- renderers that take them. Each check names the failure it catches:
--   fill: no frame gives nil (no pattern: every renderer's own path); each active lamp layer is copied index by index
--     (level, role, fire, fire beat), an inactive one is absent, the pair and the landing base ride along, and a later
--     frame reuses the same tables (no allocation per frame);
--   wish and flashed: a fire asks once per fire beat, a refused ask asks again, a new fire beat asks again, and an index
--     past the layer's count or a missing one never asks;
--   colours: a role takes the lasers' colours (Kit's, through RoomSettings.Accents), white the white;
--   ECLIPSE's numbering: CoordSites' Strobes and Wash ids follow Build.Club's model numbers (the outer ring's strobes, then
--     the inner's; the pars in Plan.WASH_PARS order), and EclipseLed is CoordSites' Led order;
--   the halo: each outer segment shows the arc nearest its angle, the inner ring and the corona their elements, nil
--     without a Led layer;
--   the stadium: stadiumIndex maps the real plan's LED strip runs to their Led index, ledLevels lays each run's level
--     on its columns and each bar's on its column, passes the bus's other walls through, and gives nil without a layer;
--   barStrobes: the bars' lens lights take the LedBars layer's fires while no Strobes layer plays (every stadium
--     pattern fires its strobes as LedBars), the Strobes layer's while it plays, and none with neither;
--   the LED wall's colour (ClubRigLed: the Wall element's, its built colour back once the pattern lets go), the DJ front
--     light (RaveRigDj: the DJ element's level and colour), the stadium's per-run and per-bar tints (ledTints);
--   the halo's tint: RaveRigLoop tints toward the lasers' colour while the slot's tints are given, the rave's own without;
--   the renderers: ClubRigLook's strobes flash once per fire at its level (ClubRigPars), the pars and the LED wall take
--     the layer's level and colour, StadiumStrobes.writeLamps lights the addressed bar and StadiumFixtures.write the
--     addressed wash; with no lamps each runs as before; under reduce motion no strobe flashes; under the staff's Off
--     cue every par is dark and shown gives the renderers no lamps (a stale frame lights nothing); and fires far faster
--     than the flash rate still flash each lamp at most once a gap (the per-lamp limiter stays in the path).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_lamps.luau kit studio/npc/tests/kit.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/StadiumStrobes.luau studio/club/client/StadiumFixtures.luau studio/club/client/RaveRigLoop.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau
-- The runner passes Kit's source, the Roblox stubs' host and the nine renderers' sources in as `...`; the renderers load
-- here behind their requires. It prints one line per check and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc, lookSrc, configSrc, parsSrc, ledSrc, strobesSrc, fixturesSrc, loopSrc, djLightSrc, djSrc = ...
local BuildNames = require("../../../build/BuildNames")
local ClubNames = require("../../client/ClubNames")
local ClubRave = require("../../client/ClubRave")
local ClubRigNames = require("../../client/ClubRigNames")
local ClubWarn = require("../../client/ClubWarn")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordSites = require("../../client/Show/Coord/CoordSites")
local CoordPatternSites = require("./CoordPatternSites")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local CoordVenueLamps = require("../../client/CoordVenueLamps")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local EclipseManifest = require("../../client/EclipseManifest")
local FixturePose = require("../../client/FixturePose")
local FlashGuard = require("../../client/Show/FlashGuard")
local HaloShow = require("../../client/HaloShow")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternChecks = require("./PatternChecks")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local RaveBuses = require("../../client/RaveBuses")
local RoomNames = require("../../client/Show/RoomNames")
local RoomSettings = require("../../client/RoomSettings")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulRoom = require("../../client/SeoulRoom")
local StepTint = require("../../client/StepTint")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local StadiumRigNames = require("../../client/StadiumRigNames")
local VenueLevel = require("../../client/VenueLevel")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

local LAYER = CoordNames.Layer
local COLOUR = LaserNames.Colour
local LED_ID = CoordSites.LedId
local PAIR: LaserNames.ColourPair = LaserNames.ColourPairs[1]
local D = Kit.Detail
-- a frame's seconds (60 frames a second) and a run's length
local FRAME, SECONDS = 1 / 60, 2
local SLACK = 1e-9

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

local function warnLine(m: string)
	print("warned: " .. m)
end

-- the Luau built-ins the loaded sources read
local GLOBALS = table.freeze({
	assert = assert,
	error = error,
	math = math,
	next = next,
	rawequal = rawequal,
	string = string,
	table = table,
	tonumber = tonumber,
	tostring = tostring,
	type = type,
	Color3 = {
		new = function(r: number, g: number, b: number): { number }
			return { r, g, b }
		end,
	},
})

-- the source behind the requires its map gives (a type-only require gets an empty table)
local function loaded(src: string, name: string, modules: { [string]: any }): any
	local own: { [string]: any } = {}
	own.require = function(path: string): any
		return assert(modules[path], name .. " requires " .. path)
	end
	local env: any = setmetatable(own, { __index = GLOBALS })
	local chunk = assert(loadstring(src, name))
	setfenv(chunk, env)
	return chunk()
end

local COORD: { [string]: any } = {
	["./Show/Coord/CoordNames"] = CoordNames,
	["./Show/Coord/CoordSites"] = CoordSites,
	["./CoordVenueLamps"] = CoordVenueLamps,
}
local function withCoord(modules: { [string]: any }): { [string]: any }
	for path, m in COORD do
		modules[path] = m
	end
	return modules
end

local ClubRigConfig = loaded(configSrc, "ClubRigConfig", {
	["./ClubRigNames"] = ClubRigNames,
	["../DalbitShared/Kit"] = Kit,
})
local ClubRigLook = loaded(
	lookSrc,
	"ClubRigLook",
	withCoord({
		["./ClubNames"] = ClubNames,
		["./ClubRigHook"] = {},
		["./ClubRigState"] = {},
		["./Show/FlashGuard"] = FlashGuard,
		["../DalbitShared/BuildNames"] = BuildNames,
	})
)
local ClubRigPars = loaded(
	parsSrc,
	"ClubRigPars",
	withCoord({ ["./ClubNames"] = ClubNames, ["./ClubRigNames"] = ClubRigNames, ["./ClubRigState"] = {} })
)
local ClubRigLed = loaded(ledSrc, "ClubRigLed", withCoord({ ["./ClubRigFixtures"] = {}, ["./ClubRigState"] = {} }))
local StadiumStrobes = loaded(
	strobesSrc,
	"StadiumStrobes",
	withCoord({
		["./ClubWarn"] = ClubWarn,
		["./Show/FlashGuard"] = FlashGuard,
		["./Show/RoomNames"] = RoomNames,
		["./RigWatch"] = { add = function() end },
		["./RoomBus"] = {},
		["../DalbitShared/BuildNames"] = BuildNames,
	})
)
local StadiumFixtures = loaded(
	fixturesSrc,
	"StadiumFixtures",
	withCoord({
		["./ClubWarn"] = ClubWarn,
		["./FixturePose"] = FixturePose,
		["./RigWatch"] = { add = function() end },
		["./Show/ShowTypes"] = {},
		["./StadiumRigNames"] = StadiumRigNames,
		["./VenueLevel"] = VenueLevel,
		["./VenueShow"] = {},
		["../DalbitShared/BuildNames"] = BuildNames,
		["../DalbitShared/Kit"] = Kit,
	})
)

-- a resolved layer (CoordResolve.LayerOut) over these per-fixture values
local function layerOut(
	levels: { number },
	colours: { LaserNames.Colour },
	fires: { boolean },
	beats: { number }
): CoordResolve.LayerOut
	local count = #levels
	local zero = table.create(count, 0)
	return {
		active = true,
		count = count,
		level = levels,
		colour = colours,
		accentShare = zero,
		fire = fires,
		fireBeat = beats,
		value = zero,
		looks = {},
		lookCount = 0,
		lookOf = table.create(count, 0),
		heads = nil,
		headLook = nil,
		headLandBeat = 0,
		headWindow = 0,
	}
end

local function frameOf(layers: { [string]: CoordResolve.LayerOut }): CoordResolve.Frame
	return {
		pattern = "TEST",
		stage = 1,
		lead = {},
		variant = nil,
		held = false,
		layers = layers,
		landing = { base = 0, hot = 0 },
	}
end

-- fill ---------------------------------------------------------------------------------------------------------------
do
	local w = CoordVenueLamps.new()
	check(CoordVenueLamps.fill(w, nil, PAIR, nil) == nil, "fill: no frame gives no lamps (every path its own)")
	local strobes = layerOut({ 1, 0 }, { COLOUR.White, COLOUR.White }, { true, false }, { 4, 0 })
	local wash = layerOut({ 0.4, 0.7 }, { COLOUR.Hero, COLOUR.Accent }, { false, false }, { 0, 0 })
	local inactive = layerOut({ 1 }, { COLOUR.Hero }, { false }, { 0 })
	inactive.active = false
	local lamps = CoordVenueLamps.fill(
		w,
		frameOf({ [LAYER.Strobes] = strobes, [LAYER.Wash] = wash, [LAYER.Led] = inactive }),
		PAIR,
		7
	)
	check(lamps ~= nil, "fill: a frame gives lamps")
	if lamps ~= nil then
		local s, p = lamps.layers[LAYER.Strobes], lamps.layers[LAYER.Wash]
		check(
			s ~= nil and s.count == 2 and s.level[1] == 1 and s.fire[1] and s.fireBeat[1] == 4 and not s.fire[2],
			"fill: the Strobes layer is copied index by index"
		)
		check(
			p ~= nil and p.level[2] == 0.7 and p.colour[1] == COLOUR.Hero and p.colour[2] == COLOUR.Accent,
			"fill: the Wash layer's levels and roles are copied"
		)
		check(lamps.layers[LAYER.Led] == nil, "fill: an inactive layer is absent (its renderer keeps its own)")
		check(lamps.layers[LAYER.LedBars] == nil, "fill: a layer the frame lacks is absent")
		check(lamps.pair.hero == PAIR.hero and lamps.pair.accent == PAIR.accent, "fill: the track's pair rides along")
		check(lamps.landing == 7, "fill: the landing base rides along")
		local again = CoordVenueLamps.fill(w, frameOf({ [LAYER.Strobes] = strobes }), PAIR, nil)
		check(
			again ~= nil and again == lamps and again.layers[LAYER.Strobes] == s and again.layers[LAYER.Wash] == nil,
			"fill: a later frame reuses the writer's tables and drops a layer that stopped"
		)
	end
end

-- wish and flashed ----------------------------------------------------------------------------------------------------
do
	local w = CoordVenueLamps.new()
	local layer = layerOut({ 1, 1 }, { COLOUR.White, COLOUR.White }, { true, false }, { 8, 0 })
	local lamps = CoordVenueLamps.fill(w, frameOf({ [LAYER.Strobes] = layer }), PAIR, nil)
	local l = CoordVenueLamps.layerOf(lamps, LAYER.Strobes)
	assert(l ~= nil, "the strobes layer")
	local done: { [number]: number } = {}
	check(CoordVenueLamps.wish(l, 1, done), "wish: a fire asks to flash")
	check(CoordVenueLamps.wish(l, 1, done), "wish: a refused ask (not recorded) asks again")
	CoordVenueLamps.flashed(l, 1, done)
	check(not CoordVenueLamps.wish(l, 1, done), "wish: an accepted fire does not ask again (one flash a fire)")
	check(not CoordVenueLamps.wish(l, 2, done), "wish: a lamp in no fire does not ask")
	check(
		not CoordVenueLamps.wish(l, 3, done) and not CoordVenueLamps.wish(l, nil, done),
		"wish: an index past the count or none never asks"
	)
	l.fireBeat[1] = 9
	check(CoordVenueLamps.wish(l, 1, done), "wish: the next fire beat asks again")
	CoordVenueLamps.flashed(l, 1, done)
	l.fire[1] = false
	check(
		not CoordVenueLamps.wish(l, 1, done) and done[1] == nil,
		"wish: out of a fire the lamp forgets its last flash"
	)
	l.fire[1] = true
	check(CoordVenueLamps.wish(l, 1, done), "wish: a fire on the same beat again (a seek back) flashes again")
end

-- colours -------------------------------------------------------------------------------------------------------------
do
	local accents, white = CoordVenueLamps.colours(Kit)
	local lamps = CoordVenueLamps.fill(CoordVenueLamps.new(), frameOf({}), PAIR, nil)
	assert(lamps ~= nil, "lamps")
	local violet = RoomSettings.Accents[ClubRave.VIOLET]
	local red = RoomSettings.Accents[ClubRave.RED]
	check(accents[violet] == Kit.LightColorUv and accents[red] == Kit.ClubLife.Rave.RedLight, "colours: Kit's accents")
	check(white == Kit.LightColorLed, "colours: Kit's white")
	check(
		CoordVenueLamps.colourOf(lamps, COLOUR.Hero, accents, white) == accents[PAIR.hero]
			and CoordVenueLamps.colourOf(lamps, COLOUR.Accent, accents, white) == accents[PAIR.accent]
			and CoordVenueLamps.colourOf(lamps, COLOUR.White, accents, white) == white,
		"colourOf: hero and accent the pair's colours, white the white"
	)
end

-- ECLIPSE's numbering --------------------------------------------------------------------------------------------------
do
	local manifest = EclipseManifest.build(Plan, Kit)
	local made = CoordSites.eclipse(Plan, {}, manifest)
	check(made.ok, "CoordSites.eclipse builds")
	if made.ok then
		local ids: { [string]: { string } } = {}
		for _, site in made.value.sites do
			local list = ids[site.ref.layer] or {}
			table.insert(list, site.ref.id)
			ids[site.ref.layer] = list
		end
		local strobes = table.clone(Plan.HALO_OUTER_STROBES)
		table.move(Plan.HALO_INNER_STROBES, 1, #Plan.HALO_INNER_STROBES, #strobes + 1, strobes)
		local okStrobes = #ids[LAYER.Strobes] == #strobes
		for n, deg in strobes do
			okStrobes = okStrobes and ids[LAYER.Strobes][n] == "Strobe" .. string.format("%g", deg)
		end
		check(okStrobes, "CoordSites' strobe n is Build.Club's Strobe_n (outer ring's, then inner's)")
		local okPars = #ids[LAYER.Wash] == #Plan.WASH_PARS
		for n, deg in Plan.WASH_PARS do
			okPars = okPars and ids[LAYER.Wash][n] == "Par" .. string.format("%g", deg)
		end
		check(okPars, "CoordSites' par n is Build.Club's Par_n (Plan.WASH_PARS order)")
		local okLed = #ids[LAYER.Led] == 8
		for n, id in ids[LAYER.Led] do
			okLed = okLed and CoordVenueLamps.EclipseLed[id] == n
		end
		check(okLed, "EclipseLed is CoordSites' Led order")
	end
	check(
		CoordVenueLamps.numberOf("Strobe_3") == 3
			and CoordVenueLamps.numberOf("Par_12") == 12
			and CoordVenueLamps.numberOf(BuildNames.Rig.Lens) == nil,
		"numberOf: a model's trailing number, none without"
	)
end

-- the halo --------------------------------------------------------------------------------------------------------------
do
	local led = table.create(8, 0)
	local roles: { LaserNames.Colour } = table.create(8, COLOUR.White)
	led[CoordVenueLamps.EclipseLed[LED_ID.HaloE]] = 0.1
	led[CoordVenueLamps.EclipseLed[LED_ID.HaloN]] = 0.2
	led[CoordVenueLamps.EclipseLed[LED_ID.HaloW]] = 0.3
	led[CoordVenueLamps.EclipseLed[LED_ID.HaloS]] = 0.4
	led[CoordVenueLamps.EclipseLed[LED_ID.Inner]] = 0.5
	led[CoordVenueLamps.EclipseLed[LED_ID.Corona]] = 0.6
	roles[CoordVenueLamps.EclipseLed[LED_ID.HaloN]] = COLOUR.Accent
	local w = CoordVenueLamps.new()
	local outer, inner, corona = HaloShow.RINGS[1], HaloShow.RINGS[2], HaloShow.RINGS[3]
	type Seg = { ring: string, u: number, i: number }
	local segments: { Seg } = {
		{ ring = outer, u = 0.02, i = 1 },
		{ ring = outer, u = 0.26, i = 2 },
		{ ring = outer, u = 0.49, i = 3 },
		{ ring = outer, u = 0.76, i = 4 },
		{ ring = outer, u = 0.97, i = 5 },
		{ ring = inner, u = 0.3, i = 1 },
		{ ring = corona, u = 0.3, i = 1 },
	}
	local function place(e: Seg): (string, number, number)
		return e.ring, e.u, e.i
	end
	local none = CoordVenueLamps.fill(w, frameOf({}), PAIR, nil)
	check(CoordVenueLamps.halo(w, none, segments, place, 2) == nil, "halo: no Led layer gives nil (the room's loop)")
	local layer = layerOut(led, roles, table.create(8, false), table.create(8, 0))
	local lamps = CoordVenueLamps.fill(w, frameOf({ [LAYER.Led] = layer }), PAIR, nil)
	local loop = CoordVenueLamps.halo(w, lamps, segments, place, 2)
	check(loop ~= nil, "halo: a Led layer gives a loop")
	if loop ~= nil and lamps ~= nil then
		local o = loop.byRing[outer].levels
		check(
			o[1] == 0.1 and o[2] == 0.2 and o[3] == 0.3 and o[4] == 0.4 and o[5] == 0.1,
			"halo: each outer segment shows its nearest arc (E, N, W, S round the turn)"
		)
		check(
			loop.byRing[outer].accentShares[2] == 1 and loop.byRing[outer].accentShares[1] == 0,
			"halo: accent shares"
		)
		check(loop.byRing[inner].levels[1] == 0.5, "halo: the inner ring its element")
		check(
			loop.byRing[corona].levels[1] == 0.6 and loop.lightSample[1] == 1 and loop.lightSample[2] == 1,
			"halo: the corona and its lights its element"
		)
		check(CoordVenueLamps.haloAccent(lamps) == PAIR.accent, "haloAccent: the first lit accent element's")
	end
end

-- the stadium's index and LED levels ----------------------------------------------------------------------------------
-- a limiter that accepts every fire
local function acceptAll(_wall: string): boolean
	return true
end

do
	local plan: SeoulRoom.PlanInput = SeoulShowPlan
	local family = plan.Production.Names.Family
	local strips, bars, washes = {}, {}, {}
	local runs: { string } = {}
	for _, row in plan.Production.Fixtures do
		if row.Family == family.LedStrip then
			table.insert(strips, row.BindingKey)
			table.insert(runs, row.Id)
		elseif row.Family == family.LedBar then
			table.insert(bars, row.BindingKey)
		elseif row.Family == family.Wash then
			table.insert(washes, row.BindingKey)
		end
	end
	local ids = { [LAYER.Led] = strips, [LAYER.LedBars] = bars, [LAYER.Strobes] = bars, [LAYER.Wash] = washes }
	local fixtures = SeoulRoom.fixtures(plan, Kit, RaveBuses.new().LED)
	local st = CoordVenueLamps.stadium(plan, fixtures)
	local index = CoordVenueLamps.stadiumIndex(ids, plan)
	check(index.strips[runs[3]] == 3 and index.bars[bars[2]] == 2, "stadiumIndex: a strip run and a bar by index")
	local w = st.writer
	local none = CoordVenueLamps.fill(w, frameOf({}), PAIR, nil)
	check(
		CoordVenueLamps.ledLevels(w, none, index, nil, st.walls, st.bars, acceptAll) == nil,
		"ledLevels: no Led or LedBars layer gives nil (the strips' own)"
	)
	local stripLevels = table.create(#strips, 0)
	stripLevels[3] = 0.8
	local barLevels = table.create(#bars, 0)
	barLevels[2] = 0.6
	local lamps = CoordVenueLamps.fill(
		w,
		frameOf({
			[LAYER.Led] = layerOut(
				stripLevels,
				table.create(#strips, COLOUR.Hero),
				table.create(#strips, false),
				table.create(#strips, 0)
			),
			[LAYER.LedBars] = layerOut(
				barLevels,
				table.create(#bars, COLOUR.Hero),
				table.create(#bars, false),
				table.create(#bars, 0)
			),
		}),
		PAIR,
		nil
	)
	local barsFixture = st.bars
	assert(barsFixture ~= nil, "the stadium has bars")
	local other = { 0.25 }
	local room = { OtherWall = other }
	local out = CoordVenueLamps.ledLevels(w, lamps, index, room, st.walls, barsFixture, acceptAll)
	check(out ~= nil, "ledLevels: a layer gives levels")
	if out ~= nil then
		local run = out[runs[3]]
		local allCols = run ~= nil and #run == st.walls[runs[3]]
		if run ~= nil then
			for _, v in run do
				allCols = allCols and v == 0.8
			end
		end
		check(allCols, "ledLevels: a strip run's level on every column")
		local barList = out[barsFixture.key]
		check(barList ~= nil and barList[barsFixture.samples[bars[2]]] == 0.6, "ledLevels: a bar's level on its column")
		check(out.OtherWall == other, "ledLevels: the bus's other walls pass through")
		local tints = CoordVenueLamps.ledTints(w, lamps, index, st.walls, barsFixture, "white")
		local runTints = if tints ~= nil then tints[runs[3]] else nil
		check(
			runTints ~= nil and runTints[1] == PAIR.hero and #runTints == st.walls[runs[3]],
			"ledTints: a strip run's own tint (its role's accent) on every column"
		)
		local barTints = if tints ~= nil then tints[barsFixture.key] else nil
		check(
			barTints ~= nil and barTints[barsFixture.samples[bars[2]]] == PAIR.hero,
			"ledTints: a bar's own tint on its column"
		)
		check(
			CoordVenueLamps.ledTints(w, nil, index, st.walls, barsFixture, "white") == nil,
			"ledTints: no layer gives nil (the frame's tint)"
		)
	end
	-- the bars' lens strobes: the LedBars layer's fires with no Strobes layer (every stadium pattern), the Strobes
	-- layer's when it plays, none with neither
	local barLayer, barIndex = CoordVenueLamps.barStrobes(lamps, index)
	check(
		barLayer ~= nil and barLayer == CoordVenueLamps.layerOf(lamps, LAYER.LedBars) and barIndex == index.bars,
		"barStrobes: with no Strobes layer the bars' lens lights take the LedBars layer, by bar name"
	)
	local both = CoordVenueLamps.fill(
		CoordVenueLamps.new(),
		frameOf({
			[LAYER.Strobes] = layerOut(
				barLevels,
				table.create(#bars, COLOUR.White),
				table.create(#bars, false),
				table.create(#bars, 0)
			),
			[LAYER.LedBars] = layerOut(
				barLevels,
				table.create(#bars, COLOUR.Hero),
				table.create(#bars, false),
				table.create(#bars, 0)
			),
		}),
		PAIR,
		nil
	)
	local ownLayer, ownIndex = CoordVenueLamps.barStrobes(both, index)
	check(
		ownLayer ~= nil and ownLayer == CoordVenueLamps.layerOf(both, LAYER.Strobes) and ownIndex == index.strobes,
		"barStrobes: a playing Strobes layer drives the lens lights"
	)
	local neither = CoordVenueLamps.fill(CoordVenueLamps.new(), frameOf({}), PAIR, nil)
	local noLayer, noIndex = CoordVenueLamps.barStrobes(neither, index)
	check(noLayer == nil and noIndex == nil, "barStrobes: neither layer gives none (the strobes' own path)")
	check(CoordVenueLamps.barStrobes(nil, index) == nil, "barStrobes: no lamps gives none")
end

-- ClubRigLook and ClubRigPars: the strobes ---------------------------------------------------------------------------------
local STROBE_COUNT = 2

-- a look state with two strobes numbered 1 and 2 (their models' numbers) under the default cue
local function lookState(calm: boolean): any
	local cfg = table.clone(ClubRigConfig.read(function(_name: string): any
		return 1
	end))
	local strobeKeys, fxStrobes = {}, {}
	for i = 1, STROBE_COUNT do
		strobeKeys[i] = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, BuildNames.Rig.Strobes .. i)
		fxStrobes[i] = { part = {}, light = {}, number = i }
	end
	return {
		cfg = cfg,
		cue = BuildNames.Rig.CueDefault,
		clock = 0,
		dt = FRAME,
		dropUntil = -math.huge,
		raveFlash = false,
		calm = calm,
		off = false,
		raveBoost = 1,
		life = nil,
		emitters = FlashGuard.emitters(),
		strobeKeys = strobeKeys,
		headKeys = {},
		strobeLit = table.create(STROBE_COUNT, false),
		headOn = {},
		headLit = {},
		strobeFire = {},
		strobeLevel = {},
		fx = { strobes = fxStrobes, pars = {}, walls = {} },
		lamps = nil,
	}
end

-- a strobes layer over the two strobes: the first in a fire at beat, at level
local function strobeLamps(w: CoordVenueLamps.Writer, beat: number, level: number): CoordVenueLamps.Lamps?
	return CoordVenueLamps.fill(
		w,
		frameOf({
			[LAYER.Strobes] = layerOut({ level, 0 }, { COLOUR.White, COLOUR.White }, { true, false }, { beat, 0 }),
		}),
		PAIR,
		nil
	)
end

do
	local s = lookState(false)
	for _ = 1, SECONDS / FRAME do
		s.clock += FRAME
		ClubRigLook.flashes(s)
	end
	check(
		not s.strobeLit[1] and not s.strobeLit[2],
		"ClubRigLook: no lamps, no drop: the strobes stay their own (dark)"
	)
	local w = CoordVenueLamps.new()
	s.lamps = strobeLamps(w, 4, 0.5)
	local lit, edges = false, 0
	for _ = 1, SECONDS / FRAME do
		s.clock += FRAME
		ClubRigLook.flashes(s)
		if s.strobeLit[1] and not lit then
			edges += 1
		end
		lit = s.strobeLit[1]
	end
	check(edges == 1, "ClubRigLook: a standing fire flashes its strobe once (" .. edges .. " flashes)")
	check(not s.strobeLit[2], "ClubRigLook: a strobe in no fire stays dark")
	s.lamps = strobeLamps(w, 5, 0.5)
	s.clock += FRAME
	ClubRigLook.flashes(s)
	check(s.strobeLit[1] and s.strobeLevel[1] == 0.5, "ClubRigLook: the next fire flashes at its level")
	local light = s.fx.strobes[1].light
	ClubRigPars.strobes(s)
	check(light.Brightness == s.cfg.strobeBright * 0.5, "ClubRigPars: a pattern flash at its fire's level")
	local calm = lookState(true)
	calm.lamps = strobeLamps(CoordVenueLamps.new(), 4, 1)
	for _ = 1, SECONDS / FRAME do
		calm.clock += FRAME
		ClubRigLook.flashes(calm)
		assert(not calm.strobeLit[1], "a strobe lit under reduce motion")
	end
	check(next(calm.emitters) == nil, "ClubRigLook: no pattern flash under reduce motion")
	-- fires far faster than the flash rate: a new fire beat every frame
	local fast = lookState(false)
	local fw = CoordVenueLamps.new()
	local starts: { number } = {}
	for i = 1, SECONDS / FRAME do
		fast.lamps = strobeLamps(fw, i, 1)
		fast.clock += FRAME
		local before = fast.emitters[fast.strobeKeys[1]]
		ClubRigLook.flashes(fast)
		if fast.emitters[fast.strobeKeys[1]] ~= before then
			table.insert(starts, fast.clock)
		end
	end
	local gap = 1 / fast.cfg.flashRate
	local spaced = #starts > 1
	for i = 2, #starts do
		spaced = spaced and starts[i] - starts[i - 1] >= gap - SLACK
	end
	check(spaced, "ClubRigLook: fires every frame still flash a strobe at most once a gap (" .. #starts .. " flashes)")
end

-- ClubRigPars: the pars --------------------------------------------------------------------------------------------------
do
	local accents, white = CoordVenueLamps.colours(Kit)
	local function par(number: number): any
		return { lens = {}, light = {}, number = number }
	end
	local p1, p2, p3 = par(1), par(2), par(3)
	local s: any = {
		cfg = { dim = 0.5, parBright = 2, white = white, lensWhite = white },
		cones = nil,
		breath = 0.9,
		washColor = "own",
		lensColor = "ownLens",
		fx = { pars = { p1, p2, p3 } },
		lampAccents = accents,
		lampWhite = white,
		lamps = nil,
	}
	ClubRigPars.pars(s)
	check(p1.light.Brightness == 2 * 0.9 and p1.light.Color == "own", "ClubRigPars: no lamps, the pars their own")
	s.lamps = CoordVenueLamps.fill(
		CoordVenueLamps.new(),
		frameOf({
			[LAYER.Wash] = layerOut({ 0.3, 0.7 }, { COLOUR.Hero, COLOUR.White }, { false, false }, { 0, 0 }),
		}),
		PAIR,
		nil
	)
	ClubRigPars.pars(s)
	check(
		p1.light.Brightness == 2 * 0.3 and p1.light.Color == accents[PAIR.hero] and p1.lens.Color == accents[PAIR.hero],
		"ClubRigPars: par 1 takes its level in the hero colour"
	)
	check(p2.light.Brightness == 2 * 0.7 and p2.light.Color == white, "ClubRigPars: par 2 its level in white")
	check(p3.light.Brightness == 2 * 0.9 and p3.light.Color == "own", "ClubRigPars: a par past the layer keeps its own")
	-- catches the Wash path lighting the pars under the staff's Off cue (ClubRigLook puts breath at 0 there)
	s.off, s.breath = true, 0
	ClubRigPars.pars(s)
	check(
		p1.light.Brightness == 0 and p2.light.Brightness == 0 and p3.light.Brightness == 0,
		"ClubRigPars: under Off every par is dark, the Wash layer's too"
	)
end

-- CoordVenueLamps.shown: the lamps the renderers take ------------------------------------------------------------------
do
	-- catches a stale pattern frame (the lasers don't step under the Off cue) lighting the pars, halo and DJ light while
	-- the rig is held dark with no Off lease (REDUCE MOTION, or the show switch off)
	local lamps = CoordVenueLamps.fill(CoordVenueLamps.new(), frameOf({}), PAIR, nil)
	check(CoordVenueLamps.shown(lamps, true) == nil, "shown: none while the rig is dark")
	check(CoordVenueLamps.shown(lamps, false) == lamps, "shown: the lamps otherwise")
end

-- ClubRigLed: the LED wall ------------------------------------------------------------------------------------------------
do
	local LED = { Wall = "LedWall", Face = "LedFace", Glass = "GlassLines", Leak = "DoorLeak" }
	local function panel(col: number): any
		return { part = { Color = "built" }, col = col, row = 1 }
	end
	local accents, white = CoordVenueLamps.colours(Kit)
	local wall = { key = LED.Wall, cols = 2, rows = 1, panels = { panel(1), panel(2) }, light = nil }
	local face = { key = LED.Face, cols = 1, rows = 1, panels = { panel(1) }, light = nil }
	local cfg = { dim = 1, ledMode = 1, ledWave = 1, ledBright = 1, ledBase = 0, ledPeak = 1, ledKnee = 0 }
	local s: any = {
		fx = { walls = { wall, face } },
		cfg = cfg,
		t = 0,
		off = false,
		steady = false,
		ledLvl = 0,
		room = nil,
		bus = { LED = LED },
		lamps = nil,
		lampLed = {},
		lampAccents = accents,
		lampWhite = white,
		lampWallColour = nil,
		lampWallBuilt = {},
	}
	ClubRigLed.walls(s)
	check(wall.panels[1].part.Transparency == 1, "ClubRigLed: no lamps, the wall its own (dark at level 0)")
	check(wall.panels[1].part.Color == "built", "ClubRigLed: no lamps, the wall's colour untouched")
	local led = table.create(8, 0)
	led[CoordVenueLamps.EclipseLed[LED_ID.Wall]] = 0.75
	s.lamps = CoordVenueLamps.fill(
		CoordVenueLamps.new(),
		frameOf({
			[LAYER.Led] = layerOut(led, table.create(8, COLOUR.Hero), table.create(8, false), table.create(8, 0)),
		}),
		PAIR,
		nil
	)
	ClubRigLed.walls(s)
	check(
		wall.panels[1].part.Transparency == 0.25 and wall.panels[2].part.Transparency == 0.25,
		"ClubRigLed: the LED wall takes the Wall element's level on every panel"
	)
	check(face.panels[1].part.Transparency == 1, "ClubRigLed: the LED face keeps its own")
	check(
		wall.panels[1].part.Color == accents[PAIR.hero] and wall.panels[2].part.Color == accents[PAIR.hero],
		"ClubRigLed: the LED wall takes the Wall element's colour (hero: the lasers' first colour)"
	)
	check(face.panels[1].part.Color == "built", "ClubRigLed: the LED face keeps its colour")
	s.lamps = nil
	ClubRigLed.walls(s)
	check(
		wall.panels[1].part.Color == "built",
		"ClubRigLed: the pattern letting go gives the wall its built colour back"
	)
end

-- RaveRigDj and DjLight: the DJ front light ---------------------------------------------------------------------------------
do
	local DjLight = loaded(djLightSrc, "DjLight", { ["./ClubRave"] = ClubRave })
	local RaveRigDj = loaded(djSrc, "RaveRigDj", {
		["./ClubRave"] = ClubRave,
		["./DjLight"] = DjLight,
		["./RigCache"] = {},
		["./RaveRigNames"] = { Rig = { DjLight = "DjLight" } },
		["./RaveRigState"] = {},
	})
	local light: any = {
		Brightness = 3,
		Color = "built",
		IsA = function(_: any, class: string): boolean
			return class == "Light"
		end,
	}
	local ref: any = {
		Value = light,
		IsA = function(_: any, class: string): boolean
			return class == "ObjectValue"
		end,
	}
	local c: any = {
		white = "white",
		script = {
			FindFirstChild = function(_: any, _name: string): any
				return ref
			end,
		},
	}
	local C: any = { DjBrightness = 4 }
	local h = RaveRigDj.new()
	local accents = CoordVenueLamps.colours(Kit)
	RaveRigDj.drive(h, { state = {}, accentLight = {} }, c, {}, C, 0.5, accents[PAIR.hero])
	check(
		light.Brightness == 4 * 0.5 and light.Color == accents[PAIR.hero],
		"RaveRigDj: the pattern's DJ element at its level in its colour"
	)
	RaveRigDj.back(h)
	check(light.Brightness == 3 and light.Color == "built", "RaveRigDj: handed back as built")
end

-- StadiumStrobes: the bars' strobes ---------------------------------------------------------------------------------------
do
	local venue = Kit.ShowVenues.hanmadang
	local BARS = { key = "bars", samples = { BarA = 1, BarB = 2, BarC = 3 } }
	local function barStrobes(): any
		local deps: any = {
			venueId = venue.Id,
			bars = BARS,
			watch = {},
			warn = warnLine,
			emitters = FlashGuard.emitters(),
			maxRate = venue.Show.Flash.MaxRate,
			flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
		}
		return StadiumStrobes.new(deps)
	end
	local function edgeLight(strobes: any, bar: string, times: { number })
		local light: any = setmetatable({}, {
			__newindex = function(_: any, _key: string, on: boolean)
				if on then
					table.insert(times, strobes.clock)
				end
			end,
		})
		strobes.lights[light] = strobes.bars[bar]
	end
	local index = { BarA = 1, BarB = 2 }
	local function barLayer(w: CoordVenueLamps.Writer, beat: number): CoordVenueLamps.LampLayer
		local lamps = CoordVenueLamps.fill(
			w,
			frameOf({
				[LAYER.Strobes] = layerOut({ 1, 0 }, { COLOUR.White, COLOUR.White }, { true, false }, { beat, 0 }),
			}),
			PAIR,
			nil
		)
		return assert(CoordVenueLamps.layerOf(lamps, LAYER.Strobes), "layer")
	end
	local strobes = barStrobes()
	local a, b, c = {}, {}, {}
	edgeLight(strobes, "BarA", a)
	edgeLight(strobes, "BarB", b)
	edgeLight(strobes, "BarC", c)
	local w = CoordVenueLamps.new()
	local layer = barLayer(w, 4)
	for _ = 1, SECONDS / FRAME do
		StadiumStrobes.own(strobes, false, FRAME)
		StadiumStrobes.writeLamps(strobes, layer, index, false)
	end
	check(#a == 1, "StadiumStrobes.writeLamps: a standing fire flashes its bar once (" .. #a .. ")")
	check(#b == 0 and #c == 0, "StadiumStrobes.writeLamps: a bar in no fire, or not addressed, stays dark")
	-- fires far faster than the venue's rate: each bar's edges at least a gap apart
	local fast = barStrobes()
	local times = {}
	edgeLight(fast, "BarA", times)
	local fw = CoordVenueLamps.new()
	for i = 1, SECONDS / FRAME do
		StadiumStrobes.own(fast, false, FRAME)
		StadiumStrobes.writeLamps(fast, barLayer(fw, i), index, false)
	end
	local gap = 1 / venue.Show.Flash.MaxRate
	local spaced = #times > 1
	for i = 2, #times do
		spaced = spaced and times[i] - times[i - 1] >= gap - SLACK
	end
	check(spaced, "StadiumStrobes.writeLamps: fires every frame stay a gap apart (" .. #times .. " flashes)")
	local calm = barStrobes()
	local calmTimes = {}
	edgeLight(calm, "BarA", calmTimes)
	for _ = 1, SECONDS / FRAME do
		StadiumStrobes.own(calm, false, FRAME)
		StadiumStrobes.writeLamps(calm, barLayer(CoordVenueLamps.new(), 4), index, true)
	end
	check(#calmTimes == 0, "StadiumStrobes.writeLamps: none under reduce motion")
end

-- StadiumFixtures: the washes ----------------------------------------------------------------------------------------------
do
	local accents, white = CoordVenueLamps.colours(Kit)
	local function wash(key: string): any
		return { lens = {}, key = key, transparency = 0, color = white, lit = { light = {} } }
	end
	local wa, wb = wash("WashA"), wash("WashB")
	local f: any = {
		deps = {
			venueId = "test",
			venue = { Show = { Families = { Wash = true, Haze = false } }, Rave = { Haze = Kit.ClubLife.Rave.Haze } },
			accents = accents,
			washRange = nil,
			warn = warnLine,
		},
		washes = { [wa.lens] = wa, [wb.lens] = wb },
		cabinets = {},
		sensors = {},
		tones = {},
		warnOnce = ClubWarn.new("StadiumFixtures", warnLine),
		written = true,
	}
	local frame: any = { row = 1, energy = 0, accent = nil }
	local own = VenueLevel.breath(0.5, D.HALO_GLOW_MIN, false)
	StadiumFixtures.write(f, frame, { x = 1, y = 1, z = 1 }, 0.5, false)
	check(
		wa.lit.light.Brightness == Kit.Light.ClubPar.Brightness * own,
		"StadiumFixtures: no lamps, the washes their own"
	)
	local lamps = CoordVenueLamps.fill(
		CoordVenueLamps.new(),
		frameOf({ [LAYER.Wash] = layerOut({ 0.2 }, { COLOUR.Accent }, { false }, { 0 }) }),
		PAIR,
		nil
	)
	StadiumFixtures.write(f, frame, { x = 1, y = 1, z = 1 }, 0.5, false, lamps, { WashA = 1 })
	check(
		wa.lit.light.Brightness == Kit.Light.ClubPar.Brightness * 0.2 and wa.lit.light.Color == accents[PAIR.accent],
		"StadiumFixtures: an addressed wash takes its level in its role's colour"
	)
	check(
		wb.lit.light.Brightness == Kit.Light.ClubPar.Brightness * own,
		"StadiumFixtures: a wash the layer doesn't address keeps its own"
	)
end

-- the stadium's LED fires through the strips' limiter --------------------------------------------------------------------
do
	local venue = Kit.ShowVenues.hanmadang
	local rate = venue.Show.Flash.MaxRate
	local plan: SeoulRoom.PlanInput = SeoulShowPlan
	local fixtures = SeoulRoom.fixtures(plan, Kit, RaveBuses.new().LED)
	local st = CoordVenueLamps.stadium(plan, fixtures)
	local family = plan.Production.Names.Family
	local strips: { string } = {}
	local runs: { string } = {}
	for _, row in plan.Production.Fixtures do
		if row.Family == family.LedStrip then
			table.insert(strips, row.BindingKey)
			table.insert(runs, row.Id)
		end
	end
	local index = CoordVenueLamps.stadiumIndex({ [LAYER.Led] = strips }, plan)
	local emitters = FlashGuard.emitters()
	local t = 0
	local function ask(wall: string): boolean
		return FlashGuard.emitter(emitters, FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, wall), t, rate)
	end
	-- the first run fires a new beat every frame, hot 1 over a base of 0
	local levels = table.create(#strips, 0)
	local fires = table.create(#strips, false)
	local beats = table.create(#strips, 0)
	levels[1], fires[1] = 1, true
	local rises: { number } = {}
	local key = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, runs[1])
	local shownHot = true
	for i = 1, SECONDS / FRAME do
		t = i * FRAME
		beats[1] = i
		local lamps = CoordVenueLamps.fill(
			st.writer,
			frameOf({ [LAYER.Led] = layerOut(levels, table.create(#strips, COLOUR.Hero), fires, beats) }),
			PAIR,
			nil
		)
		local out = CoordVenueLamps.ledLevels(st.writer, lamps, index, nil, st.walls, st.bars, ask)
		local now = if out ~= nil and out[runs[1]] ~= nil then out[runs[1]][1] else 0
		-- a frame its limiter accepted (the emitter's last flash is now) shows the fire's level
		if emitters[key] == t then
			table.insert(rises, t)
			shownHot = shownHot and now == 1
		end
	end
	check(shownHot, "ledLevels: an accepted fire shows its level")
	local gap = 1 / rate
	local spaced = #rises > 1
	for i = 2, #rises do
		spaced = spaced and rises[i] - rises[i - 1] >= gap - SLACK
	end
	check(spaced, "ledLevels: a strip run's fires every frame are accepted at most once a gap (" .. #rises .. ")")
end

-- real frames: the resolver over the venues' bound sites --------------------------------------------------------------
do
	local values = PatternValues.fromKit(Kit)
	local patterns = CoordPatterns.build(values, warnLine)
	local venues = CoordPatternSites.venues(Kit, Plan)
	local manifests = { eclipse = EclipseManifest.build(Plan, Kit), stadium = SeoulManifest.build(SeoulShowPlan, Kit) }
	-- the first phrase's run of a section
	local function runFor(section: CoordNames.Section): CoordTypes.SongRun
		local run = table.clone(PatternChecks.runOf(values.phraseBeats, 1))
		run.section = section
		return run
	end
	local runs: { CoordTypes.SongRun } =
		{ runFor(CoordNames.Section.Build), runFor(CoordNames.Section.Drop), runFor(CoordNames.Section.Calm) }
	local list: { [string]: CoordPatternSites.Venue } = { eclipse = venues.eclipse, stadium = venues.stadium }
	for key, venue in list do
		local made = CoordVenueOrders.sites({
			venue = venue.id,
			sites = venue.sites,
			manifest = manifests[key],
			rules = Kit.ShowCoord.Orders[venue.id],
			heads = Kit.ShowCoord.Heads,
		})
		assert(made.ok, venue.id .. ": bound")
		local bound = made.value
		local r = CoordVenueOrders.resolver({
			venue = venue.id,
			patterns = patterns,
			orders = bound.orders,
			counts = bound.counts,
			barBeats = values.barBeats,
			stepBeats = values.stepBeats,
			trackIndex = 0,
		})
		local w = CoordVenueLamps.new()
		local countsOk, fired, calmFired, seen = true, false, false, 0
		for _, run in runs do
			for _, reduce in { false, true } do
				for step = 0, values.phraseBeats / values.stepBeats - 1 do
					local beat = run.startBeat + step * values.stepBeats
					local pos: CoordTypes.SongPos = {
						beat = beat,
						bar = beat // values.barBeats,
						beatInBar = beat % values.barBeats,
						step = step,
						beatsIn = beat - run.startBeat,
						period = 1,
						run = run,
					}
					local lamps = CoordVenueLamps.fill(w, CoordResolve.frame(r, pos, reduce), PAIR, nil)
					if lamps ~= nil then
						for layer, rec in lamps.layers do
							seen += 1
							countsOk = countsOk and rec.count == bound.counts[layer]
							for n = 1, rec.count do
								if rec.fire[n] then
									fired = fired or not reduce
									calmFired = calmFired or reduce
								end
							end
						end
					end
				end
			end
		end
		check(seen > 0 and countsOk, venue.id .. ": a real frame's lamp layers carry the bound counts (" .. seen .. ")")
		check(fired, venue.id .. ": a real build, drop or calm phrase fires a lamp")
		check(not calmFired, venue.id .. ": under REDUCE MOTION no lamp fires")
		if key == "eclipse" then
			local ledElements = 0
			for _ in CoordVenueLamps.EclipseLed do
				ledElements += 1
			end
			check(
				bound.counts[LAYER.Strobes] == #Plan.HALO_OUTER_STROBES + #Plan.HALO_INNER_STROBES
					and bound.counts[LAYER.Wash] == #Plan.WASH_PARS
					and bound.counts[LAYER.Led] == ledElements,
				"eclipse: the bound counts are the renderers' (Strobe_n, Par_n, the eight LED elements)"
			)
		else
			local index = CoordVenueLamps.stadiumIndex(bound.ids, SeoulShowPlan)
			local function size(map: { [string]: number }): number
				local n = 0
				for _ in map do
					n += 1
				end
				return n
			end
			check(
				size(index.strobes) == bound.counts[LAYER.Strobes]
					and size(index.washes) == bound.counts[LAYER.Wash]
					and size(index.strips) == bound.counts[LAYER.Led]
					and size(index.bars) == bound.counts[LAYER.LedBars],
				"stadium: the bound ids index every lamp the renderers address"
			)
		end
	end
end

-- RaveRigLoop: the halo's tint ---------------------------------------------------------------------------------------------
do
	local RaveRigLoop = loaded(loopSrc, "RaveRigLoop", {
		["./ClubRave"] = ClubRave,
		["./HaloShow"] = HaloShow,
		["./RigCache"] = {},
		["./RaveRigState"] = {},
		["./RaveRigRoom"] = {},
		["./StepTint"] = StepTint,
	})
	-- a colour whose blend toward another at a full share is that other (StepTint's last step)
	local function colour(name: string): any
		return {
			name = name,
			Lerp = function(self: any, to: any, t: number): any
				return if t >= 1 then to else self
			end,
		}
	end
	local lasersViolet, raveViolet = colour("lasers"), colour("rave")
	local part: any = { Color = colour("built") }
	local segment: any = StepTint.new(part.Color)
	segment.part, segment.ring, segment.u, segment.i, segment.scale = part, HaloShow.RINGS[1], 0, 1, 1
	local c: any = { loop = { segment }, lights = {}, dim = 1, coronaBright = 1, coronaGlow = 1 }
	local violet = RoomSettings.Accents[ClubRave.VIOLET]
	local ctx: any = { state = {}, accentLens = { [ClubRave.VIOLET] = raveViolet } }
	local params: any = { ColorSteps = 4 }
	local function loopAt(share: number): any
		local frame = { domainId = "test", levels = { 1 }, accentShares = { share } }
		return { byRing = { [HaloShow.RINGS[1]] = frame }, lightSample = {} }
	end
	RaveRigLoop.write(ctx, c, params, {}, violet, true, loopAt(1), { [violet] = lasersViolet })
	check(part.Color == lasersViolet, "RaveRigLoop: with the slot's tints the halo goes to the lasers' colour")
	RaveRigLoop.write(ctx, c, params, {}, ClubRave.VIOLET, true, loopAt(1), nil)
	check(part.Color == raveViolet, "RaveRigLoop: with none, the rave's own accent lens colour (today's)")
end

print(string.format("coord_lamps: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_lamps: " .. failed .. " failed")
end
