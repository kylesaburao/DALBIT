--!strict
-- CoordVenue: one venue's glue for the coordination layer's pattern slot (brief 85 items 4 and 7), on each client. Off
-- with Kit.ShowCoord.Pattern.Enabled false: new gives nil and every caller keeps today's paths. On, it holds the venue's
-- patterns (CoordPatterns) and its resolver (CoordResolve), built on the laser engine of the playing track (its section
-- map is the song read: SongGrid.fromEngine), and hands each delivery path's owner its layer:
--   - the room's flash plan: feed is VenueTrack's deps.coord (the Lasers layer's fires, CoordResolve.laserFires, as
--     LaserEngine.coordOnsets' onsets);
--   - the frame: resolve resolves it once a frame, in the rig session's resolve step (RigSession's Drive.resolve, before
--     the session's frame or its rest), and every path below reads that one frame (h.frame), none resolving its own;
--   - the lasers: lasers fills a LaserEngine.Coord for ctx.coord (StadiumLasers.step, both venues), nil while the Lasers
--     layer has no plan, so the engine's own frame plays;
--   - the heads: heads gives intents in the session's order with each head's level the Heads layer's, its colour role
--     the layer's (headRole; the intent's own colour stays the session's) and, while a heads plan plays, its aim the
--     look's (CoordVenueHeads; else the session's), nil while the layer has no plan; StadiumRig shows them as it shows a
--     special moment's, and over a moment through its lead and a stage the heads lead (overMoment). ECLIPSE's heads
--     take the same intents through RaveShow.fill (headsFrame) and their levels and colour roles on the bus target after
--     it (busHeads), and on the session's rest path the bus takes the layer whole (restHeads);
--   - the landing light: landing gives the brightness LandingRig.setBase takes: a Landing-layer plan's level as a share of
--     Kit.ShowCoord.Landing.BrightnessMax, else the pattern's landing base; nil (the Kit default) with no pattern.
-- The fixtures: deps.sites (nil: no sites) gives the venue's CoordSites over the engine rig's emitters, and bind
-- (CoordVenueOrders) builds the orders, each layer's count and ids, the head sites and the head looks from them, held on
-- the handle as Handle.bound; with no sites, or sites that don't build (warned), every layer's order is All (one group of
-- all) over the lasers (the engine rig's emitters), the heads (the manifest's fixtures) and the landing light.
-- bind also warns each laser two figures that play at once both hold (LaserCoordOverlap.find over the engine's layout, a
-- data error), once per engine.
-- While a pattern plays, mark writes the rig model's Attr attributes (the pattern, its stage index, its lead layers joined
-- by Attr.LeadSeparator, its variant), client side, for a Play to read; none are written with nothing playing.
--   CoordVenue.new(deps) -> Handle?
--     deps.venueId (a Kit.ShowVenues key), deps.manifest (the venue's heads), deps.sites (optional: (emitters) ->
--     Outcome<CoordSites.VenueSites>, the venue's CoordSites over the laser rig's emitters), deps.warn Roblox's warn. nil
--     with the pattern slot off
--   CoordVenue.feed(h) -> VenueTrack.CoordFeed
--   CoordVenue.resolve(h, key, engine, map, beat, calm)
--     this frame's frame (h.frame) and the heads' looks stepped on it (CoordVenueHeads), calm the local player's REDUCE
--     MOTION; with no key, engine or map (no track playing on the engine) the frame is cleared, so no path keeps a stale
--     one
--   CoordVenue.lasers(h) -> LaserEngine.Coord?
--     the resolved frame's lasers, nil while its Lasers layer has no plan; reads only
--   CoordVenue.lasersFor(h) -> StadiumLasers.CoordLasers
--     lasers bound to h, the callback StadiumLasers.new takes
--   CoordVenue.NoHandle: nil typed Handle?, the handle type's name for a module that loads this one only with the slot on
--   CoordVenue.heads(h, heads, headCount, colourOf?) -> { FixtureIntent }?
--     the session's intents with each head's level the Heads layer's, and while a heads plan plays its look's aim and
--     its move's dark (CoordVenueHeads, stepped in lasers on the frame's Heads layer); with colourOf (the caller's colour
--     of a LaserNames.Colour role) each head the layer holds takes its role's colour, else the session's
--   CoordVenue.headsFrame(h, frame) -> HeadsFrame
--     ECLIPSE's session frame with its heads' intents through heads (frame itself while the layer has no plan), the frame
--     RaveRigCones passes RaveShow.fill, so the looks' aims reach the bus target as the session's do
--   CoordVenue.busHeads(h, levels, roles)
--     ECLIPSE's heads on its bus (RaveRigCones, after RaveShow.fill): each head the session lit (levels[n] set, head n
--     the manifest's fixture n) takes the Heads layer's level (0 through a dark move) and its colour role in roles[n]
--     (the bus's headRole, LaserNames.Colour, which ClubRigHeads shows in the lasers' colours); nothing while the layer
--     has no plan
--   CoordVenue.headRole(h, n) -> string?
--     the colour role (LaserNames.Colour) of heads' intent n from the last heads call: the Heads layer's for a head it
--     holds, nil for one it leaves out (it keeps the session's colour). The stadium's rig shows it in the lasers' colours
--   CoordVenue.overMoment(h, momentOn, momentAge) -> boolean
--     whether the slot's heads stand over a special moment this frame (CoordVenueHeads.overMoment on the last frame):
--     through the moment's lead and a stage the Heads layer leads; the rig shows the slot's heads then, the moment's after
--   CoordVenue.landing(h) -> number?
--   CoordVenue.mark(h, rig)
-- ECLIPSE's bus (RigClub, brief 85 renderer contract (a) clauses 3 and 5: the frame reaches the rig on the session's
-- frame and on its rest path alike, so REDUCE MOTION, which rests the session at RaveLevel's Normal, shows the reduced
-- form on every family):
--   CoordVenue.slotHeads(h, bus)
--     bus.slotHeads true while the frame's Heads layer plays, else nil (RaveBus); after resolve, each frame
--   CoordVenue.busLamps(h, writer, bus, rig, dark)
--     the frame's lamps on the bus (CoordVenueLamps.fill with the engine's colour pair and landing's base; none while
--     dark: the staff's Off cue or its lease) and its attributes on the rig (mark)
--   CoordVenue.restHeads(h, bus, fill, track, songTime, calm, dark)
--     the rest path's heads (the session's frame writes them through RaveRigCones instead): the bus's heads, aims,
--     whites and roles cleared; then, while the Heads layer plays and not dark, each head the layer holds takes it whole,
--     its level (0 through a dark move) and colour role (busHeads) and its look's aim where the layer gives one (fill,
--     the venue's RaveShow fill, of the slot's intents: the looks' pan and tilt; a head with none has no aim, ClubRig's
--     own), with ClubRig's own cone opening, range, speed and flashes (those bus fields nil) and the beams at the heads'
--     levels (shaft full); bus.slotHeads nil with no layer or dark
--   CoordVenue.release(h, bus, rig)
--     the frame cleared, the rig's attributes cleared (mark with no frame), no lamps and no slot heads on the bus
--   CoordVenue.Attr: the rig model's attribute names
-- Allocation per frame: none (a resolver and grid on a track change). State: each handle's own. ModuleScript at
-- ReplicatedStorage.DalbitClub.CoordVenue. Mirror of studio/club/client/CoordVenue.luau. No offline test of its own
-- (Roblox attributes): its pure parts are CoordResolve's, tested by studio/club/tests/show/coord_resolve.luau.
local BeatMap = require("./Show/BeatMap")
local CoordNames = require("./Show/Coord/CoordNames")
local CoordPatterns = require("./Show/Coord/CoordPatterns")
local CoordResolve = require("./Show/Coord/CoordResolve")
local CoordSites = require("./Show/Coord/CoordSites")
local CoordTypes = require("./Show/Coord/CoordTypes")
local CoordVenueHeads = require("./CoordVenueHeads")
local CoordVenueLamps = require("./CoordVenueLamps")
local CoordVenueOrders = require("./CoordVenueOrders")
local Kit = require("../DalbitShared/Kit")
local LaserCoordOverlap = require("./Show/Laser/LaserCoordOverlap")
local LaserEngine = require("./Show/Laser/LaserEngine")
local LaserHost = require("./Show/Laser/LaserHost")
local PatternValues = require("./Show/Coord/Patterns/PatternValues")
local RaveBuses = require("./RaveBuses")
local RigTypes = require("./RigTypes")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local SongGrid = require("./Show/Coord/SongGrid")
local StadiumLasers = require("./StadiumLasers")
local VenueTrack = require("./VenueTrack")

