--!strict
-- The stadium's lasers on a BASELINE phrase (brief 46 item 51): ECLIPSE's look for the level as room laser frames, so
-- StadiumRig writes them on the venue's own fan, limits and colours as it does the room's (LaserFan.write, VenueColours.ray).
-- At Rave and Event: ClubRave.lasers and ClubRave.beam, as LaserAims.write runs them, each projector's side its unit (side
-- -1 mirrors, so a mirror pair moves together). At Club, where ECLIPSE's lasers are ClubRig's: the club sweep (ClubSweep) on every ray in the accent, lit
-- only through a burst, read from the heads' section as a drop's first DROP_TIME seconds or the CueLead before one; a ray's
-- x of 1 is the fan's half and the sweep (LaserAims.writeRoom's span), its y the tilt's share. Pure Luau, no Roblox API.
--   StadiumBaseLasers.new(deps) -> Base
--     deps.params      the rave's values (ClubRave.params)
--     deps.projectors  the room's laser projectors (nil: warned on the first BASELINE frame, the lasers stay dark)
--     deps.values      Values, in one unit for the fan and sweep and seconds for the rest
--     deps.warn        Roblox's warn
--   StadiumBaseLasers.step(b, state, baseline, roomWaits, dark, pos, dt) -> { RoomTypes.LaserFrame }?
--     this frame's frames, nil while nothing shows. state the heads' State (VenueHeadLevels.state; nil: reduce motion, no
--     track or no grid), baseline whether the frame has no room row, roomWaits whether the room has laser frames to show,
--     dark a staff dark cue, pos the song time (the Club sweep's clock). No state or dark takes the lasers dark at once.
--     Else the ease (the Club fan's rule, ClubRigLook's: up over flashGap, down over fade, and over flashGap while the
--     room's frames wait, whose own fade starts from dark) follows whether the look is on, and scales every ray's intensity
--     through ClubSweep.ease. The caller shows these frames in place of the room's until the ease reaches 0.
--   StadiumBaseLasers.clear(b)
--     the ease back to 0 (the rig at rest)
-- The frames and rays are this record's own, refilled. Allocation per frame: none. State: each record's own; the module
-- holds none. Test: studio/club/tests/stadium_render_lasers.luau. ModuleScript at ReplicatedStorage.DalbitClub.StadiumBaseLasers.
-- Mirror of studio/club/client/StadiumBaseLasers.luau.
local ClubRave = require("./ClubRave")
local ClubSweep = require("./ClubSweep")
local ClubWarn = require("./ClubWarn")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")

local MODULE = "StadiumBaseLasers"
local FULL = 1 -- a frame's width scale and brightness, as built; the ease's top and the level's whole share
local NO_PROJECTORS = "the room has no laser projectors; the lasers stay dark on BASELINE"
local ACCENT: RoomTypes.ColourRole = RoomNames.ColourRole.Accent
local BASE: RoomTypes.ColourRole = RoomNames.ColourRole.Base
-- the projector side that mirrors, and ClubRave.beam's plain and mirroring units
local SIDE_MIRROR = -1
local UNIT_PLAIN, UNIT_MIRROR = 1, 2

-- flashGap and fade the ease's seconds; fan, sweep, span (the fan's half and the level's sweep), period and tiltPeriod the
-- club sweep; spreadMin the sweep's share of the fan at no energy; dropTime and lead a burst's seconds after and before a drop
export type Values = {
	flashGap: number,
	fade: number,
	fan: number,
	sweep: number,
	span: number,
	period: number,
	tiltPeriod: number,
	spreadMin: number,
	dropTime: number,
	lead: number,
}
export type Deps = {
	params: ClubRave.Params,
	projectors: { RoomTypes.Projector }?,
	values: Values,
	warn: (message: string) -> (),
}
export type Base = {
	params: ClubRave.Params,
	values: Values,
	frames: { RoomTypes.LaserFrame },
	-- each frame's ClubRave.beam unit, from its projector's side
	units: { number },
	-- the most rays a projector has: the unit ClubRave.lasers fills
	most: number,
	-- the lasers' own State, so the heads' never takes their arrays
	own: ClubRave.State,
	ease: number,
	warnOnce: ClubWarn.Warner,
}

local StadiumBaseLasers = {}

function StadiumBaseLasers.new(deps: Deps): Base
	local frames: { RoomTypes.LaserFrame } = {}
	local units: { number } = {}
	local most = 0
	for _, p in (if deps.projectors ~= nil then deps.projectors else {}) :: { RoomTypes.Projector } do
		local rays: { RoomTypes.LaserRay } = {}
		for k = 1, p.rayCount do
			rays[k] = { x = 0, y = 0, intensity = 0, role = BASE, valid = true }
		end
		table.insert(frames, { projectorId = p.id, rays = rays, width = FULL, brightness = FULL })
		table.insert(units, if p.side == SIDE_MIRROR then UNIT_MIRROR else UNIT_PLAIN)
		most = math.max(most, p.rayCount)
	end
	return {
		params = deps.params,
		values = deps.values,
		frames = frames,
		units = units,
		most = most,
		own = {},
		ease = 0,
		warnOnce = ClubWarn.new(MODULE, deps.warn),
	}
end

function StadiumBaseLasers.clear(b: Base)
	b.ease = 0
end

-- a burst at Club: a drop's first dropTime seconds, or the lead before one
local function bursting(s: ClubRave.State, v: Values): boolean
	return (s.section == ClubRave.DROP and s.dropAge * s.beatLen < v.dropTime) or s.beatsToDrop * s.beatLen < v.lead
end

-- every ray from ClubRave's lasers on the heads' clock and section, at level share
local function fillRave(b: Base, s: ClubRave.State, share: number)
	local own = b.own
	own.L, own.b, own.phrase, own.dir, own.allRed = s.L, s.b, s.phrase, s.dir, s.allRed
	own.lsection, own.ldropAge, own.lbuildProgress, own.lpeak = s.lsection, s.ldropAge, s.lbuildProgress, s.lpeak
	ClubRave.lasers(own, b.params, b.most)
	for i, f in b.frames do
		local rays = f.rays
		local n = #rays
		for k = 1, n do
			local g, yaw, tilt, accented = ClubRave.beam(own, b.units[i], k, n)
			local ray = rays[k]
			ray.x, ray.y, ray.intensity = yaw, tilt, g * share
			ray.role = if accented then ACCENT else BASE
		end
	end
end

-- every ray on the club sweep at song time pos, at level share
local function fillClub(b: Base, s: ClubRave.State, share: number, pos: number)
	local v = b.values
	local swing = ClubSweep.swing(v.sweep, pos, v.period)
	local y = ClubSweep.tilt(0, FULL, pos, v.tiltPeriod)
	local spread = v.spreadMin + (FULL - v.spreadMin) * s.swell
	for _, f in b.frames do
		local rays = f.rays
		local n = #rays
		for k = 1, n do
			local ray = rays[k]
			ray.x, ray.y, ray.intensity = ClubSweep.yaw(v.fan, spread, swing, k, n) / v.span, y, share
			ray.role = ACCENT
		end
	end
end

function StadiumBaseLasers.step(
	b: Base,
	state: ClubRave.State?,
	baseline: boolean,
	roomWaits: boolean,
	dark: boolean,
	pos: number,
	dt: number
): { RoomTypes.LaserFrame }?
	if state == nil or dark then
		b.ease = 0
		return nil
	end
	if #b.frames == 0 then
		if baseline then
			b.warnOnce(NO_PROJECTORS)
		end
		return nil
	end
	local v = b.values
	local club = state.L == nil
	local on = baseline and (not club or bursting(state, v))
	local seconds = if on or roomWaits then v.flashGap else v.fade
	b.ease += math.clamp((if on then FULL else 0) - b.ease, -dt / seconds, dt / seconds)
	if b.ease <= 0 then
		return nil
	end
	local share = ClubSweep.ease(FULL, b.ease)
	if club then
		fillClub(b, state, share, pos)
	else
		fillRave(b, state, share)
	end
	return b.frames
end

return table.freeze(StadiumBaseLasers)
