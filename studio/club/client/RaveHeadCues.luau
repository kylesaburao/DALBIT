--!strict
-- The heads' own sections under Kit.ClubLife.Show.Heads (brief 41 answer 9): the heads take their drops, breaks and
-- bursts from the track's logged analysis (Show/TrackData through its cue list) while the pars, lasers, halo, haze and
-- strobes keep the Kit cue map. RaveRig runs this second State beside its own: the same rules (ClubRave.section, frame,
-- cones and moment), fed the heads' cue list, so the cone levels BASELINE's light reads, conePeak, the drop's GapBeats
-- dark and the all-cone hit, and the special moments' peak-drop triggers all follow the heads' list. Pure Luau, no
-- Roblox API: every value is passed in.
--   RaveHeadCues.new() -> HeadCues
--     a fresh section, State, moment list and frame record h.frame, which the caller refills each frame
--   RaveHeadCues.frame(h, cues, params, frame) -> ClubRave.State
--     the heads' State this frame: its section from cues at frame.pos, ClubRave.frame on it (no lasers' section of its
--     own: the cones read the laser looks from this State's level and phrase), the cones over frame.n places, and the
--     special moment: the latest of cues' moments (ClubRave.moments, made again when the list or the event mode
--     changes) and frame.forced (RaveRig's MomentForce moment), by RaveRig's rule, within its lead before the drop.
--     frame.unison is copied in (RaveRig sets it on its own State from LASER SWEEP). Returns h.state.
-- Test: studio/club/tests/show/rave_head_cues.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveHeadCues. Mirror of studio/club/client/RaveHeadCues.luau.
local ClubRave = require("./ClubRave")

type Cue = ClubRave.Cue
type State = ClubRave.State
type Params = ClubRave.Params
type Moment = ClubRave.Moment
type Section = ClubRave.Section

export type HeadCues = {
	state: State,
	sec: Section,
	frame: Frame,
	cues: { Cue }?,
	event: boolean?,
	moments: { Moment },
}

-- this frame's values beside the rave's params, from RaveRig's own frame (h.frame, which it refills): the level, the
-- beat grid, the song time, the swell's breath, the phrase bases, LASER SWEEP's unison, the cones' place count, the
-- flash cap's least gap, the forced moment and the moment's lap factor
export type Frame = {
	level: string,
	b: number,
	beatLen: number,
	pos: number,
	breath: number,
	base: number,
	phraseBase: number,
	unison: boolean?,
	n: number,
	fastest: number,
	forced: Moment?,
	factor: number,
}

local RaveHeadCues = {}

-- a fresh section, State, moment list and frame record (the frame's values here are never read: the caller fills
-- the record before each frame)
function RaveHeadCues.new(): HeadCues
	local frame: Frame = {
		level = ClubRave.NORMAL,
		b = 0,
		beatLen = 1,
		pos = 0,
		breath = 0,
		base = 0,
		phraseBase = 0,
		n = 0,
		fastest = 1,
		factor = 1,
	}
	return { state = {}, sec = ClubRave.newSection(), frame = frame, cues = nil, event = nil, moments = {} }
end

-- the moment now or within its lead: the latest of the list's and the forced one, and the beats into it
local function momentNow(h: HeadCues, P: Params, f: Frame): (number?, string?)
	local lead = ClubRave.momentLead(P.cones) * f.beatLen
	local m = ClubRave.momentAt(h.moments, f.pos + lead)
	local forced = f.forced
	if forced ~= nil and f.pos + lead >= forced.t and (m == nil or forced.t >= m.t) then
		m = forced
	end
	if m == nil then
		return nil, nil
	end
	return (f.pos - m.t) / f.beatLen, m.shape
end

function RaveHeadCues.frame(h: HeadCues, cues: { Cue }, P: Params, f: Frame): State
	local C = P.cones
	local event = f.level == ClubRave.EVENT
	if cues ~= h.cues or event ~= h.event then
		h.cues, h.event = cues, event
		h.moments = ClubRave.moments(cues, event, C, (C.MomentPhrases * P.PhraseBeats + C.MomentEaseBeats) * f.beatLen)
	end
	ClubRave.section(h.sec, cues, f.pos, f.beatLen, P.RampBeats)
	local s = h.state
	s.unison = f.unison
	ClubRave.frame(s, P, f.level, f.b, f.beatLen, h.sec, f.breath, f.base, f.phraseBase, nil)
	ClubRave.cones(s, P, f.n, f.fastest)
	local age, shape = momentNow(h, P, f)
	ClubRave.moment(s, P, f.n, age, shape, f.fastest, f.factor)
	return s
end

return table.freeze(RaveHeadCues)