type Frame = CoordResolve.Frame
type FixtureIntent = ShowTypes.FixtureIntent

local MODULE = "CoordVenue"
local LAYER = CoordNames.Layer
-- the landing light is one layer member: the pattern's brightness for every pool
local LANDING_COUNT = CoordVenueOrders.LandingCount
local NO_GRID = "the track's section map gives no song grid; the pattern slot plays nothing on it"
local NO_SITES = "the venue's fixture sites don't build; every layer is addressed as one group of all"
-- the beams' share of a head's level on ECLIPSE's rest path: the head's own level (RaveBus's shaft)
local FULL_SHAFT = 1

local ATTR = table.freeze({
	Pattern = "CoordPattern",
	Stage = "CoordStage",
	Lead = "CoordLead",
	Variant = "CoordVariant",
	LeadSeparator = ",",
})

export type Deps = {
	venueId: string,
	manifest: ShowTypes.Manifest,
	sites: ((emitters: { RigTypes.Emitter }) -> ShowTypes.Outcome<CoordSites.VenueSites>)?,
	warn: (message: string) -> (),
}

-- a session frame's heads (VenueShow.Frame has them; RaveShow.fill reads them)
export type HeadsFrame = { trackKey: string?, heads: { FixtureIntent }, headCount: number }
-- the venue's heads' renderer's fill (RaveShow's show.fill, on the venue's bus)
export type Fill = (
	target: RaveBuses.Bus,
	frame: HeadsFrame,
	songTime: number,
	comfort: ShowTypes.ComfortPolicy
) -> ShowTypes.Reason?

export type Handle = {
	deps: Deps,
	venue: string,
	patterns: { CoordTypes.Pattern },
	-- the engine the resolver and grid were built on, and the track's key
	engine: LaserEngine.Engine?,
	key: string?,
	resolver: CoordResolve.Resolver?,
	grid: SongGrid.Grid?,
	pos: CoordTypes.SongPos,
	-- the frame's beat for SongGrid.at (only its beat is read here; its bar fields stay 0)
	sample: RoomTypes.BeatSample,
	frame: Frame?,
	-- the beat map the frame was resolved on (its fires' times)
	map: BeatMap.BeatMap?,
	coord: LaserEngine.Coord,
	intents: { FixtureIntent },
	-- each intent's colour role this frame (LaserNames.Colour; nil: the layer leaves the head out), by heads' order
	roles: { [number]: string },
	-- each head's index in the manifest (the Heads layer's), by fixture id
	headIndex: { [string]: number },
	-- the venue's sites, orders, counts, ids and head looks for the engine bound (nil: none built)
	bound: CoordVenueOrders.Bound?,
	-- the attributes last written (mark)
	shown: string?,
	shownStage: number,
	-- the heads' aims from the pattern's looks (CoordVenueHeads), and the frame headsFrame gives
	heads: CoordVenueHeads.State,
	headsFrame: HeadsFrame,
	-- the rest path's intents (one per head, the manifest's order, no aim of their own) and their frame and comfort
	restFrame: HeadsFrame,
	restComfort: ShowTypes.ComfortPolicy,
}

