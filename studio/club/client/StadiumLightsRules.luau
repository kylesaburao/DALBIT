--!strict
-- The stadium's staff LIGHTS cues (brief 46 item 38), the pure half: what a client shows on the stadium's rig for the cue
-- ClubLights publishes on the venue's Configuration. ClubLightsRules decides when (no copy of it); this module decides
-- what. Pure Luau, no Roblox API: attributes come through a reader, the time and the track's place as values, so the
-- offline test (studio/club/tests/show/stadium_lights.luau) drives it.
--   StadiumLightsRules.new(values) -> State
--     values.flashGap   the burst's period, seconds between its flashes (1 / the venue's Show.Flash.MaxRate)
--     values.flashOn    seconds a flash stays lit (under flashGap, or a lamp at the cap never goes dark)
--     values.warn       says each reason once (ClubWarn)
--   StadiumLightsRules.read(s, read)
--     the published cue read again through read (an attribute by name; ClubLightsNames.Attr's Kind, At and Until)
--   StadiumLightsRules.step(s, key, pos, calm, now, read) -> (Over?, kind)
--     this frame, for the track key at TimePosition pos (key nil: no track), calm the player's reduce motion and now server
--     time; read gives the Configuration's CueLead, BarBeats, CueMap_<key> and Tempo_<key>. kind is what
--     ClubLightsRules.step says runs (nil once over), under reduce motion too. Over is what to show on top of the frame,
--     nil for nothing, one record reused every frame:
--       BLACKOUT DROP  dark true and lit false: heads, cones, lasers and strips dark until the rules hand back;
--       STROBE BURST   hold true: the heads, cones, lasers, washes and cabinets stay as they stand, so nothing else flashes;
--                      lit: the strips and bars flash once in each flashGap period counted from
--                      the cue's At, so every client flashes together: a period's first frame lights, and stays lit while within
--                      the period's first flashOn. A first frame right after a lit one stays dark, so its flash shows as an edge
--                      (the writers' per-lamp limit may still leave out an on-edge too soon after the last), and the next frame lights, in that period
--                      or the next. So one flash a period at most, and every period gets one while the frames leave a dark
--                      frame between flashes; frames longer than half a flashGap flash every other frame. Under reduce motion
--                      lit stays true, steady, with no flash;
--       LASER SWEEP    nothing on top: the laser engine plays it as a venue sweep force (brief 51 items 39 and 82;
--                      Show/Laser/LaserForce reads the cue's Kind and At), so the rest of the frame stands.
-- Flashes: a live press isn't in the show's FlashGuard plan, which is compiled per track from the show's own onsets. This
-- pattern is the burst's timing, the same on every client; the flash limit is each lamp's own, where it is written (each
-- strip's and each bar's FlashGuard.emitter in the stadium session, brief 55 items 6, 7 and 23), so an on-edge that comes
-- sooner than 1 / Show.Flash.MaxRate after a lamp's last is left out on that lamp.
-- Allocation per frame: none. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumLightsRules. Mirror of studio/club/client/StadiumLightsRules.luau.
local ClubClientNames = require("./ClubClientNames")
local ClubCues = require("./ClubCues")
local ClubLightsConfig = require("./ClubLightsConfig")
local ClubLightsNames = require("./ClubLightsNames")
local ClubLightsRules = require("./ClubLightsRules")
local ClubWarn = require("./ClubWarn")
local RaveRigNames = require("./RaveRigNames")

local A, CUE = ClubLightsNames.Attr, ClubLightsNames.RigCue

export type Read = (name: string) -> unknown
export type Values = {
	flashGap: number,
	flashOn: number,
	warn: ClubWarn.Warner,
}
export type Over = { dark: boolean, hold: boolean, lit: boolean? }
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
	over: Over,
	burst: Burst,
}

local StadiumLightsRules = {}

function StadiumLightsRules.new(values: Values): State
	return {
		values = values,
		published = { kind = nil, at = nil, untilAt = nil },
		latch = ClubLightsRules.newLatch(),
		track = { key = nil, pos = 0, cues = {}, lead = 0, bpm = nil, barBeats = 0 },
		key = nil,
		mapName = "",
		tempoName = "",
		mapText = nil,
		over = { dark = false, hold = false, lit = nil },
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
	over.dark, over.hold, over.lit = false, false, nil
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
	end
	return nil, kind
end

return table.freeze(StadiumLightsRules)
