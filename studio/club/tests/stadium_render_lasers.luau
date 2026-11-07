--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_lasers.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the lasers on the real stadium rig: LaserFan and BeamLimit, what stops a beam, the rays' colours and rest, through StadiumRig
-- directly, then the session's BASELINE lasers. StadiumRenderKit builds the world.
-- It checks:
--   the lasers' turns (LaserGroups through StadiumRig and LaserFan's gate): a room or BASELINE frame on a third of the rig on
--     its middle three beams, the next group each beat, a nil beat holding; a burst on every laser and valid ray, at full on a
--     frame with no lit ray; reduce motion holding the group with no burst; a cue's sweep, a tower shape and a limited frame whole;
--   lasers: each beam on or off with its ray, its transparency, brightness and widths from the ray and the frame; on the
--     real Kit's scan, at x 0 every class pans at the bowl's centre, x and y move yaw and pitch through the class's
--     window, with no hit its end on that line at the reach but for the head clip and the streaming limit (BeamLimit),
--     whose rules hold at the new angles (a pylon lens's rising beam at ZMax over the roof, a ring lens above ZMax at the
--     radius, a floor never reached); a stubbed hit shortens a beam to the hit, at a moved aim too; another pylon's
--     compound and speaker stop a beam, its own don't, at an inward aim too; a ring laser has no own; the rig's steel is on
--     no list, so on a stub ray that honours the list over the real built parts a pylon laser's and a ring laser's beams end
--     on a ring, a ring laser's own ring beyond its lens stops it, and its own lens, which its origin stands in, doesn't; on the
--     real Kit a look's rest aims every class below level, a Down laser's top doesn't stop on a ring and a pylon laser's clears them; with no
--     hit the plan's ring band stops a ring laser's beam where the built ring does; a still beam
--     doesn't recast or write before the refresh, a moved one does, a y alone too, a dark one doesn't and a relit one
--     does; at full down tilt every beam's line meets the plan's LaserWall at its top, on any yaw; an accent ray takes the accent where the level's lasers
--     take it, white otherwise, warning nothing, each colour's ColorSequence made once and rest clearing the colour memo;
--   rest: every part back where built, every light and beam off, every laser end at its built place;
--   a beam's lists hold a joining player's character, a respawned one and a body folder as each arrives;
--   a frame's tower shape (TowerShapes): every Wall and Speaker laser lit in the accent up the target's nearest column, white on
--     its onset, dark in the cut, every other laser dark;
--   a BASELINE frame's lasers (StadiumBaseLasers over StadiumRig, then the session): at Rave they light with their aims moving
--     frame to frame, rays ClubRave's with even units mirrored and the heads' State left alone, easing up from dark and
--     down to it, faster when the room's frames wait; at Club dark but for a burst, there the club sweep's sums; dark at once with no state
--     (reduce motion) and under a dark cue, whose sweep's frames win over them; a level whose fixtures leave the accent off
--     the lasers keeps them lit, white; the venue's Lasers family off gives none; no projectors warns once;
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check
StadiumRenderKit.directRig(K)

K.StadiumRig.render(
	K.rig,
	K.laserFrame(function(k: number): StadiumRenderKit.LaserRay
		return { x = K.restX(k), y = 0.5, intensity = if k % 2 == 1 then 1 else 0, role = K.BASE, valid = true }
	end, 2, 0.5),
	K.colours,
	1 / 60
)
local pattern, scaled = true, true
for _, key in K.laserKeys do
	for k, b in K.laserBeams(key) do
		pattern = pattern and b.Enabled == (k % 2 == 1)
		if k % 2 == 1 then
			scaled = scaled
				and math.abs(b.Brightness - K.laserValues.brightness * 0.5) < K.EPS
				and math.abs(b.Transparency.Keypoints[1].Value - K.laserValues.laserT) < K.EPS
		end
	end
end
check(pattern, "each laser beam is on or off with its ray")
check(scaled, "a lit beam's brightness and transparency come from the frame and the room's values")

-- a staff cue on top of the frame: dark holds every beam off, its laser frames replace the room's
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
	local function rays(level: number): any
		return K.laserFrame(function(k: number): StadiumRenderKit.LaserRay
			return { x = K.restX(k), y = 0.5, intensity = level, role = K.BASE, valid = true }
		end, 2, 0.5)
	end
	local allLit, allOff = rays(1), rays(0)
	K.StadiumRig.render(K.rig, allLit, K.colours, 1 / 60)
	check(allBeams(true), "the room's frames light every beam")
	K.StadiumRig.render(K.rig, allLit, K.colours, 1 / 60, { dark = true })
	check(allBeams(false), "a dark cue holds every beam off over the room's frames")
	K.StadiumRig.render(K.rig, allLit, K.colours, 1 / 60)
	check(allBeams(true), "the frame after a dark cue every beam is back")
	K.StadiumRig.render(K.rig, allOff, K.colours, 1 / 60, { dark = false, lasers = allLit.room.lasers })
	check(allBeams(true), "a cue's laser frames replace the room's")
	K.StadiumRig.render(K.rig, allOff, K.colours, 1 / 60, { dark = false })
	check(allBeams(false), "a cue with no laser frames leaves the room's")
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

