--!strict
-- Offline test of the renderer for a show rig with no ClubRig script (brief 42 answers 143 and 144): StadiumRig, its
-- StadiumHeads and StadiumLasers, and VenueRigSession, on the REAL stadium rig. SeoulProduction.build builds SeoulPlan's
-- own Production (as studio/context/tests/seoul_production_real.luau does) on seoul_mock with the real Kit and
-- VenueNames; the renderer then runs over the built rig under the same mock, with fake signals the test fires itself.
-- It checks:
--   the names the generator mirrors (seoul_production_fixtures.py's ATTR_*, ATT_*, PIVOT_ATTR, PAN_MODEL, TILT_MODEL and
--     its Lens part) are StadiumRigNames' and BuildNames';
--   every manifest head (SeoulManifest over SeoulShowPlan) and every laser (the plan's laser rows, SeoulRoom's
--     projectors) is found under the rig, each head's FixtureId its manifest id;
--   heads: the first frame at rest leaves every part where it was built; a frame aiming tilt 0 points every lens's beam
--     (its light's face, +X) along its mount's forward (-Z), a positive pan turns it toward the mount's +X, tilt back
--     to the rest points it straight down, and the slew moves at most the manifest's velocity a frame; lights and
--     beams on and off with the intent's intensity, at Kit.Light.ClubHead's Brightness times the level, in the venue's
--     colour or the intent's, the SpotLight's angle from beamWidth (its built one without), every part moved in one
--     BulkMoveTo a frame;
--   lasers: each beam on or off with its ray, its transparency, brightness and widths from the ray and the frame; with
--     no hit its end on the built line for its x, as long as built but for the streaming limit (BeamLimit); a stubbed
--     hit shortens a beam to the hit; another pylon's compound and speaker stop a beam, its own don't; a ring laser has
--     no own; a still beam doesn't recast before the refresh, a moved one does, a dark one doesn't and a relit one
--     does; a beam's end never lies under the lower of its origin and its built end at any x; an accent ray warns once;
--   streaming: a head that leaves the rig is dropped and one that comes back is bound again;
--   rest: every part back where built, every light and beam off, every laser end at its built place;
--   VenueRigSession over a fake show handle: the frame's input from the stadium's placed music player (track,
--     TimePosition, TimeLength, a seek as a jump at the venue's Rave.NominalBeat), the comfort record from the player's
--     reduce motion and the venue's Show.Flash.MaxRate, the heads lit; the heads' BASELINE levels on the venue's bus
--     (VenueHeadLevels: every head at the cones' Glow under reduce motion); the VenueShows entry set and cleared; no
--     music rests the rig dark and clears the bus's heads, with one warning; stop disconnects everything, rests the rig
--     and clears the bus's heads; no show handle is idle, warned;
--   the drawn cones (brief 44, StadiumCones over the session with hanmadang's Beams, every cone value set): every bound
--     head has its carrier with N ribbons (the Beams' ConeBeams) and 2N attachments in the client cones folder outside
--     the rig, the built core and glow beams off while lit, the SpotLight's Angle the Beams' HeadAngle; the raycast
--     excludes the rig and that folder; over a stubbed floor a head at rest gets a cone whose far end reaches the hit
--     (within ConeStep) and a patch at the hit, lifted and sized from the cone; at full tilt with no hit the cone is
--     ConeReach long and the patch hidden; a leaning head's patch follows it as it pans, on its axis's hit; a dark frame
--     turns the ribbons off and hides the patches; the lasers draw at the Beams' LaserWidth times today's width, the
--     Beams' LaserBrightness and LaserEmission; stop destroys every cone, the folder, and moves none of them;
--   the bowl's haze (brief 44, StadiumHaze over the session with hanmadang's Haze and its Plan module found in the shared
--     folder): at start its folder is under workspace with one cell per StadiumHazePlan cell, each emitter at the thin
--     rate; it stays thin with no energy, its rates rise frame by frame at an energy of 1, fall back to thin with no
--     music, and stop destroys the folder.
-- The live path also needs Kit's switch-on (hanmadang's Show.Heads and Rave), a separate commit: the session's venue
-- here is hanmadang's entry with ECLIPSE's Show and Rave, as answer 143 switches it on.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumRig.luau studio/club/client/VenueRigSession.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc, prodSrc, soundSrc, headsSrc, lasersSrc, rigSrc, sessionSrc, pySrc, conesSrc, hazeSrc, plansSrc, limitSrc, stopsSrc, compoundsSrc, castSrc =
	...
assert(castSrc ~= nil, "pass the sources the header lists")
local Mock = require("../../context/tests/seoul_mock")
local SeoulNames = require("../../context/SeoulNames")
local SeoulPlan = require("../../context/SeoulPlan")
local SeoulShowPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local BuildNames = require("../../build/BuildNames")
local PlaceNames = require("../../build/PlaceNames")
local SoundNames = require("../../sound/client/SoundNames")
local SkyNames = require("../../sky/client/SkyNames")
local DryZone = require("../../sky/client/DryZone")
local ConeShape = require("../client/ConeShape")
local FixturePose = require("../client/FixturePose")
local SeoulManifest = require("../client/SeoulManifest")
local StadiumRigNames = require("../client/StadiumRigNames")
local StadiumHazePlan = require("../client/StadiumHazePlan")
local VenueNames = require("../client/VenueNames")
local VenueShow = require("../client/VenueShow")
local VenueShows = require("../client/VenueShows")
local VenueStep = require("../client/VenueStep")
local ClubRave = require("../client/ClubRave")
local ClubWarn = require("../client/ClubWarn")
local RaveBuses = require("../client/RaveBuses")
local RaveShow = require("../client/RaveShow")
local VenueHeadLevels = require("../client/VenueHeadLevels")
local VenueBeams = require("../client/VenueBeams")
local RoomNames = require("../client/Show/RoomNames")
local RoomTypes = require("../client/Show/RoomTypes")
local ShowTypes = require("../client/Show/ShowTypes")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local EPS = 1e-6
-- the renderer's warn: recorded in seoul_mock's warnings, as the mock's own warn does
local function record(message: string)
	table.insert(Mock.warnings, message)
end
local A = StadiumRigNames.Attr
local R = BuildNames.Rig

-- ---------------------------------------------------------------- the mirrored names
local function pyName(var: string): string?
	return string.match(pySrc, "\n" .. var .. ' = "([%w_]+)"')
end
check(pyName("ATTR_ID") == A.Id, "ATTR_ID is StadiumRigNames.Attr.Id")
check(pyName("ATTR_FAMILY") == A.Family, "ATTR_FAMILY is StadiumRigNames.Attr.Family")
check(pyName("ATTR_GROUP") == A.Group, "ATTR_GROUP is StadiumRigNames.Attr.Group")
check(pyName("ATTR_SECTOR") == A.Sector, "ATTR_SECTOR is StadiumRigNames.Attr.Sector")
check(pyName("ATT_TARGET") == StadiumRigNames.TargetPrefix, "ATT_TARGET is StadiumRigNames.TargetPrefix")
check(pyName("ATT_ORIGIN") == R.Origin and pyName("ATT_END") == R.End, "ATT_ORIGIN and ATT_END are BuildNames.Rig's")
check(pyName("PIVOT_ATTR") == BuildNames.Motion.Pivot, "PIVOT_ATTR is BuildNames.Motion.Pivot")
check(pyName("PAN_MODEL") == R.Pan and pyName("TILT_MODEL") == R.Tilt, "PAN_MODEL and TILT_MODEL are BuildNames.Rig's")
check(string.match(pySrc, '[ ,]LENS="(%w+)"') == R.Lens, "the Lens part is BuildNames.Rig.Lens")
check(
	string.match(compoundsSrc, '\nCOMPOUND_NAME = "([^"]+)"')
		== StadiumRigNames.CompoundPrefix .. StadiumRigNames.CompoundDigits,
	"COMPOUND_NAME is StadiumRigNames' CompoundPrefix and CompoundDigits"
)

-- ---------------------------------------------------------------- the real build
local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulRowsRead =
	Mock.load(readSrc, "SeoulRowsRead", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan })
local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulPlan = SeoulPlan,
})
local SeoulShow =
	Mock.load(showSrc, "SeoulShow", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead })
local SeoulProductionSound = Mock.load(
	soundSrc,
	"SeoulProductionSound",
	{ SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead }
)
local SeoulProduction = Mock.load(prodSrc, SeoulNames.Modules.Production, {
	SeoulNames = SeoulNames,
	SeoulProductionSound = SeoulProductionSound,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulRows = SeoulRows,
	SeoulShow = SeoulShow,
	SeoulPlan = SeoulPlan,
})
local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames
kit.Walls = { park = function() end, swing = function() end }
local Kit = kit.Kit

local section = Mock.new("Model")
section.Name = SeoulNames.Models.Production
section.Parent = Mock.workspace
local built, buildErr = pcall(SeoulProduction.build, section, SeoulPlan, kit)
check(built, "the real Production builds (" .. tostring(buildErr) .. ")")

local function tagged(root: any, tag: string): { any }
	local out = {}
	for _, d in root:GetDescendants() do
		if d:HasTag(tag) then
			table.insert(out, d)
		end
	end
	return out
end
local rigs = tagged(section, VenueNames.Tag.Rig)
check(#rigs == 1, "one rig carries VenueNames.Tag.Rig")
local rigModel = rigs[1]

-- ---------------------------------------------------------------- the mock's signals and services
type Conn = { fn: (...any) -> (), live: boolean, Disconnect: (Conn) -> () }
type Signal = { conns: { Conn }, Connect: (Signal, (...any) -> ()) -> Conn, Fire: (Signal, ...any) -> () }
local function signal(): Signal
	local s = { conns = {} } :: any
	function s.Connect(self: Signal, fn: (...any) -> ()): Conn
		local c = { fn = fn, live = true } :: any
		function c.Disconnect(me: Conn)
			me.live = false
		end
		table.insert(self.conns, c)
		return c
	end
	function s.Fire(self: Signal, ...: any)
		for _, c in table.clone(self.conns) do
			if c.live then
				c.fn(...)
			end
		end
	end
	return s
end
local function live(s: Signal): number
	local n = 0
	for _, c in s.conns do
		n += if c.live then 1 else 0
	end
	return n
end

local added, removing = signal(), signal()
rigModel.DescendantAdded, rigModel.DescendantRemoving = added, removing
local moves = 0
local lastMoved: { any } = {}
rawset(Mock.workspace, "BulkMoveTo", function(_, parts: { any }, frames: { any })
	moves += 1
	lastMoved = table.clone(parts)
	for i, p in parts do
		p.CFrame = frames[i]
	end
end)

-- ---------------------------------------------------------------- the renderer
local modules = {
	ConeShape = ConeShape,
	FixturePose = FixturePose,
	StadiumRigNames = StadiumRigNames,
	VenueShow = VenueShow,
	VenueShows = VenueShows,
	VenueStep = VenueStep,
	["Show/ShowTypes"] = ShowTypes,
	["Show/RoomNames"] = RoomNames,
	["Show/RoomTypes"] = RoomTypes,
	["../DalbitShared/BuildNames"] = BuildNames,
	["../DalbitShared/Scope"] = Scope,
	["../DalbitShared/Kit"] = Kit,
}
modules.StadiumHeads = Mock.load(headsSrc, "StadiumHeads", modules)
modules.StadiumCones = Mock.load(conesSrc, "StadiumCones", modules)
modules.BeamCast = Mock.load(castSrc, "BeamCast", modules)
modules.BeamLimit = Mock.load(limitSrc, "BeamLimit", modules)
modules.StadiumLasers = Mock.load(lasersSrc, "StadiumLasers", modules)
modules.StadiumLaserStops = Mock.load(stopsSrc, "StadiumLaserStops", modules)
local StadiumRig = Mock.load(rigSrc, "StadiumRig", modules)
modules.StadiumRig = StadiumRig

local manifest = SeoulManifest.build(SeoulShowPlan, nil)
local laserKeys: { string } = {}
for _, row in SeoulShowPlan.Production.Fixtures do
	if row.Family == SeoulShowPlan.Production.Names.Family.Laser then
		table.insert(laserKeys, row.BindingKey)
	end
end
local STEPS = Kit.Detail.BEAM_FADE_STEPS
local headValues = {
	brightness = Kit.Light.ClubHead.Brightness,
	coreT = Kit.Detail.BEAM_T,
	glowT = Kit.Detail.BEAM_GLOW_T,
	venue = { x = 1, y = 1, z = 1 },
	steps = STEPS,
}
local laserValues = {
	laserT = Kit.ClubLife.Show.RoomClub.LaserT,
	brightness = Kit.ClubLife.Show.RoomClub.LaserBrightness,
	width = Kit.ClubLife.Show.RoomClub.LaserWidth,
	colour = Kit.LightColorLed,
	steps = STEPS,
	refresh = 0.25,
	step = 0.1,
}
local sectionAdded, sectionRemoved = signal(), signal()
section.ChildAdded, section.ChildRemoved = sectionAdded, sectionRemoved
-- the lasers' casts: laserHit answers each (nil: no hit), and every cast is counted
local laserCasts = 0
local laserHit: ((origin: any, dir: any, params: any) -> any)? = nil
rawset(Mock.workspace, "Raycast", function(_, origin: any, dir: any, params: any): any
	laserCasts += 1
	return if laserHit ~= nil then laserHit(origin, dir, params) else nil
end)
Mock.clearWarnings()
local rig = StadiumRig.new(rigModel, {
	manifest = manifest,
	heads = headValues,
	lasers = laserValues,
	plan = SeoulShowPlan,
	dryZone = DryZone,
	warn = record,
})
local scope = Scope.new()
StadiumRig.watch(rig, scope)
check(live(added) == 1 and live(removing) == 1, "watch connects the rig's DescendantAdded and DescendantRemoving")
check(live(sectionAdded) == 1 and live(sectionRemoved) == 1, "watch connects the section's ChildAdded and ChildRemoved")

-- every fixture model by name, and every part's built frame
local models: { [string]: any } = {}
local builtCF: { [any]: any } = {}
for _, d in rigModel:GetDescendants() do
	if d.ClassName == "Model" and d:GetAttribute(A.Family) ~= nil then
		models[d.Name] = d
	end
	if d:IsA("BasePart") then
		builtCF[d] = d.CFrame
	end
end
local builtTargets: { [any]: any } = {}
local builtWidth: { [any]: number } = {}
for _, key in laserKeys do
	for _, d in models[key]:GetDescendants() do
		if d.ClassName == "Attachment" then
			builtTargets[d] = d.Position
		elseif d.ClassName == "Beam" then
			builtWidth[d] = d.Width0
		end
	end
end

local function cfNear(a: any, b: any): boolean
	if (a.Position - b.Position).Magnitude > EPS then
		return false
	end
	for i = 1, 9 do
		if math.abs(a.R[i] - b.R[i]) > EPS then
			return false
		end
	end
	return true
end
local function vecNear(a: any, b: any, eps: number?): boolean
	return (a - b).Magnitude <= (if eps ~= nil then eps else EPS)
end
local function allAtBuilt(): boolean
	for p, cf in builtCF do
		if not cfNear(p.CFrame, cf) then
			return false
		end
	end
	return true
end

-- a frame of heads, each intent from fn(fixture)
local function headsFrame(fn: (ShowTypes.Fixture) -> ShowTypes.FixtureIntent): VenueShow.Frame
	local intents = {}
	for i, f in manifest.fixtures do
		intents[i] = fn(f)
	end
	return { heads = intents, headCount = #intents, room = nil, row = nil } :: any
end
local function aimAll(pan: number?, tilt: number?, intensity: number, extra: { [string]: any }?): VenueShow.Frame
	return headsFrame(function(f: ShowTypes.Fixture): ShowTypes.FixtureIntent
		local i: any = { fixtureId = f.id, pan = pan, tilt = tilt, intensity = intensity, valid = true }
		if extra ~= nil then
			for k, v in extra do
				i[k] = v
			end
		end
		return i
	end)
end
local function headParts(key: string): (any, any, any, any)
	local m = models[key]
	local pan = m:FindFirstChild(R.Pan)
	local tilt = pan:FindFirstChild(R.Tilt)
	return m, pan, tilt, tilt:FindFirstChild(R.Lens)
end
local function spotOf(lens: any): any
	for _, c in lens:GetChildren() do
		if c.ClassName == "SpotLight" then
			return c
		end
	end
	return nil
end
local function beamsOf(lens: any): { any }
	local out = {}
	for _, c in lens:GetChildren() do
		if c.ClassName == "Beam" then
			table.insert(out, c)
		end
	end
	return out
end

-- ---------------------------------------------------------------- binding
local REST = manifest.fixtures[1].rest :: ShowTypes.RestPose
-- how far a beam may sit from its aim through the plan's rounding: Production.HeadRest's Tilt is straight down to the
-- plan's three decimals, while the build is exactly straight down, so a pose measured from the rest is off by under
-- that rounding
local REST_ROUNDING = 1e-3
StadiumRig.render(rig, aimAll(REST.pan, REST.tilt, 0), 1 / 60)
local headCount, laserCount = StadiumRig.counts(rig)
check(headCount == #manifest.fixtures and headCount > 0, `every manifest head is bound ({headCount})`)
check(laserCount == #laserKeys and laserCount > 0, `every laser is bound ({laserCount})`)
local idsOk = true
for _, f in manifest.fixtures do
	idsOk = idsOk and models[f.bindingKey] ~= nil and models[f.bindingKey]:GetAttribute(A.Id) == f.id
end
check(idsOk, "each head model's FixtureId is its manifest id")
check(#Mock.warnings == 0, `binding warns nothing ({Mock.warnings[1]})`)

-- ---------------------------------------------------------------- heads
check(allAtBuilt(), "the first frame at rest leaves every part where it was built")
local key1 = manifest.fixtures[1].bindingKey
local _, _, _, lens1 = headParts(key1)
local builtAngle = spotOf(lens1).Angle
check(spotOf(lens1).Enabled == false and beamsOf(lens1)[1].Enabled == false, "intensity 0 leaves the head dark")

local movesBefore = moves
StadiumRig.render(rig, aimAll(0, 0, 1), 1)
check(moves == movesBefore + 1, "one BulkMoveTo a frame")
local forward, lit, bright = true, true, true
for _, f in manifest.fixtures do
	local _, pan, _, lens = headParts(f.bindingKey)
	local pivot = pan:GetAttribute(BuildNames.Motion.Pivot)
	forward = forward and vecNear(lens.CFrame.RightVector, pivot.LookVector, REST_ROUNDING)
	local spot, beams = spotOf(lens), beamsOf(lens)
	lit = lit and spot.Enabled == true and beams[1].Enabled == true and beams[2].Enabled == true
	bright = bright and math.abs(spot.Brightness - Kit.Light.ClubHead.Brightness) < EPS
end
check(forward, "tilt 0 points every lens's beam along its mount's forward (-Z)")
check(lit, "intensity 1 lights every SpotLight and both beams")
check(bright, "the SpotLight's Brightness is Kit.Light.ClubHead's at full")
local seq = beamsOf(lens1)[1].Transparency.Keypoints
check(type(seq) == "number" and math.abs(seq - Kit.Detail.BEAM_T) < EPS, "a full beam's transparency is its built one")

StadiumRig.render(rig, aimAll(0.5, 0, 1), 1)
local toward = true
for _, f in manifest.fixtures do
	local _, pan, _, lens = headParts(f.bindingKey)
	local pivot = pan:GetAttribute(BuildNames.Motion.Pivot)
	local d = lens.CFrame.RightVector
	local rx = pivot.RightVector
	toward = toward and (d.X * rx.X + d.Y * rx.Y + d.Z * rx.Z) > 0.4
end
check(toward, "a positive pan turns every beam toward its mount's +X")

local _, pan1 = headParts(key1)
local function panAngle(): number
	local pivot = pan1:GetAttribute(BuildNames.Motion.Pivot)
	local look = pivot:ToObjectSpace(pan1:FindFirstChild(R.Tilt):FindFirstChild(R.Lens).CFrame).RightVector
	return math.atan2(look.X, -look.Z)
end
local before = panAngle()
local lim = manifest.fixtures[1].limits :: ShowTypes.Limits
StadiumRig.render(rig, aimAll(3, 0, 1), 1 / 60)
check(math.abs(panAngle() - before) <= lim.panVelocity / 60 + 1e-6, "the slew moves at most the manifest's velocity")

StadiumRig.render(rig, aimAll(nil, REST.tilt, 0.5, { color = { x = 0, y = 0, z = 1 }, beamWidth = math.rad(30) }), 1)
local down = true
for _, f in manifest.fixtures do
	local _, _, _, lens = headParts(f.bindingKey)
	local d = lens.CFrame.RightVector
	down = down and math.abs(d.X) < 1e-4 and math.abs(d.Y + 1) < 1e-4 and math.abs(d.Z) < 1e-4
end
local spot1 = spotOf(lens1)
check(down, "tilt back to the rest points every beam straight down")
check(math.abs(spot1.Brightness - Kit.Light.ClubHead.Brightness * 0.5) < EPS, "the Brightness follows the level")
check(spot1.Color.B == 1 and spot1.Color.R == 0, "the intent's colour lights the head")
check(math.abs(spot1.Angle - 30) < EPS, "the SpotLight's angle comes from beamWidth")
StadiumRig.render(rig, aimAll(nil, REST.tilt, 0.5), 1 / 60)
check(builtAngle ~= nil and spot1.Angle == builtAngle, "an intent with no beamWidth gives the built angle back")

StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, 1 / 60)
check(
	spotOf(lens1).Enabled == false and beamsOf(lens1)[2].Enabled == false,
	"a frame with no intents darkens the heads"
)

-- ---------------------------------------------------------------- lasers
local function laserFrame(fn: (k: number) -> RoomTypes.LaserRay, width: number, brightness: number): VenueShow.Frame
	local frames: { RoomTypes.LaserFrame } = {}
	for _, key in laserKeys do
		local rays = {}
		for k = 1, SeoulShowPlan.Production.LaserBeams do
			rays[k] = fn(k)
		end
		table.insert(frames, { projectorId = key, rays = rays, width = width, brightness = brightness })
	end
	return { heads = {}, headCount = 0, room = { lasers = frames, hasLasers = true }, row = {} } :: any
end
local BEAMS = SeoulShowPlan.Production.LaserBeams
local function restX(k: number): number
	return -1 + 2 * (k - 1) / (BEAMS - 1)
end
local function laserBeams(key: string): { [number]: any }
	local out = {}
	local lens = models[key]:FindFirstChild(R.Lens)
	for _, c in lens:GetChildren() do
		if c.ClassName == "Beam" then
			out[tonumber(string.sub(c.Attachment1.Name, #StadiumRigNames.TargetPrefix + 1)) :: number] = c
		end
	end
	return out
end
local BASE: RoomTypes.ColourRole = RoomNames.ColourRole.Base :: RoomTypes.ColourRole
local ACCENT: RoomTypes.ColourRole = RoomNames.ColourRole.Accent :: RoomTypes.ColourRole
StadiumRig.render(
	rig,
	laserFrame(function(k: number): RoomTypes.LaserRay
		return { x = restX(k), y = 0.5, intensity = if k % 2 == 1 then 1 else 0, role = BASE, valid = true }
	end, 2, 0.5),
	1 / 60
)
local pattern, atBuilt, scaled = true, true, true
for _, key in laserKeys do
	for k, b in laserBeams(key) do
		pattern = pattern and b.Enabled == (k % 2 == 1)
		atBuilt = atBuilt and vecNear(b.Attachment1.Position, builtTargets[b.Attachment1], 1e-4)
		if k % 2 == 1 then
			scaled = scaled
				and math.abs(b.Brightness - laserValues.brightness * 0.5) < EPS
				and math.abs(b.Transparency.Keypoints - laserValues.laserT) < EPS
		end
	end
end
check(pattern, "each laser beam is on or off with its ray")
check(scaled, "a lit beam's brightness and transparency come from the frame and the room's values")

-- a laser's beam ends in the world, from its model's name and beam number
local function laserEnd(key: string, k: number): (any, any, any)
	local lens = models[key]:FindFirstChild(R.Lens)
	local b = laserBeams(key)[k]
	return lens.CFrame * lens:FindFirstChild(R.Origin).Position,
		lens.CFrame * b.Attachment1.Position,
		lens.CFrame * builtTargets[b.Attachment1]
end
local BeamLimit = modules.BeamLimit
local limit = rig.stops.limit
check(limit ~= nil, "the plan and DryZone give the streaming limit")
-- with no hit: the beam's end is on its built line, the limit's allowed length along it
local onLine, limited, cut = true, true, 0
for _, key in laserKeys do
	for k = 1, BEAMS, 2 do
		local o, now, built = laserEnd(key, k)
		local whole = built - o
		local allowed = BeamLimit.allowed(limit, o.X, o.Y, o.Z, built.X, built.Y, built.Z)
		onLine = onLine and vecNear(o + whole.Unit * (now - o).Magnitude, now, 1e-3)
		limited = limited and math.abs((now - o).Magnitude - allowed) < 1e-3
		cut += if allowed < whole.Magnitude - 1e-3 then 1 else 0
	end
end
check(onLine, "with no hit a ray at its own fan place ends on its beam's built line")
check(limited, "with no hit a beam is its built length but for the streaming limit")
check(cut > 0, `the streaming limit cuts beams the plan's roof or footprint stands in for ({cut})`)

-- every ray lit at its own fan place at frame seconds dt
local function fanFrame(x: ((k: number) -> number)?): VenueShow.Frame
	return laserFrame(function(k: number): RoomTypes.LaserRay
		return { x = if x ~= nil then x(k) else restX(k), y = 0.5, intensity = 1, role = BASE, valid = true }
	end, 1, 1)
end
local KEY = laserKeys[1]
-- a hit HIT studs along every line: its end is there
local HIT = 20
laserHit = function(origin: any, dir: any): any
	local at = origin + dir.Unit * HIT
	return { Position = at, Normal = dir.Unit, Distance = HIT }
end
StadiumRig.render(rig, fanFrame(), laserValues.refresh)
local shortened = true
for _, key in laserKeys do
	for k = 1, BEAMS do
		local o, now = laserEnd(key, k)
		shortened = shortened and math.abs((now - o).Magnitude - HIT) < 1e-3
	end
end
check(shortened, "a stubbed hit shortens a beam to the hit")

-- the casts per lit beam: a still one waits for the refresh, a moved one casts, a dark one doesn't
local LIT = #laserKeys * BEAMS
laserCasts = 0
StadiumRig.render(rig, fanFrame(), laserValues.refresh / 2 - 1e-3)
check(laserCasts == 0, `a still beam doesn't recast before the refresh ({laserCasts})`)
StadiumRig.render(rig, fanFrame(), laserValues.refresh / 2 + 2e-3)
check(laserCasts == LIT, `a still beam recasts at the refresh ({laserCasts} of {LIT})`)
laserCasts = 0
local function nudged(k: number): number
	return restX(k) * 0.9
end
StadiumRig.render(rig, fanFrame(nudged), 1 / 60)
check(laserCasts == LIT, `a moved beam recasts ({laserCasts} of {LIT})`)
laserCasts = 0
StadiumRig.render(
	rig,
	laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 0, role = BASE, valid = true }
	end, 1, 1),
	1
)
check(laserCasts == 0, `a dark beam doesn't cast ({laserCasts})`)
StadiumRig.render(rig, fanFrame(nudged), 1 / 60)
check(laserCasts == LIT, `a beam casts on its first lit frame ({laserCasts} of {LIT})`)
-- a hit within the step writes nothing
local _, before = laserEnd(KEY, 1)
local HIT_NEAR = HIT + laserValues.step / 2
laserHit = function(origin: any, dir: any): any
	return { Position = origin + dir.Unit * HIT_NEAR, Normal = dir.Unit, Distance = HIT_NEAR }
end
StadiumRig.render(rig, fanFrame(nudged), laserValues.refresh)
local _, after = laserEnd(KEY, 1)
check(vecNear(before, after), "a length that moved less than the step isn't written")

-- what stops a beam: the params each laser casts with, by the plan's Pylon of its row
laserHit = nil
local StadiumLaserStops = modules.StadiumLaserStops
local Family = SeoulShowPlan.Production.Names.Family
local function compound(pylon: number): any
	return section:FindFirstChild(
		StadiumRigNames.CompoundPrefix .. string.format(StadiumRigNames.CompoundDigits, pylon)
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
for _, row in SeoulShowPlan.Production.Fixtures do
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
for _, key in laserKeys do
	pylons[rowOf[key].Pylon] = key
end
for pylon, key in pylons do
	local set = {}
	for _, inst in StadiumLaserStops.paramsFor(rig.stops, key).FilterDescendantsInstances do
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
		local at = excluded(set, models[row.BindingKey])
		if isOwn then
			ownSpeaker = ownSpeaker and at
		else
			otherSpeaker = otherSpeaker and not at
		end
		ringsNoOwn = ringsNoOwn and (pylon ~= 0 or not at)
	end
	for _, row in others do
		restOfRig = restOfRig and excluded(set, models[row.BindingKey])
	end
	restOfRig = restOfRig and excluded(set, models[key])
end
check(pylons[0] ~= nil and pylons[1] ~= nil, "the lasers include ring and pylon ones")
check(ownCompound, "a laser's own compound doesn't stop its beam")
check(otherCompound, "another pylon's compound stops a beam")
check(ownSpeaker, "a laser's own pylon's speakers don't stop its beam")
check(otherSpeaker, "another pylon's speakers and the PA stop a beam")
check(ringsNoOwn, "a ring laser has no own speakers")
check(restOfRig, "the rig's other fixtures don't stop a beam")
-- a fixture or compound streaming builds the lists again
local leavingCompound = compound(1)
local beforeList = #StadiumLaserStops.paramsFor(rig.stops, pylons[1]).FilterDescendantsInstances
leavingCompound.Parent = nil
sectionRemoved:Fire(leavingCompound)
local gone = #StadiumLaserStops.paramsFor(rig.stops, pylons[1]).FilterDescendantsInstances
leavingCompound.Parent = section
sectionAdded:Fire(leavingCompound)
local back = #StadiumLaserStops.paramsFor(rig.stops, pylons[1]).FilterDescendantsInstances
check(gone == beforeList - 1 and back == beforeList, "a compound's streaming builds its laser's list again")

-- no plan: the whole rig and every compound excluded, warned once, no limit
Mock.clearWarnings()
local planless = StadiumLaserStops.new({
	root = rigModel,
	warn = function(_, message: string)
		record(message)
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
	planlessSet[rigModel] == true and allCompounds and planless.limit == nil and #Mock.warnings == 1,
	"with no plan the rig and every compound are excluded, there is no limit, warned once"
)

-- end height: every point stays on the built line, so never under the lower of the origin and the built end, at any x
local steady = true
for _, hitAt in { 2, 40, 500 } do
	laserHit = function(origin: any, dir: any): any
		if hitAt >= dir.Magnitude then
			return nil
		end
		return { Position = origin + dir.Unit * hitAt, Normal = dir.Unit, Distance = hitAt }
	end
	for _, x in { -1, -0.5, 0, 0.5, 1 } do
		StadiumRig.render(
			rig,
			fanFrame(function(): number
				return x
			end),
			1
		)
		for _, key in laserKeys do
			for k = 1, BEAMS do
				local o, now, built = laserEnd(key, k)
				steady = steady and now.Y >= math.min(o.Y, built.Y) - 1e-3
			end
		end
	end
end
laserHit = nil
check(steady, "no end lies under the lower of its origin and its built end, at any x")
StadiumRig.render(rig, fanFrame(), 1)

Mock.clearWarnings()
StadiumRig.render(
	rig,
	laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = ACCENT, valid = true }
	end, 1, 1),
	1 / 60
)
local centred = true
for _, key in laserKeys do
	local lens = models[key]:FindFirstChild(R.Lens)
	local origin = lens.CFrame * lens:FindFirstChild(R.Origin).Position
	local yaws = {}
	for k, b in laserBeams(key) do
		local now = lens.CFrame * b.Attachment1.Position - origin
		yaws[k] = math.atan2(-now.Z, now.X)
	end
	for k = 2, BEAMS do
		centred = centred and math.abs(yaws[k] - yaws[1]) < 1e-4
	end
end
check(centred, "with every ray at x 0 every beam ends at the fan's centre yaw")
check(#Mock.warnings == 1, `an accent ray warns once ({#Mock.warnings})`)

-- ---------------------------------------------------------------- streaming
local leaving = models[key1]
local group = leaving.Parent
removing:Fire(leaving)
leaving.Parent = nil
StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, 1 / 60)
check(select(1, StadiumRig.counts(rig)) == #manifest.fixtures - 1, "a head that leaves the rig is dropped")
-- a head streams back in as the server built it: its parts at their built frames
for _, d in leaving:GetDescendants() do
	if d:IsA("BasePart") then
		d.CFrame = builtCF[d]
	end
end
leaving.Parent = group
added:Fire(leaving)
StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, 1 / 60)
check(select(1, StadiumRig.counts(rig)) == #manifest.fixtures, "a head that comes back is bound again")

-- ---------------------------------------------------------------- rest
StadiumRig.render(rig, aimAll(1, 0, 1), 1)
StadiumRig.rest(rig)
local dark = true
for _, f in manifest.fixtures do
	local _, _, _, lens = headParts(f.bindingKey)
	dark = dark and spotOf(lens).Enabled == false and beamsOf(lens)[1].Enabled == false
end
local lasersBack = true
for _, key in laserKeys do
	for _, b in laserBeams(key) do
		lasersBack = lasersBack and b.Enabled == false and vecNear(b.Attachment1.Position, builtTargets[b.Attachment1])
	end
end
check(allAtBuilt(), "rest puts every part back where it was built")
check(dark, "rest darkens every head")
check(lasersBack, "rest darkens every laser and puts its ends back")
scope:clean()
check(live(added) == 0 and live(removing) == 0, "the scope disconnects the rig's signals")

-- ---------------------------------------------------------------- VenueRigSession
local players = Mock.new("Players")
players.Parent = Mock.game
local localPlayer = Mock.new("Player")
players.LocalPlayer = localPlayer
local runService = Mock.new("RunService")
runService.Parent = Mock.game
local render = signal()
runService.RenderStepped = render
-- the shared folder holding the stadium's plan module, which the session finds by its entry's Plan name
local replicated = Mock.new("ReplicatedStorage")
replicated.Parent = Mock.game
local skyFolder = Mock.new("Folder")
skyFolder.Name = SkyNames.Folder
skyFolder.Parent = replicated
local dryModule = Mock.new("ModuleScript")
dryModule.Name = SkyNames.Module.DryZone
dryModule.Parent = skyFolder
local shared = Mock.new("Folder")
shared.Name = PlaceNames.Shared
shared.Parent = replicated
local planModule = Mock.new("ModuleScript")
planModule.Name = Kit.ShowVenues.hanmadang.Plan
planModule.Parent = shared
local tagAdded, tagRemoved = signal(), signal()
local CS = Mock.CollectionService
rawset(CS, "GetTagged", function(_, tag: string)
	return tagged(Mock.game, tag)
end)
rawset(CS, "GetInstanceAddedSignal", function()
	return tagAdded
end)
rawset(CS, "GetInstanceRemovedSignal", function()
	return tagRemoved
end)
local music = tagged(section, Kit.Sound.PlacedTag)[1]
check(music ~= nil and music.ClassName == "AudioPlayer", "the stadium's placed music player is built")
local TRACK = "TestTrack"
music:SetAttribute(SoundNames.Attr.Track, TRACK)
music.TimePosition, music.TimeLength, music.PlaybackSpeed = 10, 200, 1

-- a fake venue session: records each step's input and gives one frame (every head at tilt 0, full)
local inputs: { any } = {}
local frame = aimAll(0, 0, 1)
local fakeSession: any = {
	step = function(input: any)
		table.insert(inputs, table.clone(input))
		return frame
	end,
	trackOf = function()
		return nil
	end,
}
local comfort = { flashMaxRate = 0, reduceMotion = false }
local stopped = 0
local handle: any = {
	session = fakeSession,
	stepper = VenueStep.new(fakeSession, {}, comfort),
	manifest = manifest,
	tracks = {},
	room = nil,
	comfort = comfort,
	stop = function()
		stopped += 1
	end,
}
local Session: any = {
	idle = function()
		return { scope = Scope.new(), release = function() end }
	end,
}
modules.RaveRigSession = Session
modules.RaveRigVenue = {}
modules.ClubRave = ClubRave
modules.ClubWarn = ClubWarn
modules.RaveShow = RaveShow
modules.VenueHeadLevels = VenueHeadLevels
modules.VenueBeams = VenueBeams
modules.StadiumHazePlan = StadiumHazePlan
modules["../DalbitShared/PlaceNames"] = PlaceNames
modules[planModule] = SeoulShowPlan
modules[dryModule] = DryZone
modules["../DalbitSky/SkyNames"] = SkyNames
modules.VenuePlans = Mock.load(plansSrc, "VenuePlans", modules)
modules.StadiumHaze = Mock.load(hazeSrc, "StadiumHaze", modules)
local HazeNames = modules.StadiumHaze.Names
local bus = RaveBuses.new()
local GLOW: number = assert(ClubRave.params(Kit.ClubLife.Client)).cones.Glow
-- whether every manifest head's bus level is level (nil: none on the bus)
local function busAt(level: number?): boolean
	for n = 1, #manifest.fixtures do
		if bus.heads[n] ~= level then
			return false
		end
	end
	return true
end
local VenueRigSession = Mock.load(sessionSrc, "VenueRigSession", modules)
local venue: any = table.clone(Kit.ShowVenues.hanmadang)
venue.Show, venue.Rave = Kit.ClubLife.Show, Kit.ClubLife.Rave
local B = venue.Beams
check(VenueBeams.hasCones(VenueBeams.of(venue, ClubWarn.new("stadium_render", record))), "hanmadang's Beams draw cones")

-- the floor the stubbed raycast hits: level, some way under the lowest lens; the casts' params recorded
local Vector3Mock = Mock.load("return Vector3", "Vector3", {})
local UP = Vector3Mock.new(0, 1, 0)
local lowest = math.huge
for _, f in manifest.fixtures do
	local _, _, _, lens = headParts(f.bindingKey)
	lowest = math.min(lowest, lens.CFrame.Position.Y)
end
local FLOOR_Y = lowest - 40
local casts: { any } = {}
rawset(Mock.workspace, "Raycast", function(_, origin: any, dir: any, params: any): any
	table.insert(casts, params)
	if dir.Y >= 0 then
		return nil
	end
	local t = (FLOOR_Y - origin.Y) / dir.Y
	if t < 0 or t > 1 then
		return nil
	end
	return { Position = origin + dir * t, Normal = UP, Distance = dir.Magnitude * t }
end)

Mock.clearWarnings()
local idle = VenueRigSession.start({
	rig = rigModel,
	venueId = venue.Id,
	venue = venue,
	show = nil,
	bus = bus,
	track = SoundNames.Attr.Track,
	warn = record,
})
check(idle.scope:size() == 0 and #Mock.warnings == 1, "no show handle is an idle session, warned")

localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
local s = VenueRigSession.start({
	rig = rigModel,
	venueId = venue.Id,
	venue = venue,
	show = handle,
	bus = bus,
	track = SoundNames.Attr.Track,
	warn = record,
})
check(VenueShows.of(venue.Id) == fakeSession, "the session is the venue's VenueShows entry")

-- the haze's emitters' rates, in cell order, and whether each is its cell's rate at a step
local H = venue.Haze
local cells = StadiumHazePlan.cells(SeoulShowPlan, H)
local hazeFolder = Mock.workspace:FindFirstChild(HazeNames.Folder)
local function hazeRates(): { number }
	local rates = {}
	if hazeFolder ~= nil then
		for _, box in hazeFolder:GetChildren() do
			local e = box:FindFirstChild(HazeNames.Emitter)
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
		if math.abs(rates[i] - StadiumHazePlan.density(H, step) * cell.area) > EPS then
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
check(hazeFolder ~= nil and hazeFolder.Parent == Mock.workspace, "the haze's folder is under workspace at start")
check(#cells > 0 and #hazeRates() == #cells, `the haze has one cell per plan cell ({#hazeRates()} of {#cells})`)
check(hazeAt(0), "the haze starts thin")
render:Fire(1)
local first = inputs[#inputs]
check(
	first ~= nil and first.trackKey == TRACK and first.songTime == 10 and first.duration == 200,
	"the input is the player's track, time and length"
)
check(first ~= nil and first.jumped == false, "the first frame is no jump")
check(
	comfort.reduceMotion == true and comfort.flashMaxRate == venue.Show.Flash.MaxRate,
	"the comfort record is the player's and the venue's"
)
check(spotOf(lens1).Enabled == true, "the session lights the heads from the session frame")
check(busAt(GLOW), "under reduce motion every head's BASELINE level on the bus is the cones' Glow")
music.TimePosition = 11
render:Fire(1)
check(inputs[#inputs].jumped == false, "a frame along the run is no jump")
music.TimePosition = 11 + 1 + 10 * venue.Rave.NominalBeat
render:Fire(1)
check(inputs[#inputs].jumped == true, "a seek is a jump")

Mock.clearWarnings()
tagRemoved:Fire(music)
local steps = #inputs
render:Fire(1 / 60)
render:Fire(1 / 60)
check(#inputs == steps, "no music steps no session")
check(spotOf(lens1).Enabled == false and allAtBuilt(), "no music rests the rig dark")
check(next(bus.heads) == nil, "no music clears the bus's heads")
check(#Mock.warnings == 1, `no music warns once ({#Mock.warnings})`)
tagAdded:Fire(music)
render:Fire(1)
check(#inputs == steps + 1 and spotOf(lens1).Enabled == true, "the music back, the rig runs again")
check(hazeAt(0), "the haze stays thin with no energy")

-- the haze thickens with the frame's energy and thins with no music
frame.energy = 1
local RISE_FRAMES = 3
local rising, lastTotal = true, hazeTotal()
for _ = 1, RISE_FRAMES do
	render:Fire(1)
	local total = hazeTotal()
	rising = rising and total > lastTotal
	lastTotal = total
end
check(rising, `the haze's rates rise frame by frame at an energy of 1 ({lastTotal})`)
-- time constants of the haze's Fade a no-music frame lasts: the level within e^-SETTLE of thin, under half a step
local SETTLE = 10
tagRemoved:Fire(music)
render:Fire(SETTLE * H.Fade)
check(hazeAt(0), "with no music the haze falls back to thin")
tagAdded:Fire(music)

-- ---------------------------------------------------------------- the drawn cones (the session's)
local conesFolder = Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
local P = StadiumRigNames.Patch
-- a head's carrier (by its model's name), its lens's core beam start in the world and its beam's world direction
local function carrierOf(key: string): any
	return if conesFolder ~= nil then conesFolder:FindFirstChild(key) else nil
end
-- a head's built core beam: the narrower of its lens's two
local function coreOf(key: string): any
	local _, _, _, lens = headParts(key)
	local beams = beamsOf(lens)
	return if beams[1].Width0 <= beams[2].Width0 then beams[1] else beams[2]
end
local function axisOf(key: string): (any, any)
	local _, _, _, lens = headParts(key)
	local core = coreOf(key)
	local from = lens.CFrame * core.Attachment0.Position
	return from, (lens.CFrame * core.Attachment1.Position - from).Unit
end
-- the far ring's middle in the world: the mean of the carrier's far attachments (each ribbon's Attachment1)
local function farMiddle(carrier: any): any
	local sum, n = Vector3Mock.new(0, 0, 0), 0
	for _, c in carrier:GetChildren() do
		if c.ClassName == "Beam" then
			sum += carrier.CFrame * c.Attachment1.Position
			n += 1
		end
	end
	return sum / n
end
local function allHeads(fn: (f: ShowTypes.Fixture, carrier: any) -> boolean): boolean
	local ok = true
	for _, f in manifest.fixtures do
		local carrier = carrierOf(f.bindingKey)
		ok = ok and carrier ~= nil and fn(f, carrier)
	end
	return ok
end

frame = aimAll(0, 0, 1)
render:Fire(1)
check(conesFolder ~= nil and conesFolder.Parent == Mock.workspace, "the cones' folder is under workspace")
local shaped = allHeads(function(_, carrier: any): boolean
	local beams, atts = 0, 0
	for _, c in carrier:GetChildren() do
		beams += if c.ClassName == "Beam" then 1 else 0
		atts += if c.ClassName == "Attachment" then 1 else 0
	end
	return beams == B.ConeBeams
		and atts == 2 * B.ConeBeams
		and not carrier:IsDescendantOf(rigModel)
		and carrier:FindFirstChild(P.Core) ~= nil
		and carrier:FindFirstChild(P.Halo) ~= nil
end)
check(shaped, `every bound head has its carrier with {B.ConeBeams} ribbons and its patch, outside the rig`)
local litCones, builtOff, angled = true, true, true
for _, f in manifest.fixtures do
	local _, _, _, lens = headParts(f.bindingKey)
	local spot, beams = spotOf(lens), beamsOf(lens)
	builtOff = builtOff and spot.Enabled == true and beams[1].Enabled == false and beams[2].Enabled == false
	angled = angled and spot.Angle == B.HeadAngle
	local carrier = carrierOf(f.bindingKey)
	for _, c in if carrier ~= nil then carrier:GetChildren() else {} do
		if c.ClassName == "Beam" then
			litCones = litCones
				and c.Enabled == true
				and c.FaceCamera == false
				and math.abs(c.Transparency.Keypoints - B.ConeT) < EPS
		end
	end
end
check(litCones, "every ribbon is lit at the Beams' ConeT, FaceCamera off")
check(builtOff, "the built core and glow beams stay off while the head is lit")
check(angled, "every SpotLight's Angle is the Beams' HeadAngle")
local excludes = casts[1] ~= nil and casts[1].FilterDescendantsInstances or {}
check(
	#casts > 0 and table.find(excludes, rigModel) ~= nil and table.find(excludes, conesFolder) ~= nil,
	"the cones' raycast excludes the rig and the cones' folder"
)

-- full tilt: the axis above level hits nothing
local tiltMax = (manifest.fixtures[1].limits :: ShowTypes.Limits).tiltMax
frame = aimAll(nil, tiltMax, 1)
render:Fire(1)
render:Fire(1)
local reachOk = allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
	local from = axisOf(f.bindingKey)
	return math.abs((farMiddle(carrier) - from).Magnitude - B.ConeReach) <= B.ConeStep
		and carrier:FindFirstChild(P.Core).Transparency == 1
		and carrier:FindFirstChild(P.Halo).Transparency == 1
end)
check(reachOk, "at full tilt with no hit the cone is ConeReach long and the patch hidden")

-- at rest (straight down) over the floor
frame = aimAll(REST.pan, REST.tilt, 1)
render:Fire(1)
render:Fire(1)
local lifted = B.PatchLift + B.PatchThick * 3 / 2
local floorOk, patchOk, sizeOk = true, true, true
allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
	local from, dir = axisOf(f.bindingKey)
	local t = (FLOOR_Y - from.Y) / dir.Y
	local hit = from + dir * t
	floorOk = floorOk and (farMiddle(carrier) - hit).Magnitude <= B.ConeStep
	local core, halo = carrier:FindFirstChild(P.Core), carrier:FindFirstChild(P.Halo)
	patchOk = patchOk
		and (core.CFrame.Position - (hit + UP * lifted)).Magnitude < 1e-4
		and math.abs(core.Transparency - ConeShape.transparency(B.PatchT, 1)) < EPS
		and math.abs(halo.Transparency - ConeShape.transparency(B.PatchHaloT, 1)) < EPS
	local r1 = ConeShape.farRadius(coreOf(f.bindingKey).Width0 / 2, B.HeadAngle, t)
	sizeOk = sizeOk
		and math.abs(core.Size.X - 2 * r1) <= B.ConeStep
		and math.abs(core.Size.Z - 2 * r1) <= B.ConeStep
		and math.abs(halo.Size.Z - 2 * r1 * B.PatchHaloScale) <= B.ConeStep * B.PatchHaloScale
		and core.Size.Y == B.PatchThick
	return true
end)
check(floorOk, "a head at rest gets a cone whose far end reaches the floor's hit (within ConeStep)")
check(patchOk, "its patch lies at the hit, lifted, at the Beams' PatchT and PatchHaloT")
check(sizeOk, "the patch's core is the cone's far radius across (unstretched straight down), the halo PatchHaloScale")

-- leaning, then panned: the patch follows the axis's hit
local LEAN = 0.4
local function patchesOnAxis(): (boolean, { [string]: any })
	local at: { [string]: any } = {}
	local ok = allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
		local from, dir = axisOf(f.bindingKey)
		local hit = from + dir * ((FLOOR_Y - from.Y) / dir.Y)
		local core = carrier:FindFirstChild(P.Core)
		at[f.bindingKey] = core.CFrame.Position
		return (core.CFrame.Position - (hit + UP * lifted)).Magnitude < 1e-4 and core.Size.X > core.Size.Z
	end)
	return ok, at
end
frame = aimAll(0, REST.tilt + LEAN, 1)
render:Fire(1)
render:Fire(1)
local leanOk, leanAt = patchesOnAxis()
frame = aimAll(0.5, REST.tilt + LEAN, 1)
render:Fire(1)
render:Fire(1)
local panOk, panAt = patchesOnAxis()
local followed = true
for key, p in leanAt do
	followed = followed and (panAt[key] - p).Magnitude > 1
end
check(leanOk and panOk, "a leaning head's patch lies on its axis's hit, stretched along its lean")
check(followed, "the patch follows the head as it pans")

-- a dark frame
frame = { heads = {}, headCount = 0, room = nil, row = nil } :: any
render:Fire(1)
local darkOk = allHeads(function(_, carrier: any): boolean
	for _, c in carrier:GetChildren() do
		if c.ClassName == "Beam" and c.Enabled then
			return false
		end
	end
	return carrier:FindFirstChild(P.Core).Transparency == 1 and carrier:FindFirstChild(P.Halo).Transparency == 1
end)
check(darkOk, "a dark frame turns every ribbon off and hides every patch")

-- the lasers through the session: the Beams' width scale, brightness and emission
frame = laserFrame(function(k: number): RoomTypes.LaserRay
	return { x = restX(k), y = 0.5, intensity = 1, role = BASE, valid = true }
end, 1, 1)
render:Fire(1)
local wide, brightest = true, true
local room = Kit.ClubLife.Show.RoomClub
for _, key in laserKeys do
	for _, b in laserBeams(key) do
		wide = wide and math.abs(b.Width0 - builtWidth[b] * room.LaserWidth * B.LaserWidth) < EPS
		brightest = brightest and b.Brightness == B.LaserBrightness and b.LightEmission == B.LaserEmission
	end
end
check(wide, `the lasers draw at {B.LaserWidth} times today's width`)
check(brightest, `the lasers' Brightness is {B.LaserBrightness} and LightEmission {B.LaserEmission}`)

local carriers = if conesFolder ~= nil then conesFolder:GetChildren() else {}
local hazeBoxes = if hazeFolder ~= nil then hazeFolder:GetChildren() else {}
s.scope:clean()
s.release()
check(
	hazeFolder ~= nil
		and hazeFolder.Parent == nil
		and Mock.workspace:FindFirstChild(HazeNames.Folder) == nil
		and #hazeBoxes == #cells,
	"stop destroys the haze's folder and its cells"
)
local gone = conesFolder ~= nil and conesFolder.Parent == nil and #carriers == #manifest.fixtures
for _, c in carriers do
	gone = gone and c.Parent == nil and table.find(lastMoved, c) == nil
end
check(gone, "stop destroys every cone and the folder, and moves none of them")
check(live(render) == 0 and live(tagAdded) == 0 and live(tagRemoved) == 0, "stop disconnects the frame and the tags")
check(live(added) == 0 and live(removing) == 0, "stop disconnects the rig's signals")
check(VenueShows.of(venue.Id) == nil and stopped == 1, "stop clears the VenueShows entry and stops the warm-up")
check(allAtBuilt() and spotOf(lens1).Enabled == false, "stop rests the rig as built")
check(next(bus.heads) == nil and next(bus.headWhite) == nil, "stop clears the bus's heads")

if failures > 0 then
	error(`{failures} check(s) failed`)
end
print("DONE ALL PASS")
