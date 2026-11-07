--!strict
-- Offline tests for the stadium's aim on the one laser system (studio/club/client/LaserFan.luau), under seoul_mock's
-- instances with a stubbed workspace:Raycast: binding (beams by target number, a gap warned, no lens not a laser); a ray
-- at its own fan place ends at its built end, one at x 0 at the fan's centre yaw at its built rise and reach; a lit beam's
-- transparency, brightness (a coloured ray's own, a white ray's full), widths and colour from the frame; casts on the first lit frame, on a moved x and at the
-- refresh, none while still or dark; a hit shortens a beam; the streaming limit only with no hit; a length within the step
-- isn't written; the lens follows the beams by ECLIPSE's rule (level and accent), dark dims it, a bind during the show keeps
-- what was built; rest puts ends, the lens and colours back and clears the memos. With no scan or no plan it warns and runs the
-- built fan with y unread. On a scan (LaserScan): the pan at the bowl's centre for any built facing and any turned lens, x
-- and y through each class's window, the reach, the lowest aim at the plan's LaserWall at full down tilt (still sweeping,
-- a nearer hit shortening), a y alone casting, no write on a still beam before the refresh; a row with
-- no class warns and runs its built fan; LaserScan.window's classes. A frame's shape (TowerShapes): each beam aimed up the
-- target's nearest column whatever its ray says, the reach, the fan moved by the scan, level 0 dark with no cast, accent and white on
-- its brightnesses, casts on a move and at the refresh, a ray taking the beam back and the shape again; no tower or no
-- values warns once and stays dark. An engine frame (writeEngine): each beam along its plan direction as the world's,
-- casting on the first lit frame and on a change only, an unlit beam dark.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fan.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/BeamCast.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The laser and its
-- numbers are the test's own.
local fanSrc, systemSrc, castSrc = ...
local Mock = require("../../../context/tests/seoul_mock")
local BeamLimit = require("../../client/BeamLimit")
local BuildNames = require("../../../build/BuildNames")
local FixturePose = require("../../client/FixturePose")
local LaserScan = require("../../client/LaserScan")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumRigNames = require("../../client/StadiumRigNames")
local TowerShapes = require("../../client/TowerShapes")
local VenueColours = require("../../client/VenueColours")

local modules: { [string]: any } = {
	BeamLimit = BeamLimit,
	FixturePose = FixturePose,
	LaserScan = LaserScan,
	RingRipple = require("../../client/RingRipple"),
	StadiumRigNames = StadiumRigNames,
	TowerShapes = TowerShapes,
	VenueColours = VenueColours,
	["Show/RoomTypes"] = RoomTypes,
	["Show/Laser/LaserDraw"] = require("../../client/Show/Laser/LaserDraw"),
	["Show/Laser/LaserNames"] = require("../../client/Show/Laser/LaserNames"),
	["Show/ShowTypes"] = ShowTypes,
	["../DalbitShared/BuildNames"] = BuildNames,
}
modules.BeamCast = Mock.load(castSrc, "BeamCast", modules)
modules.LaserSystem = Mock.load(systemSrc, "LaserSystem", modules)
local LaserFan = Mock.load(fanSrc, "LaserFan", modules)
local Vector3Mock = Mock.load("return Vector3", "Vector3", {})
local CFrameMock = Mock.load("return CFrame", "CFrame", {})

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end
local NEAR = 1e-6
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= NEAR
end

local R = BuildNames.Rig
local BEAMS = 3
local REACH, RISE = 40, 30 -- a 3-4-5 line, 50 long
local FULL = 50
local AT = Vector3Mock.new(10, 20, 30)
-- the fan's yaws from plan +x, either side of 0
local FAN_HALF = 0.2

local function child(class: string, name: string, parent: any): any
	local inst = Mock.new(class)
	inst.Name = name
	inst.Parent = parent
	return inst
end

-- a laser model at AT, unturned; skip names a target number left out
local function laser(name: string, skip: number?): (any, { any })
	local model = child("Model", name, nil)
	local lens = child("Part", R.Lens, model)
	lens.CFrame = CFrameMock.new(AT.X, AT.Y, AT.Z)
	lens.Transparency, lens.Color = 0.5, "built"
	child("Attachment", R.Origin, lens).Position = Vector3Mock.new(0, 0, 0)
	local beams = {}
	for k = 1, BEAMS do
		if k ~= skip then
			local yaw = -FAN_HALF + 2 * FAN_HALF * (k - 1) / (BEAMS - 1)
			local target = child("Attachment", StadiumRigNames.TargetPrefix .. k, lens)
			target.Position = Vector3Mock.new(REACH * math.cos(yaw), RISE, -REACH * math.sin(yaw))
			local beam = child("Beam", "Beam" .. k, lens)
			beam.Attachment1, beam.Width0, beam.Width1, beam.Enabled = target, 2, 1, false
			beams[k] = beam
		end
	end
	return model, beams
end

local warnings: { string } = {}
local seen: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not seen[key] then
		seen[key] = true
		table.insert(warnings, message)
	end
end
local PARAMS: any = {}
local casts = 0
local hitAt: number? = nil
local paramNames: { string } = {}
rawset(Mock.workspace, "Raycast", function(_, from: any, ray: any, params: any): any
	casts += 1
	assert(params == PARAMS, "the laser's params")
	return if hitAt ~= nil then { Position = from + ray.Unit * hitAt } else nil
end)
local VALUES =
	{ laserT = 0.2, brightness = 3, width = 2, steps = 4, dim = 0.8, emission = 0.5, refresh = 0.25, step = 0.1 }
