--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_latch.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the renderer's hit test (brief 51 item 92, brief 55 item 8; StadiumRig over LaserLatch and
-- LaserHeadroom.dips) on the real stadium rig, with a stubbed raycast. StadiumRenderKit builds the world; its engine
-- frames carry the real plan's mirror partners and clearance bounds, each frame a new shape (epoch). One user rule each:
--   a drawn beam that dips under the crowd clearance (lens to the floor's centre) darkens its laser and its mirror
--     partner until the epoch changes;
--   a cast that stops on the rig's frame steel, a pylon (another pylon's compound), the stands, a wall or the roof
--     leaves the laser lit, its beam ending at the hit;
--   a layer whose every laser that lit it is dark warns once per epoch, naming its shape and the venue;
--   the cast happens before the beam shows: at every cast no beam of the laser or its partner (dark before) is on, and
--     the partner, written before the laser in the frame's order, never lights that frame.
local StadiumRenderKit = require("./StadiumRenderKit")

local K = StadiumRenderKit.new(...)
local check = K.check
StadiumRenderKit.directRig(K)

local Vec = K.Mock.load("return Vector3", "Vector3", {})
local Stops = K.modules.StadiumLaserStops
local PROD = K.SeoulShowPlan.Production
local ROOT_Z = K.SeoulShowPlan.Root.z
local NEAR = 1e-3
local UP = Vec.new(0, 1, 0)
-- studs along the beam a stubbed hit stands at: the test's own
local HIT_AT = 20

local rowOf: { [string]: any } = {}
for _, row in PROD.Fixtures do
	rowOf[row.BindingKey] = row
