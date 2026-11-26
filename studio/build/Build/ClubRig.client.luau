--!strict
-- ECLIPSE light rig motion (phase 5c1), on each client, driven by the club's music: the moving heads scan the dance pit
-- and the VIP ledge and flash in place on drops; the strobes fire straight down on drops; the club fills with one colour
-- at a time (the wash, item 17: the heads' wash, their burst beams, the haze over the pit and the par cans); the LED
-- wall and the console's LED face run their patterns, the lasers fire on bursts and sweep and spread their fan, the
-- north glass's lines chase and the light under the flush door pulses, all with the music's level; the halo's glow lines
-- breathe with the set's swell, and the corona with the halo's glow; the VIP dance inlay pulses on the club signal.
-- This script is the rig's facade: its lookups, its two frame handlers and their order (render steps bound after the
-- rig session's, Kit.ClientGate.Render, so each frame renders the bus RaveRig's session wrote in it). The parts are the ClubRig*
-- ModuleScripts in ReplicatedStorage.DalbitClub (studio/club/client), each with its contract in its header:
--   ClubRigNames     the names ClubRig reads that no other module exports
--   ClubRigConfig    the build values, read once from this script's attributes
--   ClubRigFixtures  the rig's parts, found once (the heads, the floods, the lamps, the walls, the glass, the halo and
--                    corona, the haze and mist, the pars)
--   ClubRigState     the one state record the parts share (each field's writer in its header)
--   ClubRigBus       the rave bus this rig renders (RaveBus)
--   ClubRigLevels    the analyzer, the clock, the music's levels and the club signal (Swell, Beat, Burst, Drop)
--   ClubRigHook      RaveRig's ask and the bus's reads (README "ECLIPSE rave")
--   ClubRigDrops     the drops, peaks and bursts, from the level and the track's cue map (ClubCues)
--   ClubRigLook      the frame's flashes, levels and the wash's colour
--   ClubRigHeads     the heads' aim, ease, slew, light and lens, and their beams
--   ClubRigHaze      the wash's haze, the white mist and the silhouette haze's field
--   ClubRigPars      the par cans and the strobes
--   ClubRigLed       the LED walls, the north glass and the door's leak
--   ClubRigLasers    the lasers
--   ClubRigHalo      the halo's glow and the corona
--   ClubRigInlay     the VIP dance inlay (its own handler, after this one)
-- Cues: the rig model's Cue attribute (a string; phase 6 sets it on the server for DJ or staff control):
--   "Music"  (default, or unset) the music's show;
--   "Scan"   the heads scan at full speed and spread, steady; no drop flashes; the halo's glow (and the corona's) and the
--            haze on the swell; the lasers and the head beams on;
--   "Strobe" the heads flash in place with the strobes at the venue's flash cap (its Show.Flash MaxRate), continuously;
--            the lasers and the head beams on;
--   "Hold"   the heads and lasers stop where they are; every light, the halo's glow and the corona, the haze, the lasers
--            and the head beams steady at full; the colour holds;
--   "Off"    every rig light, panel, line (the halo's glow and the corona too), beam and the haze dark.
-- Reduce motion: while the local player's reduce motion setting is on (the player attribute that
-- ReplicatedStorage.ClubLife's ReduceMotion names; Kit.Settings), nothing flashes; read each frame, so it follows the
-- setting at once (each part's header says what it does instead).
-- Out of sight: the frames run while the camera is within Kit.ClientGate.ClubRig.Margin studs of the rig's bounding
-- box and stop once it is Hysteresis beyond that (ProximityGate; the check runs every Interval seconds, and the box is
-- taken once at the start). Stopped, each handler returns at once, the rig keeps its last look, the club signal's Swell
-- and Beat are 0 and Burst false (ClubRigLevels.rest), and the rig's BuildNames.Rig.Dormant attribute is true. Running
-- again, ClubRigLevels.resume re-anchors the clock and the drop averages as joining mid-set does, so the time away is
-- no drop. No camera yet counts as near; a rig that is not a Model has no box, runs everywhere and says so once.
-- Stopped for good when destroyed or once out of the game (a streamed-out rig is parented to nil, not destroyed): its
-- handlers off and its landing lights destroyed.
-- Nothing it sets replicates. Values are attributes the build wrote on this script (Kit.Detail, Kit.Light, the colours,
-- and the pit's box on the Building's frame). Template (RunContext Client, disabled): Build clones it into the Eclipse
-- zone's Rig model. Mirror of studio/build/Build/ClubRig.client.luau in the project folder.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- the names: the club's (ReplicatedStorage.DalbitClub.ClubNames, ClubRigNames) and the build's (BuildNames.Rig, from
-- ReplicatedStorage.DalbitShared.BuildNames)
type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ClubRigNames = typeof(require(ReplicatedStorage.DalbitClub.ClubRigNames))
type BuildNames = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
type Kit = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type ProximityGate = typeof(require(ReplicatedStorage.DalbitShared.ProximityGate))
local ClubNames: ClubNames, ClubRigNames: ClubRigNames, BuildNames: BuildNames
local Kit: Kit, ProximityGate: ProximityGate
do
	-- the names this script needs before it has the names: the club's module folder (ClubNames.Inst.DalbitClub) and
	-- its names modules, and the clients' shared folder (PlaceNames.Shared) with the build's names, Kit and the
	-- proximity gate in it
	local CLUB, CLUB_NAMES, RIG_NAMES = "DalbitClub", "ClubNames", "ClubRigNames"
	local SHARED, BUILD_NAMES, KIT, GATE = "DalbitShared", "BuildNames", "Kit", "ProximityGate"
	local club = ReplicatedStorage:WaitForChild(CLUB)
	local shared = ReplicatedStorage:WaitForChild(SHARED)
	ClubNames = require(club:WaitForChild(CLUB_NAMES)) :: ClubNames
	ClubRigNames = require(club:WaitForChild(RIG_NAMES)) :: ClubRigNames
	BuildNames = require(shared:WaitForChild(BUILD_NAMES)) :: BuildNames
	Kit = require(shared:WaitForChild(KIT)) :: Kit
	ProximityGate = require(shared:WaitForChild(GATE)) :: ProximityGate
end

-- the parts (P5: each typed from its fixed place, found by ClubRigNames.Module)
type ClubCues = typeof(require(ReplicatedStorage.DalbitClub.ClubCues))
type ClubRigBus = typeof(require(ReplicatedStorage.DalbitClub.ClubRigBus))
type ClubRigConfig = typeof(require(ReplicatedStorage.DalbitClub.ClubRigConfig))
type ClubRigFixtures = typeof(require(ReplicatedStorage.DalbitClub.ClubRigFixtures))
type ClubRigState = typeof(require(ReplicatedStorage.DalbitClub.ClubRigState))
type ClubRigLevels = typeof(require(ReplicatedStorage.DalbitClub.ClubRigLevels))
type ClubRigHook = typeof(require(ReplicatedStorage.DalbitClub.ClubRigHook))
type ClubRigDrops = typeof(require(ReplicatedStorage.DalbitClub.ClubRigDrops))
type ClubRigLook = typeof(require(ReplicatedStorage.DalbitClub.ClubRigLook))
type ClubRigHeads = typeof(require(ReplicatedStorage.DalbitClub.ClubRigHeads))
type ClubRigHaze = typeof(require(ReplicatedStorage.DalbitClub.ClubRigHaze))
type ClubRigPars = typeof(require(ReplicatedStorage.DalbitClub.ClubRigPars))
type ClubRigLed = typeof(require(ReplicatedStorage.DalbitClub.ClubRigLed))
type ClubRigLasers = typeof(require(ReplicatedStorage.DalbitClub.ClubRigLasers))
type ClubRigHalo = typeof(require(ReplicatedStorage.DalbitClub.ClubRigHalo))
type ClubRigInlay = typeof(require(ReplicatedStorage.DalbitClub.ClubRigInlay))
type LandingRig = typeof(require(ReplicatedStorage.DalbitClub.LandingRig))
type CoordVenueLamps = typeof(require(ReplicatedStorage.DalbitClub.CoordVenueLamps))
local club = ReplicatedStorage:WaitForChild(ClubNames.Inst.DalbitClub)
local M = ClubRigNames.Module
local ClubCues = require(club:WaitForChild(M.ClubCues)) :: ClubCues
local Bus = require(club:WaitForChild(M.ClubRigBus)) :: ClubRigBus
local Config = require(club:WaitForChild(M.ClubRigConfig)) :: ClubRigConfig
local Fixtures = require(club:WaitForChild(M.ClubRigFixtures)) :: ClubRigFixtures
local State = require(club:WaitForChild(M.ClubRigState)) :: ClubRigState
local Levels = require(club:WaitForChild(M.ClubRigLevels)) :: ClubRigLevels
local Hook = require(club:WaitForChild(M.ClubRigHook)) :: ClubRigHook
local Drops = require(club:WaitForChild(M.ClubRigDrops)) :: ClubRigDrops
local Look = require(club:WaitForChild(M.ClubRigLook)) :: ClubRigLook
local Heads = require(club:WaitForChild(M.ClubRigHeads)) :: ClubRigHeads
local Haze = require(club:WaitForChild(M.ClubRigHaze)) :: ClubRigHaze
local Pars = require(club:WaitForChild(M.ClubRigPars)) :: ClubRigPars
local Led = require(club:WaitForChild(M.ClubRigLed)) :: ClubRigLed
local Lasers = require(club:WaitForChild(M.ClubRigLasers)) :: ClubRigLasers
local Halo = require(club:WaitForChild(M.ClubRigHalo)) :: ClubRigHalo
local Inlay = require(club:WaitForChild(M.ClubRigInlay)) :: ClubRigInlay
local Lamps = require(club:WaitForChild(M.CoordVenueLamps)) :: CoordVenueLamps

local R = BuildNames.Rig

-- the ObjectValue named name in this script, or nil (with a warning) without one
local function ref(name: string): ObjectValue?
	local v = script:FindFirstChild(name)
	if v ~= nil and v:IsA("ObjectValue") then
		return v
	end
	warn("ClubRig: no ObjectValue " .. name .. " in the script; what it names stays as built")
	return nil
end

-- the rig's lookups: its model, the build values, ClubLife, the parts, the set's AudioPlayer and the analyzer on it
local rig = assert(script.Parent, "ClubRig: the script has no rig model")
local cfg = Config.read(function(name: string): any
	return script:GetAttribute(name)
end)
local clubLife = ReplicatedStorage:WaitForChild(ClubNames.Inst.ClubLife)
local fx = Fixtures.find(rig, script, clubLife, cfg)
local musicRef, door = ref(R.Music), ref(R.Door)
local musicValue = if musicRef ~= nil then musicRef.Value else nil
local music = if musicValue ~= nil and musicValue:IsA("AudioPlayer") then musicValue else nil
local analyzer = Levels.analyzer(script, music)
local s = State.new(rig, script, clubLife, music, analyzer, cfg, fx, Bus.of(rig), ClubCues.new(warn))
local inlay = Inlay.new(ref(R.VipDance))
-- the pattern slot's lamps in the lasers' colours (brief 85)
s.lampAccents, s.lampWhite = Lamps.colours(Kit)

-- the landing light (brief 85 item 6): none, and its module not loaded, while Kit.ShowCoord.Landing.Enabled is false
local Landing: LandingRig? = nil
local landing: typeof(require(ReplicatedStorage.DalbitClub.LandingRig).new(rig)) = nil
local feedLanding: ((number, Vector3, Vector3, number, number, number, number, number) -> ())? = nil
-- whether a real landing light owns a head's or par's floor (its own SpotLight is then off), and the answer of none owning
local owning: ((number) -> boolean)? = nil
local function owningNone(_: number): boolean
	return false
end
-- the pars' landing keys follow every head's (ClubRigPars.land and landed)
local parKeys = #s.fx.heads
if Kit.ShowCoord.Landing.Enabled then
	local module = require(club:WaitForChild(M.LandingRig)) :: LandingRig
	local made = module.new(rig)
	Landing, landing = module, made
	if made ~= nil then
		feedLanding = function(key, hit, from, radius, level, r, g, b)
			module.add(made, key, hit, from, radius, level, r, g, b)
		end
		owning = function(key)
			return module.owns(made, key)
		end
	end
end

-- one frame, its parts in the order their writes land
local function frame(dt: number)
	s.dt = dt
	Levels.clock(s)
	local cue = rig:GetAttribute(R.Cue)
	s.cue = if type(cue) == "string" then cue else R.CueDefault
	Levels.step(s)
	local life = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	s.life = life
	-- reduce motion, this player's (the player attribute ClubLife's ReduceMotion names)
	local calmName = if life ~= nil then life:GetAttribute(ClubNames.Config.ReduceMotion) else nil
	s.calm = type(calmName) == "string" and Players.LocalPlayer:GetAttribute(calmName) == true
	Hook.ask(s)
	Drops.step(s)
	Look.flashes(s)
	Look.levels(s)
	Look.wash(s)
	Heads.step(s)
	Heads.beams(s)
	Haze.step(s)
	Pars.pars(s)
	Pars.strobes(s)
	if Landing ~= nil and landing ~= nil and feedLanding ~= nil then
		-- a playing pattern's landing brightness (the bus's lamps, RaveBus), else the Kit default; the heads' spots and
		-- the pars' (as this frame lit them), the pars keyed after every head
		local lamps = s.lamps
		local radius = Kit.ShowCoord.Landing.EclipseRadius
		Landing.setBase(landing, if lamps ~= nil then lamps.landing else nil)
		Landing.begin(landing)
		Heads.land(s, radius, feedLanding)
		Pars.land(s, radius, parKeys, feedLanding)
		Landing.commit(landing)
		if owning ~= nil then
			Heads.landed(s, owning)
			Pars.landed(s, parKeys, owning)
		end
	end
	Led.walls(s)
	Lasers.step(s)
	Led.glass(s)
	Halo.step(s)
	Led.leak(s, door)
	-- the club signal (Beat waits for the client values in ReplicatedStorage.ClubLife)
	Levels.beat(s)
	Levels.signal(s)
