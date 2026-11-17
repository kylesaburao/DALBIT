--!strict
-- A show rig's BASELINE head levels for a rig with no ClubRig script (brief 42 answers 143 and 144: the Seoul
-- stadium's), on each client: RigStadium puts them on the venue's bus once a frame, before the venue session steps,
-- so the heads' BASELINE light (RaveShow.baselineSource over the bus, RaveRigVenue's) reads this frame's. The rule is
-- ECLIPSE's for its heads under Kit.ClubLife.Show.Heads (RaveRigCones' levels on the heads' own State): RaveHeadCues on
-- the logged track's cue list, so each head's level is the cones' (ClubRave.cones: the level's looks, flash grid, peak
-- and Glow, the drop's dark gap and all-cone hit, the special moments' pulse) at head N's place N. Only the parts that
-- need no ClubRig are taken: the beat grid is the published-tempo one (RaveRigBeat.tick's: anchored on the cue list's
-- first drop, ClubRave.tempoBeat of the track's tempo at the flash cap, no onset clock), and no staff cue, LASER SWEEP or
-- forced moment exists, so no lease (no Off) applies. Pure Luau, no Roblox API: every value is passed in.
--   VenueHeadLevels.new(deps) -> Levels
--     deps.params        the rave's values (ClubRave.params of the venue's published Rave values)
--     deps.heads         the heads' count (the manifest's fixtures; head N is fixture N, RaveShow's numbering)
--     deps.hard          the venue's hard tracks as a set (its Lists.Hard list): Rave on them, else Club
--     deps.tracks        the logged analyses by track key (the venue session's)
--     deps.tempo         hand tempos by track key (Kit.ClubLife.Tempo); a track with none takes BeatMap.meanBpm of its
--                        analysis
--     deps.cues          the heads' cue list maker (RaveShow.trackCues of the venue's Show.Cues), asked once a track
--     deps.flashMaxRate  the venue's Show.Flash.MaxRate: no head flashes more often, in wall time (write's speed)
--     deps.emitters      the venue session's flash limiter state (FlashGuard.emitters): each head is its own emitter, its
--                        key FlashGuard.emitterKey(the heads family, N), made once per head (brief 55 items 6, 7 and 23)
--     deps.calmRate      the venue's Show.Flash.CalmRate: the beat is counted half time while faster
--     deps.flashOn       seconds a beat flash stays lit (Kit.ClubLife.Show.Flash.OnSeconds): the time flashBoost holds
--     deps.warn          prints one warning line (Roblox's warn at runtime); each reason warned once per track
--     deps.momentFactor  the circle's turn over the lap's for the moment's lap (StadiumMoments.factor, ClubRave.momentFactor);
--                        nil: 1, the cap's own lap
--   VenueHeadLevels.write(h, bus, trackKey, songTime, swell, calm, event, speed?)
--     this frame's head levels on bus.heads[N] and bus.headWhite[N] for N = 1 .. deps.heads: the cones' level and
--     white unless the level's fixtures take the wash's accent and the head's group the room's accent (RaveRigCones'
--     rule). swell, the music's loudness share (0 .. 1; the venue session's last frame energy), is the swell a track
--     section with no cue (MAIN) scales its flash peak by. Every head holds the cones' Glow, white, steady (nothing
--     flashing): with calm (the player's reduce motion), with no logged analysis or tempo for the track (warned), and
--     on a frame the cones give no look. No track: every head 0 (the venue session gives no heads either). event, the
--     venue's own event (VenueEvent), takes the level to Event by ECLIPSE's rule (ClubRave.level). speed, the music's
--     PlaybackSpeed (nil: 1), scales the song-time flash cap: above 1 the heads' limiters and the cones' grid count
--     deps.flashMaxRate / speed a song second, so no head flashes more often than deps.flashMaxRate a wall second; at
--     or below 1 the cap is deps.flashMaxRate a song second, as at speed 1
--   VenueHeadLevels.level(h) -> string?
--     the last write's level: ClubRave.EVENT, RAVE or CLUB; nil with none (no write yet, no track, no grid, reduce motion)
--   VenueHeadLevels.state(h) -> ClubRave.State?
--     the heads' own State of the last write (ClubRave.dj reads it: StadiumDjLights); nil exactly when level is nil
--   VenueHeadLevels.flashBoost(h, baseline, hit) -> number?
--     the level's FlashBoost while a head flash shows, nil otherwise or at Club: ECLIPSE's FlashBoost, on levels only, so
--     no new onset. baseline true (a BASELINE frame): FlashOn seconds from each new flash key of the heads' own State
--     (RaveRigCones' rule, on the grid the flash cap counts; a drop's own flash too, as the heads' levels stop at 1 here),
--     each head's through its own limiter (FlashGuard.emitter on the song time at write's cap for its speed; a head
--     refused shows no flash for that key), while any head's flash shows: every head takes the one boost (StadiumRig,
--     StadiumHeadCap).
--     baseline false (a scene's frame): while hit, the frame's accepted heads' hit (VenueColours), so a scene's steady
--     head never pulses on the grid
--   VenueHeadLevels.headFlashing(h, n) -> boolean
--     whether head N's own flash window stands at the last write (BASELINE); false for a head out of range
--   VenueHeadLevels.dropping(h, seconds) -> boolean
--     whether the last write stands in a drop of the heads' State, within seconds of its start, at any level (RaveRigCones'
--     rule for a drop's flash); false with no State
--   VenueHeadLevels.beat(h) -> number?
--     the last write's whole beat on the heads' grid (a beat never comes faster than deps.calmRate);
--     nil with no grid (no write yet, no track, no tempo, reduce motion)
--   VenueHeadLevels.clear(bus)
--     the bus's head levels and whites cleared (the rig at rest)
--   VenueHeadLevels.lasersTakeAccent(h) -> boolean
--     whether the last write's level's fixtures take the accent on the lasers (LaserAims.writeRoom's rule); true
--     with no level (no write yet, no track, no grid, or a level with no values: Club)
-- With the cones' Mirror on (ECLIPSE's halo pairs, which a manifest doesn't carry) every head keeps its own place,
-- warned once. A cue list that can't be made (RaveShow.trackCues gives nil, warned there) runs the track with no cues:
-- every section MAIN, by the swell.
-- State: each handle's own (the heads' cue State, the lists made, the warnings given); the module holds none.
-- Test: studio/club/tests/show/venue_head_levels.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHeadLevels. Mirror of studio/club/client/VenueHeadLevels.luau.
local BeatMap = require("./Show/BeatMap")
local FlashGuard = require("./Show/FlashGuard")
local RoomNames = require("./Show/RoomNames")
local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local RaveHeadCues = require("./RaveHeadCues")
local RaveShow = require("./RaveShow")
local ShowTypes = require("./Show/ShowTypes")

type Params = ClubRave.Params
type Cue = ClubRave.Cue

local MODULE = "VenueHeadLevels"
-- the heads' flash family
local FAMILY: RoomNames.RoomFamily = RoomNames.RoomFamily.Heads
-- the published-tempo grid's bases (RaveRigBeat.tick's): its beats count from the anchor alone
local GRID_BASE = 0
-- a head with no track: dark
local DARK = 0
-- the moment's lap factor with no deps.momentFactor: the cap's own lap
local OWN_LAP = 1
-- a track whose heads' cue list can't be made runs with none
local NO_CUES: { Cue } = table.freeze({})
-- the warn keys (each once per track)
local NO_ANALYSIS = "the track has no logged analysis; the heads hold the cones' Glow"
local NO_TEMPO = "the track has no tempo (none in Kit, none in its analysis); the heads hold the cones' Glow"
local NO_LIST = "the heads' cue list can't be made; the heads run the track with no cues"
local MIRROR = "the cones' Mirror pairs aren't in a manifest; each head keeps its own place"

