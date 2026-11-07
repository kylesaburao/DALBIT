--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_session.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of RigStadium's session over a fake show handle on the real stadium rig: music and the frame's input, the haze, the session's
-- colours and its stop. The session's venue is hanmadang's entry with ECLIPSE's Show and Rave. StadiumRenderKit builds the world.
-- It checks:
--   RigStadium over a fake show handle: the frame's input from the stadium's placed music player (track,
--     TimePosition, TimeLength, a seek as a jump at the venue's Rave.NominalBeat), the comfort record from the player's
--     reduce motion and the venue's Show.Flash.CalmRate, the heads lit; the heads' BASELINE levels on the venue's bus
--     (VenueHeadLevels: every head at the cones' Glow under reduce motion); the VenueShows entry set and cleared; no
--     music rests the rig dark and clears the bus's heads and wash, with one warning; stop disconnects everything, rests
--     the rig and clears the bus's heads and wash; no show handle is idle, warned;
--   the session's colours, Kit's by RoomSettings.Accents: heads, cones and patches follow frame.accent whatever an intent's colour
--     or the bus's white says, go white with a lit impact_white ray in the frame and only then, an accent ray takes the accent and a base ray white, and an ambient wash sample at the
--     venue's floor gives exactly Kit's blue (off under reduce motion);
--   the session's cones as it stops and on a thin venue: with no Plan a venue warns once and draws no cones; a venue with no
--     PatchImage warns once and draws its beams with no pool; the lasers draw at the Beams' LaserWidth times today's width, the
--     Beams' LaserBrightness and LaserEmission; stop destroys every cone, its pool, the folder, and moves none of them;
--   the bowl's haze (brief 44, StadiumHaze over the session with hanmadang's Haze and its Plan module found in the shared
--     folder): at start its folder is under workspace with one cell per StadiumHazePlan cell, each emitter at the thin
--     rate; it stays thin with no energy, its rates rise frame by frame at an energy of 1, fall back to thin with no
--     music, and stop destroys the folder; the rig's Swell (the DANCE disc's breath) is a level in 0..1 at an energy of 1, unset with
--     no music and at stop.
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check

