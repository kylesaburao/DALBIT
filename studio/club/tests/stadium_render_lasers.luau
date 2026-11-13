--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_lasers.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the lasers on the real stadium rig: the laser engine's frames (StadiumRig.Lasers) through StadiumRig and
-- LaserFan, BeamLimit, what stops a beam and the rest, through StadiumRig directly. StadiumRenderKit builds the world. Each
-- frame aims a laser's beams by the old scan's yaw and pitch from its lens (its class's window about the bowl's centre),
-- as the engine's world directions; a laser of a class the scan has no window for (a new set's) across its class's Kit
-- window about its facing. It checks:
--   lasers: each beam on or off with its engine beam, its transparency and brightness from the values; a staff cue's dark
--     holds every beam off; the frame with no engine frame darkens every laser; with no hit a beam's end is on its line, at
--     the reach (BeamLimit.reach) but for the streaming limit (BeamLimit), whose rules hold at steep angles (a pylon lens's
--     rising beam at ZMax over the roof, a ring lens above ZMax within the footprint); every hung ring Out laser over its
--     class's whole window, with no hit, runs past its own fixture and ring; a stubbed hit shortens a beam to the hit; a still
--     beam doesn't recast before the refresh, a moved one does, a dark one doesn't and a relit one does; a hit within the step
--     writes nothing; another pylon's compound and speaker stop a beam, its own don't, at an inward aim too; a ring laser has
--     no own; the rig's steel is on no list, so on a stub ray that honours the list over the real built parts a pylon
--     laser's and a ring laser's beams end on a ring, a ring laser's own ring over its lens never stops it at any pitch (its
--     beams stay under that band, BeamLimit.under), and its own lens, which its origin stands in, doesn't; a Down laser's top
--     doesn't stop on a ring and a pylon laser's clears them; with no hit the plan's ring band stops a ring laser's beam
--     where the built ring does; no end lies under the floor;
--   rest: every part back where built, every light and beam off, every laser end at its built place;
--   a beam's lists hold a joining player's character, a respawned one and a body folder as each arrives.
local LaserAimWorld = require("../client/Show/Laser/LaserAimWorld")
local RigRows = require("../client/RigRows")
local StadiumRenderKit = require("./StadiumRenderKit")

local K = StadiumRenderKit.new(...)
local check = K.check
StadiumRenderKit.directRig(K)

-- odd beams lit at half, even beams dark, along their built lines
K.renderLasers(
	K.engineFrame(function(key: string, k: number): (number, any)
		return if k % 2 == 1 then 0.5 else 0, K.builtDir(key, k)
	end),
	1 / 60
)
local pattern, scaled = true, true
local halfLevel = K.FixturePose.level(0.5, K.STEPS)
for _, key in K.laserKeys do
	for k, b in K.laserBeams(key) do
		pattern = pattern and b.Enabled == (k % 2 == 1)
		if k % 2 == 1 then
			scaled = scaled
				and math.abs(b.Brightness - K.laserValues.brightness) < K.EPS
				and b.Transparency == K.rig.seq(K.laserValues.laserT, halfLevel)
		end
	end
end
check(pattern, "each laser beam is on or off with its engine beam")
check(scaled, "a lit beam's brightness and transparency come from the values and its level")

-- a staff cue on top of the frame: dark holds every beam off
do
	local function allBeams(on: boolean): boolean
		for _, key in K.laserKeys do
			for _, b in K.laserBeams(key) do
				if b.Enabled ~= on then
					return false
				end
			end
		end
		return true
	end
	local allLit = K.builtFrame(1)
	K.renderLasers(allLit, 1 / 60)
	check(allBeams(true), "the engine's frame lights every beam")
	K.renderLasers(allLit, 1 / 60, { dark = true })
	check(allBeams(false), "a dark cue holds every beam off over the engine's frame")
	K.renderLasers(allLit, 1 / 60)
	check(allBeams(true), "the frame after a dark cue every beam is back")
	K.renderLasers(nil, 1 / 60)
	check(allBeams(false), "a frame with no engine frame darkens every laser")
	local one = K.builtFrame(1)
	one.ids = { K.laserKeys[1] }
	K.renderLasers(one, 1 / 60)
	local others = true
	for i, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			others = others and b.Enabled == (i == 1)
		end
	end
	check(others, "a bound laser the engine's emitters don't name stays dark")
	-- the heads under a dark cue: dark, still moving with the show, and lit where it stands the frame after
	K.StadiumRig.render(K.rig, K.aimAll(0, 0, 1), K.colours, 1)
	local lens = select(4, K.headParts(K.key1))
	local aimed = lens.CFrame.RightVector
	K.StadiumRig.render(K.rig, K.aimAll(0.5, 0, 1), K.colours, 1, { dark = true })
	local turned = lens.CFrame.RightVector
	check(K.spotOf(lens).Enabled == false, "a dark cue holds the heads dark")
	check(
		aimed.X ~= turned.X or aimed.Y ~= turned.Y or aimed.Z ~= turned.Z,
		"a head moves on with its intent while dark"
	)
	K.StadiumRig.render(K.rig, K.aimAll(0.5, 0, 1), K.colours, 1)
	check(K.spotOf(lens).Enabled == true, "the frame after a dark cue the heads are lit")
