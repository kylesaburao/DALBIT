--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_heads.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the moving heads on the real stadium rig: StadiumRig's heads, their special moments and streaming, through StadiumRig directly,
-- then the session's drawn cones and the overhead lamps' cap. StadiumRenderKit builds the world.
-- It checks:
--   the names the generator mirrors (seoul_production_fixtures.py's ATTR_*, ATT_*, PIVOT_ATTR, PAN_MODEL, TILT_MODEL and
--     its Lens part) are StadiumRigNames' and BuildNames';
--   every manifest head (SeoulManifest over SeoulShowPlan) and every laser (the plan's laser rows, SeoulRoom's
--     projectors) is found under the rig, each head's FixtureId its manifest id;
--   heads: the first frame at rest leaves every part where it was built; a frame aiming tilt 0 points every lens's beam
--     (its light's face, +X) along its mount's forward (-Z), a positive pan turns it toward the mount's +X, tilt back
--     to the rest points it straight down, and the slew moves at most the manifest's velocity a frame; lights and
--     beams on and off with the intent's intensity, at Kit.Light.ClubHead's Brightness times the level, in
--     VenueColours' colour for it (the wash, and white on a hit; the lens and the Display too, at LED_DIM * (1 - level), their
--     built Color back when dark, both as built at rest, a mid-show bind keeping that), the SpotLight's
--     angle from beamWidth (its built one without), every part moved in one BulkMoveTo a frame;
--   a special moment's intents (StadiumMoments): they take the head in place of the frame's, a staff cue (dark or not) wins
--     over them, and each pan turns the head the short way;
--   streaming: a head that leaves the rig is dropped and one that comes back is bound again;
--   the overhead lamps' cap (StadiumHeadCap, brief 46 item 63), on a stub frame with every head lit and the session's real
--     Beams: the ring heads shown stay at the cap and the pylon heads all stay lit; a held cue writes nothing, a dark cue holds
--     all dark and the frame after takes the cap's places at once; a flash adds none; a selection's step fades with no pop;
--   the drawn cones (brief 44, StadiumCones over the session with hanmadang's Beams, every cone value set): every bound
--     head has its carrier with two beams (core and glow) and their two attachments in the client cones folder outside
--     the rig, FaceCamera on, ConeSegments segments, the widths from the lens and ConeShape.farWidth at ConeWidthCapLength (the glow's times ConeGlowWidth),
--     the glow with ConeGlowTexture stretched once, each beam's Brightness the Beams' ConeBrightness and its fade keypoints
--     ConeShape.fadeTransparency of ConeShape.coreOpacity (the glow's ConeShape.glowOpacity of it), clear at the far end, a cone close to the camera dimmed and its pool not, the built core and glow beams off while lit, the
--     SpotLight off while lit and its Angle the Beams' HeadAngle whatever an intent's beamWidth says; the raycast excludes the rig, that folder, every character and the NPC
--     body folders, so a character under the axis isn't its hit plane; over a stubbed floor at
--     the plan's a head at rest gets a cone whose far end reaches the hit (within ConeStep) and a pool of one Beam quad of the
--     venue's image (a stub here) at the hit, lifted, sized from the cone, unlit and additive, its uniform Transparency PatchT
--     at the level, one quad a head and no more, its attachments' Y, the quad's width, in the floor; at
--     full tilt, aimed above level with no hit, the cone is ConeReach long and the pool hidden; aimed down with no hit it
--     stops PatchLift over the plan's floor, pool hidden; at rest, 45 degrees and full down the cone's one length puts every
--     point of a sampled far ring on or above the surface, the lowest PatchLift over the floor or on a raised hit, with a leaning
--     head's length short of its axis's hit; a leaning head's pool follows it as it pans, on its
--     axis's hit, an ellipse along its lean; a stubbed vertical hit hides the pool and doesn't move it, the cone still
--     stops on its plane, and a following floor hit shows it again; a dark frame turns both beams off and hides the pools, and
--     under reduce motion the quad follows the same level (level 0
--     hides it); the quad is written only on a level or colour step or a moved size, at PatchBrightness whatever the cone's;
--     a flash's boost holds both beams' opacity and every pool's Transparency at the peak's;
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check
StadiumRenderKit.directRig(K)

-- ---------------------------------------------------------------- the mirrored names
local function pyName(var: string): string?
	return string.match(K.pySrc, "\n" .. var .. ' = "([%w_]+)"')
end
check(pyName("ATTR_ID") == K.A.Id, "ATTR_ID is StadiumRigNames.Attr.Id")
check(pyName("ATTR_FAMILY") == K.A.Family, "ATTR_FAMILY is StadiumRigNames.Attr.Family")
check(pyName("ATTR_GROUP") == K.A.Group, "ATTR_GROUP is StadiumRigNames.Attr.Group")
check(pyName("ATTR_SECTOR") == K.A.Sector, "ATTR_SECTOR is StadiumRigNames.Attr.Sector")
check(pyName("ATT_TARGET") == K.StadiumRigNames.TargetPrefix, "ATT_TARGET is StadiumRigNames.TargetPrefix")
check(
	pyName("ATT_ORIGIN") == K.R.Origin and pyName("ATT_END") == K.R.End,
	"ATT_ORIGIN and ATT_END are BuildNames.Rig's"
)
check(pyName("PIVOT_ATTR") == K.BuildNames.Motion.Pivot, "PIVOT_ATTR is BuildNames.Motion.Pivot")
check(
	pyName("PAN_MODEL") == K.R.Pan and pyName("TILT_MODEL") == K.R.Tilt,
	"PAN_MODEL and TILT_MODEL are BuildNames.Rig's"
)
check(string.match(K.pySrc, '[ ,]LENS="(%w+)"') == K.R.Lens, "the Lens part is BuildNames.Rig.Lens")
check(
	string.match(K.pySrc, '\nSENSORS_MODEL = "(%w+)"') == K.StadiumRigNames.SensorsModel,
	"SENSORS_MODEL is StadiumRigNames.SensorsModel"
)
check(
	string.match(K.pySrc, '[ ,]DISPLAY="(%w+)"') == K.StadiumRigNames.Display,
	"the Display part is StadiumRigNames.Display"
)
check(
	string.match(K.compoundsSrc, '\nCOMPOUND_NAME = "([^"]+)"')
		== K.StadiumRigNames.CompoundPrefix .. K.StadiumRigNames.CompoundDigits,
	"COMPOUND_NAME is StadiumRigNames' CompoundPrefix and CompoundDigits"
)
check(
	string.match(K.framePySrc, '\nPLACEMENT = "(%w+)"') == K.StadiumRigNames.FrameModel,
	"the frame's PLACEMENT is StadiumRigNames.FrameModel"
)
check(
	string.match(K.framePySrc, '\nCHUNK_RING_LINES = "(%w+)"') == K.StadiumRigNames.RingLinesChunk,
	"the generator's CHUNK_RING_LINES is StadiumRigNames.RingLinesChunk"
)
check(
	string.match(K.framePySrc, '\nCHUNK_SEP = "([^"]+)"') == K.StadiumRigNames.ChunkSep,
	"the generator's CHUNK_SEP is StadiumRigNames.ChunkSep"
)
check(K.built, "the real Production builds (" .. tostring(K.buildErr) .. ")")
check(K.stadiumBuilt, "the real Stadium rows build (" .. tostring(K.stadiumErr) .. ")")
check(#K.rigs == 1, "one rig carries VenueNames.Tag.Rig")
check(K.RoomSettings.Accents[K.ClubRave.VIOLET] == K.ACCENT_A, "RoomSettings.Accents pairs violet with accent A")
check(K.RoomSettings.Accents[K.ClubRave.RED] == K.ACCENT_B, "RoomSettings.Accents pairs red with accent B")
check(
	K.live(K.added) == 1 and K.live(K.removing) == 1,
	"watch connects the rig's DescendantAdded and DescendantRemoving"
)
check(
	K.live(K.sectionAdded) == 1 and K.live(K.sectionRemoved) == 1,
	"watch connects the section's ChildAdded and ChildRemoved"
)
check(K.headCount == #K.manifest.fixtures and K.headCount > 0, `every manifest head is bound ({K.headCount})`)
check(K.laserCount == #K.laserKeys and K.laserCount > 0, `every laser is bound ({K.laserCount})`)
local idsOk = true
for _, f in K.manifest.fixtures do
	idsOk = idsOk and K.models[f.bindingKey] ~= nil and K.models[f.bindingKey]:GetAttribute(K.A.Id) == f.id
end
check(idsOk, "each head model's FixtureId is its manifest id")
check(#K.Mock.warnings == 0, `binding warns nothing ({K.Mock.warnings[1]})`)
-- ---------------------------------------------------------------- heads
check(K.allAtBuilt(), "the first frame at rest leaves every part where it was built")
local builtAngle = K.spotOf(K.lens1).Angle
check(K.spotOf(K.lens1).Enabled == false and K.beamsOf(K.lens1)[1].Enabled == false, "intensity 0 leaves the head dark")

local movesBefore = K.moves
K.StadiumRig.render(K.rig, K.aimAll(0, 0, 1), K.colours, 1)
check(K.moves == movesBefore + 1, "one BulkMoveTo a frame")
local forward, lit, bright = true, true, true
for _, f in K.manifest.fixtures do
	local _, pan, _, lens = K.headParts(f.bindingKey)
	local pivot = pan:GetAttribute(K.BuildNames.Motion.Pivot)
	forward = forward and K.vecNear(lens.CFrame.RightVector, pivot.LookVector, K.REST_ROUNDING)
	local spot, beams = K.spotOf(lens), K.beamsOf(lens)
	lit = lit and spot.Enabled == true and beams[1].Enabled == true and beams[2].Enabled == true
	bright = bright and math.abs(spot.Brightness - K.Kit.Light.ClubHead.Brightness) < K.EPS
end
check(forward, "tilt 0 points every lens's beam along its mount's forward (-Z)")
check(lit, "intensity 1 lights every SpotLight and both beams")
check(bright, "the SpotLight's Brightness is Kit.Light.ClubHead's at full")
local seq = K.beamsOf(K.lens1)[1].Transparency.Keypoints[1].Value
check(
	type(seq) == "number" and math.abs(seq - K.Kit.Detail.BEAM_T) < K.EPS,
	"a full beam's transparency is its built one"
)

K.StadiumRig.render(K.rig, K.aimAll(0.5, 0, 1), K.colours, 1)
local toward = true
for _, f in K.manifest.fixtures do
	local _, pan, _, lens = K.headParts(f.bindingKey)
	local pivot = pan:GetAttribute(K.BuildNames.Motion.Pivot)
	local d = lens.CFrame.RightVector
	local rx = pivot.RightVector
	toward = toward and (d.X * rx.X + d.Y * rx.Y + d.Z * rx.Z) > 0.4
end
check(toward, "a positive pan turns every beam toward its mount's +X")

local _, pan1 = K.headParts(K.key1)
local function panAngle(): number
	local pivot = pan1:GetAttribute(K.BuildNames.Motion.Pivot)
	local look = pivot:ToObjectSpace(pan1:FindFirstChild(K.R.Tilt):FindFirstChild(K.R.Lens).CFrame).RightVector
	return math.atan2(look.X, -look.Z)
end
local before = panAngle()
local lim = K.manifest.fixtures[1].limits :: StadiumRenderKit.Limits
K.StadiumRig.render(K.rig, K.aimAll(3, 0, 1), K.colours, 1 / 60)
check(math.abs(panAngle() - before) <= lim.panVelocity / 60 + 1e-6, "the slew moves at most the manifest's velocity")

K.StadiumRig.render(
	K.rig,
	K.aimAll(nil, K.REST.tilt, 0.5, { color = { x = 0, y = 0, z = 1 }, beamWidth = math.rad(30) }),
	K.colours,
	1
)
local down = true
for _, f in K.manifest.fixtures do
	local _, _, _, lens = K.headParts(f.bindingKey)
	local d = lens.CFrame.RightVector
	down = down and math.abs(d.X) < 1e-4 and math.abs(d.Y + 1) < 1e-4 and math.abs(d.Z) < 1e-4
end
local spot1 = K.spotOf(K.lens1)
check(down, "tilt back to the rest points every beam straight down")
check(math.abs(spot1.Brightness - K.Kit.Light.ClubHead.Brightness * 0.5) < K.EPS, "the Brightness follows the level")
check(math.abs(spot1.Angle - 30) < K.EPS, "the SpotLight's angle comes from beamWidth")
K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 0.5), K.colours, 1 / 60)
check(builtAngle ~= nil and spot1.Angle == builtAngle, "an intent with no beamWidth gives the built angle back")

K.StadiumRig.render(K.rig, { heads = {}, headCount = 0 } :: any, K.colours, 1 / 60)
check(
	K.spotOf(K.lens1).Enabled == false and K.beamsOf(K.lens1)[2].Enabled == false,
	"a frame with no intents darkens the heads"
)

-- ---------------------------------------------------------------- a special moment's intents (StadiumMoments)
do
	local function closeTo(a: number, b: number): boolean
		return math.abs(a - b) < 1e-3
	end
	local session, sessionAngle = K.aimAll(0.5, 0, 1), 0
	local moment, momentAngle = K.aimAll(1.5, 0, 0.5).heads, 0
	K.StadiumRig.render(K.rig, session, K.colours, 1)
	sessionAngle = panAngle()
	K.StadiumRig.render(K.rig, K.aimAll(1.5, 0, 1), K.colours, 1)
	momentAngle = panAngle()
	K.StadiumRig.render(K.rig, session, K.colours, 1, nil, nil, moment)
	check(closeTo(panAngle(), momentAngle), "a moment's intents take the head in place of the frame's")
	check(
		math.abs(K.spotOf(K.lens1).Brightness - K.Kit.Light.ClubHead.Brightness * 0.5) < K.EPS,
		"a moment's level shows in place of the frame's"
	)
	K.StadiumRig.render(K.rig, session, K.colours, 1, { dark = true }, nil, moment)
	check(closeTo(panAngle(), sessionAngle), "a dark staff cue wins over a moment: the head moves on with the frame")
	check(K.spotOf(K.lens1).Enabled == false, "a dark staff cue wins over a moment: the head is dark")
	K.StadiumRig.render(K.rig, session, K.colours, 1, nil, nil, moment)
	K.StadiumRig.render(K.rig, session, K.colours, 1, { dark = false }, nil, moment)
	check(closeTo(panAngle(), sessionAngle), "a staff cue that isn't dark wins over a moment too")
	K.StadiumRig.render(K.rig, K.aimAll(3, 0, 1), K.colours, 1)
	local at = panAngle()
	K.StadiumRig.render(K.rig, session, K.colours, 1 / 60, nil, nil, K.aimAll(-3, 0, 1).heads)
	check(
		math.abs(math.atan2(math.sin(panAngle() - at), math.cos(panAngle() - at))) <= lim.panVelocity / 60 + 1e-3
			and panAngle() ~= at,
		"a moment's pan turns the head the short way across the half turn"
	)
	K.StadiumRig.render(K.rig, { heads = {}, headCount = 0 } :: any, K.colours, 1 / 60)
end

-- the lens and the Display go with the head: each head's level and tint, dim and built Color when dark, built at rest
do
	local D = K.Kit.Detail
	local display1 = K.models[K.key1]:FindFirstChild(K.StadiumRigNames.Display)
	check(display1 ~= nil and display1:IsA("BasePart"), "the head's Display is a part of its model")
	local displays, allDim = 0, true
	for _, f in K.manifest.fixtures do
		local _, _, _, lens = K.headParts(f.bindingKey)
		local display = K.models[f.bindingKey]:FindFirstChild(K.StadiumRigNames.Display)
		displays += if display ~= nil then 1 else 0
		allDim = allDim
			and display ~= nil
			and math.abs(lens.Transparency - D.LED_DIM) < K.EPS
			and math.abs(display.Transparency - D.LED_DIM) < K.EPS
	end
	check(displays == #K.manifest.fixtures, `every head has a Display ({displays})`)
	check(allDim, "every dark head's lens and Display stand at LED_DIM")
	local _, _, _, lens = K.headParts(K.key1)
	local lensBuilt, displayBuilt = K.builtLook[lens], K.builtLook[display1]
	K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 0.5), K.colours, 1 / 60)
	local want = D.LED_DIM * 0.5
	check(
		math.abs(lens.Transparency - want) < K.EPS and math.abs(display1.Transparency - want) < K.EPS,
		"a lit head's lens and Display show its level"
	)
	local wash = K.VenueColours.head(K.colours)
	check(
		math.abs(display1.Color.R - wash.x) <= 1 / K.STEPS and rawequal(display1.Color, lens.Color),
		"a lit head's Display takes the lens's colour"
	)
	K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
	check(lens.Transparency == 0 and display1.Transparency == 0, "at full they stand at full")
	-- a bind during the show keeps what was built
	K.added:Fire(lens)
	K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
	K.StadiumRig.render(K.rig, { heads = {}, headCount = 0 } :: any, K.colours, 1 / 60)
	check(
		math.abs(display1.Transparency - D.LED_DIM) < K.EPS and rawequal(display1.Color, displayBuilt.c),
		"after a mid-show bind, dark gives the built Color back"
	)
	K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
	K.StadiumRig.rest(K.rig)
	check(
		display1.Transparency == displayBuilt.t
			and lens.Transparency == lensBuilt.t
			and rawequal(display1.Color, displayBuilt.c)
			and rawequal(lens.Color, lensBuilt.c),
		"rest: the lens and the Display as built"
	)
	K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
	check(lens.Transparency == 0 and display1.Transparency == 0, "after rest the next frame writes them again")
	K.StadiumRig.render(K.rig, { heads = {}, headCount = 0 } :: any, K.colours, 1 / 60)
end
local core1 = K.beamsOf(K.lens1)[1]
-- a laser frame on a hit: one lit impact_white ray
local fix2 = K.manifest.fixtures[2]
local _, _, _, lens2 = K.headParts(fix2.bindingKey)
K.VenueColours.frame(K.colours, K.ACCENT_A, nil, true)
K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
check(K.shows(K.spotOf(K.lens1).Color, K.VIOLET), "a head takes the frame's accent on its SpotLight")
check(K.shows(core1.Color.Color, K.VIOLET), "and on its beams")
check(K.shows(K.lens1.Color, K.VIOLET), "and on its lens part")
K.VenueColours.frame(K.colours, K.ACCENT_B, nil, true)
K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1, { color = K.COLOURED }), K.colours, 1 / 60)
check(K.shows(K.spotOf(K.lens1).Color, K.RED), "a coloured intent takes the wash: the accent one at a time")
K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1, { color = K.INTENT_WHITE }), K.colours, 1 / 60)
check(K.shows(K.spotOf(K.lens1).Color, K.RED), "a white intent takes the wash too: only a hit is white")
K.VenueColours.engineHits(K.colours, true, 0)
K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
check(K.shows(K.spotOf(K.lens1).Color, K.WHITE), "a lit engine beam in a flash: the heads go white")
check(K.shows(K.spotOf(lens2).Color, K.WHITE) and K.shows(lens2.Color, K.WHITE), "every head, its lens too")
K.VenueColours.engineHits(K.colours, false, 0)
K.StadiumRig.render(K.rig, K.aimAll(nil, K.REST.tilt, 1), K.colours, 1 / 60)
check(K.shows(K.spotOf(K.lens1).Color, K.RED), "the hit over: the wash again")