-- the turns (LaserGroups): at most a third of the rig on three beams each, whole on a burst, a cue's sweep and exempt frames whole
do
	local LaserGroups = K.modules.LaserGroups
	local TURN_LIT, TURN_BEAMS, WHOLE = #K.laserKeys // LaserGroups.COUNT, 3, #K.laserKeys
	-- a room frame the gate applies to, each ray from fn
	local function turnFrame(fn: (k: number) -> StadiumRenderKit.LaserRay): any
		local f: any = K.laserFrame(fn, 2, 0.5)
		for _, one in f.room.lasers do
			one.limited = nil
		end
		return f
	end
	local function ray(level: number, valid: boolean?): (k: number) -> StadiumRenderKit.LaserRay
		return function(k: number): StadiumRenderKit.LaserRay
			return { x = K.restX(k), y = 0.5, intensity = level, role = K.BASE, valid = valid ~= false }
		end
	end
	-- lasers with a beam on, the beams on, and the first laser lit
	local function counts(): (number, number, string?)
		local lit, beams, first = 0, 0, nil
		for _, key in K.laserKeys do
			local on = 0
			for _, b in K.laserBeams(key) do
				on += if b.Enabled then 1 else 0
			end
			if on > 0 then
				lit += 1
				first = if first == nil then key else first
			end
			beams += on
		end
		return lit, beams, first
	end
	local dt = 1 / 60
	local full = turnFrame(ray(1))
	local function show(frame: any, over: any?, base: any?, beat: number?, calm: boolean?)
		K.StadiumRig.render(K.rig, frame, K.colours, dt, over, nil, nil, base, beat, calm)
	end
	show(full, nil, nil, 0)
	local lit0, beams0, first0 = counts()
	check(
		lit0 == TURN_LIT and beams0 == TURN_LIT * TURN_BEAMS,
		`a room frame lights {TURN_LIT} lasers on 3 beams ({lit0}, {beams0})`
	)
	local middle = true
	for _, key in K.laserKeys do
		local b = K.laserBeams(key)
		middle = middle and not b[1].Enabled and not b[5].Enabled
	end
	check(middle, "the kept beams are the fan's middle three")
	show(full, nil, nil, 1)
	local lit1, _, first1 = counts()
	check(lit1 == TURN_LIT and first1 ~= first0, "the next beat is another group's turn")
	show(full, nil, nil, nil)
	local _, _, firstHeld = counts()
	check(firstHeld == first1, "a nil beat holds the group")
	show(full, nil, nil, LaserGroups.COUNT)
	local _, _, firstBack = counts()
	check(firstBack == first0, "the turns come round")
	show(full, nil, nil, 0)
	local one = turnFrame(function(k: number): StadiumRenderKit.LaserRay
		return { x = K.restX(k), y = 0.5, intensity = if k == 1 then 1 else 0, role = K.BASE, valid = true }
	end)
	show(one, nil, nil, 0)
	local litOne, beamsOne = counts()
	check(litOne == TURN_LIT and beamsOne == TURN_LIT, "a laser lighting one ray keeps it")
	-- base's frames take turns too
	show(turnFrame(ray(0)), nil, full.room.lasers, 0)
	local litBase, beamsBase = counts()
	check(litBase == TURN_LIT and beamsBase == TURN_LIT * TURN_BEAMS, "BASELINE's frames take turns")
	-- a burst
	local burst = turnFrame(function(k: number): StadiumRenderKit.LaserRay
		return { x = K.restX(k), y = 0.5, intensity = if k == 3 then 0.5 else 0, role = K.BASE, valid = true }
	end)
	burst.allAccent = true
	show(burst, nil, nil, 0)
	local litBurst, beamsBurst = counts()
	check(
		litBurst == WHOLE and beamsBurst == WHOLE * K.BEAMS,
		`a burst fires every laser on every beam ({litBurst}, {beamsBurst})`
	)
	local sameLevel = true
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			sameLevel = sameLevel and b.Enabled
		end
	end
	check(sameLevel, "a burst lights the rays the row left dark")
	local noneLit = turnFrame(ray(0))
	noneLit.allAccent = true
	show(noneLit, nil, nil, 0)
	local litNone, beamsNone = counts()
	check(litNone == WHOLE and beamsNone == WHOLE * K.BEAMS, "a burst on a frame with no lit ray still fires, at full")
	local unsafe = turnFrame(function(k: number): StadiumRenderKit.LaserRay
		return { x = K.restX(k), y = 0.5, intensity = if k == 3 then 1 else 0, role = K.BASE, valid = k ~= 1 }
	end)
	unsafe.allAccent = true
	show(unsafe, nil, nil, 0)
	local _, beamsUnsafe = counts()
	check(beamsUnsafe == WHOLE * (K.BEAMS - 1), "a burst leaves an invalid ray dark")
	-- reduce motion: one group held, no burst
	show(full, nil, nil, 0)
	local _, _, firstCalm = counts()
	show(full, nil, nil, 1, true)
	local litCalm, _, heldCalm = counts()
	check(litCalm == TURN_LIT and heldCalm == firstCalm, "reduce motion holds the group through the beats")
	show(burst, nil, nil, 2, true)
	local litCalmBurst = counts()
	check(litCalmBurst == TURN_LIT, "reduce motion takes no burst")
	-- exempt
	show(turnFrame(ray(0)), { dark = false, lasers = full.room.lasers }, nil, 0)
	local litSweep, beamsSweep = counts()
	check(litSweep == WHOLE and beamsSweep == WHOLE * K.BEAMS, "a cue's sweep stays whole-rig on every beam")
	local limited = turnFrame(ray(1))
	for _, f in limited.room.lasers do
		f.limited = true
	end
	show(limited, nil, nil, 0)
	local litLimited = counts()
	check(litLimited == WHOLE, "a limited frame selects itself")
	local shaped = turnFrame(ray(0))
	local towers = K.SeoulShowPlan.Production.Pylons
	local onTowers = 0
	for _, row in K.SeoulShowPlan.Production.Fixtures do
		for _, f in shaped.room.lasers do
			if f.projectorId == row.BindingKey and towers[row.Pylon] ~= nil then
				f.shape = { offset = 1, level = 1, white = false, scan = 0.5 }
				onTowers += 1
			end
		end
	end
	show(shaped, nil, nil, 0)
	local litShaped, beamsShaped = counts()
	check(
		litShaped == onTowers and litShaped > TURN_LIT and beamsShaped == onTowers * K.BEAMS,
		"a tower shape keeps its five beams on every laser it names"
	)
	show(turnFrame(ray(0)), nil, nil, 0)
	local dark = counts()
	check(dark == 0, "the turns leave a dark frame dark")
