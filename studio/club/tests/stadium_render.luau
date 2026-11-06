--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/club/client/VenueRigSession.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the renderer for a show rig with no ClubRig script (brief 42 answers 143 and 144): StadiumRig, its
-- StadiumHeads and LaserFan, and VenueRigSession (the forward over RigStadium and RigStadiumSetup), on the REAL stadium rig. SeoulProduction.build builds SeoulPlan's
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
--     beams on and off with the intent's intensity, at Kit.Light.ClubHead's Brightness times the level, in
--     VenueColours' colour for it (the wash, and white on a hit; the lens and the Display too, at LED_DIM * (1 - level), their
--     built Color back when dark, both as built at rest, a mid-show bind keeping that), the SpotLight's
--     angle from beamWidth (its built one without), every part moved in one BulkMoveTo a frame;
--   lasers: each beam on or off with its ray, its transparency, brightness and widths from the ray and the frame; on the
--     real Kit's scan, at x 0 every class pans at the bowl's centre, x and y move yaw and pitch through the class's
--     window, with no hit its end on that line at the reach but for the head clip and the streaming limit (BeamLimit),
--     whose rules hold at the new angles (a pylon lens's rising beam at ZMax over the roof, a ring lens above ZMax at the
--     radius, a floor never reached); a stubbed hit shortens a beam to the hit, at a moved aim too; another pylon's
--     compound and speaker stop a beam, its own don't, at an inward aim too; a ring laser has no own; the rig's steel is on
--     no list, so on a stub ray that honours the list over the real built parts a pylon laser's and a ring laser's beams end
--     on a ring, a ring laser's own ring beyond its lens stops it, and its own lens, which its origin stands in, doesn't; on the
--     real Kit a look's rest aims every class below level, a Down laser's top doesn't stop on a ring and a pylon laser's clears them; a still beam
--     doesn't recast or write before the refresh, a moved one does, a y alone too, a dark one doesn't and a relit one
--     does; at full down tilt no point of any beam goes under LaserMinZ, with or without a hit past it; over the x and y
--     measured no point stands in a pylon landing's head height, the beam's own pylon's included; an accent ray takes the accent where the level's lasers
--     take it, white otherwise, warning nothing, each colour's ColorSequence made once and rest clearing the colour memo;
--   a special moment's intents (StadiumMoments): they take the head in place of the frame's, a staff cue (dark or not) wins
--     over them, and each pan turns the head the short way;
--   streaming: a head that leaves the rig is dropped and one that comes back is bound again;
--   rest: every part back where built, every light and beam off, every laser end at its built place;
--   a BASELINE frame's lasers (StadiumBaseLasers over StadiumRig, then the session): at Rave they light with their aims moving
--     frame to frame, rays ClubRave's with even units mirrored and the heads' State left alone, easing up from dark and
--     down to it, faster when the room's frames wait; at Club dark but for a burst, there the club sweep's sums; dark at once with no state
--     (reduce motion) and under a dark cue, whose sweep's frames win over them; a level whose fixtures leave the accent off
--     the lasers keeps them lit, white; the venue's Lasers family off gives none; no projectors warns once;
--   VenueRigSession over a fake show handle: the frame's input from the stadium's placed music player (track,
--     TimePosition, TimeLength, a seek as a jump at the venue's Rave.NominalBeat), the comfort record from the player's
--     reduce motion and the venue's Show.Flash.MaxRate, the heads lit; the heads' BASELINE levels on the venue's bus
--     (VenueHeadLevels: every head at the cones' Glow under reduce motion); the VenueShows entry set and cleared; no
--     music rests the rig dark and clears the bus's heads and wash, with one warning; stop disconnects everything, rests
--     the rig and clears the bus's heads and wash; no show handle is idle, warned;
--   a beam's lists hold a joining player's character, a respawned one and a body folder as each arrives;
--   the session's colours, Kit's by RoomSettings.Accents: heads, cones and patches follow frame.accent whatever an intent's colour
--     or the bus's white says, go white with a lit impact_white ray in the frame and only then, an accent ray takes the accent and a base ray white, and an ambient wash sample at the
--     venue's floor gives exactly Kit's blue (off under reduce motion);
--   the overhead lamps' cap (StadiumHeadCap, brief 46 item 63), on a stub frame with every head lit and the session's real
--     Beams: the ring heads shown stay at the cap and the pylon heads all stay lit; a held cue writes nothing, a dark cue holds
--     all dark and the frame after takes the cap's places at once; a flash adds none; a selection's step fades with no pop;
--   the drawn cones (brief 44, StadiumCones over the session with hanmadang's Beams, every cone value set): every bound
--     head has its carrier with N ribbons (the Beams' ConeBeams) and 2N attachments in the client cones folder outside
--     the rig, each ribbon's Brightness the Beams' ConeBrightness, the built core and glow beams off while lit, the
--     SpotLight off while lit and its Angle the Beams' HeadAngle whatever an intent's beamWidth says; the raycast excludes the rig, that folder, every character and the NPC
--     body folders, so a character under the axis isn't its hit plane; over a stubbed floor at
--     the plan's a head at rest gets a cone whose far end reaches the hit (within ConeStep) and a pool of one Beam quad of the
--     venue's image (a stub here) at the hit, lifted, sized from the cone, unlit and additive, its uniform Transparency PatchT
--     at the level, one quad a head and no more; at
--     full tilt, aimed above level with no hit, the cone is ConeReach long and the pool hidden; aimed down with no hit it
--     stops PatchLift over the plan's floor, pool hidden; at rest, 45 degrees and full down every far corner of every
--     ribbon is on or above the surface, PatchLift over the floor or on a raised hit, with a leaning head's high
--     ribbons past its axis's hit and its low ones short of it; a leaning head's pool follows it as it pans, on its
--     axis's hit, an ellipse along its lean; a stubbed vertical hit hides the pool and doesn't move it, the ribbons still
--     stop on its plane, and a following floor hit shows it again; with no Plan a venue warns once and draws no cones; a
--     dark frame turns the ribbons off and hides the pools, and under reduce motion the quad follows the same level (level 0
--     hides it); the quad is written only on a level or colour step or a moved size; a venue with no PatchImage warns once
--     and draws its ribbons with no pool; the lasers draw at the Beams' LaserWidth times today's width, the
--     Beams' LaserBrightness and LaserEmission; stop destroys every cone, its pool, the folder, and moves none of them;
--   the bowl's haze (brief 44, StadiumHaze over the session with hanmadang's Haze and its Plan module found in the shared
--     folder): at start its folder is under workspace with one cell per StadiumHazePlan cell, each emitter at the thin
--     rate; it stays thin with no energy, its rates rise frame by frame at an energy of 1, fall back to thin with no
--     music, and stop destroys the folder; the rig's Swell (the DANCE disc's breath) is a level in 0..1 at an energy of 1, unset with
--     no music and at stop. The LED strips' and bars' checks are listed below the run line.
-- The live path also needs Kit's switch-on (hanmadang's Show.Heads and Rave), a separate commit: the session's venue
-- here is hanmadang's entry with ECLIPSE's Show and Rave, as answer 143 switches it on.
-- It also checks:
--   the DJ front lights (StadiumDjLights over a stub counter): the light's name is a Kit.Light key; absent warns once and
--     writes nothing; bound, each frame's Brightness and Color are DjBrightness times ClubRave.dj's level, the accent while
--     it takes it, else white, as ClubRave.dj moves; a frame with no level or a cleared bus, a light leaving, and the
--     scope's clean each put it back as built;
--   the LED strips and bars (StadiumStrips, StepTint and ClubRigLed over the session, its fixtures SeoulRoom's): the part
--     attributes' names are SeoulNames'; a stubbed frame's arch moves every strip's and bar's Transparency by its level and
--     gives every part the frame's accent, whatever the arch's shares, an accent change repaints, an unchanged step writes no
--     Color, the room's strobe strength shows Kit's white for its frame (a reveal too) and no room shows the built colour; a BASELINE frame runs
--     the wall's own pattern in the accent; reduce motion holds every part at LedPeak in the accent; a tagged model outside the rig and a tagged part alone are taken, another venue's aren't, with a
--     rig that holds no run; a part or a whole run streaming out goes back as built and is rebound when it returns; bad
--     attributes and a fixture with no part warn once; no music, and stop, restore Transparency and Color; LedWalls
--     off leaves every part as built;
--   the room's fields on the venue's bus (RoomBus through the session): a frame's bus.led holds the arch's levels, its
--     bus.wash its wash and its bus.strobe its strength, under reduce motion all nil whatever the heads' level, at any
--     other level and with no levels at all written, nil with no room, no music and at stop; bus.vip stays nil, and neither
--     RoomLed nor RoomVip warns of the Glass, Leak and Vip the stadium lacks;
--   the rings' underside lines (the real Frame's RingLines chunk, every Neon part of the Frame not in Columns, on the
--     nearest side strip's sample by UndersideMap): the chunk names are the generator's; a frame's level and share move
--     and tint them with that strip, all of allLit's checks above and below hold for them; the chunk or one line streaming
--     out and back goes back as built and is rebound; the column-corner strips never change; on a small stand-in rig, a
--     Frame arriving late, a line arriving before any strip, a nearer strip moving it and a strip leaving keeping it; no
--     line warns once;
--   UndersideMap alone: the nearest strip, an order of arrival changing nothing, a strip back again ignored, a line gone;
--   the platform reveals (the real Stadium section's rows, its Reveal models streaming as the section's children): named by
--     SeoulRoom.keys, every part moves, tints and restores with the strips above, and a model streaming out and back goes
--     back as built and is rebound; the strips' level is the frame's energy over its peak, so a low energy passes the knee;
--   the drum washes and haze cabinets (StadiumFixtures over the session): built off; a frame with a row lights every wash in
--     the frame's wash colour at its breath and runs every cabinet at the frame's energy in the toned accent; BASELINE and
--     reduce motion hold the washes at the floor, reduce motion the cabinets at Base; a wash or cabinet streaming out goes
--     back as built and is rebound; no music, and stop, restore every value; each sensor's and monitor's lens (the Sensors
--     model beside the rig) takes the wash colour at the level with no floor, steady under reduce motion, dim under a dark cue
--     and with no music, as built on release, and one streaming out goes back and is rebound;
--   the staff's LIGHTS cues (a stubbed StadiumLightsCues; their decisions studio/club/tests/show/stadium_lights.luau): render's
--     over.dark holds every head and laser beam dark with the head moving on, over.lasers replace the room's; a dark
--     cue leaves the washes and cabinets as built, a strips cue holds every strip, bar and reveal full or dark, and each comes
--     back on the next frame; no music clears the cue and stop stops it; through a whole STROBE BURST on the real rules, over a
--     frame whose heads and lasers pulse, no head, cone, laser, wash or cabinet changes (the same frames do without the cue)
--     and the strips' flashes a second stay at or under the venue's Show.Flash.MaxRate;
--   the bars' strobe lights (StadiumStrobes over the session): every bar's lens has one SurfaceLight, Kit.Light.ClubStrobe's,
--     built off; on while bus.strobe is true, off on false and on nil (reduce motion, BASELINE, the Strobes switch off);
--     written only on a change; a staff dark cue holds them off, STROBE BURST follows its lit and stays off under reduce
--     motion, LASER SWEEP leaves the bus's; a light streaming out goes off, one streaming in mid-flash takes the flash, its
--     lens arriving first or itself; off with no music and on release; no light bound warns once;
--   the forced scene: the rig's attribute (the venue's Show.ForceScene) reaches the frame's input as a SceneId, a bad
--     value warns once and plays the plan, and clearing it returns to the plan.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc, prodSrc, soundSrc, headsSrc, fanSrc, rigSrc, sessionSrc, pySrc, conesSrc, hazeSrc, plansSrc, limitSrc, stopsSrc, compoundsSrc, castSrc, systemSrc, framePySrc, stripsSrc, ledSrc, watchSrc, fixturesSrc, djLightSrc, djLightsSrc, strobesSrc, rigSetupSrc, rigStadiumSrc =
	...
assert(rigStadiumSrc ~= nil, "pass the sources the header lists")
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
local RoomSettings = require("../client/RoomSettings")
local VenueColours = require("../client/VenueColours")
local VenueAt = require("../client/VenueAt")
local VenueHeadLevels = require("../client/VenueHeadLevels")
local VenueBeams = require("../client/VenueBeams")
local LaserScan = require("../client/LaserScan")
local RoomBus = require("../client/RoomBus")
local RigFamilies = require("../client/RigFamilies")
local RoomLed = require("../client/RoomLed")
local SeoulRoom = require("../client/SeoulRoom")
local EclipseShow = require("../client/EclipseShow")
local VenueLevel = require("../client/VenueLevel")
local ClubNames = require("../client/ClubNames")
local StepTint = require("../client/StepTint")
local UndersideMap = require("../client/UndersideMap")
local RoomNames = require("../client/Show/RoomNames")
local ShowNames = require("../client/Show/ShowNames")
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
	string.match(pySrc, '\nSENSORS_MODEL = "(%w+)"') == StadiumRigNames.SensorsModel,
	"SENSORS_MODEL is StadiumRigNames.SensorsModel"
)
check(
	string.match(pySrc, '[ ,]DISPLAY="(%w+)"') == StadiumRigNames.Display,
	"the Display part is StadiumRigNames.Display"
)
check(
	string.match(compoundsSrc, '\nCOMPOUND_NAME = "([^"]+)"')
		== StadiumRigNames.CompoundPrefix .. StadiumRigNames.CompoundDigits,
	"COMPOUND_NAME is StadiumRigNames' CompoundPrefix and CompoundDigits"
)
check(
	string.match(framePySrc, '\nPLACEMENT = "(%w+)"') == StadiumRigNames.FrameModel,
	"the frame's PLACEMENT is StadiumRigNames.FrameModel"
)
check(
	string.match(framePySrc, '\nCHUNK_RING_LINES = "(%w+)"') == StadiumRigNames.RingLinesChunk,
	"the generator's CHUNK_RING_LINES is StadiumRigNames.RingLinesChunk"
)
check(
	string.match(framePySrc, '\nCHUNK_SEP = "([^"]+)"') == StadiumRigNames.ChunkSep,
	"the generator's CHUNK_SEP is StadiumRigNames.ChunkSep"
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

-- the root holding the two sections the session reads: Production (the rig) and Stadium (the reveals)
local seoulRoot = Mock.new("Model")
seoulRoot.Parent = Mock.workspace
local section = Mock.new("Model")
section.Name = SeoulNames.Models.Production
section.Parent = seoulRoot
local built, buildErr = pcall(SeoulProduction.build, section, SeoulPlan, kit)
check(built, "the real Production builds (" .. tostring(buildErr) .. ")")
local stadiumSection = Mock.new("Model")
stadiumSection.Name = SeoulNames.Models.Stadium
stadiumSection.Parent = seoulRoot
local stadiumBuilt, stadiumErr = pcall(SeoulRows.build, stadiumSection, SeoulPlan.Stadium, SeoulPlan, kit)
check(stadiumBuilt, "the real Stadium rows build (" .. tostring(stadiumErr) .. ")")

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

-- the Players service and the workspace's signals, which the rig's watch connects; playerList is GetPlayers' answer
local players = Mock.new("Players")
players.Parent = Mock.game
local localPlayer = Mock.new("Player")
players.LocalPlayer = localPlayer
local playerList: { any } = {}
rawset(players, "GetPlayers", function(): { any }
	return playerList
end)
local playerAdded, workspaceAdded = signal(), signal()
players.PlayerAdded = playerAdded
Mock.workspace.ChildAdded = workspaceAdded
local added, removing = signal(), signal()
rigModel.DescendantAdded, rigModel.DescendantRemoving = added, removing
local stadiumAdded, stadiumRemoved = signal(), signal()
stadiumSection.ChildAdded, stadiumSection.ChildRemoved = stadiumAdded, stadiumRemoved
stadiumSection.DescendantAdded, stadiumSection.DescendantRemoving = signal(), signal()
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
	StadiumHeadCap = require("../client/StadiumHeadCap"),
	StadiumRigNames = StadiumRigNames,
	VenueShow = VenueShow,
	VenueShows = VenueShows,
	VenueStep = VenueStep,
	VenueColours = VenueColours,
	StadiumMoments = require("../client/StadiumMoments"),
	["Show/Aim"] = require("../client/Show/Aim"),
	["Show/ShowTypes"] = ShowTypes,
	["Show/RoomNames"] = RoomNames,
	["Show/RoomTypes"] = RoomTypes,
	["../DalbitShared/BuildNames"] = BuildNames,
	["../DalbitShared/Scope"] = Scope,
	["../DalbitShared/Kit"] = Kit,
}
modules.StadiumHeads = Mock.load(headsSrc, "StadiumHeads", modules)
modules.BeamCast = Mock.load(castSrc, "BeamCast", modules)
modules.StadiumCones = Mock.load(conesSrc, "StadiumCones", modules)
modules.BeamLimit = Mock.load(limitSrc, "BeamLimit", modules)
modules.LaserSystem = Mock.load(systemSrc, "LaserSystem", modules)
modules.LaserScan = LaserScan
modules.LaserFan = Mock.load(fanSrc, "LaserFan", modules)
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
	steps = STEPS,
	dim = Kit.Detail.LED_DIM,
}
local realBeams = VenueBeams.of(
	Kit.ShowVenues.hanmadang,
	ClubWarn.new("stadium_render", function(message: string)
		error(message)
	end)
)
local scanClasses = VenueBeams.laserScan(realBeams)
assert(scanClasses ~= nil, "the real Kit's stadium entry sets every scan field")
local laserReach = realBeams.laserReach
assert(laserReach ~= nil, "the real Kit's stadium entry sets LaserReach")
local laserValues = {
	laserT = Kit.ClubLife.Show.RoomClub.LaserT,
	brightness = Kit.ClubLife.Show.RoomClub.LaserBrightness,
	width = Kit.ClubLife.Show.RoomClub.LaserWidth,
	steps = STEPS,
	dim = Kit.Detail.LED_DIM,
	refresh = 0.25,
	step = 0.1,
	scan = scanClasses,
	reach = laserReach,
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
-- the rig's colours, Kit's, by RoomSettings.Accents' pairing as the session's; the bus's head whites by manifest index
local function vecOf(c: any): ShowTypes.Vec3
	return { x = c.R, y = c.G, z = c.B }
end
local ACCENT_A: RoomTypes.RoomAccent = RoomNames.Accent.AccentA :: RoomTypes.RoomAccent
local ACCENT_B: RoomTypes.RoomAccent = RoomNames.Accent.AccentB :: RoomTypes.RoomAccent
local WHITE, BLUE = vecOf(Kit.LightColorLed), vecOf(Kit.LightColorBlue)
local VIOLET, RED = vecOf(Kit.LightColorUv), vecOf(Kit.ClubLife.Rave.RedLight)
check(RoomSettings.Accents[ClubRave.VIOLET] == ACCENT_A, "RoomSettings.Accents pairs violet with accent A")
check(RoomSettings.Accents[ClubRave.RED] == ACCENT_B, "RoomSettings.Accents pairs red with accent B")
local colours = VenueColours.new({
	white = WHITE,
	blue = BLUE,
	accents = { [ACCENT_A] = VIOLET, [ACCENT_B] = RED },
}, RaveBuses.new().ROLE, record)
-- whether a Color3 shows the colour, in the level's steps per channel as a head's light writes it
local function shows(c: any, v: ShowTypes.Vec3): boolean
	return math.abs(c.R - FixturePose.level(v.x, STEPS)) < EPS
		and math.abs(c.G - FixturePose.level(v.y, STEPS)) < EPS
		and math.abs(c.B - FixturePose.level(v.z, STEPS)) < EPS
end
-- a coloured intent, any but white: the head takes the wash
local COLOURED: ShowTypes.Vec3 = { x = 0, y = 0, z = 1 }
local INTENT_WHITE: ShowTypes.Vec3 = { x = 1, y = 1, z = 1 }
Mock.clearWarnings()
local CROWD_ROOT = Kit.ShowVenues.hanmadang.Names.Crowd
local rig = StadiumRig.new(rigModel, {
	manifest = manifest,
	heads = headValues,
	lasers = laserValues,
	plan = SeoulShowPlan,
	dryZone = DryZone,
	bodies = { CROWD_ROOT },
	warn = record,
})
local scope = Scope.new()
StadiumRig.watch(rig, scope)
check(live(added) == 1 and live(removing) == 1, "watch connects the rig's DescendantAdded and DescendantRemoving")
check(live(sectionAdded) == 1 and live(sectionRemoved) == 1, "watch connects the section's ChildAdded and ChildRemoved")

-- every fixture model by name, and every part's built frame
local models: { [string]: any } = {}
local builtCF: { [any]: any } = {}
-- each part's Transparency and Color as built, before any frame writes them
local builtLook: { [any]: { t: number, c: any } } = {}
for _, d in rigModel:GetDescendants() do
	if d.ClassName == "Model" and d:GetAttribute(A.Family) ~= nil then
		models[d.Name] = d
	end
	if d:IsA("BasePart") then
		builtCF[d] = d.CFrame
		builtLook[d] = { t = d.Transparency, c = d.Color }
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
	return { heads = intents, headCount = #intents, room = nil, row = nil, accent = ACCENT_A, energy = 0 } :: any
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
StadiumRig.render(rig, aimAll(REST.pan, REST.tilt, 0), colours, 1 / 60)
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
StadiumRig.render(rig, aimAll(0, 0, 1), colours, 1)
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

StadiumRig.render(rig, aimAll(0.5, 0, 1), colours, 1)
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
StadiumRig.render(rig, aimAll(3, 0, 1), colours, 1 / 60)
check(math.abs(panAngle() - before) <= lim.panVelocity / 60 + 1e-6, "the slew moves at most the manifest's velocity")

StadiumRig.render(
	rig,
	aimAll(nil, REST.tilt, 0.5, { color = { x = 0, y = 0, z = 1 }, beamWidth = math.rad(30) }),
	colours,
	1
)
local down = true
for _, f in manifest.fixtures do
	local _, _, _, lens = headParts(f.bindingKey)
	local d = lens.CFrame.RightVector
	down = down and math.abs(d.X) < 1e-4 and math.abs(d.Y + 1) < 1e-4 and math.abs(d.Z) < 1e-4
end
local spot1 = spotOf(lens1)
check(down, "tilt back to the rest points every beam straight down")
check(math.abs(spot1.Brightness - Kit.Light.ClubHead.Brightness * 0.5) < EPS, "the Brightness follows the level")
check(math.abs(spot1.Angle - 30) < EPS, "the SpotLight's angle comes from beamWidth")
StadiumRig.render(rig, aimAll(nil, REST.tilt, 0.5), colours, 1 / 60)
check(builtAngle ~= nil and spot1.Angle == builtAngle, "an intent with no beamWidth gives the built angle back")

StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, colours, 1 / 60)
check(
	spotOf(lens1).Enabled == false and beamsOf(lens1)[2].Enabled == false,
	"a frame with no intents darkens the heads"
)

-- ---------------------------------------------------------------- a special moment's intents (StadiumMoments)
do
	local function closeTo(a: number, b: number): boolean
		return math.abs(a - b) < 1e-3
	end
	local session, sessionAngle = aimAll(0.5, 0, 1), 0
	local moment, momentAngle = aimAll(1.5, 0, 0.5).heads, 0
	StadiumRig.render(rig, session, colours, 1)
	sessionAngle = panAngle()
	StadiumRig.render(rig, aimAll(1.5, 0, 1), colours, 1)
	momentAngle = panAngle()
	StadiumRig.render(rig, session, colours, 1, nil, nil, moment)
	check(closeTo(panAngle(), momentAngle), "a moment's intents take the head in place of the frame's")
	check(
		math.abs(spotOf(lens1).Brightness - Kit.Light.ClubHead.Brightness * 0.5) < EPS,
		"a moment's level shows in place of the frame's"
	)
	StadiumRig.render(rig, session, colours, 1, { dark = true }, nil, moment)
	check(closeTo(panAngle(), sessionAngle), "a dark staff cue wins over a moment: the head moves on with the frame")
	check(spotOf(lens1).Enabled == false, "a dark staff cue wins over a moment: the head is dark")
	StadiumRig.render(rig, session, colours, 1, nil, nil, moment)
	StadiumRig.render(rig, session, colours, 1, { dark = false }, nil, moment)
	check(closeTo(panAngle(), sessionAngle), "a staff cue that isn't dark wins over a moment too")
	StadiumRig.render(rig, aimAll(3, 0, 1), colours, 1)
	local at = panAngle()
	StadiumRig.render(rig, session, colours, 1 / 60, nil, nil, aimAll(-3, 0, 1).heads)
	check(
		math.abs(math.atan2(math.sin(panAngle() - at), math.cos(panAngle() - at))) <= lim.panVelocity / 60 + 1e-3
			and panAngle() ~= at,
		"a moment's pan turns the head the short way across the half turn"
	)
	StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, colours, 1 / 60)
end