-- ---------------------------------------------------------------- streaming
local leaving = K.models[K.key1]
local group = leaving.Parent
K.removing:Fire(leaving)
leaving.Parent = nil
K.StadiumRig.render(K.rig, { heads = {}, headCount = 0 } :: any, K.colours, 1 / 60)
check(select(1, K.StadiumRig.counts(K.rig)) == #K.manifest.fixtures - 1, "a head that leaves the rig is dropped")
do
	local gone = leaving:FindFirstChild(K.StadiumRigNames.Display)
	check(gone.Transparency == K.builtLook[gone].t, "a head that leaves goes back as built, so it returns as built")
end
-- a head streams back in as the server built it: its parts at their built frames
for _, d in leaving:GetDescendants() do
	if d:IsA("BasePart") then
		d.CFrame = K.builtCF[d]
	end
end
leaving.Parent = group
K.added:Fire(leaving)
K.StadiumRig.render(K.rig, { heads = {}, headCount = 0 } :: any, K.colours, 1 / 60)
check(select(1, K.StadiumRig.counts(K.rig)) == #K.manifest.fixtures, "a head that comes back is bound again")

-- ---------------------------------------------------------------- the drawn cones (the session's)
-- the direct rig rests and lets go of its signals, then a session runs under reduce motion
K.StadiumRig.rest(K.rig)
K.scope:clean()
StadiumRenderSession.add(K)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
local coneSession = K.startSession(K.venue, K.handle)
K.conesFolder = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
local function runFarRing()
	-- the carrier's two beams: the narrower is the core
	local function coneBeams(carrier: any): (any, any)
		local found: { any } = {}
		for _, c in carrier:GetChildren() do
			if c.ClassName == "Beam" then
				table.insert(found, c)
			end
		end
		return if found[1].Width0 <= found[2].Width0 then found[1] else found[2],
			if found[1].Width0 <= found[2].Width0 then found[2] else found[1]
	end
	-- the far ring's middle in the world: the beams' shared far attachment
	local function farMiddle(carrier: any): any
		local core = coneBeams(carrier)
		return carrier.CFrame * core.Attachment1.Position
	end
	local function allHeads(fn: (f: StadiumRenderKit.Fixture, carrier: any) -> boolean): boolean
		local ok = true
		for _, f in K.manifest.fixtures do
			local carrier = K.carrierOf(f.bindingKey)
			ok = ok and carrier ~= nil and fn(f, carrier)
		end
		return ok
	end

	K.frame = K.aimAll(0, 0, 1)
	K.render:Fire(1)
	check(K.conesFolder ~= nil and K.conesFolder.Parent == K.Mock.workspace, "the cones' folder is under workspace")
	local shaped = allHeads(function(_, carrier: any): boolean
		local beams, atts = 0, 0
		for _, c in carrier:GetChildren() do
			beams += if c.ClassName == "Beam" then 1 else 0
			atts += if c.ClassName == "Attachment" then 1 else 0
		end
		local pool = K.poolOf(carrier)
		return beams == 2
			and atts == 2
			and not carrier:IsDescendantOf(K.rigModel)
			and pool ~= nil
			and #carrier:GetChildren() == beams + atts + 1
	end)
	check(shaped, "every bound head has its carrier with two beams, their two ends and its pool, outside the rig")
	local dressedOk = allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
		local core, glow = coneBeams(carrier)
		local builtCore = K.coreOf(f.bindingKey)
		local _, _, _, lens = K.headParts(f.bindingKey)
		local axisStart = lens.CFrame * builtCore.Attachment0.Position
		local from, dir = K.axisOf(f.bindingKey)
		local far = carrier.CFrame * core.Attachment1.Position
		local length = (far - from).Magnitude
		local width1 = K.ConeShape.farWidth(builtCore.Width0 / 2, K.B.HeadAngle, length, K.B.ConeWidthCapLength)
		return core.Attachment0 == glow.Attachment0
			and core.Attachment1 == glow.Attachment1
			and (carrier.CFrame * core.Attachment0.Position - axisStart).Magnitude < 1e-4
			and (far - (from + dir * length)).Magnitude < 1e-4
			and core.FaceCamera == true
			and glow.FaceCamera == true
			and core.Segments == K.B.ConeSegments
			and glow.Segments == K.B.ConeSegments
			and core.LightEmission == builtCore.LightEmission
			and glow.LightEmission == builtCore.LightEmission
			and core.LightInfluence == builtCore.LightInfluence
			and glow.LightInfluence == builtCore.LightInfluence
			and math.abs(core.Width0 - builtCore.Width0) < K.EPS
			and math.abs(core.Width1 - width1) < 1e-4
			and math.abs(glow.Width0 - builtCore.Width0 * K.B.ConeGlowWidth) < K.EPS
			and math.abs(glow.Width1 - width1 * K.B.ConeGlowWidth) < 1e-4
			and glow.Texture == K.B.ConeGlowTexture
			and tostring(glow.TextureMode) == "Enum.TextureMode.Stretch"
			and glow.TextureLength == 1
			and core.Texture == builtCore.Texture
	end)
	check(dressedOk, "each cone is a core and a wider glow, FaceCamera on, along the axis, widths from the far radius")
	local quadded = allHeads(function(_, carrier: any): boolean
		local pool, quad = K.poolOf(carrier), K.quadOf(carrier)
		return quad ~= nil
			and #pool:GetChildren() == 3
			and quad.Attachment0.Parent == pool
			and quad.Attachment1.Parent == pool
			and quad.FaceCamera == false
			and quad.Segments == 1
			and quad.CurveSize0 == 0
			and quad.CurveSize1 == 0
			and quad.Texture == K.POOL_IMAGE
			and tostring(quad.TextureMode) == "Enum.TextureMode.Stretch"
			and quad.TextureLength == 1
			and quad.TextureSpeed == 0
			and quad.LightEmission == 1
			and quad.LightInfluence == 0
			and quad.Brightness == K.B.PatchBrightness
	end)
	check(
		quadded,
		"each pool is one flat Beam quad of the image once over, unlit and additive, at the Beams' PatchBrightness"
	)
	-- the mock's CFrame.fromMatrix keeps only the position, so the axes poolEnd builds from are read at their source
	local poolX, poolY = K.modules.StadiumCones.poolAxes()
	check(
		math.abs(poolX.x - 1) < K.EPS
			and math.abs(poolY.y) < K.EPS
			and math.abs(poolX.x * poolY.x + poolX.z * poolY.z) < K.EPS
			and math.abs(poolY.x ^ 2 + poolY.z ^ 2 - 1) < K.EPS,
		"a pool attachment's X runs along its part's X and its Y, the quad's width, lies in the floor, not along the normal"
	)
	local poolBeams, poolEnds = 0, 0
	for _, f in K.manifest.fixtures do
		for _, c in K.poolOf(K.carrierOf(f.bindingKey)):GetChildren() do
			poolBeams += if c.ClassName == "Beam" then 1 else 0
			poolEnds += if c.ClassName == "Attachment" then 1 else 0
		end
	end
	check(
		poolBeams == #K.manifest.fixtures and poolEnds == 2 * poolBeams,
		`{#K.manifest.fixtures} heads make {poolBeams} pool Beams and {poolEnds} of their attachments`
	)
	-- whether a fade's keypoints are its opacity's at each of the fade's points, clear at the far end
	local function fadesFrom(sequence: any, opacity: number): boolean
		local keypoints = sequence.Keypoints
		local ok = #keypoints == #K.ConeShape.FADE_POINTS and sequence.End == K.ConeShape.SHAFT_END_T
		for k, t in K.ConeShape.FADE_POINTS do
			local want = K.ConeShape.fadeTransparency(opacity, t, K.B.ConeFadePower)
			ok = ok and keypoints[k].Time == t and math.abs(keypoints[k].Value - want) < K.EPS
		end
		return ok
	end
	-- the core's opacity at the lens at a level, and the glow's from it
	local function opacities(level: number): (number, number)
		local core = K.ConeShape.coreOpacity(level, K.B.ConeRestLevel, K.B.ConeRestT, K.B.ConePeakT)
		return core, K.ConeShape.glowOpacity(core, K.B.ConeCoreT, K.B.ConeGlowT)
	end
	-- whether the carrier's two beams stand at a level with share of their opacity left, each Brightness its ConeBrightness
	local function lensEnds(carrier: any, level: number, share: number?): boolean
		local core, glow = coneBeams(carrier)
		local left = if share ~= nil then share else 1
		local coreO, glowO = opacities(level)
		return fadesFrom(core.Transparency, coreO * left)
			and fadesFrom(glow.Transparency, glowO * left)
			and math.abs(core.Brightness - K.B.ConeBrightness) < K.EPS
			and math.abs(glow.Brightness - K.B.ConeBrightness) < K.EPS
	end
	local litCones, builtOff, angled = true, true, true
	for _, f in K.manifest.fixtures do
		local _, _, _, lens = K.headParts(f.bindingKey)
		local spot, beams = K.spotOf(lens), K.beamsOf(lens)
		builtOff = builtOff and spot.Enabled == false and beams[1].Enabled == false and beams[2].Enabled == false
		angled = angled and spot.Angle == K.B.HeadAngle
		local carrier = K.carrierOf(f.bindingKey)
		local core, glow = coneBeams(carrier)
		litCones = litCones and core.Enabled == true and glow.Enabled == true and lensEnds(carrier, 1)
	end
	check(
		litCones,
		"both beams are lit at the Beams' ConeBrightness, their fades from the peak's opacity to a clear far end"
	)
	check(builtOff, "every head's SpotLight and its built core and glow beams stay off while the head is lit")
	check(angled, "every SpotLight's Angle is the Beams' HeadAngle")
	-- a flash's boost: the beams' Brightness ignores it, their opacity and the pools' stay at the peak, and it goes with the flash
	local BOOST = K.venue.Rave.Levels.Event.FlashBoost
	K.forceBoost = BOOST
	K.render:Fire(1 / 60)
	local boostedLevel = math.round(BOOST * K.Kit.Detail.BEAM_FADE_STEPS) / K.Kit.Detail.BEAM_FADE_STEPS
	local boosted, poolPeak = true, true
	local peakPoolT = K.ConeShape.transparency(K.B.PatchT, 1)
	for _, f in K.manifest.fixtures do
		local quad = K.quadOf(K.carrierOf(f.bindingKey))
		boosted = boosted and lensEnds(K.carrierOf(f.bindingKey), boostedLevel)
		boosted = boosted and quad.Brightness == K.B.PatchBrightness
		poolPeak = poolPeak and math.abs(quad.Transparency.Keypoints[1].Value - peakPoolT) < K.EPS
	end
	check(
		boosted,
		"a flash's boost leaves both beams' Brightness at ConeBrightness at the peak's opacity, and the pool's as before"
	)
	check(poolPeak, "a flash's boost leaves every pool's Transparency at its peak's, ConeShape.transparency(PatchT, 1)")
	K.forceBoost = nil
	K.render:Fire(1 / 60)
	local unboosted = true
	for _, f in K.manifest.fixtures do
		unboosted = unboosted and lensEnds(K.carrierOf(f.bindingKey), 1)
	end
	check(unboosted, "with the flash gone both beams are back at the Beams' ConeBrightness")
	K.eventOn = true
	K.render:Fire(1 / 60)
	check(K.lastEvent == true, "the venue's event reaches the head levels")
	K.eventOn = false
	K.render:Fire(1 / 60)
	check(K.lastEvent == false, "and goes with the event")
	K.frame = K.aimAll(0, 0, 1, { beamWidth = math.rad(K.B.HeadAngle * 2) })
	K.render:Fire(1)
	local widthIgnored = true
	for _, f in K.manifest.fixtures do
		local _, _, _, lens = K.headParts(f.bindingKey)
		widthIgnored = widthIgnored and K.spotOf(lens).Angle == K.B.HeadAngle
	end
	check(widthIgnored, "with cones an intent's beamWidth leaves the SpotLight at the Beams' HeadAngle")
	K.frame = K.aimAll(0, 0, 1)
	K.render:Fire(1)
	local excludes = K.casts[1] ~= nil and K.casts[1].FilterDescendantsInstances or {}
	check(
		#K.casts > 0 and table.find(excludes, K.rigModel) ~= nil and table.find(excludes, K.conesFolder) ~= nil,
		"the cones' raycast excludes the rig and the cones' folder"
	)

	-- full tilt: the axis above level hits nothing, and the cone's lowest edge is still above level, so no plane stops it
	local tiltMax = (K.manifest.fixtures[1].limits :: StadiumRenderKit.Limits).tiltMax
	K.frame = K.aimAll(nil, tiltMax, 1)
	K.render:Fire(1)
	K.render:Fire(1)
	local reachOk = allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
		local from = K.axisOf(f.bindingKey)
		return math.abs((farMiddle(carrier) - from).Magnitude - K.B.ConeReach) <= K.B.ConeStep and K.poolHidden(carrier)
	end)
	check(reachOk, "at full tilt with no hit the cone is ConeReach long and the pool hidden")

	-- at rest (straight down) over the floor
	K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1)
	K.render:Fire(1)
	K.render:Fire(1)
	local lifted = K.B.PatchLift
	local floorOk, patchOk, sizeOk = true, true, true
	allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
		local from, dir = K.axisOf(f.bindingKey)
		local t = (K.FLOOR_Y - from.Y) / dir.Y
		local hit = from + dir * t
		floorOk = floorOk and (farMiddle(carrier) - hit).Magnitude <= K.B.ConeStep
		local quad = K.quadOf(carrier)
		patchOk = patchOk
			and (K.poolOf(carrier).CFrame.Position - (hit + K.UP * lifted)).Magnitude < 1e-4
			and K.poolShown(carrier)
		local r1 = K.ConeShape.farRadius(K.coreOf(f.bindingKey).Width0 / 2, K.B.HeadAngle, t)
		local rim = r1 * K.B.PatchHaloScale
		local tolerance = K.B.ConeStep * K.B.PatchHaloScale
		patchOk = patchOk
			and math.abs(quad.Transparency.Keypoints[1].Value - K.ConeShape.transparency(K.B.PatchT, 1)) < K.EPS
		sizeOk = sizeOk
			and math.abs(quad.Attachment0.Position.X + rim) <= tolerance
			and math.abs(quad.Attachment1.Position.X - rim) <= tolerance
			and quad.Attachment0.Position.Z == 0
			and quad.Width0 == quad.Width1
			and math.abs(quad.Width0 - 2 * rim) <= 2 * tolerance
		return true
	end)
	check(floorOk, "a head at rest gets a cone whose far end reaches the floor's hit (within ConeStep)")
	check(
		patchOk,
		"its pool lies at the hit, lifted, shown, its uniform Transparency the Beams' PatchT at a full level"
	)
	check(sizeOk, "the pool's rim is the cone's far radius times PatchHaloScale (unstretched straight down)")

	do
		-- how far a written ellipse's stretch may lie from the head's now: a size is written only after a ConeStep's move
		local STRETCH_TOLERANCE = 0.05
		local function patchesOnAxis(): (boolean, { [string]: any })
			local at: { [string]: any } = {}
			local ok = allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
				local from, dir = K.axisOf(f.bindingKey)
				local hit = from + dir * ((K.FLOOR_Y - from.Y) / dir.Y)
				local pool = K.poolOf(carrier)
				at[f.bindingKey] = pool.CFrame.Position
				local quad = K.quadOf(carrier)
				-- the ellipse's stretch: its half length over its half width, the axis's stretch unless the Beams' limit holds it
				local stretched = quad.Attachment1.Position.X / (quad.Width0 / 2)
				local expected = K.ConeShape.stretch(dir.X, dir.Y, dir.Z, 0, 1, 0, K.B.PatchStretchMax)
				return (pool.CFrame.Position - (hit + K.UP * lifted)).Magnitude < 1e-4
					and stretched > 1
					and math.abs(stretched - expected) <= STRETCH_TOLERANCE
					and K.poolShown(carrier)
			end)
			return ok, at
		end
		K.frame = K.aimAll(0, K.REST.tilt + K.LEAN, 1)
		K.render:Fire(1)
		K.render:Fire(1)
		local leanOk, leanAt = patchesOnAxis()
		K.frame = K.aimAll(0.5, K.REST.tilt + K.LEAN, 1)
		K.render:Fire(1)
		K.render:Fire(1)
		local panOk, panAt = patchesOnAxis()
		local followed = true
		for key, p in leanAt do
			followed = followed and (panAt[key] - p).Magnitude > 1
		end
		check(leanOk and panOk, "a leaning head's pool lies on its axis's hit, an ellipse along its lean")
		check(followed, "the pool follows the head as it pans")

		do
			-- a character under the axis: unlisted it would be the hit plane; a cast whose list holds it ends on the floor
			local CHARACTER_HEIGHT = 6
			K.standingY = K.FLOOR_Y + CHARACTER_HEIGHT
			K.frame = K.aimAll(0.25, K.REST.tilt + K.LEAN, 1)
			K.render:Fire(1)
			K.render:Fire(1)
			local onCharacter = allHeads(function(_f: StadiumRenderKit.Fixture, carrier: any): boolean
				local y = K.poolOf(carrier).CFrame.Position.Y
				return math.abs(y - (K.FLOOR_Y + CHARACTER_HEIGHT + lifted)) < 1e-4
			end)
			check(onCharacter, "a character not in the list is the hit plane (the stand-in's ray stops on it)")
			table.insert(K.playerList, K.standingPlayer)
			K.playerAdded:Fire(K.standingPlayer)
			K.frame = K.aimAll(0.5, K.REST.tilt + K.LEAN, 1)
			K.render:Fire(1)
			K.render:Fire(1)
			check((patchesOnAxis()), "a character under a cone's axis isn't its hit plane: the pool stays on the floor")
			local coneList = K.casts[#K.casts].FilterDescendantsInstances
			check(table.find(coneList, K.standing) ~= nil, "the cones' raycast excludes every player's character")
			check(table.find(coneList, K.crowdRoot) ~= nil, "the cones' raycast excludes the venue's crowd folder")
			local streetsRoot = K.bodyModel(K.Kit.Streets.Folder)
			K.workspaceAdded:Fire(streetsRoot)
			K.frame = K.aimAll(0.25, K.REST.tilt + K.LEAN, 1)
			K.render:Fire(1)
			K.render:Fire(1)
			check(
				table.find(K.casts[#K.casts].FilterDescendantsInstances, streetsRoot) ~= nil,
				"the session's body folders hold Kit.Npc.BodyFolders' streets"
			)
			K.standingY = nil
			K.frame = K.aimAll(0.5, K.REST.tilt + K.LEAN, 1)
			K.render:Fire(1)
			K.render:Fire(1)

			local function vdot(a: any, b: any): number
				return a.X * b.X + a.Y * b.Y + a.Z * b.Z
			end
			-- radials the test samples round a cone's far ring: fine enough that the sampled lowest point sits within
			-- OVER_FLOOR of the true one
			local RING_RADIALS = 64
			-- each point of a ring of radials round the cone's far end, in the world: out by the cone's true radius, in the
			-- carrier's own space
			local function eachCorner(carrier: any, fn: (corner: any) -> ())
				local core = coneBeams(carrier)
				local near, far = core.Attachment0.Position, core.Attachment1.Position
				local dir = (far - near).Unit
				local radius = K.ConeShape.farRadius(core.Width0 / 2, K.B.HeadAngle, (far - near).Magnitude)
				local ux, uy, uz = K.ConeShape.lean(1, 0, 0, dir.X, dir.Y, dir.Z)
				local vx, vy, vz = dir.Y * uz - dir.Z * uy, dir.Z * ux - dir.X * uz, dir.X * uy - dir.Y * ux
				for k = 1, RING_RADIALS do
					local a = 2 * math.pi * k / RING_RADIALS
					local c, s = math.cos(a) * radius, math.sin(a) * radius
					local out = K.Vector3Mock.new(c * ux + s * vx, c * uy + s * vy, c * uz + s * vz)
					fn(carrier.CFrame * (far + out))
				end
			end
			-- the lowest sampled far corner of any head at this frame's pose
			local function lowestCorner(pose: StadiumRenderKit.Frame): number
				K.frame = pose
				K.render:Fire(1)
				K.render:Fire(1)
				local lowest = math.huge
				allHeads(function(_, carrier: any): boolean
					eachCorner(carrier, function(corner: any)
						lowest = math.min(lowest, corner.Y)
					end)
					return true
				end)
				return lowest
			end
			-- how far a corner may sit under its surface: floating-point error alone, since a shorter length is written at once
			local UNDER_FLOOR = 1e-6
			-- how far the lowest corner may stay over its surface: a longer length is written only once it grew ConeStep, and a corner
			-- falls at most (1 + the cone's opening per stud) per stud of its length
			local OVER_FLOOR = K.B.ConeStep * (1 + K.ConeShape.tanHalf(K.B.HeadAngle))
			local TILT_45 = K.REST.tilt + math.pi / 4
			local tiltMin = (K.manifest.fixtures[1].limits :: StadiumRenderKit.Limits).tiltMin
			local POSES: { [string]: number } =
				{ rest = K.REST.tilt, ["45 degrees"] = TILT_45, ["full down"] = tiltMin }
			-- studs a surface sits over the plan's floor when the cast finds one higher up, under the lowest pylon head
			local RAISED = 10
			for label, poseTilt in POSES do
				K.floorStub = K.FLOOR_Y
				local onFloor = lowestCorner(K.aimAll(0, poseTilt, 1))
				check(
					onFloor >= K.FLOOR_Y + K.B.PatchLift - UNDER_FLOOR
						and onFloor <= K.FLOOR_Y + K.B.PatchLift + OVER_FLOOR,
					`{label} over the floor: the lowest far corner is PatchLift over the floor ({onFloor - K.FLOOR_Y})`
				)
				K.floorStub = K.FLOOR_Y + RAISED
				local onRaised = lowestCorner(K.aimAll(0, poseTilt, 1))
				check(
					onRaised >= K.FLOOR_Y + RAISED - UNDER_FLOOR,
					`{label} over a raised surface: no far corner is under the axis's hit plane ({onRaised - K.FLOOR_Y - RAISED})`
				)
				K.floorStub = nil
				local noHit = lowestCorner(K.aimAll(0, poseTilt, 1))
				check(
					noHit >= K.FLOOR_Y + K.B.PatchLift - UNDER_FLOOR and noHit <= K.FLOOR_Y + K.B.PatchLift + OVER_FLOOR,
					`{label} with no hit: the cone stops PatchLift over the plan's floor, not ConeReach ({noHit - K.FLOOR_Y})`
				)
				check(
					allHeads(function(_, carrier: any): boolean
						return K.poolHidden(carrier)
					end),
					`{label} with no hit: the pool is hidden`
				)
			end
			-- a slow sweep out to the widest lean and back: each frame the cone's length moves less than ConeStep, and no sampled far
			-- corner goes under the floor on any frame
			local SWEEP_LEAN, SWEEP_FRAMES = math.rad(88), 150
			K.floorStub = K.FLOOR_Y
			local sweepLowest = math.huge
			for i = -SWEEP_FRAMES, SWEEP_FRAMES do
				K.frame = K.aimAll(0, K.REST.tilt + SWEEP_LEAN * (1 - math.abs(i) / SWEEP_FRAMES), 1)
				K.render:Fire(1)
				allHeads(function(_, carrier: any): boolean
					eachCorner(carrier, function(corner: any)
						sweepLowest = math.min(sweepLowest, corner.Y)
					end)
					return true
				end)
			end
			check(
				sweepLowest >= K.FLOOR_Y + K.B.PatchLift - UNDER_FLOOR,
				`a slow sweep keeps every far corner PatchLift or more over the floor ({sweepLowest - K.FLOOR_Y})`
			)
			lowestCorner(K.aimAll(0, TILT_45, 1))
			local shortOk = allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
				local from, dir = K.axisOf(f.bindingKey)
				local axisLength = (K.FLOOR_Y - from.Y) / dir.Y
				return (farMiddle(carrier) - from).Magnitude < axisLength
			end)
			check(
				shortOk,
				"at 45 degrees the cone's one length, its far ring's lowest point's, stops short of its axis's hit"
			)

			-- a vertical face under the axis: the pool hides where it was, the cone stops on the face's plane; the floor again shows it
			local WALL_AT = 5
			K.frame = K.aimAll(0, K.REST.tilt + K.LEAN, 1)
			K.render:Fire(1)
			K.render:Fire(1)
			local beforeWall: { [string]: any } = {}
			allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
				beforeWall[f.bindingKey] = K.poolOf(carrier).CFrame.Position
				return true
			end)
			K.wallStub = WALL_AT
			K.frame = K.aimAll(0.5, K.REST.tilt + K.LEAN, 1)
			K.render:Fire(1)
			K.render:Fire(1)
			local wallHidden, wallStill, wallStops, wallReached = true, true, true, true
			allHeads(function(f: StadiumRenderKit.Fixture, carrier: any): boolean
				wallHidden = wallHidden and K.poolHidden(carrier)
				wallStill = wallStill and K.poolOf(carrier).CFrame.Position == beforeWall[f.bindingKey]
				local from, dir = K.axisOf(f.bindingKey)
				local face = from + dir * WALL_AT
				local normal = K.Vector3Mock.new(-dir.X, 0, -dir.Z).Unit
				local nearest = math.huge
				eachCorner(carrier, function(corner: any)
					nearest = math.min(nearest, vdot(corner - face, normal))
				end)
				wallStops = wallStops and nearest >= -UNDER_FLOOR
				wallReached = wallReached and nearest <= OVER_FLOOR
				return true
			end)
			check(wallHidden, "a vertical hit hides the pool: its quad off")
			check(wallStill, "a vertical hit doesn't move the pool")
			check(wallStops and wallReached, "the cone still stops on a vertical hit's plane")
			K.wallStub = nil
			K.render:Fire(1)
			K.render:Fire(1)
			check((patchesOnAxis()), "a following floor hit shows the pool again, on its axis's hit")

			-- the quad follows the head's one level under reduce motion as without it: uniform at the level, level 0 hides it
			local function quadAt(level: number, label: string)
				K.frame = K.aimAll(K.REST.pan, K.REST.tilt, level)
				K.render:Fire(1)
				K.render:Fire(1)
				local shown = K.FixturePose.level(level, K.STEPS)
				local following = allHeads(function(_, carrier: any): boolean
					if shown == 0 then
						return K.poolHidden(carrier)
					end
					return K.poolShown(carrier)
						and math.abs(
								K.quadOf(carrier).Transparency.Keypoints[1].Value
									- K.ConeShape.transparency(K.B.PatchT, shown)
							)
							< K.EPS
				end)
				check(following, `{label} at level {level}: the quad's Transparency follows the level, or it hides`)
			end
			for _, calm in { true, false } do
				K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, calm)
				local label = if calm then "reduce motion" else "full motion"
				quadAt(1, label)
				quadAt(0.5, label)
				quadAt(0, label)
			end
			K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
			K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1)
			K.render:Fire(1)
			K.render:Fire(1)

			-- the quad written only on a step: markers left in its properties stay through a still head's casts, and each step
			-- overwrites only its own
			local poolMark: any = {}
			local function markQuad(): any
				local quad = K.quadOf(K.carrierOf(K.key1))
				quad.Transparency, quad.Color, quad.Width0 = poolMark, poolMark, -1
				return quad
			end
			local stillQuad = markQuad()
			K.render:Fire(1)
			check(
				rawequal(stillQuad.Transparency, poolMark)
					and rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 == -1,
				"a still head at the same level and colour writes nothing on its quad, through its refresh's cast"
			)
			K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 0.5)
			K.render:Fire(1)
			check(
				not rawequal(stillQuad.Transparency, poolMark)
					and rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 == -1,
				"a level step writes only the quad's Transparency"
			)
			markQuad()
			K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 0.5)
			K.frame.accent = K.ACCENT_B
			K.render:Fire(1)
			check(
				rawequal(stillQuad.Transparency, poolMark)
					and not rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 == -1,
				"a colour step writes only the quad's Color"
			)
			markQuad()
			K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 0.5)
			K.frame.accent = K.ACCENT_B
			K.floorStub = K.FLOOR_Y + 1
			K.render:Fire(1)
			check(
				rawequal(stillQuad.Transparency, poolMark)
					and rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 ~= -1,
				"a moved size writes only the quad's size"
			)
			K.floorStub = K.FLOOR_Y
			K.frame = K.aimAll(K.REST.pan, K.REST.tilt, 1)
			K.render:Fire(1)
			K.render:Fire(1)

			-- a cone close to the camera: dimmed in steps, with its pool as it was, and back with the camera gone; the camera
			-- is read once a sweep and a fade is rewritten only when its step moves
			local closeKey = K.manifest.fixtures[1].bindingKey
			local closeCarrier = K.carrierOf(closeKey)
			local closeFrom, closeDir = K.axisOf(closeKey)
			local closeCore = coneBeams(closeCarrier)
			local closePool = K.quadOf(closeCarrier).Transparency
			local fullFade = closeCore.Transparency
			local function viewFrom(gap: number)
				local across = (K.Vector3Mock.new(1, 0, 0) - closeDir * closeDir.X).Unit
				K.camera.CFrame = K.CFrameMock.new(closeFrom + closeDir + across * gap)
				K.render:Fire(1 / 60)
			end
			viewFrom(0)
			check(lensEnds(closeCarrier, 1, K.B.ConeCloseMin), "a cone with the camera on its axis is at ConeCloseMin")
			check(
				rawequal(K.quadOf(closeCarrier).Transparency, closePool),
				"the camera's closeness leaves the pool as it was"
			)
			local nearFade = closeCore.Transparency
			K.render:Fire(1 / 60)
			check(rawequal(closeCore.Transparency, nearFade), "a camera that stays near rewrites no fade")
			viewFrom((K.B.ConeCloseNear + K.B.ConeCloseFar) / 2)
			local midShare = K.ConeShape.stepShare(
				K.ConeShape.closeStep((K.B.ConeCloseMin + 1) / 2, K.B.ConeCloseMin, K.B.ConeCloseSteps),
				K.B.ConeCloseMin,
				K.B.ConeCloseSteps
			)
			check(
				lensEnds(closeCarrier, 1, midShare),
				"a camera between the two distances dims the cone in a step between"
			)
			viewFrom(K.B.ConeCloseFar + 1)
			check(
				rawequal(closeCore.Transparency, fullFade),
				"a camera past ConeCloseFar leaves the cone at its full fade"
			)
			viewFrom(0)
			K.camera.CFrame = K.FAR_VIEWER
			K.render:Fire(1 / 60)
			check(rawequal(closeCore.Transparency, fullFade), "with the camera gone the cone is back at its full fade")
			rawset(K.Mock.workspace, "CurrentCamera", nil)
			local warnedBefore = #K.Mock.warnings
			K.render:Fire(1 / 60)
			K.render:Fire(1 / 60)
			check(rawequal(closeCore.Transparency, fullFade), "with no camera a cone stays undimmed")
			local lastWarned = K.Mock.warnings[#K.Mock.warnings]
			check(
				#K.Mock.warnings == warnedBefore + 1 and string.find(lastWarned, "no current camera", 1, true) ~= nil,
				`no camera warns once ({#K.Mock.warnings - warnedBefore})`
			)
			rawset(K.Mock.workspace, "CurrentCamera", K.camera)
			K.render:Fire(1 / 60)

			-- a dark frame
			K.frame = { heads = {}, headCount = 0, room = nil, row = nil, accent = K.ACCENT_A, energy = 0 } :: any
			K.render:Fire(1)
			local darkOk = allHeads(function(_, carrier: any): boolean
				for _, c in carrier:GetChildren() do
					if c.ClassName == "Beam" and c.Enabled then
						return false
					end
				end
				return K.poolHidden(carrier)
			end)
			check(darkOk, "a dark frame turns both beams off and hides every pool")
		end
	end
end
runFarRing()
coneSession.scope:clean()
coneSession.release()
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)

