--!strict
-- CoordHarnessEclipseWorld: the offline flags-on harness's ECLIPSE world (brief 85 round 2; the verification review's
-- "Structural"), for the coord_harness_eclipse suites. Not a suite. It runs ECLIPSE's real client scripts, RaveRig.client
-- (RigSession over RigClub, RaveRigCones, CoordVenue, the laser engine's EclipseLasers) and the Build's
-- ClubRig.client template (the ClubRig* parts and LandingRig), in RaveMock's fake world, with Kit loaded with both
-- pattern-slot flags on (Kit.ShowCoord.Pattern.Enabled and Landing.Enabled) and ECLIPSE's laser engine live (the repo's
-- Kit.ShowVenues), never by editing Kit.luau.
--   CoordHarnessEclipseWorld.new(...) -> Harness
--     ... the suite's sources: RaveSuite's (rave.sh's order: Plan, Kit, ClubRig, ClubRig again as RaveSuite's base, RaveRig,
--     RaveSuite.RAVE_PARTS, RaveSuite.CLUB_PARTS), then one per EXTRAS entry, in that order
--   CoordHarnessEclipseWorld.world(h, opts) -> World    one world on opts.track, REDUCE MOTION opts.calm, its scripts run
--   CoordHarnessEclipseWorld.EXTRAS    the extra modules' paths under DalbitClub, in the sources' order
-- The fake's frames turn (RaveRoblox's CFrame given a turn in this process; "turning frames" below): each head's lens
-- rests turned so its light's face (Kit.Light.ClubHead.Face) points straight down, its pose (ClubRigHeads' BulkMoveTo,
-- which moves the parts here) turns it, so its beams and landing spot follow the head.
-- What RaveMock's world gives that this replaces, after RaveMock.world and before any script runs:
--   - its Kit (the laser engine off, the room's families off) by the repo's Kit with the two flags on, on Kit.Site (the
--     frame RaveMock lays every world out in: unturned, so its no-turn CFrames are exact);
--   - its erroring EclipseLasers, RigStadiumSetup and StadiumLightsCues by their real sources, and the modules the engine
--     and the pattern slot add (EXTRAS from source, PURE preloaded);
--   - its test cue map by the one the server publishes for the track (VenueConfig.tracks: CueMap and Tempo);
--   - its toy ClubRig tuning by the Build's (ZonesClub's CLUB_RIG_TUNING, mirrored here name by name from Kit: the Build
--     module can't load offline);
--   - its toy rig (2 strobes, 2 sweep lasers, 3 pars) by ECLIPSE's fixtures: the 12 heads at the manifest's tilt axes
--     (EclipseManifest, named by bindingKey), Plan's 6 halo strobes (Strobe_n: outer ring then inner) and 4 pars (Par_n,
--     Plan.WASH_PARS), the 12 engine lasers (one model per engine emitter, named its id, under EngineLasers, each beam
--     a Beam from Origin to TargetPrefix .. k), the DJ front light;
--   - FindFirstChild with recursive search (EclipseLasers finds its lasers so), turning CFrames (new, Angles, lookAt)
--     and Vector3.FromNormalId by face, and a BulkMoveTo that moves its parts.
-- Every source module (RaveSuite's parts and EXTRAS) runs in one environment per module over RaveMock.envFor, its
-- string requires answered from the fake tree as RaveMock's are. Taps (for traces and the heads' lag, never a verdict on
-- the layer's frame): World.taps.fixtures, ClubRig's Fixtures record (its heads' rendered pan and tilt, phi and theta,
-- the values its BulkMoveTo poses carry); World.taps.planned[n], CoordVenueHeads' planned pan and tilt of head n on the
-- last frame it drove it, with its frame number.
local BeatMap = require("../../client/Show/BeatMap")
local BeamLimit = require("../../client/BeamLimit")
local ClubBeat = require("../../client/ClubBeat")
local ConeShape = require("../../client/ConeShape")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local CoordVenueHeads = require("../../client/CoordVenueHeads")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local CoordVenueSites = require("../../client/CoordVenueSites")
local CueMaps = require("../../client/CueMaps")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShowNames = require("../../client/EclipseShowNames")
local EngineLaserPass = require("../../client/EngineLaserPass")
local FixturePose = require("../../client/FixturePose")
local LandingLights = require("../../client/Show/Coord/LandingLights")
local LaserCoordOverlap = require("../../client/Show/Laser/LaserCoordOverlap")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserForce = require("../../client/Show/Laser/LaserForce")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserScan = require("../../client/LaserScan")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local RaveMock = require("../RaveMock")
local RaveRoblox = require("../RaveRoblox")
local RaveSuite = require("../RaveSuite")
local RigTypes = require("../../client/RigTypes")
local RingRipple = require("../../client/RingRipple")
local RoomLed = require("../../client/RoomLed")
local SeoulRoom = require("../../client/SeoulRoom")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local StadiumHaze = require("../../client/StadiumHaze")
local StadiumLedPatterns = require("../../client/StadiumLedPatterns")
local StadiumLedSeams = require("../../client/StadiumLedSeams")
local StadiumLightsRules = require("../../client/StadiumLightsRules")
local StadiumMoments = require("../../client/StadiumMoments")
local StadiumRigNames = require("../../client/StadiumRigNames")
local ShowAim = require("../../client/Show/Aim")
local SkyNames = require("../../../sky/client/SkyNames")
local TrackData = require("../../client/Show/TrackData")
local UndersideMap = require("../../client/UndersideMap")
local VenueColours = require("../../client/VenueColours")
local VenueHeadLevels = require("../../client/VenueHeadLevels")
local VenueHereRules = require("../../client/VenueHereRules")
local VenueLevel = require("../../client/VenueLevel")
local ClubRigNames = require("../../client/ClubRigNames")
local BuildNames = require("../../../build/BuildNames")
local PlaceNames = require("../../../build/PlaceNames")

local CoordHarnessEclipseWorld = {}

-- the pattern slot's glue, whose Attr names the rig's pattern attributes
local COORD_VENUE = "CoordVenue"
-- the extra modules run from source, by their path under DalbitClub: the sources after RaveSuite's, in this order
local EXTRAS: { string } = table.freeze({
	COORD_VENUE,
	"LandingRig",
	"LaserFan",
	"EclipseLaserStops",
	"EclipseLasers",
	"StadiumLasers",
	"StadiumLightsCues",
	"RigStadiumSetup",
	"RigWatch",
	"StadiumHeads",
	"StadiumCones",
	"StadiumFixtures",
	"StadiumRings",
	"StadiumStrips",
	"StadiumStrobes",
	"ClubBeatPlace",
	"VenueHere",
})
-- the modules RaveMock stubs that run from source here
local REPLACED: { [string]: boolean } =
	table.freeze({ EclipseLasers = true, RigStadiumSetup = true, StadiumLightsCues = true })
-- the pure modules the source modules require that RaveMock's tree lacks, preloaded by their path under DalbitClub
local PURE: { [string]: any } = table.freeze({
	BeamLimit = BeamLimit,
	ClubBeat = ClubBeat,
	ConeShape = ConeShape,
	CoordVenueHeads = CoordVenueHeads,
	CoordVenueOrders = CoordVenueOrders,
	CoordVenueSites = CoordVenueSites,
	EngineLaserPass = EngineLaserPass,
	FixturePose = FixturePose,
	LaserScan = LaserScan,
	RigTypes = RigTypes,
	RingRipple = RingRipple,
	RoomLed = RoomLed,
	SeoulRoom = SeoulRoom,
	StadiumHaze = StadiumHaze,
	StadiumLedPatterns = StadiumLedPatterns,
	StadiumLedSeams = StadiumLedSeams,
	StadiumLightsRules = StadiumLightsRules,
	StadiumMoments = StadiumMoments,
	StadiumRigNames = StadiumRigNames,
	UndersideMap = UndersideMap,
	VenueColours = VenueColours,
	VenueHeadLevels = VenueHeadLevels,
	VenueHereRules = VenueHereRules,
	VenueLevel = VenueLevel,
	["Show/Aim"] = ShowAim,
	["Show/BeatMap"] = BeatMap,
	["Show/Coord/CoordPatterns"] = CoordPatterns,
	["Show/Coord/CoordResolve"] = CoordResolve,
	["Show/Coord/CoordTypes"] = CoordTypes,
	["Show/Coord/LandingLights"] = LandingLights,
	["Show/Coord/Patterns/PatternValues"] = PatternValues,
	["Show/Coord/SongGrid"] = SongGrid,
	["Show/Laser/LaserCoordOverlap"] = LaserCoordOverlap,
	["Show/Laser/LaserDraw"] = LaserDraw,
	["Show/Laser/LaserEngine"] = LaserEngine,
	["Show/Laser/LaserForce"] = LaserForce,
	["Show/Laser/LaserHost"] = LaserHost,
	["Show/Laser/LaserNames"] = LaserNames,
})
-- the pure modules of other systems' client folders the source modules require, by their path under ReplicatedStorage
local SIBLINGS: { [string]: any } = table.freeze({ ["DalbitSky/SkyNames"] = SkyNames })
-- the module names the taps wrap
local TAP = table.freeze({ Fixtures = "ClubRigFixtures", Heads = "CoordVenueHeads" })
-- the path separator of a module's path under DalbitClub, and the classes the harness makes
local SEP = "/"
local CLASS = table.freeze({
	Folder = "Folder",
	Module = "ModuleScript",
	Model = "Model",
	Part = "Part",
	Spot = "SpotLight",
	Surface = "SurfaceLight",
	Attachment = "Attachment",
	Beam = "Beam",
	Lighting = "Lighting",
})
-- the Lighting service the stadium's setup asks for at load (RaveMock's world serves four others)
local LIGHTING = "Lighting"
-- the Players service's join signal, which RaveMock's world lacks
local PLAYER_ADDED = "PlayerAdded"
-- the Build's strobe and par models' names before their number (Build/Club's Strobe_n and Par_n)
local STROBE_PREFIX, PAR_PREFIX = "Strobe_", "Par_"
-- RaveMock's world's scripts (its w.scripts keys), in the order the harness runs them
local SCRIPT = table.freeze({ ClubRig = "ClubRig", RaveRig = "RaveRig" })
local SCRIPT_ORDER = table.freeze({ SCRIPT.ClubRig, SCRIPT.RaveRig })
-- the heads' parts above and below the tilt axis (Pan's pivot over it, the lens under it), studs: a pose's offsets only
local PAN_ABOVE, LENS_BELOW = 1, 1

