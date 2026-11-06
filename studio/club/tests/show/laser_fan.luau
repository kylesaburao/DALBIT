--!strict
-- Offline tests for the stadium's aim on the one laser system (studio/club/client/LaserFan.luau), under seoul_mock's
-- instances with a stubbed workspace:Raycast: binding (beams by target number, a gap warned, no lens not a laser); a ray
-- at its own fan place ends at its built end, one at x 0 at the fan's centre yaw at its built rise and reach; a lit beam's
-- transparency, brightness, widths and colour from the frame; casts on the first lit frame, on a moved x and at the
-- refresh, none while still or dark; a hit shortens a beam; the streaming limit only with no hit; a length within the step
-- isn't written; no lens writes; rest puts ends back and clears the memos.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fan.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/BeamCast.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The laser and its
-- numbers are the test's own.
local fanSrc, systemSrc, castSrc = ...
local Mock = require("../../../context/tests/seoul_mock")
local BeamLimit = require("../../client/BeamLimit")
local BuildNames = require("../../../build/BuildNames")
local FixturePose = require("../../client/FixturePose")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumRigNames = require("../../client/StadiumRigNames")
local VenueColours = require("../../client/VenueColours")

local modules: { [string]: any } = {
	BeamLimit = BeamLimit,
	FixturePose = FixturePose,
	StadiumRigNames = StadiumRigNames,
	VenueColours = VenueColours,
	["Show/RoomTypes"] = RoomTypes,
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
local VALUES = { laserT = 0.2, brightness = 3, width = 2, steps = 4, emission = 0.5, refresh = 0.25, step = 0.1 }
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
local lensT, lensColour = l.unit.lens.Transparency, l.unit.lens.Color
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
check(l.unit.lens.Transparency == lensT and l.unit.lens.Color == lensColour, "the lens is never written")

-- the limit: only with no hit, and it shortens
local limit = BeamLimit.new({
	polygons = {},
	zMax = 1000,
	ground = 0,
	inside = function()
		return false
	end,
	centreX = AT.X,
	centreY = -AT.Z,
	floorZ = -1000,
})
local limited = newFan(table.freeze({
	polygons = limit.polygons,
	inside = limit.inside,
	centreX = limit.centreX,
	centreZ = limit.centreZ,
	radius = REACH / 2,
	topY = limit.topY,
	floorY = limit.floorY,
}))
local limitedModel, limitedBeams = laser("LaserB")
local b2 = LaserFan.bind(limited, limitedModel)
LaserFan.write(limited, b2, frameOf(zeroX, 1, BASE), colours, 1 / 60)
check(near(lengthOf(limitedBeams[1]), FULL / 2), "with no hit the limit stops the beam at the footprint's radius")
hitAt = FULL - 1
LaserFan.write(limited, b2, frameOf(zeroX, 1, BASE), colours, VALUES.refresh)
check(near(lengthOf(limitedBeams[1]), FULL - 1), "a hit past the limit is the hit: the limit reads only a no hit")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
