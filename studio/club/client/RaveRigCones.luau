--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"; brief 18 items 39 to 42 and 51, brief 41 item 13): the cones on the bus, for
-- RaveRig on each client: the moving heads' and the pars' levels and colours, the heads' aims, speed, cone opening and
-- the beams' shaft, through ClubRig's rave hook (RaveBus; RaveRig is its only writer, through this module).
--   RaveRigCones.new(warnOnce) -> Cones
--                               -- the bus, and with Kit.ClubLife.Show.Heads on (read once, here) the heads' show core
--                               -- (RaveShow, built from EclipseManifest, Kit and Show/TrackData; a failed build warned
--                               -- through warnOnce and left off) with every logged track's show compiled ahead of the
--                               -- frames, one a frame, off the frame handler. Workspace's EclipseShowNames.Attr.NoData,
--                               -- read once here, withholds one track key from Show/TrackData (EclipseShow.withhold,
--                               -- warned), so a Play check runs it as a listed track with no data
--   RaveRigCones.write(h, ctx, c, params, C, music, track)
--                               -- this frame's cones on the bus, from ctx.state (below); the bus active
--   RaveRigCones.off(h)         -- the bus cleared, so nothing carries over a hand-off
--   h.comfort                   -- the show core's comfort policy; RaveRig writes reduceMotion each frame (the player's)
-- Each head's and par's level and colour (white, or the room's accent where the wash takes it) at its place (its
-- pair's with Kit's Mirror, else its own), and each head's aim into the pit's box: across it by u, along it by v toward
-- its own end (its side; the middle line for a cone on it), on the floor or up at Air of the way to its own height.
-- With VipJoin off the VIP heads keep ClubRig's ledge sweep through its half of each VipPeriod. With Aim off the heads
-- keep ClubRig's own speed and cone opening as well as its aim (but in a moment).
-- A special moment (ClubRave.moment, from its lead before the drop, the heads moving in black; ctx.momentAge and
-- ctx.momentShape): every head, the VIP heads and floods too, aims by the shape at Air of the way up to its own height,
-- moving at the moment's speed share and acceleration, the bus's share of its aim blending back to ClubRig's scan
-- after it. The lap comes from the circle's fastest-turning beam (ClubRave.momentFactor).
-- The heads through the show core: outside a special moment and its ease, the heads' aims, levels and speed share come
-- from the core's BASELINE (RaveShow.fill, its light the levels and white put on the bus first) in place of this
-- module's own head aim. A frame the core gives a reason for (or with no track) keeps this module's cone maths, warned
-- once per reason and track. The heads' sections, levels and moments come from their own State (RaveHeadCues) on the
-- logged track's cue list (RaveShow.cuesOf, made by RaveShow.trackCues from the track's analysis with
-- Kit.ClubLife.Show.Cues); a track with none, and every other fixture, keeps ctx.state (the Kit map).
-- The heads' flashes (bus.headDown, bus.headBoost): on a frame the core fills from the heads' own State, headDown is
-- true while that State is in a drop within ClubRig's own drop flash time (its DropTime, RigCache's dropTime) of the
-- drop's start (a burst inside a drop starts it again), or while its beat flash is on (RaveRig's rule for Rave_Flash on
-- the heads' State: FlashOn seconds from each new flash key), else false; headBoost is the level's FlashBoost while the
-- beat flash alone is on. ClubRig then flashes the heads on them in place of its own drops and RaveRig's beat flashes,
-- its strobes and wash cut keeping the Kit map's. Both nil on every other frame (the flag off, a track with no list, a
-- special moment and its ease, the core's fallback), so ClubRig's own drops and RaveRig's beat flashes flash the heads.
-- State: the heads' beat flash's last key, drop and end (h.headFlash), written here only.
-- State: the handle's show, comfort, warner and the heads' own cue State, written here only (comfort.reduceMotion by
-- RaveRig); the bus is RaveBus's table.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigCones. Mirror of studio/club/client/RaveRigCones.luau in the
-- project folder.
local ClubRave = require("./ClubRave")
local RigCache = require("./RigCache")
local ClubWarn = require("./ClubWarn")
local RaveShow = require("./RaveShow")
local EclipseShow = require("./EclipseShow")
local EclipseShowNames = require("./EclipseShowNames")
local RaveHeadCues = require("./RaveHeadCues")
local RaveRigState = require("./RaveRigState")
local Kit = require("../DalbitShared/Kit")
local Players = game:GetService("Players")

type Cache = RigCache.Cache
type Ctx = RaveRigState.State
type Show = RaveShow.RaveShow<Vector3>

local TURN = 2 * math.pi -- a full turn, in radians
-- the warning of a frame with no track to show
local NO_TRACK = "no track on the club set; RaveRig keeps its own cones"

