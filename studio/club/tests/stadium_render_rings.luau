--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_rings.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the rings' ride on the real stadium rig (StadiumRings over StadiumRig; brief 46 item 77). StadiumRenderKit
-- builds the world; the maths' own checks are studio/club/tests/show/ring_ripple.luau. It checks:
--   the names (StadiumRigNames.PartAttr and Component) are SeoulNames' and the built rows';
--   which parts ride, counted per ring on the real rows; PA speakers, PA hangers and modules, saddles and everything else stay;
--   at sampled drops: every ring part lowered with its ring, each hanger's foot and top, each cross member's two ends and
--     each PA carrier's two ends where the plan's row and the rings say;
--   a ring head's parts ride with its ring and hold its floor crossing, a pylon head stays, a session's 48 cone carriers ride at
--     their lenses; with no intents and under a held
--     cue (STROBE BURST) the ride goes on, parts and heads together, and one BulkMoveTo a frame;
--   item 65: every ring laser, every yaw and y, and every drop in 0..Travel crossing the wall at or over its top, by the plan's
--     values and through LaserFan's own beams, a still beam, a held cue and a rebind mid-ride; BeamLimit lowers the bands;
--   the steps: reduce motion, a real track's drops, a first step landing at once, a seek capped; a track with no grid warned;
--   streaming: a part leaving goes back as built and rejoins lowered; rest restores frames and sizes; the session's wiring;
--   the PA rams (item 81): their names mirror the generator's; a build without them runs with no warning; at sampled drops each
--     fixed bracket stays, each ring bracket rides, each sleeve holds the fixed pin and each rod the fallen ring pin, on one
--     line with the rod inside the sleeve; a ram part leaving goes back as built; a part with no attributes warned once.
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check

StadiumRenderSession.add(K)
StadiumRenderKit.directRig(K)

local RingRipple = K.modules.RingRipple
local ClubBeat = K.modules.ClubBeat
local PROD = K.SeoulShowPlan.Production
local ROOT_Z = K.SeoulShowPlan.Root.z
local RIG = K.SeoulPlan.Production.Rig
local RINGS = PROD.Rings
local CENTRE = RINGS[1].Centre
local V = K.Kit.ShowVenues.hanmadang.Ripple
local PA, C = K.StadiumRigNames.PartAttr, K.StadiumRigNames.Component
local NEAR = 1e-2 -- studs: a built part's frame against the plan's rounded row

-- ---------------------------------------------------------------- a build without rams
check(
	string.match(K.framePySrc, '\nRAM_FIXED_BRACKET = "([%w_]+)"') == C.PaRamFixedBracket,
	"RAM_FIXED_BRACKET mirrored"
)
check(string.match(K.framePySrc, '\nRAM_SLEEVE = "([%w_]+)"') == C.PaRamSleeve, "RAM_SLEEVE mirrored")
check(string.match(K.framePySrc, '\nRAM_ROD = "([%w_]+)"') == C.PaRamRod, "RAM_ROD mirrored")
check(string.match(K.framePySrc, '\nRAM_RING_BRACKET = "([%w_]+)"') == C.PaRamRingBracket, "RAM_RING_BRACKET mirrored")
check(string.match(K.framePySrc, '\nRAM_ATTR_SPAN = "([%w_]+)"') == PA.PaRamSpan, "RAM_ATTR_SPAN mirrored")
check(string.match(K.framePySrc, '\nRAM_ATTR_RING = "([%w_]+)"') == PA.PaRamRing, "RAM_ATTR_RING mirrored")
local RAM_KINDS: { [string]: boolean } = {
	[C.PaRamFixedBracket] = true,
	[C.PaRamSleeve] = true,
	[C.PaRamRod] = true,
	[C.PaRamRingBracket] = true,
}
local function ramParts(): { any }
	local out = {}
	for _, d in K.frameModel:GetDescendants() do
		if d:IsA("BasePart") and RAM_KINDS[d:GetAttribute(PA.ComponentType)] == true then
			table.insert(out, d)
		end
	end
	return out
end
local function ridePlan(scope: any): any
	return K.StadiumRings.new({
		venueId = K.venue.Id,
		rig = K.rigModel,
		plan = K.SeoulShowPlan,
		values = V,
		floorY = ROOT_Z + PROD.Spots.Floor.Z,
		source = K.modules.ClubBeatPlace.source,
		watch = K.RigWatch.new(K.rigModel, scope),
		scope = scope,
		warn = K.record,
	})