-- the bus fields write sets (RaveBus.Bus has them)
export type Target = { heads: { [number]: number }, headWhite: { [number]: boolean } }

export type Deps = {
	params: Params,
	heads: number,
	hard: { [string]: boolean },
	tracks: { [string]: ShowTypes.TrackAnalysis },
	tempo: { [string]: number },
	cues: RaveShow.CueMaker,
	flashMaxRate: number,
	emitters: FlashGuard.EmitterState,
	calmRate: number,
	flashOn: number,
	warn: (message: string) -> (),
	momentFactor: number?,
}

-- a track's grid: its heads' cue list, its anchor and its beat length (nil: no grid, the heads hold the Glow)
type Grid = { cues: { Cue }, anchor: number, beatLen: number }

export type Levels = {
	deps: Deps,
	headCues: RaveHeadCues.HeadCues,
	grids: { [string]: Grid },
	-- the tracks with no grid (warned once)
	gridless: { [string]: boolean },
	warnOnce: ClubWarn.Warner,
	-- the header's lasersTakeAccent, set by write
	lasersTake: boolean,
	-- the header's level and the flash's FlashBoost, set by write
	level: string?,
	boost: number?,
	flashing: boolean,
	-- the last flash key and its drop; each head's limiter key, the song time its flash ends and whether it shows
	flashKey: number?,
	flashDrop: number?,
	keys: { string },
	flashEnds: { number },
	headFlash: { boolean },
	beat: number?,
}