StadiumRenderSession.add(K)
check(K.music ~= nil and K.music.ClassName == "AudioPlayer", "the stadium's placed music player is built")
check(
	K.VenueBeams.hasCones(K.VenueBeams.of(K.venue, K.ClubWarn.new("stadium_render", K.record))),
	"hanmadang's Beams draw cones"
)
K.Mock.clearWarnings()
local idle = K.RigStadium.start({
	rig = K.rigModel,
	venueId = K.venue.Id,
	venue = K.venue,
	show = nil,
	bus = K.bus,
	track = K.SoundNames.Attr.Track,
	warn = K.record,
})
check(idle.scope:size() == 0 and #K.Mock.warnings == 1, "no show handle is an idle session, warned")

K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
local s = K.RigStadium.start({
	rig = K.rigModel,
	venueId = K.venue.Id,
	venue = K.venue,
	show = K.handle,
	bus = K.bus,
	track = K.SoundNames.Attr.Track,
	warn = K.record,
})
check(K.VenueShows.of(K.venue.Id) == K.fakeSession, "the session is the venue's VenueShows entry")
check(
	K.blastCalls.start == 1 and K.blastCalls.deps.entry == K.venue and K.blastCalls.deps.plan == K.SeoulShowPlan,
	"the session starts the venue's blasts over its entry and plan"
)
check(K.cueCalls.start == 1 and K.cueCalls.deps.entry == K.venue, "the session starts the staff's cues over its entry")

-- the haze's emitters' rates, in cell order, and whether each is its cell's rate at a step
local H = K.venue.Haze
local cells = K.StadiumHazePlan.cells(K.SeoulShowPlan, H)
local hazeFolder = K.Mock.workspace:FindFirstChild(K.HazeNames.Folder)
local function hazeRates(): { number }
	local rates = {}
	if hazeFolder ~= nil then
		for _, box in hazeFolder:GetChildren() do
			local e = box:FindFirstChild(K.HazeNames.Emitter)
			table.insert(rates, if e ~= nil then e.Rate else -1)
		end
	end
	return rates
end
local function hazeAt(step: number): boolean
	local rates = hazeRates()
	if #rates ~= #cells then
		return false
	end
	for i, cell in cells do
		if math.abs(rates[i] - K.StadiumHazePlan.density(H, step) * cell.area) > K.EPS then
			return false
		end
	end
	return true
end
local function hazeTotal(): number
	local total = 0
	for _, r in hazeRates() do
		total += r
	end
	return total
end
check(hazeFolder ~= nil and hazeFolder.Parent == K.Mock.workspace, "the haze's folder is under workspace at start")
check(#cells > 0 and #hazeRates() == #cells, `the haze has one cell per plan cell ({#hazeRates()} of {#cells})`)
check(hazeAt(0), "the haze starts thin")
K.render:Fire(1)
local first = K.inputs[#K.inputs]
check(
	first ~= nil and first.trackKey == K.TRACK and first.songTime == 10 and first.duration == 200,
	"the input is the player's track, time and length"
)
check(first ~= nil and first.jumped == false, "the first frame is no jump")
check(
	K.comfort.reduceMotion == true and K.comfort.flashMaxRate == K.venue.Show.Flash.CalmRate,
	"the comfort record is the player's and the venue's"
)
check(K.spotOf(K.lens1).Brightness > 0, "the session lights the heads from the session frame")
check(K.spotOf(K.lens1).Enabled == false, "a head's SpotLight stays off while the cones draw")
check(K.busAt(K.GLOW), "under reduce motion every head's BASELINE level on the bus is the cones' Glow")
K.music.TimePosition = 11
K.render:Fire(1)
check(K.inputs[#K.inputs].jumped == false, "a frame along the run is no jump")
K.music.TimePosition = 11 + 1 + 10 * K.venue.Rave.NominalBeat
K.render:Fire(1)
check(K.inputs[#K.inputs].jumped == true, "a seek is a jump")

K.Mock.clearWarnings()
K.tagRemoved:Fire(K.music)
local steps = #K.inputs
K.render:Fire(1 / 60)
K.render:Fire(1 / 60)
check(#K.inputs == steps, "no music steps no session")
check(K.spotOf(K.lens1).Enabled == false and K.allAtBuilt(), "no music rests the rig dark")
check(next(K.bus.heads) == nil, "no music clears the bus's heads")
check(#K.Mock.warnings == 1, `no music warns once ({#K.Mock.warnings})`)
K.tagAdded:Fire(K.music)
K.render:Fire(1)
check(#K.inputs == steps + 1 and K.spotOf(K.lens1).Brightness > 0, "the music back, the rig runs again")
check(hazeAt(0), "the haze stays thin with no energy")

-- the haze thickens with the frame's energy and thins with no music
K.frame.energy = 1
local RISE_FRAMES = 3
local rising, lastTotal = true, hazeTotal()
for _ = 1, RISE_FRAMES do
	K.render:Fire(1)
	local total = hazeTotal()
	rising = rising and total > lastTotal
	lastTotal = total
end
check(rising, `the haze's rates rise frame by frame at an energy of 1 ({lastTotal})`)
local SWELL_ATTR = K.ClubNames.Signal.Swell
local swellLift = K.rigModel:GetAttribute(SWELL_ATTR)
check(
	type(swellLift) == "number" and swellLift > 0 and swellLift <= 1,
	`the rig's Swell is the frame's energy as a level, in 0..1 ({swellLift})`
)
-- time constants of the haze's Fade a no-music frame lasts: the level within e^-SETTLE of thin, under half a step
local SETTLE = 10
K.tagRemoved:Fire(K.music)
K.render:Fire(SETTLE * H.Fade)
check(hazeAt(0), "with no music the haze falls back to thin")
check(K.rigModel:GetAttribute(SWELL_ATTR) == nil, "with no music the rig's Swell is unset")
K.tagAdded:Fire(K.music)

-- ---------------------------------------------------------------- the drawn cones (the session's)
K.conesFolder = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
-- the lasers through the session: the Beams' width scale, brightness and emission
K.frame = K.laserFrame(function(k: number): StadiumRenderKit.LaserRay
	return { x = K.restX(k), y = 0.5, intensity = 1, role = K.BASE, valid = true }
end, 1, 1)
K.render:Fire(1)
local wide, brightest = true, true
local room = K.Kit.ClubLife.Show.RoomClub
for _, key in K.laserKeys do
	for _, b in K.laserBeams(key) do
		wide = wide and math.abs(b.Width0 - K.builtWidth[b] * room.LaserWidth * K.B.LaserWidth) < K.EPS
		brightest = brightest and b.Brightness == K.B.LaserBrightness and b.LightEmission == K.B.LaserEmission
	end
end
check(wide, `the lasers draw at {K.B.LaserWidth} times today's width`)
check(brightest, `the lasers' Brightness is {K.B.LaserBrightness} and LightEmission {K.B.LaserEmission}`)

-- ---------------------------------------------------------------- the session's colours
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
-- whether head 1 shows the colour on its SpotLight, its cone's two beams and its pool's quad
local function headShows(v: StadiumRenderKit.Vec3): boolean
	local carrier = K.carrierOf(K.key1)
	local beamsOk = true
	for _, c in carrier:GetChildren() do
		if c.ClassName == "Beam" then
			beamsOk = beamsOk and K.shows(c.Color.Color, v)
		end
	end
	return beamsOk and K.shows(K.quadOf(carrier).Color.Color, v) and K.shows(K.spotOf(K.lens1).Color, v)
end
K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1, { color = K.COLOURED })
K.render:Fire(1)
check(headShows(K.VIOLET), "accent A: Kit's violet on the heads, cones and patches")
K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1, { color = K.COLOURED })
K.frame.accent = K.ACCENT_B
K.render:Fire(1)
check(headShows(K.RED), "accent B: Kit's red on the heads, cones and patches")
do
	-- the haze and the blasts run after this frame's colours: the frame that changes the accent shows it
	local hazeTone = K.venue.Rave.Haze.Tone
	local hazeShown = hazeFolder:GetChildren()[1]:FindFirstChild(K.HazeNames.Emitter).Color.Color
	local hazeWant = {
		R = H.Color.R + (K.RED.x - H.Color.R) * hazeTone,
		G = H.Color.G + (K.RED.y - H.Color.G) * hazeTone,
		B = H.Color.B + (K.RED.z - H.Color.B) * hazeTone,
	}
	check(
		math.abs(hazeShown.R - hazeWant.R) <= 1 / H.Steps
			and math.abs(hazeShown.G - hazeWant.G) <= 1 / H.Steps
			and math.abs(hazeShown.B - hazeWant.B) <= 1 / H.Steps,
		"the haze takes this frame's wash, toned by the venue's Rave.Haze.Tone"
	)
	check(
		math.abs(K.blastCalls.wash.x - K.RED.x) < K.EPS and math.abs(K.blastCalls.wash.y - K.RED.y) < K.EPS,
		"the blasts see this frame's colours"
	)
	check(
		math.abs(K.stickCalls.wash.x - K.RED.x) < K.EPS and math.abs(K.stickCalls.wash.y - K.RED.y) < K.EPS,
		"the glowsticks' wash is this frame's"
	)
	K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1, { color = K.INTENT_WHITE })
	K.frame.accent = K.ACCENT_B
	K.render:Fire(1)
	check(
		headShows(K.RED),
		"a white intent (the cones' BASELINE white) keeps the accent on the heads, cones and patches"
	)
	K.bus.headWhite[1] = true
	K.render:Fire(1)
	check(headShows(K.RED), "and so does the bus's white")
	local hitFrame: any = K.aimAll(K.REST.pan, K.REST.tilt, 1)
	hitFrame.accent, hitFrame.row = K.ACCENT_B, {}
	hitFrame.room = { lasers = { K.hitRays() }, hasLasers = true, strobe = 0 }
	K.frame = hitFrame
	K.render:Fire(1)
	check(headShows(K.WHITE), "a lit impact_white ray: Kit's white on the heads, cones and patches")
	hitFrame.room.lasers[1].rays[1].intensity = 0
	K.render:Fire(1)
	check(headShows(K.RED), "a dark impact_white ray is no hit")
	K.frame = K.laserFrame(function(): StadiumRenderKit.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = K.ACCENT, valid = true }
	end, 1, 1)
	K.frame.accent = K.ACCENT_B
	K.render:Fire(1)
	check(K.raysShow(K.RED), "an accent ray takes the session's accent")
	local tinted = true
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			tinted = tinted and b.Brightness == K.B.LaserBrightnessColour and b.LightEmission == K.B.LaserEmission
		end
	end
	check(tinted, `a coloured laser's Brightness is {K.B.LaserBrightnessColour}, its LightEmission {K.B.LaserEmission}`)
	K.frame = K.laserFrame(function(): StadiumRenderKit.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = K.BASE, valid = true }
	end, 1, 1)
	K.render:Fire(1)
	check(K.raysShow(K.WHITE), "a base ray is Kit's white")
end
-- an ambient wash sample at the venue's floor: the wash reaches the bus and the heads show Kit's blue, within the level
-- steps
local function ambientFrame(): StadiumRenderKit.Frame
	local f: any = K.aimAll(K.REST.pan, K.REST.tilt, 1, { color = K.COLOURED })
	f.accent = K.ACCENT_B
	f.row = {}
	f.room = {
		hasWash = true,
		wash = { role = K.RoomNames.ColourRole.Ambient, mix = K.venue.Show.Arch.floor },
		hasLasers = false,
		strobe = 0,
	}
	return f
end
K.frame = ambientFrame()
K.render:Fire(1)
check(K.bus.wash ~= nil and headShows(K.BLUE), "an ambient wash gives Kit's blue on the heads, cones and patches")
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
K.render:Fire(1)
check(K.bus.wash == nil and headShows(K.RED), "reduce motion turns the wash off: the accent again")
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
K.render:Fire(1)
check(K.bus.wash ~= nil, "the wash back with reduce motion off")
K.tagRemoved:Fire(K.music)
K.render:Fire(1 / 60)
check(K.bus.wash == nil, "no music clears the bus's wash")
K.tagAdded:Fire(K.music)
K.render:Fire(1)
check(K.bus.wash ~= nil and headShows(K.BLUE), "the music back, the wash again")

local carriers = if K.conesFolder ~= nil then K.conesFolder:GetChildren() else {}
local pools = {}
for _, c in carriers do
	table.insert(pools, K.poolOf(c))
end
local hazeBoxes = if hazeFolder ~= nil then hazeFolder:GetChildren() else {}
check(
	K.blastCalls.frame > 0 and K.blastCalls.idle > 0,
	"the session steps the blasts each frame, with music and without"
)
check(K.blastCalls.stop == 0, "the blasts run until the session stops")
s.scope:clean()
check(K.blastCalls.stop == 1, "the session's stop stops the blasts")
s.release()
check(K.stickCalls.clear == 1, "stop clears the glowsticks' wash")
check(K.rigModel:GetAttribute(SWELL_ATTR) == nil, "the session's stop unsets the rig's Swell")
check(
	hazeFolder ~= nil
		and hazeFolder.Parent == nil
		and K.Mock.workspace:FindFirstChild(K.HazeNames.Folder) == nil
		and #hazeBoxes == #cells,
	"stop destroys the haze's folder and its cells"
)
local gone = K.conesFolder ~= nil and K.conesFolder.Parent == nil and #carriers == #K.manifest.fixtures
for _, c in carriers do
	gone = gone and c.Parent == nil and table.find(K.lastMoved, c) == nil
end
for _, pool in pools do
	gone = gone and not pool:IsDescendantOf(K.Mock.workspace) and table.find(K.lastMoved, pool) == nil
end
check(gone and #pools == #carriers, "stop destroys every cone, its pool and the folder, and moves none of them")
check(
	K.live(K.render) == 0 and K.live(K.tagAdded) == 0 and K.live(K.tagRemoved) == 0,
	"stop disconnects the frame and the tags"
)
check(K.live(K.added) == 0 and K.live(K.removing) == 0, "stop disconnects the rig's signals")
check(K.VenueShows.of(K.venue.Id) == nil and K.stopped == 1, "stop clears the VenueShows entry and stops the warm-up")
check(K.allAtBuilt() and K.spotOf(K.lens1).Enabled == false, "stop rests the rig as built")
check(next(K.bus.heads) == nil and next(K.bus.headWhite) == nil, "stop clears the bus's heads")
check(K.bus.wash == nil, "stop clears the bus's wash")

do
	-- a venue with no Plan: warned once, no cones (and no haze, its own warning)
	K.Mock.clearWarnings()
	local noPlan: any = table.clone(K.venue)
	noPlan.Plan = nil
	local bare = K.RigStadium.start({
		rig = K.rigModel,
		venueId = noPlan.Id,
		venue = noPlan,
		show = K.handle,
		bus = K.bus,
		track = K.SoundNames.Attr.Track,
		warn = K.record,
	})
	K.render:Fire(1)
	local noCones = 0
	for _, message in K.Mock.warnings do
		noCones += if string.find(message, "draws no cones", 1, true) ~= nil then 1 else 0
	end
	check(noCones == 1, `a venue with no Plan warns once that it draws no cones ({noCones})`)
	check(
		K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder) == nil,
		"a venue with no Plan makes no cones' folder"
	)
	bare.scope:clean()
	bare.release()
end
-- a venue with no PatchImage: warned once, its two beams with no pool, and it cleans up as any other
K.Mock.clearWarnings()
local noImage: any = table.clone(K.venue)
noImage.Beams = table.clone(K.venue.Beams)
noImage.Beams.PatchImage = ""
local plain = K.RigStadium.start({
	rig = K.rigModel,
	venueId = noImage.Id,
	venue = noImage,
	show = K.handle,
	bus = K.bus,
	track = K.SoundNames.Attr.Track,
	warn = K.record,
})
K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1)
K.render:Fire(1)
K.render:Fire(1)
K.frame = K.aimAll(0.5, K.REST.tilt + K.LEAN, 1)
K.render:Fire(1)
local noPools = 0
for _, message in K.Mock.warnings do
	noPools += if string.find(message, "draw no floor pools", 1, true) ~= nil then 1 else 0
end
check(noPools == 1, `a venue with no PatchImage warns once that it draws no pools ({noPools})`)
local plainFolder = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
local plainCarriers = if plainFolder ~= nil then plainFolder:GetChildren() else {}
local plainOk = #plainCarriers == #K.manifest.fixtures
for _, carrier in plainCarriers do
	plainOk = plainOk and K.poolOf(carrier) == nil
end
check(plainOk, "a venue with no PatchImage has its cones and no pool part on any")
local plainLit = 0
for _, c in plainFolder:FindFirstChild(K.key1):GetChildren() do
	plainLit += if c.ClassName == "Beam" and c.Enabled then 1 else 0
end
check(plainLit == 2, `its cone's two beams still draw ({plainLit})`)
plain.scope:clean()
plain.release()
check(
	K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder) == nil,
	"a venue with no PatchImage cleans up its cones"
)
K.finish()