-- the lens and the Display go with the head: each head's level and tint, dim and built Color when dark, built at rest
do
	local D = Kit.Detail
	local display1 = models[key1]:FindFirstChild(StadiumRigNames.Display)
	check(display1 ~= nil and display1:IsA("BasePart"), "the head's Display is a part of its model")
	local displays, allDim = 0, true
	for _, f in manifest.fixtures do
		local _, _, _, lens = headParts(f.bindingKey)
		local display = models[f.bindingKey]:FindFirstChild(StadiumRigNames.Display)
		displays += if display ~= nil then 1 else 0
		allDim = allDim
			and display ~= nil
			and math.abs(lens.Transparency - D.LED_DIM) < EPS
			and math.abs(display.Transparency - D.LED_DIM) < EPS
	end
	check(displays == #manifest.fixtures, `every head has a Display ({displays})`)
	check(allDim, "every dark head's lens and Display stand at LED_DIM")
	local _, _, _, lens = headParts(key1)
	local lensBuilt, displayBuilt = builtLook[lens], builtLook[display1]
	StadiumRig.render(rig, aimAll(nil, REST.tilt, 0.5), colours, 1 / 60)
	local want = D.LED_DIM * 0.5
	check(
		math.abs(lens.Transparency - want) < EPS and math.abs(display1.Transparency - want) < EPS,
		"a lit head's lens and Display show its level"
	)
	local wash = VenueColours.head(colours)
	check(
		math.abs(display1.Color.R - wash.x) <= 1 / STEPS and rawequal(display1.Color, lens.Color),
		"a lit head's Display takes the lens's colour"
	)
	StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
	check(lens.Transparency == 0 and display1.Transparency == 0, "at full they stand at full")
	-- a bind during the show keeps what was built
	added:Fire(lens)
	StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
	StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, colours, 1 / 60)
	check(
		math.abs(display1.Transparency - D.LED_DIM) < EPS and rawequal(display1.Color, displayBuilt.c),
		"after a mid-show bind, dark gives the built Color back"
	)
	StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
	StadiumRig.rest(rig)
	check(
		display1.Transparency == displayBuilt.t
			and lens.Transparency == lensBuilt.t
			and rawequal(display1.Color, displayBuilt.c)
			and rawequal(lens.Color, lensBuilt.c),
		"rest: the lens and the Display as built"
	)
	StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
	check(lens.Transparency == 0 and display1.Transparency == 0, "after rest the next frame writes them again")
	StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, colours, 1 / 60)
end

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
	return {
		heads = {},
		headCount = 0,
		room = { lasers = frames, hasLasers = true, strobe = 0 },
		row = {},
		accent = ACCENT_A,
		energy = 0,
	} :: any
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
	colours,
	1 / 60
)
local pattern, scaled = true, true
for _, key in laserKeys do
	for k, b in laserBeams(key) do
		pattern = pattern and b.Enabled == (k % 2 == 1)
		if k % 2 == 1 then
			scaled = scaled
				and math.abs(b.Brightness - laserValues.brightness * 0.5) < EPS
				and math.abs(b.Transparency.Keypoints - laserValues.laserT) < EPS
		end
	end
end
check(pattern, "each laser beam is on or off with its ray")
check(scaled, "a lit beam's brightness and transparency come from the frame and the room's values")

-- a staff cue on top of the frame: dark holds every beam off, its laser frames replace the room's
do
	local function allBeams(on: boolean): boolean
		for _, key in laserKeys do
			for _, b in laserBeams(key) do
				if b.Enabled ~= on then
					return false
				end
			end
		end
		return true
	end
	local function rays(level: number): any
		return laserFrame(function(k: number): RoomTypes.LaserRay
			return { x = restX(k), y = 0.5, intensity = level, role = BASE, valid = true }
		end, 2, 0.5)
	end
	local allLit, allOff = rays(1), rays(0)
	StadiumRig.render(rig, allLit, colours, 1 / 60)
	check(allBeams(true), "the room's frames light every beam")
	StadiumRig.render(rig, allLit, colours, 1 / 60, { dark = true })
	check(allBeams(false), "a dark cue holds every beam off over the room's frames")
	StadiumRig.render(rig, allLit, colours, 1 / 60)
	check(allBeams(true), "the frame after a dark cue every beam is back")
	StadiumRig.render(rig, allOff, colours, 1 / 60, { dark = false, lasers = allLit.room.lasers })
	check(allBeams(true), "a cue's laser frames replace the room's")
	StadiumRig.render(rig, allOff, colours, 1 / 60, { dark = false })
	check(allBeams(false), "a cue with no laser frames leaves the room's")
	-- the heads under a dark cue: dark, still moving with the show, and lit where it stands the frame after
	StadiumRig.render(rig, aimAll(0, 0, 1), colours, 1)
	local lens = select(4, headParts(key1))
	local aimed = lens.CFrame.RightVector
	StadiumRig.render(rig, aimAll(0.5, 0, 1), colours, 1, { dark = true })
	local turned = lens.CFrame.RightVector
	check(spotOf(lens).Enabled == false, "a dark cue holds the heads dark")
	check(
		aimed.X ~= turned.X or aimed.Y ~= turned.Y or aimed.Z ~= turned.Z,
		"a head moves on with its intent while dark"
	)
	StadiumRig.render(rig, aimAll(0.5, 0, 1), colours, 1)
	check(spotOf(lens).Enabled == true, "the frame after a dark cue the heads are lit")
end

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
-- the scan on the real plan: where a ray's x and y aim each laser
local PROD = SeoulShowPlan.Production
local FLOOR_CENTRE = PROD.Spots.Floor.Centre
local ROOT_Z = SeoulShowPlan.Root.z
local MIN_Y = ROOT_Z + PROD.LaserMinZ
local TOP_Y = ROOT_Z + SeoulShowPlan.Roof.DryZone.ZMax
local CEIL_Y = ROOT_Z + SeoulShowPlan.Roof.DryZone.ZTop
local LANDINGS = BeamLimit.landings(PROD.Landings, ROOT_Z)
local rowByKey: { [string]: any } = {}
for _, row in PROD.Fixtures do
	rowByKey[row.BindingKey] = row
end
local function windowOf(key: string): LaserScan.Window
	local window = LaserScan.window(scanClasses, PROD.Names.LaserAim, rowByKey[key].Aim)
	assert(window ~= nil, key)
	return window
end
local ScanVector = Mock.load("return Vector3", "Vector3", {})
-- the world line a laser's beam should run on at a ray's x and y
local function lineOf(key: string, o: any, x: number, y: number): any
	local window = windowOf(key)
	local bearing = LaserScan.bearing(o.X, o.Z, FLOOR_CENTRE.x, FLOOR_CENTRE.y)
	local dx, dy, dz = LaserScan.direction(bearing + x * window.pan, LaserScan.pitch(window, y))
	return ScanVector.new(dx, dy, dz)
end
-- every ray lit at this x and y
local function scanFrame(x: number, y: number): VenueShow.Frame
	return laserFrame(function(_: number): RoomTypes.LaserRay
		return { x = x, y = y, intensity = 1, role = BASE, valid = true }
	end, 1, 1)