export type Comfort = { flashMaxRate: number, reduceMotion: boolean }
-- the heads' beat flash: the flash key and drop it last saw, and when its flash ends (RaveRig's clock)
export type HeadFlash = { key: number?, drop: number?, ends: number }
export type Cones = {
	bus: ClubRave.Bus,
	show: Show?,
	comfort: Comfort,
	warnShow: ClubWarn.Warner,
	headCues: RaveHeadCues.HeadCues,
	headFlash: HeadFlash,
}

local RaveRigCones = {}

-- the heads' show core, or nil with one warning
local function startHeads(bus: ClubRave.Bus, warnOnce: RigCache.Warn, warnShow: ClubWarn.Warner): Show?
	local Plan = require("../DalbitShared/Plan")
	local EclipseManifest = require("./EclipseManifest")
	-- a Play check's one track run as if it had no data (EclipseShowNames.Attr.NoData), warned when set
	local tracks, withheld =
		EclipseShow.withhold(require("./Show/TrackData"), workspace:GetAttribute(EclipseShowNames.Attr.NoData))
	if withheld ~= nil then
		warn(withheld)
	end
	local built = RaveShow.new({
		manifest = EclipseManifest.build(Plan, Kit),
		kit = Kit,
		tracks = tracks,
		levels = function(n: number): (number?, boolean)
			return bus.heads[n], bus.headWhite[n] == true
		end,
		point = Vector3.new,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		cues = RaveShow.trackCues(Kit.ClubLife.Show.Cues, warnShow),
		warn = warn,
		forced = function()
			return Players.LocalPlayer:GetAttribute(Kit.ClubLife.Show.ForceScene)
		end,
	})
	if not built.ok then
		warnOnce(built.reason, "the heads keep their own cones, the show core failed (" .. built.reason .. ")")
		return nil
	end
	return built.value
end

-- every logged track's show compiled ahead of the frames, one a frame, off the frame handler
local function warmHeads(show: Show)
	for _, key in show.keys do
		show.warm(key)
		task.wait()
	end
end

function RaveRigCones.new(warnOnce: RigCache.Warn): Cones
	local bus = ClubRave.bus
	local warnShow = ClubWarn.new("RaveShow", warn)
	local show = if Kit.ClubLife.Show.Heads then startHeads(bus, warnOnce, warnShow) else nil
	if show ~= nil then
		task.defer(warmHeads, show)
	end
	return {
		bus = bus,
		show = show,
		comfort = { flashMaxRate = 0, reduceMotion = false },
		warnShow = warnShow,
		headCues = RaveHeadCues.new(),
		headFlash = { key = nil, drop = nil, ends = -math.huge },
	}
end

function RaveRigCones.off(h: Cones)
	local bus = h.bus
	bus.active = false
	bus.accel, bus.blend, bus.headDown, bus.headBoost = nil, nil, nil, nil
	local f = h.headFlash
	f.key, f.drop, f.ends = nil, nil, -math.huge
	table.clear(bus.heads)
	table.clear(bus.aim)
	table.clear(bus.headWhite)
	table.clear(bus.pars)
	table.clear(bus.parWhite)
end

-- each head's aim this frame, from s (RaveRig's State, or the heads' own) at its place k
local function aimHeads(h: Cones, c: Cache, C: ClubRave.Values, ledge: boolean, s: ClubRave.State)
	local bus = h.bus
	local blend = s.momentBlend
	local mid, half, floor = c.pitMid, c.pitHalf, c.pitY
	for _, e in c.heads do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		if blend ~= nil then
			local x, z = ClubRave.momentAim(C, s.momentShape, s.momentAge, e.around / TURN, s.momentLap, half.X, half.Z)
			bus.aim[e.index] = Vector3.new(mid.X + x, floor + C.Air * (e.pos.Y - floor), mid.Z + z)
		elseif not C.Aim or e.vip and ledge then
			bus.aim[e.index] = nil
		else
			local y = if s.coneDown[k] then floor else floor + C.Air * (e.pos.Y - floor)
			bus.aim[e.index] = Vector3.new(mid.X + half.X * s.coneU[k], y, mid.Z + e.side * half.Z * s.coneV[k])
		end
	end
end

-- with Kit.ClubLife.Show.Heads, outside a special moment and its ease: the core's aim, levels and speed for every head
-- on the bus (RaveShow.fill, BASELINE lit by the levels just put there); false when RaveRig keeps its own cone maths
-- this frame (the flag off, a moment running, or the core's reason, warned once per reason and track)
local function headsShown(h: Cones, c: Cache, hs: ClubRave.State, music: AudioPlayer?, track: string?): boolean
	local show = h.show
	if show == nil or hs.momentBlend ~= nil then
		return false
	end
	if music == nil or track == nil then
		h.warnShow(NO_TRACK)
		return false
	end
	h.comfort.flashMaxRate = 1 / c.fastest
	local reason = show.fill(h.bus, track, music.TimePosition, music.TimeLength, h.comfort)
	if reason ~= nil then
		h.warnShow(reason, track)
		return false
	end
	return true
end

-- the heads' State this frame: their own (RaveHeadCues, on the logged track's cue list) under Kit.ClubLife.Show.Heads
-- with a list for the track, else RaveRig's (the Kit cue map's, as every other fixture)
local function headState(
	h: Cones,
	ctx: Ctx,
	params: ClubRave.Params,
	n: number,
	fastest: number,
	factor: number,
	track: string?
): ClubRave.State
	local show = h.show
	local list = if show ~= nil and track ~= nil then show.cuesOf(track) else nil
	if list == nil then
		return ctx.state
	end
	local f = h.headCues.frame
	f.unison, f.n, f.fastest, f.forced, f.factor = ctx.state.unison, n, fastest, ctx.forced, factor
	return RaveHeadCues.frame(h.headCues, list, params, f)
