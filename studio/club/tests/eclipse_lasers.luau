--!strict
-- Offline test of ECLIPSE's lasers on the laser engine (studio/club/client/EclipseLasers.luau, drawn by EngineLaserPass,
-- framed by StadiumLasers, forced by StadiumLightsCues) on the real Plan and a Kit with ECLIPSE's Booth and Walls sets
-- live, under seoul_mock's instances with a stubbed workspace:Raycast and server clock. The lasers are the test's own
-- models, one per engine emitter, named its id, each lens set on Kit.Building's frame as the Build sets the rig
-- (BuildingFrame.cframe times its construction CFrame), and the stubbed hits read in the plate through that frame. One
-- rule per check:
--   the engine's frame lights the bound lasers, each lit beam drawn to its stubbed first hit and ending there;
--   a drawn beam that dips under the crowd clearance darkens its laser and its mirror partner until the next shape;
--   the STAFF LASERS press (ClubLife's LaserLevel and LaserAt) plays from the next downbeat, not before;
--   LIGHTS LASER SWEEP (ClubLife's LIGHTS cue Sweep and its At) plays the venue's sweep from the next downbeat;
--   ClubRig's Hold writes no laser and casts nothing, so every beam stays as it stands, and the show goes on after it.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/eclipse_lasers.luau kit studio/npc/tests/kit.luau studio/club/client/EclipseLasers.luau studio/club/client/EclipseLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/BeamCast.luau studio/build/BuildingFrame.luau
-- Prints PASS or FAIL per check, INFO lines with what it found, then "DONE ALL PASS"; errors on a failure.
local kitSrc, stubsSrc, eclipseSrc, stopsSrc, stadiumSrc, cuesSrc, fanSrc, systemSrc, castSrc, frameSrc = ...
assert(frameSrc ~= nil, "pass the sources the header lists")
local Mock = require("../../context/tests/seoul_mock")
local BeamLimit = require("../client/BeamLimit")
local BeatMap = require("../client/Show/BeatMap")
local BuildNames = require("../../build/BuildNames")
local ClubLightsNames = require("../client/ClubLightsNames")
local ClubNames = require("../client/ClubNames")
local ClubWarn = require("../client/ClubWarn")
local ConeShape = require("../client/ConeShape")
local EclipseRoom = require("../client/EclipseRoom")
local EngineLaserPass = require("../client/EngineLaserPass")
local FixturePose = require("../client/FixturePose")
local LaserDraw = require("../client/Show/Laser/LaserDraw")
local LaserEngine = require("../client/Show/Laser/LaserEngine")
local LaserForce = require("../client/Show/Laser/LaserForce")
local LaserHost = require("../client/Show/Laser/LaserHost")
local LaserNames = require("../client/Show/Laser/LaserNames")
local LaserScan = require("../client/LaserScan")
local RaveBuses = require("../client/RaveBuses")
local RoomNames = require("../client/Show/RoomNames")
local RoomShow = require("../client/Show/RoomShow")
local RoomTypes = require("../client/Show/RoomTypes")
local ShowTypes = require("../client/Show/ShowTypes")
local StadiumLightsRules = require("../client/StadiumLightsRules")
local StadiumRigNames = require("../client/StadiumRigNames")
local TrackData = require("../client/Show/TrackData")
local VenueColours = require("../client/VenueColours")
local VenueFrame = require("../client/VenueFrame")
local BuildingFrame = require("../../build/BuildingFrame")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local Kit, Plan = require("./KitShim")(kitSrc, stubsSrc)

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

-- ---------------------------------------------------------------- the mock's services, before any module loads
type Conn = { fn: (...any) -> (), live: boolean, Disconnect: (Conn) -> () }
type Signal = { conns: { Conn }, Connect: (Signal, (...any) -> ()) -> Conn, Fire: (Signal, ...any) -> () }
local function signal(): Signal
	local s = { conns = {} } :: any
	function s.Connect(self: Signal, fn: (...any) -> ()): Conn
		local c = { fn = fn, live = true } :: any
		function c.Disconnect(me: Conn)
			me.live = false
		end
		table.insert(self.conns, c)
		return c
	end
	function s.Fire(self: Signal, ...: any)
		for _, c in table.clone(self.conns) do
			if c.live then
				c.fn(...)
			end
		end
	end
	return s
end

local players = Mock.new("Players")
players.Parent = Mock.game
local localPlayer = Mock.new("Player")
players.LocalPlayer = localPlayer
players.PlayerAdded = signal()
rawset(players, "GetPlayers", function(): { any }
	return {}
end)
local replicated = Mock.new("ReplicatedStorage")
replicated.Parent = Mock.game
replicated.ChildAdded = signal()
-- ECLIPSE's Configuration: its entry names none, so the staff's presses land on ClubLife's (VenueAt.configOf)
local config = Mock.new("Configuration")
config.Name = ClubNames.Inst.ClubLife
config.AttributeChanged = signal()
config.Parent = replicated
local function press(name: string, value: any)
	config:SetAttribute(name, value)
	config.AttributeChanged:Fire(name)
end

-- the server clock: song time 0 at T0, so a press's server time and the song's place agree
local T0 = 1000
local serverNow = T0
rawset(Mock.workspace, "GetServerTimeNow", function(): number
	return serverNow
end)
-- every cast counted; hitFn (nil: no hit) answers it
local casts = 0
local hitFn: ((origin: any, dir: any) -> any)? = nil
rawset(Mock.workspace, "Raycast", function(_, origin: any, dir: any, _params: any): any
	casts += 1
	local fn = hitFn
	return if fn ~= nil then fn(origin, dir) else nil
end)

-- ---------------------------------------------------------------- the modules
local modules: { [string]: any } = {
	BeamLimit = BeamLimit,
	ClubLightsNames = ClubLightsNames,
	ClubWarn = ClubWarn,
	ConeShape = ConeShape,
	EngineLaserPass = EngineLaserPass,
	FixturePose = FixturePose,
	LaserScan = LaserScan,
	RaveBuses = RaveBuses,
	StadiumLightsRules = StadiumLightsRules,
	StadiumRigNames = StadiumRigNames,
	VenueColours = VenueColours,
	VenueFrame = VenueFrame,
	["Show/BeatMap"] = BeatMap,
	["Show/Laser/LaserDraw"] = LaserDraw,
	["Show/Laser/LaserEngine"] = LaserEngine,
	["Show/Laser/LaserForce"] = LaserForce,
	["Show/Laser/LaserHost"] = LaserHost,
	["Show/Laser/LaserNames"] = LaserNames,
	["Show/RoomShow"] = RoomShow,
	["Show/RoomTypes"] = RoomTypes,
	["Show/ShowTypes"] = ShowTypes,
	["../DalbitMix/ListenerClock"] = {
		-- the test's clock is the mock workspace's, undelayed (the listener buffer is ListenerClock's own test's)
		now = function(): number
			return Mock.workspace:GetServerTimeNow()
		end,
	},
	["../DalbitShared/BuildNames"] = BuildNames,
	["../DalbitShared/Kit"] = Kit,
	["../DalbitShared/Scope"] = Scope,
}
modules.BeamCast = Mock.load(castSrc, "BeamCast", modules)
modules.LaserSystem = Mock.load(systemSrc, "LaserSystem", modules)
modules.LaserFan = Mock.load(fanSrc, "LaserFan", modules)
modules.EclipseLaserStops = Mock.load(stopsSrc, "EclipseLaserStops", modules)
modules.StadiumLightsCues = Mock.load(cuesSrc, "StadiumLightsCues", modules)
modules.StadiumLasers = Mock.load(stadiumSrc, "StadiumLasers", modules)
local EclipseLasers = Mock.load(eclipseSrc, "EclipseLasers", modules)
local StadiumLightsCues = modules.StadiumLightsCues
local Vec = Mock.load("return Vector3", "Vector3", {})
local CF = Mock.load("return CFrame", "CFrame", {})
-- BuildingFrame under the mock's CFrame (which keeps its turn), for the frame's CFrame
local FrameCF = Mock.load(frameSrc, "BuildingFrame", {})

-- ---------------------------------------------------------------- ECLIPSE live: its room's LaserHost and a track
local names = Kit.LaserRigNames
local entry = table.clone(Kit.ShowVenues.eclipse)
do
	local rig = table.clone(entry.Rig)
	local sets = table.clone(rig.Sets)
	for _, set in { names.Set.Booth, names.Set.Walls } do
		sets[set] = table.clone(sets[set])
		sets[set].Live = true
	end
	rig.Sets = sets
	entry.Rig = rig
end
local live: any = table.clone(Kit)
live.ShowVenues = table.clone(Kit.ShowVenues)
live.ShowVenues.eclipse = entry
local room = EclipseRoom.build(Plan, live, function(message: string)
	print("INFO room: " .. message)
end)
local host = assert(room.laserHost, "live: the room has a LaserHost")
local record = assert(LaserHost.rig(host), "live: the host builds ECLIPSE's record")
local layout = record.layout

local key: string? = nil
do
	local keys: { string } = {}
	for _, list in { Kit.Sound.Playlists[entry.Lists.Club], Kit.Sound.Party[entry.Lists.Hard] } do
		for _, k in list do
			if TrackData[k] ~= nil and table.find(keys, k) == nil then
				table.insert(keys, k)
			end
		end
	end
	table.sort(keys)
	key = keys[1]
end
assert(key ~= nil, "ECLIPSE has a track with an analysis")
local KEY: string = key
local analysis: ShowTypes.TrackAnalysis = TrackData[KEY]
local engine, map = LaserHost.engine(host, KEY, analysis)
assert(engine ~= nil and map ~= nil, KEY .. ": the engine and beat map")
local ENGINE, MAP = engine, map
local function timeAt(beat: number): number
	return assert(BeatMap.timeAt(MAP, beat), "a beat on the track")
end
print(`INFO track {KEY}: {#ENGINE.barStarts} bars, {#layout.emitters} emitters`)

-- ---------------------------------------------------------------- the lasers: one model per emitter, at its lens
local ROOT_Z = Kit.Y0
local R = BuildNames.Rig
local rigModel = Mock.new("Model")
rigModel.Parent = Mock.workspace
local lensOf: { [string]: any } = {}
local beamsOf: { [string]: { [number]: any } } = {}
-- the construction space carried onto Kit.Building's frame (Build/OnFrame's last step)
local ON_FRAME = FrameCF.cframe(Kit.Building, ROOT_Z)
local function placeLens(id: string, x: number, y: number, z: number)
	lensOf[id].CFrame = ON_FRAME * CF.new(x, ROOT_Z + z, -y)
end
for _, e in layout.emitters do
	local model = Mock.new("Model")
	model.Name = e.id
	local lens = Mock.new("Part")
	lens.Name = R.Lens
	lens.Parent = model
	local origin = Mock.new("Attachment")
	origin.Name = R.Origin
	origin.Position = Vec.new(0, 0, 0)
	origin.Parent = lens
	local beams = {}
	for k = 1, e.beams do
		local target = Mock.new("Attachment")
		target.Name = StadiumRigNames.TargetPrefix .. k
		target.Position = Vec.new(k, 10, 0)
		target.Parent = lens
		local beam = Mock.new("Beam")
		beam.Attachment1, beam.Width0, beam.Width1, beam.Enabled = target, 1, 1, false
		beam.Parent = lens
		beams[k] = beam
	end
	model.Parent = rigModel
	lensOf[e.id], beamsOf[e.id] = lens, beams
	placeLens(e.id, e.position.x, e.position.y, e.position.z)
end

-- the test's own values: a still beam's seconds between casts, the song seconds a search moves on by, and the beats after
-- a press a frame looks at
local REFRESH = 0.25
local SCAN = 0.25
local AFTER_PRESS = 0.25
-- Hold's frames, each this many song seconds on, long enough for the engine's shape to change under it
local HOLD_FRAMES, HOLD_STEP = 120, 0.1
local warnings: { string } = {}
local cues = assert(
	StadiumLightsCues.start({
		venueId = entry.Id,
		entry = { Names = { Config = ClubNames.Inst.ClubLife }, Show = { Flash = Kit.ClubLife.Show.Flash } },
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	}),
	"the LIGHTS cues start on ClubLife"
)
local function colour(c: any): ShowTypes.Vec3
	return { x = c.R, y = c.G, z = c.B }
end
local deps = {
	host = host,
	tracks = { [KEY] = analysis },
	values = {
		laserT = Kit.ClubLife.Show.RoomClub.LaserT,
		brightness = Kit.ClubLife.Show.RoomClub.LaserBrightness,
		width = Kit.ClubLife.Show.RoomClub.LaserWidth,
		steps = Kit.Detail.BEAM_FADE_STEPS,
		dim = Kit.Detail.LED_DIM,
		refresh = REFRESH,
		step = 0.1,
	},
	palette = {
		white = colour(Kit.LightColorLed),
		blue = colour(Kit.LightColorBlue),
		accents = {
			[RoomNames.Accent.AccentA] = colour(Kit.LightColorUv),
			[RoomNames.Accent.AccentB] = colour(Kit.ClubLife.Rave.RedLight),
		},
	},
	roles = RaveBuses.new().ROLE,
	place = VenueFrame.place(BuildingFrame, Kit.Building),
	cues = cues,
	warn = function(message: string)
		table.insert(warnings, message)
	end,
}
local l = EclipseLasers.new(deps)
-- the lasers each step draws
local cur = l
local scope = Scope.new()
EclipseLasers.watch(l, scope)
EclipseLasers.bind(l, rigModel)

local DT = 1 / 60
local input = {
	key = KEY,
	pos = 0,
	calm = false,
	roomShow = nil,
	accent = RoomNames.Accent.AccentA,
	wash = nil,
	level = nil,
	dt = DT,
	hold = false,
}
-- one frame at song time pos (the server clock with it)
local function step(pos: number, hold: boolean?)
	serverNow = T0 + pos
	input.pos, input.hold = pos, hold == true
	EclipseLasers.step(cur, input)
end
local function frame(): EngineLaserPass.Frame
	return assert(cur.feed.frame, "the engine's frame")
end
local function anyOn(id: string): boolean
	for _, b in beamsOf[id] do
		if b.Enabled then
			return true
		end
	end
	return false
end
local function allOff(id: string): boolean
	return not anyOn(id)
end
local function litBeams(): number
	local n = 0
	for _, beams in beamsOf do
		for _, b in beams do
			n += if b.Enabled then 1 else 0
		end
	end
	return n
end
local function endOf(id: string, k: number): any
	local lens = lensOf[id]
	return lens.CFrame * beamsOf[id][k].Attachment1.Position
end
local function originOf(id: string): any
	local lens = lensOf[id]
	return lens.CFrame * lens:FindFirstChild(R.Origin).Position
end

-- ---------------------------------------------------------------- a stubbed hit: lit beams end there
local HIT_AT = 20
local NEAR = 1e-3
hitFn = function(origin: any, dir: any): any
	local run = HIT_AT
	return { Position = origin + dir.Unit * run, Normal = dir.Unit, Distance = run, Instance = nil }
end
local startBar = 8
local litPos: number? = nil
for bar = startBar, #ENGINE.barStarts do
	local pos = timeAt(ENGINE.barStarts[bar])
	step(pos)
	if litBeams() > 0 then
		litPos = pos
		break
	end
end
check(litPos ~= nil, "the engine's frame lights the bound lasers")
do
	local ends = litPos ~= nil
	for id, beams in beamsOf do
		for k, b in beams do
			if b.Enabled and math.abs((endOf(id, k) - originOf(id)).Magnitude - HIT_AT) > NEAR then
				ends = false
			end
		end
	end
	check(ends, "every lit beam ends at its stubbed first hit, still lit")
end
hitFn = nil

-- ---------------------------------------------------------------- the dip: a laser and its mirror partner dark
local bounds = frame().bounds
-- a laser with a mirror partner, not a stage one, lighting a beam that runs down with the partner lit, and the song time
-- it does
local A: number?, P: number?, dipPos: number? = nil, nil, nil
do
	local pos = timeAt(ENGINE.barStarts[startBar])
	local last = timeAt(ENGINE.barStarts[#ENGINE.barStarts])
	while pos < last and A == nil do
		step(pos)
		local f = frame()
		for i, e in layout.emitters do
			local j = f.partner[i]
			if A == nil and j ~= nil and not e.stage and anyOn(e.id) and anyOn(layout.emitters[j].id) then
				for _, b in f.out.beams[i] do
					if A == nil and b.lit and b.dz < 0 then
						A, P, dipPos = i, j, pos
					end
				end
			end
		end
		pos += SCAN
	end
end
assert(A ~= nil and P ~= nil and dipPos ~= nil, "ECLIPSE lights a beam running down from a laser with a partner")
local idA, idP = layout.emitters[A].id, layout.emitters[P].id
-- A's lens over the floor's centre, DIP_ABOVE over the clearance plane, as built for a second set of lasers (a rebound lens
-- keeps the origin it was first bound at); a cast from it running down meets a stubbed hit DIP_UNDER under the plane, a
-- short way on, still over the floor, so its drawn beam dips. The test's own heights, against LaserHeadroom's tolerance
local DIP_ABOVE, DIP_UNDER = 0.01, 0.05
EclipseLasers.rest(l)
placeLens(idA, bounds.cx, bounds.cy, bounds.low + DIP_ABOVE)
cur = EclipseLasers.new(deps)
EclipseLasers.bind(cur, rigModel)
local originA = originOf(idA)
-- the pair as the frame lights it, A's casts stopped at once, over the plane
hitFn = function(origin: any, dir: any): any
	if (origin - originA).Magnitude > NEAR then
		return nil
	end
	return { Position = origin + dir.Unit * DIP_ABOVE, Normal = dir.Unit, Distance = DIP_ABOVE, Instance = nil }
end
step(dipPos)
local litA, litP = anyOn(idA), anyOn(idP)
local dipped = false
hitFn = function(origin: any, dir: any): any
	if (origin - originA).Magnitude > NEAR then
		return nil
	end
	local u = dir.Unit
	local px, py, pz = BuildingFrame.worldToPlate(Kit.Building, origin.X, origin.Y, origin.Z)
	local ux, uy, dz = BuildingFrame.worldVectorToPlate(Kit.Building, u.X, u.Y, u.Z)
	if dz >= 0 then
		return nil
	end
	local t = (pz - (bounds.low - DIP_UNDER)) / -dz
	local ex, ey = px + ux * t, py + uy * t
	if ((ex - bounds.cx) / bounds.rx) ^ 2 + ((ey - bounds.cy) / bounds.ry) ^ 2 >= 1 then
		return nil
	end
	dipped = true
	return { Position = origin + u * t, Normal = u, Distance = t, Instance = nil }
end
-- the same frame until the beam casts again (its refresh)
for _ = 1, math.ceil(REFRESH / DT) + 1 do
	if not dipped then
		step(dipPos)
	end
end
local dipEpoch = frame().out.epoch
print(`INFO dip: laser {idA} (partner {idP}) at {string.format("%.2f", dipPos)}, lit {litA} {litP}, dipped {dipped}`)
check(
	litA and litP and dipped and allOff(idA) and allOff(idP),
	"a drawn beam under the crowd clearance darkens its laser and its lit mirror partner"
)
hitFn = nil
do
	local held, heldFrames = dipped, 0
	local pos = dipPos + DT
	local relit = false
	local last = timeAt(ENGINE.barStarts[#ENGINE.barStarts])
	while pos < last and not relit do
		step(pos)
		if frame().out.epoch == dipEpoch then
			held = held and allOff(idA) and allOff(idP)
			heldFrames += 1
		elseif anyOn(idA) then
			relit = true
		end
		pos += SCAN
	end
	check(held and heldFrames > 0, `the pair stays dark with no hit until the shape changes ({heldFrames} frames)`)
	check(relit, "a later shape lights the laser again")
end
-- A back at its own lens, and the first lasers again
EclipseLasers.rest(cur)
placeLens(idA, layout.emitters[A].position.x, layout.emitters[A].position.y, layout.emitters[A].position.z)
cur = l

-- ---------------------------------------------------------------- the staff's presses, each from the next downbeat
local FORCE = ClubLightsNames.Player.LaserForce
local Attr = ClubLightsNames.Attr
-- a press at half past the second beat of bar b, and the next downbeat
local function pressAt(bar: number): (number, number)
	return ENGINE.barStarts[bar] + 1.5, ENGINE.barStarts[bar + 1]
end
local function forceAround(downbeat: number, pressBeat: number): (any, any, any)
	step(timeAt(pressBeat + AFTER_PRESS))
	local after = localPlayer:GetAttribute(FORCE)
	step(timeAt(downbeat) - DT)
	local before = localPlayer:GetAttribute(FORCE)
	step(timeAt(downbeat) + DT)
	return after, before, localPlayer:GetAttribute(FORCE)
end
local levelBar = startBar + 8
local level = ClubLightsNames.Laser.Level.Group
do
	local pressBeat, downbeat = pressAt(levelBar)
	press(Attr.LaserLevel, level)
	press(Attr.LaserAt, T0 + timeAt(pressBeat))
	local after, before, on = forceAround(downbeat, pressBeat)
	print(`INFO STAFF LASERS {level}: {tostring(after)}, {tostring(before)}, {tostring(on)}`)
	check(after == nil and before == nil, "a STAFF LASERS press plays nothing before the next downbeat")
	check(on == level, "a STAFF LASERS press plays its level from the next downbeat")
end
local sweepBar = levelBar + 16
do
	local pressBeat, downbeat = pressAt(sweepBar)
	press(Attr.Kind, ClubLightsNames.Kind.Sweep)
	press(Attr.At, T0 + timeAt(pressBeat))
	local after, before, on = forceAround(downbeat, pressBeat)
	local out = frame().out
	print(`INFO LASER SWEEP: {tostring(after)}, {tostring(before)}, {tostring(on)}, hero {tostring(out.hero)}`)
	check(after == nil and before == nil, "LASER SWEEP plays nothing before the next downbeat")
	check(
		on == LaserNames.Level.Venue and out.hero == LaserNames.Shape.Sweep,
		"LASER SWEEP plays the venue's sweep from the next downbeat"
	)
end

-- ---------------------------------------------------------------- Hold: every beam as it stands
local function snapshot(): { [any]: { any } }
	local out = {}
	for _, beams in beamsOf do
		for _, b in beams do
			out[b] = { b.Enabled, b.Attachment1.Position, b.Transparency, b.Color, b.Width0 }
		end
	end
	return out
end
local function same(a: { [any]: { any } }, b: { [any]: { any } }): boolean
	for beam, v in a do
		local w = b[beam]
		for i = 1, 5 do
			if v[i] ~= w[i] then
				return false
			end
		end
	end
	return true
end
do
	hitFn = function(origin: any, dir: any): any
		return { Position = origin + dir.Unit * HIT_AT, Normal = dir.Unit, Distance = HIT_AT, Instance = nil }
	end
	local holdBar = sweepBar + 16
	local pos = timeAt(ENGINE.barStarts[holdBar])
	step(pos)
	local lit = litBeams()
	local before, castsBefore = snapshot(), casts
	local epoch = frame().out.epoch
	for f = 1, HOLD_FRAMES do
		step(pos + f * HOLD_STEP, true)
	end
	local moved = frame().out.epoch ~= epoch
	check(lit > 0 and same(before, snapshot()), `Hold writes no laser: every beam as it stands ({lit} lit)`)
	check(casts == castsBefore, "Hold casts nothing")
	step(pos + (HOLD_FRAMES + 1) * HOLD_STEP)
	check(moved and (casts > castsBefore or not same(before, snapshot())), "the show goes on after Hold")
	hitFn = nil
end

EclipseLasers.rest(l)
StadiumLightsCues.stop(cues)
scope:clean()
for _, message in warnings do
	print("INFO warning: " .. message)
end
if failures > 0 then
	error(`{failures} check(s) failed`)
end
print("DONE ALL PASS")