export type Harness = {
	suite: RaveSuite.Suite,
	mock: RaveMock.Mock,
	extras: { [string]: string },
	Kit: any,
	Plan: any,
	kit: any,
	manifest: any,
}
export type Opts = { track: string, calm: boolean }
export type Planned = { frame: number, pan: number, tilt: number }
export type Taps = { fixtures: any?, planned: { [number]: Planned }, frame: number }
export type Laser = { id: string, lens: any, origin: any, beams: { any }, targets: { any } }
export type World = {
	w: any,
	rig: any,
	heads: { any },
	strobes: { any },
	pars: { any },
	lasers: { Laser },
	ledPanels: { any },
	taps: Taps,
	kit: any,
	-- the rig's pattern attributes' names (the loaded CoordVenue's Attr)
	attr: any,
	-- Vector3.FromNormalId as the scripts see it: a light's Face as its unit vector in its part's frame
	faceOf: (face: any) -> any,
}

-- Kit with both pattern-slot flags on and the house Building on Kit.Site, every other value the repo's
local function flagsOn(Kit: any): any
	local coord = table.clone(Kit.ShowCoord)
	local pattern = table.clone(Kit.ShowCoord.Pattern)
	pattern.Enabled = true
	local landing = table.clone(Kit.ShowCoord.Landing)
	landing.Enabled = true
	coord.Pattern, coord.Landing = pattern, landing
	return setmetatable({ ShowCoord = coord, Building = Kit.Site }, { __index = Kit })
end

function CoordHarnessEclipseWorld.new(...: string): Harness
	local all = table.pack(...)
	-- RaveSuite.new checks its own count
	local suiteSources = all.n - #EXTRAS
	local suite = RaveSuite.new(table.unpack(all, 1, suiteSources))
	local extras: { [string]: string } = {}
	for k, path in EXTRAS do
		extras[path] = all[suiteSources + k]
	end
	local Kit = suite.Kit
	return {
		suite = suite,
		mock = RaveMock.new(suite),
		extras = extras,
		Kit = Kit,
		Plan = suite.Plan,
		kit = flagsOn(Kit),
		manifest = EclipseManifest.build(suite.Plan, Kit),
	}
end

-- ---------------------------------------------------------------- the fake tree
local data = RaveRoblox.data
local methods = RaveRoblox.methods
local new = RaveRoblox.new
local v3 = RaveRoblox.v3
local cframe = RaveRoblox.cframe
local color = RaveRoblox.color

-- a Kit colour (the loader's plain R, G, B) as the fake's Color3
local function colourOf(c: any): any
	return color(c.R, c.G, c.B)
end

-- the folder at path's parent under root (made where missing) and the path's last name
local function placeOf(root: any, path: string): (any, string)
	local at = root
	local names = string.split(path, SEP)
	for i = 1, #names - 1 do
		local child = methods.FindFirstChild(at, names[i])
		if child == nil then
			child = new(CLASS.Folder, names[i], at)
		end
		at = child
	end
	return at, names[#names]
end

-- the module at path under root: an existing one (RaveMock's), else a new ModuleScript
local function moduleAt(root: any, path: string): any
	local folder, name = placeOf(root, path)
	local found = methods.FindFirstChild(folder, name)
	if found ~= nil then
		return found
	end
	return new(CLASS.Module, name, folder)
end

-- ---------------------------------------------------------------- turning frames
-- RaveMock's world is built on RaveRoblox's CFrame, a position only (CoordHarnessStadiumRoblox's turning CFrame is its
-- own type, which RaveMock's frames can't mix with). The harness gives RaveRoblox's a turn, in this process only, by
-- replacing its metatable's operations (turnFrames), so a head's pose turns its lens and the heads' beams and landing
-- spots are read: a frame is { Position, R? }, R its 3x3 turn row by row (nil: none), and every operation answers as
-- Roblox's for a turned frame and as RaveRoblox's for an unturned one. CFrame.Angles is Roblox's (Rx * Ry * Rz),
-- CFrame.lookAt Roblox's (its LookVector toward the target, its up nearest world +Y), Vector3.FromNormalId Roblox's by
-- the NormalId's name.
type Turn = { number }
local IDENTITY: Turn = table.freeze({ 1, 0, 0, 0, 1, 0, 0, 0, 1 })
-- Enum.NormalId's unit vectors by name (the stand-in Enum's value prints its path, its last name the NormalId's)
local NORMALS: { [string]: { number } } = table.freeze({
	Right = { 1, 0, 0 },
	Left = { -1, 0, 0 },
	Top = { 0, 1, 0 },
	Bottom = { 0, -1, 0 },
	Back = { 0, 0, 1 },
	Front = { 0, 0, -1 },
})
-- the face of a light with none: +X, the face RaveMock's own fixtures are built to
local DEFAULT_FACE = "Right"
local LAST_NAME = "([^%.]+)$"
-- a turn's axis shorter than this is no turn (a and b parallel)
local PARALLEL = 1e-9

local function turnOf(c: any): Turn
	return rawget(c, "R") or IDENTITY
end

local function rotate(m: Turn, x: number, y: number, z: number): any
	return v3(m[1] * x + m[2] * y + m[3] * z, m[4] * x + m[5] * y + m[6] * z, m[7] * x + m[8] * y + m[9] * z)
end

-- the transposed turn (its inverse) applied
local function unrotate(m: Turn, x: number, y: number, z: number): any
	return v3(m[1] * x + m[4] * y + m[7] * z, m[2] * x + m[5] * y + m[8] * z, m[3] * x + m[6] * y + m[9] * z)
end

local function compose(a: Turn, b: Turn): Turn
	if a == IDENTITY then
		return b
	elseif b == IDENTITY then
		return a
	end
	local out = table.create(9, 0)
	for r = 0, 2 do
		for c = 1, 3 do
			out[r * 3 + c] = a[r * 3 + 1] * b[c] + a[r * 3 + 2] * b[3 + c] + a[r * 3 + 3] * b[6 + c]
		end
	end
	return out
end

-- a frame at p with turn m
local function turned(p: any, m: Turn): any
	local c: any = cframe(p)
	if m ~= IDENTITY then
		rawset(c, "R", m)
	end
	return c
end

local function inverse(c: any): any
	local m = turnOf(c)
	local t = if m == IDENTITY then m else { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
	local p = c.Position
	return turned(rotate(t, -p.X, -p.Y, -p.Z), t)
end

local function times(a: any, b: any): any
	local m, p = turnOf(a), a.Position
	if getmetatable(b) == RaveRoblox.CF then
		local q = b.Position
		return turned(p + rotate(m, q.X, q.Y, q.Z), compose(m, turnOf(b)))
	end
	return p + rotate(m, b.X, b.Y, b.Z)
end

local FRAME_METHODS: { [string]: any } = table.freeze({
	VectorToWorldSpace = function(c: any, v: any): any
		return rotate(turnOf(c), v.X, v.Y, v.Z)
	end,
	VectorToObjectSpace = function(c: any, v: any): any
		return unrotate(turnOf(c), v.X, v.Y, v.Z)
	end,
	PointToWorldSpace = times,
	PointToObjectSpace = function(c: any, p: any): any
		local d = p - c.Position
		return unrotate(turnOf(c), d.X, d.Y, d.Z)
	end,
	ToObjectSpace = function(a: any, b: any): any
		return times(inverse(a), b)
	end,
	ToWorldSpace = times,
	Inverse = inverse,
})
-- a frame's turned axes, Roblox's: RightVector and UpVector its first two columns, LookVector minus its third
local FRAME_AXES: { [string]: (Turn) -> any } = table.freeze({
	RightVector = function(m: Turn): any
		return v3(m[1], m[4], m[7])
	end,
	UpVector = function(m: Turn): any
		return v3(m[2], m[5], m[8])
	end,
	LookVector = function(m: Turn): any
		return v3(-m[3], -m[6], -m[9])
	end,
	Rotation = function(m: Turn): any
		return turned(v3(0, 0, 0), m)
	end,
})

-- RaveRoblox's CFrame metatable given turns (the same operations for every world of the process)
local function turnFrames()
	local CF: any = RaveRoblox.CF
	CF.__mul = times
	CF.__index = function(c: any, k: any): any
		local axis = FRAME_AXES[k]
		if axis ~= nil then
			return axis(turnOf(c))
		end
		return FRAME_METHODS[k]
	end
end

-- Roblox's CFrame.Angles: Rx * Ry * Rz
local function anglesOf(rx: number, ry: number, rz: number): any
	local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	local x: Turn = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local y: Turn = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local z: Turn = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return turned(v3(0, 0, 0), compose(compose(x, y), z))
end

local function cross(a: { number }, b: { number }): { number }
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

local function unit(v: { number }): { number }
	local m = math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	return { v[1] / m, v[2] / m, v[3] / m }
end

-- Roblox's CFrame.lookAt(at, target): its LookVector toward target, its up nearest world +Y (world +Z looking straight
-- up or down)
local function lookAt(at: any, target: any): any
	local back = unit({ at.X - target.X, at.Y - target.Y, at.Z - target.Z })
	local up = if math.abs(back[2]) > 1 - PARALLEL then { 0, 0, 1 } else { 0, 1, 0 }
	local right = unit(cross(up, back))
	local u = cross(back, right)
	return turned(at, { right[1], u[1], back[1], right[2], u[2], back[2], right[3], u[3], back[3] })
end

-- Roblox's CFrame.new: one Vector3, or x, y, z, or none
local function frameAt(x: any, y: any, z: any): any
	if type(x) == "number" then
		return cframe(v3(x, y, z))
	end
	return cframe(x or v3(0, 0, 0))
end

-- Vector3.FromNormalId by the NormalId's name
local function fromNormalId(id: any): any
	local name = if id ~= nil then string.match(tostring(id), LAST_NAME) else DEFAULT_FACE
	local n = assert(NORMALS[name or DEFAULT_FACE], "a NormalId")
	return v3(n[1], n[2], n[3])
end

-- the turn taking unit vector a onto unit vector b (Rodrigues' formula; a half turn about X when they are opposite)
local function turnBetween(a: { number }, b: { number }): Turn
	local axis = cross(a, b)
	local s = math.sqrt(axis[1] * axis[1] + axis[2] * axis[2] + axis[3] * axis[3])
	local c = a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
	if s < PARALLEL then
		return if c > 0 then IDENTITY else turnOf(anglesOf(math.pi, 0, 0))
	end
	local x, y, z = axis[1] / s, axis[2] / s, axis[3] / s
	local t = 1 - c
	return {
		t * x * x + c,
		t * x * y - s * z,
		t * x * z + s * y,
		t * x * y + s * z,
		t * y * y + c,
		t * y * z - s * x,
		t * x * z - s * y,
		t * y * z + s * x,
		t * z * z + c,
	}
end

-- FindFirstChild with Roblox's recursive search (the fake's searches children only)
local plainFind = methods.FindFirstChild
local function findChild(o: any, name: any, recursive: any): any
	local hit = plainFind(o, name)
	if hit ~= nil or recursive ~= true then
		return hit
	end
	for _, c in data[o].children do
		local deep = findChild(c, name, true)
		if deep ~= nil then
			return deep
		end
	end
	return nil
end

-- ---------------------------------------------------------------- the source modules' environment and taps
-- the tapped module in place of value (ClubRigFixtures' find kept, CoordVenueHeads' planned aims kept), else value
local function tapped(name: string, value: any, taps: Taps): any
	if name == TAP.Fixtures then
		return setmetatable({
			find = function(...: any): any
				local fx = value.find(...)
				taps.fixtures = fx
				return fx
			end,
		}, { __index = value })
	end
	return value
end

-- CoordVenueHeads with apply kept per head (the planned pan and tilt it puts on the intent, and the frame)
local function headsTap(taps: Taps): any
	return setmetatable({
		apply = function(s: any, n: number, intent: any)
			CoordVenueHeads.apply(s, n, intent)
			if s.active then
				taps.planned[n] = { frame = taps.frame, pan = intent.pan, tilt = intent.tilt }
			end
		end,
	}, { __index = CoordVenueHeads })
end

-- the environment and require of world w's source modules and scripts
local function loaderOf(mock: RaveMock.Mock, w: any, taps: Taps): (any) -> any
	local cframes = table.freeze({ new = frameAt, Angles = anglesOf, lookAt = lookAt })
	local vectors = setmetatable({ FromNormalId = fromNormalId }, { __index = RaveRoblox.Vector3 })
	local envOf: (any) -> any
	local function requireFrom(s: any, m: any): any
		if type(m) == "string" then
			local at = data[s].parent
			for part in string.gmatch(m, "[^/]+") do
				if part == ".." then
					at = data[at].parent
				elseif part ~= "." then
					at = methods.FindFirstChild(at, part)
				end
				assert(at ~= nil, "require " .. m .. " from " .. RaveRoblox.path(s))
			end
			m = at
		end
		local d = data[m]
		if d ~= nil and d.module == nil and d.source ~= nil then
			local f = assert(loadstring(d.source, d.sourceName))
			setfenv(f, envOf(m))
			d.module = tapped(d.sourceName, f(), taps)
		end
		return assert(d and d.module, "require " .. tostring(m))
	end
	envOf = function(s: any): any
		local base = mock.envFor(w, s)
		return setmetatable({
			CFrame = cframes,
			Vector3 = vectors,
			require = function(m: any): any
				return requireFrom(s, m)
			end,
		}, { __index = base })
	end
	return envOf
end

-- ---------------------------------------------------------------- the Build's ClubRig tuning (ZonesClub.CLUB_RIG_TUNING)
-- mirrored name by name: the Build module needs Roblox to load
local function tuning(Kit: any): { [string]: any }
	local D, L, F = Kit.Detail, Kit.Light, Kit.Finish
	return {
		PanSpeed = D.HEAD_PAN_SPEED,
		TiltSpeed = D.HEAD_TILT_SPEED,
		SpeedMin = D.HEAD_SPEED_MIN,
		TiltMax = D.HEAD_TILT_MAX,
		ScanPeriod = D.HEAD_SCAN_PERIOD,
		ScanRatio = D.HEAD_SCAN_RATIO,
		SpreadMin = D.HEAD_SPREAD_MIN,
		VipPeriod = D.HEAD_VIP_PERIOD,
		HeadMin = D.HEAD_MIN,
		HeadFlash = D.HEAD_FLASH,
		HeadBrightness = L.ClubHead.Brightness,
		White = colourOf(Kit.LightColorLed),
		LensWhite = colourOf(F.ClubLens[2]),
		WashA = colourOf(Kit.LightColorUv),
		WashB = colourOf(Kit.LightColorBlue),
		LensA = colourOf(F.ClubUv[2]),
		LensB = colourOf(F.ClubBlue[2]),
		WashAngle = D.WASH_ANGLE,
		WashRange = D.WASH_RANGE,
		WashLevel = D.WASH_LEVEL,
		WashLens = D.WASH_LENS,
		BurstAngle = L.ClubHead.Angle,
		CoreTurn = D.WASH_CORE_TURN,
		CoreSharp = D.WASH_CORE_SHARP,
		PhraseMin = D.WASH_PHRASE_MIN * D.WASH_BAR,
		PhraseMax = D.WASH_PHRASE_MAX * D.WASH_BAR,
		WashFade = D.WASH_FADE_BARS * D.WASH_BAR,
		BeamT = D.BEAM_T,
		BeamGlowT = D.BEAM_GLOW_T,
		BeamGlowW = D.BEAM_GLOW_W,
		BeamClear = D.BEAM_HEAD_CLEAR,
		LensR = D.HEAD_LENS_R,
		HazeBrightness = D.HAZE_WASH_BRIGHTNESS,
		BeamCoreW = D.BEAM_CORE_W,
		HazeBurst = D.HAZE_WASH_BURST,
		BeamSoft = D.HEAD_BEAM_SOFT,
		BeamSwell = D.HEAD_BEAM_SWELL,
		BeamEase = D.HEAD_BEAM_EASE,
		ParBrightness = L.ClubPar.Brightness,
		BeamCapLength = D.BEAM_CAP_LEN,
		BeamFadeSteps = D.BEAM_FADE_STEPS,
		FlashOn = D.FLASH_ON,
		StrobeBrightness = L.ClubStrobe.Brightness,
		LevelSmooth = D.LEVEL_SMOOTH,
		PeakFall = D.CLUB_PEAK_FALL,
		Quiet = D.CLUB_QUIET,
		DropFast = D.DROP_FAST,
		DropSlow = D.DROP_SLOW,
		DropRatio = D.DROP_RATIO,
		DropTime = D.DROP_TIME,
		DropCooldown = D.DROP_COOLDOWN,
		Dim = D.LED_DIM,
		LedMode = D.LED_MODE,
		LedWave = D.LED_WAVE,
		LedBrightness = L.ClubLedWall.Brightness,
		LaserFan = D.LASER_FAN,
		LaserTilt = D.LASER_TILT,
		LaserTiltPeriod = D.LASER_TILT_PERIOD,
		LaserRise = D.LASER_RISE,
		LaserMax = D.LASER_MAX_REACH,
		LaserSweep = D.LASER_SWEEP,
		LaserPeriod = D.LASER_PERIOD,
		GlassChase = D.GLASS_LINE_CHASE,
		MotionSmooth = D.MOTION_SMOOTH,
		LedSmooth = D.LED_SMOOTH,
		HeadEase = D.HEAD_EASE,
		ClockResync = D.CLOCK_RESYNC,
		LedBase = D.LED_BASE,
		LedKnee = D.LED_KNEE,
		LedPeak = D.LED_PEAK,
		HeadRange = L.ClubHead.Range,
		LeakBrightness = L.ClubDoorLeak.Brightness,
		GlowMin = D.HALO_GLOW_MIN,
		LevelLo = D.HALO_LEVEL_LO,
		LevelHi = D.HALO_LEVEL_HI,
		SwellTau = D.HALO_SWELL_TAU,
		CoronaGlow = D.CORONA_GLOW,
		CoronaBrightness = L.Corona.Brightness,
		LaserFade = D.LASER_FADE,
		LaserT = D.LASER_T,
		BurstRatio = D.CLUB_BURST_RATIO,
		BurstSwell = D.CLUB_BURST_SWELL,
		BurstHold = D.CLUB_BURST_HOLD,
		BurstCool = D.CLUB_BURST_COOL,
	}
end

-- ---------------------------------------------------------------- ECLIPSE's fixtures on the rig
-- the rig's children of one family, all of them removed (RaveMock's toy fixtures)
local function emptied(rig: any, name: string): any
	local folder = methods.FindFirstChild(rig, name)
	if folder ~= nil then
		for _, c in methods.GetChildren(folder) do
			methods.Destroy(c)
		end
	end
	return folder
end

-- a fixture's light as Kit.light builds it (the preset's class, face, colour, brightness, range, angle and shadows), in
-- part
local function builtLight(part: any, preset: any): any
	local light = new(preset.class, preset.class, part, {
		Face = preset.Face,
		Color = colourOf(preset.Color),
		Brightness = preset.Brightness,
		Range = preset.Range,
		Angle = preset.Angle,
		Shadows = preset.Shadows,
	})
	return light
end

-- the 12 heads at the manifest's tilt axes, each named its bindingKey
local function buildHeads(rig: any, manifest: any, Kit: any): { any }
	local folder = emptied(rig, BuildNames.Rig.Heads)
	local R = BuildNames.Rig
	local heads = {}
	-- each lens turned so its light's face points straight down at rest (the head's untilted aim, ClubRigHeads' theta 0)
	local face = fromNormalId(Kit.Light.ClubHead.Face)
	local down = turnBetween({ face.X, face.Y, face.Z }, { 0, -1, 0 })
	for n, f in manifest.fixtures do
		local p = f.position
		local head = new(CLASS.Model, f.bindingKey, folder)
		local pan = new(CLASS.Model, R.Pan, head)
		local tilt = new(CLASS.Model, R.Tilt, pan)
		data[pan].attrs[BuildNames.Motion.Pivot] = cframe(v3(p.x, p.y + PAN_ABOVE, p.z))
		data[tilt].attrs[BuildNames.Motion.Pivot] = cframe(v3(p.x, p.y, p.z))
		local lens =
			new(CLASS.Part, R.Lens, tilt, { CFrame = turned(v3(p.x, p.y - LENS_BELOW, p.z), down), Transparency = 0 })
		builtLight(lens, Kit.Light.ClubHead)
		new(CLASS.Attachment, R.Origin, lens, { Position = v3(0, 0, 0) })
		new(CLASS.Attachment, R.End, lens, { Position = v3(0, 0, 0) })
		new(CLASS.Beam, R.Core, lens, { Enabled = false })
		new(CLASS.Beam, R.Glow, lens, { Enabled = false })
		heads[n] = head
	end
	return heads
end

-- a plan oval's { cx, cy, rx, ry } point at a plan angle in degrees, at world height y, on Kit.Site (world X the plan's x,
-- world Z its -y)
local function onOval(oval: { number }, degrees: number, y: number): any
	local a = math.rad(degrees)
	return v3(oval[1] + oval[3] * math.cos(a), y, -(oval[2] + oval[4] * math.sin(a)))
end

-- one lamp per place, named prefix .. k in place order, in the rig's folder: a lens there with its light
local function buildLamps(rig: any, folderName: string, prefix: string, places: { any }, preset: any): { any }
	local folder = emptied(rig, folderName)
	local out = {}
	for k, at in places do
		local model = new(CLASS.Model, prefix .. k, folder)
		local lens =
			new(CLASS.Part, BuildNames.Rig.Lens, model, { Transparency = 0.85, Position = at, CFrame = cframe(at) })
		builtLight(lens, preset)
		out[k] = lens
	end
	return out
end

-- the halo's places of plan angles round an oval, at height y
local function placesOn(oval: { number }, angles: { number }, y: number, into: { any }): { any }
	for _, degrees in angles do
		table.insert(into, onOval(oval, degrees, y))
	end
	return into
end

-- one model per engine emitter, named its id, under the rig's EngineLasers model: its lens at the emitter, the Origin
-- and per beam a target and a Beam from Origin to it, built dark
local function buildLasers(rig: any, emitters: { any }): { Laser }
	local toy = methods.FindFirstChild(rig, BuildNames.Rig.Lasers)
	if toy ~= nil then
		methods.Destroy(toy)
	end
	local R = BuildNames.Rig
	local folder = new(CLASS.Model, R.EngineLasers, rig)
	local out: { Laser } = {}
	for _, e in emitters do
		local model = new(CLASS.Model, e.id, folder)
		local at = e.position
		local lens = new(CLASS.Part, R.Lens, model, { CFrame = cframe(v3(at.x, at.y, at.z)), Transparency = 0 })
		local origin = new(CLASS.Attachment, R.Origin, lens, { Position = v3(0, 0, 0) })
		local beams, targets = {}, {}
		for k = 1, e.beams do
			local target = new(CLASS.Attachment, StadiumRigNames.TargetPrefix .. k, lens, { Position = v3(k, 10, 0) })
			beams[k] = new(CLASS.Beam, CLASS.Beam, lens, {
				Attachment0 = origin,
				Attachment1 = target,
				Width0 = 1,
				Width1 = 1,
				Enabled = false,
				Brightness = 1,
			})
			targets[k] = target
		end
		table.insert(out, { id = e.id, lens = lens, origin = origin, beams = beams, targets = targets })
	end
	return out
end

-- the server's published cue map and tempo for track on ClubLife (VenueConfig.tracks' rule: CueMaps.resolve and
-- BeatMap.meanBpm), in place of RaveMock's test map
local function publish(Kit: any, life: any, track: string)
	local C = Kit.ClubLife
	local attrs = data[life].attrs
	for name in table.clone(attrs) do
		if string.sub(name :: string, 1, #C.CueMapAttribute) == C.CueMapAttribute then
			attrs[name] = nil
		end
	end
	local maps = CueMaps.resolve({ { track } }, C.Cues, TrackData, CueMaps.params(C.Show.Cues))
	for key, map in maps do
		attrs[C.CueMapAttribute .. key] = map
	end
	local analysis = TrackData[track]
	if C.Tempo[track] == nil and analysis ~= nil then
		attrs[C.TempoAttribute .. track] = BeatMap.meanBpm(analysis)
	end
end

function CoordHarnessEclipseWorld.world(h: Harness, opts: Opts): World
	local mock, Kit, Plan = h.mock, h.Kit, h.Plan
	local w = mock.world({ track = opts.track, calm = opts.calm, room = true })
	turnFrames()
	methods.FindFirstChild = findChild
	-- BulkMoveTo moves its parts (RaveMock's world only logs it)
	local logMoves = methods.BulkMoveTo
	methods.BulkMoveTo = function(o: any, parts: any, frames: any, mode: any)
		logMoves(o, parts, frames, mode)
		for i, part in parts do
			data[part].props.CFrame = frames[i]
		end
	end
	-- the services the extras ask for beyond RaveMock's
	local lighting = new(CLASS.Lighting, LIGHTING, w.game)
	local served = methods.GetService
	methods.GetService = function(o: any, name: any): any
		if name == LIGHTING then
			return lighting
		end
		return served(o, name)
	end
	-- the players' joins (the engine's laser stops watch them; no player joins here)
	RaveRoblox.put(data[w.lp].parent, PLAYER_ADDED, RaveRoblox.signal())
	local club = w.club
	local shared = methods.FindFirstChild(data[club].parent, PlaceNames.Shared)
	data[methods.FindFirstChild(shared, PlaceNames.Kit)].module = h.kit
	for path, value in PURE do
		data[moduleAt(club, path)].module = value
	end
	for path, value in SIBLINGS do
		data[moduleAt(data[club].parent, path)].module = value
	end
	for _, path in EXTRAS do
		local ms = moduleAt(club, path)
		local d = data[ms]
		if d.module ~= nil then
			assert(REPLACED[path], "RaveMock already holds " .. path)
			d.module = nil
		end
		d.source, d.sourceName = h.extras[path], path
	end
	local taps: Taps = { fixtures = nil, planned = {}, frame = 0 }
	data[moduleAt(club, TAP.Heads)].module = headsTap(taps)
	publish(Kit, w.life, opts.track)
	-- the Build's tuning and the rig's fixtures
	local cs = w.scripts[SCRIPT.ClubRig]
	for k, v in tuning(Kit) do
		data[cs].attrs[k] = v
	end
	-- the pit's box as the Build writes it (the manifest's pit zone: the same Plan box)
	for _, zone in h.manifest.zones do
		if zone.id == EclipseShowNames.Zone.Pit then
			local c, e = zone.center, zone.halfExtents
			data[cs].attrs[BuildNames.Rig.PitBox] = cframe(v3(c.x, c.y, c.z))
			data[cs].attrs[BuildNames.Rig.PitSize] = v3(2 * e.x, 2 * e.y, 2 * e.z)
		end
	end
	local rig = w.rig
	local heads = buildHeads(rig, h.manifest, Kit)
	-- the strobes and pars hang at the heads' height (their pose is never read)
	local haloY = h.manifest.fixtures[1].position.y
	local strobePlaces = placesOn(Plan.HALO_OUTER, Plan.HALO_OUTER_STROBES, haloY, {})
	placesOn(Plan.HALO_INNER, Plan.HALO_INNER_STROBES, haloY, strobePlaces)
	local strobes = buildLamps(rig, BuildNames.Rig.Strobes, STROBE_PREFIX, strobePlaces, Kit.Light.ClubStrobe)
	local parPlaces = placesOn(Plan.HALO_OUTER, Plan.WASH_PARS, haloY, {})
	local pars = buildLamps(rig, BuildNames.Rig.Pars, PAR_PREFIX, parPlaces, Kit.Light.ClubPar)
	local input = assert(LaserVenueInput.eclipse(Plan, h.kit, Kit.ShowVenues.eclipse.Id, warn), "ECLIPSE's laser input")
	local engineRig = LaserEngine.rig(input)
	assert(engineRig.ok, "ECLIPSE's laser engine rig")
	local lasers = buildLasers(rig, engineRig.value.layout.emitters)
	local wall = methods.FindFirstChild(rig, ClubRigNames.Rig.LedWall)
	local ledPanels = {}
	for _, p in methods.GetChildren(wall) do
		if data[p].attrs[BuildNames.Rig.Col] ~= nil then
			table.insert(ledPanels, p)
		end
	end
	local envOf = loaderOf(mock, w, taps)
	local world: World = {
		w = w,
		rig = rig,
		heads = heads,
		strobes = strobes,
		pars = pars,
		lasers = lasers,
		ledPanels = ledPanels,
		taps = taps,
		kit = h.kit,
		attr = nil,
		faceOf = fromNormalId,
	}
	-- the scripts, ClubRig then RaveRig, in one environment each
	for _, name in SCRIPT_ORDER do
		local src = if name == SCRIPT.ClubRig then h.suite.rigSrc else h.suite.raveSrc
		local f = assert(loadstring(src, name))
		setfenv(f, envOf(w.scripts[name]))
		RaveRoblox.state.writer = name
		f()
		RaveRoblox.state.writer = "-"
	end
	world.attr = assert(data[moduleAt(club, COORD_VENUE)].module, "RigClub loaded CoordVenue").Attr
	return world
end

CoordHarnessEclipseWorld.EXTRAS = EXTRAS

return table.freeze(CoordHarnessEclipseWorld)