local VenueHeadLevels = {}

function VenueHeadLevels.new(deps: Deps): Levels
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	if deps.params.cones.Mirror == true then
		warnOnce(MIRROR)
	end
	local keys, ends, shows = table.create(deps.heads), table.create(deps.heads, 0), table.create(deps.heads, false)
	for n = 1, deps.heads do
		keys[n] = FlashGuard.emitterKey(FAMILY, tostring(n))
	end
	return {
		deps = deps,
		headCues = RaveHeadCues.new(),
		grids = {},
		gridless = {},
		warnOnce = warnOnce,
		lasersTake = true,
		level = nil,
		boost = nil,
		flashing = false,
		flashKey = nil,
		flashDrop = nil,
		keys = keys,
		flashEnds = ends,
		headFlash = shows,
		beat = nil,
	}
end

function VenueHeadLevels.clear(bus: Target)
	table.clear(bus.heads)
	table.clear(bus.headWhite)
end

function VenueHeadLevels.lasersTakeAccent(h: Levels): boolean
	return h.lasersTake
end

function VenueHeadLevels.level(h: Levels): string?
	return h.level
end

function VenueHeadLevels.state(h: Levels): ClubRave.State?
	return if h.level ~= nil then h.headCues.state else nil
end

function VenueHeadLevels.dropping(h: Levels, seconds: number): boolean
	local s = VenueHeadLevels.state(h)
	return s ~= nil and s.section == ClubRave.DROP and s.dropAge * s.beatLen < seconds
end

function VenueHeadLevels.beat(h: Levels): number?
	return h.beat
end

function VenueHeadLevels.headFlashing(h: Levels, n: number): boolean
	return h.flashing and h.headFlash[n] == true
end

function VenueHeadLevels.flashBoost(h: Levels, baseline: boolean, hit: boolean): number?
	local on = if baseline then h.flashing else hit
	return if on then h.boost else nil
end

-- the song-time flash cap at PlaybackSpeed speed (nil: 1): rate / speed above 1, so the wall-time rate stays rate; at or
-- below 1 rate itself, so a slow deck never loosens the cap
local function songRate(rate: number, speed: number?): number
	return if speed ~= nil and speed > 1 then rate / speed else rate
end