end

-- the rig's box, taken once (the rig streams in whole): the camera's distance to it gates the frames
local boxFrame: CFrame?, boxHalf: Vector3?
if rig:IsA("Model") then
	local at, size = rig:GetBoundingBox()
	boxFrame, boxHalf = at, size / 2
else
	warn("ClubRig: the rig is not a Model, so it has no box; the frames run wherever the camera is")
end

-- the camera's distance to the rig's box, or nil without a camera or a box
local function cameraDistance(): number?
	local camera = workspace.CurrentCamera
	if camera == nil or boxFrame == nil or boxHalf == nil then
		return nil
	end
	local p = boxFrame:PointToObjectSpace(camera.CFrame.Position)
	return ProximityGate.boxDistance(p.X, p.Y, p.Z, boxHalf.X, boxHalf.Y, boxHalf.Z)
end

local near = Kit.ClientGate.ClubRig
local gate = ProximityGate.new(near.Margin, near.Hysteresis, near.Interval)

-- the frame and the inlay as render steps after the rig session's (Kit.ClientGate.Render), so the frame renders the bus
-- the session wrote this frame
local render = Kit.ClientGate.Render
local renderAt = Enum.RenderPriority.Camera.Value + render.RigAfter
local steps = { render.RigStep, render.InlayStep }
RunService:BindToRenderStep(render.RigStep, renderAt, function(dt: number)
	local active, changed = ProximityGate.step(gate, dt, cameraDistance)
	if changed then
		rig:SetAttribute(R.Dormant, not active)
		if active then
			Levels.resume(s)
		else
			Levels.rest(s)
			if Landing ~= nil and landing ~= nil then
				Landing.begin(landing)
				Landing.commit(landing)
				Heads.landed(s, owningNone)
				Pars.landed(s, parKeys, owningNone)
			end
		end
	end
	if active then
		frame(dt)
	end
end)
RunService:BindToRenderStep(render.InlayStep, renderAt, function(dt: number)
	if gate.active then
		Inlay.step(inlay, s, dt)
	end
end)
-- stopped once, when destroyed (a rebuild) or out of the game (the rig streamed out, which parents it to nil and never
-- destroys it): its handlers off and the landing light's lights gone, so a streamed-out rig feeds nothing and the copy
-- that runs when it streams back in is the only one
local destroying: RBXScriptConnection
local leaving: RBXScriptConnection
local stopped = false
local function stop()
	if stopped then
		return
	end
	stopped = true
	destroying:Disconnect()
	leaving:Disconnect()
	if Landing ~= nil and landing ~= nil then
		Landing.destroy(landing)
		Heads.landed(s, owningNone)
		Pars.landed(s, parKeys, owningNone)
	end
	for _, step in steps do
		RunService:UnbindFromRenderStep(step)
	end
end
destroying = script.Destroying:Connect(stop)
leaving = script.AncestryChanged:Connect(function()
	if not script:IsDescendantOf(game) then
		stop()
	end
end)