end
do
	-- with no hit: the beam's end is on its scan line, at the reach but for the head clip and the limit
	local onLine, limited, cut = true, true, 0
	for _, ray in { { 0, 0.5 }, { 1, 0.8 }, { -1, 0.2 }, { 0.5, 1 } } do
		StadiumRig.render(rig, scanFrame(ray[1], ray[2]), colours, laserValues.refresh)
		for _, key in laserKeys do
			for k = 1, BEAMS, 2 do
				local o, now = laserEnd(key, k)
				local dir = lineOf(key, o, ray[1], ray[2])
				local run = (now - o).Magnitude
				local above = BeamLimit.aboveHeads(o.Y, dir.Y, laserReach, MIN_Y)
				local whole = BeamLimit.clearOfLandings(LANDINGS, o.X, o.Y, o.Z, dir.X, dir.Y, dir.Z, above)
				local at = dir * whole
				local allowed =
					math.min(whole, BeamLimit.allowed(limit, o.X, o.Y, o.Z, o.X + at.X, o.Y + at.Y, o.Z + at.Z))
				onLine = onLine and vecNear(o + dir * run, now, 1e-3)
				limited = limited and math.abs(run - allowed) < 1e-3
				cut += if allowed < whole - 1e-3 then 1 else 0
			end
		end
	end
	check(onLine, "with no hit a beam ends on its scan line")
	check(limited, "with no hit a beam runs to the reach but for the head clip and the streaming limit")
	check(cut > 0, `the streaming limit cuts beams the plan's roof or footprint stands in for ({cut})`)
	-- x 0 pans at the bowl's centre, for every class, whichever way the lens was built to face; the ends only move, no lens
	local atCentre, lensesStill = true, true
	local lensFrames: { [string]: any } = {}
	for _, key in laserKeys do
		lensFrames[key] = models[key]:FindFirstChild(R.Lens).CFrame
	end
	StadiumRig.render(rig, scanFrame(0, 0.5), colours, laserValues.refresh)
	for _, key in laserKeys do
		local lens = models[key]:FindFirstChild(R.Lens)
		lensesStill = lensesStill and lens.CFrame == lensFrames[key]
		for k = 1, BEAMS do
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
	StadiumRig.render(rig, scanFrame(1, 1), colours, laserValues.refresh)
	for _, key in laserKeys do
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
	StadiumRig.render(rig, scanFrame(0, 1), colours, laserValues.refresh)
	local atTop, topCount, atRadius, radiusCount = true, 0, true, 0
	for _, key in laserKeys do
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
	-- the landings on the real plan, over the angles measured: no sampled point of any beam stands in a landing's head height,
	-- and beams do end at landings, the beam's own pylon's among them
	local function inLanding(row: any, p: any): boolean
		if p.Y > ROOT_Z + row.Limit then
			return false
		end
		local yaw = math.rad(row.Yaw)
		local ux, uy = math.cos(yaw), math.sin(yaw)
		local rx, ry = p.X - row.C.x, -p.Z - row.C.y
		-- a hair inside the box: a beam ends on its edge
		return math.abs(rx * ux + ry * uy) < row.S.x / 2 - 1e-3 and math.abs(-rx * uy + ry * ux) < row.S.y / 2 - 1e-3
	end
	local clearOfHeads, shortByLanding, shortByOwn = true, 0, 0
	local PLATFORM_PYLON: { [number]: number } = {}
	for i = 1, #PROD.Landings do
		-- the plan lists each pylon's landings in pylon order, the same number on each
		PLATFORM_PYLON[i] = math.ceil(i / (#PROD.Landings / 8))
	end
	for _, x in { -1, -0.75, -0.5, -0.25, 0, 0.25, 0.5, 0.75, 1 } do
		for _, y in { 0, 0.2, 0.4, 0.6, 0.8, 1 } do
			StadiumRig.render(rig, scanFrame(x, y), colours, laserValues.refresh)
			for _, key in laserKeys do
				local o, now = laserEnd(key, 1)
				local d, run = (now - o).Unit, (now - o).Magnitude
				local at = 0
				while at < run and o.Y + d.Y * at <= ROOT_Z + 72 do
					for _, row in PROD.Landings do
						clearOfHeads = clearOfHeads and not inLanding(row, o + d * at)
					end
					at += 2
				end
				local above = BeamLimit.aboveHeads(o.Y, d.Y, laserReach, MIN_Y)
				if run < above - 1e-3 then
					for i, row in PROD.Landings do
						local one = BeamLimit.landings({ row }, ROOT_Z)
						if
							math.abs(BeamLimit.clearOfLandings(one, o.X, o.Y, o.Z, d.X, d.Y, d.Z, above) - run) < 1e-3
						then
							shortByLanding += 1
							shortByOwn += if PLATFORM_PYLON[i] == rowByKey[key].Pylon then 1 else 0
						end
					end
				end
			end
		end
	end
	check(clearOfHeads, "no point of a beam stands in a landing's head height, at any x and y measured")
	check(
		shortByLanding > shortByOwn and shortByOwn > 0,
		`beams end at landings ({shortByLanding}), their own pylon's ({shortByOwn})`
	)
end
-- full down tilt: above heads with no hit, and with a hit past the clip (the cast runs only to the clip); never under
local aboveHeads, clipped = true, 0
for _, stub in { "none", "floor" } do
	laserHit = if stub == "floor"
		then function(origin: any, dir: any): any
			local toFloor = (ROOT_Z - origin.Y) / dir.Unit.Y
			if dir.Unit.Y >= 0 or toFloor > dir.Magnitude then
				return nil
			end
			return { Position = origin + dir.Unit * toFloor, Normal = dir.Unit, Distance = toFloor }
		end
		else nil
	for _, x in { -1, -0.5, 0, 0.5, 1 } do
		StadiumRig.render(rig, scanFrame(x, 0), colours, laserValues.refresh)
		for _, key in laserKeys do
			for k = 1, BEAMS do
				local _, now = laserEnd(key, k)
				aboveHeads = aboveHeads and now.Y >= MIN_Y - 1e-3
				clipped += if math.abs(now.Y - MIN_Y) < 1e-3 then 1 else 0
			end
		end
	end
end
laserHit = nil
check(aboveHeads, "at full down tilt no point of a beam goes under LaserMinZ, with or without a hit past it")
check(clipped > 0, `at full down tilt beams end at LaserMinZ, still on their line ({clipped})`)
-- a clipped beam keeps moving: another x, its end moves at the same height
local downKey: string? = nil
for _, key in laserKeys do
	if rowByKey[key].Aim == PROD.Names.LaserAim.Down then
		downKey = key
		break
	end
end
assert(downKey ~= nil, "the plan has Down lasers")
StadiumRig.render(rig, scanFrame(-0.5, 0), colours, laserValues.refresh)
local _, clipA = laserEnd(downKey, 1)
StadiumRig.render(rig, scanFrame(0.5, 0), colours, laserValues.refresh)
local _, clipB = laserEnd(downKey, 1)
check(
	math.abs(clipA.Y - MIN_Y) < 1e-3 and math.abs(clipB.Y - MIN_Y) < 1e-3 and not vecNear(clipA, clipB),
	"a beam clipped above heads still sweeps"
)
do
	-- a stubbed hit shortens at a moved aim, nearer than any landing; the y alone moves it and casts; a still beam writes
	-- nothing before the refresh
	laserHit = function(origin: any, dir: any): any
		return { Position = origin + dir.Unit * 2, Normal = dir.Unit, Distance = 2 }
	end
	StadiumRig.render(rig, scanFrame(0.7, 0.6), colours, laserValues.refresh)
	local shortAtMoved = true
	for _, key in laserKeys do
		local o, now = laserEnd(key, 1)
		shortAtMoved = shortAtMoved and math.abs((now - o).Magnitude - 2) < 1e-3
	end
	check(shortAtMoved, "a stubbed hit shortens a beam at a moved aim")
	laserCasts = 0
	StadiumRig.render(rig, scanFrame(0.7, 0.65), colours, 1 / 60)
	check(laserCasts == #laserKeys * BEAMS, `a y alone recasts ({laserCasts})`)
	local restingPositions: { [any]: any } = {}
	for _, key in laserKeys do
		for _, b in laserBeams(key) do
			restingPositions[b.Attachment1] = b.Attachment1.Position
		end
	end
	laserCasts = 0
	StadiumRig.render(rig, scanFrame(0.7, 0.65), colours, laserValues.refresh / 2 - 1e-3)
	local unwritten = laserCasts == 0
	for _, key in laserKeys do
		for _, b in laserBeams(key) do
			unwritten = unwritten and b.Attachment1.Position == restingPositions[b.Attachment1]
		end
	end
	check(unwritten, "a still beam on the scan neither casts nor moves before the refresh")
	laserHit = nil
end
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
StadiumRig.render(rig, fanFrame(), colours, laserValues.refresh)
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
StadiumRig.render(rig, fanFrame(), colours, laserValues.refresh / 2 - 1e-3)
check(laserCasts == 0, `a still beam doesn't recast before the refresh ({laserCasts})`)
StadiumRig.render(rig, fanFrame(), colours, laserValues.refresh / 2 + 2e-3)
check(laserCasts == LIT, `a still beam recasts at the refresh ({laserCasts} of {LIT})`)
laserCasts = 0
local function nudged(k: number): number
	return restX(k) * 0.9 + 0.02 -- every ray moves, the fan's middle one too
end
StadiumRig.render(rig, fanFrame(nudged), colours, 1 / 60)
check(laserCasts == LIT, `a moved beam recasts ({laserCasts} of {LIT})`)
laserCasts = 0
StadiumRig.render(
	rig,
	laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 0, role = BASE, valid = true }
	end, 1, 1),
	colours,
	1
)
check(laserCasts == 0, `a dark beam doesn't cast ({laserCasts})`)
StadiumRig.render(rig, fanFrame(nudged), colours, 1 / 60)
check(laserCasts == LIT, `a beam casts on its first lit frame ({laserCasts} of {LIT})`)
-- a hit within the step writes nothing
local _, before = laserEnd(KEY, 1)
local HIT_NEAR = HIT + laserValues.step / 2
laserHit = function(origin: any, dir: any): any
	return { Position = origin + dir.Unit * HIT_NEAR, Normal = dir.Unit, Distance = HIT_NEAR }
end
StadiumRig.render(rig, fanFrame(nudged), colours, laserValues.refresh)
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
local frameSteel = section:FindFirstChild(StadiumRigNames.FrameModel)
local frameIn = frameSteel ~= nil
for _, key in pylons do
	local set = {}
	for _, inst in StadiumLaserStops.paramsFor(rig.stops, key).FilterDescendantsInstances do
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
		local params = StadiumLaserStops.paramsFor(rig.stops, key)
		pylonOfParams[params] = pylon
		local set = {}
		for _, inst in params.FilterDescendantsInstances do
			set[inst] = true
		end
		listOf[params] = set
	end
	laserHit = function(origin: any, dir: any, params: any): any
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
	StadiumRig.render(rig, scanFrame(0, 0.5), colours, laserValues.refresh)
	laserHit = nil
	local passesOwn = true
	for _, key in laserKeys do
		for k = 1, BEAMS do
			local o, now = laserEnd(key, k)
			passesOwn = passesOwn and math.abs((now - o).Magnitude - OTHER_AT) < 1e-3
		end
	end
	check(passesOwn, "at an inward aim a laser's own compound doesn't stop it and another's does")
	-- the real steel: a stub ray that honours the Exclude list over every built part, for the one laser under test (the
	-- others' rays hit nothing), so a beam's end is where the list and the built geometry put it
	local function steelStops()
		local RING_CHUNK = string.match(framePySrc, '\nCHUNK_RINGS = "(%w+)"')
		assert(RING_CHUNK ~= nil, "seoul_production_rig.py names its rings' chunk")
		local builtParts: { any } = {}
		for _, d in section:GetDescendants() do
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
			local lens = models[key]:FindFirstChild(R.Lens)
			local from = lens.CFrame * lens:FindFirstChild(R.Origin).Position
			local hitPart: any = nil
			local hitAt = math.huge
			laserHit = function(origin: any, dir: any, params: any): any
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
			StadiumRig.render(rig, scanFrame(0, y), colours, laserValues.refresh)
			laserHit = nil
			return hitPart, hitAt
		end
		-- a ray's y for an elevation in degrees, in the laser's class's window
		local function yAtPitch(key: string, degrees: number): number
			local window = LaserScan.window(scanClasses, SeoulShowPlan.Production.Names.LaserAim, rowOf[key].Aim)
			assert(window ~= nil, key)
			return (math.rad(degrees) - window.low) / (window.high - window.low)
		end
		local function isRing(part: any): boolean
			local chunk = if part ~= nil then part.Parent else nil
			return chunk ~= nil and string.sub(chunk.Name, 1, #RING_CHUNK) == RING_CHUNK and chunk.Parent == frameSteel
		end
		-- every beam of the laser ends at the distance
		local function endsAt(key: string, at: number): boolean
			for k = 1, BEAMS do
				local o, now = laserEnd(key, k)
				if math.abs((now - o).Magnitude - at) > laserValues.step + 1e-3 then
					return false
				end
			end
			return true
		end
		local PYLON_PITCH, RING_FAR_PITCH, RING_OWN_PITCH = 20, 2, 30
		local pylonOut: string?, ringOut: string? = nil, nil
		for _, key in laserKeys do
			if rowOf[key].Aim == SeoulShowPlan.Production.Names.LaserAim.Out then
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
		local ownLens = models[ringOut]:FindFirstChild(R.Lens)
		local ownOrigin = ownLens.CFrame * ownLens:FindFirstChild(R.Origin).Position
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
		local rest = Kit.ShowVenues.hanmadang.Show.Lasers.baseTilt
		for _, window in { scanClasses.out, scanClasses.down, scanClasses.inward } do
			check(LaserScan.pitch(window, rest) < 0, "a look's rest aims every class below level")
		end
		local ringDown: string? = nil
		for _, key in laserKeys do
			if rowOf[key].Aim == SeoulShowPlan.Production.Names.LaserAim.Down then
				ringDown = key
				break
			end
		end
		assert(ringDown ~= nil, "the plan has Down lasers")
		local downHit = castOnSteel(ringDown, 1)
		check(not isRing(downHit), "a Down laser at the top of its tilt doesn't stop on a ring")
		local roofHit = castOnSteel(pylonOut, 1)
		check(not isRing(roofHit), "a pylon laser at the top of its tilt clears the rings")
	end
	steelStops()
end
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

-- what a beam never stops on: a player's character and an NPC body folder, listed as they arrive; a new character too
local function inBeamList(inst: any): boolean
	return table.find(StadiumLaserStops.paramsFor(rig.stops, pylons[1]).FilterDescendantsInstances, inst) ~= nil
end
local function bodyModel(name: string): any
	local m = Mock.new("Model")
	m.Name = name
	m.Parent = Mock.workspace
	return m
end
local characterAdded = signal()
local walker = Mock.new("Player")
walker.CharacterAdded = characterAdded
walker.Character = bodyModel("WalkerBody")
check(not inBeamList(walker.Character), "a player not joined yet isn't in a beam's list")
table.insert(playerList, walker)
playerAdded:Fire(walker)
check(inBeamList(walker.Character), "a joining player's character is in a beam's list")
local firstBody = walker.Character
walker.Character = bodyModel("WalkerBody2")
check(not inBeamList(walker.Character), "a new character waits for its CharacterAdded")
characterAdded:Fire(walker.Character)
check(inBeamList(walker.Character), "a respawned character is in a beam's list")
firstBody.Parent = nil
local crowdRoot = bodyModel(CROWD_ROOT)
local otherChild = bodyModel("NotABodyFolder")
workspaceAdded:Fire(otherChild)
check(not inBeamList(crowdRoot), "another workspace child lists nothing again")
workspaceAdded:Fire(crowdRoot)
check(inBeamList(crowdRoot), "a crowd folder arriving is in a beam's list")
check(not inBeamList(otherChild), "a workspace child that isn't a body folder stays out of a beam's list")
local standing = bodyModel("StandingBody")
local standingPlayer = Mock.new("Player")
standingPlayer.Character = standing
standingPlayer.CharacterAdded = signal()

do
	-- no plan: the whole rig and every compound excluded, warned once, no limit
	Mock.clearWarnings()
	local planless = StadiumLaserStops.new({
		root = rigModel,
		bodies = {},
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
end
-- end height: every point stays at or over LaserMinZ, at any x and y and wherever a hit lands past it
local steady = true
for _, hitAt in { 2, 40, 500 } do
	laserHit = function(origin: any, dir: any): any
		if hitAt >= dir.Magnitude then
			return nil
		end
		return { Position = origin + dir.Unit * hitAt, Normal = dir.Unit, Distance = hitAt }
	end
	for _, x in { -1, -0.5, 0, 0.5, 1 } do
		for _, y in { 0, 0.2, 0.5, 0.8, 1 } do
			StadiumRig.render(rig, scanFrame(x, y), colours, 1)
			for _, key in laserKeys do
				for k = 1, BEAMS do
					local _, now = laserEnd(key, k)
					steady = steady and now.Y >= MIN_Y - 1e-3
				end
			end
		end
	end
end
laserHit = nil
check(steady, "no end lies under LaserMinZ, at any x and y")
StadiumRig.render(rig, fanFrame(), colours, 1)

Mock.clearWarnings()
StadiumRig.render(
	rig,
	laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = ACCENT, valid = true }
	end, 1, 1),
	colours,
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
check(#Mock.warnings == 0, `an accent ray warns nothing ({#Mock.warnings})`)

-- ---------------------------------------------------------------- colours
local core1 = beamsOf(lens1)[1]
-- a laser frame on a hit: one lit impact_white ray
local function hitRays(): RoomTypes.LaserFrame
	local ray: RoomTypes.LaserRay =
		{ x = 0, y = 0.5, intensity = 1, role = RoomNames.ColourRole.ImpactWhite, valid = true }
	return { projectorId = laserKeys[1], rays = { ray }, width = 1, brightness = 1 }
end
local fix2 = manifest.fixtures[2]
local _, _, _, lens2 = headParts(fix2.bindingKey)
VenueColours.frame(colours, ACCENT_A, nil, true)
StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
check(shows(spotOf(lens1).Color, VIOLET), "a head takes the frame's accent on its SpotLight")
check(shows(core1.Color.Color, VIOLET), "and on its beams")
check(shows(lens1.Color, VIOLET), "and on its lens part")
VenueColours.frame(colours, ACCENT_B, nil, true)
StadiumRig.render(rig, aimAll(nil, REST.tilt, 1, { color = COLOURED }), colours, 1 / 60)
check(shows(spotOf(lens1).Color, RED), "a coloured intent takes the wash: the accent one at a time")
StadiumRig.render(rig, aimAll(nil, REST.tilt, 1, { color = INTENT_WHITE }), colours, 1 / 60)
check(shows(spotOf(lens1).Color, RED), "a white intent takes the wash too: only a hit is white")
VenueColours.hits(colours, { hitRays() }, 0)
StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
check(shows(spotOf(lens1).Color, WHITE), "a laser's lit impact_white ray: the heads go white")
check(shows(spotOf(lens2).Color, WHITE) and shows(lens2.Color, WHITE), "every head, its lens too")
VenueColours.hits(colours, nil, 0)
StadiumRig.render(rig, aimAll(nil, REST.tilt, 1), colours, 1 / 60)
check(shows(spotOf(lens1).Color, RED), "the hit over: the wash again")

local function raysFrame(role: RoomTypes.ColourRole): VenueShow.Frame
	return laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = role, valid = true }
	end, 1, 1)
end
-- whether every beam of every laser shows the colour, exactly: a ray's colour is the palette's own, in no steps
local function raysShow(v: ShowTypes.Vec3): boolean
	for _, key in laserKeys do
		for _, b in laserBeams(key) do
			local c = b.Color.Color
			if math.abs(c.R - v.x) > EPS or math.abs(c.G - v.y) > EPS or math.abs(c.B - v.z) > EPS then
				return false
			end
		end
	end
	return true
end
local firstBeam = laserBeams(laserKeys[1])[1]
local otherBeam = laserBeams(laserKeys[2])[1]
VenueColours.frame(colours, ACCENT_A, nil, true)
StadiumRig.render(rig, raysFrame(ACCENT), colours, 1 / 60)
check(raysShow(VIOLET), "an accent ray takes the accent")
local violetSeq = firstBeam.Color
check(otherBeam.Color == violetSeq, "a colour's ColorSequence is made once")
VenueColours.frame(colours, ACCENT_B, nil, true)
StadiumRig.render(rig, raysFrame(ACCENT), colours, 1 / 60)
check(raysShow(RED), "an accent ray follows the frame's accent")
StadiumRig.render(rig, raysFrame(BASE), colours, 1 / 60)
check(raysShow(WHITE), "a base ray is white")
VenueColours.frame(colours, ACCENT_A, nil, false)
StadiumRig.render(rig, raysFrame(ACCENT), colours, 1 / 60)
check(raysShow(WHITE), "an accent ray is white where the level's lasers don't take the accent")
VenueColours.frame(colours, ACCENT_A, nil, true)
StadiumRig.render(rig, raysFrame(ACCENT), colours, 1 / 60)
check(firstBeam.Color == violetSeq, "back on a colour reuses its ColorSequence")
local written = firstBeam.Color
firstBeam.Color = nil
StadiumRig.render(rig, raysFrame(ACCENT), colours, 1 / 60)
check(firstBeam.Color == nil, "a colour that hasn't changed isn't written")
firstBeam.Color = written
StadiumRig.rest(rig)
firstBeam.Color = nil
StadiumRig.render(rig, raysFrame(ACCENT), colours, 1 / 60)
check(firstBeam.Color == violetSeq, "rest clears the colour memo, so the next lit write lands")

-- ---------------------------------------------------------------- streaming
local leaving = models[key1]
local group = leaving.Parent
removing:Fire(leaving)
leaving.Parent = nil
StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, colours, 1 / 60)
check(select(1, StadiumRig.counts(rig)) == #manifest.fixtures - 1, "a head that leaves the rig is dropped")
do
	local gone = leaving:FindFirstChild(StadiumRigNames.Display)
	check(gone.Transparency == builtLook[gone].t, "a head that leaves goes back as built, so it returns as built")
end
-- a head streams back in as the server built it: its parts at their built frames
for _, d in leaving:GetDescendants() do
	if d:IsA("BasePart") then
		d.CFrame = builtCF[d]
	end
end
leaving.Parent = group
added:Fire(leaving)
StadiumRig.render(rig, { heads = {}, headCount = 0 } :: any, colours, 1 / 60)
check(select(1, StadiumRig.counts(rig)) == #manifest.fixtures, "a head that comes back is bound again")

-- ---------------------------------------------------------------- rest
StadiumRig.render(rig, aimAll(1, 0, 1), colours, 1)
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
check(
	live(playerAdded) == 0 and live(workspaceAdded) == 0 and live(characterAdded) == 0,
	"the scope disconnects the players' and workspace's signals"
)

-- ---------------------------------------------------------------- VenueRigSession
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
-- the fixture tag's signals, apart from the music's
local fixtureAdded, fixtureRemoved = signal(), signal()
local CS = Mock.CollectionService
rawset(CS, "GetTagged", function(_, tag: string)
	return tagged(Mock.game, tag)
end)
rawset(CS, "GetInstanceAddedSignal", function(_, tag: string)
	return if tag == VenueNames.Tag.Fixture then fixtureAdded else tagAdded
end)
rawset(CS, "GetInstanceRemovedSignal", function(_, tag: string)
	return if tag == VenueNames.Tag.Fixture then fixtureRemoved else tagRemoved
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
-- the real levels, with the frame's event seen and the flash boost forced while forceBoost is set
local forceBoost: number? = nil
local lastEvent: boolean? = nil
local levelsSeen: any = table.clone(VenueHeadLevels)
levelsSeen.write = function(h: any, bus: any, key: any, t: number, swell: number, calm: boolean, event: boolean)
	lastEvent = event
	VenueHeadLevels.write(h, bus, key, t, swell, calm, event)
end
levelsSeen.flashBoost = function(h: any, baseline: boolean, hit: boolean): number?
	return if forceBoost ~= nil then forceBoost else VenueHeadLevels.flashBoost(h, baseline, hit)
end
modules.VenueHeadLevels = levelsSeen
modules.StadiumBaseLasers = require("../client/StadiumBaseLasers")
-- the glowsticks' wash (the publisher's own test is studio/club/tests/show/stick_venues.luau): what the session gives it
local stickCalls = { write = 0, clear = 0, wash = nil :: any }
modules.VenueAt = VenueAt
modules.VenueStickWash = {
	new = function(_: string?, _: any): any
		return {}
	end,
	write = function(_: any, wash: any)
		stickCalls.write += 1
		stickCalls.wash = wash
	end,
	clear = function(_: any)
		stickCalls.clear += 1
	end,
}
-- the venue's own event, a Configuration read: the test's switch stands in for it
local eventOn = false
modules.VenueEvent = {
	new = function(_: string): any
		return {}
	end,
	on = function(_: any): boolean
		return eventOn
	end,
}
modules.VenueBeams = VenueBeams
modules.StadiumHazePlan = StadiumHazePlan
modules["../DalbitShared/PlaceNames"] = PlaceNames
modules[planModule] = SeoulShowPlan
modules[dryModule] = DryZone
modules["../DalbitSky/SkyNames"] = SkyNames
modules.RoomBus = RoomBus
modules.RigFamilies = RigFamilies
modules.RoomLed = RoomLed
modules.StepTint = StepTint
modules.UndersideMap = UndersideMap
modules.VenueNames = VenueNames
-- ClubRigLed's requires are its types'; the strips read nothing of them
modules.ClubRigFixtures = {}
modules.ClubRigState = {}
modules.ClubRigLed = Mock.load(ledSrc, "ClubRigLed", modules)
modules.RigWatch = Mock.load(watchSrc, "RigWatch", modules)
local RigWatch = modules.RigWatch
modules.VenueLevel = VenueLevel
modules.StadiumStrips = Mock.load(stripsSrc, "StadiumStrips", modules)
local StadiumStrips = modules.StadiumStrips
modules.StadiumStrobes = Mock.load(strobesSrc, "StadiumStrobes", modules)
modules.VenuePlans = Mock.load(plansSrc, "VenuePlans", modules)
modules.StadiumHaze = Mock.load(hazeSrc, "StadiumHaze", modules)
-- the blasts' calls the session makes (their parts are ClubBlasts'; their plan studio/club/tests/show/stadium_blasts.luau)
local blastCalls = { start = 0, frame = 0, idle = 0, stop = 0 }
modules.StadiumBlasts = {
	start = function(deps: any): any
		blastCalls.start += 1
		blastCalls.deps = deps
		return {}
	end,
	frame = function()
		blastCalls.frame += 1
		-- the colours the blasts see this frame
		blastCalls.wash = blastCalls.deps.colours.wash
	end,
	idle = function()
		blastCalls.idle += 1
	end,
	stop = function()
		blastCalls.stop += 1
	end,
}
-- the staff's LIGHTS cues' calls and what step gives
local StadiumLightsRules = require("../client/StadiumLightsRules")
local ClubLightsNames = require("../client/ClubLightsNames")
local ClubLightsConfig = require("../client/ClubLightsConfig")
local cueCalls: any = { start = 0, clear = 0, stop = 0, over = nil }
modules.StadiumLightsCues = {
	start = function(deps: any): any
		cueCalls.start += 1
		cueCalls.deps = deps
		return {}
	end,
	step = function(): any
		return cueCalls.over
	end,
	clear = function()
		cueCalls.clear += 1
	end,
	stop = function()
		cueCalls.stop += 1
	end,
}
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
modules.RoomSettings = RoomSettings
modules.EclipseShow = EclipseShow
modules.SeoulRoom = SeoulRoom
modules.ClubNames = ClubNames
modules.StadiumFixtures = Mock.load(fixturesSrc, "StadiumFixtures", modules)
modules.DjLight = Mock.load(djLightSrc, "DjLight", modules)
modules.StadiumDjLights = Mock.load(djLightsSrc, "StadiumDjLights", modules)
modules.RigStadiumSetup = Mock.load(rigSetupSrc, "RigStadiumSetup", modules)
modules.RigStadium = Mock.load(rigStadiumSrc, "RigStadium", modules)
local VenueRigSession = Mock.load(sessionSrc, "VenueRigSession", modules)
local venue: any = table.clone(Kit.ShowVenues.hanmadang)
-- these checks want every head lit, so they run with no head cap; the cap's checks, at the end, take the real Beams
do
	local uncappedBeams: any = table.clone(venue.Beams)
	uncappedBeams.HeadLitShare = nil
	venue.Beams = table.freeze(uncappedBeams)
end
venue.Show, venue.Rave = Kit.ClubLife.Show, Kit.ClubLife.Rave
-- a stand-in for the uploaded pool image, so the renderer's pools draw whatever Kit's PatchImage holds
local POOL_IMAGE = "rbxassetid://stub-pool-image"
venue.Beams = table.clone(venue.Beams)
venue.Beams.PatchImage = POOL_IMAGE
-- the stadium's LED fixtures on the fake handle, and every part's Color able to lerp, as a Color3 is (the mock's isn't)
handle.fixtures = SeoulRoom.fixtures(SeoulShowPlan, Kit, bus.LED)
local colourMethods = {
	Lerp = function(a: any, b: any, t: number): any
		return { R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }
	end,
}
local function lerpable(c: any): any
	return setmetatable({ R = c.R, G = c.G, B = c.B }, { __index = colourMethods })
end
-- a run model's signals, which the mock's instances lack
local function runSignals(run: any)
	run.DescendantAdded, run.DescendantRemoving = signal(), signal()
end
local rigRuns = tagged(section, VenueNames.Tag.Fixture)
for _, run in rigRuns do
	runSignals(run)
	for _, d in run:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = lerpable(d.Color)
		end
	end
end
-- the generator's column chunk and the lit finish's material, as the mock prints it
local COLUMNS_CHUNK = string.match(framePySrc, '\nCHUNK_COLUMNS = "(%w+)"')
local NEON = "Enum.Material.Neon"
-- the rig's steel: the Frame's signals, its underside lines (their Color able to lerp) and its column-corner strips
local frameModel = section:FindFirstChild(StadiumRigNames.FrameModel)
local sensorsModel = section:FindFirstChild(StadiumRigNames.SensorsModel)
sensorsModel.DescendantAdded, sensorsModel.DescendantRemoving = signal(), signal()
runSignals(frameModel)
local lineChunk = frameModel:FindFirstChild(StadiumRigNames.RingLinesChunk)
local lineParts: { any } = {}
local cornerParts: { any } = {}
local otherNeon = 0
for _, chunk in frameModel:GetChildren() do
	for _, d in chunk:GetDescendants() do
		if d:IsA("BasePart") and tostring(d.Material) == NEON then
			if chunk == lineChunk then
				d.Color = lerpable(d.Color)
				table.insert(lineParts, d)
			elseif chunk.Name == COLUMNS_CHUNK then
				table.insert(cornerParts, d)
			else
				otherNeon += 1
			end
		end
	end
end
-- the reveal models: their signals, and their parts' Color able to lerp
local REVEALS = assert(SeoulRoom.keys(SeoulShowPlan).reveals, "the plan has reveals")
local revealModels: { any } = {}
for key in REVEALS.samples do
	local m = stadiumSection:FindFirstChild(key)
	if m ~= nil then
		runSignals(m)
		table.insert(revealModels, m)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = lerpable(d.Color)
			end
		end
	end
end
-- the fixtures' own lenses (the bars' among them) able to lerp, as a frame with a room tints the bars
for _, m in models do
	local lens = m:FindFirstChild(R.Lens)
	if lens ~= nil then
		lens.Color = lerpable(lens.Color)
	end
end
local B = venue.Beams
check(VenueBeams.hasCones(VenueBeams.of(venue, ClubWarn.new("stadium_render", record))), "hanmadang's Beams draw cones")

-- the surface the stubbed raycast hits: level, at the plan's floor (the cones stop there whatever the cast finds), or
-- none when floorStub is nil (the floor not streamed in); the casts' params recorded
local Vector3Mock = Mock.load("return Vector3", "Vector3", {})
local UP = Vector3Mock.new(0, 1, 0)
local FLOOR_Y = SeoulShowPlan.Root.z + SeoulShowPlan.Production.Spots.Floor.Z
local floorStub: number? = FLOOR_Y
-- a character under every head's axis while set: the surface a cast meets unless its params exclude the character
local standingY: number? = nil
-- while set, every cast hits a vertical face this many studs along its axis, facing back along the axis's bearing
local wallStub: number? = nil
local casts: { any } = {}
rawset(Mock.workspace, "Raycast", function(_, origin: any, dir: any, params: any): any
	table.insert(casts, params)
	if wallStub ~= nil then
		local along = dir.Unit
		return {
			Position = origin + along * wallStub,
			Normal = Vector3Mock.new(-along.X, 0, -along.Z).Unit,
			Distance = wallStub,
		}
	end
	local surface = floorStub
	if standingY ~= nil and table.find(params.FilterDescendantsInstances, standing) == nil then
		surface = standingY
	end
	if dir.Y >= 0 or surface == nil then
		return nil
	end
	local t = (surface - origin.Y) / dir.Y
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
check(
	blastCalls.start == 1 and blastCalls.deps.entry == venue and blastCalls.deps.plan == SeoulShowPlan,
	"the session starts the venue's blasts over its entry and plan"
)
check(cueCalls.start == 1 and cueCalls.deps.entry == venue, "the session starts the staff's cues over its entry")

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
check(spotOf(lens1).Brightness > 0, "the session lights the heads from the session frame")
check(spotOf(lens1).Enabled == false, "a head's SpotLight stays off while the cones draw")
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
check(#inputs == steps + 1 and spotOf(lens1).Brightness > 0, "the music back, the rig runs again")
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
local SWELL_ATTR = ClubNames.Signal.Swell
local swellLift = rigModel:GetAttribute(SWELL_ATTR)
check(
	type(swellLift) == "number" and swellLift > 0 and swellLift <= 1,
	`the rig's Swell is the frame's energy as a level, in 0..1 ({swellLift})`
)
-- time constants of the haze's Fade a no-music frame lasts: the level within e^-SETTLE of thin, under half a step
local SETTLE = 10
tagRemoved:Fire(music)
render:Fire(SETTLE * H.Fade)
check(hazeAt(0), "with no music the haze falls back to thin")
check(rigModel:GetAttribute(SWELL_ATTR) == nil, "with no music the rig's Swell is unset")
tagAdded:Fire(music)

-- ---------------------------------------------------------------- the drawn cones (the session's)
local conesFolder = Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
local P = StadiumRigNames.Pool
-- a carrier's pool part and its one Beam (nil unless it holds exactly one)
local function poolOf(carrier: any): any
	return carrier:FindFirstChild(P)
end
local function quadOf(carrier: any): any
	local found = nil
	for _, c in poolOf(carrier):GetChildren() do
		if c.ClassName == "Beam" then
			if found ~= nil then
				return nil
			end
			found = c
		end
	end
	return found
end
local function poolHidden(carrier: any): boolean
	local quad = quadOf(carrier)
	return quad ~= nil and not quad.Enabled
end
local function poolShown(carrier: any): boolean
	local quad = quadOf(carrier)
	return quad ~= nil and quad.Enabled
end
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
-- leaning, then panned: the pool follows the axis's hit
local LEAN = 0.4
local function runFarRing()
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
		local pool = poolOf(carrier)
		return beams == B.ConeBeams
			and atts == 2 * B.ConeBeams
			and not carrier:IsDescendantOf(rigModel)
			and pool ~= nil
			and #carrier:GetChildren() == beams + atts + 1
	end)
	check(shaped, `every bound head has its carrier with {B.ConeBeams} ribbons and its pool, outside the rig`)
	local quadded = allHeads(function(_, carrier: any): boolean
		local pool, quad = poolOf(carrier), quadOf(carrier)
		return quad ~= nil
			and #pool:GetChildren() == 3
			and quad.Attachment0.Parent == pool
			and quad.Attachment1.Parent == pool
			and quad.FaceCamera == false
			and quad.Segments == 1
			and quad.CurveSize0 == 0
			and quad.CurveSize1 == 0
			and quad.Texture == POOL_IMAGE
			and tostring(quad.TextureMode) == "Enum.TextureMode.Stretch"
			and quad.TextureLength == 1
			and quad.TextureSpeed == 0
			and quad.LightEmission == 1
			and quad.LightInfluence == 0
			and quad.Brightness == B.ConeBrightness
	end)
	check(
		quadded,
		"each pool is one flat Beam quad of the image once over, unlit and additive, at the ribbons' brightness"
	)
	local poolBeams, poolEnds = 0, 0
	for _, f in manifest.fixtures do
		for _, c in poolOf(carrierOf(f.bindingKey)):GetChildren() do
			poolBeams += if c.ClassName == "Beam" then 1 else 0
			poolEnds += if c.ClassName == "Attachment" then 1 else 0
		end
	end
	check(
		poolBeams == #manifest.fixtures and poolEnds == 2 * poolBeams,
		`{#manifest.fixtures} heads make {poolBeams} pool Beams and {poolEnds} of their attachments`
	)
	local litCones, builtOff, angled = true, true, true
	for _, f in manifest.fixtures do
		local _, _, _, lens = headParts(f.bindingKey)
		local spot, beams = spotOf(lens), beamsOf(lens)
		builtOff = builtOff and spot.Enabled == false and beams[1].Enabled == false and beams[2].Enabled == false
		angled = angled and spot.Angle == B.HeadAngle
		local carrier = carrierOf(f.bindingKey)
		for _, c in if carrier ~= nil then carrier:GetChildren() else {} do
			if c.ClassName == "Beam" then
				litCones = litCones
					and c.Enabled == true
					and c.FaceCamera == false
					and c.Brightness == B.ConeBrightness
					and math.abs(c.Transparency.Keypoints - B.ConeT) < EPS
			end
		end
	end
	check(litCones, "every ribbon is lit at the Beams' ConeBrightness and ConeT, FaceCamera off")
	check(builtOff, "every head's SpotLight and its built core and glow beams stay off while the head is lit")
	check(angled, "every SpotLight's Angle is the Beams' HeadAngle")
	-- a flash's boost: the ribbons' Transparency and Brightness take it, and it goes with the flash
	local BOOST = venue.Rave.Levels.Event.FlashBoost
	forceBoost = BOOST
	render:Fire(1 / 60)
	local boostedLevel = math.round(BOOST * Kit.Detail.BEAM_FADE_STEPS) / Kit.Detail.BEAM_FADE_STEPS
	local boosted = true
	for _, f in manifest.fixtures do
		local carrier = carrierOf(f.bindingKey)
		for _, c in if carrier ~= nil then carrier:GetChildren() else {} do
			if c.ClassName == "Beam" then
				boosted = boosted
					and math.abs(c.Brightness - B.ConeBrightness * boostedLevel) < EPS
					and math.abs(c.Transparency.Keypoints - (1 - (1 - B.ConeT) * boostedLevel)) < EPS
			end
		end
	end
	check(boosted, "a flash's boost lifts every ribbon's Brightness and Transparency by the level's FlashBoost")
	forceBoost = nil
	render:Fire(1 / 60)
	local unboosted = true
	for _, f in manifest.fixtures do
		local carrier = carrierOf(f.bindingKey)
		for _, c in if carrier ~= nil then carrier:GetChildren() else {} do
			if c.ClassName == "Beam" then
				unboosted = unboosted and c.Brightness == B.ConeBrightness
			end
		end
	end
	check(unboosted, "with the flash gone every ribbon is back at the Beams' ConeBrightness")
	eventOn = true
	render:Fire(1 / 60)
	check(lastEvent == true, "the venue's event reaches the head levels")
	eventOn = false
	render:Fire(1 / 60)
	check(lastEvent == false, "and goes with the event")
	frame = aimAll(0, 0, 1, { beamWidth = math.rad(B.HeadAngle * 2) })
	render:Fire(1)
	local widthIgnored = true
	for _, f in manifest.fixtures do
		local _, _, _, lens = headParts(f.bindingKey)
		widthIgnored = widthIgnored and spotOf(lens).Angle == B.HeadAngle
	end
	check(widthIgnored, "with cones an intent's beamWidth leaves the SpotLight at the Beams' HeadAngle")
	frame = aimAll(0, 0, 1)
	render:Fire(1)
	local excludes = casts[1] ~= nil and casts[1].FilterDescendantsInstances or {}
	check(
		#casts > 0 and table.find(excludes, rigModel) ~= nil and table.find(excludes, conesFolder) ~= nil,
		"the cones' raycast excludes the rig and the cones' folder"
	)

	-- full tilt: the axis above level hits nothing, and the cone's lowest edge is still above level, so no plane stops it
	local tiltMax = (manifest.fixtures[1].limits :: ShowTypes.Limits).tiltMax
	frame = aimAll(nil, tiltMax, 1)
	render:Fire(1)
	render:Fire(1)
	local reachOk = allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
		local from = axisOf(f.bindingKey)
		return math.abs((farMiddle(carrier) - from).Magnitude - B.ConeReach) <= B.ConeStep and poolHidden(carrier)
	end)
	check(reachOk, "at full tilt with no hit the cone is ConeReach long and the pool hidden")

	-- at rest (straight down) over the floor
	frame = aimAll(REST.pan, REST.tilt, 1)
	render:Fire(1)
	render:Fire(1)
	local lifted = B.PatchLift
	local floorOk, patchOk, sizeOk = true, true, true
	allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
		local from, dir = axisOf(f.bindingKey)
		local t = (FLOOR_Y - from.Y) / dir.Y
		local hit = from + dir * t
		floorOk = floorOk and (farMiddle(carrier) - hit).Magnitude <= B.ConeStep
		local quad = quadOf(carrier)
		patchOk = patchOk
			and (poolOf(carrier).CFrame.Position - (hit + UP * lifted)).Magnitude < 1e-4
			and poolShown(carrier)
		local r1 = ConeShape.farRadius(coreOf(f.bindingKey).Width0 / 2, B.HeadAngle, t)
		local rim = r1 * B.PatchHaloScale
		local tolerance = B.ConeStep * B.PatchHaloScale
		patchOk = patchOk and math.abs(quad.Transparency.Keypoints - ConeShape.transparency(B.PatchT, 1)) < EPS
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
			local ok = allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
				local from, dir = axisOf(f.bindingKey)
				local hit = from + dir * ((FLOOR_Y - from.Y) / dir.Y)
				local pool = poolOf(carrier)
				at[f.bindingKey] = pool.CFrame.Position
				local quad = quadOf(carrier)
				-- the ellipse's stretch: its half length over its half width, the axis's stretch unless the Beams' limit holds it
				local stretched = quad.Attachment1.Position.X / (quad.Width0 / 2)
				local expected = ConeShape.stretch(dir.X, dir.Y, dir.Z, 0, 1, 0, B.PatchStretchMax)
				return (pool.CFrame.Position - (hit + UP * lifted)).Magnitude < 1e-4
					and stretched > 1
					and math.abs(stretched - expected) <= STRETCH_TOLERANCE
					and poolShown(carrier)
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
		check(leanOk and panOk, "a leaning head's pool lies on its axis's hit, an ellipse along its lean")
		check(followed, "the pool follows the head as it pans")

		do
			-- a character under the axis: unlisted it would be the hit plane; a cast whose list holds it ends on the floor
			local CHARACTER_HEIGHT = 6
			standingY = FLOOR_Y + CHARACTER_HEIGHT
			frame = aimAll(0.25, REST.tilt + LEAN, 1)
			render:Fire(1)
			render:Fire(1)
			local onCharacter = allHeads(function(_f: ShowTypes.Fixture, carrier: any): boolean
				local y = poolOf(carrier).CFrame.Position.Y
				return math.abs(y - (FLOOR_Y + CHARACTER_HEIGHT + lifted)) < 1e-4
			end)
			check(onCharacter, "a character not in the list is the hit plane (the stand-in's ray stops on it)")
			table.insert(playerList, standingPlayer)
			playerAdded:Fire(standingPlayer)
			frame = aimAll(0.5, REST.tilt + LEAN, 1)
			render:Fire(1)
			render:Fire(1)
			check((patchesOnAxis()), "a character under a cone's axis isn't its hit plane: the pool stays on the floor")
			local coneList = casts[#casts].FilterDescendantsInstances
			check(table.find(coneList, standing) ~= nil, "the cones' raycast excludes every player's character")
			check(table.find(coneList, crowdRoot) ~= nil, "the cones' raycast excludes the venue's crowd folder")
			local streetsRoot = bodyModel(Kit.Streets.Folder)
			workspaceAdded:Fire(streetsRoot)
			frame = aimAll(0.25, REST.tilt + LEAN, 1)
			render:Fire(1)
			render:Fire(1)
			check(
				table.find(casts[#casts].FilterDescendantsInstances, streetsRoot) ~= nil,
				"the session's body folders hold Kit.Npc.BodyFolders' streets"
			)
			standingY = nil
			frame = aimAll(0.5, REST.tilt + LEAN, 1)
			render:Fire(1)
			render:Fire(1)

			-- every ribbon's far corners, from the positions alone (the mock's attachments keep no axes): its far attachment half
			-- its far width either way across the axis; each with the ribbon's length along the axis
			local function vdot(a: any, b: any): number
				return a.X * b.X + a.Y * b.Y + a.Z * b.Z
			end
			local function vcross(a: any, b: any): any
				return Vector3Mock.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
			end
			local function eachRibbon(f: ShowTypes.Fixture, carrier: any, fn: (c0: any, c1: any, length: number) -> ())
				local from, dir = axisOf(f.bindingKey)
				for _, c in carrier:GetChildren() do
					if c.ClassName == "Beam" then
						local far = carrier.CFrame * c.Attachment1.Position
						local run = far - from
						local length = vdot(run, dir)
						local across = vcross(dir, (run - dir * length).Unit) * (c.Width1 / 2)
						fn(far + across, far - across, length)
					end
				end
			end
			-- the lowest far corner of any ribbon of any head at this frame's pose
			local function lowestCorner(pose: VenueShow.Frame): number
				frame = pose
				render:Fire(1)
				render:Fire(1)
				local lowest = math.huge
				allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
					eachRibbon(f, carrier, function(c0: any, c1: any)
						lowest = math.min(lowest, c0.Y, c1.Y)
					end)
					return true
				end)
				return lowest
			end
			-- how far a corner may sit under its surface: floating-point error alone, since a shorter ribbon is written at once
			local UNDER_FLOOR = 1e-6
			-- how far the lowest corner may stay over its surface: a longer ribbon is written only once it grew ConeStep, and a corner
			-- falls at most (1 + the cone's opening per stud) per stud of its length
			local OVER_FLOOR = B.ConeStep * (1 + ConeShape.tanHalf(B.HeadAngle))
			local TILT_45 = REST.tilt + math.pi / 4
			local tiltMin = (manifest.fixtures[1].limits :: ShowTypes.Limits).tiltMin
			local POSES: { [string]: number } = { rest = REST.tilt, ["45 degrees"] = TILT_45, ["full down"] = tiltMin }
			-- studs a surface sits over the plan's floor when the cast finds one higher up, under the lowest pylon head
			local RAISED = 10
			for label, poseTilt in POSES do
				floorStub = FLOOR_Y
				local onFloor = lowestCorner(aimAll(0, poseTilt, 1))
				check(
					onFloor >= FLOOR_Y + B.PatchLift - UNDER_FLOOR and onFloor <= FLOOR_Y + B.PatchLift + OVER_FLOOR,
					`{label} over the floor: the lowest far corner is PatchLift over the floor ({onFloor - FLOOR_Y})`
				)
				floorStub = FLOOR_Y + RAISED
				local onRaised = lowestCorner(aimAll(0, poseTilt, 1))
				check(
					onRaised >= FLOOR_Y + RAISED - UNDER_FLOOR,
					`{label} over a raised surface: no far corner is under the axis's hit plane ({onRaised - FLOOR_Y - RAISED})`
				)
				floorStub = nil
				local noHit = lowestCorner(aimAll(0, poseTilt, 1))
				check(
					noHit >= FLOOR_Y + B.PatchLift - UNDER_FLOOR and noHit <= FLOOR_Y + B.PatchLift + OVER_FLOOR,
					`{label} with no hit: the cone stops PatchLift over the plan's floor, not ConeReach ({noHit - FLOOR_Y})`
				)
				check(
					allHeads(function(_, carrier: any): boolean
						return poolHidden(carrier)
					end),
					`{label} with no hit: the pool is hidden`
				)
			end
			-- a slow sweep out to the widest lean and back: each frame a ribbon's length moves less than ConeStep, and no far corner of
			-- any ribbon goes under the floor on any frame
			local SWEEP_LEAN, SWEEP_FRAMES = math.rad(88), 150
			floorStub = FLOOR_Y
			local sweepLowest = math.huge
			for i = -SWEEP_FRAMES, SWEEP_FRAMES do
				frame = aimAll(0, REST.tilt + SWEEP_LEAN * (1 - math.abs(i) / SWEEP_FRAMES), 1)
				render:Fire(1)
				allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
					eachRibbon(f, carrier, function(c0: any, c1: any)
						sweepLowest = math.min(sweepLowest, c0.Y, c1.Y)
					end)
					return true
				end)
			end
			check(
				sweepLowest >= FLOOR_Y + B.PatchLift - UNDER_FLOOR,
				`a slow sweep keeps every far corner PatchLift or more over the floor ({sweepLowest - FLOOR_Y})`
			)
			lowestCorner(aimAll(0, TILT_45, 1))
			local spreadOk = allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
				local from, dir = axisOf(f.bindingKey)
				local axisLength = (FLOOR_Y - from.Y) / dir.Y
				local shortest, longest = math.huge, 0
				eachRibbon(f, carrier, function(_, _, length: number)
					shortest, longest = math.min(shortest, length), math.max(longest, length)
				end)
				return shortest < axisLength and longest > axisLength
			end)
			check(
				spreadOk,
				"at 45 degrees each head's high ribbons run past its axis's hit and its low ones stop short of it"
			)

			-- a vertical face under the axis: the pool hides where it was, the ribbons stop on the face's plane; the floor again shows it
			local WALL_AT = 5
			frame = aimAll(0, REST.tilt + LEAN, 1)
			render:Fire(1)
			render:Fire(1)
			local beforeWall: { [string]: any } = {}
			allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
				beforeWall[f.bindingKey] = poolOf(carrier).CFrame.Position
				return true
			end)
			wallStub = WALL_AT
			frame = aimAll(0.5, REST.tilt + LEAN, 1)
			render:Fire(1)
			render:Fire(1)
			local wallHidden, wallStill, wallStops, wallReached = true, true, true, true
			allHeads(function(f: ShowTypes.Fixture, carrier: any): boolean
				wallHidden = wallHidden and poolHidden(carrier)
				wallStill = wallStill and poolOf(carrier).CFrame.Position == beforeWall[f.bindingKey]
				local from, dir = axisOf(f.bindingKey)
				local face = from + dir * WALL_AT
				local normal = Vector3Mock.new(-dir.X, 0, -dir.Z).Unit
				local nearest = math.huge
				eachRibbon(f, carrier, function(c0: any, c1: any)
					nearest = math.min(nearest, vdot(c0 - face, normal), vdot(c1 - face, normal))
				end)
				wallStops = wallStops and nearest >= -UNDER_FLOOR
				wallReached = wallReached and nearest <= OVER_FLOOR
				return true
			end)
			check(wallHidden, "a vertical hit hides the pool: its quad off")
			check(wallStill, "a vertical hit doesn't move the pool")
			check(wallStops and wallReached, "the ribbons still stop on a vertical hit's plane")
			wallStub = nil
			render:Fire(1)
			render:Fire(1)
			check((patchesOnAxis()), "a following floor hit shows the pool again, on its axis's hit")

			-- the quad follows the head's one level under reduce motion as without it: uniform at the level, level 0 hides it
			local function quadAt(level: number, label: string)
				frame = aimAll(REST.pan, REST.tilt, level)
				render:Fire(1)
				render:Fire(1)
				local shown = FixturePose.level(level, STEPS)
				local following = allHeads(function(_, carrier: any): boolean
					if shown == 0 then
						return poolHidden(carrier)
					end
					return poolShown(carrier)
						and math.abs(
								quadOf(carrier).Transparency.Keypoints - ConeShape.transparency(B.PatchT, shown)
							)
							< EPS
				end)
				check(following, `{label} at level {level}: the quad's Transparency follows the level, or it hides`)
			end
			for _, calm in { true, false } do
				localPlayer:SetAttribute(Kit.House.ReduceMotion, calm)
				local label = if calm then "reduce motion" else "full motion"
				quadAt(1, label)
				quadAt(0.5, label)
				quadAt(0, label)
			end
			localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
			frame = aimAll(REST.pan, REST.tilt, 1)
			render:Fire(1)
			render:Fire(1)

			-- the quad written only on a step: markers left in its properties stay through a still head's casts, and each step
			-- overwrites only its own
			local poolMark: any = {}
			local function markQuad(): any
				local quad = quadOf(carrierOf(key1))
				quad.Transparency, quad.Color, quad.Width0 = poolMark, poolMark, -1
				return quad
			end
			local stillQuad = markQuad()
			render:Fire(1)
			check(
				rawequal(stillQuad.Transparency, poolMark)
					and rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 == -1,
				"a still head at the same level and colour writes nothing on its quad, through its refresh's cast"
			)
			frame = aimAll(REST.pan, REST.tilt, 0.5)
			render:Fire(1)
			check(
				not rawequal(stillQuad.Transparency, poolMark)
					and rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 == -1,
				"a level step writes only the quad's Transparency"
			)
			markQuad()
			frame = aimAll(REST.pan, REST.tilt, 0.5)
			frame.accent = ACCENT_B
			render:Fire(1)
			check(
				rawequal(stillQuad.Transparency, poolMark)
					and not rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 == -1,
				"a colour step writes only the quad's Color"
			)
			markQuad()
			frame = aimAll(REST.pan, REST.tilt, 0.5)
			frame.accent = ACCENT_B
			floorStub = FLOOR_Y + 1
			render:Fire(1)
			check(
				rawequal(stillQuad.Transparency, poolMark)
					and rawequal(stillQuad.Color, poolMark)
					and stillQuad.Width0 ~= -1,
				"a moved size writes only the quad's size"
			)
			floorStub = FLOOR_Y
			frame = aimAll(REST.pan, REST.tilt, 1)
			render:Fire(1)
			render:Fire(1)

			-- a dark frame
			frame = { heads = {}, headCount = 0, room = nil, row = nil, accent = ACCENT_A, energy = 0 } :: any
			render:Fire(1)
			local darkOk = allHeads(function(_, carrier: any): boolean
				for _, c in carrier:GetChildren() do
					if c.ClassName == "Beam" and c.Enabled then
						return false
					end
				end
				return poolHidden(carrier)
			end)
			check(darkOk, "a dark frame turns every ribbon off and hides every pool")
		end
	end
end
runFarRing()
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

-- ---------------------------------------------------------------- the session's colours
localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
-- whether head 1 shows the colour on its SpotLight, its cone's ribbons and its pool's quad
local function headShows(v: ShowTypes.Vec3): boolean
	local carrier = carrierOf(key1)
	local ribbonsOk = true
	for _, c in carrier:GetChildren() do
		if c.ClassName == "Beam" then
			ribbonsOk = ribbonsOk and shows(c.Color.Color, v)
		end
	end
	return ribbonsOk and shows(quadOf(carrier).Color.Color, v) and shows(spotOf(lens1).Color, v)
end
frame = aimAll(REST.pan, REST.tilt, 1, { color = COLOURED })
render:Fire(1)
check(headShows(VIOLET), "accent A: Kit's violet on the heads, cones and patches")
frame = aimAll(REST.pan, REST.tilt, 1, { color = COLOURED })
frame.accent = ACCENT_B
render:Fire(1)
check(headShows(RED), "accent B: Kit's red on the heads, cones and patches")
do
	-- the haze and the blasts run after this frame's colours: the frame that changes the accent shows it
	local hazeTone = venue.Rave.Haze.Tone
	local hazeShown = hazeFolder:GetChildren()[1]:FindFirstChild(HazeNames.Emitter).Color.Color
	local hazeWant = {
		R = H.Color.R + (RED.x - H.Color.R) * hazeTone,
		G = H.Color.G + (RED.y - H.Color.G) * hazeTone,
		B = H.Color.B + (RED.z - H.Color.B) * hazeTone,
	}
	check(
		math.abs(hazeShown.R - hazeWant.R) <= 1 / H.Steps
			and math.abs(hazeShown.G - hazeWant.G) <= 1 / H.Steps
			and math.abs(hazeShown.B - hazeWant.B) <= 1 / H.Steps,
		"the haze takes this frame's wash, toned by the venue's Rave.Haze.Tone"
	)
	check(
		math.abs(blastCalls.wash.x - RED.x) < EPS and math.abs(blastCalls.wash.y - RED.y) < EPS,
		"the blasts see this frame's colours"
	)
	check(
		math.abs(stickCalls.wash.x - RED.x) < EPS and math.abs(stickCalls.wash.y - RED.y) < EPS,
		"the glowsticks' wash is this frame's"
	)
	frame = aimAll(REST.pan, REST.tilt, 1, { color = INTENT_WHITE })
	frame.accent = ACCENT_B
	render:Fire(1)
	check(headShows(RED), "a white intent (the cones' BASELINE white) keeps the accent on the heads, cones and patches")
	bus.headWhite[1] = true
	render:Fire(1)
	check(headShows(RED), "and so does the bus's white")
	local hitFrame: any = aimAll(REST.pan, REST.tilt, 1)
	hitFrame.accent, hitFrame.row = ACCENT_B, {}
	hitFrame.room = { lasers = { hitRays() }, hasLasers = true, strobe = 0 }
	frame = hitFrame
	render:Fire(1)
	check(headShows(WHITE), "a lit impact_white ray: Kit's white on the heads, cones and patches")
	hitFrame.room.lasers[1].rays[1].intensity = 0
	render:Fire(1)
	check(headShows(RED), "a dark impact_white ray is no hit")
	frame = laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = ACCENT, valid = true }
	end, 1, 1)
	frame.accent = ACCENT_B
	render:Fire(1)
	check(raysShow(RED), "an accent ray takes the session's accent")
	local tinted = true
	for _, key in laserKeys do
		for _, b in laserBeams(key) do
			tinted = tinted and b.Brightness == B.LaserBrightnessColour and b.LightEmission == B.LaserEmission
		end
	end
	check(tinted, `a coloured laser's Brightness is {B.LaserBrightnessColour}, its LightEmission {B.LaserEmission}`)
	frame = laserFrame(function(): RoomTypes.LaserRay
		return { x = 0, y = 0.5, intensity = 1, role = BASE, valid = true }
	end, 1, 1)
	render:Fire(1)
	check(raysShow(WHITE), "a base ray is Kit's white")