end

-- a laser's beam ends in the world, from its model's name and beam number
local function laserEnd(key: string, k: number): (any, any, any)
	local lens = K.models[key]:FindFirstChild(K.R.Lens)
	local b = K.laserBeams(key)[k]
	return lens.CFrame * lens:FindFirstChild(K.R.Origin).Position,
		lens.CFrame * b.Attachment1.Position,
		lens.CFrame * K.builtTargets[b.Attachment1]
end
local BeamLimit = K.modules.BeamLimit
local limit = K.rig.stops.limit
check(limit ~= nil, "the plan and DryZone give the streaming limit")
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
local function windowOf(key: string): StadiumRenderKit.Window
	local window = K.LaserScan.window(K.scanClasses, PROD.Names.LaserAim, rowByKey[key].Aim)
	assert(window ~= nil, key)
	return window
end
local ScanVector = K.Mock.load("return Vector3", "Vector3", {})
-- the world line a laser's beam should run on at a ray's x and y
local function lineOf(key: string, o: any, x: number, y: number): any
	local window = windowOf(key)
	local bearing = K.LaserScan.bearing(o.X, o.Z, FLOOR_CENTRE.x, FLOOR_CENTRE.y)
	local yaw = bearing + x * window.pan
	local low = K.LaserScan.lowest(o.X, o.Y, o.Z, yaw, FLOOR_CENTRE.x, FLOOR_CENTRE.y, PROD.LaserWall.R, WALL_Y)
	local dx, dy, dz = K.LaserScan.direction(yaw, K.LaserScan.pitch(window, low, y))
	return ScanVector.new(dx, dy, dz)
end
-- every ray lit at this x and y
local function scanFrame(x: number, y: number): StadiumRenderKit.Frame
	return K.laserFrame(function(_: number): StadiumRenderKit.LaserRay
		return { x = x, y = y, intensity = 1, role = K.BASE, valid = true }
	end, 1, 1)
end
do
	-- with no hit: the beam's end is on its scan line, at the reach but for the limit
	local onLine, limited, cut = true, true, 0
	for _, ray in { { 0, 0.5 }, { 1, 0.8 }, { -1, 0.2 }, { 0.5, 1 } } do
		K.StadiumRig.render(K.rig, scanFrame(ray[1], ray[2]), K.colours, K.laserValues.refresh)
		for _, key in K.laserKeys do
			for k = 1, K.BEAMS, 2 do
				local o, now = laserEnd(key, k)
				local dir = lineOf(key, o, ray[1], ray[2])
				local run = (now - o).Magnitude
				local whole = K.laserReach
				local at = dir * whole
				local allowed =
					math.min(whole, BeamLimit.allowed(limit, o.X, o.Y, o.Z, o.X + at.X, o.Y + at.Y, o.Z + at.Z))
				onLine = onLine and K.vecNear(o + dir * run, now, 1e-3)
				limited = limited and math.abs(run - allowed) < 1e-3
				cut += if allowed < whole - 1e-3 then 1 else 0
			end
		end
	end
	check(onLine, "with no hit a beam ends on its scan line")
	check(limited, "with no hit a beam runs to the reach but for the streaming limit")
	check(cut > 0, `the streaming limit cuts beams the plan's roof or footprint stands in for ({cut})`)
	-- x 0 pans at the bowl's centre, for every class, whichever way the lens was built to face; the ends only move, no lens
	local atCentre, lensesStill = true, true
	local lensFrames: { [string]: any } = {}
	for _, key in K.laserKeys do
		lensFrames[key] = K.models[key]:FindFirstChild(K.R.Lens).CFrame
	end
	K.StadiumRig.render(K.rig, scanFrame(0, 0.5), K.colours, K.laserValues.refresh)
	for _, key in K.laserKeys do
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		lensesStill = lensesStill and lens.CFrame == lensFrames[key]
		for k = 1, K.BEAMS do
			local o, now = laserEnd(key, k)
			local d = now - o
			local toCentre = math.atan2(o.Z + FLOOR_CENTRE.y, FLOOR_CENTRE.x - o.X)
			local off = (math.atan2(-d.Z, d.X) - toCentre + math.pi) % (2 * math.pi) - math.pi
			atCentre = atCentre and math.abs(off) < 1e-3
		end
	end
	check(atCentre, "at x 0 every laser's beams pan at the bowl's centre")
	check(lensesStill, "the lens stays where it was built")
	-- the far ends of the windows: x the pan's half, y the class's low and high
	local panEdge, pitchEnds = true, true
	K.StadiumRig.render(K.rig, scanFrame(1, 1), K.colours, K.laserValues.refresh)
	for _, key in K.laserKeys do
		local o, now = laserEnd(key, 1)
		local d = (now - o).Unit
		local window = windowOf(key)
		local toCentre = math.atan2(o.Z + FLOOR_CENTRE.y, FLOOR_CENTRE.x - o.X)
		local off = (math.atan2(-d.Z, d.X) - toCentre + math.pi) % (2 * math.pi) - math.pi
		panEdge = panEdge and math.abs(off - window.pan) < 1e-3
		pitchEnds = pitchEnds and math.abs(math.asin(d.Y) - window.high) < 1e-3
	end
	check(panEdge, "x 1 pans its class's half from the centre")
	check(pitchEnds, "y 1 tilts to its class's high")

	-- the plan's limits at the new angles, with no hit: at the steepest tilt a lens at or under ZMax whose beam crosses ZMax
	-- over the roof ends at it, and one above ZMax ends no further than the roof's top and the footprint's radius
	K.StadiumRig.render(K.rig, scanFrame(0, 1), K.colours, K.laserValues.refresh)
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
-- full down tilt: every beam's line meets the wall at its top, on any yaw, and no end lies on the floor; a beam there still
-- sweeps
local atWallTop, wallTopped = true, 0
for _, x in { -1, -0.5, 0, 0.5, 1 } do
	K.StadiumRig.render(K.rig, scanFrame(x, 0), K.colours, K.laserValues.refresh)
	for _, key in K.laserKeys do
		for k = 1, K.BEAMS do
			local o, now = laserEnd(key, k)
			local d = (now - o).Unit
			-- along the line to the wall in plan
			local rx, rz = o.X - FLOOR_CENTRE.x, o.Z + FLOOR_CENTRE.y
			local a = d.X * d.X + d.Z * d.Z
			local b = rx * d.X + rz * d.Z
			local c = rx * rx + rz * rz - PROD.LaserWall.R * PROD.LaserWall.R
			local toWall = (-b + math.sqrt(b * b - a * c)) / a
			atWallTop = atWallTop and math.abs(o.Y + d.Y * toWall - WALL_Y) < 1e-3 and now.Y > LASER_FLOOR_Y
			wallTopped += 1
		end
	end