local function seq(t: number, level: number): any
	return { t = t, level = level }
end
local function newFan(limit: BeamLimit.Limit?): any
	return LaserFan.new({
		values = VALUES,
		seq = seq,
		paramsFor = function(name: string): any
			table.insert(paramNames, name)
			return PARAMS
		end,
		limit = limit,
		warn = warnOnce,
	})
end
local fan = newFan(nil)
check(#warnings == 1, "no scan values and no plan: warned once, every laser on its built fan")
table.clear(warnings)
table.clear(seen)

-- binding
local model, beams = laser("LaserA")
local l = LaserFan.bind(fan, model)
check(l ~= nil and #l.beams == BEAMS, "a lens with an origin and numbered targets is a laser")
check(LaserFan.bind(fan, child("Model", "NoLens", nil)) == nil and #warnings == 0, "no lens: not a laser, no warning")
local gapModel = laser("LaserGap", 2)
check(LaserFan.bind(fan, gapModel) == nil and #warnings == 1, "a gap in the targets: no laser, warned once")

local WHITE: ShowTypes.Vec3 = { x = 1, y = 1, z = 1 }
local VIOLET: ShowTypes.Vec3 = { x = 0.5, y = 0, z = 1 }
local ACCENT_A: RoomTypes.RoomAccent = RoomNames.Accent.AccentA :: RoomTypes.RoomAccent
local colours = VenueColours.new({
	white = WHITE,
	blue = { x = 0, y = 0, z = 1 },
	accents = { [ACCENT_A] = VIOLET },
}, { White = "White", Blue = "Blue", Accent = "Accent", Wash = "Wash" }, function() end)
VenueColours.frame(colours, ACCENT_A, nil, true)
local BASE: RoomTypes.ColourRole = RoomNames.ColourRole.Base :: RoomTypes.ColourRole
local ACCENT: RoomTypes.ColourRole = RoomNames.ColourRole.Accent :: RoomTypes.ColourRole

local function frameOf(x: (k: number) -> number, intensity: number, role: RoomTypes.ColourRole): any
	local rays = {}
	for k = 1, BEAMS do
		rays[k] = { x = x(k), y = 0.5, intensity = intensity, role = role, valid = true }
	end
	return { projectorId = "LaserA", rays = rays, width = 0.5, brightness = 2 }
end
local function ownX(k: number): number
	return -1 + 2 * (k - 1) / (BEAMS - 1)
end
local function zeroX(): number
	return 0
end
local function lengthOf(b: any): number
	return b.Attachment1.Position.Magnitude
end

-- the first lit frame: at the fan's own places, built ends, casting each
local builtEnds = {}
for k, b in beams do
	builtEnds[k] = b.Attachment1.Position
end
LaserFan.write(fan, l, frameOf(ownX, 1, BASE), colours, 1 / 60)
check(casts == BEAMS, `the first lit frame casts every beam ({casts})`)
check(paramNames[1] == "LaserA", "the params are asked for by the laser's name")
local atBuilt, lit = true, true
for k, b in beams do
	atBuilt = atBuilt and (b.Attachment1.Position - builtEnds[k]).Magnitude < NEAR
	lit = lit
		and b.Enabled == true
		and b.Transparency.t == VALUES.laserT
		and near(b.Brightness, VALUES.brightness * 2)
		and near(b.Width0, 2 * VALUES.width * 0.5)
		and near(b.Width1, 1 * VALUES.width * 0.5)
		and b.LightEmission == VALUES.emission
		and near(b.Color.Color.R, WHITE.x)
end
check(atBuilt, "a ray at its own fan place ends at its built end")
check(lit, "a lit beam's transparency, brightness, widths, emission and colour come from the frame and values")
check(
	near(l.unit.lens.Transparency, 0) and near(l.unit.lens.Color.R, WHITE.x),
	"a lit white beam's lens: full, in white"
)

-- still: no cast before the refresh, one at it
casts = 0
LaserFan.write(fan, l, frameOf(ownX, 1, BASE), colours, VALUES.refresh / 2)
check(casts == 0, "a still beam doesn't cast before the refresh")
LaserFan.write(fan, l, frameOf(ownX, 1, BASE), colours, VALUES.refresh / 2)
check(casts == BEAMS, `a still beam casts at the refresh ({casts})`)

-- moved: x 0 puts every end at the fan's centre yaw, at the built rise and reach
casts = 0
LaserFan.write(fan, l, frameOf(zeroX, 1, ACCENT), colours, 1 / 60)
check(casts == BEAMS - 1, "a moved beam casts (the middle ray is at x 0 already)")
local centred = true
for _, b in beams do
	local p = b.Attachment1.Position
	centred = centred and near(p.Z, 0) and near(p.X, REACH) and near(p.Y, RISE)
end
check(centred, "at x 0 every end is at the fan's centre yaw, at its built rise and reach")
check(
	near(beams[1].Color.Color.R, VIOLET.x) and near(beams[1].Color.Color.B, VIOLET.z),
	"an accent ray takes the accent"
)
local violet = beams[1].Color
check(beams[2].Color == violet, "a colour's ColorSequence is made once")

-- a hit shortens a beam, within the step isn't written
hitAt = 20
LaserFan.write(fan, l, frameOf(zeroX, 1, ACCENT), colours, VALUES.refresh)
check(near(lengthOf(beams[1]), 20), "a hit shortens the beam to it")
local unit = Vector3Mock.new(REACH, RISE, 0).Unit
check((beams[1].Attachment1.Position - unit * 20).Magnitude < NEAR, "the shortened end stays on the built line")
hitAt = 20 + VALUES.step / 2
LaserFan.write(fan, l, frameOf(zeroX, 1, ACCENT), colours, VALUES.refresh)
check(near(lengthOf(beams[1]), 20), "a length within the step isn't written")
hitAt = 20 + VALUES.step * 2
LaserFan.write(fan, l, frameOf(zeroX, 1, ACCENT), colours, VALUES.refresh)
check(near(lengthOf(beams[1]), 20 + VALUES.step * 2), "a length past the step is written")

-- dark: no cast, off, ends kept; the next lit frame casts though x is the same
hitAt = nil
casts = 0
local kept = beams[1].Attachment1.Position
LaserFan.write(fan, l, frameOf(zeroX, 0, BASE), colours, 1)
check(casts == 0 and beams[1].Enabled == false, "a dark beam doesn't cast and is off")
check(beams[1].Attachment1.Position == kept, "a dark beam keeps its end")
LaserFan.write(fan, l, frameOf(zeroX, 1, BASE), colours, 1 / 60)
check(casts == BEAMS and beams[1].Enabled == true, "its first lit frame casts again")
casts = 0
LaserFan.write(fan, l, frameOf(zeroX, 1, BASE), colours, 1 / 60)
LaserFan.dark(fan, l)
check(beams[1].Enabled == false, "dark turns every beam off")
LaserFan.write(fan, l, frameOf(zeroX, 1, BASE), colours, 1 / 60)
check(casts == BEAMS, "after dark the next lit frame casts")

-- rest
hitAt = 5
LaserFan.write(fan, l, frameOf(zeroX, 1, BASE), colours, VALUES.refresh)
LaserFan.rest(fan, l)
local back = true
for k, b in beams do
	back = back and b.Enabled == false and (b.Attachment1.Position - builtEnds[k]).Magnitude < NEAR
end
check(back, "rest puts every beam off and every end back")
hitAt = nil
casts = 0
beams[1].Color = nil
LaserFan.write(fan, l, frameOf(ownX, 1, BASE), colours, 1 / 60)
check(casts == BEAMS and beams[1].Color ~= nil, "after rest the first lit frame casts and writes the colour")

-- the lens, ECLIPSE's rule: its brightest lit beam's level, the accent while a lit beam shows it, else white
do
	local lensModel, lensBeams = laser("LaserLens")
	local lensFan = newFan(nil)
	local fixture = LaserFan.bind(lensFan, lensModel)
	assert(fixture ~= nil, "the lens's laser binds")
	local lens = fixture.unit.lens
	local builtT, builtColour = lens.Transparency, lens.Color
	local function isColour(c: ShowTypes.Vec3): boolean
		return near(lens.Color.R, c.x) and near(lens.Color.G, c.y) and near(lens.Color.B, c.z)
	end
	LaserFan.dark(lensFan, fixture)
	check(
		near(lens.Transparency, VALUES.dim) and lens.Color == builtColour,
		"dark before any frame: dim, the colour as built"
	)
	LaserFan.write(lensFan, fixture, frameOf(ownX, 0.5, BASE), colours, 1 / 60)
	check(near(lens.Transparency, VALUES.dim * 0.5), "the lens lights as its beams' level")
	check(isColour(WHITE), "white rays: a white lens")
	local mixed = frameOf(ownX, 1, BASE)
	mixed.rays[2].role = ACCENT
	mixed.rays[2].intensity = 0.25
	LaserFan.write(lensFan, fixture, mixed, colours, 1 / 60)
	check(near(lens.Transparency, 0), "the brightest lit beam sets the lens")
	check(isColour(VIOLET), "any lit accent beam: the accent")
	local dimAccent = frameOf(ownX, 1, BASE)
	dimAccent.rays[2].role = ACCENT
	dimAccent.rays[2].intensity = 0
	LaserFan.write(lensFan, fixture, dimAccent, colours, 1 / 60)
	check(isColour(WHITE), "an accent beam that's dark doesn't tone a lit lens")
	LaserFan.write(lensFan, fixture, frameOf(ownX, 0, ACCENT), colours, 1 / 60)
	check(near(lens.Transparency, VALUES.dim) and isColour(VIOLET), "none lit, an accent role: dim in the accent")
	VenueColours.frame(colours, ACCENT_A, nil, false)
	LaserFan.write(lensFan, fixture, frameOf(ownX, 1, ACCENT), colours, 1 / 60)
	check(isColour(WHITE), "an accent ray the level shows white: a white lens")
	VenueColours.frame(colours, ACCENT_A, nil, true)
	LaserFan.write(lensFan, fixture, frameOf(ownX, 1, ACCENT), colours, 1 / 60)
	check(isColour(VIOLET), "the accent back on its next frame")

	-- a bind during the show reads no written value as built
	lensBeams[1].Width0 = 99
	local again = LaserFan.bind(lensFan, lensModel, fixture)
	assert(again ~= nil, "the laser binds again")
	check(
		again.unit.builtT == builtT and again.unit.builtColour == builtColour,
		"a bind mid-show keeps the lens as built"
	)
	check(again.unit.beams[1].w0 == fixture.unit.beams[1].w0, "a bind mid-show keeps the beam's built width")
	LaserFan.write(lensFan, again, frameOf(ownX, 1, ACCENT), colours, 1 / 60)
	check(near(lensBeams[1].Width0, 2 * VALUES.width * 0.5) and isColour(VIOLET), "and it writes on from those")

	LaserFan.dark(lensFan, again)
	local off = true
	for _, b in lensBeams do
		off = off and b.Enabled == false
	end
	check(
		off and near(lens.Transparency, VALUES.dim) and isColour(WHITE),
		"dark: every beam off, the lens dim in white"
	)
	LaserFan.write(lensFan, again, frameOf(ownX, 1, ACCENT), colours, 1 / 60)
	check(near(lens.Transparency, 0) and isColour(VIOLET), "lit again the lens follows")

	LaserFan.rest(lensFan, again)
	check(lens.Transparency == builtT and lens.Color == builtColour, "rest: the lens's Transparency and Color as built")
	check(lensBeams[1].Width0 == 2 and lensBeams[1].Width1 == 1, "rest: the beam's widths as built")
	LaserFan.write(lensFan, again, frameOf(ownX, 1, ACCENT), colours, 1 / 60)
	check(isColour(VIOLET) and near(lens.Transparency, 0), "after rest the next frame writes the lens again")
end

-- the limit: only with no hit, and it shortens
local limit = BeamLimit.new({
	rings = {},
	polygons = {},
	zMax = 1000,
	ground = 0,
	inside = function()
		return false
	end,
	centreX = AT.X,
	centreY = -AT.Z,
	floorZ = -1000,
	zTop = 2000,
})
local limited = newFan(table.freeze({
	bands = limit.bands,
	polygons = limit.polygons,
	inside = limit.inside,
	centreX = limit.centreX,
	centreZ = limit.centreZ,
	radius = REACH / 2,
	topY = limit.topY,
	floorY = limit.floorY,
	ceilY = limit.ceilY,
}))
local limitedModel, limitedBeams = laser("LaserB")
local b2 = LaserFan.bind(limited, limitedModel)
LaserFan.write(limited, b2, frameOf(zeroX, 1, BASE), colours, 1 / 60)
check(near(lengthOf(limitedBeams[1]), FULL / 2), "with no hit the limit stops the beam at the footprint's radius")
hitAt = FULL - 1
LaserFan.write(limited, b2, frameOf(zeroX, 1, BASE), colours, VALUES.refresh)
check(near(lengthOf(limitedBeams[1]), FULL - 1), "a hit past the limit is the hit: the limit reads only a no hit")

-- ---------------------------------------------------------------- the scan
local rad = math.rad
local CLASSES: LaserScan.Classes = {
	out = { pan = rad(60), high = rad(40), curve = 1 },
	down = { pan = rad(60), high = rad(30), curve = 1 },
	inward = { pan = rad(45), high = rad(35), curve = 1 },
}
local NAMES: LaserScan.Names = { Out = "O", Wall = "W", Speaker = "S", Down = "D" }
check(
	LaserScan.window(CLASSES, NAMES, "O") == CLASSES.out
		and LaserScan.window(CLASSES, NAMES, "D") == CLASSES.down
		and LaserScan.window(CLASSES, NAMES, "W") == CLASSES.inward
		and LaserScan.window(CLASSES, NAMES, "S") == CLASSES.inward
		and LaserScan.window(CLASSES, NAMES, "?") == nil,
	"each aim names its class's window, an unknown one none"
)
check(
	near(LaserScan.pitch(CLASSES.out, rad(-10), 0), rad(-10))
		and near(LaserScan.pitch(CLASSES.out, rad(-10), 1), rad(40))
		and near(LaserScan.pitch(CLASSES.out, rad(-10), 0.5), rad(15))
		and near(LaserScan.pitch({ pan = 0, high = rad(40), curve = 2 }, rad(-10), 0.5), rad(2.5))
		and near(LaserScan.pitch({ pan = 0, high = rad(-20), curve = 1 }, rad(-10), 0.5), rad(-10)),
	"y climbs from the low to the window's high by its curve, and a high under the low holds at the low"
)
-- the bowl's centre: 100 along plan +y (world -Z) of AT, so the bearing is a quarter turn
local REACH_SCAN = 200
local WALL_R = 200
local PLAN: LaserScan.Plan = {
	Root = { z = 0 },
	Production = {
		Names = { LaserAim = NAMES },
		Fixtures = {
			{ BindingKey = "ScanO", Aim = "O", Pylon = 0 },
			{ BindingKey = "ScanD", Aim = "D", Pylon = 0 },
			{ BindingKey = "ScanS", Aim = "S", Pylon = 0 },
			{ BindingKey = "Turned", Aim = "O", Pylon = 0 },
			{ BindingKey = "NoClass", Aim = "?", Pylon = 0 },
		},
		Spots = { Floor = { Centre = { x = AT.X, y = -AT.Z + 100, z = 0 } } },
		-- the wall 200 from the centre: 300 straight on from the lens, whose lowest aim there is 10 degrees down
		LaserWall = { R = WALL_R, Z = AT.Y - (WALL_R + 100) * math.tan(rad(10)) },
		Pylons = {},
	},
}
local SCAN_VALUES = table.clone(VALUES) :: any
SCAN_VALUES.scan, SCAN_VALUES.reach = CLASSES, REACH_SCAN
local scanFan = LaserFan.new({
	values = SCAN_VALUES,
	seq = seq,
	paramsFor = function(_: string): any
		return PARAMS
	end,
	plan = PLAN,
	warn = warnOnce,
})
table.clear(warnings)
hitAt = nil
-- the frame with every ray at x and y
local function scanFrame(x: number, y: number): any
	local rays = {}
	for k = 1, BEAMS do
		rays[k] = { x = x, y = y, intensity = 1, role = BASE, valid = true }
	end
	return { projectorId = "", rays = rays, brightness = 1, width = 1 } :: any
end
-- the beam's end's world direction and length from the lens at AT, whatever the lens's turn
local function worldOf(lens: any, b: any): (any, number)
	local v = lens.CFrame:VectorToWorldSpace(b.Attachment1.Position)
	return v.Unit, v.Magnitude
end
local function bearingOf(d: any): number
	return math.atan2(-d.Z, d.X)
end
local QUARTER = math.pi / 2
local scanModel, scanBeams = laser("ScanO")
local s = LaserFan.bind(scanFan, scanModel)
check(s ~= nil and s.scan ~= nil, "a laser with a class binds a scan")
local scanLens = scanModel:FindFirstChild(R.Lens)
LaserFan.write(scanFan, s, scanFrame(0, 0.2), colours, 1 / 60)
local d0, len0 = worldOf(scanLens, scanBeams[1])
check(near(bearingOf(d0), QUARTER), "x 0 pans at the bowl's centre, not the built fan")
check(near(math.asin(d0.Y), rad(0)), "y 0.2 on Out's window is level")
check(near(len0, REACH_SCAN), "with no hit a level beam runs to the reach, past its built length")
LaserFan.write(scanFan, s, scanFrame(1, 1), colours, 1 / 60)
local d1 = worldOf(scanLens, scanBeams[1])
check(near(bearingOf(d1), QUARTER + rad(60)) and near(math.asin(d1.Y), rad(40)), "x 1 and y 1 reach the window's ends")
LaserFan.write(scanFan, s, scanFrame(-1, 1), colours, 1 / 60)
check(near(bearingOf((worldOf(scanLens, scanBeams[2]))), QUARTER - rad(60)), "x -1 pans the other way")
-- a turned lens: the world aim is the same, only the attachment's lens-space place differs
local turnedModel, turnedBeams = laser("Turned")
local turnedLens = turnedModel:FindFirstChild(R.Lens)
turnedLens.CFrame = CFrameMock.new(AT.X, AT.Y, AT.Z) * CFrameMock.Angles(0, 1.1, 0)
local turned = LaserFan.bind(scanFan, turnedModel)
LaserFan.write(scanFan, turned, scanFrame(0.5, 0.5), colours, 1 / 60)
LaserFan.write(scanFan, s, scanFrame(0.5, 0.5), colours, 1 / 60)
local dTurned = worldOf(turnedLens, turnedBeams[1])
local dStraight = worldOf(scanLens, scanBeams[1])
check((dTurned - dStraight).Magnitude < 1e-5, "a lens built facing anywhere fires the same world aim")
check((turnedLens.CFrame.Position - AT).Magnitude < NEAR, "the lens isn't moved")
-- the classes differ
local downModel, downBeams = laser("ScanD")
local down = LaserFan.bind(scanFan, downModel)
local speakerModel, speakerBeams = laser("ScanS")
local speaker = LaserFan.bind(scanFan, speakerModel)
LaserFan.write(scanFan, down, scanFrame(1, 1), colours, 1 / 60)
LaserFan.write(scanFan, speaker, scanFrame(1, 1), colours, 1 / 60)
local dDown = worldOf(downModel:FindFirstChild(R.Lens), downBeams[1])
local dSpeaker = worldOf(speakerModel:FindFirstChild(R.Lens), speakerBeams[1])
check(near(math.asin(dDown.Y), rad(30)), "a Down laser's high is its own")
check(
	near(bearingOf(dSpeaker), QUARTER + rad(45)) and near(math.asin(dSpeaker.Y), rad(35)),
	"a Speaker laser has the inward window and pans off its speaker"
)
-- the lowest aim: its line meets the wall at the wall's height, on any yaw; it runs the reach with no hit, a nearer hit
-- stops it, and it still sweeps
LaserFan.write(scanFan, down, scanFrame(0, 0), colours, 1 / 60)
local dLow, downRun = worldOf(downModel:FindFirstChild(R.Lens), downBeams[1])
check(near(math.asin(dLow.Y), rad(-10)) and near(downRun, REACH_SCAN), "at y 0 a beam aims at the wall's top, 10 down")
LaserFan.write(scanFan, down, scanFrame(1, 0), colours, 1 / 60)
local dAside = worldOf(downModel:FindFirstChild(R.Lens), downBeams[1])
check(math.asin(dAside.Y) < rad(-10), "panned aside the wall is nearer, so the aim is steeper")
check(near(LaserScan.lowest(300, 0, 0, 0, 0, 0, WALL_R, 0), 0), "a lens past the wall aims no lower than level")
local rays: { number } = {}
rawset(Mock.workspace, "Raycast", function(_, from: any, ray: any, _: any): any
	table.insert(rays, ray.Magnitude)
	return if hitAt ~= nil and hitAt <= ray.Magnitude then { Position = from + ray.Unit * hitAt } else nil
end)
hitAt = 7
LaserFan.write(scanFan, down, scanFrame(0.32, 0), colours, 1 / 60)
local _, nearHit = worldOf(downModel:FindFirstChild(R.Lens), downBeams[1])
check(near(nearHit, 7) and near(rays[1], REACH_SCAN), "the cast runs the reach and a hit shortens the beam")
hitAt = nil
LaserFan.write(scanFan, down, scanFrame(0.33, 0), colours, 1 / 60)
local before1 = downBeams[1].Attachment1.Position
LaserFan.write(scanFan, down, scanFrame(0.7, 0), colours, 1 / 60)
local after1 = downBeams[1].Attachment1.Position
check((after1 - before1).Magnitude > 1, "a beam at its lowest aim keeps sweeping")
-- casts: y alone casts; a still beam writes nothing before the refresh, and casts at it; rest forgets y
table.clear(rays)
LaserFan.write(scanFan, s, scanFrame(0.5, 0.75), colours, 1 / 60)
check(#rays == BEAMS, "a y alone casts every beam")
table.clear(rays)
local kept1 = scanBeams[1].Attachment1.Position
LaserFan.write(scanFan, s, scanFrame(0.5, 0.75), colours, VALUES.refresh / 2)
check(
	#rays == 0 and scanBeams[1].Attachment1.Position == kept1,
	"a still beam neither casts nor writes before the refresh"
)
LaserFan.write(scanFan, s, scanFrame(0.5, 0.75), colours, VALUES.refresh)
check(
	#rays == BEAMS and scanBeams[1].Attachment1.Position == kept1,
	"at the refresh it casts, and an unchanged length writes nothing"
)
LaserFan.rest(scanFan, s)
table.clear(rays)
LaserFan.write(scanFan, s, scanFrame(0.5, 0.75), colours, 1 / 60)
check(#rays == BEAMS and scanBeams[1].Enabled == true, "after rest the same ray casts again")
-- a row with no class: warned once, the built fan; with no plan row at all too
table.clear(warnings)
local noClassModel = laser("NoClass")
local noClass = LaserFan.bind(scanFan, noClassModel)
check(noClass.scan == nil and #warnings == 1, "a row with no scan class runs its built fan, warned once")
local noRow = LaserFan.bind(scanFan, (laser("NoRow")))
check(noRow.scan == nil and #warnings == 2, "a laser with no row runs its built fan, warned once")
-- y is unread on the built fan
local builtModel, builtBeams = laser("LaserC")
local builtFan = LaserFan.bind(fan, builtModel)
table.clear(rays)
LaserFan.write(fan, builtFan, frameOf(zeroX, 1, BASE), colours, 1 / 60)
table.clear(rays)
local built1 = builtBeams[1].Attachment1.Position
local yMoved = frameOf(zeroX, 1, BASE)
for _, ray in yMoved.rays do
	ray.y = 0.9
end
LaserFan.write(fan, builtFan, yMoved, colours, 1 / 60)
check(#rays == 0 and builtBeams[1].Attachment1.Position == built1, "on the built fan y neither casts nor moves a beam")

-- a coloured beam's Brightness: values.brightnessColour for a colour, values.brightness for the palette's white
local COLOUR_BRIGHT, WHITE_BRIGHT = 4, 10000
local colourFan = LaserFan.new({
	values = {
		laserT = VALUES.laserT,
		brightness = WHITE_BRIGHT,
		brightnessColour = COLOUR_BRIGHT,
		width = VALUES.width,
		steps = VALUES.steps,
		dim = VALUES.dim,
	},
	seq = seq,
	paramsFor = function(_name: string): any
		return PARAMS
	end,
	warn = warnOnce,
})
local colourModel, colourBeams = laser("LaserColour")
local colourLaser = LaserFan.bind(colourFan, colourModel)
assert(colourLaser ~= nil, "the colour laser binds")
local function brightnessOf(role: RoomTypes.ColourRole): number
	local f = frameOf(zeroX, 1, role)
	f.brightness = 1
	LaserFan.write(colourFan, colourLaser, f, colours, 1 / 60)
	return colourBeams[1].Brightness
end
check(near(brightnessOf(ACCENT), COLOUR_BRIGHT), "a coloured ray writes the colour brightness")
check(near(brightnessOf(RoomNames.ColourRole.ImpactWhite), WHITE_BRIGHT), "a white ray writes the full brightness")
-- a quiet frame: a coloured beam keeps its cap and its level fades it through the Transparency; white takes the share
local QUIET_SHARE, QUIET_LEVEL = 0.001, 0.5
local quiet = frameOf(zeroX, QUIET_LEVEL, ACCENT)
quiet.brightness = QUIET_SHARE
LaserFan.write(colourFan, colourLaser, quiet, colours, 1 / 60)
check(near(colourBeams[1].Brightness, COLOUR_BRIGHT), "a coloured ray keeps its brightness in a quiet frame")
check(
	colourBeams[1].Enabled and colourBeams[1].Transparency.level == QUIET_LEVEL,
	"a coloured ray's level still fades it, through its Transparency"
)
local quietWhite = frameOf(zeroX, QUIET_LEVEL, RoomNames.ColourRole.ImpactWhite)
quietWhite.brightness = QUIET_SHARE
LaserFan.write(colourFan, colourLaser, quietWhite, colours, 1 / 60)
check(near(colourBeams[1].Brightness, WHITE_BRIGHT * QUIET_SHARE), "a white ray takes the frame's brightness share")
VenueColours.frame(colours, ACCENT_A, nil, false)
check(near(brightnessOf(ACCENT), WHITE_BRIGHT), "an accent ray the level shows white writes the full brightness")
VenueColours.frame(colours, ACCENT_A, nil, true)

-- a level's look (LaserFan.looks, LaserFan.look): its transparency, width and sweep over the scan, the brightness kept
local LOOK_CLUB = { LaserT = 0.2, LaserWidth = 1, SweepScale = 1 }
local LOOK_HARD = { LaserT = 0.1, LaserWidth = 1.5, SweepScale = 1.5 }
local LOOK_SCALE, LOOK_FAN_HALF, LOOK_SWEEP = 5, 25, 20
local lookValues = table.clone(SCAN_VALUES) :: any
lookValues.width = LOOK_CLUB.LaserWidth * LOOK_SCALE
lookValues.looks = LaserFan.looks(lookValues, { Hard = LOOK_HARD }, LOOK_CLUB, LOOK_SCALE, LOOK_FAN_HALF, LOOK_SWEEP)
local lookFan = LaserFan.new({
	values = lookValues,
	seq = seq,
	paramsFor = function(_: string): any
		return PARAMS
	end,
	plan = PLAN,
	warn = warnOnce,
})
local lookModel, lookBeams = laser("ScanO")
local lookLens = lookModel:FindFirstChild(R.Lens)
local lookLaser = LaserFan.bind(lookFan, lookModel)
assert(lookLaser ~= nil, "the look's laser binds")
-- the same frame every time: only the look moves
local lookFrame = scanFrame(1, 0.2)
local function lookWrite()
	LaserFan.write(lookFan, lookLaser, lookFrame, colours, 1 / 60)
end
lookWrite()
local clubBearing = bearingOf((worldOf(lookLens, lookBeams[1])))
local clubWidth, clubBright = lookBeams[1].Width0, lookBeams[1].Brightness
check(near(clubBearing, QUARTER + rad(60)) and lookBeams[1].Transparency.t == LOOK_CLUB.LaserT, "no look: the values'")
table.clear(rays)
LaserFan.look(lookFan, "Hard")
lookWrite()
local share = (LOOK_FAN_HALF + LOOK_SWEEP * LOOK_HARD.SweepScale) / (LOOK_FAN_HALF + LOOK_SWEEP * LOOK_CLUB.SweepScale)
check(lookBeams[1].Transparency.t == LOOK_HARD.LaserT, "a look's transparency lands with the level unchanged")
check(near(lookBeams[1].Width0 / clubWidth, LOOK_HARD.LaserWidth), "a look's width, the scale kept")
check(lookBeams[1].Brightness == clubBright, "a look keeps the brightness")
check(
	near(bearingOf((worldOf(lookLens, lookBeams[1]))), QUARTER + rad(60) * share) and #rays == BEAMS,
	"a look's sweep moves a still ray's aim by ECLIPSE's span, casting each beam again"
)
table.clear(rays)
LaserFan.look(lookFan, "Hard")
lookWrite()
check(#rays == 0, "the same look changes nothing")
LaserFan.look(lookFan, "NoSuchLevel")
lookWrite()
check(
	lookBeams[1].Transparency.t == LOOK_CLUB.LaserT
		and near(bearingOf((worldOf(lookLens, lookBeams[1]))), clubBearing)
		and lookBeams[1].Width0 == clubWidth,
	"a level with no look (Club): back to the values'"
)

-- a frame's shape: two towers' worth of plan, the lens at AT on tower 1
do
	local Z_WALL, Z_TOP, ROOT = 10, 50, 100
	-- the fan's low end at the share below, from the plan's floor at 0
	local Z_LOW = Z_TOP * 0.5
	local NEAR_COLUMN = { x = AT.X + 30, y = -AT.Z + 40, z = Z_TOP }
	local plan = table.clone(PLAN) :: any
	plan.Root = { z = ROOT }
	plan.Production = table.clone(PLAN.Production)
	plan.Production.LaserWall = { R = WALL_R, Z = Z_WALL }
	plan.Production.Fixtures = {
		{ BindingKey = "Tower", Aim = "W", Pylon = 1 },
		{ BindingKey = "Ring", Aim = "O", Pylon = 0 },
	}
	plan.Production.Pylons = {
		{ Index = 1, Columns = { { x = AT.X, y = -AT.Z, z = Z_TOP } } },
		{
			Index = 2,
			Columns = { { x = AT.X + 300, y = -AT.Z + 400, z = Z_TOP }, NEAR_COLUMN },
		},
	}
	local values = table.clone(VALUES) :: any
	values.brightnessColour = 7
	values.scan = CLASSES
	values.shapes = { topShare = 0.5, past = 1, perTower = 1 } :: TowerShapes.Values
	local function shapeFan(fanValues: any): any
		return LaserFan.new({
			values = fanValues,
			seq = seq,
			paramsFor = function(_: string): any
				return PARAMS
			end,
			plan = plan,
			warn = warnOnce,
		})
	end
	local shapeF = shapeFan(values)
	local towerModel, towerBeams = laser("Tower")
	local towerLaser = LaserFan.bind(shapeF, towerModel)
	assert(towerLaser ~= nil, "the tower's laser binds")
	local function shaped(level: number, white: boolean, offset: number?): any
		local f = frameOf(ownX, 1, BASE)
		f.shape = { offset = if offset ~= nil then offset else 1, level = level, white = white }
		return f
	end
	-- the beam's end from the lens's origin, in the world
	local function endOf(k: number): any
		return towerBeams[k].Attachment1.Position
	end
	-- the line to height z on the near column, from the lens
	local function lineTo(z: number): any
		return Vector3Mock.new(NEAR_COLUMN.x - AT.X, ROOT + z - AT.Y, -NEAR_COLUMN.y - AT.Z)
	end
	local function onLine(k: number, z: number): boolean
		local want = lineTo(z)
		local got = endOf(k)
		return (got - want.Unit * (want.Magnitude + 1)).Magnitude < 1e-6
	end
	rawset(Mock.workspace, "Raycast", function(_, from: any, ray: any, _: any): any
		casts += 1
		return if hitAt ~= nil then { Position = from + ray.Unit * hitAt } else nil
	end)
	hitAt, casts = nil, 0
	table.clear(warnings)
	table.clear(seen)
	LaserFan.write(shapeF, towerLaser, shaped(1, false), colours, 1 / 60)
	check(
		towerBeams[1].Enabled and onLine(1, Z_LOW) and #warnings == 0,
		"a shape aims beam 1 at the near column's low end, past it by past, unclipped, whatever its ray says"
	)
	check(onLine(BEAMS, Z_TOP), "the last beam at the column's top")
	check(casts == BEAMS, "its first lit frame casts every beam")
	check(towerBeams[1].Brightness == values.brightnessColour, "the accent takes the coloured brightness")
	check(
		near(towerLaser.unit.lens.Color.R, VIOLET.x) and near(towerLaser.unit.lens.Color.B, VIOLET.z),
		"the lens follows the accent"
	)
	casts = 0
	LaserFan.write(shapeF, towerLaser, shaped(1, false), colours, 1 / 60)
	check(casts == 0, "a still shape doesn't cast before the refresh")
	LaserFan.write(shapeF, towerLaser, shaped(1, false), colours, values.refresh)
	check(casts == BEAMS, "and casts at it")
	casts = 0
	LaserFan.write(shapeF, towerLaser, shaped(1, false, 2), colours, 1 / 60)
	check(casts == BEAMS and not onLine(BEAMS, Z_TOP), "a new target casts and moves the beams")
	hitAt = 5
	LaserFan.write(shapeF, towerLaser, shaped(1, false), colours, 1 / 60)
	check(near(endOf(1).Magnitude, 5), "a hit stops the beam")
	hitAt = nil
	LaserFan.write(shapeF, towerLaser, shaped(1, true), colours, 1 / 60)
	check(
		towerBeams[1].Brightness == VALUES.brightness * 2 and near(towerLaser.unit.lens.Color.G, WHITE.y),
		"white on the refire: the white brightness, a white lens"
	)
	casts = 0
	LaserFan.write(shapeF, towerLaser, shaped(0, false), colours, 1 / 60)
	check(not towerBeams[1].Enabled and casts == 0, "level 0 cuts every beam with no cast")
	LaserFan.write(shapeF, towerLaser, shaped(1, false), colours, 1 / 60)
	check(towerBeams[1].Enabled and casts == BEAMS, "the refire casts again")
	LaserFan.write(shapeF, towerLaser, frameOf(ownX, 1, BASE), colours, 1 / 60)
	local rayEnd = endOf(1)
	check(not onLine(1, Z_LOW), "a frame with no shape: the ray takes the beam back")
	casts = 0
	LaserFan.write(shapeF, towerLaser, shaped(1, false), colours, 1 / 60)
	check(casts == BEAMS and endOf(1) ~= rayEnd, "and the same shape takes it again, casting")

	local ringModel, ringBeams = laser("Ring")
	local ring = LaserFan.bind(shapeF, ringModel)
	assert(ring ~= nil, "the ring's laser binds")
	for _ = 1, 2 do
		LaserFan.write(shapeF, ring, shaped(1, false), colours, 1 / 60)
	end
	check(not ringBeams[1].Enabled and #warnings == 1, "a laser with no tower stays dark, warned once")
	table.clear(warnings)
	table.clear(seen)
	local noShapes = table.clone(values)
	noShapes.shapes = nil
	local bare = shapeFan(noShapes)
	local bareModel, bareBeams = laser("Tower")
	local bareLaser = LaserFan.bind(bare, bareModel)
	assert(bareLaser ~= nil, "the laser binds")
	for _ = 1, 2 do
		LaserFan.write(bare, bareLaser, shaped(1, false), colours, 1 / 60)
	end
	check(not bareBeams[1].Enabled and #warnings == 1, "a fan with no shape values stays dark, warned once")
	table.clear(warnings)
	table.clear(seen)
end

-- the engine's frames (writeEngine)
do
	local LaserNames = require("../../client/Show/Laser/LaserNames")
	local engineFan = newFan(nil)
	table.clear(warnings)
	table.clear(seen)
	local engineModel, engineBeams = laser("EngineA")
	local e = LaserFan.bind(engineFan, engineModel)
	assert(e ~= nil, "the laser binds")
	local pair: LaserNames.ColourPair = { hero = ACCENT_A, accent = ACCENT_A }
	local function beam(on: boolean, dx: number, dy: number, dz: number, colour: LaserNames.Colour): any
		return { lit = on, bright = 1, colour = colour, flash = false, x = 0, y = 0, z = 0, dx = dx, dy = dy, dz = dz }
	end
	local out = {
		beam(true, 1, 0, 0, LaserNames.Colour.Hero),
		beam(true, 0, 1, 0, LaserNames.Colour.White),
		beam(false, 1, 0, 0, LaserNames.Colour.Hero),
	}
	casts = 0
	LaserFan.writeEngine(engineFan, e, out, pair, colours, 1 / 60)
	local a1, a2 = engineBeams[1].Attachment1.Position, engineBeams[2].Attachment1.Position
	check(
		engineBeams[1].Enabled and near(a1.X, FULL) and near(a1.Y, 0) and near(a1.Z, 0),
		"an engine beam runs along its plan direction (plan +x is world +X), as long as built with no reach"
	)
	check(near(a2.X, 0) and near(a2.Z, -FULL), "plan +y is world -Z")
	check(not engineBeams[3].Enabled, "an unlit engine beam is dark")
	check(casts == 2, "the first lit frame casts each lit beam")
	casts = 0
	LaserFan.writeEngine(engineFan, e, out, pair, colours, 1 / 60)
	check(casts == 0, "a still engine beam doesn't cast again before the refresh")
	out[1] = beam(true, 0, 0, 1, LaserNames.Colour.Hero)
	LaserFan.writeEngine(engineFan, e, out, pair, colours, 1 / 60)
	local up = engineBeams[1].Attachment1.Position
	check(casts == 1 and near(up.Y, FULL), "a moved engine beam casts again, plan +z is world +Y")
	check(#warnings == 0, "an engine frame warns nothing")
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
