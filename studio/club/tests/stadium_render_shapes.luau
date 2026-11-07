--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_shapes.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the lasers' colours, a tower shape and the session's BASELINE lasers on the real stadium rig, through StadiumRig
-- directly, then the session. StadiumRenderKit builds the world; the lasers' aim, scan and stops are stadium_render_lasers.
-- It checks:
--   a laser's colours (StadiumRig directly): an accent ray takes the accent where the level's lasers take it, white otherwise,
--     warning nothing, each colour's ColorSequence made once and rest clearing the colour memo;
--   a frame's tower shape (TowerShapes): every Wall and Speaker laser lit in the accent up the target's nearest column, white on
--     its onset, dark in the cut, every other laser dark;
--   a BASELINE frame's lasers (StadiumBaseLasers over StadiumRig, then the session): at Rave they light with their aims moving
--     frame to frame, rays ClubRave's with even units mirrored and the heads' State left alone, easing up from dark and
--     down to it, faster when the room's frames wait; at Club dark but for a burst, there the club sweep's sums; dark at once with no state
--     (reduce motion) and under a dark cue, whose sweep's frames win over them; a level whose fixtures leave the accent off
--     the lasers keeps them lit, white; the venue's Lasers family off gives none; no projectors warns once.
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check
StadiumRenderKit.directRig(K)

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

-- the session builds its own rig, so the direct one's scope goes
K.scope:clean()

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
	local laserEnd = K.laserEnd
	local ScanVector = K.Mock.load("return Vector3", "Vector3", {})
	local rowOf: { [string]: any } = {}
	for _, row in PLAN.Fixtures do
		rowOf[row.BindingKey] = row
	end
	local shapes = K.Kit.ShowVenues.hanmadang.Show.TowerShapes
	K.laserHit = nil
	local function frameFor(level: number, white: boolean): StadiumRenderKit.Frame
		local made = K.laserFrame(function(_: number): StadiumRenderKit.LaserRay
			return { x = 0, y = 0, intensity = 0, role = K.BASE, valid = true }
		end, 1, 1)
		for _, f in (made :: any).room.lasers do
			local aim = rowOf[f.projectorId].Aim
			if aim == AIM.Wall or aim == AIM.Speaker then
				(f :: any).shape = { offset = 3, level = level, white = white }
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
			local z =
				TowerShapes.height(shapes, PLAN.Spots.Floor.Centre.z, PLAN.LaserWall.Z, column.z, 1, PLAN.LaserBeams)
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