end

-- a laser's beam ends in the world, from its model's name and beam number
local laserEnd = K.laserEnd
local BeamLimit = K.modules.BeamLimit
local limit = K.rig.stops.limit
check(limit ~= nil, "the plan and BowlRoof give the streaming limit")
-- the scan on the real plan: where a ray's x and y aim each laser
local PROD = K.SeoulShowPlan.Production
local FLOOR_CENTRE = PROD.Spots.Floor.Centre
local ROOT_Z = K.SeoulShowPlan.Root.z
local LASER_FLOOR_Y = ROOT_Z + PROD.Spots.Floor.Z
local WALL_Y = ROOT_Z + PROD.LaserWall.Z
local TOP_Y = ROOT_Z + K.SeoulShowPlan.Roof.DryZone.ZMax
local CEIL_Y = ROOT_Z + K.SeoulShowPlan.Roof.DryZone.ZTop
local rowByKey: { [string]: any } = {}
for _, row in PROD.Fixtures do
	rowByKey[row.BindingKey] = row
end
-- a laser's scan window; nil for a class the scan doesn't aim (a new set's, Deck and Rim: the engine aims those alone)
local function scanWindow(key: string): StadiumRenderKit.Window?
	return K.LaserScan.window(K.scanClasses, PROD.Names.LaserAim, rowByKey[key].Aim)
end
local function windowOf(key: string): StadiumRenderKit.Window
	local window = scanWindow(key)
	assert(window ~= nil, key)
	return window
end
local ScanVector = K.Mock.load("return Vector3", "Vector3", {})
-- a laser's elevation held under the band of the ring it hangs on (BeamLimit.under), from its origin o at rest
local function underOwn(key: string, o: any, yaw: number, pitch: number): number
	local ring = K.modules.StadiumLaserStops.ringOf(K.rig.stops, key)
	return if ring ~= nil and limit ~= nil then BeamLimit.under(limit, ring, o.X, o.Y, o.Z, yaw, pitch) else pitch
end
-- the world line a laser's beam should run on at a ray's x and y
local function lineOf(key: string, o: any, x: number, y: number): any
	local window = windowOf(key)
	local bearing = K.LaserScan.bearing(o.X, o.Z, FLOOR_CENTRE.x, FLOOR_CENTRE.y)
	local yaw = bearing + x * window.pan
	local low = K.LaserScan.lowest(o.X, o.Y, o.Z, yaw, FLOOR_CENTRE.x, FLOOR_CENTRE.y, PROD.LaserWall.R, WALL_Y)
	local dx, dy, dz = K.LaserScan.direction(yaw, underOwn(key, o, yaw, K.LaserScan.pitch(window, low, y)))
	return ScanVector.new(dx, dy, dz)
end
-- the aim at a scan's x and y, before any band holds it
local function aimOf(key: string, o: any, x: number, y: number): any
	local window = windowOf(key)
	local bearing = K.LaserScan.bearing(o.X, o.Z, FLOOR_CENTRE.x, FLOOR_CENTRE.y)
	local yaw = bearing + x * window.pan
	local low = K.LaserScan.lowest(o.X, o.Y, o.Z, yaw, FLOOR_CENTRE.x, FLOOR_CENTRE.y, PROD.LaserWall.R, WALL_Y)
	local dx, dy, dz = K.LaserScan.direction(yaw, K.LaserScan.pitch(window, low, y))
	return ScanVector.new(dx, dy, dz)
end
-- a laser the scan doesn't aim: x pans it across its class's Kit window (Rig.Aims) about its row's Yaw, and y raises
-- it from the window's Low (for a window with a LowRule, the lens's own, as the runtime works it out: LaserAimWorld.spans
-- over RigRows' emitters, each named by its BindingKey) to its High
local RIG = K.Kit.ShowVenues.hanmadang.Rig
local RIG_AIMS = RIG.Aims
local ruleLow: { [string]: number } = {}
do
	local function warn(reason: string, detail: string?)
		print(`INFO warned: {reason} {detail or ""}`)
	end
	local names = K.Kit.LaserRigNames
	local production =
		{ Names = { Family = { Laser = PROD.Names.Family.Laser } }, Fixtures = PROD.Fixtures, Anchors = PROD.Anchors }
	local emitters = RigRows.stadium(production, RIG, names, warn)
	local spans = LaserAimWorld.spans(emitters, RIG, names, RigRows.stadiumAnchors(PROD.Anchors), warn)
	for i, e in emitters do
		local span = spans[i]
		if span ~= nil then
			ruleLow[e.id] = math.deg(span.low)
		end
	end
end
local function rigAim(key: string, x: number, y: number): any
	local row = rowByKey[key]
	local window = RIG_AIMS[row.Aim]
	local low = if window == nil then nil elseif window.Low ~= nil then window.Low else ruleLow[key]
	assert(window ~= nil and low ~= nil, key)
	local pitch = low + y * (window.High - low)
	return ScanVector.new(K.LaserScan.direction(math.rad(row.Yaw + x * window.Pan), math.rad(pitch)))
end
-- the engine frame with every beam lit at this x and y of the scan
local function scanFrame(x: number, y: number): any
	return K.engineFrame(function(key: string, _: number, o: any): (number, any)
		return 1, if scanWindow(key) ~= nil then aimOf(key, o, x, y) else rigAim(key, x, y)
	end)
end
-- the rig rendered with the engine frame at this x and y, at frame seconds dt
local function scanAt(x: number, y: number, dt: number)
	K.renderLasers(scanFrame(x, y), dt)
end
-- the plan ring a laser hangs on (its row's Mount), or nil
local ringIdOf: { [string]: number } = {}
for i, ring in PROD.Rings do
	ringIdOf[ring.Id] = i
end
local function ownRing(key: string): any
	local i = ringIdOf[rowByKey[key].Mount]
	return if i ~= nil then PROD.Rings[i] else nil
end
-- how far (level) the beam from o along the world direction d runs over its own ring's annulus from where it starts or
-- first meets it to where it leaves that span: the steel the lens hangs under; 0 when it never passes under the ring
local function ownSpan(key: string, o: any, d: any): number
	local ring = ownRing(key)
	local level = math.sqrt(d.X * d.X + d.Z * d.Z)
	if ring == nil or level == 0 then
		return 0
	end
	local ux, uz = d.X / level, d.Z / level
	local rx, rz = o.X - ring.Centre.x, o.Z + ring.Centre.y
	local half = rx * ux + rz * uz
	local q = rx * rx + rz * rz
	local outer = half * half - (q - ring.OuterR ^ 2)
	if outer <= 0 then
		return 0
	end
	local inner = half * half - (q - ring.InnerR ^ 2)
	if inner > 0 and -half - math.sqrt(inner) > 0 then
		return -half - math.sqrt(inner)
	end
	return math.max(0, -half + math.sqrt(outer))
end
do
	-- with no hit: the beam's end is on its scan line, at the reach but for the limit
	local onLine, limited, cut = true, true, 0
	for _, ray in { { 0, 0.5 }, { 1, 0.8 }, { -1, 0.2 }, { 0.5, 1 } } do
		scanAt(ray[1], ray[2], K.laserValues.refresh)
		for _, key in K.laserKeys do
			for k = 1, K.BEAMS, 2 do
				local o, now = laserEnd(key, k)
				local dir = if scanWindow(key) ~= nil
					then lineOf(key, o, ray[1], ray[2])
					else rigAim(key, ray[1], ray[2])
				local run = (now - o).Magnitude
				local whole = BeamLimit.reach(limit)
				local at = dir * whole
				local allowed =
					math.min(whole, BeamLimit.allowed(limit, o.X, o.Y, o.Z, o.X + at.X, o.Y + at.Y, o.Z + at.Z))
				onLine = onLine and K.vecNear(o + dir * run, now, 1e-3)
				limited = limited and math.abs(run - allowed) < 1e-3
				cut += if allowed < whole - 1e-3 then 1 else 0
			end
		end
	end
	check(onLine, "with no hit a beam ends on its line")
	check(limited, "with no hit a beam runs to the limit's reach but for the streaming limit")
	check(cut > 0, `the streaming limit cuts beams the plan's roof or footprint stands in for ({cut})`)
end
do
	-- every hung ring Out laser over its whole scan (pan and pitch across the window, every beam), with no hit: no beam
	-- ends within its own fixture or its own ring. The failure it catches: a ring laser hangs under its ring's band, and
	-- its scan aimed up and in ended every beam about 2 studs from its lens, on that band (Play, Laser018's Target3)
	local OUT = PROD.Names.LaserAim.Out
	local hung, bad, worst = 0, 0, math.huge
	local X_STEPS, Y_STEPS = 8, 10 -- the scan's grid: x from -1 to 1 and y from 0 to 1 in these many steps
	for xi = 0, X_STEPS do
		for yi = 0, Y_STEPS do
			scanAt(2 * xi / X_STEPS - 1, yi / Y_STEPS, K.laserValues.refresh)
			for _, key in K.laserKeys do
				if rowByKey[key].Aim == OUT and ownRing(key) ~= nil then
					hung += if xi == 0 and yi == 0 then 1 else 0
					local lens = K.models[key]:FindFirstChild(K.R.Lens)
					for k = 1, K.BEAMS do
						local o, now = laserEnd(key, k)
						local d = now - o
						local run = math.sqrt(d.X * d.X + d.Z * d.Z)
						local own = math.max(ownSpan(key, o, d), lens.Size.Magnitude)
						worst = math.min(worst, run - own)
						bad += if run <= own then 1 else 0
					end
				end
			end
		end
	end
	check(
		hung > 0 and bad == 0,
		`{hung} hung ring Out lasers' beams run past their own fixture and ring over the whole scan ({bad} don't, least `
			.. `margin {worst})`
	)
	-- the plan's limits at steep angles, with no hit: at the steepest tilt a lens at or under ZMax whose beam crosses ZMax
	-- over the roof ends at it, and one above ZMax ends no further than the roof's top and the footprint's radius
	scanAt(0, 1, K.laserValues.refresh)
	local atTop, topCount, atRadius, radiusCount = true, 0, true, 0
	for _, key in K.laserKeys do
		local o, now = laserEnd(key, 1)
		if o.Y <= TOP_Y then
			atTop = atTop and now.Y <= TOP_Y + 1e-3
			topCount += 1
		else
			local dx, dz = now.X - limit.centreX, now.Z - limit.centreZ
			atRadius = atRadius and math.sqrt(dx * dx + dz * dz) <= limit.radius + 1e-3 and now.Y <= CEIL_Y + 1e-3
			radiusCount += 1
		end
	end
	check(atTop and topCount > 0, `with no hit a rising beam from under ZMax ends at it over the roof ({topCount})`)
	check(
		atRadius and radiusCount > 0,
		`with no hit a lens above ZMax ends within the footprint and ZTop ({radiusCount})`
	)
end
do
	-- a stubbed hit shortens at a moved aim; a still beam writes nothing before the refresh. A lens under the clearance
	-- plane (a stage set's) gets no hit: a beam it drew to a hit that near would dip under the plane and darken the laser
	-- and its partner (brief 51 item 92), which isn't what this checks
	local planeY = ROOT_Z + PROD.Anchors.Ceiling.Z
	K.laserHit = function(origin: any, dir: any): any
		if origin.Y < planeY then
			return nil
		end
		return { Position = origin + dir.Unit * 2, Normal = dir.Unit, Distance = 2 }
	end
	scanAt(0.7, 0.6, K.laserValues.refresh)
	local shortAtMoved, shortened = true, 0
	for _, key in K.laserKeys do
		local o, now = laserEnd(key, 1)
		if o.Y >= planeY then
			shortAtMoved = shortAtMoved and math.abs((now - o).Magnitude - 2) < 1e-3
			shortened += 1
		end
	end
	shortAtMoved = shortAtMoved and shortened > 0
	check(shortAtMoved, "a stubbed hit shortens a beam at a moved aim")
	scanAt(0.7, 0.65, 1 / 60)
	local restingPositions: { [any]: any } = {}
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			restingPositions[b.Attachment1] = b.Attachment1.Position
		end
	end
	K.laserCasts = 0
	scanAt(0.7, 0.65, K.laserValues.refresh / 2 - 1e-3)
	local unwritten = K.laserCasts == 0
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			unwritten = unwritten and b.Attachment1.Position == restingPositions[b.Attachment1]
		end
	end
	check(unwritten, "a still beam neither casts nor moves before the refresh")
	K.laserHit = nil
end
-- every beam lit along its built line, or nudged off it
local builtLit = K.builtFrame(1)
local NUDGE = 0.02
local nudgedLit = K.engineFrame(function(key: string, k: number): (number, any)
	return 1, (K.builtDir(key, k) + ScanVector.new(NUDGE, NUDGE, 0)).Unit
end)
local KEY = K.laserKeys[1]
-- a hit HIT studs along every line: its end is there
local HIT = 20
K.laserHit = function(origin: any, dir: any): any
	local at = origin + dir.Unit * HIT
	return { Position = at, Normal = dir.Unit, Distance = HIT }
end
K.renderLasers(builtLit, K.laserValues.refresh)
local shortened = true
for _, key in K.laserKeys do
	for k = 1, K.BEAMS do
		local o, now = laserEnd(key, k)
		shortened = shortened and math.abs((now - o).Magnitude - HIT) < 1e-3
	end
end
check(shortened, "a stubbed hit shortens a beam to the hit")

-- the casts per lit beam: a still one waits for the refresh, a moved one casts, a dark one doesn't
local LIT = #K.laserKeys * K.BEAMS
K.laserCasts = 0
K.renderLasers(builtLit, K.laserValues.refresh / 2 - 1e-3)
check(K.laserCasts == 0, `a still beam doesn't recast before the refresh ({K.laserCasts})`)
K.renderLasers(builtLit, K.laserValues.refresh / 2 + 2e-3)
check(K.laserCasts == LIT, `a still beam recasts at the refresh ({K.laserCasts} of {LIT})`)
K.laserCasts = 0
K.renderLasers(nudgedLit, 1 / 60)
check(K.laserCasts == LIT, `a moved beam recasts ({K.laserCasts} of {LIT})`)
K.laserCasts = 0
K.renderLasers(K.builtFrame(0), 1)
check(K.laserCasts == 0, `a dark beam doesn't cast ({K.laserCasts})`)
K.renderLasers(nudgedLit, 1 / 60)
check(K.laserCasts == LIT, `a beam casts on its first lit frame ({K.laserCasts} of {LIT})`)
-- a hit within the step writes nothing
local _, before = laserEnd(KEY, 1)
local HIT_NEAR = HIT + K.laserValues.step / 2
K.laserHit = function(origin: any, dir: any): any
	return { Position = origin + dir.Unit * HIT_NEAR, Normal = dir.Unit, Distance = HIT_NEAR }
end
K.renderLasers(nudgedLit, K.laserValues.refresh)
local _, after = laserEnd(KEY, 1)
check(K.vecNear(before, after), "a length that moved less than the step isn't written")

-- what stops a beam: the params each laser casts with, by the plan's Pylon of its row
K.laserHit = nil
local StadiumLaserStops = K.modules.StadiumLaserStops
local Family = K.SeoulShowPlan.Production.Names.Family
local function compound(pylon: number): any
	return K.section:FindFirstChild(
		K.StadiumRigNames.CompoundPrefix .. string.format(K.StadiumRigNames.CompoundDigits, pylon)
	)
end
local function excluded(set: { [any]: boolean }, inst: any): boolean
	local x = inst
	while x ~= nil do
		if set[x] then
			return true
		end
		x = x.Parent
	end
	return false
end
local rowOf: { [string]: any } = {}
local speakers, others = {}, {}
for _, row in K.SeoulShowPlan.Production.Fixtures do
	rowOf[row.BindingKey] = row
	if row.Family == Family.Speaker then
		table.insert(speakers, row)
	end
	if row.Family == Family.Head or row.Family == Family.LedBar then
		table.insert(others, row)
	end
end
check(#speakers > 0, `the plan has Speaker rows ({#speakers})`)
local ownCompound, otherCompound, ownSpeaker, otherSpeaker, restOfRig, ringsNoOwn = true, true, true, true, true, true
local pylons: { [number]: string } = {}
for _, key in K.laserKeys do
	pylons[rowOf[key].Pylon] = key
end
for pylon, key in pylons do
	local set = {}
	for _, inst in StadiumLaserStops.paramsFor(K.rig.stops, key).FilterDescendantsInstances do
		set[inst] = true
	end
	for p = 1, 8 do
		local c = compound(p)
		if p == pylon then
			ownCompound = ownCompound and excluded(set, c)
		else
			otherCompound = otherCompound and not excluded(set, c)
		end
	end
	for _, row in speakers do
		local isOwn = pylon ~= 0 and row.Pylon == pylon
		local at = excluded(set, K.models[row.BindingKey])
		if isOwn then
			ownSpeaker = ownSpeaker and at
		else
			otherSpeaker = otherSpeaker and not at
		end
		ringsNoOwn = ringsNoOwn and (pylon ~= 0 or not at)
	end
	for _, row in others do
		restOfRig = restOfRig and excluded(set, K.models[row.BindingKey])
	end
	restOfRig = restOfRig and excluded(set, K.models[key])
end
check(pylons[0] ~= nil and pylons[1] ~= nil, "the lasers include ring and pylon ones")
check(ownCompound, "a laser's own compound doesn't stop its beam")
check(otherCompound, "another pylon's compound stops a beam")
check(ownSpeaker, "a laser's own pylon's speakers don't stop its beam")
check(otherSpeaker, "another pylon's speakers and the PA stop a beam")
check(ringsNoOwn, "a ring laser has no own speakers")
check(restOfRig, "the rig's other fixtures don't stop a beam")
local frameSteel = K.section:FindFirstChild(K.StadiumRigNames.FrameModel)
local frameIn = frameSteel ~= nil
for _, key in pylons do
	local set = {}
	for _, inst in StadiumLaserStops.paramsFor(K.rig.stops, key).FilterDescendantsInstances do
		set[inst] = true
	end
	frameIn = frameIn and not excluded(set, frameSteel)
end
check(frameIn, "the rig's frame stops a beam")
do
	-- the exclusion holds at an inward aim: a stub whose ray meets the caster's own compound 5 studs out and any other's 60 out
	-- answers each cast by its list, so every beam ends at the other's
	local OWN_AT, OTHER_AT = 5, 60
	local pylonOfParams: { [any]: number } = {}
	local listOf: { [any]: { [any]: boolean } } = {}
	for pylon, key in pylons do
		local params = StadiumLaserStops.paramsFor(K.rig.stops, key)
		pylonOfParams[params] = pylon
		local set = {}
		for _, inst in params.FilterDescendantsInstances do
			set[inst] = true
		end
		listOf[params] = set
	end
	K.laserHit = function(origin: any, dir: any, params: any): any
		local set, own = listOf[params], pylonOfParams[params]
		local at: number? = nil
		for p = 1, 8 do
			if not excluded(set, compound(p)) then
				at = if p == own then OWN_AT else OTHER_AT
				if p == own then
					break
				end
			end
		end
		if at == nil then
			return nil
		end
		return { Position = origin + dir.Unit * at, Normal = dir.Unit, Distance = at }
	end
	scanAt(0, 0.5, K.laserValues.refresh)
	K.laserHit = nil
	local passesOwn = true
	for _, key in K.laserKeys do
		for k = 1, K.BEAMS do
			local o, now = laserEnd(key, k)
			passesOwn = passesOwn and math.abs((now - o).Magnitude - OTHER_AT) < 1e-3
		end
	end
	check(passesOwn, "at an inward aim a laser's own compound doesn't stop it and another's does")
	-- the real steel: a stub ray that honours the Exclude list over every built part, for the one laser under test (the
	-- others' rays hit nothing), so a beam's end is where the list and the built geometry put it
	local function steelStops()
		local RING_CHUNK = string.match(K.framePySrc, '\nCHUNK_RINGS = "(%w+)"')
		assert(RING_CHUNK ~= nil, "seoul_production_rig.py names its rings' chunk")
		local builtParts: { any } = {}
		for _, d in K.section:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(builtParts, d)
			end
		end
		-- the distance along a world ray (dir a vector, its length the ray's) where it enters the part's box, or nil
		local function slabHit(part: any, origin: any, dir: any): number?
			local cf = part.CFrame
			local rel = origin - cf.Position
			local lo, hi = 0, 1
			for _, axis in
				{ { cf.RightVector, part.Size.X }, { cf.UpVector, part.Size.Y }, { cf.LookVector, part.Size.Z } }
			do
				local u = axis[1]
				local at = rel.X * u.X + rel.Y * u.Y + rel.Z * u.Z
				local along = dir.X * u.X + dir.Y * u.Y + dir.Z * u.Z
				local half = axis[2] / 2
				if along == 0 then
					if math.abs(at) > half then
						return nil
					end
				else
					local a, b = (-half - at) / along, (half - at) / along
					lo, hi = math.max(lo, math.min(a, b)), math.min(hi, math.max(a, b))
					if lo > hi then
						return nil
					end
				end
			end
			return lo * dir.Magnitude
		end
		-- the steel ray from the lens of key at the ray's x and y: the part each of its beams stopped on, and the distance
		local function castOnSteel(key: string, y: number): (any?, number)
			local lens = K.models[key]:FindFirstChild(K.R.Lens)
			local from = lens.CFrame * lens:FindFirstChild(K.R.Origin).Position
			local hitPart: any = nil
			local hitAt = math.huge
			K.laserHit = function(origin: any, dir: any, params: any): any
				if (origin - from).Magnitude > 1e-3 then
					return nil
				end
				local set = {}
				for _, inst in params.FilterDescendantsInstances do
					set[inst] = true
				end
				hitPart, hitAt = nil, math.huge
				for _, part in builtParts do
					local at = slabHit(part, origin, dir)
					if at ~= nil and at < hitAt and not excluded(set, part) then
						hitPart, hitAt = part, at
					end
				end
				return if hitPart ~= nil
					then { Position = origin + dir.Unit * hitAt, Normal = dir.Unit, Distance = hitAt }
					else nil
			end
			scanAt(0, y, K.laserValues.refresh)
			K.laserHit = nil
			return hitPart, hitAt
		end
		-- a ray's y for an elevation in degrees, in the laser's class's window
		local function yAtPitch(key: string, degrees: number): number
			local window = K.LaserScan.window(K.scanClasses, K.SeoulShowPlan.Production.Names.LaserAim, rowOf[key].Aim)
			assert(window ~= nil, key)
			local lens = K.models[key]:FindFirstChild(K.R.Lens)
			local o = lens.CFrame * lens:FindFirstChild(K.R.Origin).Position
			local prod = K.SeoulShowPlan.Production
			local centre = prod.Spots.Floor.Centre
			local low = K.LaserScan.lowest(
				o.X,
				o.Y,
				o.Z,
				K.LaserScan.bearing(o.X, o.Z, centre.x, centre.y),
				centre.x,
				centre.y,
				prod.LaserWall.R,
				K.SeoulShowPlan.Root.z + prod.LaserWall.Z
			)
			return ((math.rad(degrees) - low) / (window.high - low)) ^ (1 / window.curve)
		end
		local function isRing(part: any): boolean
			local chunk = if part ~= nil then part.Parent else nil
			return chunk ~= nil and string.sub(chunk.Name, 1, #RING_CHUNK) == RING_CHUNK and chunk.Parent == frameSteel
		end
		-- every beam of the laser ends at the distance
		local BAND_NEAR = 2 -- studs: a ring's chords and lines hang a little under the band the plan gives
		local function endsAt(key: string, at: number, within: number?): boolean
			local near = if within ~= nil then within else K.laserValues.step + 1e-3
			for k = 1, K.BEAMS do
				local o, now = laserEnd(key, k)
				if math.abs((now - o).Magnitude - at) > near then
					return false
				end
			end
			return true
		end
		local PYLON_PITCH, RING_FAR_PITCH = 20, 2
		local pylonOut: string?, ringOut: string? = nil, nil
		for _, key in K.laserKeys do
			if rowOf[key].Aim == K.SeoulShowPlan.Production.Names.LaserAim.Out then
				if rowOf[key].Pylon == 0 and ringOut == nil then
					ringOut = key
				elseif rowOf[key].Pylon ~= 0 and pylonOut == nil then
					pylonOut = key
				end
			end
		end
		assert(pylonOut ~= nil and ringOut ~= nil, "the plan has pylon and ring Out lasers")
		local pylonHit, pylonAt = castOnSteel(pylonOut, yAtPitch(pylonOut, PYLON_PITCH))
		check(isRing(pylonHit) and endsAt(pylonOut, pylonAt), `a pylon laser's rising beam ends on a ring ({pylonAt})`)
		local farHit, farAt = castOnSteel(ringOut, yAtPitch(ringOut, RING_FAR_PITCH))
		local ownLens = K.models[ringOut]:FindFirstChild(K.R.Lens)
		local ownOrigin = ownLens.CFrame * ownLens:FindFirstChild(K.R.Origin).Position
		check(
			isRing(farHit) and endsAt(ringOut, farAt) and farAt > ownLens.Size.Magnitude,
			`a ring laser's beam passes under its own ring and ends on another ring across the bowl ({farAt})`
		)
		-- a ring laser's scan stays under its own ring's band (BeamLimit.under), so on the built steel no pitch up the
		-- window ends its beam on that ring over its lens; the stadium's tower shapes stay under the rig (item 46)
		-- a stop on a ring before the line is the lens's hang past the span over its lens is on that ring
		local hang = ownRing(ringOut).ZMin - rowByKey[ringOut].Position.z
		local clearOwn, nearest = true, math.huge
		for yi = 0, 10 do
			local ownHit, ownAt = castOnSteel(ringOut, yi / 10)
			local o, now = laserEnd(ringOut, 3)
			local d = now - o
			local level = math.sqrt(d.X * d.X + d.Z * d.Z) / d.Magnitude
			if isRing(ownHit) then
				nearest = math.min(nearest, ownAt)
				clearOwn = clearOwn and ownAt * level > ownSpan(ringOut, o, d) + hang
			end
		end
		check(
			clearOwn,
			`a ring laser's own ring over its lens never stops its beam, at any pitch (nearest ring stop {nearest})`
		)
		local inOwnLens = slabHit(ownLens, ownOrigin, ownLens.CFrame.LookVector)
		check(inOwnLens == 0, "a ring laser's origin stands in its own lens, which doesn't stop its beam")
		-- a Down lens never rises into its own band, and a pylon lens's top takes it over the rings
		local ringDown: string? = nil
		for _, key in K.laserKeys do
			if rowOf[key].Aim == K.SeoulShowPlan.Production.Names.LaserAim.Down then
				ringDown = key
				break
			end
		end
		assert(ringDown ~= nil, "the plan has Down lasers")
		local downHit = castOnSteel(ringDown, 1)
		check(not isRing(downHit), "a Down laser at the top of its tilt doesn't stop on a ring")
		local roofHit = castOnSteel(pylonOut, 1)
		check(not isRing(roofHit), "a pylon laser at the top of its tilt clears the rings")
		-- a ring not streamed in: with no hit the plan's band stops a ring laser's beam about where the built ring does. A
		-- pylon lens's rising beam ends sooner, at the roof's ZMax
		scanAt(0, yAtPitch(ringOut, RING_FAR_PITCH), K.laserValues.refresh)
		check(endsAt(ringOut, farAt, BAND_NEAR), "with no hit a ring laser's beam stops at the plan's ring")
	end
	steelStops()
end
-- a fixture or compound streaming builds the lists again
local leavingCompound = compound(1)
local beforeList = #StadiumLaserStops.paramsFor(K.rig.stops, pylons[1]).FilterDescendantsInstances
leavingCompound.Parent = nil
K.sectionRemoved:Fire(leavingCompound)
local gone = #StadiumLaserStops.paramsFor(K.rig.stops, pylons[1]).FilterDescendantsInstances
leavingCompound.Parent = K.section
K.sectionAdded:Fire(leavingCompound)
local back = #StadiumLaserStops.paramsFor(K.rig.stops, pylons[1]).FilterDescendantsInstances
check(gone == beforeList - 1 and back == beforeList, "a compound's streaming builds its laser's list again")

-- what a beam never stops on: a player's character and an NPC body folder, listed as they arrive; a new character too
local function inBeamList(inst: any): boolean
	return table.find(StadiumLaserStops.paramsFor(K.rig.stops, pylons[1]).FilterDescendantsInstances, inst) ~= nil
end
local characterAdded = K.signal()
local walker = K.Mock.new("Player")
walker.CharacterAdded = characterAdded
walker.Character = K.bodyModel("WalkerBody")
check(not inBeamList(walker.Character), "a player not joined yet isn't in a beam's list")
table.insert(K.playerList, walker)
K.playerAdded:Fire(walker)
check(inBeamList(walker.Character), "a joining player's character is in a beam's list")
local firstBody = walker.Character
walker.Character = K.bodyModel("WalkerBody2")
check(not inBeamList(walker.Character), "a new character waits for its CharacterAdded")
characterAdded:Fire(walker.Character)
check(inBeamList(walker.Character), "a respawned character is in a beam's list")
firstBody.Parent = nil
K.crowdRoot = K.bodyModel(K.CROWD_ROOT)
local otherChild = K.bodyModel("NotABodyFolder")
K.workspaceAdded:Fire(otherChild)
check(not inBeamList(K.crowdRoot), "another workspace child lists nothing again")
K.workspaceAdded:Fire(K.crowdRoot)
check(inBeamList(K.crowdRoot), "a crowd folder arriving is in a beam's list")
check(not inBeamList(otherChild), "a workspace child that isn't a body folder stays out of a beam's list")

do
	-- no plan: the whole rig and every compound excluded, warned once, no limit
	K.Mock.clearWarnings()
	local planless = StadiumLaserStops.new({
		root = K.rigModel,
		bodies = {},
		warn = function(_, message: string)
			K.record(message)
		end,
	})
	local planlessSet = {}
	for _, inst in StadiumLaserStops.paramsFor(planless, KEY).FilterDescendantsInstances do
		planlessSet[inst] = true
	end
	local allCompounds = true
	for p = 1, 8 do
		allCompounds = allCompounds and planlessSet[compound(p)] == true
	end
	check(
		planlessSet[K.rigModel] == true and allCompounds and planless.limit == nil and #K.Mock.warnings == 1,
		"with no plan the rig and every compound are excluded, there is no limit, warned once"
	)
end
-- end height: every point stays over the floor, at any x and y: hits short of it, then no hit, where the limit ends a beam
local steady = true
for _, hitAt in { 2, 40, math.huge } do
	K.laserHit = function(origin: any, dir: any): any
		if hitAt >= dir.Magnitude then
			return nil
		end
		return { Position = origin + dir.Unit * hitAt, Normal = dir.Unit, Distance = hitAt }
	end
	for _, x in { -1, -0.5, 0, 0.5, 1 } do
		for _, y in { 0, 0.2, 0.5, 0.8, 1 } do
			scanAt(x, y, 1)
			for _, key in K.laserKeys do
				for k = 1, K.BEAMS do
					local _, now = laserEnd(key, k)
					steady = steady and now.Y >= LASER_FLOOR_Y - 1e-3
				end
			end
		end
	end
end
K.laserHit = nil
check(steady, "no end lies under the floor, at any x and y")
K.renderLasers(builtLit, 1)

-- ---------------------------------------------------------------- rest
K.StadiumRig.render(K.rig, K.aimAll(1, 0, 1), K.colours, 1)
K.StadiumRig.rest(K.rig)
local dark = true
for _, f in K.manifest.fixtures do
	local _, _, _, lens = K.headParts(f.bindingKey)
	dark = dark and K.spotOf(lens).Enabled == false and K.beamsOf(lens)[1].Enabled == false
end
local lasersBack = true
for _, key in K.laserKeys do
	for _, b in K.laserBeams(key) do
		lasersBack = lasersBack
			and b.Enabled == false
			and K.vecNear(b.Attachment1.Position, K.builtTargets[b.Attachment1])
	end
end
check(K.allAtBuilt(), "rest puts every part back where it was built")
check(dark, "rest darkens every head")
check(lasersBack, "rest darkens every laser and puts its ends back")
K.scope:clean()
check(K.live(K.added) == 0 and K.live(K.removing) == 0, "the scope disconnects the rig's signals")
check(
	K.live(K.playerAdded) == 0 and K.live(K.workspaceAdded) == 0 and K.live(characterAdded) == 0,
	"the scope disconnects the players' and workspace's signals"
)

K.finish()
