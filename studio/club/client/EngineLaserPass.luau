--!strict
-- One laser engine frame on a venue's built lasers (brief 51 item 92, brief 55 items 5, 8 and 13): the hit test, the latch
-- and the show pass that StadiumRig (the stadium's lasers) and EclipseLasers (ECLIPSE's) both draw with. Pure: no Roblox
-- API runs here. The caller hands in its lasers by emitter id and the three writers over them (LaserFan's castEngine,
-- showEngine and dark, bound to its fan), and routes its fan's cast hook (LaserFan's deps.hit) to hit.
--   EngineLaserPass.new(place, warnLayer) -> Pass
--     place the venue's frame (VenueFrame.Place, the venue hands it in: ECLIPSE's the building frame, the stadium's the
--     site's at its plan's Root.z; nil: no plan, so the hit test reads no clearance and darkens nothing); warnLayer the
--     renderer's ClubWarn, which a dark layer warns through
--   EngineLaserPass.hit(p, from, dir, length)
--     one engine beam's cast heard: the beam is drawn to its first hit, whatever it is. A drawn beam, the lens to its end
--     taken into the plan's terms through the venue's frame (VenueFrame.toPlan), that dips under the crowd clearance
--     (LaserHeadroom.dips by the frame's bounds and the emitter's stage flag) darkens the laser being cast and its mirror
--     partner (the frame's partner) in the latch (LaserLatch) until Out.epoch changes. Outside draw's casts it does
--     nothing
--   EngineLaserPass.draw(p, lasers, frame, writers, colours, dt)
--     the engine's frame on the lasers its emitters name (lasers by emitter id; frame.ids[i] is emitter i's), every cast
--     before any beam shows: each lit beam's layer recorded (LaserLatch.lights), every laser not dark casts
--     (writers.cast, hit hearing each ray); then each laser shows (writers.show) or is dark (writers.dark), and a laser no
--     emitter names is dark. A layer every laser of which that lit it this epoch is dark warns once (its shape, Out.hero
--     or Out.accent, and the venue). frame nil: dark's
--   EngineLaserPass.dark(p, lasers, writers)
--     every laser dark (writers.dark), once per lit spell: nothing while already dark
--   EngineLaserPass.rested(p)
--     the lasers were put back as built by the caller: the next dark writes nothing, the next frame lights them
-- Allocation per frame: none. State: each Pass record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.EngineLaserPass. Mirror of studio/club/client/EngineLaserPass.luau.
-- Tests: studio/club/tests/stadium_render_latch.luau (through StadiumRig) and studio/club/tests/eclipse_lasers.luau
-- (through EclipseLasers), each with a stubbed raycast.
local ClubWarn = require("./ClubWarn")
local LaserEngine = require("./Show/Laser/LaserEngine")
local LaserHeadroom = require("./Show/Laser/LaserHeadroom")
local LaserLatch = require("./LaserLatch")
local LaserNames = require("./Show/Laser/LaserNames")
local RigTypes = require("./RigTypes")
local VenueFrame = require("./VenueFrame")