end
check(atWallTop and wallTopped > 0, "at full down tilt every beam's line meets the first inner wall at its top")
local downKey: string? = nil
for _, key in K.laserKeys do
	if rowByKey[key].Aim == PROD.Names.LaserAim.Down then
		downKey = key
		break
	end
end
assert(downKey ~= nil, "the plan has Down lasers")
K.StadiumRig.render(K.rig, scanFrame(-0.5, 0), K.colours, K.laserValues.refresh)
local _, lowA = laserEnd(downKey, 1)
K.StadiumRig.render(K.rig, scanFrame(0.5, 0), K.colours, K.laserValues.refresh)
local _, lowB = laserEnd(downKey, 1)
check(not K.vecNear(lowA, lowB), "a beam at its lowest aim still sweeps")
do
	-- a stubbed hit shortens at a moved aim; the y alone moves it and casts; a still beam writes
	-- nothing before the refresh
	K.laserHit = function(origin: any, dir: any): any
		return { Position = origin + dir.Unit * 2, Normal = dir.Unit, Distance = 2 }
	end
	K.StadiumRig.render(K.rig, scanFrame(0.7, 0.6), K.colours, K.laserValues.refresh)
	local shortAtMoved = true
	for _, key in K.laserKeys do
		local o, now = laserEnd(key, 1)
		shortAtMoved = shortAtMoved and math.abs((now - o).Magnitude - 2) < 1e-3
	end
	check(shortAtMoved, "a stubbed hit shortens a beam at a moved aim")
	K.laserCasts = 0
	K.StadiumRig.render(K.rig, scanFrame(0.7, 0.65), K.colours, 1 / 60)
	check(K.laserCasts == #K.laserKeys * K.BEAMS, `a y alone recasts ({K.laserCasts})`)
	local restingPositions: { [any]: any } = {}
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			restingPositions[b.Attachment1] = b.Attachment1.Position
		end
	end
	K.laserCasts = 0
	K.StadiumRig.render(K.rig, scanFrame(0.7, 0.65), K.colours, K.laserValues.refresh / 2 - 1e-3)
	local unwritten = K.laserCasts == 0
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			unwritten = unwritten and b.Attachment1.Position == restingPositions[b.Attachment1]
		end
	end
	check(unwritten, "a still beam on the scan neither casts nor moves before the refresh")
	K.laserHit = nil
end
-- every ray lit at its own fan place at frame seconds dt
local function fanFrame(x: ((k: number) -> number)?): StadiumRenderKit.Frame
	return K.laserFrame(function(k: number): StadiumRenderKit.LaserRay
		return { x = if x ~= nil then x(k) else K.restX(k), y = 0.5, intensity = 1, role = K.BASE, valid = true }
	end, 1, 1)
end
local KEY = K.laserKeys[1]
-- a hit HIT studs along every line: its end is there
local HIT = 20
K.laserHit = function(origin: any, dir: any): any
	local at = origin + dir.Unit * HIT
	return { Position = at, Normal = dir.Unit, Distance = HIT }
end
K.StadiumRig.render(K.rig, fanFrame(), K.colours, K.laserValues.refresh)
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
K.StadiumRig.render(K.rig, fanFrame(), K.colours, K.laserValues.refresh / 2 - 1e-3)
check(K.laserCasts == 0, `a still beam doesn't recast before the refresh ({K.laserCasts})`)
K.StadiumRig.render(K.rig, fanFrame(), K.colours, K.laserValues.refresh / 2 + 2e-3)
check(K.laserCasts == LIT, `a still beam recasts at the refresh ({K.laserCasts} of {LIT})`)
K.laserCasts = 0
local function nudged(k: number): number
	return K.restX(k) * 0.9 + 0.02 -- every ray moves, the fan's middle one too
end
K.StadiumRig.render(K.rig, fanFrame(nudged), K.colours, 1 / 60)
check(K.laserCasts == LIT, `a moved beam recasts ({K.laserCasts} of {LIT})`)
K.laserCasts = 0
K.StadiumRig.render(
	K.rig,
	K.laserFrame(function(): StadiumRenderKit.LaserRay
		return { x = 0, y = 0.5, intensity = 0, role = K.BASE, valid = true }
	end, 1, 1),
	K.colours,
	1
)
check(K.laserCasts == 0, `a dark beam doesn't cast ({K.laserCasts})`)
K.StadiumRig.render(K.rig, fanFrame(nudged), K.colours, 1 / 60)
check(K.laserCasts == LIT, `a beam casts on its first lit frame ({K.laserCasts} of {LIT})`)
-- a hit within the step writes nothing
local _, before = laserEnd(KEY, 1)
local HIT_NEAR = HIT + K.laserValues.step / 2
K.laserHit = function(origin: any, dir: any): any
	return { Position = origin + dir.Unit * HIT_NEAR, Normal = dir.Unit, Distance = HIT_NEAR }
end
K.StadiumRig.render(K.rig, fanFrame(nudged), K.colours, K.laserValues.refresh)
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
	K.StadiumRig.render(K.rig, scanFrame(0, 0.5), K.colours, K.laserValues.refresh)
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
			K.StadiumRig.render(K.rig, scanFrame(0, y), K.colours, K.laserValues.refresh)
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
		local PYLON_PITCH, RING_FAR_PITCH, RING_OWN_PITCH = 20, 2, 30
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
		local ownHit, ownAt = castOnSteel(ringOut, yAtPitch(ringOut, RING_OWN_PITCH))
		check(
			isRing(ownHit) and endsAt(ringOut, ownAt) and ownAt > 0,
			`a ring laser's own ring beyond its lens stops its beam there ({ownAt})`
		)
		local inOwnLens = slabHit(ownLens, ownOrigin, ownLens.CFrame.LookVector)
		check(inOwnLens == 0, "a ring laser's origin stands in its own lens, which doesn't stop its beam")
		-- the stadium's aim on the real values: a look's rest aims below level, a Down lens never rises into its own band, and
		-- a roof sweep's top takes a pylon lens over the rings
		local rest = K.Kit.ShowVenues.hanmadang.Show.Lasers.baseTilt
		local allLow = true
		for _, key in K.laserKeys do
			allLow = allLow and yAtPitch(key, 0) > rest
		end
		check(allLow, "a look's rest aims every laser below level")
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
		K.StadiumRig.render(K.rig, scanFrame(0, yAtPitch(ringOut, RING_FAR_PITCH)), K.colours, K.laserValues.refresh)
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
			K.StadiumRig.render(K.rig, scanFrame(x, y), K.colours, 1)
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
K.StadiumRig.render(K.rig, fanFrame(), K.colours, 1)

K.Mock.clearWarnings()
K.StadiumRig.render(
	K.rig,
	K.laserFrame(function(): StadiumRenderKit.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = K.ACCENT, valid = true }
	end, 1, 1),
	K.colours,
	1 / 60
)
local centred = true
for _, key in K.laserKeys do
	local lens = K.models[key]:FindFirstChild(K.R.Lens)
	local origin = lens.CFrame * lens:FindFirstChild(K.R.Origin).Position
	local yaws = {}
	for k, b in K.laserBeams(key) do
		local now = lens.CFrame * b.Attachment1.Position - origin
		yaws[k] = math.atan2(-now.Z, now.X)
	end
	for k = 2, K.BEAMS do
		centred = centred and math.abs(yaws[k] - yaws[1]) < 1e-4
	end
