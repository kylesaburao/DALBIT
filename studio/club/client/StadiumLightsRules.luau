--!strict
-- The stadium's staff LIGHTS cues (brief 46 item 38), the pure half: what a client shows on the stadium's rig for the cue
-- ClubLights publishes on the venue's Configuration. ClubLightsRules decides when (no copy of it); this module decides
-- what. Pure Luau, no Roblox API: attributes come through a reader, the time and the track's place as values, so the
-- offline test (studio/club/tests/show/stadium_lights.luau) drives it.
--   StadiumLightsRules.new(values) -> State
--     values.flashGap   seconds between flashes (1 / the flash cap)
--     values.flashOn    seconds a flash stays lit
--     values.beat       the sweep's seconds a beat for a track with no tempo
--     values.params     ECLIPSE's rave values (ClubRave.params), whose Rave level LASER SWEEP moves at; nil: no sweep
--     values.projectors the room's laser projectors; nil: no sweep
--     values.warn       says each reason once (ClubWarn)
--   StadiumLightsRules.read(s, read)
--     the published cue read again through read (an attribute by name; ClubLightsNames.Attr's Kind, At and Until)
--   StadiumLightsRules.step(s, key, pos, calm, now, read) -> (Over?, kind)
--     this frame, for the track key at TimePosition pos (key nil: no track), calm the player's reduce motion and now server
--     time; read gives the Configuration's CueLead, BarBeats, CueMap_<key> and Tempo_<key>. kind is what
--     ClubLightsRules.step says runs (nil once over), under reduce motion too. Over is what to show on top of the frame,
--     nil for nothing, one record reused every frame:
--       BLACKOUT DROP  dark true and lit false: heads, cones, lasers and strips dark until the rules hand back;
--       STROBE BURST   hold true: the heads, cones, lasers, washes and cabinets stay as they stand, so nothing else flashes
--                      (the cap counts the whole room); lit: the strips and bars flash once in each flashGap period counted from
--                      the cue's At, so every client flashes together: a period's first frame lights, and stays lit while within
--                      the period's first flashOn. A first frame right after a lit one stays dark, so its flash shows as an edge
--                      (lit is written as it stands, with no gate of the writers' own), and the next frame lights, in that period
--                      or the next. So one flash a period at most, and every period gets one while the frames leave a dark
--                      frame between flashes; frames longer than half a flashGap flash every other frame. Under reduce motion
--                      lit stays true, steady, with no flash;
--       LASER SWEEP    lasers: one LaserFrame per projector, every ray lit, moved by RaveLasers.lasers with s.unison at the
--                      Rave level (ECLIPSE's one swing, tilt and period, each ray in its place; RaveLasers.beam's first
--                      unit, so every laser takes the same frame), on the track's beats at its tempo. Under reduce motion
--                      nothing, as ECLIPSE's. No params or projectors warns once and shows nothing.
-- Flashes: a live press isn't in the show's FlashGuard plan, which is compiled per track from the show's own onsets, so the
-- cap here is this gate, the burst's only flash.
-- Allocation per frame: none. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumLightsRules. Mirror of studio/club/client/StadiumLightsRules.luau.
local ClubClientNames = require("./ClubClientNames")
local ClubCues = require("./ClubCues")
local ClubLightsConfig = require("./ClubLightsConfig")
local ClubLightsNames = require("./ClubLightsNames")
local ClubLightsRules = require("./ClubLightsRules")
local ClubWarn = require("./ClubWarn")
local RaveFrame = require("./RaveFrame")
local RaveLasers = require("./RaveLasers")
local RaveNames = require("./RaveNames")
local RaveParams = require("./RaveParams")
local RaveRigNames = require("./RaveRigNames")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")

local K, A, CUE = ClubLightsNames.Kind, ClubLightsNames.Attr, ClubLightsNames.RigCue
local SECONDS_PER_MINUTE = 60
local FULL = 1 -- a sweep's frames' width scale and brightness, as built
local FIRST_UNIT = 1 -- RaveLasers.beam's unit: the first, which no other mirrors here

export type Read = (name: string) -> unknown
export type Values = {
	flashGap: number,
	flashOn: number,
	beat: number,
	params: RaveParams.Params?,
	projectors: { RoomTypes.Projector }?,
	warn: ClubWarn.Warner,
}
export type Over = { dark: boolean, hold: boolean, lit: boolean?, lasers: { RoomTypes.LaserFrame }? }
-- the rays of every projector with one ray count, and the rave state that moves them
type Bank = { n: number, rays: { RoomTypes.LaserRay }, state: RaveFrame.State }
-- STROBE BURST's flashes: the cue's At they count from, the last period that started one, and whether last frame was lit
type Burst = { at: number?, period: number?, lit: boolean }
export type State = {
	values: Values,
	published: ClubLightsRules.Published,
	latch: ClubLightsRules.Latch,
	track: ClubLightsRules.Track,
	-- the track key the attribute names were made for, the names, and the cue map track.cues was parsed from
	key: string?,
	mapName: string,
	tempoName: string,
	mapText: string?,
	banks: { Bank },
	frames: { RoomTypes.LaserFrame },
	over: Over,
	burst: Burst,
}

local StadiumLightsRules = {}

-- a bank of n rays
local function bankOf(n: number): Bank
	local rays: { RoomTypes.LaserRay } = {}
	for k = 1, n do
		rays[k] = { x = 0, y = 0, intensity = 0, role = RoomNames.ColourRole.Base, valid = true }
	end
	local state: RaveFrame.State = { unison = true, allRed = false, lsection = RaveNames.MAIN, lbuildProgress = 0 }
	return { n = n, rays = rays, state = state }
end

-- each projector's frame over its ray count's bank
local function framesOf(projectors: { RoomTypes.Projector }): ({ Bank }, { RoomTypes.LaserFrame })
	local banks: { Bank } = {}
	local byCount: { [number]: Bank } = {}
	local frames: { RoomTypes.LaserFrame } = {}
	for _, p in projectors do
		local bank = byCount[p.rayCount]
		if bank == nil then
			bank = bankOf(p.rayCount)
			byCount[p.rayCount] = bank
			table.insert(banks, bank)
		end
		table.insert(frames, { projectorId = p.id, rays = bank.rays, width = FULL, brightness = FULL })
	end
	return banks, frames
end

function StadiumLightsRules.new(values: Values): State
	local projectors = values.projectors
	local banks, frames = framesOf(if projectors ~= nil then projectors else {})
	return {
		values = values,
		published = { kind = nil, at = nil, untilAt = nil },
		latch = ClubLightsRules.newLatch(),
		track = { key = nil, pos = 0, cues = {}, lead = 0, bpm = nil, barBeats = 0 },
		key = nil,
		mapName = "",
		tempoName = "",
		mapText = nil,
		banks = banks,
		frames = frames,
		over = { dark = false, hold = false, lit = nil, lasers = nil },
		burst = { at = nil, period = nil, lit = false },
	}
end

local function number(value: unknown): number?
	return if type(value) == "number" then value else nil
end

function StadiumLightsRules.read(s: State, read: Read)
	local kind = read(A.Kind)
	local p = s.published
	p.kind = if type(kind) == "string" then kind else nil
	p.at, p.untilAt = number(read(A.At)), number(read(A.Until))
end

-- the track now, or nil, warned once, while the Configuration's values aren't there
local function trackOf(s: State, key: string?, pos: number, read: Read): ClubLightsRules.Track?
	local lead, bar = number(read(ClubLightsNames.Life.CueLead)), number(read(ClubClientNames.Config.BarBeats))
	if lead == nil or bar == nil then
		s.values.warn(
			"the venue's Config has no CueLead or BarBeats",
			"BLACKOUT DROP gives up at its end, SWEEP runs its span"
		)
		return nil
	end
	if key ~= s.key then
		s.key = key
		s.mapName = if key ~= nil then RaveRigNames.Life.CueMapPrefix .. key else ""
		s.tempoName = if key ~= nil then RaveRigNames.Life.TempoPrefix .. key else ""
	end
	local track = s.track
	local map = if key ~= nil then read(s.mapName) else nil
	local text = if type(map) == "string" then map else nil
	if text ~= s.mapText then
		s.mapText = text
		track.cues = (ClubCues.parse(text))
	end
	track.key, track.pos, track.lead, track.barBeats = key, pos, lead, bar
	track.bpm = if key ~= nil then number(read(s.tempoName)) else nil
	return track
end

-- the sweep's frames at this beat, or nil, warned once, with no rave values or no projectors
local function sweepFrames(s: State, pos: number, bpm: number?): { RoomTypes.LaserFrame }?
	local P = s.values.params
	local L = if P ~= nil then P.levels[RaveNames.RAVE] else nil
	if P == nil or L == nil or #s.frames == 0 then
		s.values.warn("no rave values or no laser projectors", "LASER SWEEP isn't shown")
		return nil
	end
	local b = if bpm ~= nil and bpm > 0 then pos * bpm / SECONDS_PER_MINUTE else pos / s.values.beat
	local phrase = math.floor(b / P.PhraseBeats)
	for _, bank in s.banks do
		local state, n = bank.state, bank.n
		state.L, state.b, state.phrase = L, b, phrase
		state.dir = if phrase % 2 == 0 then 1 else -1
		RaveLasers.lasers(state, P, n)
		for k, ray in bank.rays do
			local level, yaw, tilt, accent = RaveLasers.beam(state, FIRST_UNIT, k, n)
			ray.x, ray.y, ray.intensity = yaw, tilt, level
			ray.role = if accent then RoomNames.ColourRole.Accent else RoomNames.ColourRole.Base
		end
	end
	return s.frames
end

-- whether STROBE BURST's strips and bars are lit this frame, for the cue pressed at at
local function burstLit(s: State, at: number, now: number): boolean
	local v, b = s.values, s.burst
	if at ~= b.at then
		b.at, b.period, b.lit = at, nil, false
	end
	local since = now - at
	local period = math.floor(since / v.flashGap)
	local started = b.period
	if started == nil or period > started then
		b.lit = not b.lit
		if b.lit then
			b.period = period
		end
	else
		b.lit = b.lit and period == started and since % v.flashGap < v.flashOn
	end
	return b.lit
end

function StadiumLightsRules.step(
	s: State,
	key: string?,
	pos: number,
	calm: boolean,
	now: number,
	read: Read
): (Over?, string?)
	local track = if s.published.kind ~= nil then trackOf(s, key, pos, read) else nil
	local cue, kind = ClubLightsRules.step(s.latch, s.published, now, track, ClubLightsConfig)
	local over = s.over
	over.dark, over.hold, over.lit, over.lasers = false, false, nil, nil
	if cue == CUE.Off then
		over.dark, over.lit = true, false
		return over, kind
	elseif cue == CUE.Strobe then
		local at = s.published.at
		over.hold = true
		if calm then
			s.burst.at = nil
			over.lit = true
		else
			over.lit = at ~= nil and burstLit(s, at, now)
		end
		return over, kind
	elseif kind == K.Sweep and not calm then
		over.lasers = sweepFrames(s, pos, if track ~= nil then track.bpm else nil)
		return if over.lasers ~= nil then over else nil, kind
	end
	return nil, kind
end

return table.freeze(StadiumLightsRules)