local LAYERS = LaserEngine.Layers
-- the layers whose all-dark state warns (BeamOut.layer's lit values)
local DARK_LAYERS = table.freeze({ LAYERS.Hero, LAYERS.Accent })

-- the laser engine's frame: its Out, emitter i's id ids[i] (its laser's model name), the track's colour pair, and the
-- venue's layout data the hit test reads (the engine's record's venue, and its layout's emitters, mirror partners by index
-- and clearance bounds)
export type Frame = {
	out: LaserEngine.Out,
	ids: { string },
	pair: LaserNames.ColourPair,
	venue: string,
	emitters: { RigTypes.Emitter },
	partner: { [number]: number },
	bounds: LaserHeadroom.Bounds,
}
-- the writers over a renderer's lasers L in its colours C
export type Writers<L, C> = {
	cast: (laser: L, beams: { LaserEngine.BeamOut }, pair: LaserNames.ColourPair, colours: C, dt: number) -> (),
	show: (laser: L, beams: { LaserEngine.BeamOut }, pair: LaserNames.ColourPair, colours: C) -> (),
	dark: (laser: L) -> (),
}
export type Pass = {
	latch: LaserLatch.Latch,
	-- the frame and emitter index being cast, read by hit; the lens in the plan frame, reused
	casting: Frame?,
	castIndex: number,
	lens: RigTypes.Point,
	place: VenueFrame.Place?,
	-- the frame count each laser was last written at, by emitter id
	written: { [string]: number },
	renders: number,
	lit: boolean,
	warnLayer: ClubWarn.Warner,
}

local EngineLaserPass = {}

function EngineLaserPass.new(place: VenueFrame.Place?, warnLayer: ClubWarn.Warner): Pass
	return {
		latch = LaserLatch.new(),
		casting = nil,
		castIndex = 0,
		lens = { x = 0, y = 0, z = 0 },
		place = place,
		written = {},
		renders = 0,
		lit = false,
		warnLayer = warnLayer,
	}
end

function EngineLaserPass.hit(p: Pass, from: Vector3, dir: Vector3, length: number)
	local frame, i, place = p.casting, p.castIndex, p.place
	if frame == nil or place == nil then
		return
	end
	local lens = p.lens
	lens.x, lens.y, lens.z = VenueFrame.toPlan(place, from.X, from.Y, from.Z)
	local tx, ty, tz =
		VenueFrame.toPlan(place, from.X + dir.X * length, from.Y + dir.Y * length, from.Z + dir.Z * length)
	if LaserHeadroom.dips(frame.bounds, lens, tx, ty, tz, frame.emitters[i].stage) then
		LaserLatch.dip(p.latch, i, frame.partner[i])
	end
end

-- every laser not dark casts its lit beams, each cast heard by hit, with each lit beam's layer recorded first
local function cast<L, C>(p: Pass, lasers: { [string]: L }, frame: Frame, writers: Writers<L, C>, colours: C, dt: number)
	local latch, beams = p.latch, frame.out.beams
	LaserLatch.begin(latch, frame.out, frame.out.epoch)
	p.casting = frame
	for i, id in frame.ids do
		for _, b in beams[i] do
			if b.lit and b.layer ~= LAYERS.None then
				LaserLatch.lights(latch, i, b.layer)
			end
		end
		local laser = lasers[id]
		if laser ~= nil and not LaserLatch.isDark(latch, i) then
			p.castIndex = i
			writers.cast(laser, beams[i], frame.pair, colours, dt)
		end
	end
	p.casting = nil
end

-- a layer every laser of which that lit it this epoch is dark: warned once, with its shape and the venue
local function warnDarkLayers(p: Pass, frame: Frame)
	local out = frame.out
	for _, layer in DARK_LAYERS do
		if LaserLatch.layerDark(p.latch, layer) then
			local shape = if layer == LAYERS.Hero then out.hero else out.accent
			p.warnLayer(
				"every laser that lit a layer went dark under the crowd clearance; the layer stays dark until the "
					.. "next shape",
				if shape ~= nil then shape .. " at " .. frame.venue else frame.venue
			)
		end
	end
end

function EngineLaserPass.dark<L, C>(p: Pass, lasers: { [string]: L }, writers: Writers<L, C>)
	if not p.lit then
		return
	end
	p.lit = false
	for _, laser in lasers do
		writers.dark(laser)
	end
end

function EngineLaserPass.draw<L, C>(
	p: Pass,
	lasers: { [string]: L },
	frame: Frame?,
	writers: Writers<L, C>,
	colours: C,
	dt: number
)
	if frame == nil then
		EngineLaserPass.dark(p, lasers, writers)
		return
	end
	p.lit = true
	p.renders += 1
	cast(p, lasers, frame, writers, colours, dt)
	local renders, written, beams, latch = p.renders, p.written, frame.out.beams, p.latch
	for i, id in frame.ids do
		local laser = lasers[id]
		if laser ~= nil then
			if LaserLatch.isDark(latch, i) then
				writers.dark(laser)
			else
				writers.show(laser, beams[i], frame.pair, colours)
			end
			written[id] = renders
		end
	end
	for id, laser in lasers do
		if written[id] ~= renders then
			writers.dark(laser)
		end
	end
	warnDarkLayers(p, frame)
end

function EngineLaserPass.rested(p: Pass)
	p.lit = false
end

return table.freeze(EngineLaserPass)