end
-- an ambient wash sample at the venue's floor: the wash reaches the bus and the heads show Kit's blue, within the level
-- steps
local function ambientFrame(): VenueShow.Frame
	local f: any = aimAll(REST.pan, REST.tilt, 1, { color = COLOURED })
	f.accent = ACCENT_B
	f.row = {}
	f.room = {
		hasWash = true,
		wash = { role = RoomNames.ColourRole.Ambient, mix = venue.Show.Arch.floor },
		hasLasers = false,
		strobe = 0,
	}
	return f
end
frame = ambientFrame()
render:Fire(1)
check(bus.wash ~= nil and headShows(BLUE), "an ambient wash gives Kit's blue on the heads, cones and patches")
localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
render:Fire(1)
check(bus.wash == nil and headShows(RED), "reduce motion turns the wash off: the accent again")
localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
render:Fire(1)
check(bus.wash ~= nil, "the wash back with reduce motion off")
tagRemoved:Fire(music)
render:Fire(1 / 60)
check(bus.wash == nil, "no music clears the bus's wash")
tagAdded:Fire(music)
render:Fire(1)
check(bus.wash ~= nil and headShows(BLUE), "the music back, the wash again")

local carriers = if conesFolder ~= nil then conesFolder:GetChildren() else {}
local pools = {}
for _, c in carriers do
	table.insert(pools, poolOf(c))
end
local hazeBoxes = if hazeFolder ~= nil then hazeFolder:GetChildren() else {}
check(blastCalls.frame > 0 and blastCalls.idle > 0, "the session steps the blasts each frame, with music and without")
check(blastCalls.stop == 0, "the blasts run until the session stops")
s.scope:clean()
check(blastCalls.stop == 1, "the session's stop stops the blasts")
s.release()
check(stickCalls.clear == 1, "stop clears the glowsticks' wash")
check(rigModel:GetAttribute(SWELL_ATTR) == nil, "the session's stop unsets the rig's Swell")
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
for _, pool in pools do
	gone = gone and not pool:IsDescendantOf(Mock.workspace) and table.find(lastMoved, pool) == nil
end
check(gone and #pools == #carriers, "stop destroys every cone, its pool and the folder, and moves none of them")
check(live(render) == 0 and live(tagAdded) == 0 and live(tagRemoved) == 0, "stop disconnects the frame and the tags")
check(live(added) == 0 and live(removing) == 0, "stop disconnects the rig's signals")
check(VenueShows.of(venue.Id) == nil and stopped == 1, "stop clears the VenueShows entry and stops the warm-up")
check(allAtBuilt() and spotOf(lens1).Enabled == false, "stop rests the rig as built")
check(next(bus.heads) == nil and next(bus.headWhite) == nil, "stop clears the bus's heads")
check(bus.wash == nil, "stop clears the bus's wash")

do
	-- a venue with no Plan: warned once, no cones (and no haze, its own warning)
	Mock.clearWarnings()
	local noPlan: any = table.clone(venue)
	noPlan.Plan = nil
	local bare = VenueRigSession.start({
		rig = rigModel,
		venueId = noPlan.Id,
		venue = noPlan,
		show = handle,
		bus = bus,
		track = SoundNames.Attr.Track,
		warn = record,
	})
	render:Fire(1)
	local noCones = 0
	for _, message in Mock.warnings do
		noCones += if string.find(message, "draws no cones", 1, true) ~= nil then 1 else 0
	end
	check(noCones == 1, `a venue with no Plan warns once that it draws no cones ({noCones})`)
	check(
		Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder) == nil,
		"a venue with no Plan makes no cones' folder"
	)
	bare.scope:clean()
	bare.release()
end
-- a venue with no PatchImage: warned once, its ribbons with no pool, and it cleans up as any other
Mock.clearWarnings()
local noImage: any = table.clone(venue)
noImage.Beams = table.clone(venue.Beams)
noImage.Beams.PatchImage = ""
local plain = VenueRigSession.start({
	rig = rigModel,
	venueId = noImage.Id,
	venue = noImage,
	show = handle,
	bus = bus,
	track = SoundNames.Attr.Track,
	warn = record,
})
frame = aimAll(REST.pan, REST.tilt, 1)
render:Fire(1)
render:Fire(1)
frame = aimAll(0.5, REST.tilt + LEAN, 1)
render:Fire(1)
local noPools = 0
for _, message in Mock.warnings do
	noPools += if string.find(message, "draw no floor pools", 1, true) ~= nil then 1 else 0
end
check(noPools == 1, `a venue with no PatchImage warns once that it draws no pools ({noPools})`)
local plainFolder = Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
local plainCarriers = if plainFolder ~= nil then plainFolder:GetChildren() else {}
local plainOk = #plainCarriers == #manifest.fixtures
for _, carrier in plainCarriers do
	plainOk = plainOk and poolOf(carrier) == nil
end
check(plainOk, "a venue with no PatchImage has its cones and no pool part on any")
local plainLit = 0
for _, c in plainFolder:FindFirstChild(key1):GetChildren() do
	plainLit += if c.ClassName == "Beam" and c.Enabled then 1 else 0
end
check(plainLit == B.ConeBeams, `its cone's ribbons still draw ({plainLit})`)
plain.scope:clean()
plain.release()
check(
	Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder) == nil,
	"a venue with no PatchImage cleans up its cones"
)