end
local rams = ramParts()
check(#rams == 4 * #RIG.Pa, `four ram parts per PA carrier ({#rams})`)
local ramHome: { [any]: any } = {}
for _, part in rams do
	ramHome[part] = part.Parent
	part.Parent = nil
end
K.Mock.clearWarnings()
local bareScope = K.Scope.new()
local bare = ridePlan(bareScope)
for p in bare.carry.drops do
	bare.carry.drops[p] = V.Travel
end
local bareParts, bareFrames = {}, {}
bare.carry.queue(bareParts, bareFrames)
bare.carry.rest(bareParts, bareFrames)
check(K.StadiumRings.counts(bare).rams == 0, "a build without rams holds none")
check(#K.Mock.warnings == 0, `a build without rams runs with no warning ({#K.Mock.warnings})`)
bareScope:clean()
for part, home in ramHome do
	part.Parent = home
end

K.Mock.clearWarnings()
K.scope = K.Scope.new()
local rings = K.StadiumRings.new({
	venueId = K.venue.Id,
	rig = K.rigModel,
	plan = K.SeoulShowPlan,
	values = V,
	floorY = ROOT_Z + PROD.Spots.Floor.Z,
	source = K.modules.ClubBeatPlace.source,
	watch = K.RigWatch.new(K.rigModel, K.scope),
	scope = K.scope,
	warn = K.record,
})
K.StadiumRig.carry(K.rig, rings.carry)
local drops = rings.carry.drops

-- the Frame's every part with its built frame and size, and everything else outside the ride
local builtFrame: { [any]: any } = {}
local builtSize: { [any]: any } = {}
for _, d in K.section:GetDescendants() do
	if d:IsA("BasePart") then
		builtFrame[d], builtSize[d] = d.CFrame, d.Size
	end
end

check(PA.SourceObjectId == K.SeoulNames.Attr.SourceObjectId, "PartAttr.SourceObjectId is SeoulNames'")
check(PA.ComponentType == K.SeoulNames.Attr.ComponentType, "PartAttr.ComponentType is SeoulNames'")

-- ---------------------------------------------------------------- which parts ride
local counts = K.StadiumRings.counts(rings)
local ringOfKey = rings.carry.ringOf
local perRing: { [number]: number } = {}
local headMoving = 0
for _, d in K.rigModel:GetDescendants() do
	if d:IsA("BasePart") then
		local x = d.Parent
		while x ~= nil and x ~= K.rigModel do
			local ring = ringOfKey[x.Name]
			if ring ~= nil then
				perRing[ring] = (perRing[ring] or 0) + 1
				break
			end
			x = x.Parent
		end
	end
end
for ring, row in rings.rows do
	local frameParts = 0
	for _, rider in row do
		if rider.part:IsDescendantOf(K.frameModel) then
			frameParts += 1
		end
	end
	perRing[ring] = (perRing[ring] or 0) + frameParts
end
local total = 0
for ring, row in RINGS do
	total += perRing[ring]
	print(`  {row.Id}: {perRing[ring]} parts`)
end
for _, row in PROD.Fixtures do
	if ringOfKey[row.BindingKey] ~= nil and row.Family == PROD.Names.Family.Head then
		local _, pan = K.headParts(row.BindingKey)
		for _, d in pan:GetDescendants() do
			headMoving += if d:IsA("BasePart") then 1 else 0
		end
	end
end
print(
	`  riders {total} ({counts.riders} placed by StadiumRings, {headMoving} heads' Pan and Tilt parts by StadiumHeads), hangers {counts.hangers}, cross members {counts.members}, PA carriers {counts.carriers}`
)
check(total == counts.riders + headMoving, "every rider is StadiumRings' or a head's")
check(total == 2921 + #RIG.Pa, `the rings carry the survey's 2,921 riders and each ram's ring bracket ({total})`)
check(counts.rams == 2 * #RIG.Pa, `each ram's sleeve and rod follow its line ({counts.rams})`)
check(counts.hangers == 15 and counts.hangers == #RIG.Hangers, `the 15 hangers stretch ({counts.hangers})`)
check(counts.members == 36 and counts.members == #RIG.CrossMembers, `the 36 cross members ride ({counts.members})`)
check(counts.carriers == 10 and counts.carriers == #RIG.Pa, `the 10 PA carriers slant ({counts.carriers})`)

local speakers = 0
for _, row in PROD.Fixtures do
	if row.Family == PROD.Names.Family.Speaker and row.Group == PROD.Names.Group.Ring then
		speakers += if ringOfKey[row.BindingKey] == nil then 1 else 0
	end
end
check(speakers == 60, `the 60 PA speakers in the ring group ride nothing: their Mount is a PA hanger ({speakers})`)

-- ---------------------------------------------------------------- what's where at sampled drops
local function frameNow(drop: { number }, over: any?, frame: any?)
	for p in drops do
		drops[p] = drop[p]
	end
	-- every head held at its rest by default, so a head moves only by the ride
	K.StadiumRig.render(
		K.rig,
		if frame ~= nil then frame else K.aimAll(K.REST.pan, K.REST.tilt, 0),
		K.colours,
		1 / 60,
		over
	)
end

-- a member part's two ends in the world
local function endsOf(part: any): (any, any)
	local half = part.CFrame.RightVector * (part.Size.X / 2)
	return part.CFrame.Position - half, part.CFrame.Position + half
end

local function radiusOf(x: number, y: number): number
	return math.sqrt((x - CENTRE.x) ^ 2 + (y - CENTRE.y) ^ 2)
end

-- the drop now at a plan end, of the ring whose band holds it (0: no band)
local function dropAt(x: number, y: number): number
	local ring = RingRipple.ringAt(RINGS, radiusOf(x, y))
	return if ring ~= nil then drops[ring] else 0
end

-- the world point of a plan end, fallen drop
local function worldOf(p: { number }, fall: number): any
	return K.Vector3Mock.new(p[1], ROOT_Z + p[3] - fall, -p[2])
end

-- the part with the source id in the Frame
local function frameParts(): { [string]: any }
	local out = {}
	for _, d in K.frameModel:GetDescendants() do
		if d:IsA("BasePart") then
			local id = d:GetAttribute(PA.SourceObjectId)
			if type(id) == "string" and RAM_KINDS[d:GetAttribute(PA.ComponentType)] ~= true then
				out[id] = d
			end
		end
	end
	return out
end
local byId = frameParts()

-- whether a member's ends land at a and b, either way round
local function lands(part: any, a: any, b: any): boolean
	local one, two = endsOf(part)
	return (K.vecNear(one, a, NEAR) and K.vecNear(two, b, NEAR))
		or (K.vecNear(one, b, NEAR) and K.vecNear(two, a, NEAR))
end

-- each carrier's four ram parts by component
local ramOf: { [string]: { [string]: any } } = {}
for _, part in ramParts() do
	local id, kind = part:GetAttribute(PA.SourceObjectId), part:GetAttribute(PA.ComponentType)
	ramOf[id] = ramOf[id] or {}
	ramOf[id][kind] = part
end

-- at these drops, every ram as the header says: the fixed bracket still, the ring bracket lowered, the sleeve on the fixed pin and
-- the rod on the fallen ring pin, on one line, the rod's inner end inside the sleeve
local function ramsLand(): (boolean, string)
	local ring = RingRipple.ringAt(RINGS, radiusOf(RIG.Pa[1].Carrier.A[1], RIG.Pa[1].Carrier.A[2])) :: number
	local fall = K.Vector3Mock.new(0, drops[ring], 0)
	for _, hang in RIG.Pa do
		local ram = ramOf[hang.Carrier.Id]
		local fixed, sleeve, rod, bracket =
			ram[C.PaRamFixedBracket], ram[C.PaRamSleeve], ram[C.PaRamRod], ram[C.PaRamRingBracket]
		if not K.cfNear(fixed.CFrame, builtFrame[fixed]) then
			return false, "the fixed bracket moved"
		end
		if not K.vecNear(bracket.CFrame.Position, builtFrame[bracket].Position - fall, 1e-6) then
			return false, "the ring bracket isn't with its ring"
		end
		if sleeve.Size ~= builtSize[sleeve] or rod.Size ~= builtSize[rod] then
			return false, "a size changed"
		end
		local builtFixed = builtFrame[sleeve].Position - builtFrame[sleeve].RightVector * (builtSize[sleeve].X / 2)
		local builtPin = builtFrame[rod].Position + builtFrame[rod].RightVector * (builtSize[rod].X / 2)
		local fixedNow, pinNow = endsOf(sleeve), select(2, endsOf(rod))
		if not K.vecNear(fixedNow, builtFixed, NEAR) or not K.vecNear(pinNow, builtPin - fall, NEAR) then
			return false, "a pin moved off"
		end
		local line = pinNow - fixedNow
		local length = line.Magnitude
		local unit = line / length
		if (sleeve.CFrame.RightVector - unit).Magnitude > NEAR or (rod.CFrame.RightVector - unit).Magnitude > NEAR then
			return false, "sleeve and rod left the line"
		end
		local inner = length - builtSize[rod].X
		if inner <= 0 or inner >= builtSize[sleeve].X then
			return false, `the rod's inner end at {inner} of a sleeve {builtSize[sleeve].X}`
		end
	end
	return true, ""
end

local SAMPLES = {
	{ 0, 0, 0, 0, 0 },
	{ 6, 6, 6, 6, 6 },
	{ 1, 2, 3, 4, 5 },
	{ 5.5, 0.25, 4, 0, 6 },
}
for n, sample in SAMPLES do
	frameNow(sample)
	local hangersOk, crossOk, carriersOk, ridersOk, stillOk = true, true, true, true, true
	for _, row in RIG.Hangers do
		local part = byId[row.Id]
		-- the foot, A or B whichever is lower, falls with its ring; the top stays
		local top, foot = row.A, row.B
		if top[3] < foot[3] then
			top, foot = foot, top
		end
		local fall = dropAt(foot[1], foot[2])
		hangersOk = hangersOk and part ~= nil and lands(part, worldOf(top, 0), worldOf(foot, fall))
	end
	for _, row in RIG.CrossMembers do
		local part = byId[row.Id]
		crossOk = crossOk
			and part ~= nil
			and lands(part, worldOf(row.A, dropAt(row.A[1], row.A[2])), worldOf(row.B, dropAt(row.B[1], row.B[2])))
	end
	for _, row in RIG.Pa do
		local c = row.Carrier
		local part = byId[c.Id]
		carriersOk = carriersOk
			and part ~= nil
			and lands(part, worldOf(c.A, dropAt(c.A[1], c.A[2])), worldOf(c.B, dropAt(c.B[1], c.B[2])))
		-- its outer end stands on the still hanger's top
		carriersOk = carriersOk and K.vecNear(worldOf(c.B, 0), worldOf(row.Hanger.A, 0), NEAR)
	end
	for ring, row in rings.rows do
		for _, rider in row do
			local want = builtFrame[rider.part].Position - K.Vector3Mock.new(0, drops[ring], 0)
			ridersOk = ridersOk and K.vecNear(rider.part.CFrame.Position, want, 1e-6)
		end
	end
	for d, cf in builtFrame do
		local kind = d:GetAttribute(PA.ComponentType)
		local rides = rings.riders[d] ~= nil
			or rings.members[d] ~= nil
			or rings.rams[d] ~= nil
			or (
				d:IsDescendantOf(K.rigModel)
				and K.rig ~= nil
				and (function(): boolean
					local x = d.Parent
					while x ~= nil and x ~= K.rigModel do
						if ringOfKey[x.Name] ~= nil then
							return true
						end
						x = x.Parent
					end
					return false
				end)()
			)
		if not rides and not K.cfNear(d.CFrame, cf) then
			stillOk = false
			print(`  moved: {d.Name} {tostring(kind)}`)
		end
	end
	check(hangersOk, `sample {n}: each hanger's foot on its ring and its top fixed`)
	check(crossOk, `sample {n}: each cross member between its two rings`)
	check(carriersOk, `sample {n}: each PA carrier from its ring to its still hanger`)
	check(ridersOk, `sample {n}: every ring part lowered with its ring`)
	check(stillOk, `sample {n}: saddles, PA hangers and modules, speakers and all the rest stay`)
	local ramsOk, ramWhy = ramsLand()
	check(ramsOk, `sample {n}: every PA ram on its line {ramWhy}`)
end

-- ---------------------------------------------------------------- heads
local function floorCrossing(key: string): any
	local from, dir = K.axisOf(key)
	local t = (ROOT_Z + PROD.Spots.Floor.Z - from.Y) / dir.Y
	return from + dir * t
end
local ringHead, pylonHead: string? = nil, nil
for _, f in K.manifest.fixtures do
	if ringOfKey[f.bindingKey] ~= nil and ringHead == nil then
		ringHead = f.bindingKey
	elseif ringOfKey[f.bindingKey] == nil and pylonHead == nil then
		pylonHead = f.bindingKey
	end
end
assert(ringHead ~= nil and pylonHead ~= nil, "the manifest has ring and pylon heads")
local FLAT = { 0, 0, 0, 0, 0 }
local DEEP = { 6, 6, 6, 6, 6 }
local AIM_PAN, AIM_TILT = 0.7, -0.6
local SETTLE = 240
for _ = 1, SETTLE do
	frameNow(FLAT, nil, K.aimAll(AIM_PAN, AIM_TILT, 1))
end
local crossing = floorCrossing(ringHead)
local pylonCrossing = floorCrossing(pylonHead)
frameNow(DEEP, nil, K.aimAll(AIM_PAN, AIM_TILT, 1))
local _, panPart = K.headParts(ringHead)
local crossed = (floorCrossing(ringHead) - crossing).Magnitude
print(`  floor crossing moved {crossed}`)
check(crossed < 1e-3, `a ring head's floor crossing holds at the full drop ({crossed})`)
check(K.vecNear(floorCrossing(pylonHead), pylonCrossing, 1e-9), "a pylon head doesn't ride")
local display = K.models[ringHead]:FindFirstChild(K.StadiumRigNames.Display)
check(
	K.vecNear(display.CFrame.Position, builtFrame[display].Position - K.Vector3Mock.new(0, 6, 0), 1e-6),
	"a ring head's fixed parts ride"
)
check(panPart ~= nil, "a ring head has a Pan")

-- no intents: heads placed all the same, in the one move
local _, _, _, lens = K.headParts(ringHead)
local lensBefore = lens.CFrame.Position
local panBefore = K.rig.heads[K.rig.byKey[ringHead]].panParts[1].CFrame.Position
local pivotBefore = K.modules.StadiumHeads.tiltFrame(K.rig.heads[K.rig.byKey[ringHead]]).Position
local moves = K.moves
local noHeads = K.aimAll(0, 0, 0)
noHeads.headCount = 0
frameNow(FLAT, nil, noHeads)
check(K.moves == moves + 1, "a frame with no heads moves once")
-- the Pan's parts and the Tilt's pivot rise exactly with the ring; the lens also swings on its tilt's correction
local rideHead = K.rig.heads[K.rig.byKey[ringHead]]
local panRise = rideHead.panParts[1].CFrame.Position.Y - panBefore.Y
local pivotRise = K.modules.StadiumHeads.tiltFrame(rideHead).Position.Y - pivotBefore.Y
check(math.abs(panRise - 6) < 1e-6, `a head with no intent rides with its ring: its Pan parts ({panRise})`)
check(math.abs(pivotRise - 6) < 1e-6, `and its Tilt pivot ({pivotRise})`)
check(
	K.vecNear(
		lens.CFrame.Position,
		(K.modules.StadiumHeads.tiltFrame(rideHead) * rideHead.offsets[lens]).Position,
		1e-6
	),
	"and its lens stands on that pivot"
)

-- a held cue: the ride goes on with no pose written
moves = K.moves
local held = { dark = false, hold = true }
local poseBefore = K.rig.heads[K.rig.byKey[ringHead]].pose.tilt
frameNow(DEEP, held)
check(K.moves == moves + 1, "a held frame moves once")
check(math.abs(lensBefore.Y - lens.CFrame.Position.Y) < 1e-3, "a head under a held cue rides with its ring")
check(K.rig.heads[K.rig.byKey[ringHead]].pose.tilt == poseBefore, "a held cue slews no pose")
local heldRider = rings.rows[1][1]
check(
	K.vecNear(heldRider.part.CFrame.Position, builtFrame[heldRider.part].Position - K.Vector3Mock.new(0, 6, 0), 1e-6),
	"the ring itself rides under a held cue"
)
frameNow(FLAT)

-- ---------------------------------------------------------------- item 65
local WALL_R, WALL_Y = PROD.LaserWall.R, ROOT_Z + PROD.LaserWall.Z
local F = PROD.Spots.Floor.Centre
-- a line's height where it crosses the wall's cylinder, by its own plan values
local function wallHeight(o: any, dir: any): number
	local rx, ry = o.X - F.x, -o.Z - F.y
	local dx, dy = dir.X, -dir.Z
	local a = dx * dx + dy * dy
	local b = rx * dx + ry * dy
	local c = rx * rx + ry * ry - WALL_R * WALL_R
	local t = (-b + math.sqrt(b * b - a * c)) / a
	return o.Y + dir.Y * t
end
local ringLasers: { string } = {}
for _, key in K.laserKeys do
	if ringOfKey[key] ~= nil then
		table.insert(ringLasers, key)
	end
end
check(#ringLasers == 24, `the ring lasers ({#ringLasers})`)

-- by the plan's values, the maths LaserFan runs: every laser, its window's every yaw and y, every drop
local rowOf: { [string]: any } = {}
for _, row in PROD.Fixtures do
	rowOf[row.BindingKey] = row
end
local worst = math.huge
local cases = 0
for _, key in ringLasers do
	local builtLens = K.models[key]:FindFirstChild(K.R.Lens)
	local origin = builtFrame[builtLens] * builtLens:FindFirstChild(K.R.Origin).Position
	local window = K.LaserScan.window(K.scanClasses, PROD.Names.LaserAim, rowOf[key].Aim)
	local bearing = K.LaserScan.bearing(origin.X, origin.Z, F.x, F.y)
	for x = -1, 1, 0.1 do
		local yaw = K.FixturePose.rayYaw(x, bearing, window.pan)
		local low = K.LaserScan.lowest(origin.X, origin.Y, origin.Z, yaw, F.x, F.y, WALL_R, WALL_Y)
		for y = 0, 1, 0.1 do
			local pitch = K.LaserScan.pitch(window, low, y)
			for d = 0, V.Travel, 0.25 do
				local after = RingRipple.laserPitch(pitch, low, d, WALL_Y - origin.Y)
				local dx, dy, dz = K.LaserScan.direction(yaw, after)
				local at = origin - K.Vector3Mock.new(0, d, 0)
				worst = math.min(worst, wallHeight(at, K.Vector3Mock.new(dx, dy, dz)) - WALL_Y)
				cases += 1
			end
		end
	end
end
check(
	worst >= -1e-6,
	`item 65: {cases} cases of laser, yaw, y and drop all cross at or over the wall top (least {worst})`
)

-- through LaserFan's own beams: each lit beam's line from its lens as it stands
local function scanFrame(x: number, y: number): any
	return K.laserFrame(function(_: number): any
		return { x = x, y = y, intensity = 1, role = K.BASE, valid = true }
	end, 1, 1)
end
local function leastCrossing(): (number, number)
	local least, most = math.huge, -math.huge
	for _, key in ringLasers do
		for k = 1, K.BEAMS do
			local o, now = K.laserEnd(key, k)
			local height = wallHeight(o, now - o) - WALL_Y
			least, most = math.min(least, height), math.max(most, height)
		end
	end
	return least, most
end
K.laserHit = nil
K.Mock.workspace.Raycast = function(): any
	return nil
end
for _, x in { -1, -0.4, 0, 0.7, 1 } do
	local still = scanFrame(x, 0)
	frameNow(FLAT, nil, still)
	local atTop = leastCrossing()
	frameNow(DEEP, nil, still)
	local least, most = leastCrossing()
	check(
		math.abs(atTop) < 1e-3 and math.abs(least) < 1e-3,
		`a still beam at y 0, x {x}: at the wall top at the top and at the full drop ({least})`
	)
	check(most < 1e-3, `every beam at y 0, x {x} crosses at the wall top, not over it ({most})`)
	-- a held cue: no write, and the aim still corrects
	frameNow({ 3, 3, 3, 3, 3 }, held, still)
	local heldLeast = leastCrossing()
	check(math.abs(heldLeast) < 1e-3, `a held beam corrects as it rides ({heldLeast})`)
	frameNow(FLAT, nil, still)
end

-- a rebind mid-ride takes the built height back
local still = scanFrame(0, 0)
frameNow(DEEP, nil, still)
local anyLaser = ringLasers[1]
local boundBefore = K.rig.lasers[anyLaser].from
local lensOf = K.models[anyLaser]:FindFirstChild(K.R.Lens)
K.added:Fire(lensOf)
frameNow(DEEP, nil, still)
check(K.rig.lasers[anyLaser].from == boundBefore, "a rebind mid-ride keeps the built origin")
local afterRebind = leastCrossing()
check(math.abs(afterRebind) < 1e-3, `a rebound beam stays at the wall top at depth ({afterRebind})`)
frameNow(FLAT, nil, still)

-- BeamLimit: a ring's band lowered with its drop
local limit = K.rig.stops.limit
local bandRing = RingRipple.ringAt(RINGS, 92)
local band = RINGS[bandRing]
local atY = ROOT_Z + band.ZMax - 0.5
local fromX = CENTRE.x + band.InnerR - 5
local zero = table.create(#RINGS, 0)
local atRest = K.modules.BeamLimit.allowed(limit, fromX, atY, -CENTRE.y, fromX + 15, atY, -CENTRE.y, zero)
check(math.abs(atRest - 5) < 1e-6, `a beam stops at a ring's plan band at rest ({atRest})`)
local lowered = table.create(#RINGS, 0)
lowered[bandRing] = V.Travel
local past = K.modules.BeamLimit.allowed(limit, fromX, atY, -CENTRE.y, fromX + 15, atY, -CENTRE.y, lowered)
check(past == 15, `a beam passes the band its ring has left ({past})`)
local underY = ROOT_Z + band.ZMin - 1
check(
	math.abs(K.modules.BeamLimit.allowed(limit, fromX, underY, -CENTRE.y, fromX + 15, underY, -CENTRE.y, lowered) - 5)
		< 1e-6,
	"a beam stops at the band where its ring is now"
)

-- ---------------------------------------------------------------- the steps
local KEY = K.Kit.Sound.Playlists.Hanmadang[1]
local source = K.modules.ClubBeatPlace.source(K.venue.Id)
local track = source:track(KEY)
local curve = RingRipple.curveOf(track, V)
local order = RingRipple.order(RINGS)
local function dropsAt(pos: number): { number }
	local out = table.create(#RINGS, 0)
	RingRipple.drops(curve, pos, ClubBeat.newSample(), order, V, out)
	return out
end
local mid = ClubBeat.timeAt(track, track.clock.downbeats[#track.clock.downbeats // 2]) :: number
K.StadiumRig.rest(K.rig)
K.StadiumRings.step(rings, KEY, mid, false, 1 / 60)
local wanted = dropsAt(mid)
local lands1 = true
for p, d in wanted do
	lands1 = lands1 and d == drops[p]
end
check(lands1, "the first step lands on the song's drops at once")
local moved = false
for _, d in drops do
	moved = moved or d > 0
end
check(moved, "mid-song the rings are down")
local calmFrom: { number } = table.clone(drops)
K.StadiumRings.step(rings, KEY, mid, true, 1 / 60)
local eased = true
for p, d in drops do
	eased = eased and (calmFrom[p] - d) <= V.SlewMax / 60 + 1e-9 and d <= calmFrom[p]
end
check(eased, "reduce motion takes the rings up at the slew's cap")
for _ = 1, 120 do
	K.StadiumRings.step(rings, KEY, mid, true, 1 / 60)
end
local allTop = true
for _, d in drops do
	allTop = allTop and d == 0
end
check(allTop, "reduce motion holds every ring at the top")
K.Mock.clearWarnings()
K.StadiumRings.step(rings, "NoSuchTrack", 10, false, 1 / 60)
K.StadiumRings.step(rings, "NoSuchTrack", 10, false, 1 / 60)
check(#K.Mock.warnings == 1, "a track with no grid warns once")

-- ---------------------------------------------------------------- streaming and rest
frameNow(DEEP)
-- a part of the Frame, which the Frame's watch hears
local leaving: any = nil
for _, rider in rings.rows[1] do
	if rider.part:IsDescendantOf(K.frameModel) then
		leaving = rider.part
		break
	end
end
local builtAt = builtFrame[leaving]
K.frameModel.DescendantRemoving:Fire(leaving)
check(K.cfNear(leaving.CFrame, builtAt), "a part leaving goes back to its built frame")
check(rings.riders[leaving] == nil, "a part leaving is off its ring")
frameNow(DEEP)
check(K.cfNear(leaving.CFrame, builtAt), "a part gone isn't moved")
K.frameModel.DescendantAdded:Fire(leaving)
frameNow(DEEP)
check(
	K.vecNear(leaving.CFrame.Position, builtAt.Position - K.Vector3Mock.new(0, 6, 0), 1e-6),
	"a part returning joins its ring on the next frame"
)
check(rings.rests[leaving] == builtAt, "its built frame is the one held")
local member: any = nil
for part in rings.members do
	if part:GetAttribute(PA.ComponentType) == C.Cross then
		member = part
		break
	end
end
K.frameModel.DescendantRemoving:Fire(member)
check(
	member.Size == builtSize[member] and K.cfNear(member.CFrame, builtFrame[member]),
	"a member leaving goes back as built"
)
K.frameModel.DescendantAdded:Fire(member)
frameNow({ 2, 2, 2, 2, 2 })
frameNow(DEEP)
local rodLeaving = ramOf[RIG.Pa[1].Carrier.Id][C.PaRamRod]
K.frameModel.DescendantRemoving:Fire(rodLeaving)
check(K.cfNear(rodLeaving.CFrame, builtFrame[rodLeaving]), "a rod leaving goes back as built")
check(rings.rams[rodLeaving] == nil, "a rod leaving is off the ride")
K.frameModel.DescendantAdded:Fire(rodLeaving)
frameNow(DEEP)
local rodBack, rodWhy = ramsLand()
check(rodBack, `a rod returning joins its line on the next frame {rodWhy}`)
local unmarked = K.Mock.new("Part")
unmarked:SetAttribute(PA.ComponentType, C.PaRamRod)
unmarked.Parent = K.frameModel
K.Mock.clearWarnings()
K.frameModel.DescendantAdded:Fire(unmarked)
K.frameModel.DescendantAdded:Fire(unmarked)
check(#K.Mock.warnings == 1, `a ram part with no attributes warns once ({#K.Mock.warnings})`)
check(rings.rams[unmarked] == nil, "and stays off the ride")
unmarked.Parent = nil
K.StadiumRig.rest(K.rig)
local allBack = true
for d, cf in builtFrame do
	allBack = allBack and K.cfNear(d.CFrame, cf) and d.Size == builtSize[d]
end
check(allBack, "rest puts every frame and every size back")
local zeroDrops = true
for _, d in drops do
	zeroDrops = zeroDrops and d == 0
end
check(zeroDrops, "rest takes every drop to 0")
K.scope:clean()

-- ---------------------------------------------------------------- the session's wiring
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
K.music:SetAttribute(K.SoundNames.Attr.Track, KEY)
K.music.TimePosition = mid
K.Mock.clearWarnings()
local session = K.startSession(K.venue, K.handle)
K.frame = K.aimAll(0, -0.5, 1)
K.render:Fire(1 / 60)
K.render:Fire(1 / 60)
local liveRider: any = nil
local liveRing: number? = nil
for _, row in PROD.Fixtures do
	local ring = ringOfKey[row.BindingKey]
	if ring ~= nil and wanted[ring] > 0.5 and row.Family == PROD.Names.Family.Laser then
		liveRider, liveRing = K.models[row.BindingKey]:FindFirstChild(K.R.Lens), ring
		break
	end
end
assert(liveRider ~= nil and liveRing ~= nil, "a ring laser on a lowered ring")
check(
	K.vecNear(
		liveRider.CFrame.Position,
		builtFrame[liveRider].Position - K.Vector3Mock.new(0, wanted[liveRing], 0),
		1e-6
	),
	"the session lowers a ring laser by its ring's drop at the music's position"
)
-- the cones' carriers: a session draws cones, and each ring head's carrier rides at its lens
K.conesFolder = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
local carriers, carriersAtLens, carriersLowered = 0, 0, 0
for _, f in K.manifest.fixtures do
	local ring = ringOfKey[f.bindingKey]
	local carrier = K.carrierOf(f.bindingKey)
	if ring ~= nil and carrier ~= nil then
		carriers += 1
		local _, pan, _, headLens = K.headParts(f.bindingKey)
		carriersAtLens += if K.vecNear(carrier.CFrame.Position, headLens.CFrame.Position, 1e-6) then 1 else 0
		-- the Pan's parts turn at pan 0 not at all, so one stands its built height less its ring's drop
		local shown = K.rig.heads[K.rig.byKey[f.bindingKey]].panParts[1]
		local fall = builtFrame[shown].Position.Y - shown.CFrame.Position.Y
		carriersLowered += if pan ~= nil and wanted[ring] > 0 and math.abs(fall - wanted[ring]) < 1e-6 then 1 else 0
	end
end
check(carriers == 48, `the 48 ring heads' cone carriers are drawn ({carriers})`)
check(carriersAtLens == 48, `each rides at its lens ({carriersAtLens})`)
check(carriersLowered == 48, `each of those lenses' heads is lowered by its ring's drop ({carriersLowered})`)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
for _ = 1, 120 do
	K.render:Fire(1 / 60)
end
check(
	K.vecNear(liveRider.CFrame.Position, builtFrame[liveRider].Position, 1e-6),
	"the session under reduce motion holds it at the top"
)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
K.render:Fire(1 / 60)
K.render:Fire(1 / 60)
session.release()
local sessionBack = true
for d, cf in builtFrame do
	sessionBack = sessionBack and K.cfNear(d.CFrame, cf)
end
check(sessionBack, "the session's release puts the rig back as built")

K.finish()