-- ---------------------------------------------------------------- the overhead lamps' cap (brief 46 item 63), in a function as the file's top level is at Luau's register limit
local function checkHeadCap()
	local capValues = assert(K.VenueBeams.headCap(K.realBeams), "the stadium has no head cap")
	local isRing: { [string]: boolean } = {}
	local ringCount = 0
	for _, f in K.manifest.fixtures do
		if f.coordinate.ringPhase ~= nil then
			isRing[f.id] = true
			ringCount += 1
		end
	end
	local capCount = math.floor(capValues.share * ringCount + K.EPS)
	-- how many ring and pylon heads show this frame, by the built core beam a head with no cones lights
	local function capShown(): (number, number)
		local capRings, capOthers = 0, 0
		for _, f in K.manifest.fixtures do
			if K.coreOf(f.bindingKey).Enabled then
				if isRing[f.id] then
					capRings += 1
				else
					capOthers += 1
				end
			end
		end
		return capRings, capOthers
	end
	local capRig = K.StadiumRig.new(K.rigModel, {
		manifest = K.manifest,
		heads = K.headValues,
		lasers = K.laserValues,
		headCap = capValues,
		plan = K.SeoulShowPlan,
		place = K.place,
		bowlRoof = K.BowlRoof,
		bodies = { K.CROWD_ROOT },
		warn = K.record,
	})
	local capLit = K.aimAll(nil, K.REST.tilt, 1)
	local BEAT_FRAME = 1 / 60
	K.StadiumRig.render(capRig, capLit, K.colours, BEAT_FRAME, nil, nil, nil, nil, 0)
	local capRings, capOthers = capShown()
	check(capRings == capCount, `all lit shows {capRings} ring heads, the cap's {capCount}`)
	check(capOthers == #K.manifest.fixtures - ringCount, `every pylon head stays lit ({capOthers})`)
	-- a held cue writes nothing; a dark cue holds all dark; the frame after, the cap's heads are back at once
	K.StadiumRig.render(capRig, capLit, K.colours, BEAT_FRAME, { dark = false, hold = true }, nil, nil, nil, 0)
	check(capShown() == capCount, "a held cue leaves the lit ring heads as they stand")
	K.StadiumRig.render(capRig, capLit, K.colours, BEAT_FRAME, { dark = true }, nil, nil, nil, 0)
	check(capShown() == 0, "a dark cue holds every ring head dark")
	K.StadiumRig.render(capRig, capLit, K.colours, BEAT_FRAME, nil, nil, nil, nil, 0)
	check(capShown() == capCount, "the frame after a dark cue the cap's ring heads are back at once")
	-- a flash holds the cap; the selection moves on the beat, never over the cap, a head fading rather than popping
	K.StadiumRig.render(capRig, capLit, K.colours, BEAT_FRAME, nil, K.venue.Rave.Levels.Event.FlashBoost, nil, nil, 0)
	check(capShown() == capCount, "a flash lights no ring head past the cap")
	local beat = capValues.stepBeats * capValues.groups
	local neverOver, sawFade, biggest = true, false, 0
	local capBefore: { [string]: number } = {}
	for _, f in K.manifest.fixtures do
		capBefore[f.id] = K.coreOf(f.bindingKey).Transparency.Keypoints[1].Value
	end
	for _ = 1, math.ceil(2 * capValues.fade / BEAT_FRAME) do
		K.StadiumRig.render(capRig, capLit, K.colours, BEAT_FRAME, nil, nil, nil, nil, beat)
		neverOver = neverOver and capShown() <= capCount
		for _, f in K.manifest.fixtures do
			local core = K.coreOf(f.bindingKey)
			if core.Enabled and isRing[f.id] then
				local t = core.Transparency.Keypoints[1].Value
				local capMoved = math.abs(t - capBefore[f.id])
				sawFade = sawFade or (capMoved > 0 and t > K.headValues.coreT)
				biggest = math.max(biggest, if capBefore[f.id] < 1 then capMoved else 0)
				capBefore[f.id] = t
			else
				capBefore[f.id] = 1
			end
		end
	end
	check(neverOver, "the selection's step never shows more ring heads than the cap")
	check(sawFade, "a head that stands down or comes back fades through the level's steps")
	check(biggest < (1 - K.headValues.coreT) / 2, `no head pops at a selection's step (its largest move {biggest})`)
	check(capShown() == capCount, "the step's fades done, the cap's ring heads are lit")
	K.StadiumRig.rest(capRig)
	check(capShown() == 0, "rest leaves every head dark")
	K.StadiumRig.close(capRig)
	-- the session on the real Beams reaches the cap: its cones, its flash boost and the heads' beat, on a new cones folder
	local capSession = K.startSession(K.Kit.ShowVenues.hanmadang, K.handle)
	check(
		K.Kit.ShowVenues.hanmadang.Rave == K.Kit.ClubLife.Rave,
		"the stadium's Rave is the published one, so its heads have the beat grid that moves the selection"
	)
	local folder = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
	-- each lit cone's first beam, its core, by fixture id; how many ring heads and others are lit
	local function capCones(): ({ [string]: any }, number, number)
		local out: { [string]: any } = {}
		local capLitRings, capLitOthers = 0, 0
		for _, f in K.manifest.fixtures do
			local carrier = folder:FindFirstChild(f.bindingKey)
			for _, c in if carrier ~= nil then carrier:GetChildren() else {} do
				if c.ClassName == "Beam" and c.Enabled then
					out[f.id] = c
					capLitRings += if isRing[f.id] then 1 else 0
					capLitOthers += if isRing[f.id] then 0 else 1
					break
				end
			end
		end
		return out, capLitRings, capLitOthers
	end
	local realBeat = K.levelsSeen.beat
	local forcedBeat: number? = 0
	K.levelsSeen.beat = function(_: any): number?
		return forcedBeat
	end
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.frame = capLit
	K.render:Fire(BEAT_FRAME)
	local capFirst, capLitRings, capLitOthers = capCones()
	check(capLitRings == capCount, `the session's real Beams cap the ring heads' cones ({capLitRings})`)
	check(
		capLitOthers == #K.manifest.fixtures - ringCount,
		`the session keeps every pylon head's cone lit ({capLitOthers})`
	)
	local capFull = true
	local capPeakT: number = assert(K.realBeams.conePeakT, "the stadium has no ConePeakT")
	for _, c in capFirst do
		capFull = capFull and c.Brightness == K.realBeams.coneBrightness
		capFull = capFull and math.abs(c.Transparency.Keypoints[1].Value - capPeakT) < K.EPS
	end
	check(capFull, "the session's lit cones stand at the Beams' ConeBrightness and ConePeakT")
	K.forceBoost = K.venue.Rave.Levels.Event.FlashBoost
	K.render:Fire(BEAT_FRAME)
	local flashed, _, _ = capCones()
	local allBoosted = true
	local capConeBrightness = assert(K.realBeams.coneBrightness, "the stadium has no ConeBrightness")
	for id, c in flashed do
		allBoosted = allBoosted and capFirst[id] ~= nil
		allBoosted = allBoosted and math.abs(c.Brightness - capConeBrightness) < K.EPS
	end
	check(allBoosted, "a flash leaves the lit cones at ConeBrightness and lights none past the cap")
	K.forceBoost = nil
	K.render:Fire(BEAT_FRAME)
	-- the song's beat moves the selection through the session; no beat holds it
	forcedBeat = capValues.stepBeats * capValues.groups
	K.render:Fire(capValues.fade)
	K.render:Fire(capValues.fade)
	local capMoved, movedRings = capCones()
	local swapped = 0
	for id in capMoved do
		swapped += if isRing[id] and capFirst[id] == nil then 1 else 0
	end
	check(swapped > 0 and movedRings == capCount, `the session's beat moves the selection ({swapped} heads swapped)`)
	forcedBeat = nil
	K.render:Fire(capValues.fade)
	K.render:Fire(capValues.fade)
	local capHeld = capCones()
	local same = true
	for id in capMoved do
		same = same and capHeld[id] ~= nil
	end
	check(same, "no beat, as under reduce motion, holds the selection")
	K.levelsSeen.beat = realBeat
	capSession.scope:clean()
	capSession.release()
end
checkHeadCap()
K.finish()