-- ---------------------------------------------------------------- the LED strips and bars (the session's)
local SN = StadiumStrips.Names
check(SN.ShowDomain == SeoulNames.Attr.ShowDomain, "StadiumStrips' ShowDomain is SeoulNames'")
check(SN.ShowSample == SeoulNames.Attr.ShowSample, "StadiumStrips' ShowSample is SeoulNames'")
check(#rigRuns == #SeoulShowPlan.Production.ArchDomains, `every rig run is tagged ({#rigRuns})`)

local D = Kit.Detail
local FX = handle.fixtures
local BAR_KEY = FX.bars.key
type Lit = { part: any, key: string, col: number, built: number, colour: any }
local function litOf(part: any, key: string, col: number): Lit
	return { part = part, key = key, col = col, built = part.Transparency, colour = part.Color }
end
local strips: { Lit } = {}
for _, run in rigRuns do
	for _, d in run:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute(SN.ShowDomain) ~= nil then
			table.insert(strips, litOf(d, d:GetAttribute(SN.ShowDomain), d:GetAttribute(SN.ShowSample)))
		end
	end
end
local bars: { Lit } = {}
for key, sample in FX.bars.samples do
	local lens = models[key]:FindFirstChild(R.Lens)
	table.insert(bars, litOf(lens, BAR_KEY, sample))
end
check(#strips > 0 and type(strips[1].built) == "number", `the rig's strips ({#strips})`)
check(#bars == 24 and type(bars[1].built) == "number", `the rig's bars' lenses ({#bars})`)
local reveals: { Lit } = {}
for _, m in revealModels do
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(reveals, litOf(d, REVEALS.key, REVEALS.samples[m.Name]))
		end
	end
end
check(StadiumRigNames.StadiumSection == SeoulNames.Models.Stadium, "StadiumRigNames' StadiumSection is SeoulNames'")
check(#revealModels == 10, `every reveal row names a Stadium section model ({#revealModels})`)
-- Stage's facets per station times its rows per facet, the generator's: seoul_stadium_stage's check says the same
check(#reveals == 180, `the reveals' parts ({#reveals})`)
-- each underside line with the side strip nearest it, found here over every strip
local function stripNear(part: any): Lit
	local at, best, found = part.CFrame.Position, math.huge, strips[1]
	for _, l in strips do
		local q = l.part.CFrame.Position
		local d = (at.X - q.X) ^ 2 + (at.Z - q.Z) ^ 2
		if d < best then
			best, found = d, l
		end
	end
	return found
end
local lines: { Lit } = {}
local lineStrip: { [any]: Lit } = {}
for _, part in lineParts do
	local neighbour = stripNear(part)
	lineStrip[part] = neighbour
	table.insert(lines, litOf(part, neighbour.key, neighbour.col))
end
check(lineChunk ~= nil and #lineParts > 0, `the Frame's chunk holds the rings' underside lines ({#lineParts})`)
check(#lineChunk:GetChildren() == #lineParts, "every part of the chunk is a Neon line")
check(otherNeon == 0, `the Frame's only other Neon parts are in Columns ({otherNeon})`)
check(#cornerParts > 0, `the Frame's column-corner strips ({#cornerParts})`)
local cornerBuilt: { [any]: { t: number, c: any } } = {}
for _, part in cornerParts do
	cornerBuilt[part] = { t = part.Transparency, c = part.Color }
end
local function cornersAtBuilt(): boolean
	for part, b in cornerBuilt do
		if part.Transparency ~= b.t or not rawequal(part.Color, b.c) then
			return false
		end
	end
	return true
end
-- every ring piece's side strip has a line: no ring's lines fall to another ring's strips
local stripsUsed: { [any]: boolean } = {}
for _, l in lines do
	stripsUsed[lineStrip[l.part]] = true
end
local usedCount = 0
for _ in stripsUsed do
	usedCount += 1
end
check(usedCount == #strips, `every side strip has a line nearest it ({usedCount} of {#strips})`)
local allLit = table.clone(strips)
table.move(bars, 1, #bars, #allLit + 1, allLit)
table.move(reveals, 1, #reveals, #allLit + 1, allLit)
table.move(lines, 1, #lines, #allLit + 1, allLit)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < EPS
end
local function ledT(on: number): number
	return D.LED_DIM * (1 - on)
end
local function litAtBuilt(list: { Lit }): boolean
	for _, l in list do
		if l.part.Transparency ~= l.built or l.part.Color.R ~= l.colour.R or l.part.Color.B ~= l.colour.B then
			return false
		end
	end
	return true
end
-- a sample's level and accent share in the stubbed frame
local function levelAt(k: number, col: number, scale: number): number
	return math.clamp(scale * (0.3 + 0.01 * k + 0.01 * col), 0, 1)
end
local function shareAt(col: number, share: number): number
	return if col % 2 == 0 then share else 0
end
-- a frame with a room row: every fixture's domain at levelAt, its shares at shareAt
local function roomFrame(scale: number, share: number, accent: any): any
	local arch = {}
	for k, f in FX.led.LedWalls do
		local levels, shares = {}, {}
		for col = 1, f.cols do
			levels[col], shares[col] = levelAt(k, col, scale), shareAt(col, share)
		end
		arch[k] = { domainId = f.domainId, levels = levels, accentShares = shares }
	end
	local out = headsFrame(function(x: ShowTypes.Fixture): ShowTypes.FixtureIntent
		return { fixtureId = x.id, intensity = 0, valid = true } :: any
	end) :: any
	out.room = {
		arch = arch,
		lasers = {},
		hasArch = true,
		hasLasers = false,
		hasWash = false,
		hasAtmosphere = false,
		strobe = 0,
	}
	out.row = {}
	out.accent = accent
	out.energy = 0.5
	return out
end
local keyIndex: { [string]: number } = {}
for k, f in FX.led.LedWalls do
	keyIndex[f.key] = k
end
local function showsLevels(list: { Lit }, scale: number): boolean
	for _, l in list do
		if not near(l.part.Transparency, ledT(levelAt(keyIndex[l.key], l.col, scale))) then
			return false
		end
	end
	return true
end
-- whether every part shows its built colour lerped toward the accent by t
local function showsTint(list: { Lit }, t: number, accent: ShowTypes.Vec3): boolean
	for _, l in list do
		local c, b = l.part.Color, l.colour
		if not near(c.R, b.R + (accent.x - b.R) * t) or not near(c.B, b.B + (accent.z - b.B) * t) then
			return false
		end
	end
	return true
end
local function startLeds(v: any, h: any): any
	return VenueRigSession.start({
		rig = rigModel,
		venueId = v.Id,
		venue = v,
		show = h,
		bus = bus,
		track = SoundNames.Attr.Track,
		warn = record,
	})
end

-- whether the venue's bus holds the stubbed frame's arch: exactly the walls' keys, each its levels on every row
local function busHoldsArch(scale: number): boolean
	local held = bus.led
	if held == nil then
		return false
	end
	local keys = 0
	for _ in held do
		keys += 1
	end
	if keys ~= #FX.led.LedWalls then
		return false
	end
	for k, f in FX.led.LedWalls do
		local list = held[f.key]
		if list == nil or #list ~= f.cols * f.rows then
			return false
		end
		for row = 1, f.rows do
			for col = 1, f.cols do
				if not near(list[(row - 1) * f.cols + col], levelAt(k, col, scale)) then
					return false
				end
			end
		end
	end
	return true
end
-- a stubbed room frame with an ambient wash at the venue's floor too
local function washedFrame(): any
	local out = roomFrame(1, 0, ACCENT_A)
	out.room.hasWash = true
	out.room.wash = { role = RoomNames.ColourRole.Ambient, mix = venue.Show.Arch.floor }
	return out
end
-- whether every room field the stadium has is written from washedFrame, at no strobe
local function busWritten(): boolean
	return busHoldsArch(1) and bus.wash ~= nil and bus.strobe == false
end
local function busClear(): boolean
	return bus.led == nil and bus.wash == nil and bus.strobe == nil and bus.vip == nil
end

localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
Mock.clearWarnings()
local function warnedWith(text: string): number
	local n = 0
	for _, message in Mock.warnings do
		n += if string.find(message, text, 1, true) ~= nil then 1 else 0
	end
	return n
end
local builtStrips = litAtBuilt(allLit)
check(builtStrips, "before the session every strip and bar is as built")
local leds = startLeds(venue, handle)
check(
	warnedWith("RoomLed") == 0,
	`the LED writer warns nothing of the stadium's missing Glass and Leak ({Mock.warnings[1]})`
)
check(warnedWith("RoomVip") == 0, `the VIP writer warns nothing of the stadium's missing inlay ({Mock.warnings[1]})`)
check(warnedWith("no module turns") == 0, "the family check warns nothing: every stadium family has its module")

do
	-- a frame's arch moves every strip and bar by level, and the accent colours every one whatever its share
	music.TimePosition = 20
	frame = roomFrame(1, 0.5, ACCENT_A)
	render:Fire(1 / 60)
	check(showsLevels(strips, 1), "a frame's arch moves every strip's Transparency by its level")
	check(showsLevels(bars, 1), "a frame's arch moves every bar's Lens Transparency by its level")
	check(showsLevels(reveals, 1), "a frame's arch moves every reveal part's Transparency by its level")
	check(showsLevels(lines, 1), "a frame's arch moves every underside line by its nearest strip's sample")
	check(busHoldsArch(1), "the frame's arch levels are on the venue's bus.led")
	check(bus.strobe == false, "a frame with a row and no strobe gives the venue's bus.strobe false")
	check(bus.vip == nil, "the stadium's bus.vip stays nil: it has no inlay")
	local withNeighbour = true
	for _, l in lines do
		withNeighbour = withNeighbour and near(l.part.Transparency, lineStrip[l.part].part.Transparency)
	end
	check(withNeighbour, "every underside line's Transparency is its neighbour strip's")
	check(showsTint(strips, 1, VIOLET), "the strips take the accent, whatever the shares")
	check(showsTint(bars, 1, VIOLET), "the bars take the accent")
	check(showsTint(reveals, 1, VIOLET), "the reveals take the accent")
	check(showsTint(lines, 1, VIOLET), "the underside lines take the accent")
	frame = roomFrame(0.5, 0.5, ACCENT_A)
	render:Fire(1 / 60)
	check(showsLevels(allLit, 0.5), "the next frame's levels move them again")
	-- an unchanged step writes no Color: a marker left in the Color stays
	local mark = lerpable({ R = 9, G = 9, B = 9 })
	local marked = strips[1]
	marked.part.Color = mark
	render:Fire(1 / 60)
	check(rawequal(marked.part.Color, mark), "an unchanged step writes no Color")
	marked.part.Color = lerpable(marked.colour)
	frame = roomFrame(0.5, 0.5, ACCENT_B)
	render:Fire(1 / 60)
	check(showsTint(strips, 1, RED), "an accent change repaints the strips")
	check(showsTint(bars, 1, RED), "an accent change repaints the bars")
	check(showsTint(lines, 1, RED), "an accent change repaints the underside lines")
	frame = roomFrame(0.5, 0, ACCENT_A)
	render:Fire(1 / 60)
	check(showsTint(bars, 1, VIOLET), "a frame with no share takes the accent as well")
	local flashFrame = roomFrame(0.5, 0, ACCENT_A)
	flashFrame.room.strobe = 0.5
	frame = flashFrame
	render:Fire(1 / 60)
	check(showsTint(allLit, 1, WHITE), "the room's strobe strength: every part goes Kit's white on the hit")
	check(bus.strobe == true, "the room's strobe strength gives the venue's bus.strobe true")
	check(showsTint(reveals, 1, WHITE), "a reveal goes white on the hit, not its built colour")
	frame = roomFrame(0.5, 0, ACCENT_A)
	render:Fire(1 / 60)
	check(showsTint(allLit, 1, VIOLET), "the hit over: the accent again")
	frame = aimAll(0, 0, 1) :: any
	render:Fire(1 / 60)
	check(showsTint(allLit, 0, VIOLET), "no room: the built colour")
	check(busClear(), "no room: no room field on the venue's bus")
end
-- BASELINE: a room but no row, the wall's own pattern and lift in the accent, moving with the song
local baseline = aimAll(0, 0, 1) :: any
baseline.energy = 1
baseline.room = { arch = {}, lasers = {}, hasArch = false, hasLasers = false, hasWash = false, strobe = 0 }
frame = baseline
-- a long frame eases the level all the way, so the wall's lift is at its peak
render:Fire(100)
local TURN = 2 * math.pi
local function showsWave(t: number): boolean
	for _, l in allLit do
		local cols = FX.led.LedWalls[keyIndex[l.key]].cols
		local wave = (1 + math.cos(TURN * (t / D.LED_WAVE - l.col / cols))) / 2
		if not near(l.part.Transparency, ledT(wave * D.LED_PEAK)) then
			return false
		end
	end
	return true
end
-- inside the wave's window (the patterns' second, LED_MODE seconds each)
local T1, T2 = D.LED_MODE * 1.25, D.LED_MODE * 1.25 + D.LED_WAVE * 0.3
music.TimePosition = T1
render:Fire(1 / 60)
check(showsWave(T1), "a BASELINE frame runs the wall's own pattern and lift on every strip and bar")
local firstT = strips[1].part.Transparency
music.TimePosition = T2
render:Fire(T2 - T1)
check(showsWave(T2) and not near(firstT, strips[1].part.Transparency), "BASELINE moves them with the song")
check(showsTint(allLit, 1, VIOLET), "BASELINE shows the accent")

do
	local function stripSection()
		-- reduce motion: every part steady at LedPeak, in the accent, whatever the frame or the song's time
		localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
		local held = true
		for _, f in { baseline, roomFrame(1, 1, ACCENT_A) } do
			frame = f
			for _, t in { T1, T2, D.LED_MODE * 2.5 } do
				music.TimePosition = t
				render:Fire(1 / 60)
				for _, l in allLit do
					held = held and near(l.part.Transparency, ledT(D.LED_PEAK))
				end
			end
		end
		check(held, "reduce motion holds every strip and bar steady at LedPeak")
		check(showsTint(allLit, 1, VIOLET), "reduce motion shows the accent")
		local function staffCueChecks()
			-- reduce motion clears the room's fields, at any level the heads report; they come back at every other level
			local levelOf = levelsSeen.level
			levelsSeen.level = function(): string?
				return ClubRave.RAVE
			end
			frame = washedFrame()
			render:Fire(1 / 60)
			check(busClear(), "reduce motion leaves wash, LED and strobe off the bus, whatever the heads' level")
			local calmHeld = true
			for _, l in allLit do
				calmHeld = calmHeld and near(l.part.Transparency, ledT(D.LED_PEAK))
			end
			check(calmHeld, "reduce motion holds the strips at LedPeak with the bus clear")
			localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
			render:Fire(1 / 60)
			check(busWritten(), "at the heads' Rave the wash, LED and strobe are on the venue's bus")
			check(showsLevels(allLit, 1), "at the heads' Rave the strips show the bus's levels")
			levelsSeen.level = levelOf
			render:Fire(1 / 60)
			check(busWritten(), "with no heads' level (Club) they are on the venue's bus")

			-- a part streaming out goes back as built and is rebound when it returns
			local out1, run1 = strips[1], rigRuns[1]
			for _, l in strips do
				if l.part:IsDescendantOf(run1) then
					out1 = l
					break
				end
			end
			frame = roomFrame(1, 1, ACCENT_A)
			render:Fire(1 / 60)
			run1.DescendantRemoving:Fire(out1.part)
			check(litAtBuilt({ out1 }), "a strip part streaming out goes back as built")
			render:Fire(1 / 60)
			check(litAtBuilt({ out1 }), "a part streamed out isn't written")
			run1.DescendantAdded:Fire(out1.part)
			render:Fire(1 / 60)
			check(showsLevels({ out1 }, 1), "a strip part streaming back is rebound")
			-- a whole run
			fixtureRemoved:Fire(run1)
			check(
				litAtBuilt({ out1 }) and live(run1.DescendantAdded) == 0,
				"a run streaming out goes back as built, its signals off"
			)
			render:Fire(1 / 60)
			fixtureAdded:Fire(run1)
			render:Fire(1 / 60)
			check(showsLevels({ out1 }, 1) and live(run1.DescendantAdded) == 1, "a run streaming back is bound again")
			-- a bar's lens
			local lensOut = bars[1]
			removing:Fire(lensOut.part)
			check(litAtBuilt({ lensOut }), "a bar's lens streaming out goes back as built")
			render:Fire(1 / 60)
			check(litAtBuilt({ lensOut }), "a lens streamed out isn't written")
			added:Fire(lensOut.part)
			render:Fire(1 / 60)
			check(showsLevels({ lensOut }, 1), "a bar's lens streaming back is rebound")
			-- a Reveal model streams whole, as a child of the section
			do
				local m = revealModels[1]
				local out: { Lit } = {}
				for _, l in reveals do
					if l.part:IsDescendantOf(m) then
						table.insert(out, l)
					end
				end
				stadiumRemoved:Fire(m)
				check(litAtBuilt(out), "a reveal model streaming out goes back as built")
				render:Fire(1 / 60)
				check(litAtBuilt(out), "a reveal model streamed out isn't written")
				check(live(m.DescendantAdded) == 0, "a reveal model streamed out keeps no connection")
				stadiumAdded:Fire(m)
				render:Fire(1 / 60)
				check(showsLevels(out, 1), "a reveal model streaming back is rebound")
			end
			-- an underside line alone, its whole chunk, and a line while its side strip is away
			do
				local one = lines[1]
				frameModel.DescendantRemoving:Fire(one.part)
				check(litAtBuilt({ one }), "an underside line streaming out goes back as built")
				render:Fire(1 / 60)
				check(litAtBuilt({ one }), "an underside line streamed out isn't written")
				frameModel.DescendantAdded:Fire(one.part)
				render:Fire(1 / 60)
				check(showsLevels({ one }, 1), "an underside line streaming back is rebound on its sample")
				frameModel.DescendantRemoving:Fire(lineChunk)
				for _, l in lines do
					frameModel.DescendantRemoving:Fire(l.part)
				end
				check(litAtBuilt(lines), "the underside chunk streaming out goes back as built")
				render:Fire(1 / 60)
				check(litAtBuilt(lines), "the underside chunk streamed out isn't written")
				frameModel.DescendantAdded:Fire(lineChunk)
				for _, l in lines do
					frameModel.DescendantAdded:Fire(l.part)
				end
				render:Fire(1 / 60)
				check(showsLevels(lines, 1), "the underside chunk streaming back is rebound on the same samples")
				local away = lineStrip[one.part]
				away.part.Parent.DescendantRemoving:Fire(away.part)
				render:Fire(1 / 60)
				check(showsLevels({ one }, 1), "a line keeps its sample while its side strip is away")
				away.part.Parent.DescendantAdded:Fire(away.part)
				render:Fire(1 / 60)
				check(showsLevels({ one, away }, 1), "the side strip back, both move together")
			end
			check(cornersAtBuilt(), "the column-corner strips never change while the show runs")
			-- no music: every part as built, with the rig
			tagRemoved:Fire(music)
			render:Fire(1 / 60)
			check(litAtBuilt(allLit), "no music leaves every strip and bar as built")
			tagAdded:Fire(music)
			render:Fire(1 / 60)
			check(showsLevels(allLit, 1), "the music back, they move again")
			check(cueCalls.clear >= 1, "no music clears the staff's cue")
			-- a staff cue's strips: full or dark in place of the room's levels, the room's again the next frame
			local function allAt(t: number): boolean
				for _, l in allLit do
					if not near(l.part.Transparency, t) then
						return false
					end
				end
				return true
			end
			cueCalls.over = { dark = false, lit = true }
			render:Fire(1 / 60)
			check(allAt(ledT(D.LED_PEAK)), "a cue's lit holds every strip, bar and reveal full")
			local beforeCueTint = frame
			local cueFlash = roomFrame(0.5, 0, ACCENT_A)
			cueFlash.room.strobe = 0.5
			frame = cueFlash
			render:Fire(1 / 60)
			check(
				allAt(ledT(D.LED_PEAK)) and showsTint(allLit, 1, VIOLET),
				"a cue's lit holds the accent through the room's flash"
			)
			frame = beforeCueTint
			cueCalls.over = { dark = false, lit = false }
			render:Fire(1 / 60)
			check(allAt(ledT(0)), "a cue's unlit holds every strip, bar and reveal dark")
			cueCalls.over = nil
			render:Fire(1 / 60)
			check(showsLevels(allLit, 1), "the cue over, the room's levels again")
			do
				-- every head, cone, laser and wash light's level now
				local function levelsNow(): { any }
					local out: { any } = {}
					local function take(root: any)
						for _, d in root:GetDescendants() do
							if d.ClassName == "Beam" or d.ClassName == "SpotLight" then
								table.insert(out, d.Enabled)
								table.insert(out, d.Brightness)
								table.insert(out, d.Transparency or false)
							end
						end
					end
					take(rigModel)
					local drawnCones = Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
					if drawnCones ~= nil then
						take(drawnCones)
					end
					return out
				end
				local function changes(a: { any }, b: { any }): number
					local n = 0
					for i, v in a do
						n += if v ~= b[i] then 1 else 0
					end
					return n
				end
				-- a frame with the room's levels whose heads and lasers stand at level
				local function pulsing(level: number): any
					local f = roomFrame(1, 0, ACCENT_A)
					local aimed: any = aimAll(0, 0, level)
					f.heads, f.headCount = aimed.heads, aimed.headCount
					f.room.lasers = (laserFrame(function(k: number): RoomTypes.LaserRay
						return { x = restX(k), y = 0.5, intensity = level, role = BASE, valid = true }
					end, 1, level) :: any).room.lasers
					f.room.hasLasers = true
					return f
				end
				local pulseUp, pulseDown = pulsing(1), pulsing(0.25)
				frame = pulseUp
				render:Fire(1 / 60)
				local was = levelsNow()
				frame = pulseDown
				render:Fire(1 / 60)
				check(
					changes(was, levelsNow()) > 0,
					"with no cue the frames' pulse changes the heads' and lasers' levels"
				)

				local cap = venue.Show.Flash.MaxRate
				local cueAt = 2000
				local span = ClubLightsConfig.Span[ClubLightsNames.Kind.Strobe]
				local cueAttrs: { [string]: any } = {
					[ClubLightsNames.Attr.Kind] = ClubLightsNames.Kind.Strobe,
					[ClubLightsNames.Attr.At] = cueAt,
					[ClubLightsNames.Attr.Until] = cueAt + span,
				}
				local function cueRead(name: string): unknown
					return cueAttrs[name]
				end
				local rules = StadiumLightsRules.new({
					flashGap = 1 / cap,
					flashOn = D.FLASH_ON,
					beat = venue.Rave.NominalBeat,
					params = nil,
					projectors = nil,
					warn = function() end,
				})
				StadiumLightsRules.read(rules, cueRead)
				local heldLevels = levelsNow()
				local levelChanges, flashCount, litBefore = 0, 0, false
				local burstFrames = 240
				for i = 0, burstFrames - 1 do
					local now = cueAt + span * i / burstFrames
					frame = if i % 2 == 0 then pulseUp else pulseDown
					cueCalls.over = StadiumLightsRules.step(rules, TRACK, 20, false, now, cueRead)
					render:Fire(span / burstFrames)
					local levels = levelsNow()
					levelChanges += changes(heldLevels, levels)
					heldLevels = levels
					local litNow = near(strips[1].part.Transparency, ledT(D.LED_PEAK))
					flashCount += if litNow and not litBefore then 1 else 0
					litBefore = litNow
				end
				cueCalls.over = nil
				check(levelChanges == 0, `a STROBE BURST changes no head, cone or laser level ({levelChanges})`)
				check(
					flashCount > 0 and flashCount / span <= cap,
					`the strips flash within the cap ({flashCount} in {span} s)`
				)
				frame = roomFrame(1, 1, ACCENT_A)
				render:Fire(1 / 60)
				check(showsLevels(allLit, 1), "the burst over, the room's levels again")
			end
		end
		staffCueChecks()
		-- the stadium's tower lines have no parts in this rig, so their fixtures are the one thing StadiumStrips says
		local TOWER_GAP = `{#SeoulShowPlan.Towers.ArchDomains} of `
		local noWarn = true
		for _, message in Mock.warnings do
			local towerGap = string.find(message, TOWER_GAP, 1, true) ~= nil
				and string.find(message, "LED fixtures have no part yet", 1, true) ~= nil
			noWarn = noWarn and (towerGap or string.find(message, "StadiumStrips", 1, true) == nil)
		end
		check(noWarn, `the rig's runs and bars warn nothing ({Mock.warnings[1]})`)

		-- stop: Transparency and Color as built, nothing left connected
		local cueStops = cueCalls.stop
		frame = washedFrame()
		render:Fire(1 / 60)
		check(busWritten(), "before stop the room's fields are on the venue's bus")
		tagRemoved:Fire(music)
		render:Fire(1 / 60)
		check(busClear(), "no music clears the room's fields")
		tagAdded:Fire(music)
		render:Fire(1 / 60)
		check(busWritten(), "the music back, the room's fields again")
		leds.scope:clean()
		leds.release()
		check(busClear(), "stop clears the room's fields")
		check(cueCalls.stop == cueStops + 1, "stop stops the staff's cues")
		check(litAtBuilt(allLit), "stop restores every strip's and bar's Transparency and Color")
		check(cornersAtBuilt(), "the column-corner strips are as built after stop")
		check(
			live(frameModel.DescendantAdded) == 0 and live(frameModel.DescendantRemoving) == 0,
			"stop disconnects the Frame's signals"
		)
		check(live(fixtureAdded) == 0 and live(fixtureRemoved) == 0, "stop disconnects the fixture tag")
		local runsOff = true
		for _, run in rigRuns do
			runsOff = runsOff and live(run.DescendantAdded) == 0 and live(run.DescendantRemoving) == 0
		end
		check(
			runsOff and live(added) == 0 and live(removing) == 0,
			"stop disconnects every run's and the rig's signals"
		)
		check(live(stadiumAdded) == 0 and live(stadiumRemoved) == 0, "stop disconnects the Stadium section's signals")

		-- runs anywhere: a tagged model outside the rig and a tagged part alone, on a rig that holds none of them
		local function outsidePart(parent: any, domain: any, sample: any): any
			local part = Mock.new("Part")
			part.Name = "Part"
			part.Transparency = 0
			part.Color = lerpable(Kit.LightColorLed)
			part:SetAttribute(SN.ShowDomain, domain)
			part:SetAttribute(SN.ShowSample, sample)
			part.Parent = parent
			return part
		end
		local WALL1 = FX.led.LedWalls[1]
		local function tower(venueId: string): any
			local m = Mock.new("Model")
			m.Name = "TowerRun"
			m:AddTag(VenueNames.Tag.Fixture)
			m:SetAttribute(VenueNames.Attr.Venue, venueId)
			runSignals(m)
			m.Parent = Mock.workspace
			return m
		end
		local emptyRig = Mock.new("Model")
		emptyRig.DescendantAdded, emptyRig.DescendantRemoving = signal(), signal()
		local towerRun = tower(venue.Id)
		local towerPart = outsidePart(towerRun, WALL1.domainId, 1)
		local foreign = tower("elsewhere")
		local foreignPart = outsidePart(foreign, WALL1.domainId, 1)
		local linePart = outsidePart(Mock.workspace, WALL1.domainId, 2)
		linePart:AddTag(VenueNames.Tag.Fixture)
		linePart:SetAttribute(VenueNames.Attr.Venue, venue.Id)
		Mock.clearWarnings()
		local towerScope = Scope.new()
		local look = {
			dim = D.LED_DIM,
			ledMode = D.LED_MODE,
			ledWave = D.LED_WAVE,
			ledBright = Kit.Light.ClubLedWall.Brightness,
			ledBase = D.LED_BASE,
			ledPeak = D.LED_PEAK,
			ledKnee = D.LED_KNEE,
		}
		local function stripsOver(rigOf: any, walls: { any }, barsOf: any): any
			return StadiumStrips.new({
				venueId = venue.Id,
				rig = rigOf,
				walls = walls,
				bars = barsOf,
				look = look,
				accents = { [ACCENT_A] = Kit.LightColorUv, [ACCENT_B] = Kit.ClubLife.Rave.RedLight },
				colorSteps = venue.Rave.ColorSteps,
				watch = RigWatch.new(rigOf, towerScope),
				scope = towerScope,
				warn = record,
			})
		end
		do
			-- the rig's run fixtures: these strips bind no bars
			local runWalls = table.clone(FX.led.LedWalls)
			table.remove(runWalls, keyIndex[REVEALS.key])
			table.remove(runWalls, keyIndex[BAR_KEY])
			local towerStrips = stripsOver(emptyRig, runWalls, nil)
			local levels: { [string]: { number } } = {}
			local function fullLevels(on: number)
				for _, f in FX.led.LedWalls do
					levels[f.key] = table.create(f.cols, on)
				end
			end
			fullLevels(1)
			local parts0, runs0 = StadiumStrips.counts(towerStrips)
			check(runs0 == #rigRuns + 2, `every tagged run of the venue is held, wherever it stands ({runs0})`)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
			check(
				parts0 == #strips + 2 and towerPart.Transparency == 0,
				"a tagged model outside the rig and a tagged part are bound"
			)
			check(near(linePart.Transparency, 0) and foreignPart.Transparency == 0, "another venue's run is left alone")
			fullLevels(0.5)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
			check(
				near(towerPart.Transparency, ledT(0.5)),
				"a tagged model outside the rig moves with its domain's level"
			)
			check(near(linePart.Transparency, ledT(0.5)), "a tagged part alone moves with its domain's level")
			check(near(strips[1].part.Transparency, ledT(0.5)), "the rig's runs bind with no rig to look under")
			check(foreignPart.Transparency == 0, "another venue's part stays as built")
			-- a hit lifts the strips: the room's levels held at least LED_PEAK times the hit, and a louder level kept
			fullLevels(0)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, 1)
			check(near(towerPart.Transparency, ledT(D.LED_PEAK)), "a hit lifts a dark panel to LED_PEAK")
			fullLevels(0)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, 0)
			check(near(towerPart.Transparency, ledT(0)), "with the hit gone it's the room's level again")
			fullLevels(0.9)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, 1)
			check(near(towerPart.Transparency, ledT(0.9)), "a level over LED_PEAK stays its own")
			fullLevels(0.5)
			local late = tower(venue.Id)
			local latePart = outsidePart(late, WALL1.domainId, 3)
			fixtureAdded:Fire(late)
			local arrived = outsidePart(late, WALL1.domainId, 4)
			late.DescendantAdded:Fire(arrived)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
			check(
				near(latePart.Transparency, ledT(0.5)) and near(arrived.Transparency, ledT(0.5)),
				"a run tagged later and a part arriving in it are taken"
			)
			check(
				#Mock.warnings == 1 and string.find(Mock.warnings[1], TOWER_GAP, 1, true) ~= nil,
				`good runs warn only of the tower lines' fixtures with no part yet ({Mock.warnings[1]})`
			)

			-- a tower-line domain (Towers.ArchDomains): a Fixture-tagged model outside the rig, parts named Part
			local TOWER_ID = SeoulShowPlan.Towers.ArchDomains[1].id
			local TOWER_FX = nil
			for _, f in FX.led.LedWalls do
				if f.domainId == TOWER_ID then
					TOWER_FX = f
				end
			end
			check(TOWER_FX ~= nil, "SeoulRoom.fixtures covers a tower-line domain")
			if TOWER_FX ~= nil then
				local lineRun = tower(venue.Id)
				local linePieces = outsidePart(lineRun, TOWER_FX.domainId, 1)
				fixtureAdded:Fire(lineRun)
				fullLevels(0.5)
				StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
				check(near(linePieces.Transparency, ledT(0.5)), "a tower-line part moves with its domain's level")
				local base = linePieces.Color
				StadiumStrips.write(towerStrips, nil, 1, ACCENT_A, 0, false, 0)
				check(
					near(linePieces.Color.R, VIOLET.x) and near(linePieces.Color.B, VIOLET.z),
					"a tower-line part takes the accent at a full share"
				)
				check(
					not near(base.R, linePieces.Color.R) or not near(base.B, linePieces.Color.B),
					"the tint changed its Color"
				)
			end

			-- bad attributes warn once and crash nothing
			Mock.clearWarnings()
			local bad = tower(venue.Id)
			local badParts = {
				outsidePart(bad, WALL1.domainId, WALL1.cols + 1),
				outsidePart(bad, WALL1.domainId, 0),
				outsidePart(bad, WALL1.domainId, "one"),
				outsidePart(bad, "no.such.domain", 1),
				outsidePart(bad, "no.other.domain", 1),
			}
			fixtureAdded:Fire(bad)
			StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
			local badStay = true
			for _, part in badParts do
				badStay = badStay and part.Transparency == 0
			end
			check(badStay, "a part with bad attributes stays as built")
			check(
				warnedWith("outside its domain") == 1,
				`a sample outside its domain warns once ({warnedWith("outside its domain")})`
			)
			check(warnedWith("bad ShowDomain") == 1, `a bad attribute warns once ({warnedWith("bad ShowDomain")})`)
			check(
				warnedWith("no LED fixture") == 1,
				`a domain with no fixture warns once ({warnedWith("no LED fixture")})`
			)
			towerScope:clean()
			StadiumStrips.rest(towerStrips)
			check(
				towerPart.Transparency == 0 and strips[1].part.Transparency == strips[1].built,
				"rest puts them all back"
			)

			-- the underside lines on a small stand-in: a Frame arriving late, lines arriving before and after strips
			do
				Mock.clearWarnings()
				local home = Mock.new("Model")
				home.ChildAdded = signal()
				local standIn = Mock.new("Model")
				standIn.DescendantAdded, standIn.DescendantRemoving = signal(), signal()
				standIn.Parent = home
				local underScope = Scope.new()
				local underStrips = StadiumStrips.new({
					venueId = venue.Id,
					rig = standIn,
					walls = runWalls,
					look = look,
					accents = { [ACCENT_A] = Kit.LightColorUv, [ACCENT_B] = Kit.ClubLife.Rave.RedLight },
					colorSteps = venue.Rave.ColorSteps,
					watch = RigWatch.new(standIn, underScope),
					scope = underScope,
					underside = true,
					warn = record,
				})
				StadiumStrips.write(underStrips, levels, nil, nil, 0, false, 0)
				StadiumStrips.write(underStrips, levels, nil, nil, 0, false, 0)
				check(warnedWith("no ring underside line") == 1, "no underside line warns once, at the first write")
				local steel = Mock.new("Model")
				steel.Name = StadiumRigNames.FrameModel
				runSignals(steel)
				steel.Parent = home
				home.ChildAdded:Fire(steel)
				check(live(steel.DescendantAdded) == 1, "a Frame arriving late is watched")
				local function chunkOf(name: string): any
					local m = Mock.new("Model")
					m.Name = name
					m.Parent = steel
					return m
				end
				-- the only thing StadiumStrips reads of these parts' place
				local function frameAt(x: number): any
					return { Position = { X = x, Y = 0, Z = 0 } }
				end
				local function linePartAt(chunk: any, x: number): any
					local part = Mock.new("Part")
					part.Transparency = 0
					part.Color = lerpable(Kit.LightColorLed)
					part.CFrame = frameAt(x)
					part.Parent = chunk
					steel.DescendantAdded:Fire(part)
					return part
				end
				local function runStripAt(col: number, x: number): any
					local run = tower(venue.Id)
					run.Parent = standIn
					local part = outsidePart(run, WALL1.domainId, col)
					part.CFrame = frameAt(x)
					fixtureAdded:Fire(run)
					return part
				end
				local function levelled(col: number): { [string]: { number } }
					local out = table.clone(levels)
					local row = table.create(WALL1.cols, 0)
					row[col] = 1
					out[WALL1.key] = row
					return out
				end
				local early = linePartAt(chunkOf(StadiumRigNames.RingLinesChunk), 10)
				local overflow =
					linePartAt(chunkOf(StadiumRigNames.RingLinesChunk .. StadiumRigNames.ChunkSep .. "2"), 10)
				local columnNeon = linePartAt(chunkOf(COLUMNS_CHUNK :: string), 10)
				StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
				check(early.Transparency == 0 and overflow.Transparency == 0, "a line with no strip yet stays as built")
				local far = runStripAt(1, 100)
				StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
				check(near(early.Transparency, ledT(1)), "a side strip binding takes a waiting line")
				check(near(overflow.Transparency, ledT(1)), "an overflow chunk's line is taken the same")
				local nearer = runStripAt(2, 12)
				StadiumStrips.write(underStrips, levelled(2), nil, nil, 0, false, 0)
				check(near(early.Transparency, ledT(1)), "a nearer strip binding moves the line to its sample")
				StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
				check(near(early.Transparency, ledT(0)), "the line no longer follows the far strip")
				check(columnNeon.Transparency == 0, "a Neon part in another chunk of the Frame stays as built")
				local late2 = linePartAt(early.Parent, 11)
				StadiumStrips.write(underStrips, levelled(2), nil, nil, 0, false, 0)
				check(near(late2.Transparency, ledT(1)), "a line arriving late takes its nearest strip at once")
				steel.DescendantRemoving:Fire(early)
				check(early.Transparency == 0, "a line leaving goes back as built")
				local parts1 = select(1, StadiumStrips.counts(underStrips))
				underScope:clean()
				StadiumStrips.rest(underStrips)
				check(overflow.Transparency == 0 and late2.Transparency == 0, "rest puts the lines back")
				check(
					parts1 > 0 and live(steel.DescendantAdded) == 0 and live(home.ChildAdded) == 0,
					"the scope disconnects the Frame's signals"
				)
				far.Parent:Destroy()
				nearer.Parent:Destroy()
			end

			-- UndersideMap alone
			do
				local seated: { [string]: string? } = {}
				local function moved(line: string, key: string, col: number)
					seated[line] = `{key}{col}`
				end
				local a = UndersideMap.new(moved)
				UndersideMap.addSide(a, "w", 1, 0, 0)
				UndersideMap.addSide(a, "w", 2, 10, 0)
				UndersideMap.addSide(a, "v", 1, 0, 20)
				UndersideMap.addLine(a, "l", 8, 1)
				check(seated.l == "w2", "a line takes its nearest strip, horizontally")
				local b = UndersideMap.new(moved)
				UndersideMap.addLine(b, "m", 8, 1)
				check(seated.m == nil, "a line with no strip has no sample")
				UndersideMap.addSide(b, "v", 1, 0, 20)
				check(seated.m == "v1", "the first strip takes it")
				UndersideMap.addSide(b, "w", 1, 0, 0)
				check(seated.m == "w1", "a nearer one seated it")
				seated.m = nil
				UndersideMap.addSide(b, "w", 2, 10, 0)
				check(seated.m == "w2", "and the nearest of all holds it, whatever the order")
				seated.m = nil
				UndersideMap.addSide(b, "v", 1, 8, 1)
				check(seated.m == nil, "a sample seen before is ignored, streaming back")
				UndersideMap.removeLine(b, "m")
				UndersideMap.addSide(b, "x", 1, 8, 1)
				check(seated.m == nil and UndersideMap.lineCount(b) == 0, "a line gone hears nothing")
			end

			-- a fixture with no part warns once, at the first write
			Mock.clearWarnings()
			local lonelyWalls = table.clone(runWalls)
			table.insert(lonelyWalls, { domainId = "no.parts", key = "no.parts", cols = 1, rows = 1 })
			local lonely = stripsOver(emptyRig, lonelyWalls, nil)
			StadiumStrips.write(lonely, nil, nil, nil, 0, false, 0)
			StadiumStrips.write(lonely, nil, nil, nil, 0, false, 0)
			check(
				warnedWith("have no part yet") == 1,
				`a fixture with no part warns once ({warnedWith("have no part yet")})`
			)
			towerScope:clean()
			StadiumStrips.rest(lonely)
			for _, m in { towerRun, foreign, late, bad, linePart } do
				m:Destroy()
			end

			-- LedWalls off: the session writes none of them and takes no fixtures
			Mock.clearWarnings()
			local offVenue: any = table.clone(venue)
			local offShow: any = table.clone(venue.Show)
			offShow.Families = table.clone(venue.Show.Families)
			offShow.Families.LedWalls = false
			offVenue.Show = offShow
			local offSession = startLeds(offVenue, handle)
			check(live(fixtureAdded) == 0, "LedWalls off watches no fixture tag")
			frame = roomFrame(1, 1, ACCENT_A)
			render:Fire(1 / 60)
			check(litAtBuilt(allLit), "LedWalls off leaves every strip and bar as built")
			check(warnedWith("StadiumStrips") == 0, "LedWalls off warns nothing of the strips")
			check(
				bus.led == nil and bus.strobe == false,
				"LedWalls off leaves bus.led nil; the other room fields still write"
			)
			offSession.scope:clean()
			offSession.release()

			-- a venue with no published Rave has no head levels: the room's fields are at Club, and off under reduce motion
			Mock.clearWarnings()
			local noRave: any = table.clone(venue)
			noRave.Rave = table.clone(venue.Rave)
			local noRaveSession = startLeds(noRave, handle)
			check(warnedWith("no published values") == 1, "a venue's Rave with no published values warns once")
			frame = washedFrame()
			render:Fire(1 / 60)
			check(busWritten(), "with no head levels the room's fields are on the venue's bus")
			localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
			render:Fire(1 / 60)
			check(busClear(), "with no head levels reduce motion clears them")
			localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
			noRaveSession.scope:clean()
			noRaveSession.release()

			-- ---------------------------------------------------------------- the drum washes and haze cabinets (the session's)
			do
				local HZ = Kit.ClubLife.Rave.Haze
				local keys = SeoulRoom.keys(SeoulShowPlan)
				type Wash = { lens: any, light: any, transparency: number, colour: any }
				type Cabinet = { e: any, rate: number, colour: any, brightness: number, emission: number }
				local washes: { Wash } = {}
				for _, key in keys.washes do
					local lens = models[key]:FindFirstChild(R.Lens)
					local light: any = nil
					for _, child in lens:GetChildren() do
						light = if child:IsA("SpotLight") then child else light
					end
					table.insert(
						washes,
						{ lens = lens, light = light, transparency = lens.Transparency, colour = lens.Color }
					)
				end
				local cabinets: { Cabinet } = {}
				for _, key in keys.cabinets do
					for _, d in models[key]:GetDescendants() do
						if d:IsA("ParticleEmitter") then
							table.insert(cabinets, {
								e = d,
								rate = d.Rate,
								colour = d.Color,
								brightness = d.Brightness,
								emission = d.LightEmission,
							})
						end
					end
				end
				local function washBuilt(w: Wash): boolean
					return w.lens.Transparency == w.transparency
						and rawequal(w.lens.Color, w.colour)
						and w.light.Enabled == false
						and w.light.Brightness == Kit.Light.ClubPar.Brightness
						and w.light.Range == Kit.Light.ClubPar.Range
				end
				local function cabinetBuilt(c: Cabinet): boolean
					return c.e.Enabled == false
						and c.e.Rate == c.rate
						and rawequal(c.e.Color, c.colour)
						and c.e.Brightness == c.brightness
						and c.e.LightEmission == c.emission
				end
				local function allBuilt(): boolean
					for _, w in washes do
						if not washBuilt(w) then
							return false
						end
					end
					for _, c in cabinets do
						if not cabinetBuilt(c) then
							return false
						end
					end
					return true
				end
				local function washesAt(breath: number): boolean
					for _, w in washes do
						if
							not near(w.lens.Transparency, D.LED_DIM * (1 - breath))
							or not near(w.light.Brightness, Kit.Light.ClubPar.Brightness * breath)
							or w.light.Range ~= venue.Beams.WashRange
							or not w.light.Enabled
						then
							return false
						end
					end
					return true
				end
				local function washesIn(c: ShowTypes.Vec3): boolean
					for _, w in washes do
						if not near(w.light.Color.R, c.x) or not near(w.lens.Color.B, c.z) then
							return false
						end
					end
					return true
				end
				local function cabinetsAt(rate: number, breath: number): boolean
					for _, c in cabinets do
						if
							not c.e.Enabled
							or not near(c.e.Rate, rate)
							or not near(c.e.Brightness, c.brightness * HZ.Glow * breath)
							or c.e.LightEmission ~= HZ.Emission
						then
							return false
						end
					end
					return true
				end
				check(#washes == 24 and #cabinets == 8, `the washes and cabinets are found ({#washes}, {#cabinets})`)
				check(BuildNames.Rig.Haze == SeoulNames.Rows.HazeEmitter, "the cabinets' emitter name is SeoulNames'")
				check(allBuilt(), "before the session every wash and cabinet is off, as built")
				-- the sensors' and monitors' lenses, under their own model beside the rig; earlier sessions wrote and restored them
				local sensorLenses: { { part: any, t: number, c: any } } = {}
				for _, d in sensorsModel:GetDescendants() do
					if d.Name == BuildNames.Rig.Lens and d:IsA("BasePart") then
						table.insert(sensorLenses, { part = d, t = d.Transparency, c = d.Color })
					end
				end
				check(#sensorLenses == 36, `the 12 sensors' and 24 monitors' lenses are found ({#sensorLenses})`)
				local function sensorsAt(t: number, colour: ShowTypes.Vec3?): boolean
					for _, s in sensorLenses do
						if not near(s.part.Transparency, t) then
							return false
						end
						if colour ~= nil and not near(s.part.Color.B, colour.z) then
							return false
						end
					end
					return true
				end
				local function sensorsBuilt(): boolean
					for _, s in sensorLenses do
						if s.part.Transparency ~= s.t or not rawequal(s.part.Color, s.c) then
							return false
						end
					end
					return true
				end

				localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
				Mock.clearWarnings()
				local session = startLeds(venue, handle)
				local floor = D.HALO_GLOW_MIN
				local RATE = HZ.Burst / D.HAZE_LIFE

				-- a frame with a row: a long frame at a low energy eases the level to full over its own peak
				frame = roomFrame(1, 0, ACCENT_A)
				frame.energy = 0.25
				render:Fire(100)
				check(washesAt(1), "a row at the track's peak energy lights every wash at full")
				check(washesIn(VIOLET), "the washes take the frame's wash colour")
				check(sensorsAt(0, VIOLET), "at the track's peak the sensors' lenses stand full in the wash colour")
				cueCalls.over = { dark = true, lit = false }
				render:Fire(1 / 60)
				check(allBuilt(), "a dark cue leaves every wash and cabinet off, as built")
				check(sensorsAt(D.LED_DIM), "a dark cue holds the sensors' lenses dim, not at their lit built look")
				check(rawequal(sensorLenses[1].part.Color, sensorLenses[1].c), "dim in their built Color")
				cueCalls.over = nil
				render:Fire(100)
				check(washesAt(1), "the dark cue over, the washes light again")
				check(sensorsAt(0, VIOLET), "the dark cue over, the sensors' lenses light again")
				cueCalls.over = { dark = false, hold = true, lit = false }
				frame = roomFrame(1, 0, ACCENT_A)
				frame.energy = 0.1
				local heldRate = cabinets[1].e.Rate
				render:Fire(1 / 60)
				check(
					washesAt(1) and cabinets[1].e.Rate == heldRate,
					"a held cue leaves the washes and cabinets as they stand"
				)
				cueCalls.over = nil
				frame = roomFrame(1, 0, ACCENT_A)
				frame.energy = 0.25
				render:Fire(100)
				check(cabinetsAt(RATE * 0.25, 1), "the cabinets run at the frame's energy")
				-- the toned accent: white toned HZ.Tone toward the accent, in the mock's one ColorSequence
				local white = Kit.LightColorLed
				local toned = cabinets[1].e.Color
				local want = white.R + (VIOLET.x - white.R) * HZ.Tone
				check(near(toned.Color.R, want), "the cabinets take the accent toned toward white")
				frame = roomFrame(1, 0, ACCENT_B)
				frame.energy = 0.25
				render:Fire(1 / 60)
				check(washesIn(RED), "an accent change repaints the washes")
				check(not rawequal(cabinets[1].e.Color, toned), "an accent change repaints the cabinets")

				-- the strips' level: at a low energy, over its peak, it passes the knee, as the wall's own pattern shows on BASELINE
				local low = aimAll(0, 0, 1) :: any
				low.energy = 0.25
				frame = low
				render:Fire(100)
				local eased = 0
				for _, l in strips do
					eased = math.max(eased, 1 - l.part.Transparency / D.LED_DIM)
				end
				check(
					eased > D.LED_BASE,
					`a low energy at its peak passes the knee: the strips rise over their base ({eased})`
				)
				-- BASELINE: steady low, whatever the level; the cabinets still follow the energy
				check(washesAt(floor), "BASELINE holds every wash at the floor")
				check(cabinetsAt(RATE * 0.25, floor), "BASELINE's cabinets follow the frame's energy")

				-- reduce motion: steady low with a row too, the cabinets at Base of their rate
				localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
				frame = roomFrame(1, 0, ACCENT_A)
				frame.energy = 0.25
				render:Fire(100)
				check(washesAt(floor), "reduce motion holds every wash at the floor")
				check(
					sensorsAt(D.LED_DIM * (1 - FixturePose.level(floor, STEPS))),
					"reduce motion holds the sensors' lenses steady"
				)
				check(cabinetsAt(RATE * HZ.Base, floor), "reduce motion holds the cabinets at Base of their rate")
				localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
				render:Fire(100)

				-- streaming: a lens and an emitter leave and come back
				local w1, c1 = washes[1], cabinets[1]
				removing:Fire(w1.lens)
				removing:Fire(c1.e)
				check(washBuilt(w1) and cabinetBuilt(c1), "a wash and a cabinet streaming out go back as built")
				render:Fire(1 / 60)
				check(washBuilt(w1) and cabinetBuilt(c1), "a wash and a cabinet streamed out aren't written")
				added:Fire(w1.lens)
				added:Fire(c1.e)
				render:Fire(100)
				check(washesAt(1) and c1.e.Enabled, "a wash and a cabinet streaming back are rebound")
				check(w1.light.Enabled, "the wash's light comes back with its lens")
				-- a quiet frame after a loud one: the lenses sink with the level, under the washes' floor
				do
					frame = roomFrame(1, 0, ACCENT_A)
					frame.energy = 0
					render:Fire(100)
					check(sensorsAt(D.LED_DIM), "a silent scene's level sinks the sensors' lenses to dim, no floor")
					check(washesAt(floor), "where the washes keep their floor")
					frame = roomFrame(1, 0, ACCENT_A)
					frame.energy = 0.25
					render:Fire(100)
					-- a lens streaming out goes back, and one streaming in is written on the next frame though nothing else changed
					local s1 = sensorLenses[1]
					sensorsModel.DescendantRemoving:Fire(s1.part)
					check(s1.part.Transparency == s1.t, "a sensor's lens streaming out goes back as built")
					render:Fire(1 / 60)
					check(s1.part.Transparency == s1.t, "a lens streamed out isn't written")
					sensorsModel.DescendantAdded:Fire(s1.part)
					render:Fire(1 / 60)
					check(
						near(s1.part.Transparency, 0),
						"a sensor's lens streaming back is rebound and written at once"
					)
				end

				-- the forced scene: the rig's attribute through to the input, a bad one warned once, cleared back to the plan
				local FORCE = venue.Show.ForceScene
				local SCENE = ShowNames.SceneId.Hammer
				rigModel:SetAttribute(FORCE, SCENE)
				render:Fire(1 / 60)
				check(inputs[#inputs].scene == SCENE, "the rig's forced scene reaches the frame's input")
				rigModel:SetAttribute(FORCE, "no such scene")
				render:Fire(1 / 60)
				render:Fire(1 / 60)
				check(inputs[#inputs].scene == nil, "a forced value naming no scene plays the plan")
				check(
					warnedWith("forced scene") == 1,
					`a forced value naming no scene warns once ({warnedWith("forced scene")})`
				)
				rigModel:SetAttribute(FORCE, nil)
				render:Fire(1 / 60)
				check(inputs[#inputs].scene == nil, "clearing the attribute returns to the plan")

				-- no music, then stop: every value as built
				tagRemoved:Fire(music)
				render:Fire(1 / 60)
				check(allBuilt(), "no music leaves every wash and cabinet as built")
				check(sensorsAt(D.LED_DIM), "no music holds the sensors' lenses dim")
				tagAdded:Fire(music)
				render:Fire(100)
				check(washesAt(1), "the music back, the washes light again")
				session.scope:clean()
				session.release()
				check(allBuilt(), "stop restores every wash and cabinet")
				check(sensorsBuilt(), "stop puts the sensors' lenses as built")
				check(warnedWith("StadiumFixtures") == 0, `the washes and cabinets warn nothing ({Mock.warnings[1]})`)

				-- each family's own switch off leaves it as built
				Mock.clearWarnings()
				local offShow2: any = table.clone(venue.Show)
				offShow2.Families = table.clone(venue.Show.Families)
				offShow2.Families.Wash, offShow2.Families.Haze = false, false
				local offVenue2: any = table.clone(venue)
				offVenue2.Show = offShow2
				local off2 = startLeds(offVenue2, handle)
				frame = roomFrame(1, 0, ACCENT_A)
				render:Fire(100)
				check(allBuilt(), "Wash and Haze off leave every wash and cabinet as built")
				check(warnedWith("StadiumFixtures") == 0, "Wash and Haze off warn nothing of them")
				off2.scope:clean()
				off2.release()
			end

			-- ---------------------------------------------------------------- the bars' strobe lights (the session's)
			do
				local StadiumStrobes = modules.StadiumStrobes
				local spec = Kit.Light.ClubStrobe
				local lights: { any } = {}
				local builtRight = true
				for _, l in bars do
					local found: any = nil
					local count = 0
					for _, child in l.part:GetChildren() do
						if child:IsA(spec.class) then
							found, count = child, count + 1
						end
					end
					builtRight = builtRight
						and count == 1
						and Kit.Light[found.Name] == spec
						and found.Brightness == spec.Brightness
						and found.Enabled == false
					table.insert(lights, found)
				end
				check(
					#lights == 24 and builtRight,
					`every bar's lens has one Kit.Light.ClubStrobe, built off ({#lights})`
				)
				local function allOn(on: boolean): boolean
					for _, light in lights do
						if light.Enabled ~= on then
							return false
						end
					end
					return true
				end
				local function strobeFrame(strength: number): any
					local out = roomFrame(1, 0, ACCENT_A)
					out.room.strobe = strength
					return out
				end

				-- the rule alone
				local litRule = StadiumStrobes.lit
				check(litRule(true, nil, false) == true, "lit: the bus's true")
				check(
					litRule(false, nil, false) == false and litRule(nil, nil, false) == false,
					"lit: off on false and on nil"
				)
				check(
					litRule(true, { dark = true, lit = false }, false) == false,
					"lit: a dark cue holds them off through a flash"
				)
				check(litRule(false, { hold = true, lit = true }, false) == true, "lit: a burst's lit flashes them")
				check(
					litRule(true, { hold = true, lit = false }, false) == false,
					"lit: a burst's unlit holds them off"
				)
				check(
					litRule(nil, { hold = true, lit = true }, true) == false,
					"lit: a burst's steady lit under reduce motion is off"
				)
				check(
					litRule(true, { dark = false, hold = false }, false) == true,
					"lit: a cue with no lit leaves the bus's"
				)

				-- through the session
				localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
				Mock.clearWarnings()
				frame = strobeFrame(0)
				local session = startLeds(venue, handle)
				render:Fire(1 / 60)
				check(warnedWith("StadiumStrobes") == 0, `every light bound: no warning ({Mock.warnings[1]})`)
				check(bus.strobe == false and allOn(false), "a row with no strobe: bus.strobe false, the lights off")
				frame = strobeFrame(0.5)
				render:Fire(1 / 60)
				check(bus.strobe == true and allOn(true), "the room's strobe: bus.strobe true, every light on")
				-- what a frame writes shows on a light moved by hand: nothing moves it back while the state holds
				local moved = lights[1]
				moved.Enabled = false
				render:Fire(1 / 60)
				check(moved.Enabled == false, "an unchanged frame writes no light")
				moved.Enabled = true
				frame = strobeFrame(0)
				render:Fire(1 / 60)
				check(allOn(false), "the flash over: every light off")
				moved.Enabled = true
				render:Fire(1 / 60)
				check(moved.Enabled == true, "an unchanged frame writes no light, off too")
				moved.Enabled = false

				-- nil: BASELINE, no room, reduce motion
				frame = strobeFrame(0.5)
				render:Fire(1 / 60)
				check(allOn(true), "lit again")
				frame = strobeFrame(0.5)
				frame.row = nil
				render:Fire(1 / 60)
				check(bus.strobe == nil and allOn(false), "BASELINE: bus.strobe nil, the lights off")
				frame = strobeFrame(0.5)
				render:Fire(1 / 60)
				check(allOn(true), "a row again: lit")
				localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
				render:Fire(1 / 60)
				check(bus.strobe == nil and allOn(false), "reduce motion: bus.strobe nil, the lights off")
				localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
				render:Fire(1 / 60)
				check(allOn(true), "reduce motion off: lit again")

				-- a staff cue on top
				cueCalls.over = { dark = true, hold = false, lit = false }
				render:Fire(1 / 60)
				check(bus.strobe == true and allOn(false), "a dark cue holds the lights off through the room's flash")
				cueCalls.over = { dark = false, hold = true, lit = true }
				frame = strobeFrame(0)
				render:Fire(1 / 60)
				check(bus.strobe == false and allOn(true), "STROBE BURST's lit lights them with no room flash")
				cueCalls.over = { dark = false, hold = true, lit = false }
				frame = strobeFrame(0.5)
				render:Fire(1 / 60)
				check(allOn(false), "STROBE BURST's gate closed: off through the room's flash")
				cueCalls.over = { dark = false, hold = false, lit = nil, lasers = {} }
				render:Fire(1 / 60)
				check(allOn(true), "LASER SWEEP leaves the bus's")
				cueCalls.over = nil

				-- streaming, mid-flash
				check(allOn(true), "mid-flash")
				local out = lights[2]
				removing:Fire(out)
				check(out.Enabled == false, "a light streaming out goes off")
				render:Fire(1 / 60)
				check(out.Enabled == false, "a light streamed out isn't written")
				added:Fire(out)
				check(out.Enabled == true, "a light streaming in mid-flash takes the flash")
				local lensOut2 = bars[3].part
				local lensLight = lights[3]
				removing:Fire(lensOut2)
				check(lensLight.Enabled == false, "a lens streaming out takes its light off")
				added:Fire(lensOut2)
				check(lensLight.Enabled == true, "a lens streaming in mid-flash gives its light the flash")

				-- no music, then back
				tagRemoved:Fire(music)
				render:Fire(1 / 60)
				check(allOn(false), "no music: every light off")
				tagAdded:Fire(music)
				render:Fire(1 / 60)
				check(allOn(true), "music back, mid-flash: lit again")

				-- stop
				session.scope:clean()
				session.release()
				check(allOn(false) and bus.strobe == nil, "release: every light off, the bus cleared")

				-- the Strobes switch off: nil on the bus, whatever the room says
				local offVenue3: any = table.clone(venue)
				offVenue3.Show = table.clone(venue.Show)
				offVenue3.Show.Families = table.clone(venue.Show.Families)
				offVenue3.Show.Families.Strobes = false
				local off3 = startLeds(offVenue3, handle)
				frame = strobeFrame(0.5)
				render:Fire(1 / 60)
				check(bus.strobe == nil and allOn(false), "the Strobes switch off: bus.strobe nil, the lights off")
				off3.scope:clean()
				off3.release()

				-- no light bound warns once, at the first write
				Mock.clearWarnings()
				local bareRig = Mock.new("Model")
				bareRig.DescendantAdded, bareRig.DescendantRemoving = signal(), signal()
				local noBars = StadiumStrobes.new({
					venueId = venue.Id,
					bars = FX.bars,
					watch = RigWatch.new(bareRig, Scope.new()),
					warn = record,
				})
				StadiumStrobes.write(noBars, true)
				StadiumStrobes.write(noBars, false)
				check(warnedWith("StadiumStrobes") == 1, `no light bound warns once ({#Mock.warnings})`)
				check(StadiumStrobes.count(noBars) == 0, "a rig with no bar binds no light")
			end

			-- the DJ front lights over a stub counter
			do
				local DjLights = modules.StadiumDjLights
				local name = StadiumRigNames.DjFrontLight
				check(Kit.Light[name] ~= nil, "the DJ front light's name is a Kit.Light key")
				local P = ClubRave.params(Kit.ClubLife.Client)
				local C = P.cones
				local root, home, rig, stub = Mock.new("Model"), Mock.new("Model"), Mock.new("Model"), Mock.new("Model")
				root.ChildAdded = signal()
				home.Parent = root
				rig.Parent = home
				stub.Name = StadiumRigNames.StadiumSection
				stub.DescendantAdded, stub.DescendantRemoving = signal(), signal()
				stub.Parent = root
				local built, builtColor = 7, Mock.load("return Color3", "Color3", {}).new(0.1, 0.2, 0.3)
				local state: any = {
					level = ClubRave.RAVE,
					beatsToDrop = 0,
					dropAge = math.huge,
					section = "",
					b = 0.25,
					dir = 1,
					accent = ClubRave.RED,
				}
				local levels: any = { deps = { params = P }, level = ClubRave.RAVE, headCues = { state = state } }
				local bus: any = { heads = { 1 }, headWhite = {} }
				local said: { string } = {}
				local djScope = Scope.new()
				DjLights.start(rig, levels, bus, djScope, "stub", function(m: string)
					table.insert(said, m)
				end)
				render:Fire(1 / 60)
				render:Fire(1 / 60)
				check(
					#said == 1 and string.find(said[1], "StadiumDjLights", 1, true) ~= nil,
					"no DJ front light warns once"
				)
				-- a plain stub: the mock's IsA knows only a class's own name, and a SurfaceLight is a Light in Roblox
				local light: any = {
					Name = name,
					Brightness = built,
					Color = builtColor,
					IsA = function(_: any, class: string): boolean
						return class == "Light"
					end,
				}
				stub.DescendantAdded:Fire(light)
				render:Fire(1 / 60)
				local level, accented = ClubRave.dj(state, P)
				check(accented == false, "far from a drop the light doesn't take the accent")
				check(light.Brightness == C.DjBrightness * level, "the light is DjBrightness times ClubRave.dj's level")
				check(light.Color == Kit.LightColorLed, "the light is white off the accent")
				local first = light.Brightness
				state.b = 0.9
				state.dropAge = 0
				render:Fire(1 / 60)
				level, accented = ClubRave.dj(state, P)
				check(
					accented == true and light.Brightness == C.DjBrightness * level,
					"the light follows ClubRave.dj's level"
				)
				check(light.Brightness ~= first, "the level moved the light")
				check(light.Color == P.RedLight, "the light takes the state's accent from a drop")
				levels.level = nil
				render:Fire(1 / 60)
				check(light.Brightness == built and light.Color == builtColor, "no level puts the light back as built")
				levels.level = ClubRave.RAVE
				render:Fire(1 / 60)
				check(light.Brightness ~= built, "a level lights it again")
				bus.heads = {}
				render:Fire(1 / 60)
				check(light.Brightness == built, "no music (a cleared bus) puts the light back as built")
				bus.heads = { 1 }
				render:Fire(1 / 60)
				stub.DescendantRemoving:Fire(light)
				check(light.Brightness == built, "a light streaming out goes back as built")
				render:Fire(1 / 60)
				check(light.Brightness == built, "a light streamed out isn't written")
				stub.DescendantAdded:Fire(light)
				render:Fire(1 / 60)
				check(light.Brightness ~= built, "a light streaming back is rebound")
				djScope:clean()
				check(
					light.Brightness == built and light.Color == builtColor,
					"release restores built Brightness and Color"
				)
				render:Fire(1 / 60)
				check(light.Brightness == built, "released, the light isn't written")
				check(#said == 1, "the warning stays one")
			end
		end

		-- ---------------------------------------------------------------- the overhead lamps' cap (brief 46 item 63), in a function as the file's top level is at Luau's register limit
		local function checkHeadCap()
			local capValues = assert(VenueBeams.headCap(realBeams), "the stadium has no head cap")
			local isRing: { [string]: boolean } = {}
			local ringCount = 0
			for _, f in manifest.fixtures do
				if f.coordinate.ringPhase ~= nil then
					isRing[f.id] = true
					ringCount += 1
				end
			end
			local capCount = math.floor(capValues.share * ringCount + EPS)
			-- how many ring and pylon heads show this frame, by the built core beam a head with no cones lights
			local function capShown(): (number, number)
				local capRings, capOthers = 0, 0
				for _, f in manifest.fixtures do
					if coreOf(f.bindingKey).Enabled then
						if isRing[f.id] then
							capRings += 1
						else
							capOthers += 1
						end
					end
				end
				return capRings, capOthers
			end
			local capRig = StadiumRig.new(rigModel, {
				manifest = manifest,
				heads = headValues,
				lasers = laserValues,
				headCap = capValues,
				plan = SeoulShowPlan,
				dryZone = DryZone,
				bodies = { CROWD_ROOT },
				warn = record,
			})
			local capLit = aimAll(nil, REST.tilt, 1)
			local BEAT_FRAME = 1 / 60
			StadiumRig.render(capRig, capLit, colours, BEAT_FRAME, nil, nil, nil, nil, 0)
			local capRings, capOthers = capShown()
			check(capRings == capCount, `all lit shows {capRings} ring heads, the cap's {capCount}`)
			check(capOthers == #manifest.fixtures - ringCount, `every pylon head stays lit ({capOthers})`)
			-- a held cue writes nothing; a dark cue holds all dark; the frame after, the cap's heads are back at once
			StadiumRig.render(capRig, capLit, colours, BEAT_FRAME, { dark = false, hold = true }, nil, nil, nil, 0)
			check(capShown() == capCount, "a held cue leaves the lit ring heads as they stand")
			StadiumRig.render(capRig, capLit, colours, BEAT_FRAME, { dark = true }, nil, nil, nil, 0)
			check(capShown() == 0, "a dark cue holds every ring head dark")
			StadiumRig.render(capRig, capLit, colours, BEAT_FRAME, nil, nil, nil, nil, 0)
			check(capShown() == capCount, "the frame after a dark cue the cap's ring heads are back at once")
			-- a flash holds the cap; the selection moves on the beat, never over the cap, a head fading rather than popping
			StadiumRig.render(capRig, capLit, colours, BEAT_FRAME, nil, venue.Rave.Levels.Event.FlashBoost, nil, nil, 0)
			check(capShown() == capCount, "a flash lights no ring head past the cap")
			local beat = capValues.stepBeats * capValues.groups
			local neverOver, sawFade, biggest = true, false, 0
			local capBefore: { [string]: number } = {}
			for _, f in manifest.fixtures do
				capBefore[f.id] = coreOf(f.bindingKey).Transparency.Keypoints
			end
			for _ = 1, math.ceil(2 * capValues.fade / BEAT_FRAME) do
				StadiumRig.render(capRig, capLit, colours, BEAT_FRAME, nil, nil, nil, nil, beat)
				neverOver = neverOver and capShown() <= capCount
				for _, f in manifest.fixtures do
					local core = coreOf(f.bindingKey)
					if core.Enabled and isRing[f.id] then
						local t = core.Transparency.Keypoints
						local capMoved = math.abs(t - capBefore[f.id])
						sawFade = sawFade or (capMoved > 0 and t > headValues.coreT)
						biggest = math.max(biggest, if capBefore[f.id] < 1 then capMoved else 0)
						capBefore[f.id] = t
					else
						capBefore[f.id] = 1
					end
				end
			end
<<<<<<< HEAD
			take(rigModel)
			local drawnCones = Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
			if drawnCones ~= nil then
				take(drawnCones)
			end
			return out
		end
		local function changes(a: { any }, b: { any }): number
			local n = 0
			for i, v in a do
				n += if v ~= b[i] then 1 else 0
			end
			return n
		end
		-- a frame with the room's levels whose heads and lasers stand at level
		local function pulsing(level: number): any
			local f = roomFrame(1, 0, ACCENT_A)
			local aimed: any = aimAll(0, 0, level)
			f.heads, f.headCount = aimed.heads, aimed.headCount
			f.room.lasers = (laserFrame(function(k: number): RoomTypes.LaserRay
				return { x = restX(k), y = 0.5, intensity = level, role = BASE, valid = true }
			end, 1, level) :: any).room.lasers
			f.room.hasLasers = true
			return f
		end
		local pulseUp, pulseDown = pulsing(1), pulsing(0.25)
		frame = pulseUp
		render:Fire(1 / 60)
		local was = levelsNow()
		frame = pulseDown
		render:Fire(1 / 60)
		check(changes(was, levelsNow()) > 0, "with no cue the frames' pulse changes the heads' and lasers' levels")

		local cap = venue.Show.Flash.MaxRate
		local cueAt = 2000
		local span = ClubLightsConfig.Span[ClubLightsNames.Kind.Strobe]
		local cueAttrs: { [string]: any } = {
			[ClubLightsNames.Attr.Kind] = ClubLightsNames.Kind.Strobe,
			[ClubLightsNames.Attr.At] = cueAt,
			[ClubLightsNames.Attr.Until] = cueAt + span,
		}
		local function cueRead(name: string): unknown
			return cueAttrs[name]
		end
		local rules = StadiumLightsRules.new({
			flashGap = 1 / cap,
			flashOn = D.FLASH_ON,
			beat = venue.Rave.NominalBeat,
			params = nil,
			projectors = nil,
			warn = function() end,
		})
		StadiumLightsRules.read(rules, cueRead)
		local heldLevels = levelsNow()
		local levelChanges, flashCount, litBefore = 0, 0, false
		local burstFrames = 240
		for i = 0, burstFrames - 1 do
			local now = cueAt + span * i / burstFrames
			frame = if i % 2 == 0 then pulseUp else pulseDown
			cueCalls.over = StadiumLightsRules.step(rules, TRACK, 20, false, now, cueRead)
			render:Fire(span / burstFrames)
			local levels = levelsNow()
			levelChanges += changes(heldLevels, levels)
			heldLevels = levels
			local litNow = near(strips[1].part.Transparency, ledT(D.LED_PEAK))
			flashCount += if litNow and not litBefore then 1 else 0
			litBefore = litNow
		end
		cueCalls.over = nil
		check(levelChanges == 0, `a STROBE BURST changes no head, cone or laser level ({levelChanges})`)
		check(flashCount > 0 and flashCount / span <= cap, `the strips flash within the cap ({flashCount} in {span} s)`)
		frame = roomFrame(1, 1, ACCENT_A)
		render:Fire(1 / 60)
		check(showsLevels(allLit, 1), "the burst over, the room's levels again")
	end
end
-- the stadium's tower lines have no parts in this rig, so their fixtures are the one thing StadiumStrips says
local TOWER_GAP = `{#SeoulShowPlan.Towers.ArchDomains} of `
local noWarn = true
for _, message in Mock.warnings do
	local towerGap = string.find(message, TOWER_GAP, 1, true) ~= nil
		and string.find(message, "LED fixtures have no part yet", 1, true) ~= nil
	noWarn = noWarn and (towerGap or string.find(message, "StadiumStrips", 1, true) == nil)
end
check(noWarn, `the rig's runs and bars warn nothing ({Mock.warnings[1]})`)

-- stop: Transparency and Color as built, nothing left connected
local cueStops = cueCalls.stop
frame = washedFrame()
render:Fire(1 / 60)
check(busWritten(), "before stop the room's fields are on the venue's bus")
tagRemoved:Fire(music)
render:Fire(1 / 60)
check(busClear(), "no music clears the room's fields")
tagAdded:Fire(music)
render:Fire(1 / 60)
check(busWritten(), "the music back, the room's fields again")
leds.scope:clean()
leds.release()
check(busClear(), "stop clears the room's fields")
check(cueCalls.stop == cueStops + 1, "stop stops the staff's cues")
check(litAtBuilt(allLit), "stop restores every strip's and bar's Transparency and Color")
check(cornersAtBuilt(), "the column-corner strips are as built after stop")
check(
	live(frameModel.DescendantAdded) == 0 and live(frameModel.DescendantRemoving) == 0,
	"stop disconnects the Frame's signals"
)
check(live(fixtureAdded) == 0 and live(fixtureRemoved) == 0, "stop disconnects the fixture tag")
local runsOff = true
for _, run in rigRuns do
	runsOff = runsOff and live(run.DescendantAdded) == 0 and live(run.DescendantRemoving) == 0
end
check(runsOff and live(added) == 0 and live(removing) == 0, "stop disconnects every run's and the rig's signals")
check(live(stadiumAdded) == 0 and live(stadiumRemoved) == 0, "stop disconnects the Stadium section's signals")

-- runs anywhere: a tagged model outside the rig and a tagged part alone, on a rig that holds none of them
local function outsidePart(parent: any, domain: any, sample: any): any
	local part = Mock.new("Part")
	part.Name = "Part"
	part.Transparency = 0
	part.Color = lerpable(Kit.LightColorLed)
	part:SetAttribute(SN.ShowDomain, domain)
	part:SetAttribute(SN.ShowSample, sample)
	part.Parent = parent
	return part
end
local WALL1 = FX.led.LedWalls[1]
local function tower(venueId: string): any
	local m = Mock.new("Model")
	m.Name = "TowerRun"
	m:AddTag(VenueNames.Tag.Fixture)
	m:SetAttribute(VenueNames.Attr.Venue, venueId)
	runSignals(m)
	m.Parent = Mock.workspace
	return m
end
local emptyRig = Mock.new("Model")
emptyRig.DescendantAdded, emptyRig.DescendantRemoving = signal(), signal()
local towerRun = tower(venue.Id)
local towerPart = outsidePart(towerRun, WALL1.domainId, 1)
local foreign = tower("elsewhere")
local foreignPart = outsidePart(foreign, WALL1.domainId, 1)
local linePart = outsidePart(Mock.workspace, WALL1.domainId, 2)
linePart:AddTag(VenueNames.Tag.Fixture)
linePart:SetAttribute(VenueNames.Attr.Venue, venue.Id)
Mock.clearWarnings()
local towerScope = Scope.new()
local look = {
	dim = D.LED_DIM,
	ledMode = D.LED_MODE,
	ledWave = D.LED_WAVE,
	ledBright = Kit.Light.ClubLedWall.Brightness,
	ledBase = D.LED_BASE,
	ledPeak = D.LED_PEAK,
	ledKnee = D.LED_KNEE,
}
local function stripsOver(rigOf: any, walls: { any }, barsOf: any): any
	return StadiumStrips.new({
		venueId = venue.Id,
		rig = rigOf,
		walls = walls,
		bars = barsOf,
		look = look,
		accents = { [ACCENT_A] = Kit.LightColorUv, [ACCENT_B] = Kit.ClubLife.Rave.RedLight },
		colorSteps = venue.Rave.ColorSteps,
		watch = RigWatch.new(rigOf, towerScope),
		scope = towerScope,
		warn = record,
	})
end
(function()
	-- a function of its own, as the next: the file's main chunk is near Luau's register limit
	-- the rig's run fixtures: these strips bind no bars
	local runWalls = table.clone(FX.led.LedWalls)
	table.remove(runWalls, keyIndex[REVEALS.key])
	table.remove(runWalls, keyIndex[BAR_KEY])
	local towerStrips = stripsOver(emptyRig, runWalls, nil)
	local levels: { [string]: { number } } = {}
	local function fullLevels(on: number)
		for _, f in FX.led.LedWalls do
			levels[f.key] = table.create(f.cols, on)
		end
	end
	fullLevels(1)
	local parts0, runs0 = StadiumStrips.counts(towerStrips)
	check(runs0 == #rigRuns + 2, `every tagged run of the venue is held, wherever it stands ({runs0})`)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
	check(
		parts0 == #strips + 2 and towerPart.Transparency == 0,
		"a tagged model outside the rig and a tagged part are bound"
	)
	check(near(linePart.Transparency, 0) and foreignPart.Transparency == 0, "another venue's run is left alone")
	fullLevels(0.5)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
	check(near(towerPart.Transparency, ledT(0.5)), "a tagged model outside the rig moves with its domain's level")
	check(near(linePart.Transparency, ledT(0.5)), "a tagged part alone moves with its domain's level")
	check(near(strips[1].part.Transparency, ledT(0.5)), "the rig's runs bind with no rig to look under")
	check(foreignPart.Transparency == 0, "another venue's part stays as built")
	-- a hit lifts the strips: the room's levels held at least LED_PEAK times the hit, and a louder level kept
	fullLevels(0)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, 1)
	check(near(towerPart.Transparency, ledT(D.LED_PEAK)), "a hit lifts a dark panel to LED_PEAK")
	fullLevels(0)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, 0)
	check(near(towerPart.Transparency, ledT(0)), "with the hit gone it's the room's level again")
	fullLevels(0.9)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, 1)
	check(near(towerPart.Transparency, ledT(0.9)), "a level over LED_PEAK stays its own")
	fullLevels(0.5)
	local late = tower(venue.Id)
	local latePart = outsidePart(late, WALL1.domainId, 3)
	fixtureAdded:Fire(late)
	local arrived = outsidePart(late, WALL1.domainId, 4)
	late.DescendantAdded:Fire(arrived)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
	check(
		near(latePart.Transparency, ledT(0.5)) and near(arrived.Transparency, ledT(0.5)),
		"a run tagged later and a part arriving in it are taken"
	)
	-- a sample broken in two parts: each its own panel, both lit as one
	local half = outsidePart(late, WALL1.domainId, 4)
	late.DescendantAdded:Fire(half)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
	check(
		near(arrived.Transparency, ledT(0.5)) and near(half.Transparency, ledT(0.5)),
		"both parts of one sample light as that sample"
	)
	late.DescendantRemoving:Fire(half)
	half.Parent = nil
	check(
		#Mock.warnings == 1 and string.find(Mock.warnings[1], TOWER_GAP, 1, true) ~= nil,
		`good runs warn only of the tower lines' fixtures with no part yet ({Mock.warnings[1]})`
	)

	-- a tower-line domain (Towers.ArchDomains): a Fixture-tagged model outside the rig, parts named Part
	local TOWER_ID = SeoulShowPlan.Towers.ArchDomains[1].id
	local TOWER_FX = nil
	for _, f in FX.led.LedWalls do
		if f.domainId == TOWER_ID then
			TOWER_FX = f
		end
	end
	check(TOWER_FX ~= nil, "SeoulRoom.fixtures covers a tower-line domain")
	if TOWER_FX ~= nil then
		local lineRun = tower(venue.Id)
		local linePieces = outsidePart(lineRun, TOWER_FX.domainId, 1)
		fixtureAdded:Fire(lineRun)
		fullLevels(0.5)
		StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
		check(near(linePieces.Transparency, ledT(0.5)), "a tower-line part moves with its domain's level")
		local base = linePieces.Color
		StadiumStrips.write(towerStrips, nil, 1, ACCENT_A, 0, false, 0)
		check(
			near(linePieces.Color.R, VIOLET.x) and near(linePieces.Color.B, VIOLET.z),
			"a tower-line part takes the accent at a full share"
		)
		check(
			not near(base.R, linePieces.Color.R) or not near(base.B, linePieces.Color.B),
			"the tint changed its Color"
		)
	end

	-- bad attributes warn once and crash nothing
	Mock.clearWarnings()
	local bad = tower(venue.Id)
	local badParts = {
		outsidePart(bad, WALL1.domainId, WALL1.cols + 1),
		outsidePart(bad, WALL1.domainId, 0),
		outsidePart(bad, WALL1.domainId, "one"),
		outsidePart(bad, "no.such.domain", 1),
		outsidePart(bad, "no.other.domain", 1),
	}
	fixtureAdded:Fire(bad)
	StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
	local badStay = true
	for _, part in badParts do
		badStay = badStay and part.Transparency == 0
	end
	check(badStay, "a part with bad attributes stays as built")
	check(
		warnedWith("outside its domain") == 1,
		`a sample outside its domain warns once ({warnedWith("outside its domain")})`
	)
	check(warnedWith("bad ShowDomain") == 1, `a bad attribute warns once ({warnedWith("bad ShowDomain")})`)
	check(warnedWith("no LED fixture") == 1, `a domain with no fixture warns once ({warnedWith("no LED fixture")})`)
	towerScope:clean()
	StadiumStrips.rest(towerStrips)
	check(towerPart.Transparency == 0 and strips[1].part.Transparency == strips[1].built, "rest puts them all back")

	-- the underside lines on a small stand-in: a Frame arriving late, lines arriving before and after strips
	do
		Mock.clearWarnings()
		local home = Mock.new("Model")
		home.ChildAdded = signal()
		local standIn = Mock.new("Model")
		standIn.DescendantAdded, standIn.DescendantRemoving = signal(), signal()
		standIn.Parent = home
		local underScope = Scope.new()
		local underStrips = StadiumStrips.new({
			venueId = venue.Id,
			rig = standIn,
			walls = runWalls,
			look = look,
			accents = { [ACCENT_A] = Kit.LightColorUv, [ACCENT_B] = Kit.ClubLife.Rave.RedLight },
			colorSteps = venue.Rave.ColorSteps,
			watch = RigWatch.new(standIn, underScope),
			scope = underScope,
			underside = true,
			warn = record,
		})
		StadiumStrips.write(underStrips, levels, nil, nil, 0, false, 0)
		StadiumStrips.write(underStrips, levels, nil, nil, 0, false, 0)
		check(warnedWith("no ring underside line") == 1, "no underside line warns once, at the first write")
		local steel = Mock.new("Model")
		steel.Name = StadiumRigNames.FrameModel
		runSignals(steel)
		steel.Parent = home
		home.ChildAdded:Fire(steel)
		check(live(steel.DescendantAdded) == 1, "a Frame arriving late is watched")
		local function chunkOf(name: string): any
			local m = Mock.new("Model")
			m.Name = name
			m.Parent = steel
			return m
		end
		-- the only thing StadiumStrips reads of these parts' place
		local function frameAt(x: number): any
			return { Position = { X = x, Y = 0, Z = 0 } }
		end
		local function linePartAt(chunk: any, x: number): any
			local part = Mock.new("Part")
			part.Transparency = 0
			part.Color = lerpable(Kit.LightColorLed)
			part.CFrame = frameAt(x)
			part.Parent = chunk
			steel.DescendantAdded:Fire(part)
			return part
		end
		local function runStripAt(col: number, x: number): any
			local run = tower(venue.Id)
			run.Parent = standIn
			local part = outsidePart(run, WALL1.domainId, col)
			part.CFrame = frameAt(x)
			fixtureAdded:Fire(run)
			return part
		end
		local function levelled(col: number): { [string]: { number } }
			local out = table.clone(levels)
			local row = table.create(WALL1.cols, 0)
			row[col] = 1
			out[WALL1.key] = row
			return out
		end
		local early = linePartAt(chunkOf(StadiumRigNames.RingLinesChunk), 10)
		local overflow = linePartAt(chunkOf(StadiumRigNames.RingLinesChunk .. StadiumRigNames.ChunkSep .. "2"), 10)
		local columnNeon = linePartAt(chunkOf(COLUMNS_CHUNK :: string), 10)
		StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
		check(early.Transparency == 0 and overflow.Transparency == 0, "a line with no strip yet stays as built")
		local far = runStripAt(1, 100)
		StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
		check(near(early.Transparency, ledT(1)), "a side strip binding takes a waiting line")
		check(near(overflow.Transparency, ledT(1)), "an overflow chunk's line is taken the same")
		local nearer = runStripAt(2, 12)
		StadiumStrips.write(underStrips, levelled(2), nil, nil, 0, false, 0)
		check(near(early.Transparency, ledT(1)), "a nearer strip binding moves the line to its sample")
		StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
		check(near(early.Transparency, ledT(0)), "the line no longer follows the far strip")
		check(columnNeon.Transparency == 0, "a Neon part in another chunk of the Frame stays as built")
		local late2 = linePartAt(early.Parent, 11)
		StadiumStrips.write(underStrips, levelled(2), nil, nil, 0, false, 0)
		check(near(late2.Transparency, ledT(1)), "a line arriving late takes its nearest strip at once")
		steel.DescendantRemoving:Fire(early)
		check(early.Transparency == 0, "a line leaving goes back as built")
		local parts1 = select(1, StadiumStrips.counts(underStrips))
		underScope:clean()
		StadiumStrips.rest(underStrips)
		check(overflow.Transparency == 0 and late2.Transparency == 0, "rest puts the lines back")
		check(
			parts1 > 0 and live(steel.DescendantAdded) == 0 and live(home.ChildAdded) == 0,
			"the scope disconnects the Frame's signals"
		)
		far.Parent:Destroy()
		nearer.Parent:Destroy()
	end

	-- UndersideMap alone
	do
		local seated: { [string]: string? } = {}
		local function moved(line: string, key: string, col: number)
			seated[line] = `{key}{col}`
		end
		local a = UndersideMap.new(moved)
		UndersideMap.addSide(a, "w", 1, 0, 0)
		UndersideMap.addSide(a, "w", 2, 10, 0)
		UndersideMap.addSide(a, "v", 1, 0, 20)
		UndersideMap.addLine(a, "l", 8, 1)
		check(seated.l == "w2", "a line takes its nearest strip, horizontally")
		local b = UndersideMap.new(moved)
		UndersideMap.addLine(b, "m", 8, 1)
		check(seated.m == nil, "a line with no strip has no sample")
		UndersideMap.addSide(b, "v", 1, 0, 20)
		check(seated.m == "v1", "the first strip takes it")
		UndersideMap.addSide(b, "w", 1, 0, 0)
		check(seated.m == "w1", "a nearer one seated it")
		seated.m = nil
		UndersideMap.addSide(b, "w", 2, 10, 0)
		check(seated.m == "w2", "and the nearest of all holds it, whatever the order")
		seated.m = nil
		local held = #b.sides
		UndersideMap.addSide(b, "w", 2, 10, 0)
		check(seated.m == nil and #b.sides == held, "a sample seen at that place is ignored, streaming back")
		UndersideMap.removeLine(b, "m")
		UndersideMap.addSide(b, "x", 1, 8, 1)
		check(seated.m == nil and UndersideMap.lineCount(b) == 0, "a line gone hears nothing")
		-- a sample broken in two: each half a side at its own place, whatever the order
		local arrivals = {
			{ { "w", 1, 0, 0 }, { "w", 1, 10, 0 }, { "v", 1, 8, 0 } },
			{ { "w", 1, 10, 0 }, { "w", 1, 0, 0 }, { "v", 1, 8, 0 } },
			{ { "v", 1, 8, 0 }, { "w", 1, 0, 0 }, { "w", 1, 10, 0 } },
			{ { "v", 1, 8, 0 }, { "w", 1, 10, 0 }, { "w", 1, 0, 0 } },
		}
		for n, order in arrivals do
			local onHalves: { [string]: string? } = {}
			local c = UndersideMap.new(function(line: string, key: string, col: number)
				onHalves[line] = `{key}{col}`
			end)
			UndersideMap.addLine(c, "far", 10, 1)
			UndersideMap.addLine(c, "near", 1, 1)
			UndersideMap.addLine(c, "other", 7.5, 0)
			for _, side in order do
				UndersideMap.addSide(c, side[1] :: string, side[2] :: number, side[3] :: number, side[4] :: number)
			end
			local late = "late"
			UndersideMap.addLine(c, late, 10, 1)
			check(
				onHalves.far == "w1" and onHalves.near == "w1" and onHalves.other == "v1" and onHalves[late] == "w1",
				`a line takes its nearest half of a broken sample, in any order ({n})`
			)
		end
		local told = 0
		local d = UndersideMap.new(function()
			told += 1
		end)
		UndersideMap.addLine(d, "l", 9, 0)
		UndersideMap.addSide(d, "w", 1, 0, 0)
		UndersideMap.addSide(d, "w", 1, 10, 0)
		check(told == 1, "a line moving between a sample's halves isn't a change")
	end

	-- a fixture with no part warns once, at the first write
	Mock.clearWarnings()
	local lonelyWalls = table.clone(runWalls)
	table.insert(lonelyWalls, { domainId = "no.parts", key = "no.parts", cols = 1, rows = 1 })
	local lonely = stripsOver(emptyRig, lonelyWalls, nil)
	StadiumStrips.write(lonely, nil, nil, nil, 0, false, 0)
	StadiumStrips.write(lonely, nil, nil, nil, 0, false, 0)
	check(warnedWith("have no part yet") == 1, `a fixture with no part warns once ({warnedWith("have no part yet")})`)
	towerScope:clean()
	StadiumStrips.rest(lonely)
	for _, m in { towerRun, foreign, late, bad, linePart } do
		m:Destroy()
	end

	-- LedWalls off: the session writes none of them and takes no fixtures
	Mock.clearWarnings()
	local offVenue: any = table.clone(venue)
	local offShow: any = table.clone(venue.Show)
	offShow.Families = table.clone(venue.Show.Families)
	offShow.Families.LedWalls = false
	offVenue.Show = offShow
	local offSession = startLeds(offVenue, handle)
	check(live(fixtureAdded) == 0, "LedWalls off watches no fixture tag")
	frame = roomFrame(1, 1, ACCENT_A)
	render:Fire(1 / 60)
	check(litAtBuilt(allLit), "LedWalls off leaves every strip and bar as built")
	check(warnedWith("StadiumStrips") == 0, "LedWalls off warns nothing of the strips")
	check(bus.led == nil and bus.strobe == false, "LedWalls off leaves bus.led nil; the other room fields still write")
	offSession.scope:clean()
	offSession.release()

	-- a venue with no published Rave has no head levels: the room's fields are at Club, and off under reduce motion
	Mock.clearWarnings()
	local noRave: any = table.clone(venue)
	noRave.Rave = table.clone(venue.Rave)
	local noRaveSession = startLeds(noRave, handle)
	check(warnedWith("no published values") == 1, "a venue's Rave with no published values warns once")
	frame = washedFrame()
	render:Fire(1 / 60)
	check(busWritten(), "with no head levels the room's fields are on the venue's bus")
	localPlayer:SetAttribute(Kit.House.ReduceMotion, true)
	render:Fire(1 / 60)
	check(busClear(), "with no head levels reduce motion clears them")
	localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
	noRaveSession.scope:clean()
	noRaveSession.release()

	-- ---------------------------------------------------------------- the drum washes and haze cabinets (the session's)
	do
		local HZ = Kit.ClubLife.Rave.Haze
		local keys = SeoulRoom.keys(SeoulShowPlan)
		type Wash = { lens: any, light: any, transparency: number, colour: any }
		type Cabinet = { e: any, rate: number, colour: any, brightness: number, emission: number }
		local washes: { Wash } = {}
		for _, key in keys.washes do
			local lens = models[key]:FindFirstChild(R.Lens)
			local light: any = nil
			for _, child in lens:GetChildren() do
				light = if child:IsA("SpotLight") then child else light
			end
			table.insert(washes, { lens = lens, light = light, transparency = lens.Transparency, colour = lens.Color })
		end
		local cabinets: { Cabinet } = {}
		for _, key in keys.cabinets do
			for _, d in models[key]:GetDescendants() do
				if d:IsA("ParticleEmitter") then
					table.insert(cabinets, {
						e = d,
						rate = d.Rate,
						colour = d.Color,
						brightness = d.Brightness,
						emission = d.LightEmission,
					})
=======
			check(neverOver, "the selection's step never shows more ring heads than the cap")
			check(sawFade, "a head that stands down or comes back fades through the level's steps")
			check(
				biggest < (1 - headValues.coreT) / 2,
				`no head pops at a selection's step (its largest move {biggest})`
			)
			check(capShown() == capCount, "the step's fades done, the cap's ring heads are lit")
			StadiumRig.rest(capRig)
			check(capShown() == 0, "rest leaves every head dark")
			StadiumRig.close(capRig)
			-- the session on the real Beams reaches the cap: its cones, its flash boost and the heads' beat, on a new cones folder
			local capSession = startLeds(Kit.ShowVenues.hanmadang, handle)
			check(
				Kit.ShowVenues.hanmadang.Rave == Kit.ClubLife.Rave,
				"the stadium's Rave is the published one, so its heads have the beat grid that moves the selection"
			)
			local folder = Mock.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
			-- each lit cone's first ribbon by fixture id; how many ring heads and others are lit
			local function capCones(): ({ [string]: any }, number, number)
				local out: { [string]: any } = {}
				local capLitRings, capLitOthers = 0, 0
				for _, f in manifest.fixtures do
					local carrier = folder:FindFirstChild(f.bindingKey)
					for _, c in if carrier ~= nil then carrier:GetChildren() else {} do
						if c.ClassName == "Beam" and c.Enabled then
							out[f.id] = c
							capLitRings += if isRing[f.id] then 1 else 0
							capLitOthers += if isRing[f.id] then 0 else 1
							break
						end
					end
>>>>>>> main
				end
				return out, capLitRings, capLitOthers
			end
			local realBeat = levelsSeen.beat
			local forcedBeat: number? = 0
			levelsSeen.beat = function(_: any): number?
				return forcedBeat
			end
			localPlayer:SetAttribute(Kit.House.ReduceMotion, false)
			frame = capLit
			render:Fire(BEAT_FRAME)
			local capFirst, capLitRings, capLitOthers = capCones()
			check(capLitRings == capCount, `the session's real Beams cap the ring heads' cones ({capLitRings})`)
			check(
				capLitOthers == #manifest.fixtures - ringCount,
				`the session keeps every pylon head's cone lit ({capLitOthers})`
			)
			local capFull = true
			for _, c in capFirst do
				capFull = capFull and c.Brightness == realBeams.coneBrightness
				capFull = capFull and math.abs(c.Transparency.Keypoints - realBeams.coneT) < EPS
			end
			check(capFull, "the session's lit cones stand at the Beams' ConeBrightness and ConeT")
			forceBoost = venue.Rave.Levels.Event.FlashBoost
			render:Fire(BEAT_FRAME)
			local capBoosted = FixturePose.level(1, STEPS, forceBoost)
			local flashed, _, _ = capCones()
			local allBoosted = true
			local capConeBrightness = assert(realBeams.coneBrightness, "the stadium has no ConeBrightness")
			for id, c in flashed do
				allBoosted = allBoosted and capFirst[id] ~= nil
				allBoosted = allBoosted and math.abs(c.Brightness - capConeBrightness * capBoosted) < EPS
			end
			check(allBoosted, "a flash boosts the lit cones and lights none past the cap")
			forceBoost = nil
			render:Fire(BEAT_FRAME)
			-- the song's beat moves the selection through the session; no beat holds it
			forcedBeat = capValues.stepBeats * capValues.groups
			render:Fire(capValues.fade)
			render:Fire(capValues.fade)
			local capMoved, movedRings = capCones()
			local swapped = 0
			for id in capMoved do
				swapped += if isRing[id] and capFirst[id] == nil then 1 else 0
			end
			check(
				swapped > 0 and movedRings == capCount,
				`the session's beat moves the selection ({swapped} heads swapped)`
			)
			forcedBeat = nil
			render:Fire(capValues.fade)
			render:Fire(capValues.fade)
			local capHeld = capCones()
			local same = true
			for id in capMoved do
				same = same and capHeld[id] ~= nil
			end
			check(same, "no beat, as under reduce motion, holds the selection")
			levelsSeen.beat = realBeat
			capSession.scope:clean()
			capSession.release()
		end
		checkHeadCap()
	end
	stripSection()
end

-- a BASELINE frame's lasers
local function baselineLasers()
	local StadiumBaseLasers = require("../client/StadiumBaseLasers")
	local ClubSweep = require("../client/ClubSweep")
	local raveP = assert(ClubRave.params(Kit.ClubLife.Client))
	local detail = Kit.Detail
	local GAP = 1 / venue.Show.Flash.MaxRate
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
		lead = Kit.ClubLife.Client.CueLead,
	}
	local projectors: { RoomTypes.Projector } = {}
	for i, key in laserKeys do
		projectors[i] = { id = key, rayCount = BEAMS, coordinate = i, side = 1 }
	end
	local said: { string } = {}
	local function newBase(list: { RoomTypes.Projector }?): StadiumBaseLasers.Base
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
		local sec = ClubRave.newSection()
		ClubRave.section(sec, { { t = dropAt, kind = ClubRave.CUE.DROP, peak = false } }, pos, BEAT, raveP.RampBeats)
		return ClubRave.frame({}, raveP, level, pos / BEAT, BEAT, sec, 0.5, 0, 0, nil)
	end
	local EMPTY: any = { heads = {}, headCount = 0, room = nil, row = nil, accent = ACCENT_A, energy = 0 }
	local function litBeams(): number
		local count = 0
		for _, key in laserKeys do
			for _, b in laserBeams(key) do
				count += if b.Enabled then 1 else 0
			end
		end
		return count
	end
	local function endsOf(): { [any]: any }
		local out = {}
		for _, key in laserKeys do
			for k, b in laserBeams(key) do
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
	VenueColours.frame(colours, ACCENT_A, nil, true)
	StadiumRig.look(rig, nil)
	StadiumRig.render(rig, EMPTY, colours, DT)

	-- Rave, just after a drop (RaveLasers: inside DropFanBeats every group is on): the ease rises over one flash gap
	local base = newBase(projectors)
	local at = 20.1
	local heads = stateAt(ClubRave.RAVE, at, 20)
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
	local g1, yaw1, tilt1 = ClubRave.beam(own, 1, 1, BEAMS)
	check(a[1].x == yaw1 and a[1].y == tilt1 and a[1].intensity == g1, "a ray is ClubRave.beam's, at the full ease")
	check(b[1].x == -a[BEAMS].x, "the second unit mirrors the first")
	StadiumRig.render(rig, EMPTY, colours, DT, nil, nil, nil, frames)
	check(litBeams() > 0, `a BASELINE frame at Rave lights the lasers ({litBeams()})`)
	local endsThen = endsOf()
	heads = stateAt(ClubRave.RAVE, at + 0.25, 20)
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at + 0.25, DT)
	StadiumRig.render(rig, EMPTY, colours, DT, nil, nil, nil, frames)
	check(movedSince(endsThen) > 0, "their aims move from frame to frame")

	-- a dark cue and reduce motion (no state): dark at once
	check(StadiumBaseLasers.step(base, heads, true, false, true, at, DT) == nil, "a dark cue gives no frames")
	check(base.ease == 0, "a dark cue ends the ease")
	StadiumRig.render(rig, EMPTY, colours, DT, { dark = true })
	check(litBeams() == 0, "a dark cue holds every laser dark")
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at, 1)
	StadiumRig.render(rig, EMPTY, colours, DT, { dark = true }, nil, nil, frames)
	check(litBeams() == 0, "a dark cue wins over BASELINE's frames")
	check(StadiumBaseLasers.step(base, nil, true, false, false, at, DT) == nil, "reduce motion gives no frames")
	StadiumRig.render(rig, EMPTY, colours, DT)
	check(litBeams() == 0, "reduce motion leaves every laser dark")

	-- LASER SWEEP's frames win over BASELINE's
	frames = StadiumBaseLasers.step(base, heads, true, false, false, at, 1)
	local swept = laserFrame(function(_: number): RoomTypes.LaserRay
		return { x = 0, y = 0, intensity = 0, role = BASE, valid = true }
	end, 1, 1) :: any
	StadiumRig.render(rig, EMPTY, colours, DT, { dark = false, lasers = swept.room.lasers }, nil, nil, frames)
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
	VenueColours.frame(colours, ACCENT_A, nil, false)
	StadiumRig.render(rig, EMPTY, colours, DT, nil, nil, nil, frames)
	check(litBeams() > 0, "a level whose fixtures leave the accent off the lasers keeps them lit")
	local allWhite = true
	for _, key in laserKeys do
		for _, beam in laserBeams(key) do
			local white = colours.palette.white
			local c = beam.Color.Color
			allWhite = allWhite and (not beam.Enabled or (c.R == white.x and c.G == white.y and c.B == white.z))
		end
	end
	check(allWhite, "and every lit beam shows white")
	VenueColours.frame(colours, ACCENT_A, nil, true)

	-- Club: dark far from a drop; on a burst the club sweep, by its own sums stated here
	local club = newBase(projectors)
	local far = stateAt(ClubRave.CLUB, 20, 100)
	check(
		StadiumBaseLasers.step(club, far, true, false, false, 20, 1) == nil,
		"at Club no burst leaves the lasers dark"
	)
	local burst = stateAt(ClubRave.CLUB, 20.5, 20)
	local swell = 0.5
	frames = StadiumBaseLasers.step(club, burst, true, false, false, 20.5, 1)
	local rays = (assert(frames, "a burst at Club gives frames"))[1].rays
	local turn = 2 * math.pi
	local spread = detail.HEAD_SPREAD_MIN + (1 - detail.HEAD_SPREAD_MIN) * swell
	local sway = detail.LASER_SWEEP * math.sin(turn * 20.5 / detail.LASER_PERIOD)
	local span = detail.LASER_FAN / 2 + detail.LASER_SWEEP
	check(
		near(rays[1].x, (sway - spread * detail.LASER_FAN / 2) / span),
		"a burst's first ray stands at the fan's edge, swung"
	)
	check(near(rays[BEAMS].x, (sway + spread * detail.LASER_FAN / 2) / span), "its last ray at the other edge")
	check(near(rays[1].y, (1 - math.cos(turn * 20.5 / detail.LASER_TILT_PERIOD)) / 2), "its y the tilt's share")
	check(rays[1].intensity == 1 and rays[1].role == ACCENT, "at the full ease, in the accent")
	check(near(ClubSweep.ease(1, 1), 1) and near(ClubSweep.ease(1, 0), 0), "the ease runs 0 to 1")
	local lead = stateAt(ClubRave.CLUB, 20 - Kit.ClubLife.Client.CueLead / 2, 20)
	check(StadiumBaseLasers.step(club, lead, true, false, false, 20, 1) ~= nil, "the lead before a drop is a burst too")
	local afterBurst = stateAt(ClubRave.CLUB, 20 + detail.DROP_TIME + 1, 20)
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
	StadiumRig.render(rig, EMPTY, colours, DT)
	local realState = levelsSeen.state
	local liveState = heads
	levelsSeen.state = function(_: any): any
		return liveState
	end
	local roomHandle = table.clone(handle)
	roomHandle.room = { lasers = { projectors = projectors } }
	local function runSession(v: any): number
		local session = VenueRigSession.start({
			rig = rigModel,
			venueId = v.Id,
			venue = v,
			show = roomHandle,
			bus = bus,
			track = SoundNames.Attr.Track,
			warn = record,
		})
		frame = EMPTY
		for _ = 1, 3 do
			render:Fire(GAP)
		end
		local shown = litBeams()
		session.scope:clean()
		session.release()
		return shown
	end
	check(runSession(venue) > 0, "the session lights the lasers on a BASELINE frame")
	check(litBeams() == 0, "its stop rests them")
	local switchedOff = table.clone(venue)
	switchedOff.Show = table.clone(venue.Show)
	switchedOff.Show.Families = table.clone(venue.Show.Families)
	switchedOff.Show.Families.Lasers = false
	check(runSession(switchedOff) == 0, "the venue's Lasers family off gives no BASELINE lasers")
	levelsSeen.state = realState
	check(runSession(venue) == 0, "with no state (reduce motion, no grid) the session's lasers stay dark")
end
baselineLasers()

if failures > 0 then
	error(`{failures} check(s) failed`)
end
print("DONE ALL PASS")