-- each head's flash window from the heads' State s (the header's) under the song-time cap rate; a seek back ends one
-- that stands ahead of the song
local function followFlash(h: Levels, s: ClubRave.State, songTime: number, rate: number)
	local key, drop = s.flashKey, h.headCues.sec.dropAt
	local deps = h.deps
	local flashOn, ends, shows = deps.flashOn, h.flashEnds, h.headFlash
	local fresh = key ~= nil and (key ~= h.flashKey or drop ~= h.flashDrop)
	h.flashKey, h.flashDrop = key, drop
	local any = false
	for n, limiterKey in h.keys do
		if fresh and FlashGuard.emitter(deps.emitters, limiterKey, songTime, rate) then
			ends[n] = songTime + flashOn
		end
		local on = songTime < ends[n] and songTime >= ends[n] - flashOn
		shows[n] = on
		any = any or on
	end
	h.flashing = any
end

-- the track's grid, made once (a track with none kept in gridless, warned once)
local function gridOf(h: Levels, trackKey: string): Grid?
	local known = h.grids[trackKey]
	if known ~= nil or h.gridless[trackKey] ~= nil then
		return known
	end
	local deps = h.deps
	local analysis = deps.tracks[trackKey]
	local tempo = deps.tempo[trackKey]
	local bpm = if tempo ~= nil then tempo elseif analysis ~= nil then BeatMap.meanBpm(analysis) else nil
	if analysis == nil or bpm == nil then
		h.warnOnce(if analysis == nil then NO_ANALYSIS else NO_TEMPO, trackKey)
		h.gridless[trackKey] = true
		return nil
	end
	local made = deps.cues(trackKey, analysis)
	if made == nil then
		h.warnOnce(NO_LIST, trackKey)
	end
	local cues = if made ~= nil then made else NO_CUES
	local grid: Grid = { cues = cues, anchor = ClubRave.anchor(cues), beatLen = ClubRave.tempoBeat(bpm, deps.calmRate) }
	h.grids[trackKey] = grid
	return grid
end

-- every head at level, white
local function steady(bus: Target, heads: number, level: number)
	for n = 1, heads do
		bus.heads[n], bus.headWhite[n] = level, true
	end
end

function VenueHeadLevels.write(
	h: Levels,
	bus: Target,
	trackKey: string?,
	songTime: number,
	swell: number,
	calm: boolean,
	event: boolean,
	speed: number?
)
	local deps = h.deps
	local P, heads = deps.params, deps.heads
	h.lasersTake, h.level, h.boost, h.flashing, h.beat = true, nil, nil, false, nil
	if trackKey == nil then
		steady(bus, heads, DARK)
		return
	end
	local glow: number = P.cones.Glow
	local grid = if calm then nil else gridOf(h, trackKey)
	if grid == nil then
		steady(bus, heads, glow)
		return
	end
	local f = h.headCues.frame
	f.level = ClubRave.level(trackKey, deps.hard, event, nil, false, nil, nil)
	h.level = f.level
	f.b, f.beatLen, f.pos = (songTime - grid.anchor) / grid.beatLen, grid.beatLen, songTime
	h.beat = math.floor(f.b)
	f.breath, f.base, f.phraseBase = swell, GRID_BASE, GRID_BASE
	local rate = songRate(deps.flashMaxRate, speed)
	f.unison, f.forced, f.n, f.fastest = nil, nil, heads, 1 / rate
	f.factor = if deps.momentFactor ~= nil then deps.momentFactor else OWN_LAP
	local s = RaveHeadCues.frame(h.headCues, grid.cues, P, f)
	local L = s.L
	h.boost = if L ~= nil then L.FlashBoost else nil
	followFlash(h, s, songTime, rate)
	h.lasersTake = L == nil or L.fixtures.Lasers == true
	if s.coneLook == nil and s.momentBlend == nil then
		steady(bus, heads, glow)
		return
	end
	local fixtures = if L ~= nil and L.fixtures ~= nil then L.fixtures else P.clubFixtures
	local wash = fixtures.Wash == true
	for n = 1, heads do
		bus.heads[n] = s.coneG[n]
		bus.headWhite[n] = not (wash and s.coneAccent[n])
	end
end

return table.freeze(VenueHeadLevels)
