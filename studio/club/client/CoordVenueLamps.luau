--!strict
-- CoordVenueLamps: the pattern slot's lamps (brief 85 items 4 and 7), one venue's glue from the slot's frame
-- (CoordVenue's, CoordResolve.Frame) to the lamp renderers' own inputs. While a pattern plays, each fixture of the
-- Strobes, Wash, Led and LedBars layers shows its own level and colour role, fixture by fixture, through its existing
-- owner, whose flash limiter stays in the path; with no pattern every renderer gets nil and runs as it does without the
-- slot. A layer's fixture n is CoordSites' n of that layer (CoordSites' header: ECLIPSE's strobe n is the rig's Strobe_n,
-- its par n the rig's Par_n, both in Build.Club's numbering; the stadium's by the plan rows' BindingKey).
-- The lamps record (RaveBuses.Lamps, RaveBus's lamps, the one shape both venues read): the active lamp layers by
-- CoordNames.Layer, each with its count and by index the level, colour role (LaserNames.Colour), fire and fire beat; the
-- track's colour pair; the landing light's base. ECLIPSE's rig session writes it on the venue's bus for ClubRig (another
-- script); the stadium's hands it to its renderers directly.
-- Rules the renderers share (each applies them in its own module):
--   - a strobe flashes once per fire: it asks to flash while its fire stands and it has not flashed that fire's beat
--     (wish); its own limiter (FlashGuard.emitter at the venue's rate) takes or refuses the ask, and an accepted flash is
--     recorded (flashed), so a refused ask is asked again while the fire stands. Under REDUCE MOTION nothing fires
--     (CoordResolve), and each renderer's own calm rule keeps its strobes dark;
--   - a par, wash, LED element or bar shows level(layer, n) in its role's colour: white the lasers' white, hero and accent
--     the pair's room accents in the lasers' colours (colours());
--   - a fixture the layer doesn't address (n past its count, or no n) keeps its own look.
-- API:
--   CoordVenueLamps.new() -> Writer
--   CoordVenueLamps.fill(w, frame, pair, landing) -> Lamps?
--     this frame's lamps from frame (nil: no pattern, nil back), pair the track's LaserNames.ColourPair (the engine's;
--     nil keeps the last) and landing the landing base (CoordVenue.landing). Reuses w's tables: no allocation once each
--     layer has been seen
--   CoordVenueLamps.shown(lamps, dark) -> Lamps?
--     the lamps a venue's renderers take this frame: none while the rig is dark (dark: the staff's Off cue, whatever its
--     lease; the lasers don't step then, so the frame is the last one and must not light anything), else lamps
--   CoordVenueLamps.layerOf(lamps, layer) -> LampLayer?     the layer while active (lamps nil: nil)
--   CoordVenueLamps.barStrobes(lamps, index) -> (LampLayer?, { [string]: number }?)
--     the stadium's bar strobes (each LED bar's lens light, StadiumStrobes.writeLamps) and their index by bar name: the
--     Strobes layer with index.strobes while it plays, else the LedBars layer with index.bars, since the spec's stadium
--     strobes are its LED bars and the patterns fire them as LedBars (each bar's lens light fires with its column, on or
--     off); nil, nil while neither plays
--   CoordVenueLamps.level(layer, n) -> number?              lamp n's level, nil past the layer's count or for no n
--   CoordVenueLamps.wish(layer, n, done) -> boolean         whether lamp n asks to flash (above); done by n the fire beat
--                                                           each lamp last flashed, the renderer's own table, which
--                                                           forgets lamp n while it is out of a fire
--   CoordVenueLamps.flashed(layer, n, done)                 lamp n's flash accepted: its fire beat recorded in done
--   CoordVenueLamps.accentOf(lamps, role) -> string?        a role's room accent (RoomNames.Accent), nil for white
--   CoordVenueLamps.colourOf(lamps, role, accents, white) -> T
--     a role's colour among the caller's: accents by room accent, white for white or an accent accents doesn't hold
--   CoordVenueLamps.colours(kit) -> ({ [string]: Color3 }, Color3)
--     the lasers' colours (RigStadiumSetup.paletteOf's source) from kit (Kit): each room accent's, and the white
--   CoordVenueLamps.numberOf(name) -> number?               a built model's number: its name's trailing digits
--   CoordVenueLamps.EclipseLed: ECLIPSE's Led elements' indices, by CoordSites.LedId's keys (CoordSites' order)
--   CoordVenueLamps.halo(w, lamps, segments, place, lights) -> Loop?
--     ECLIPSE's halo and corona as RaveRigLoop's room loop (RaveRigRoom.Loop): each outer segment (place(segment): its
--     ring, its plan angle as a share of a turn, and its place in its ring) the level of the halo arc whose angle is nearest
--     (E, N, W, S at 0, 90, 180, 270 degrees), each inner segment the Inner element's, each corona segment and light
--     (lights of them) the Corona element's, each accent share 1 for a hero or accent role and 0 for white; nil while
--     the Led layer isn't active
--   CoordVenueLamps.haloAccent(lamps) -> string?
--     the room accent the halo tints toward: the first lit halo, inner or corona element's (nil: all white or dark)
--   CoordVenueLamps.stadiumIndex(ids, plan) -> StadiumIndex
--     the stadium's model names to each layer's index (ids: CoordVenue's handle's site ids by layer and index): strobes
--     and bars by bar name, washes by wash name, the LED strips by their run's key (the LedStrip row's Id, the room's
--     domain id, from plan's Production rows)
--   CoordVenueLamps.stadium(plan, fixtures) -> Stadium
--     the stadium's lamps' context: a writer, the plan, each LED wall's columns (fixtures.led.LedWalls, SeoulRoom.fixtures';
--     nil fixtures: none) and the bars (fixtures.bars)
--   CoordVenueLamps.stadiumFrame(st, frame, pair, ids) -> (Lamps?, StadiumIndex?)
--     fill's lamps with no landing (the stadium's goes by StadiumRig.landingBase) and the index over ids (CoordVenue's
--     bound ids, by layer and index), made again only when ids is another table; both nil with no frame or no ids
--   CoordVenueLamps.ledLevels(w, lamps, index, room, walls, bars, ask) -> { [string]: { number } }?
--     the stadium's LED levels by wall key for StadiumStrips.write: room's (the bus's led) on every wall the Led layer
--     doesn't hold, each LED strip run the Led layer holds at its level on every column (walls: each wall's columns), and
--     the bars' wall (bars, RoomBus.Bars) each bar's column at its LedBars level, else room's; nil while neither layer is
--     active. A fire goes through its wall's flash limiter first, as a strobe's does (wish, flashed): ask(wall key) is the
--     limiter's answer (the strips' FlashGuard.emitter, RigStadium's), a refused fire holding the run's or bar's last
--     level and asking again next frame; the bars ask once a frame for all their fires (one wall, one limiter key).
--     Reuses w's tables
--   CoordVenueLamps.ledTints(w, lamps, index, walls, bars, white) -> { [string]: { string } }?
--     the stadium's LED tints by wall key and column for StadiumStrips.write: each strip run the Led layer holds at its
--     lamp's role (its room accent, or white, the strips' white key), each bar the LedBars layer holds at its own (a bar
--     the layer leaves out none: the frame's tint); nil while neither layer is active. Reuses w's tables
-- Pure: no Roblox API but Color3 values passed through, no Kit. Allocation per frame: none once warm. State: each Writer's own. ModuleScript at ReplicatedStorage.DalbitClub.CoordVenueLamps.
-- Mirror of studio/club/client/CoordVenueLamps.luau. Test: studio/club/tests/show/coord_lamps.luau.
local CoordNames = require("./Show/Coord/CoordNames")
local CoordResolve = require("./Show/Coord/CoordResolve")
local CoordSites = require("./Show/Coord/CoordSites")
local ClubRave = require("./ClubRave")
local HaloShow = require("./HaloShow")
local LaserNames = require("./Show/Laser/LaserNames")
local RaveBuses = require("./RaveBuses")
local RoomBus = require("./RoomBus")
local RoomSettings = require("./RoomSettings")
local RoomTypes = require("./Show/RoomTypes")
local SeoulRoom = require("./SeoulRoom")

type Frame = CoordResolve.Frame
-- RaveRigRoom.Loop's shape: the room loop RaveRigLoop.write takes
type Loop = { byRing: { [string]: RoomTypes.ArchFrame }, lightSample: { number } }

local LAYER = CoordNames.Layer
local COLOUR = LaserNames.Colour
local LED_ID = CoordSites.LedId
-- the layers the lamps carry (the lasers, heads and landing go by CoordVenue's own paths)
local LAMP_LAYERS = table.freeze({ LAYER.Strobes, LAYER.Wash, LAYER.Led, LAYER.LedBars })
-- a built model's number: its name's trailing digits (Build.Club's Strobe_n and Par_n)
local TRAILING_NUMBER = "(%d+)$"
-- ECLIPSE's Led elements in CoordSites' order (its put calls)
local ECLIPSE_LED_ORDER = table.freeze({
	LED_ID.Dj,
	LED_ID.Wall,
	LED_ID.HaloE,
	LED_ID.HaloN,
	LED_ID.HaloW,
	LED_ID.HaloS,
	LED_ID.Inner,
	LED_ID.Corona,
})
-- the halo's arcs round the turn from plan +x, counter-clockwise (CoordSites' HALO_ARCS: E 0, N 90, W 180, S 270)
local HALO_ARCS = table.freeze({ LED_ID.HaloE, LED_ID.HaloN, LED_ID.HaloW, LED_ID.HaloS })
-- HaloShow.RINGS' names: the outer ring, the inner ring, the corona
local OUTER, INNER, CORONA = HaloShow.RINGS[1], HaloShow.RINGS[2], HaloShow.RINGS[3]
-- the loop's frames' domain ids (RoomTypes.ArchFrame's; read by nothing here)
local HALO_DOMAIN = "coord.halo"
-- an accent share: none (white), or all
local SHARE_NONE, SHARE_FULL = 0, 1

export type Lamps = RaveBuses.Lamps
export type LampLayer = RaveBuses.LampLayer
-- the Kit values colours reads
export type ColourKit = { LightColorUv: Color3, LightColorLed: Color3, ClubLife: { Rave: { RedLight: Color3 } } }
export type StadiumIndex = {
	strobes: { [string]: number },
	bars: { [string]: number },
	washes: { [string]: number },
	strips: { [string]: number },
}
-- a loop segment's ring, plan angle (a share of a turn) and place in its ring
export type SegmentPlace<S> = (segment: S) -> (string, number, number)
export type Writer = {
	lamps: Lamps,
	-- each layer's record, kept while the layer is inactive so it is made once
	pool: { [string]: LampLayer },
	loop: Loop,
	-- the LED levels handed out (ledLevels), and the lists this writer owns in it, by wall key
	led: { [string]: { number } },
	runs: { [string]: { number } },
	-- the fire beat each Led and LedBars lamp last flashed (wish), by its index
	stripDone: { [number]: number },
	barDone: { [number]: number },
	-- the LED tints handed out (ledTints), and the lists this writer owns in it, by wall key
	tints: { [string]: { string } },
	tintRuns: { [string]: { string } },
}

local eclipseLed: { [string]: number } = {}
for i, id in ECLIPSE_LED_ORDER do
	eclipseLed[id] = i
end

local CoordVenueLamps = {}

CoordVenueLamps.EclipseLed = table.freeze(eclipseLed)

local function emptyFrame(): RoomTypes.ArchFrame
	return { domainId = HALO_DOMAIN, levels = {}, accentShares = {} }
end

function CoordVenueLamps.new(): Writer
	local byRing: { [string]: RoomTypes.ArchFrame } = {}
	for _, ring in HaloShow.RINGS do
		byRing[ring] = emptyFrame()
	end
	return {
		lamps = { layers = {}, pair = { hero = "", accent = "" }, landing = nil },
		pool = {},
		loop = { byRing = byRing, lightSample = {} },
		led = {},
		runs = {},
		stripDone = {},
		barDone = {},
		tints = {},
		tintRuns = {},
	}
end

-- copies a resolved layer into the writer's record for it
local function copyLayer(w: Writer, name: string, out: CoordResolve.LayerOut): LampLayer
	local rec = w.pool[name]
	if rec == nil then
		rec = { count = 0, level = {}, colour = {}, fire = {}, fireBeat = {} }
		w.pool[name] = rec
	end
	rec.count = out.count
	for i = 1, out.count do
		rec.level[i], rec.colour[i], rec.fire[i], rec.fireBeat[i] =
			out.level[i], out.colour[i], out.fire[i], out.fireBeat[i]
	end
	return rec
end

function CoordVenueLamps.fill(w: Writer, frame: Frame?, pair: LaserNames.ColourPair?, landing: number?): Lamps?
	if frame == nil then
		return nil
	end
	local lamps = w.lamps
	for _, name in LAMP_LAYERS do
		local out = frame.layers[name]
		if out ~= nil and out.active then
			lamps.layers[name] = copyLayer(w, name, out)
		else
			lamps.layers[name] = nil
		end
	end
	if pair ~= nil then
		lamps.pair.hero, lamps.pair.accent = pair.hero, pair.accent
	end
	lamps.landing = landing
	return lamps
end

function CoordVenueLamps.shown(lamps: Lamps?, dark: boolean): Lamps?
	return if dark then nil else lamps
end

function CoordVenueLamps.layerOf(lamps: Lamps?, layer: string): LampLayer?
	return if lamps ~= nil then lamps.layers[layer] else nil
end

function CoordVenueLamps.barStrobes(lamps: Lamps?, index: StadiumIndex): (LampLayer?, { [string]: number }?)
	local strobes = CoordVenueLamps.layerOf(lamps, LAYER.Strobes)
	if strobes ~= nil then
		return strobes, index.strobes
	end
	local bars = CoordVenueLamps.layerOf(lamps, LAYER.LedBars)
	if bars ~= nil then
		return bars, index.bars
	end
	return nil, nil
end

function CoordVenueLamps.level(layer: LampLayer, n: number?): number?
	if n == nil or n < 1 or n > layer.count then
		return nil
	end
	return layer.level[n]
end

function CoordVenueLamps.wish(layer: LampLayer, n: number?, done: { [number]: number }): boolean
	if n == nil or n < 1 or n > layer.count then
		return false
	elseif not layer.fire[n] then
		-- out of a fire the lamp forgets its last: a later fire on the same beat (a seek back, a new track) flashes
		done[n] = nil
		return false
	end
	return done[n] ~= layer.fireBeat[n]
end

function CoordVenueLamps.flashed(layer: LampLayer, n: number?, done: { [number]: number })
	if n ~= nil and n >= 1 and n <= layer.count then
		done[n] = layer.fireBeat[n]
	end
end

function CoordVenueLamps.accentOf(lamps: Lamps, role: string): string?
	if role == COLOUR.Hero then
		return lamps.pair.hero
	elseif role == COLOUR.Accent then
		return lamps.pair.accent
	end
	return nil
end

function CoordVenueLamps.colourOf<T>(lamps: Lamps, role: string, accents: { [string]: T }, white: T): T
	local accent = CoordVenueLamps.accentOf(lamps, role)
	local own = if accent ~= nil then accents[accent] else nil
	return if own ~= nil then own else white
end

function CoordVenueLamps.colours(kit: ColourKit): ({ [string]: Color3 }, Color3)
	local byName: { [string]: Color3 } = {
		[ClubRave.VIOLET] = kit.LightColorUv,
		[ClubRave.RED] = kit.ClubLife.Rave.RedLight,
	}
	local out: { [string]: Color3 } = {}
	for name, accent in RoomSettings.Accents do
		out[accent] = byName[name]
	end
	return out, kit.LightColorLed
end

function CoordVenueLamps.numberOf(name: string): number?
	local digits = string.match(name, TRAILING_NUMBER)
	return if digits ~= nil then tonumber(digits) else nil
end

-- the halo arc nearest the plan angle u (a share of a turn)
local function arcOf(u: number): string
	local quarter = math.round(u * #HALO_ARCS) % #HALO_ARCS
	return HALO_ARCS[quarter + 1]
end

-- one element's level and accent share (0 with no level)
local function elementOf(lamps: Lamps, layer: LampLayer, id: string): (number, number)
	local n = eclipseLed[id]
	local level = CoordVenueLamps.level(layer, n)
	if level == nil then
		return 0, SHARE_NONE
	end
	local share = if CoordVenueLamps.accentOf(lamps, layer.colour[n]) ~= nil then SHARE_FULL else SHARE_NONE
	return level, share
end

function CoordVenueLamps.halo<S>(w: Writer, lamps: Lamps?, segments: { S }, place: SegmentPlace<S>, lights: number): Loop?
	local layer = CoordVenueLamps.layerOf(lamps, LAYER.Led)
	if lamps == nil or layer == nil then
		return nil
	end
	local loop = w.loop
	for _, e in segments do
		local ring, u, i = place(e)
		local id = if ring == OUTER then arcOf(u) elseif ring == INNER then LED_ID.Inner else LED_ID.Corona
		local f = loop.byRing[ring]
		if f ~= nil then
			f.levels[i], f.accentShares[i] = elementOf(lamps, layer, id)
		end
	end
	-- each corona light reads the corona's sample 1, the corona element's
	local corona = loop.byRing[CORONA]
	corona.levels[1], corona.accentShares[1] = elementOf(lamps, layer, LED_ID.Corona)
	for i = 1, lights do
		loop.lightSample[i] = 1
	end
	return loop
end

-- the first lit lamp's room accent among a layer's indices from .. to (nil: none)
local function firstAccent(lamps: Lamps, layer: LampLayer?, from: number, to: number): string?
	if layer == nil then
		return nil
	end
	for n = from, math.min(to, layer.count) do
		if layer.level[n] > 0 then
			local accent = CoordVenueLamps.accentOf(lamps, layer.colour[n])
			if accent ~= nil then
				return accent
			end
		end
	end
	return nil
end

function CoordVenueLamps.haloAccent(lamps: Lamps): string?
	return firstAccent(lamps, lamps.layers[LAYER.Led], eclipseLed[LED_ID.HaloE], eclipseLed[LED_ID.Corona])
end

export type Stadium = {
	writer: Writer,
	plan: SeoulRoom.PlanInput,
	walls: { [string]: number },
	bars: RoomBus.Bars?,
	ids: { [string]: { string } }?,
	index: StadiumIndex?,
}

-- names to their index in a list
local function indexOf(list: { string }?): { [string]: number }
	local out: { [string]: number } = {}
	if list ~= nil then
		for n, name in list do
			out[name] = n
		end
	end
	return out
end

function CoordVenueLamps.stadiumIndex(ids: { [string]: { string } }, plan: SeoulRoom.PlanInput): StadiumIndex
	local runOf: { [string]: string } = {}
	local stripFamily = plan.Production.Names.Family.LedStrip
	for _, row in plan.Production.Fixtures do
		if row.Family == stripFamily then
			runOf[row.BindingKey] = row.Id
		end
	end
	local strips: { [string]: number } = {}
	local led = ids[LAYER.Led]
	if led ~= nil then
		for n, key in led do
			local run = runOf[key]
			if run ~= nil then
				strips[run] = n
			end
		end
	end
	return {
		strobes = indexOf(ids[LAYER.Strobes]),
		bars = indexOf(ids[LAYER.LedBars]),
		washes = indexOf(ids[LAYER.Wash]),
		strips = strips,
	}
end

-- the writer's list for a wall key, filled with level on columns 1 .. cols
-- the writer's list for a wall key (made dark the first time)
local function runOf(w: Writer, key: string): { number }
	local list = w.runs[key]
	if list == nil then
		list = {}
		w.runs[key] = list
	end
	return list
end

-- a strip run's level on its columns 1 .. cols; a fire its limiter refuses (ask false) holds the run's last level
local function fillRun(
	w: Writer,
	key: string,
	cols: number,
	layer: LampLayer,
	n: number,
	ask: (wall: string) -> boolean
): { number }
	local list = runOf(w, key)
	if CoordVenueLamps.wish(layer, n, w.stripDone) then
		if not ask(key) then
			for col = 1, cols do
				list[col] = list[col] or 0
			end
			return list
		end
		CoordVenueLamps.flashed(layer, n, w.stripDone)
	end
	local level = layer.level[n]
	for col = 1, cols do
		list[col] = level
	end
	return list
end

-- the bars' wall: each bar's column at its LedBars level, the room's on a column the layer leaves out. The bars share
-- their wall's limiter: the bars whose fires ask this frame flash together when it accepts (ask), and hold their last
-- level when it refuses, asking again the next frame
local function fillBars(
	w: Writer,
	bars: RoomBus.Bars,
	layer: LampLayer,
	index: StadiumIndex,
	room: { number }?,
	ask: (wall: string) -> boolean
): { number }
	local list = runOf(w, bars.key)
	local done = w.barDone
	local asking = false
	for name in bars.samples do
		asking = asking or CoordVenueLamps.wish(layer, index.bars[name], done)
	end
	local accepted = asking and ask(bars.key)
	for name, col in bars.samples do
		local n = index.bars[name]
		local level = CoordVenueLamps.level(layer, n)
		if level == nil then
			-- the room's level, or none (the bar's own pattern)
			local sparse: { [number]: number? } = list
			sparse[col] = if room ~= nil then room[col] else nil
		elseif not CoordVenueLamps.wish(layer, n, done) then
			list[col] = level
		elseif accepted then
			CoordVenueLamps.flashed(layer, n, done)
			list[col] = level
		else
			list[col] = list[col] or 0
		end
	end
	return list
end

function CoordVenueLamps.ledLevels(
	w: Writer,
	lamps: Lamps?,
	index: StadiumIndex,
	room: { [string]: { number } }?,
	walls: { [string]: number },
	bars: RoomBus.Bars?,
	ask: (wall: string) -> boolean
): { [string]: { number } }?
	local strips = CoordVenueLamps.layerOf(lamps, LAYER.Led)
	local barLayer = CoordVenueLamps.layerOf(lamps, LAYER.LedBars)
	if strips == nil and barLayer == nil then
		return nil
	end
	local out = w.led
	for key in out do
		out[key] = nil
	end
	if room ~= nil then
		for key, list in room do
			out[key] = list
		end
	end
	if strips ~= nil then
		for key, n in index.strips do
			local cols = walls[key]
			if CoordVenueLamps.level(strips, n) ~= nil and cols ~= nil then
				out[key] = fillRun(w, key, cols, strips, n, ask)
			end
		end
	end
	if barLayer ~= nil and bars ~= nil then
		local roomBars = if room ~= nil then room[bars.key] else nil
		out[bars.key] = fillBars(w, bars, barLayer, index, roomBars, ask)
	end
	return out
end

function CoordVenueLamps.stadium(plan: SeoulRoom.PlanInput, fixtures: RoomBus.Fixtures?): Stadium
	local walls: { [string]: number } = {}
	if fixtures ~= nil then
		for _, wall in fixtures.led.LedWalls do
			walls[wall.key] = wall.cols * wall.rows
		end
	end
	return {
		writer = CoordVenueLamps.new(),
		plan = plan,
		walls = walls,
		bars = if fixtures ~= nil then fixtures.bars else nil,
		ids = nil,
		index = nil,
	}
end

function CoordVenueLamps.stadiumFrame(
	st: Stadium,
	frame: Frame?,
	pair: LaserNames.ColourPair?,
	ids: { [string]: { string } }?
): (Lamps?, StadiumIndex?)
	if ids == nil then
		return nil, nil
	end
	local index = st.index
	if st.ids ~= ids or index == nil then
		index = CoordVenueLamps.stadiumIndex(ids, st.plan)
		st.ids, st.index = ids, index
	end
	local lamps = CoordVenueLamps.fill(st.writer, frame, pair, nil)
	if lamps == nil then
		return nil, nil
	end
	return lamps, index
end

-- the writer's tint list for a wall key
local function tintsOf(w: Writer, key: string): { string }
	local list = w.tintRuns[key]
	if list == nil then
		list = {}
		w.tintRuns[key] = list
	end
	return list
end

-- a role's tint key: its room accent, or white for white
local function tintOf(lamps: Lamps, role: string, white: string): string
	local accent = CoordVenueLamps.accentOf(lamps, role)
	return if accent ~= nil then accent else white
end

function CoordVenueLamps.ledTints(
	w: Writer,
	lamps: Lamps?,
	index: StadiumIndex,
	walls: { [string]: number },
	bars: RoomBus.Bars?,
	white: string
): { [string]: { string } }?
	local strips = CoordVenueLamps.layerOf(lamps, LAYER.Led)
	local barLayer = CoordVenueLamps.layerOf(lamps, LAYER.LedBars)
	if lamps == nil or (strips == nil and barLayer == nil) then
		return nil
	end
	local out = w.tints
	for key in out do
		out[key] = nil
	end
	if strips ~= nil then
		for key, n in index.strips do
			local cols = walls[key]
			if CoordVenueLamps.level(strips, n) ~= nil and cols ~= nil then
				local list = tintsOf(w, key)
				local tint = tintOf(lamps, strips.colour[n], white)
				for col = 1, cols do
					list[col] = tint
				end
				out[key] = list
			end
		end
	end
	if barLayer ~= nil and bars ~= nil then
		local list: { [number]: string? } = tintsOf(w, bars.key)
		for name, col in bars.samples do
			local n = index.bars[name]
			list[col] = if CoordVenueLamps.level(barLayer, n) ~= nil and n ~= nil
				then tintOf(lamps, barLayer.colour[n], white)
				else nil
		end
		out[bars.key] = tintsOf(w, bars.key)
	end
	return out
end

return table.freeze(CoordVenueLamps)