end
-- the laser under test: a pylon laser (its own direction, no ring's band) whose mirror partner comes before it in the
-- frame's order, and a third pylon laser that is neither
local data = K.latchData
local A: number?, P: number?, C: number? = nil, nil, nil
for i, key in K.laserKeys do
	local j = data.partner[i]
	if A == nil and j ~= nil and j < i and Stops.ringOf(K.rig.stops, key) == nil then
		A, P = i, j
	end
end
assert(A ~= nil and P ~= nil, "the plan has a pylon laser whose partner comes first")
for i, key in K.laserKeys do
	if C == nil and i ~= A and i ~= P and Stops.ringOf(K.rig.stops, key) == nil then
		C = i
	end
end
assert(C ~= nil, "the plan has a third pylon laser")
local keyA, keyP, keyC = K.laserKeys[A], K.laserKeys[P], K.laserKeys[C]
local originA = K.laserOrigin(keyA)
print(`INFO laser {keyA} (index {A}), its partner {keyP} (index {P}), a third {keyC} (index {C})`)

-- a part under a model, for a stubbed hit's Instance
local function partIn(model: any): any
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			return d
		end
	end
	error("no part in " .. tostring(model.Name))
end
local frameSteel = partIn(K.section:FindFirstChild(K.StadiumRigNames.FrameModel))
local otherPylon = if rowOf[keyA].Pylon == 1 then 2 else 1
local pylonPart = partIn(
	K.section:FindFirstChild(
		K.StadiumRigNames.CompoundPrefix .. string.format(K.StadiumRigNames.CompoundDigits, otherPylon)
	)
)
local standsPart = partIn(K.stadiumSection)
local roofPart = K.Mock.new("Part")
roofPart.Parent = K.Mock.workspace

-- whether every beam of a laser is on (or every one off)
local function beamsOn(key: string, on: boolean): boolean
	for _, b in K.laserBeams(key) do
		if b.Enabled ~= on then
			return false
		end
	end
	return true
end
-- a frame (a new shape) lighting the lasers in lit, each beam along dirOf(key, o) (nil: up)
local function frameOf(lit: { [number]: boolean }, hero: string, dirOf: ((string, any) -> any)?): any
	local frame = K.engineFrame(function(key: string, _: number, o: any): (number, any)
		local i = table.find(K.laserKeys, key)
		if i == nil or lit[i] ~= true then
			return 0, UP
		end
		return 1, if dirOf ~= nil then dirOf(key, o) else UP
	end)
	frame.out.hero = hero
	return frame
end
-- whether every beam of a laser ends HIT_AT from its origin, where a stubbed hit stands
local function endsAtHit(key: string): boolean
	for k in K.laserBeams(key) do
		local o, now = K.laserEnd(key, k)
		if math.abs((now - o).Magnitude - HIT_AT) > NEAR then
			return false
		end
	end
	return true
end
local darkFrame = K.builtFrame(0)
-- A's casts answered with a hit HIT_AT along the ray on inst (nil: no Instance); every other cast none. Counts A's
-- casts, and whether a beam of A or P was on at any of them
local castsA, onAtCast = 0, false
local function stubA(inst: any?, at: number?)
	castsA, onAtCast = 0, false
	K.laserHit = function(origin: any, dir: any): any
		if (origin - originA).Magnitude > NEAR then
			return nil
		end
		castsA += 1
		onAtCast = onAtCast or not beamsOn(keyA, false) or not beamsOn(keyP, false)
		local run = if at ~= nil then at else HIT_AT
		return { Position = origin + dir.Unit * run, Normal = dir.Unit, Distance = run, Instance = inst }
	end
end

-- the dip rule. The pair dark before; a new shape whose casts from A stop as stubbed; then the
-- same shape with no hit; then the next shape, every beam up with no hit
local function darkens(what: string, inst: any?, dirOf: ((string, any) -> any)?, at: number?)
	K.renderLasers(darkFrame, 1 / 60)
	stubA(inst, at)
	local shape = frameOf({ [A] = true, [P] = true }, what, dirOf)
	K.renderLasers(shape, 1 / 60)
	check(castsA > 0, `{what}: the laser casts ({castsA})`)
	check(beamsOn(keyA, false) and beamsOn(keyP, false), `{what}: the laser and its mirror partner go dark`)
	check(not onAtCast, `{what}: no beam of the pair is on at a cast (the cast runs before the beam shows)`)
	K.laserHit = nil
	castsA = 0
	K.renderLasers(shape, K.laserValues.refresh)
	K.renderLasers(shape, K.laserValues.refresh)
	check(
		beamsOn(keyA, false) and beamsOn(keyP, false),
		`{what}: the pair stays dark until the shape changes, with no hit`
	)
	K.renderLasers(frameOf({ [A] = true, [P] = true }, what, nil), 1 / 60)
	check(beamsOn(keyA, true) and beamsOn(keyP, true), `{what}: the next shape lights the pair again`)
end

-- the floor's centre in the world, under the crowd clearance
local floor = PROD.Spots.Floor
local floorCentre = Vec.new(floor.Centre.x, ROOT_Z + floor.Z, -floor.Centre.y)
-- A's beams down to the floor's centre, its partner's up
local function toFloor(key: string, o: any): any
	return if key == keyA then (floorCentre - o).Unit else UP
end

local floorRun = (floorCentre - originA).Magnitude
darkens("a beam dipping under the crowd clearance", nil, toFloor, floorRun)

-- a hit on the rig's steel, a pylon, the stands, a wall or the roof leaves the laser lit, its beam ending at the hit
local clearHits: { { name: string, inst: any } } = {
	{ name = "the rig's frame steel", inst = frameSteel },
	{ name = "a pylon", inst = pylonPart },
	{ name = "the stands", inst = standsPart },
	{ name = "the roof", inst = roofPart },
	{ name = "no Instance (a wall's stand-in)", inst = nil },
}
for _, case in clearHits do
	K.renderLasers(darkFrame, 1 / 60)
	stubA(case.inst)
	K.renderLasers(frameOf({ [A] = true, [P] = true }, "stays lit", nil), 1 / 60)
	check(castsA > 0 and beamsOn(keyA, true) and beamsOn(keyP, true), `a hit on {case.name} leaves the pair lit`)
	check(endsAtHit(keyA), `a hit on {case.name}: the beam ends at the hit`)
end
K.laserHit = nil

-- the layer: dark while every laser that lit it is dark, warned once per shape; one lit laser keeps it unwarned
local function darkLayerWarnings(): number
	local n = 0
	for _, message in K.Mock.warnings do
		n += if string.find(message, "went dark", 1, true) ~= nil then 1 else 0
	end
	return n
end
local function shapeNamed(message: string?, shape: string): boolean
	return message ~= nil and string.find(message, shape .. " at " .. data.venue, 1, true) ~= nil
end
K.Mock.clearWarnings()
-- each shape follows a dark frame, so every lit beam casts on its first lit frame
K.renderLasers(darkFrame, 1 / 60)
stubA(nil, floorRun)
local withC = frameOf({ [A] = true, [P] = true, [C] = true }, "ShapeWithC", toFloor)
K.renderLasers(withC, 1 / 60)
K.renderLasers(withC, 1 / 60)
check(
	beamsOn(keyA, false) and beamsOn(keyC, true) and darkLayerWarnings() == 0,
	"a layer one of whose lasers stays lit doesn't warn"
)
local first = frameOf({ [A] = true, [P] = true }, "ShapeFirst", toFloor)
K.renderLasers(darkFrame, 1 / 60)
for _ = 1, 3 do
	K.renderLasers(first, 1 / 60)
end
check(darkLayerWarnings() == 1, `a layer whose every laser is dark warns once in its shape ({darkLayerWarnings()})`)
check(shapeNamed(K.Mock.warnings[#K.Mock.warnings], "ShapeFirst"), "the warning names the shape and the venue")
local second = frameOf({ [A] = true, [P] = true }, "ShapeSecond", toFloor)
K.renderLasers(darkFrame, 1 / 60)
for _ = 1, 3 do
	K.renderLasers(second, 1 / 60)
end
check(darkLayerWarnings() == 2, `the next shape's dark layer warns once more ({darkLayerWarnings()})`)
check(shapeNamed(K.Mock.warnings[#K.Mock.warnings], "ShapeSecond"), "the next warning names its shape")
K.laserHit = nil

-- the clearance helper itself, on the frame's bounds: a beam from A's lens to the floor's centre dips, one straight up
-- doesn't
local function plan(v: any): any
	return { x = v.X, y = -v.Z, z = v.Y - ROOT_Z }
end
local Headroom = K.modules["Show/Laser/LaserHeadroom"]
local lensA, centre = plan(originA), plan(floorCentre)
check(
	Headroom.dips(data.bounds, lensA, centre.x, centre.y, centre.z, false)
		and not Headroom.dips(data.bounds, lensA, lensA.x, lensA.y, lensA.z + HIT_AT, false),
	"LaserHeadroom.dips: down to the floor's centre dips, straight up doesn't"
)

K.finish()
