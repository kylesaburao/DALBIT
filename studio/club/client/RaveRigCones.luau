--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"; brief 18 items 39 to 42 and 51, brief 41 item 13): the cones on the bus, for
-- RaveRig on each client: the moving heads' and the pars' levels and colours, the heads' aims, speed, cone opening and
-- the beams' shaft, through ClubRig's rave hook (RaveBus; RaveRig is its only writer, through this module).
--   RaveRigCones.new(warnOnce, bus, venue?, place) -> Cones
--                               -- the venue's bus (RaveBuses.of its id, which the rig session passes), and with the
--                               -- venue's show session (venue: RaveRigVenue's handle, nil when the venue runs none) the
--                               -- heads' renderer (RaveShow over the session's manifest and Kit view, its scenes the
--                               -- session's; a failed build warned through warnOnce and left off). The session compiles
--                               -- and steps the heads' show (VenueStep: once a frame); h.comfort is the handle's comfort
--                               -- record; the renderer's analyses are the handle's (handle.tracks: a Play check's
--                               -- withheld track left out, RaveRigVenue); its aims on the rig's place (SavedFrame)
--   RaveRigCones.write(h, ctx, c, params, C, music, track, speed?)
--                               -- this frame's cones on the bus, from ctx.state (below); the bus active. speed: the
--                               -- music's PlaybackSpeed while the beat clock is in song time (nil on the onset clock)
--   RaveRigCones.fastest(c, calm, speed?) -> number
--                               -- the cones' flash gap in the beat clock's seconds: RigCache.gap (the per-emitter limit
--                               -- at the venue's rate, the floor's under reduce motion) in song time at speed
--                               -- (ClubMusic.songGap), so the flash grid keeps it in wall time at any tempo
--   RaveRigCones.off(h)         -- the bus cleared, so nothing carries over a hand-off
--   h.comfort                   -- the show core's comfort policy; RigSession writes reduceMotion and flashMaxRate each frame
-- Each head's and par's level and colour (white, or the room's accent where the wash takes it) at its place (its
-- pair's with Kit's Mirror, else its own), and each head's aim into the pit's box (in the box's own axes, so it turns
-- with the Building): across it by u, along it by v toward
-- its own end (its side; the middle line for a cone on it), on the floor or up at Air of the way to its own height.
-- With VipJoin off the VIP heads keep ClubRig's ledge sweep through its half of each VipPeriod. With Aim off the heads
-- keep ClubRig's own speed and cone opening as well as its aim (but in a moment).
-- A special moment (ClubRave.moment, from its lead before the drop, the heads moving in black; ctx.momentAge and
-- ctx.momentShape): every head, the VIP heads and floods too, aims by the shape at Air of the way up to its own height,
-- moving at the moment's speed share and acceleration, the bus's share of its aim blending back to ClubRig's scan
-- after it. The lap comes from the circle's fastest-turning beam (ClubRave.momentFactor).
-- The heads through the show core: outside a special moment and its ease, the heads' aims, levels and speed share come
-- from the core's BASELINE (RaveShow.fill of the venue session's frame, VenueStep.frame: the session steps there, its
-- light the levels and white put on the bus first) in place of this module's own head aim; with the venue's pattern slot
-- (the venue handle's coord, brief 85) the session frame's heads go through the slot first (CoordVenue.headsFrame: a
-- heads plan's look aims) and each lit head's level and colour role then the slot's Heads layer's (CoordVenue.busHeads);
-- over a special moment the slot holds the heads through the moment's lead and a stage the heads lead
-- (CoordVenue.overMoment: RISER's black beat and BURST's hit), the moment from the next stage. A frame
-- the core gives a reason for (or with no track) keeps this module's cone maths, warned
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
-- The pattern slot's hold (bus.slotHeads, set by the rig session's resolve while the slot's Heads layer plays): on a
-- frame the core fills, headDown and headBoost stay nil while it is set (the slot's frame is the heads' one drop clock,
-- brief 85 item 24); on a frame this module keeps its own cone maths, it clears slotHeads, so ClubRig doesn't pass
-- this module's aims through as the slot's.
-- State: the heads' beat flash's last key, drop and end (h.headFlash), written here only.
-- State: the handle's show, comfort, warner and the heads' own cue State, written here only (the comfort's fields by
-- RigSession); the bus is the one the rig session passes (its venue's).
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigCones. Mirror of studio/club/client/RaveRigCones.luau in the
-- project folder.
local ClubRave = require("./ClubRave")
local ClubMusic = require("./ClubMusic")
local RigCache = require("./RigCache")
local ClubWarn = require("./ClubWarn")
local RaveShow = require("./RaveShow")
local RaveHeadCues = require("./RaveHeadCues")
local RaveRigState = require("./RaveRigState")
local RaveRigVenue = require("./RaveRigVenue")
local VenueStep = require("./VenueStep")
local SavedFrame = require("./SavedFrame")
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local Kit = require("../DalbitShared/Kit")
-- the pattern slot's glue (brief 85), loaded only with Kit.ShowCoord.Pattern.Enabled on (its lamps' rules,
-- CoordVenueLamps, load either way: the renderers read them)
local CoordVenue = if Kit.ShowCoord.Pattern.Enabled then require("./CoordVenue") else nil
type CoordHandle = typeof(require("./CoordVenue").NoHandle)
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
	stepper: VenueStep.Stepper?,
	-- the venue's pattern slot (brief 85; nil: off), whose heads' levels go on the bus after the core's
	coord: CoordHandle,
	comfort: Comfort,
	warnShow: ClubWarn.Warner,
	headCues: RaveHeadCues.HeadCues,
	headFlash: HeadFlash,
}

local RaveRigCones = {}

-- the heads' renderer over the venue session, its aim points carried onto the rig's place (SavedFrame), or nil with
-- one warning
local function startHeads(
	venue: RaveRigVenue.Handle,
	bus: ClubRave.Bus,
	warnOnce: RigCache.Warn,
	warnShow: ClubWarn.Warner,
	place: SavedFrame.Place
): Show?
	local built = RaveShow.new({
		manifest = venue.manifest,
		kit = venue.kit,
		tracks = venue.tracks,
		levels = function(n: number): (number?, boolean)
			return bus.heads[n], bus.headWhite[n] == true
		end,
		point = SavedFrame.pointOf(place, Kit.Y0, BuildingFrame.isIdentity(place.frame), Vector3.new),
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		cues = RaveShow.trackCues(Kit.ClubLife.Show.Cues, warnShow),
		warn = warn,
		forced = function()
			return Players.LocalPlayer:GetAttribute(Kit.ClubLife.Show.ForceScene)
		end,
		scenes = venue.session,
	})
	if not built.ok then
		warnOnce(built.reason, "the heads keep their own cones, the show core failed (" .. built.reason .. ")")
		return nil
	end
	return built.value
end

function RaveRigCones.new(
	warnOnce: RigCache.Warn,
	bus: ClubRave.Bus,
	venue: RaveRigVenue.Handle?,
	place: SavedFrame.Place
): Cones
	local warnShow = ClubWarn.new("RaveShow", warn)
	local show = if venue ~= nil then startHeads(venue, bus, warnOnce, warnShow, place) else nil
	return {
		bus = bus,
		show = show,
		stepper = if venue ~= nil then venue.stepper else nil,
		coord = if venue ~= nil then venue.coord else nil,
		comfort = if venue ~= nil then venue.comfort else { flashMaxRate = 0, reduceMotion = false },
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
	table.clear(bus.headRole)
	table.clear(bus.pars)
	table.clear(bus.parWhite)
end

-- the pit's box's own X and Z axes (a CFrame's local axes; the box turns with the Building, its Y stays world up)
local BOX_X, BOX_Z = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)

-- the world point at height y offset x along ax and z along az (the box's world axes) from mid, the box's centre
local function onPit(mid: Vector3, ax: Vector3, az: Vector3, x: number, z: number, y: number): Vector3
	return Vector3.new(mid.X + ax.X * x + az.X * z, y, mid.Z + ax.Z * x + az.Z * z)
end

-- each head's aim this frame, from s (RaveRig's State, or the heads' own) at its place k: offsets across and along the
-- pit's box in the box's own axes, at a world height
local function aimHeads(h: Cones, c: Cache, C: ClubRave.Values, ledge: boolean, s: ClubRave.State)
	local bus = h.bus
	local blend = s.momentBlend
	local half, floor = c.pitHalf, c.pitY
	local mid, ax, az = c.pitBox.Position, c.pitBox:VectorToWorldSpace(BOX_X), c.pitBox:VectorToWorldSpace(BOX_Z)
	for _, e in c.heads do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		if blend ~= nil then
			local x, z = ClubRave.momentAim(C, s.momentShape, s.momentAge, e.around / TURN, s.momentLap, half.X, half.Z)
			bus.aim[e.index] = onPit(mid, ax, az, x, z, floor + C.Air * (e.pos.Y - floor))
		elseif not C.Aim or e.vip and ledge then
			bus.aim[e.index] = nil
		else
			local y = if s.coneDown[k] then floor else floor + C.Air * (e.pos.Y - floor)
			bus.aim[e.index] = onPit(mid, ax, az, half.X * s.coneU[k], e.side * half.Z * s.coneV[k], y)
		end
	end
end

-- with Kit.ClubLife.Show.Heads, outside a special moment and its ease (or over one where the pattern slot holds the
-- heads: CoordVenue.overMoment): the core's aim, levels and speed for every head on the bus (RaveShow.fill, BASELINE lit
-- by the levels just put there); false when RaveRig keeps its own cone maths this frame (the flag off, a moment running,
-- or the core's reason, warned once per reason and track)
local function headsShown(h: Cones, hs: ClubRave.State, music: AudioPlayer?, track: string?): boolean
	local show, slot = h.show, h.coord
	local slotHolds = CoordVenue ~= nil
		and slot ~= nil
		and CoordVenue.overMoment(slot, hs.momentOn == true, hs.momentAge or 0)
	if show == nil or (hs.momentBlend ~= nil and not slotHolds) then
		return false
	end
	if music == nil or track == nil then
		h.warnShow(NO_TRACK)
		return false
	end
	local stepper = h.stepper
	if stepper == nil then
		return false
	end
	local coord = h.coord
	local frame = VenueStep.frame(stepper)
	local shown = if CoordVenue ~= nil and coord ~= nil then CoordVenue.headsFrame(coord, frame) else frame
	local reason = show.fill(h.bus, shown, music.TimePosition, h.comfort)
	if reason ~= nil then
		h.warnShow(reason, track)
		return false
	end
	if CoordVenue ~= nil and coord ~= nil then
		CoordVenue.busHeads(coord, h.bus.heads, h.bus.headRole)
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

function RaveRigCones.fastest(c: Cache, calm: boolean, speed: number?): number
	return ClubMusic.songGap(RigCache.gap(c, calm), speed)
end

function RaveRigCones.write(
	h: Cones,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	C: ClubRave.Values,
	music: AudioPlayer?,
	track: string?,
	speed: number?
)
	local bus, state = h.bus, ctx.state
	bus.headDown, bus.headBoost = nil, nil
	-- the slot's colour roles are this frame's only (CoordVenue.busHeads writes them while it holds the heads)
	table.clear(bus.headRole)
	local n = if C.Mirror then c.half else c.count
	local fastest = RaveRigCones.fastest(c, h.comfort.reduceMotion, speed)
	ClubRave.cones(state, params, n, fastest)
	if c.momentAir ~= C.Air then
		-- the heads' drop to the circle: (1 - Air) of their height over the floor, made again when Air changes
		c.momentAir = C.Air
		for k, head in c.momentHeads do
			head.drop = (1 - C.Air) * c.momentHeights[k]
		end
	end
	local ring = C.MomentRing * math.min(c.pitHalf.X, c.pitHalf.Z)
	local factor = ClubRave.momentFactor(ring, c.momentHeads)
	ClubRave.moment(state, params, n, ctx.momentAge, ctx.momentShape, fastest, factor)
	local hs = headState(h, ctx, params, n, fastest, factor, track)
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
	if headsShown(h, hs, music, track) then
		-- while the slot holds the heads its frame is their one drop clock (brief 85 item 24): no flash of their own
		if own and bus.slotHeads ~= true then
			headDown(bus, c, hs, beat)
		end
	else
		-- this module's own cones hold the heads this frame, so the slot doesn't (ClubRig eases and flashes them)
		bus.slotHeads = nil
		aimHeads(h, c, C, ledge, hs)
	end
	bus.active = true
end

return table.freeze(RaveRigCones)
