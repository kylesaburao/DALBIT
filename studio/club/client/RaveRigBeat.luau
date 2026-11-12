--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): RaveRig's time on each client: the beat clock, the sections and the cones'
-- special moments, from the club set's player and ClubRig's detector. The maths is ClubRave's; this module keeps its
-- state between frames and reads the attributes.
--   RaveRigBeat.new() -> Beat   -- no track yet: no onset clock, no cues
--   RaveRigBeat.tick(h, ctx, c, r, lf, params, track, pos, speed?)
--               -> (onsets, beats, beatLen, base, phraseBase, bpm?)
--                               -- the beat clock (kept through Normal, so a level change lands on the beat): a track
--                               -- with a published tempo (ClubLife's Tempo_<key>) on a grid anchored on its cue map's
--                               -- first drop, its counted beat at least the floor's gap (c.slowGap) in wall time at the
--                               -- music's PlaybackSpeed speed (ClubMusic.songGap; nil: 1), else ClubRig's Beat onsets
--                               -- (frame time already); the onset clock and the cue map's cues and anchor made again
--                               -- on a new track or map (h.lastDropAt dropped with them)
--   RaveRigBeat.sections(h, ctx, r, params, pos, b, beatLen)
--                               -- ctx.sec and ctx.lsec: the cue map's, else the detector's (the lasers' on the
--                               -- half-beat grid: every laser start and stop falls on it)
--   RaveRigBeat.moment(h, ctx, params, pos, beatLen)
--                               -- ctx.forced, ctx.momentAge and ctx.momentShape: the special moment now or within its
--                               -- lead, the latest of the map's (made again on a new map or the event mode turning) and
--                               -- one the player's MomentForce attribute starts (a shape's name; its drop the lead after
--                               -- it is set), and the beats into it (negative in the lead)
--   h.lastDropAt, h.lastPos     -- the last drop's start the frame saw and the set's last TimePosition (RaveRig writes
--                               -- both in its frame: the seek and the drop's start)
-- State: the handle's fields, written here only but for lastDropAt and lastPos (RaveRig's frame, as above).
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigBeat. Mirror of studio/club/client/RaveRigBeat.luau in the
-- project folder.
local Players = game:GetService("Players")

local ClubRave = require("./ClubRave")
local ClubCues = require("./ClubCues")
local ClubMusic = require("./ClubMusic")
local RigCache = require("./RigCache")
local N = require("./RaveRigNames")
local RaveRigState = require("./RaveRigState")

type Ctx = RaveRigState.State

local player = Players.LocalPlayer

export type Beat = {
	onsets: ClubRave.Onsets?,
	lastEnv: number,
	cueTrack: string?,
	cueMap: string?,
	cues: { ClubRave.Cue },
	anchor: number,
	lastDropAt: number?,
	lastPos: number?,
	lastHalf: number?,
	detDrops: number?,
	detDropAt: number?,
	moments: { ClubRave.Moment },
	momentCues: { ClubRave.Cue }?,
	momentEvent: boolean?,
	forceLast: unknown,
}

local RaveRigBeat = {}

function RaveRigBeat.new(): Beat
	return {
		onsets = nil,
		lastEnv = 0,
		cueTrack = nil,
		cueMap = nil,
		cues = {},
		anchor = 0,
		lastDropAt = nil,
		lastPos = nil,
		lastHalf = nil,
		detDrops = nil,
		detDropAt = nil,
		moments = {},
		momentCues = nil,
		momentEvent = nil,
		forceLast = nil,
	}
end

-- the onset clock, and the cue map's cues and anchor: made again on a new track or map
local function clockFor(h: Beat, lf: Instance, params: ClubRave.Params, track: string?): ClubRave.Onsets
	local map = if track ~= nil then lf:GetAttribute(N.Life.CueMapPrefix .. track) else nil
	local mapText = if type(map) == "string" then map else nil
	local current = h.onsets
	if current ~= nil and track == h.cueTrack and mapText == h.cueMap then
		return current
	end
	h.cueTrack, h.cueMap = track, mapText
	h.cues = ClubCues.parse(mapText)
	h.anchor = ClubRave.anchor(h.cues)
	local fresh = ClubRave.newOnsets(params.NominalBeat)
	h.onsets, h.lastDropAt, h.detDrops, h.detDropAt = fresh, nil, nil, nil
	return fresh
