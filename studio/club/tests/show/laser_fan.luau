--!strict
-- Offline tests for the stadium's lasers on the one laser system (studio/club/client/LaserFan.luau), under seoul_mock's
-- instances with a stubbed workspace:Raycast: binding (beams by target number, a gap warned, no lens not a laser); an
-- engine beam (writeEngine) along its plan direction as the world's (plan +x world +X, plan +y world -Z, plan +z world +Y),
-- whatever the lens's turn; a lit beam's transparency, brightness (a coloured beam's own, a white beam's full), widths,
-- emission and colour (its role in the track's pair); casts on the first lit frame, on a moved direction and at the
-- refresh, none while still or dark; a hit shortens a beam; a length within the step isn't written; the streaming limit
-- only with no hit, and a beam's longest length the limit's reach (BeamLimit.reach); a ring laser aims from its lens
-- lowered by its ring's drop to the beam's target, and a riding beam (BeamOut.ride) from its built origin; the lens
-- follows the beams by ECLIPSE's rule (level and accent), dark dims it, a bind during the show keeps what was built; a
-- level's look (LaserFan.looks); rest puts ends, the lens and colours back. LaserScan's windows, pitch and lowest aim
-- (the engine's spans read them).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fan.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/BeamCast.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The laser and its
-- numbers are the test's own.
local fanSrc, systemSrc, castSrc = ...
local Mock = require("../../../context/tests/seoul_mock")
local BeamLimit = require("../../client/BeamLimit")
local BuildNames = require("../../../build/BuildNames")
local FixturePose = require("../../client/FixturePose")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserScan = require("../../client/LaserScan")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumRigNames = require("../../client/StadiumRigNames")
local VenueColours = require("../../client/VenueColours")
local VenueFrame = require("../../client/VenueFrame")
local BuildingFrame = require("../../../build/BuildingFrame")

local modules: { [string]: any } = {
	BeamLimit = BeamLimit,
	FixturePose = FixturePose,
	LaserScan = LaserScan,
	StadiumRigNames = StadiumRigNames,
	VenueColours = VenueColours,
	VenueFrame = VenueFrame,
	["Show/Laser/LaserDraw"] = LaserDraw,
	["Show/Laser/LaserNames"] = LaserNames,
	["Show/ShowTypes"] = ShowTypes,
	["../DalbitShared/BuildNames"] = BuildNames,
	-- the flare's values are the test's own (the laser and its numbers are), on Kit's path
	["../DalbitShared/Kit"] = { LaserEngine = { Engine = { Flare = { Bright = 2, WidthScale = 1.5, Beats = 1 / 4 } } } },
}
local FLARE = modules["../DalbitShared/Kit"].LaserEngine.Engine.Flare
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

-- a beam's built yaw
local function yawOf(k: number): number
	return -FAN_HALF + 2 * FAN_HALF * (k - 1) / (BEAMS - 1)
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
			local yaw = yawOf(k)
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
local VALUES = {
	laserT = 0.2,
	brightness = 3,
	brightnessColour = 1.5,
	width = 2,
	steps = 4,
	dim = 0.8,
	emission = 0.5,
	refresh = 0.25,
	step = 0.1,
}
local function seq(t: number, level: number): any
	return { t = t, level = level }
end
-- the venue's frame: the site's at a plan z 0 of world height 0 (the identity)
local PLACE = VenueFrame.place(BuildingFrame, { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
local function newFan(limit: BeamLimit.Limit?, ringOf: ((string) -> number?)?, values: any?): any
	return LaserFan.new({
		values = if values ~= nil then values else VALUES,
		seq = seq,
		paramsFor = function(name: string): any
			table.insert(paramNames, name)
			return PARAMS
		end,
		limit = limit,
		ringOf = ringOf,
		place = PLACE,
		warn = warnOnce,
	})
end
local fan = newFan(nil)
check(#warnings == 0, "a fan with a plan warns nothing")

-- binding
local model, beams = laser("LaserA")
local l = LaserFan.bind(fan, model)
check(l ~= nil and #l.beams == BEAMS, "a lens with an origin and numbered targets is a laser")
check(LaserFan.bind(fan, child("Model", "NoLens", nil)) == nil and #warnings == 0, "no lens: not a laser, no warning")
local gapModel = laser("LaserGap", 2)
check(LaserFan.bind(fan, gapModel) == nil and #warnings == 1, "a gap in the targets: no laser, warned once")
table.clear(warnings)

local WHITE: ShowTypes.Vec3 = { x = 1, y = 1, z = 1 }
local VIOLET: ShowTypes.Vec3 = { x = 0.5, y = 0, z = 1 }
local RED: ShowTypes.Vec3 = { x = 1, y = 0.1, z = 0.1 }
local ACCENT_A: RoomTypes.RoomAccent = RoomNames.Accent.AccentA :: RoomTypes.RoomAccent
local ACCENT_B: RoomTypes.RoomAccent = RoomNames.Accent.AccentB :: RoomTypes.RoomAccent
local colours = VenueColours.new({
	white = WHITE,
	blue = { x = 0, y = 0, z = 1 },
	accents = { [ACCENT_A] = VIOLET, [ACCENT_B] = RED },
}, { White = "White", Blue = "Blue", Accent = "Accent", Wash = "Wash" }, function() end)
VenueColours.frame(colours, ACCENT_A, nil, true)
local PAIR: LaserNames.ColourPair = { hero = ACCENT_A, accent = ACCENT_B }
local HERO: LaserNames.Colour = LaserNames.Colour.Hero
local ACCENT: LaserNames.Colour = LaserNames.Colour.Accent
local WHITE_ROLE: LaserNames.Colour = LaserNames.Colour.White

-- an engine beam lit at bright along the plan direction (dx, dy, dz), its target that step along it from the lens at AT
local function beamOut(bright: number, dx: number, dy: number, dz: number, colour: LaserNames.Colour): LaserDraw.BeamOut
	return {
		lit = bright > 0,
		bright = bright,
		colour = colour,
		flash = false,
		x = AT.X + dx,
		y = -AT.Z + dy,
		z = AT.Y + dz,
		dx = dx,
		dy = dy,
		dz = dz,
	}
end
-- every beam toward its built end (plan terms of the built line), at bright in colour
local function own(bright: number, colour: LaserNames.Colour): { LaserDraw.BeamOut }
	local out = {}
	for k = 1, BEAMS do
		local yaw = yawOf(k)
		out[k] = beamOut(bright, REACH * math.cos(yaw) / FULL, REACH * math.sin(yaw) / FULL, RISE / FULL, colour)
	end
	return out
end
-- every beam along one plan direction
local function along(
	bright: number,
	dx: number,
	dy: number,
	dz: number,
	colour: LaserNames.Colour
): { LaserDraw.BeamOut }
	local out = {}
	for k = 1, BEAMS do
		out[k] = beamOut(bright, dx, dy, dz, colour)
	end
	return out
end
local function lengthOf(b: any): number
	return b.Attachment1.Position.Magnitude
end
local function write(f: any, laserRecord: any, out: { LaserDraw.BeamOut }, dt: number)
	LaserFan.writeEngine(f, laserRecord, out, PAIR, colours, dt)
end

-- the first lit frame: along the built lines, built ends, casting each
local builtEnds = {}
for k, b in beams do
	builtEnds[k] = b.Attachment1.Position
end
write(fan, l, own(1, WHITE_ROLE), 1 / 60)
check(casts == BEAMS, `the first lit frame casts every beam ({casts})`)
check(paramNames[1] == "LaserA", "the params are asked for by the laser's name")
local atBuilt, lit = true, true
for k, b in beams do
	atBuilt = atBuilt and (b.Attachment1.Position - builtEnds[k]).Magnitude < NEAR
	lit = lit
		and b.Enabled == true
		and b.Transparency.t == VALUES.laserT
		and near(b.Brightness, VALUES.brightness)
		and near(b.Width0, 2 * VALUES.width)
		and near(b.Width1, 1 * VALUES.width)
		and b.LightEmission == VALUES.emission
		and near(b.Color.Color.R, WHITE.x)
end
check(atBuilt, "a beam along its built line with no hit and no limit ends at its built end")
check(lit, "a lit white beam's transparency, brightness, widths, emission and colour come from the values")
check(
	near(l.unit.lens.Transparency, 0) and near(l.unit.lens.Color.R, WHITE.x),
	"a lit white beam's lens: full, in white"
)

-- the plan's axes as the world's
write(fan, l, along(1, 1, 0, 0, HERO), 1 / 60)
local ex = beams[1].Attachment1.Position
check(near(ex.X, FULL) and near(ex.Y, 0) and near(ex.Z, 0), "plan +x is world +X")
write(fan, l, along(1, 0, 1, 0, HERO), 1 / 60)
local ey = beams[1].Attachment1.Position
check(near(ey.X, 0) and near(ey.Z, -FULL), "plan +y is world -Z")
write(fan, l, along(1, 0, 0, 1, HERO), 1 / 60)
local ez = beams[1].Attachment1.Position
check(near(ez.Y, FULL), "plan +z is world +Y")
-- a turned lens: the world aim is the same, only the attachment's lens-space place differs
do
	local turnedModel, turnedBeams = laser("Turned")
	local turnedLens = turnedModel:FindFirstChild(R.Lens)
	turnedLens.CFrame = CFrameMock.new(AT.X, AT.Y, AT.Z) * CFrameMock.Angles(0, 1.1, 0)
	local turned = LaserFan.bind(fan, turnedModel)
	write(fan, turned, along(1, 0.6, 0.8, 0, HERO), 1 / 60)
	local w = turnedLens.CFrame:VectorToWorldSpace(turnedBeams[1].Attachment1.Position).Unit
	check(near(w.X, 0.6) and near(w.Z, -0.8) and near(w.Y, 0), "a turned lens aims the beam the same in the world")
end

-- colour: the role in the track's pair
write(fan, l, own(1, HERO), 1 / 60)
check(near(beams[1].Color.Color.R, VIOLET.x) and near(beams[1].Color.Color.B, VIOLET.z), "a hero beam: the pair's hero")
check(near(beams[1].Brightness, VALUES.brightnessColour), "a coloured beam takes the coloured brightness")
local violet = beams[1].Color
check(beams[2].Color == violet, "a colour's ColorSequence is made once")
write(fan, l, own(1, ACCENT), 1 / 60)
check(near(beams[1].Color.Color.R, RED.x), "an accent beam: the pair's accent")
write(fan, l, own(0.5, WHITE_ROLE), 1 / 60)
check(
	beams[1].Transparency.level == FixturePose.level(0.5, VALUES.steps) and near(beams[1].Brightness, VALUES.brightness),
	"a beam's level steps its transparency; white keeps the full brightness"
)

-- a beam's own level (BeamOut.level: a calm fade, a flicker) steps its transparency as its bright does; nil is full
do
	local faded = own(1, WHITE_ROLE)
	faded[1].level = 0.5
	write(fan, l, faded, 1 / 60)
	check(
		beams[1].Transparency.level == FixturePose.level(0.5, VALUES.steps)
			and beams[2].Transparency.level == FixturePose.level(1, VALUES.steps),
		"a beam's own level scales its level; with none the beam is at its bright"
	)
end
-- a downbeat hit's flare (BeamOut.flare): brighter by Flare.Bright and wider by Flare.WidthScale at 1, none at nil or 0
do
	local flared = own(1, WHITE_ROLE)
	flared[1].flare = 1
	flared[2].flare = 0.5
	write(fan, l, flared, 1 / 60)
	local half = 1 + (FLARE.Bright - 1) / 2
	check(
		near(beams[1].Brightness, VALUES.brightness * FLARE.Bright)
			and near(beams[1].Width0, 2 * VALUES.width * FLARE.WidthScale)
			and near(beams[2].Brightness, VALUES.brightness * half)
			and near(beams[3].Brightness, VALUES.brightness)
			and near(beams[3].Width0, 2 * VALUES.width),
		"a flared beam is brighter and wider by the flare's share; an unflared beam keeps the values"
	)
	write(fan, l, own(1, WHITE_ROLE), 1 / 60)
	check(
		near(beams[1].Brightness, VALUES.brightness) and near(beams[1].Width0, 2 * VALUES.width),
		"a beam settles back to the values when its flare ends"
	)
end

-- still: no cast before the refresh, one at it
write(fan, l, own(1, WHITE_ROLE), 1 / 60)
casts = 0
write(fan, l, own(1, WHITE_ROLE), VALUES.refresh / 2)
check(casts == 0, "a still beam doesn't cast before the refresh")
write(fan, l, own(1, WHITE_ROLE), VALUES.refresh / 2)
check(casts == BEAMS, `a still beam casts at the refresh ({casts})`)
casts = 0
local moved = own(1, WHITE_ROLE)
moved[1] = beamOut(1, 1, 0, 0, WHITE_ROLE)
write(fan, l, moved, 1 / 60)
check(casts == 1, "only a moved beam casts")

-- a hit shortens a beam, within the step isn't written
hitAt = 20
write(fan, l, along(1, 1, 0, 0, WHITE_ROLE), VALUES.refresh)
check(near(lengthOf(beams[1]), 20), "a hit shortens the beam to it")
hitAt = 20 + VALUES.step / 2
write(fan, l, along(1, 1, 0, 0, WHITE_ROLE), VALUES.refresh)
check(near(lengthOf(beams[1]), 20), "a length within the step isn't written")
hitAt = 20 + VALUES.step * 2
write(fan, l, along(1, 1, 0, 0, WHITE_ROLE), VALUES.refresh)
check(near(lengthOf(beams[1]), 20 + VALUES.step * 2), "a length past the step is written")

-- dark: no cast, off, ends kept; the next lit frame casts though the direction is the same
hitAt = nil
casts = 0
local kept = beams[1].Attachment1.Position
write(fan, l, along(0, 1, 0, 0, WHITE_ROLE), 1)
check(casts == 0 and beams[1].Enabled == false, "an unlit beam doesn't cast and is off")
check(beams[1].Attachment1.Position == kept, "an unlit beam keeps its end")
write(fan, l, along(1, 1, 0, 0, WHITE_ROLE), 1 / 60)
check(casts == BEAMS and beams[1].Enabled == true, "its first lit frame casts again")
write(fan, l, { beamOut(1, 1, 0, 0, WHITE_ROLE) }, 1 / 60)
check(beams[1].Enabled and not beams[2].Enabled, "a beam the engine frame lacks is dark")
casts = 0
LaserFan.dark(fan, l)
check(beams[1].Enabled == false, "dark turns every beam off")
write(fan, l, along(1, 1, 0, 0, WHITE_ROLE), 1 / 60)
check(casts == BEAMS, "after dark the next lit frame casts")

-- rest
hitAt = 5
write(fan, l, along(1, 1, 0, 0, WHITE_ROLE), VALUES.refresh)
LaserFan.rest(fan, l)
local back = true
for k, b in beams do
	back = back and b.Enabled == false and (b.Attachment1.Position - builtEnds[k]).Magnitude < NEAR
end
check(back, "rest puts every beam off and every end back")
hitAt = nil
casts = 0
beams[1].Color = nil
write(fan, l, own(1, WHITE_ROLE), 1 / 60)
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
	write(lensFan, fixture, own(0.5, WHITE_ROLE), 1 / 60)
	check(near(lens.Transparency, VALUES.dim * 0.5), "the lens lights as its beams' level")
	check(isColour(WHITE), "white beams: a white lens")
	local mixed = own(1, WHITE_ROLE)
	mixed[2] = beamOut(0.25, 1, 0, 0, HERO)
	write(lensFan, fixture, mixed, 1 / 60)
	check(near(lens.Transparency, 0), "the brightest lit beam sets the lens")
	check(isColour(VIOLET), "any lit coloured beam: the accent")

	-- a bind during the show reads no written value as built
	lensBeams[1].Width0 = 99
	local again = LaserFan.bind(lensFan, lensModel, fixture)
	assert(again ~= nil, "the laser binds again")
	check(
		again.unit.builtT == builtT and again.unit.builtColour == builtColour,
		"a bind mid-show keeps the lens as built"
	)
	check(again.unit.beams[1].w0 == fixture.unit.beams[1].w0, "a bind mid-show keeps the beam's built width")
	write(lensFan, again, own(1, HERO), 1 / 60)
	check(near(lensBeams[1].Width0, 2 * VALUES.width) and isColour(VIOLET), "and it writes on from those")

	LaserFan.dark(lensFan, again)
	local off = true
	for _, b in lensBeams do
		off = off and b.Enabled == false
	end
	check(
		off and near(lens.Transparency, VALUES.dim) and isColour(WHITE),
		"dark: every beam off, the lens dim in white"
	)
	LaserFan.rest(lensFan, again)
	check(lens.Transparency == builtT and lens.Color == builtColour, "rest: the lens's Transparency and Color as built")
	check(lensBeams[1].Width0 == 2 and lensBeams[1].Width1 == 1, "rest: the beam's widths as built")
end

-- a level's look (LaserFan.looks, LaserFan.look): its transparency and width, the brightness kept
do
	local LOOK_HARD = { LaserT = 0.1, LaserWidth = 1.5 }
	local LOOK_SCALE = 5
	local lookValues = table.clone(VALUES) :: any
	lookValues.looks = LaserFan.looks(lookValues, { Hard = LOOK_HARD }, LOOK_SCALE)
	local lookFan = newFan(nil, nil, lookValues)
	local lookModel, lookBeams = laser("Look")
	local lookLaser = LaserFan.bind(lookFan, lookModel)
	write(lookFan, lookLaser, own(1, WHITE_ROLE), 1 / 60)
	local clubBright = lookBeams[1].Brightness
	check(lookBeams[1].Transparency.t == VALUES.laserT, "no look: the values'")
	casts = 0
	LaserFan.look(lookFan, "Hard")
	write(lookFan, lookLaser, own(1, WHITE_ROLE), 1 / 60)
	check(lookBeams[1].Transparency.t == LOOK_HARD.LaserT, "a look's transparency lands with the level unchanged")
	check(near(lookBeams[1].Width0, 2 * LOOK_HARD.LaserWidth * LOOK_SCALE), "a look's width, the scale kept")
	check(lookBeams[1].Brightness == clubBright, "a look keeps the brightness")
	check(casts == BEAMS, "a new look casts each beam again")
	LaserFan.look(lookFan, "NoSuchLevel")
	write(lookFan, lookLaser, own(1, WHITE_ROLE), 1 / 60)
	check(lookBeams[1].Transparency.t == VALUES.laserT, "a level with no look (Club): back to the values'")
end

-- the limit: only with no hit, it shortens, and a beam's longest length is its reach
do
	local RADIUS = REACH / 2
	local base = BeamLimit.new({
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
	local limit = table.freeze({
		bands = base.bands,
		polygons = base.polygons,
		inside = base.inside,
		centreX = base.centreX,
		centreZ = base.centreZ,
		radius = RADIUS,
		topY = base.topY,
		floorY = base.floorY,
		ceilY = base.ceilY,
	})
	local limited = newFan(limit)
	local limitedModel, limitedBeams = laser("LaserB")
	local b2 = LaserFan.bind(limited, limitedModel)
	write(limited, b2, along(1, 1, 0, 0, WHITE_ROLE), 1 / 60)
	check(near(lengthOf(limitedBeams[1]), RADIUS), "with no hit the limit stops the beam at the footprint's radius")
	local rays: { number } = {}
	rawset(Mock.workspace, "Raycast", function(_, from: any, ray: any, _: any): any
		table.insert(rays, ray.Magnitude)
		return if hitAt ~= nil and hitAt <= ray.Magnitude then { Position = from + ray.Unit * hitAt } else nil
	end)
	hitAt = RADIUS + 1
	write(limited, b2, along(1, 1, 0, 0, WHITE_ROLE), VALUES.refresh)
	check(near(lengthOf(limitedBeams[1]), RADIUS + 1), "a hit past the limit is the hit: the limit reads only a no hit")
	check(near(rays[1], BeamLimit.reach(limit)), "a beam's cast runs the limit's reach, past its built length")
	hitAt = nil
end

-- a ring laser: from its lens where the ripple holds it to the beam's target
do
	local DROP = 6
	local ringFan = newFan(nil, function(_: string): number?
		return 1
	end)
	local ringModel, ringBeams = laser("RingLaser")
	local ring = LaserFan.bind(ringFan, ringModel)
	local lens = ringModel:FindFirstChild(R.Lens)
	lens.CFrame = CFrameMock.new(AT.X, AT.Y - DROP, AT.Z)
	ringFan.drops = { DROP }
	-- a target 30 along plan +x, level with the built lens
	local target = beamOut(1, 30, 0, 0, WHITE_ROLE)
	target.dx = 1
	write(ringFan, ring, { target }, 1 / 60)
	local w = lens.CFrame:VectorToWorldSpace(ringBeams[1].Attachment1.Position).Unit
	local want = Vector3Mock.new(30, DROP, 0).Unit
	check(
		near(w.X, want.X) and near(w.Y, want.Y) and near(w.Z, want.Z),
		"a ring laser aims from its origin lowered by its ring's drop at the beam's target, so the beam still meets it"
	)
	-- a beam that rides (a still-aim figure's): its target drops with the ring, so its direction holds in the ring's frame
	local rideModel, rideBeams = laser("RideLaser")
	local rider = LaserFan.bind(ringFan, rideModel)
	local rideLens = rideModel:FindFirstChild(R.Lens)
	local riding = beamOut(1, 30, 0, 0, WHITE_ROLE)
	riding.dx, riding.ride = 1, true
	write(ringFan, rider, { riding }, 1 / 60)
	local before = rideLens.CFrame:VectorToWorldSpace(rideBeams[1].Attachment1.Position).Unit
	rideLens.CFrame = CFrameMock.new(AT.X, AT.Y - DROP, AT.Z)
	write(ringFan, rider, { riding }, 1 / 60)
	local after = rideLens.CFrame:VectorToWorldSpace(rideBeams[1].Attachment1.Position).Unit
	check(
		near(before.X, 1) and near(before.Y, 0) and near(after.X, 1) and near(after.Y, 0) and near(after.Z, 0),
		"a riding beam on a ring laser keeps its direction as the ring drops (its target drops with the ring)"
	)
	local plain = newFan(nil)
	local plainModel, plainBeams = laser("PlainLaser")
	local p = LaserFan.bind(plain, plainModel)
	plainModel:FindFirstChild(R.Lens).CFrame = CFrameMock.new(AT.X, AT.Y - DROP, AT.Z)
	write(plain, p, { target }, 1 / 60)
	local pw = plainBeams[1].Attachment1.Position.Unit
	check(near(pw.X, 1) and near(pw.Y, 0), "a laser on no ring aims along the beam's own direction")
end

-- LaserScan: the classes' windows, a window's pitch and the lowest aim (the engine's spans for today's classes)
do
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
	check(near(LaserScan.lowest(300, 0, 0, 0, 0, 0, 200, 0), 0), "a lens past the wall aims no lower than level")
end

check(#warnings == 0, "nothing above warned")
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