end
check(centred, "with every ray at x 0 every beam ends at the fan's centre yaw")
check(#K.Mock.warnings == 0, `an accent ray warns nothing ({#K.Mock.warnings})`)
local function raysFrame(role: StadiumRenderKit.ColourRole): StadiumRenderKit.Frame
	return K.laserFrame(function(): StadiumRenderKit.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = role, valid = true }
	end, 1, 1)
end
local firstBeam = K.laserBeams(K.laserKeys[1])[1]
local otherBeam = K.laserBeams(K.laserKeys[2])[1]
K.VenueColours.frame(K.colours, K.ACCENT_A, nil, true)
K.StadiumRig.render(K.rig, raysFrame(K.ACCENT), K.colours, 1 / 60)
check(K.raysShow(K.VIOLET), "an accent ray takes the accent")
local violetSeq = firstBeam.Color
check(otherBeam.Color == violetSeq, "a colour's ColorSequence is made once")
K.VenueColours.frame(K.colours, K.ACCENT_B, nil, true)
K.StadiumRig.render(K.rig, raysFrame(K.ACCENT), K.colours, 1 / 60)
check(K.raysShow(K.RED), "an accent ray follows the frame's accent")
K.StadiumRig.render(K.rig, raysFrame(K.BASE), K.colours, 1 / 60)
check(K.raysShow(K.WHITE), "a base ray is white")
K.VenueColours.frame(K.colours, K.ACCENT_A, nil, false)
K.StadiumRig.render(K.rig, raysFrame(K.ACCENT), K.colours, 1 / 60)
check(K.raysShow(K.WHITE), "an accent ray is white where the level's lasers don't take the accent")
K.VenueColours.frame(K.colours, K.ACCENT_A, nil, true)
K.StadiumRig.render(K.rig, raysFrame(K.ACCENT), K.colours, 1 / 60)
check(firstBeam.Color == violetSeq, "back on a colour reuses its ColorSequence")
local written = firstBeam.Color
firstBeam.Color = nil
K.StadiumRig.render(K.rig, raysFrame(K.ACCENT), K.colours, 1 / 60)
check(firstBeam.Color == nil, "a colour that hasn't changed isn't written")
firstBeam.Color = written
K.StadiumRig.rest(K.rig)
firstBeam.Color = nil
K.StadiumRig.render(K.rig, raysFrame(K.ACCENT), K.colours, 1 / 60)
check(firstBeam.Color == violetSeq, "rest clears the colour memo, so the next lit write lands")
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