end

function RaveRigBeat.tick(
	h: Beat,
	ctx: Ctx,
	c: RigCache.Cache,
	r: Model,
	lf: Instance,
	params: ClubRave.Params,
	track: string?,
	pos: number,
	speed: number?
): (ClubRave.Onsets, number, number, number, number, number?)
	local clockNow = clockFor(h, lf, params, track)
	local beat = r:GetAttribute(N.Live.Beat) :: number?
	local env = if beat ~= nil then beat else 0
	if env >= 1 and h.lastEnv < 1 then
		ClubRave.onset(clockNow, ctx.clock, params.OnsetSlowest, c.slowGap)
	end
	h.lastEnv = env
	local tempo = if track ~= nil then lf:GetAttribute(N.Life.TempoPrefix .. track) else nil
	local bpm = if type(tempo) == "number" then tempo else nil
	if bpm ~= nil then
		local beatLen = ClubRave.tempoBeat(bpm, 1 / ClubMusic.songGap(c.slowGap, speed))
		return clockNow, (pos - h.anchor) / beatLen, beatLen, 0, 0, bpm
	end
	return clockNow, ClubRave.onsetBeats(clockNow, ctx.clock), clockNow.len, clockNow.base, clockNow.phrases, nil
end

function RaveRigBeat.sections(
	h: Beat,
	ctx: Ctx,
	r: Model,
	params: ClubRave.Params,
	pos: number,
	b: number,
	beatLen: number
)
	local sec, lsec = ctx.sec, ctx.lsec
	if #h.cues > 0 then
		ClubRave.section(sec, h.cues, pos, beatLen, params.RampBeats)
		ClubRave.section(lsec, h.cues, pos - (b * 2 % 1) / 2 * beatLen, beatLen, params.RampBeats)
		return
	end
	local count = r:GetAttribute(N.Live.Drop) :: number?
	local drops = if count ~= nil then count else 0
	if h.detDrops ~= nil and drops > h.detDrops then
		h.detDropAt = ctx.clock
	end
	h.detDrops = drops
	ClubRave.detected(sec, ctx.clock, h.detDropAt, r:GetAttribute(N.Live.Burst) == true, beatLen)
	-- the lasers take the detector's section at each half-beat only
	if math.floor(b * 2) ~= h.lastHalf then
		h.lastHalf = math.floor(b * 2)
		lsec.section, lsec.dropAge, lsec.buildProgress, lsec.peak =
			sec.section, sec.dropAge, sec.buildProgress, sec.peak
	end
end

function RaveRigBeat.moment(h: Beat, ctx: Ctx, params: ClubRave.Params, pos: number, beatLen: number)
	local C = params.cones
	local event = ctx.level == ClubRave.EVENT
	if h.cues ~= h.momentCues or event ~= h.momentEvent then
		h.momentCues, h.momentEvent = h.cues, event
		h.moments =
			ClubRave.moments(h.cues, event, C, (C.MomentPhrases * params.PhraseBeats + C.MomentEaseBeats) * beatLen)
	end
	local lead = ClubRave.momentLead(C) * beatLen
	local force = player:GetAttribute(C.MomentForce)
	if force ~= h.forceLast then
		h.forceLast = force
		ctx.forced = if type(force) == "string" and ClubRave.MOMENT_SHAPES[force]
			then { t = pos + lead, shape = force }
			else nil
	end
	local m = ClubRave.momentAt(h.moments, pos + lead)
	local forced = ctx.forced
	if forced ~= nil and pos + lead >= forced.t and (m == nil or forced.t >= m.t) then
		m = forced
	end
	ctx.momentAge = if m ~= nil then (pos - m.t) / beatLen else nil
	ctx.momentShape = if m ~= nil then m.shape else nil
end

return table.freeze(RaveRigBeat)