end

-- the heads' own beat flash this frame (RaveRig's rule for Rave_Flash, on the heads' State hs and section sec): the
-- level's FlashBoost for FlashOn seconds from each new flash key, else nil
local function headBeat(
	f: HeadFlash,
	hs: ClubRave.State,
	sec: ClubRave.Section,
	clock: number,
	flashOn: number
): number?
	if hs.flashKey ~= nil and (hs.flashKey ~= f.key or sec.dropAt ~= f.drop) then
		f.ends = clock + flashOn
	end
	f.key, f.drop = hs.flashKey, sec.dropAt
	return if clock < f.ends and hs.L ~= nil then hs.L.FlashBoost else nil
end

-- the heads' own flashes on the bus from their own State hs and beat flash beat: headDown in a drop within ClubRig's
-- drop flash time of its start or with beat on, headBoost beat when the drop's flash is not on
local function headDown(bus: ClubRave.Bus, c: Cache, hs: ClubRave.State, beat: number?)
	local drop = hs.section == ClubRave.DROP and hs.dropAge * hs.beatLen < c.dropTime
	bus.headDown = drop or beat ~= nil
	bus.headBoost = if drop then nil else beat
end

-- the heads' and pars' levels and colours on the bus, from hs (the heads') and state (the pars')
local function levels(h: Cones, c: Cache, C: ClubRave.Values, wash: boolean, hs: ClubRave.State, state: ClubRave.State)
	local bus = h.bus
	for _, e in c.heads do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		bus.heads[e.index] = hs.coneG[k]
		bus.headWhite[e.index] = not (wash and hs.coneAccent[k])
	end
	for _, e in c.pars do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		bus.pars[e.lens] = state.coneG[k]
		bus.parWhite[e.lens] = not (wash and state.coneAccent[k])
	end
end

function RaveRigCones.write(
	h: Cones,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	C: ClubRave.Values,
	music: AudioPlayer?,
	track: string?
)
	local bus, state = h.bus, ctx.state
	bus.headDown, bus.headBoost = nil, nil
	local n = if C.Mirror then c.half else c.count
	ClubRave.cones(state, params, n, c.fastest)
	if c.momentAir ~= C.Air then
		-- the heads' drop to the circle: (1 - Air) of their height over the floor, made again when Air changes
		c.momentAir = C.Air
		for k, head in c.momentHeads do
			head.drop = (1 - C.Air) * c.momentHeights[k]
		end
	end
	local ring = C.MomentRing * math.min(c.pitHalf.X, c.pitHalf.Z)
	local factor = ClubRave.momentFactor(ring, c.momentHeads)
	ClubRave.moment(state, params, n, ctx.momentAge, ctx.momentShape, c.fastest, factor)
	local hs = headState(h, ctx, params, n, c.fastest, factor, track)
	-- the heads' own State (not the Kit map's): their beat flash, followed on every frame
	local own = hs ~= state
	local beat = if own then headBeat(h.headFlash, hs, h.headCues.sec, ctx.clock, c.flashOn) else nil
	local L = state.L
	local fixtures = if L ~= nil and L.fixtures ~= nil then L.fixtures else params.clubFixtures
	local wash = fixtures.Wash == true
	local ledge = not C.VipJoin and workspace:GetServerTimeNow() % c.vipPeriod < c.vipPeriod / 2
	levels(h, c, C, wash, hs, state)
	bus.shaft = C.Shaft
	-- with Aim off the heads keep ClubRig's own speed and cone opening as well as its aim (but in a moment): the bus
	-- carries nil for ClubRig's own
	if C.Aim then
		bus.speed, bus.open, bus.openRange = hs.coneL.Speed, C.Open, C.Open
	else
		bus.speed, bus.open, bus.openRange = nil, nil, nil
	end
	local blend = hs.momentBlend
	if blend ~= nil then
		bus.speed, bus.accel, bus.blend = C.MomentSpeed, math.rad(C.MomentAccel), blend
	else
		bus.accel, bus.blend = nil, nil
	end
	-- the heads' aims: the show core's (its speed, accel and blend over the above) and their own drop flash, else this
	-- module's own aims
	if headsShown(h, c, hs, music, track) then
		if own then
			headDown(bus, c, hs, beat)
		end
	else
		aimHeads(h, c, C, ledge, hs)
	end
	bus.active = true
end

return table.freeze(RaveRigCones)