StadiumRenderSession.add(K)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)

-- a BASELINE frame's lasers
local function baselineLasers()
	local StadiumBaseLasers = require("../client/StadiumBaseLasers")
	local ClubSweep = require("../client/ClubSweep")
	local raveP = assert(K.ClubRave.params(K.Kit.ClubLife.Client))
	local detail = K.Kit.Detail
	-- the ease's gap as RigStadiumSetup wires it: a fade-in ramp, on the floor's rate
	local GAP = 1 / K.venue.Show.Flash.CalmRate
	local DT = 1 / 60
	local BEAT = 0.5
	local baseValues: StadiumBaseLasers.Values = {
		flashGap = GAP,
		fade = detail.LASER_FADE,
		fan = detail.LASER_FAN,
		sweep = detail.LASER_SWEEP,
		span = detail.LASER_FAN / 2 + detail.LASER_SWEEP,
		period = detail.LASER_PERIOD,
		tiltPeriod = detail.LASER_TILT_PERIOD,
		spreadMin = detail.HEAD_SPREAD_MIN,
		dropTime = detail.DROP_TIME,
		lead = K.Kit.ClubLife.Client.CueLead,
	}
	local projectors: { StadiumRenderKit.Projector } = {}
	for i, key in K.laserKeys do
		projectors[i] = { id = key, rayCount = K.BEAMS, coordinate = i, side = if i % 2 == 0 then -1 else 1 }
	end
	local said: { string } = {}
	local function newBase(list: { StadiumRenderKit.Projector }?): StadiumBaseLasers.Base
		return StadiumBaseLasers.new({
			params = raveP,
			projectors = list,
			values = baseValues,
			warn = function(m: string)
				table.insert(said, m)
			end,
		})
	end
	-- the heads' State at song time pos on a track with one drop at dropAt, at the level
	local function stateAt(level: string, pos: number, dropAt: number): any
		local sec = K.ClubRave.newSection()
		K.ClubRave.section(
			sec,
			{ { t = dropAt, kind = K.ClubRave.CUE.DROP, peak = false } },
			pos,
			BEAT,
			raveP.RampBeats
		)
		return K.ClubRave.frame({}, raveP, level, pos / BEAT, BEAT, sec, 0.5, 0, 0, nil)
	end
	local EMPTY: any = { heads = {}, headCount = 0, room = nil, row = nil, accent = K.ACCENT_A, energy = 0 }
	local function litBeams(): number
		local count = 0
		for _, key in K.laserKeys do
			for _, b in K.laserBeams(key) do
				count += if b.Enabled then 1 else 0
			end
		end
		return count
	end
	local function endsOf(): { [any]: any }
		local out = {}
		for _, key in K.laserKeys do
			for k, b in K.laserBeams(key) do
				out[key .. ":" .. k] = b.Attachment1.Position
			end
		end
		return out
	end
	local function movedSince(endsThen: { [any]: any }): number
		local count = 0
		for name, was in endsOf() do
			count += if was ~= endsThen[name] then 1 else 0
		end
		return count
	end
	K.VenueColours.frame(K.colours, K.ACCENT_A, nil, true)
	K.StadiumRig.look(K.rig, nil)
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT)

	-- Rave, just after a drop (RaveLasers: inside DropFanBeats every group is on): the ease rises over one flash gap
	local base = newBase(projectors)
	local at = 20.1
	local heads = stateAt(K.ClubRave.RAVE, at, 20)
	local lastShare = 0
	local climbing = true
	local frames
	for _ = 1, math.ceil(GAP / DT) do
		frames = StadiumBaseLasers.step(base, heads, true, false, false, at, DT)
		local peak = 0
		for _, ray in (assert(frames, "BASELINE at Rave gives frames"))[1].rays do
			peak = math.max(peak, ray.intensity)
		end
		climbing = climbing and peak >= lastShare
		lastShare = peak
	end
	check(climbing and lastShare > 0, "BASELINE's lasers ease up from dark")
	check(base.ease == 1, `the ease is full after one flash gap ({base.ease})`)
	check(heads.beamG == nil, "the lasers leave the heads' State alone")
	local own = base.own
	local a, b =
		(assert(frames, "BASELINE at Rave gives frames"))[1].rays,
		(assert(frames, "BASELINE at Rave gives frames"))[2].rays
	local g1, yaw1, tilt1 = K.ClubRave.beam(own, 1, 1, K.BEAMS)
	check(a[1].x == yaw1 and a[1].y == tilt1 and a[1].intensity == g1, "a ray is ClubRave.beam's, at the full ease")
	check(b[1].x == -a[K.BEAMS].x, "a side -1 projector mirrors a side 1 projector")
	do
		local sameSide = newBase({
			{ id = K.laserKeys[1], rayCount = K.BEAMS, coordinate = 1, side = 1 },
			{ id = K.laserKeys[2], rayCount = K.BEAMS, coordinate = 2, side = 1 },
		})
		local both =
			assert(StadiumBaseLasers.step(sameSide, heads, true, false, false, at, 1), "two on one side give frames")
		check(both[2].rays[1].x == both[1].rays[1].x, "two projectors on one side move alike, whatever their index")
	end
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT, nil, nil, nil, frames)
	check(litBeams() > 0, `a BASELINE frame at Rave lights the lasers ({litBeams()})`)
	local endsThen = endsOf()
	heads = stateAt(K.ClubRave.RAVE, at + 0.25, 20)
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at + 0.25, DT)
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT, nil, nil, nil, frames)
	check(movedSince(endsThen) > 0, "their aims move from frame to frame")

	-- a dark cue and reduce motion (no state): dark at once
	check(StadiumBaseLasers.step(base, heads, true, false, true, at, DT) == nil, "a dark cue gives no frames")
	check(base.ease == 0, "a dark cue ends the ease")
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT, { dark = true })
	check(litBeams() == 0, "a dark cue holds every laser dark")
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at, 1)
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT, { dark = true }, nil, nil, frames)
	check(litBeams() == 0, "a dark cue wins over BASELINE's frames")
	check(StadiumBaseLasers.step(base, nil, true, false, false, at, DT) == nil, "reduce motion gives no frames")
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT)
	check(litBeams() == 0, "reduce motion leaves every laser dark")

	-- LASER SWEEP's frames win over BASELINE's
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at, 1)
	local swept = K.laserFrame(function(_: number): StadiumRenderKit.LaserRay
		return { x = 0, y = 0, intensity = 0, role = K.BASE, valid = true }
	end, 1, 1) :: any
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT, { dark = false, lasers = swept.room.lasers }, nil, nil, frames)
	check(litBeams() == 0, "a cue's sweep frames replace BASELINE's")

	-- out of BASELINE: down over the fade to dark, over one flash gap where the room's frames wait
	local function framesToDark(roomWaits: boolean): number
		local count = 0
		base.ease = 1
		while StadiumBaseLasers.step(base, heads, false, roomWaits, false, at, DT) ~= nil do
			count += 1
		end
		return count
	end
	check(
		math.abs(framesToDark(false) - detail.LASER_FADE / DT) <= 1,
		`the lasers ease out over LASER_FADE ({framesToDark(false)} frames)`
	)
	check(math.abs(framesToDark(true) - GAP / DT) <= 1, "with the room's frames waiting they ease out over a flash gap")
	base.ease = 1
	StadiumBaseLasers.clear(base)
	check(base.ease == 0, "clear ends the ease")

	-- a level whose fixtures leave the accent off the lasers: lit, white (LaserAims' rule, VenueColours.ray's)
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at, 1)
	K.VenueColours.frame(K.colours, K.ACCENT_A, nil, false)
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT, nil, nil, nil, frames)
	check(litBeams() > 0, "a level whose fixtures leave the accent off the lasers keeps them lit")
	local allWhite = true
	for _, key in K.laserKeys do
		for _, beam in K.laserBeams(key) do
			local white = K.colours.palette.white
			local c = beam.Color.Color
			allWhite = allWhite and (not beam.Enabled or (c.R == white.x and c.G == white.y and c.B == white.z))
		end
	end
	check(allWhite, "and every lit beam shows white")
	K.VenueColours.frame(K.colours, K.ACCENT_A, nil, true)

	-- Club: dark far from a drop; on a burst the club sweep, by its own sums stated here
	local club = newBase(projectors)
	local far = stateAt(K.ClubRave.CLUB, 20, 100)
	check(
		StadiumBaseLasers.step(club, far, true, false, false, 20, 1) == nil,
		"at Club no burst leaves the lasers dark"
	)
	local burst = stateAt(K.ClubRave.CLUB, 20.5, 20)
	local swell = 0.5
	frames = StadiumBaseLasers.step(club, burst, true, false, false, 20.5, 1)
	local rays = (assert(frames, "a burst at Club gives frames"))[1].rays
	local turn = 2 * math.pi
	local spread = detail.HEAD_SPREAD_MIN + (1 - detail.HEAD_SPREAD_MIN) * swell
	local sway = detail.LASER_SWEEP * math.sin(turn * 20.5 / detail.LASER_PERIOD)
	local span = detail.LASER_FAN / 2 + detail.LASER_SWEEP
	check(
		K.near(rays[1].x, (sway - spread * detail.LASER_FAN / 2) / span),
		"a burst's first ray stands at the fan's edge, swung"
	)
	check(K.near(rays[K.BEAMS].x, (sway + spread * detail.LASER_FAN / 2) / span), "its last ray at the other edge")
	check(K.near(rays[1].y, (1 - math.cos(turn * 20.5 / detail.LASER_TILT_PERIOD)) / 2), "its y the tilt's share")
	check(rays[1].intensity == 1 and rays[1].role == K.ACCENT, "at the full ease, in the accent")
	check(K.near(ClubSweep.ease(1, 1), 1) and K.near(ClubSweep.ease(1, 0), 0), "the ease runs 0 to 1")
	local lead = stateAt(K.ClubRave.CLUB, 20 - K.Kit.ClubLife.Client.CueLead / 2, 20)
	check(StadiumBaseLasers.step(club, lead, true, false, false, 20, 1) ~= nil, "the lead before a drop is a burst too")
	local afterBurst = stateAt(K.ClubRave.CLUB, 20 + detail.DROP_TIME + 1, 20)
	check(
		StadiumBaseLasers.step(club, afterBurst, true, false, false, 20, DT) ~= nil,
		"after the burst the fan eases down"
	)
	check(club.ease < 1, "it has begun to")

	-- no projectors: warned once on BASELINE, nothing shown
	local none = newBase(nil)
	check(StadiumBaseLasers.step(none, heads, true, false, false, at, DT) == nil, "no projectors gives no frames")
	StadiumBaseLasers.step(none, heads, true, false, false, at, DT)
	check(#said == 1 and string.find(said[1], "StadiumBaseLasers", 1, true) ~= nil, "no projectors warns once")

	-- the session: its heads' State and room's projectors reach the rig; the venue's Lasers family off gives none
	K.StadiumRig.render(K.rig, EMPTY, K.colours, DT)
	local realState = K.levelsSeen.state
	local liveState = heads
	K.levelsSeen.state = function(_: any): any
		return liveState
	end
	local roomHandle = table.clone(K.handle)
	roomHandle.room = { lasers = { projectors = projectors } }
	local function runSession(v: any): number
		local session = K.RigStadium.start({
			rig = K.rigModel,
			venueId = v.Id,
			venue = v,
			show = roomHandle,
			bus = K.bus,
			track = K.SoundNames.Attr.Track,
			warn = K.record,
		})
		K.frame = EMPTY
		for _ = 1, 3 do
			K.render:Fire(GAP)
		end
		local shown = litBeams()
		session.scope:clean()
		session.release()
		return shown
	end
	check(runSession(K.venue) > 0, "the session lights the lasers on a BASELINE frame")
	check(litBeams() == 0, "its stop rests them")
	local switchedOff = table.clone(K.venue)
	switchedOff.Show = table.clone(K.venue.Show)
	switchedOff.Show.Families = table.clone(K.venue.Show.Families)
	switchedOff.Show.Families.Lasers = false
	check(runSession(switchedOff) == 0, "the venue's Lasers family off gives no BASELINE lasers")
	K.levelsSeen.state = realState
	check(runSession(K.venue) == 0, "with no state (reduce motion, no grid) the session's lasers stay dark")
end
baselineLasers()

-- a frame's tower shape on the real plan and Kit: every Wall and Speaker laser lit in the accent, its beams up the
-- target's nearest column, stopped by a cast that names no clip; white on its onset; a cut leaves it dark; the others' frames
-- stay dark and warn nothing
local function towerShapes()
	local TowerShapes = K.modules.TowerShapes
	local PLAN = K.SeoulShowPlan.Production
	local AIM = PLAN.Names.LaserAim
	local shapes = K.Kit.ShowVenues.hanmadang.Show.TowerShapes
	K.laserHit = nil
	local function frameFor(level: number, white: boolean): StadiumRenderKit.Frame
		local made = K.laserFrame(function(_: number): StadiumRenderKit.LaserRay
			return { x = 0, y = 0, intensity = 0, role = K.BASE, valid = true }
		end, 1, 1)
		for _, f in (made :: any).room.lasers do
			local aim = rowOf[f.projectorId].Aim
			if aim == AIM.Wall or aim == AIM.Speaker then
				(f :: any).shape = { offset = 3, level = level, white = white, scan = 0.5 }
			end
		end
		return made
	end
	-- whether a beam's ColorSequence holds the colour, exactly as the fan writes it
	local function holds(beam: any, v: any): boolean
		local c = beam.Color.Color
		return math.abs(c.R - v.x) < K.EPS and math.abs(c.G - v.y) < K.EPS and math.abs(c.B - v.z) < K.EPS
	end
	K.VenueColours.frame(K.colours, K.ACCENT_A, nil, true)
	local warned = #K.Mock.warnings
	K.StadiumRig.render(K.rig, frameFor(1, false), K.colours, 1 / 60)
	local shapeLasers, onColumn, inColour, darkOthers = 0, 0, 0, 0
	local otherLasers = 0
	for _, key in K.laserKeys do
		local row = rowOf[key]
		local beams = K.laserBeams(key)
		if row.Aim == AIM.Wall or row.Aim == AIM.Speaker then
			shapeLasers += 1
			local o, now = laserEnd(key, 1)
			local column = assert(TowerShapes.column(PLAN.Pylons, row.Pylon, 3, o.X, -o.Z))
			local z = TowerShapes.height(shapes, PLAN.LaserWall.Z, column.z, 0.5, 1, PLAN.LaserBeams)
			local x, y, w, reach = TowerShapes.aim(o.X, o.Y, o.Z, column, K.SeoulShowPlan.Root.z + z, shapes.past)
			local want = o + ScanVector.new(x, y, w) * reach
			if (now - want).Magnitude < 1e-3 then
				onColumn += 1
			end
			if beams[1].Enabled and holds(beams[1], K.VIOLET) then
				inColour += 1
			end
		else
			otherLasers += 1
			if not beams[1].Enabled then
				darkOthers += 1
			end
		end
	end
	check(shapeLasers == 4 * #PLAN.Pylons, "a shape's frame has every Wall and Speaker laser")
	check(onColumn == shapeLasers, "each ends past the target's nearest column at its fan's height: " .. onColumn)
	check(inColour == shapeLasers, "each lit in the accent: " .. inColour)
	check(darkOthers == otherLasers and #K.Mock.warnings == warned, "the other lasers dark, nothing warned")
	K.StadiumRig.render(K.rig, frameFor(1, true), K.colours, 1 / 60)
	local wallKey = K.laserKeys[1]
	for _, key in K.laserKeys do
		if rowOf[key].Aim == AIM.Wall then
			wallKey = key
			break
		end
	end
	check(holds(K.laserBeams(wallKey)[1], K.WHITE), "its refire shows white")
	K.StadiumRig.render(K.rig, frameFor(0, false), K.colours, 1 / 60)
	check(not K.laserBeams(wallKey)[1].Enabled, "its cut leaves the beam dark")
end
towerShapes()
K.finish()