local CoordVenue = {}

CoordVenue.Attr = ATTR
-- never a handle: its type is Handle?, for a module that loads this one only with the slot on and so names the type by
-- typeof(require("./CoordVenue").NoHandle) (nothing new loads with the slot off)
local noHandle: Handle? = nil
CoordVenue.NoHandle = noHandle

local function headIndexOf(manifest: ShowTypes.Manifest): { [string]: number }
	local out: { [string]: number } = {}
	for i, fixture in manifest.fixtures do
		out[fixture.id] = i
	end
	return out
end

function CoordVenue.new(deps: Deps): Handle?
	local tuning: CoordTypes.Tuning = Kit.ShowCoord
	if not tuning.Pattern.Enabled then
		return nil
	end
	-- the one venue id the patterns are built for and the resolver plays (Kit.ShowVenues entries' Id)
	local venue = Kit.ShowVenues[deps.venueId].Id
	local restIntents: { FixtureIntent } = {}
	for i, fixture in deps.manifest.fixtures do
		restIntents[i] = { fixtureId = fixture.id, intensity = 0, valid = true }
	end
	return {
		deps = deps,
		venue = venue,
		patterns = CoordPatterns.build(PatternValues.fromKit(Kit), deps.warn),
		engine = nil,
		key = nil,
		resolver = nil,
		grid = nil,
		pos = SongGrid.newPos(),
		sample = { beat = 0, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 },
		frame = nil,
		map = nil,
		coord = {
			looks = {},
			lookCount = 0,
			lookOf = {},
			level = {},
			colour = {},
			fire = {},
			fireTime = {},
			value = {},
		},
		intents = {},
		roles = {},
		headIndex = headIndexOf(deps.manifest),
		bound = nil,
		shown = nil,
		shownStage = 0,
		heads = CoordVenueHeads.new(deps.manifest.fixtures, deps.warn),
		headsFrame = { trackKey = nil, heads = {}, headCount = 0 },
		restFrame = { trackKey = nil, heads = restIntents, headCount = #restIntents },
		restComfort = { flashMaxRate = 0, reduceMotion = true },
	}
end

-- the track's 0-based place in its venue's Kit playlist (the club list, then the hard list); 0 when in neither
local function playlistIndex(venueId: string, key: string): number
	local venue = Kit.ShowVenues[venueId]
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

-- the bound sites for the engine's lasers, nil (warned) when the venue has none or they don't build
local function boundOf(h: Handle, engine: LaserEngine.Engine): CoordVenueOrders.Bound?
	local sitesOf = h.deps.sites
	if sitesOf == nil then
		return nil
	end
	local sites = sitesOf(engine.rig.layout.emitters)
	if sites.ok then
		local bound = CoordVenueOrders.sites({
			venue = h.venue,
			sites = sites.value,
			manifest = h.deps.manifest,
			rules = Kit.ShowCoord.Orders[h.venue],
			heads = Kit.ShowCoord.Heads,
		})
		if bound.ok then
			return bound.value
		end
	end
	h.deps.warn(MODULE .. ": " .. NO_SITES .. " (" .. h.venue .. ")")
	return nil
end

-- the resolver and grid for an engine (built on a change of engine; the patterns' figures checked for overlap on it),
-- nil when its section map gives no grid
local function bind(h: Handle, key: string, engine: LaserEngine.Engine): CoordResolve.Resolver?
	if h.engine == engine and h.key == key then
		return h.resolver
	end
	h.engine, h.key, h.resolver, h.grid = engine, key, nil, nil
	local made = SongGrid.fromEngine(engine, {
		BarBeats = Kit.ClubLife.BarBeats,
		PhraseBeats = Kit.ClubLife.PhraseBeats,
		StepBeats = Kit.ShowCoord.Grid.StepBeats,
	})
	if not made.ok then
		h.deps.warn(MODULE .. ": " .. NO_GRID .. " (" .. key .. ")")
		return nil
	end
	-- no laser in two figures that play at once (the patterns' data, checked once per engine; LaserCoordOverlap)
	for _, overlap in LaserCoordOverlap.find(h.venue, h.patterns, engine.rig.layout) do
		h.deps.warn(MODULE .. ": " .. LaserCoordOverlap.Reason .. " (" .. LaserCoordOverlap.detail(overlap) .. ")")
	end
	local bound = boundOf(h, engine)
	h.bound = bound
	CoordVenueHeads.setLooks(h.heads, if bound ~= nil then bound.headLooks else nil)
	local counts: { [string]: number } = if bound ~= nil
		then bound.counts
		else {
			[LAYER.Lasers] = #engine.rig.layout.emitters,
			[LAYER.Heads] = #h.deps.manifest.fixtures,
			[LAYER.Landing] = LANDING_COUNT,
		}
	local r = CoordVenueOrders.resolver({
		venue = h.venue,
		patterns = h.patterns,
		orders = if bound ~= nil then bound.orders else CoordVenueOrders.allOrder(counts),
		counts = counts,
		barBeats = Kit.ClubLife.BarBeats,
		stepBeats = Kit.ShowCoord.Grid.StepBeats,
		trackIndex = playlistIndex(h.deps.venueId, key),
	})
	h.resolver, h.grid = r, made.value
	return r
end

function CoordVenue.feed(h: Handle): VenueTrack.CoordFeed
	return function(
		key: string,
		host: LaserHost.Host,
		analysis: ShowTypes.TrackAnalysis,
		reduceMotion: boolean,
		beatTime: (beat: number) -> number,
		priority: number
	): VenueTrack.CoordFires?
		local engine = LaserHost.engine(host, key, analysis)
		if engine == nil then
			return nil
		end
		local r = bind(h, key, engine)
		local grid = h.grid
		if r == nil or grid == nil then
			return nil
		end
		local fires, spans = CoordResolve.laserFires(r, grid, reduceMotion)
		local onsets: { ShowTypes.Onset } = {}
		LaserEngine.coordOnsets(engine.rig, fires, beatTime, priority, onsets)
		return { onsets = onsets, spans = spans }
	end
end

function CoordVenue.lasersFor(h: Handle): StadiumLasers.CoordLasers
	return function(): LaserEngine.Coord?
		return CoordVenue.lasers(h)
	end
end

function CoordVenue.resolve(
	h: Handle,
	key: string?,
	engine: LaserEngine.Engine?,
	map: BeatMap.BeatMap?,
	beat: number,
	calm: boolean
)
	h.frame, h.map = nil, nil
	CoordVenueHeads.step(h.heads, nil, nil, beat)
	if key == nil or engine == nil or map == nil then
		return
	end
	local r = bind(h, key, engine)
	local grid = h.grid
	if r == nil or grid == nil then
		return
	end
	local pos = h.pos
	h.sample.beat = beat
	SongGrid.at(grid, h.sample, pos)
	local frame = CoordResolve.frame(r, pos, calm)
	h.frame, h.map = frame, map
	CoordVenueHeads.step(h.heads, if frame ~= nil then frame.layers[LAYER.Heads] else nil, map, beat)
end

function CoordVenue.lasers(h: Handle): LaserEngine.Coord?
	local frame, map = h.frame, h.map
	local layer = if frame ~= nil then frame.layers[LAYER.Lasers] else nil
	if layer == nil or not layer.active or map == nil then
		return nil
	end
	local coord = h.coord
	coord.looks, coord.lookCount = layer.looks, layer.lookCount
	for i = 1, layer.count do
		coord.level[i], coord.colour[i], coord.fire[i] = layer.level[i], layer.colour[i], layer.fire[i]
		coord.value[i], coord.lookOf[i] = layer.value[i], layer.lookOf[i]
		local t = if layer.fire[i] then BeatMap.timeAt(map, layer.fireBeat[i]) else nil
		coord.fireTime[i] = if t ~= nil then t else math.huge
	end
	return coord
end

function CoordVenue.heads(
	h: Handle,
	heads: { FixtureIntent },
	headCount: number,
	colourOf: ((role: string) -> ShowTypes.Vec3)?
): { FixtureIntent }?
	local frame = h.frame
	local layer = if frame ~= nil then frame.layers[LAYER.Heads] else nil
	if layer == nil or not layer.active then
		return nil
	end
	local out, roles = h.intents, h.roles
	table.clear(roles)
	for n = 1, headCount do
		local from = heads[n]
		local into = out[n]
		if into == nil then
			into = table.clone(from)
			out[n] = into
		end
		into.fixtureId, into.pan, into.tilt, into.speed = from.fixtureId, from.pan, from.tilt, from.speed
		into.color, into.beamWidth, into.valid, into.reason = from.color, from.beamWidth, from.valid, from.reason
		local index = h.headIndex[from.fixtureId]
		local held = index ~= nil and index <= layer.count
		into.intensity = if held then layer.level[index] else from.intensity
		if held then
			local role: string = layer.colour[index]
			roles[n] = role
			if colourOf ~= nil then
				into.color = colourOf(role)
			end
		end
		if index ~= nil then
			CoordVenueHeads.apply(h.heads, index, into)
		end
	end
	return out
end

function CoordVenue.headsFrame(h: Handle, frame: HeadsFrame): HeadsFrame
	local heads = CoordVenue.heads(h, frame.heads, frame.headCount)
	if heads == nil then
		return frame
	end
	local out = h.headsFrame
	out.trackKey, out.heads, out.headCount = frame.trackKey, heads, frame.headCount
	return out
end

function CoordVenue.busHeads(h: Handle, levels: { [number]: number }, roles: { [number]: string })
	local frame = h.frame
	local layer = if frame ~= nil then frame.layers[LAYER.Heads] else nil
	if layer == nil or not layer.active then
		return
	end
	for n = 1, layer.count do
		if levels[n] ~= nil then
			levels[n] = CoordVenueHeads.level(h.heads, layer.level[n])
			roles[n] = layer.colour[n]
		end
	end
end

function CoordVenue.headRole(h: Handle, n: number): string?
	return h.roles[n]
end

function CoordVenue.overMoment(h: Handle, momentOn: boolean, momentAge: number): boolean
	return CoordVenueHeads.overMoment(h.frame, momentOn, momentAge)
end

function CoordVenue.landing(h: Handle): number?
	local frame = h.frame
	if frame == nil then
		return nil
	end
	local layer = frame.layers[LAYER.Landing]
	if layer ~= nil and layer.active then
		return layer.level[LANDING_COUNT] * Kit.ShowCoord.Landing.BrightnessMax
	end
	return frame.landing.base
end

function CoordVenue.mark(h: Handle, rig: Instance)
	local frame = h.frame
	local name = if frame ~= nil then frame.pattern else nil
	local stage = if frame ~= nil then frame.stage else 0
	if name == h.shown and stage == h.shownStage then
		return
	end
	h.shown, h.shownStage = name, stage
	rig:SetAttribute(ATTR.Pattern, name)
	rig:SetAttribute(ATTR.Stage, if frame ~= nil then stage else nil)
	rig:SetAttribute(ATTR.Lead, if frame ~= nil then table.concat(frame.lead, ATTR.LeadSeparator) else nil)
	rig:SetAttribute(ATTR.Variant, if frame ~= nil then frame.variant else nil)
end

-- how many heads the frame's Heads layer holds while it plays (0: none)
local function headsHeld(h: Handle): number
	local frame = h.frame
	local layer = if frame ~= nil then frame.layers[LAYER.Heads] else nil
	return if layer ~= nil and layer.active then layer.count else 0
end

function CoordVenue.slotHeads(h: Handle, bus: RaveBuses.Bus)
	bus.slotHeads = if headsHeld(h) > 0 then true else nil
end

function CoordVenue.busLamps(
	h: Handle,
	writer: CoordVenueLamps.Writer,
	bus: RaveBuses.Bus,
	rig: Instance,
	dark: boolean
)
	local engine = h.engine
	local pair = if engine ~= nil then engine.colourPair else nil
	local lamps = CoordVenueLamps.fill(writer, h.frame, pair, CoordVenue.landing(h))
	bus.lamps = CoordVenueLamps.shown(lamps, dark)
	CoordVenue.mark(h, rig)
end

function CoordVenue.restHeads(
	h: Handle,
	bus: RaveBuses.Bus,
	fill: Fill?,
	track: string?,
	songTime: number,
	calm: boolean,
	dark: boolean
)
	table.clear(bus.heads)
	table.clear(bus.aim)
	table.clear(bus.headWhite)
	table.clear(bus.headRole)
	local held = headsHeld(h)
	if dark or held == 0 then
		bus.slotHeads = nil
		return
	end
	bus.slotHeads = true
	bus.open, bus.openRange, bus.speed, bus.accel, bus.blend = nil, nil, nil, nil, nil
	bus.headDown, bus.headBoost, bus.shaft = nil, nil, FULL_SHAFT
	local base = h.restFrame
	for _, intent in base.heads do
		intent.pan, intent.tilt, intent.speed = nil, nil, nil
	end
	-- each head the layer holds is known to the fill (its level set), so each look's aim lands on the bus; the others
	-- keep ClubRig's own
	for n = 1, math.min(held, base.headCount) do
		bus.heads[n] = 0
	end
	if fill ~= nil and track ~= nil then
		base.trackKey = track
		h.restComfort.reduceMotion = calm
		fill(bus, CoordVenue.headsFrame(h, base), songTime, h.restComfort)
	end
	CoordVenue.busHeads(h, bus.heads, bus.headRole)
end

function CoordVenue.release(h: Handle, bus: RaveBuses.Bus, rig: Instance)
	CoordVenue.resolve(h, nil, nil, nil, 0, false)
	CoordVenue.mark(h, rig)
	bus.lamps, bus.slotHeads = nil, nil
end

return table.freeze(CoordVenue)
