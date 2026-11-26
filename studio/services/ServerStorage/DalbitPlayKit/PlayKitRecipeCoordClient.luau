--!strict
-- The coordinated-firing play recipes' client half (brief 85, PlayKitRecipesCoord). What a player sees of a venue's rig
-- exists only in the Client data model: the rig's coordination attributes (CoordVenue.mark), the lights and beams its scripts
-- write, the landing light's client Folder and the stadium heads' drawn cones, so the server recipe asks for them through
-- PlayKitRecipeClient's remote. Staged with the rest of the client (PlayKit.stageClient) and handed each Kind.Coord request
-- by PlayKitRecipeClient:
--   { kind = Kind.Coord, what = Coord.Sample, venue, zone, durationS }   samples the venue's rig every frame for durationS
--       seconds and replies { found, census, samples, unread, landingFolder, limits }: found false (and why) when no rig of
--       that venue is in the client's Workspace (a tagged copy elsewhere is never read; limits is in the reply either way);
--       census and samples in PlayKitRecipeCoordRules' shape (Census, Sample), a sample only for a frame whose state
--       differs from the last one; unread the frames skipped for want of a playing track; limits the head limits this
--       client runs (stadium: its SeoulShowPlan.Production.HeadLimits page; inputs: its Kit's head inputs, as
--       PlayKitRecipeCoordLimits.Inputs)
--   { kind = Kind.Coord, what = Coord.Log, since }   the client's errors and warnings since `since` (PlayKitLog, noise
--       dropped): { errors = { { message, count } }, warnings = { { message, count } } }
--   { kind = Kind.Coord, what = Coord.Setting, name, value }   a player setting (its name, SettingsNames') changed as the
--       panel's own control changes it, through the panel's test entry (SettingsNames.Inst.Hook under its ScreenGui), when
--       value is given (nil: only read): { found, taken, value }
-- The clock: each RenderStepped frame (where the rigs read the zone player's TimePosition and write their fixtures:
-- RigSession) this reads the same player's TimePosition, and on the frame's Heartbeat, after every RenderStepped writer,
-- samples the rig and stamps the sample t with that read and at with the TimePosition read then. A backward jump (the
-- recipe's seek reaching this client after sampling began) drops the samples before it, so they stay in time order.
-- What a fixture of each family is (census ids in brackets), and when it is lit; white is CoordVenueLamps.colours' white
-- (Kit.LightColorLed) as its owner renders it:
--   lasers   every Beam under the rig that ends on an attachment named StadiumRigNames.TargetPrefix .. k [laser model/k]:
--            lit while Enabled and its Transparency's least keypoint is under 1. Its aim: the unit direction from
--            Attachment0 to Attachment1 in the frame of Attachment0's part (the laser's lens, which a ring carries as it
--            rides; LaserFan stores its aims in the same frame), so a ring's ride or a beam end stopping on the same line
--            is no turn
--   heads    ECLIPSE: the SpotLight of each lens under rig.Heads.<head>.Pan.Tilt [head]: lit while its Brightness is over 0
--            (its own Enabled is the landing light's, ClubRigHeads.landed), its direction the light's face in the world;
--            the stadium: each cone carrier in its StadiumRigNames.ConesFolder [carrier], lit while a Beam directly under
--            it is Enabled, its direction that beam's, its level its head's lens (the head model under the rig named as
--            the carrier, its Pan.Tilt.Lens part: StadiumHeads writes its Transparency from the head's level alone, where
--            the cone's beams also dim by the viewer's closeness to their axis, StadiumCones.dim); a head with no lens
--            reads level 0. Their white at the stadium is StadiumHeads' quantised white (each channel in
--            Kit.Detail.BEAM_FADE_STEPS steps, FixturePose.level)
--   strobes  ECLIPSE: the Light on each lens under rig.Strobes [strobe]; the stadium: the Light on the lens of each model
--            whose Family attribute is the plan's LedBar [model]: lit while Enabled with Brightness over 0
--   pars     ECLIPSE only: the SpotLight on each lens under rig.Pars [par], lit while its Brightness is over 0 (its own
--            Enabled is the landing light's, ClubRigPars.landed)
--   led      ECLIPSE's LED panels a pattern drives (PATTERN_PANELS: each Led element's wall, its parts with a Col
--            attribute) [panel]: lit while their Transparency is under Kit.Detail.LED_DIM. The console's LedFace is steady
--            decor no Led element addresses, so it is not read; the stadium's LED is not read here
--   peaks    the heads lit brighter than the rest (PlayKitRecipeCoordRules.peakSignature over an ECLIPSE lens light's
--            Brightness, a stadium head's lens opacity), for a pointer that walks by level
--   landing  lights: the lit SpotLights in the landing light's form (PlayKitRecipeCoordLanding.formed: shadowed, Angle
--            Kit.ShowCoord.Landing's or wider) in the venue's own landing light Folder (LandingLights.folderName of the
--            venue) or, at ECLIPSE, anywhere under its rig (a fixture's own light counts once it takes the form);
--            pools (the stadium only, the one venue that draws them): its cones' pool parts (StadiumRigNames.Pool) whose
--            beam is Enabled; cones: the stadium's lit heads; owned: ECLIPSE heads and pars lit with their own light
--            off
--   reduce   the player's REDUCE MOTION attribute (Kit.House.ReduceMotion) on each frame
-- Reads only; nothing in the place changes. Test: the judgements are the PlayKitRecipeCoord* modules' tests; this glue is
-- proved by a Play run against the calibrated rules. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordClient
-- (staged to PlayerGui.DalbitPlayKitClient). Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlayKitLog = require("./PlayKitLog")
local PlayKitNames = require("./PlayKitNames")
local PlayKitRecipeCoordLanding = require("./PlayKitRecipeCoordLanding")
local PlayKitRecipeCoordLimits = require("./PlayKitRecipeCoordLimits")
local PlayKitRecipeCoordRules = require("./PlayKitRecipeCoordRules")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitStaged = require("./PlayKitStaged")

local BuildNames = require(ReplicatedStorage.DalbitShared.BuildNames)
local ClubRigNames = require(ReplicatedStorage.DalbitClub.ClubRigNames)
local CoordSites = require(ReplicatedStorage.DalbitClub.Show.Coord.CoordSites)
local CoordVenue = require(ReplicatedStorage.DalbitClub.CoordVenue)
local CoordVenueLamps = require(ReplicatedStorage.DalbitClub.CoordVenueLamps)
local FixturePose = require(ReplicatedStorage.DalbitClub.FixturePose)
local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local LandingLights = require(ReplicatedStorage.DalbitClub.Show.Coord.LandingLights)
local MusicState = require(ReplicatedStorage.DalbitSound.MusicState)
local SeoulShowPlan = require(ReplicatedStorage.DalbitShared.SeoulShowPlan)
local StadiumRigNames = require(ReplicatedStorage.DalbitClub.StadiumRigNames)
local SettingsNames = require(ReplicatedStorage.DalbitPlayer.SettingsNames)
local VenueNames = require(ReplicatedStorage.DalbitClub.VenueNames)

type Sample = PlayKitRecipeCoordRules.Sample
type Census = PlayKitRecipeCoordRules.Census
type Dir = PlayKitRecipeCoordRules.Dir

local R = BuildNames.Rig
local Coord = PlayKitRecipeNames.Coord
local FAMILY = SeoulShowPlan.Production.Names.Family
local ATTR = CoordVenue.Attr
local FAM = PlayKitRecipeCoordRules.Fam
local CHAR = PlayKitRecipeCoordRules.Char
local RECORD_COS = math.cos(math.rad(PlayKitRecipeCoordRules.AimRecordDeg))
local LANDING_FORM = PlayKitRecipeCoordLanding.form(Kit.ShowCoord.Landing)
local ID_SEP = "/"
-- ECLIPSE's LED panel walls by the pattern slot's Led element (CoordSites.LedId) that drives them: the Wall element
-- shows on the LedWall (ClubRigLed); the other elements are lights, the halo and the corona, not panels
local PATTERN_PANELS: { [string]: string } = table.freeze({ [CoordSites.LedId.Wall] = ClubRigNames.Rig.LedWall })

-- one fixture's reader. level: how bright it shows (a Light's Brightness, a Beam's 1 less its least transparency, a
-- part's 1 less its Transparency; with byLens, a stadium head's, its lens part's 1 less its Transparency, 0 with no
-- lens), compared only within one family. dir: its last written direction
type Emitter = {
	id: string,
	inst: Instance,
	byLens: boolean,
	lens: BasePart?,
	lit: boolean,
	white: boolean,
	level: number,
	dir: Dir?,
	ownsEnabled: boolean,
}

type Fixtures = {
	families: { [string]: { Emitter } },
	pools: { Beam },
	-- every SpotLight under ECLIPSE's rig: a fixture's own light counts as a landing light once it takes the form (the
	-- stadium's landing lights are its Folder's alone)
	spots: { SpotLight },
	ecl: boolean,
	-- the heads' white as rendered (the stadium's cones: quantised; ECLIPSE's: the white itself)
	headWhite: Color3,
}

type Run = { samples: { Sample }, unread: number, last: Sample? }

local PlayKitRecipeCoordClient = {}

local function leastTransparency(sequence: NumberSequence): number
	local least = 1
	for _, key in sequence.Keypoints do
		least = math.min(least, key.Value)
	end
	return least
end

-- the venue's live rig model: the tagged model under Workspace (never a stored copy) whose venue attribute
-- (VenueNames.Default when it has none) is `venue`
local function rigOf(venue: string): Model?
	for _, tagged in CollectionService:GetTagged(VenueNames.Tag.Rig) do
		local named = tagged:GetAttribute(VenueNames.Attr.Venue)
		if
			tagged:IsA("Model")
			and tagged:IsDescendantOf(Workspace)
			and (if named == nil then VenueNames.Default else named) == venue
		then
			return tagged
		end
	end
	return nil
end

-- ownsEnabled: whether the light's Enabled is its fixture's own (false for a head's lens light, which the landing light
-- switches off while it lights the floor itself)
local function emitter(id: string, inst: Instance, ownsEnabled: boolean?): Emitter
	return {
		id = id,
		inst = inst,
		byLens = false,
		lens = nil,
		lit = false,
		white = false,
		level = 0,
		dir = nil,
		ownsEnabled = ownsEnabled ~= false,
	}
end

local function childrenOf(parent: Instance?): { Instance }
	return if parent ~= nil then parent:GetChildren() else {}
end

local function lampOf(lens: Instance?): Light?
	return if lens ~= nil then lens:FindFirstChildWhichIsA("Light") else nil
end

-- the laser beams under the rig, by their laser and number
local function lasersOf(rig: Model): { Emitter }
	local out: { Emitter } = {}
	local prefix = StadiumRigNames.TargetPrefix
	for _, d in rig:GetDescendants() do
		local target = if d:IsA("Beam") then d.Attachment1 else nil
		if target ~= nil and string.sub(target.Name, 1, #prefix) == prefix then
			local model = d:FindFirstAncestorWhichIsA("Model")
			local parent = d.Parent
			local name = if model ~= nil and model ~= rig then model.Name elseif parent ~= nil then parent.Name else ""
			table.insert(out, emitter(name .. ID_SEP .. string.sub(target.Name, #prefix + 1), d))
		end
	end
	return out
end

-- each light under a folder's models' lenses, by the model's name; ownsEnabled false where a landing light switches the
-- light off while it lights the floor itself (ECLIPSE's pars, ClubRigPars.landed)
local function lensLights(folder: Instance?, ownsEnabled: boolean?): { Emitter }
	local out: { Emitter } = {}
	for _, m in childrenOf(folder) do
		local light = lampOf(m:FindFirstChild(R.Lens))
		if light ~= nil then
			table.insert(out, emitter(m.Name, light, ownsEnabled))
		end
	end
	return out
end

local function eclipseHeads(rig: Model): { Emitter }
	local out: { Emitter } = {}
	for _, head in childrenOf(rig:FindFirstChild(R.Heads)) do
		local pan = head:FindFirstChild(R.Pan)
		local tilt = if pan ~= nil then pan:FindFirstChild(R.Tilt) else nil
		local spot = if tilt ~= nil then tilt:FindFirstChild(R.Lens) else nil
		local light = if spot ~= nil then spot:FindFirstChildWhichIsA("SpotLight") else nil
		if light ~= nil then
			table.insert(out, emitter(head.Name, light, false))
		end
	end
	return out
end

local function eclipsePanels(rig: Model): { Emitter }
	local out: { Emitter } = {}
	for _, wallName in PATTERN_PANELS do
		for _, panel in childrenOf(rig:FindFirstChild(wallName)) do
			if panel:IsA("BasePart") and panel:GetAttribute(R.Col) ~= nil then
				table.insert(out, emitter(panel.Name, panel))
			end
		end
	end
	return out
end

-- the stadium's heads' lens parts by head model name (each model under the rig holding Pan.Tilt.Lens)
local function stadiumLenses(rig: Model): { [string]: BasePart }
	local out: { [string]: BasePart } = {}
	for _, d in rig:GetDescendants() do
		local pan = if d:IsA("Model") then d:FindFirstChild(R.Pan) else nil
		local tilt = if pan ~= nil then pan:FindFirstChild(R.Tilt) else nil
		local lens = if tilt ~= nil then tilt:FindFirstChild(R.Lens) else nil
		if lens ~= nil and lens:IsA("BasePart") then
			out[d.Name] = lens
		end
	end
	return out
end

-- the stadium's cones: its folder's carriers, lit by a Beam directly under one, levelled by their head's lens
local function stadiumCones(rig: Model): { Emitter }
	local out: { Emitter } = {}
	local lenses = stadiumLenses(rig)
	for _, carrier in childrenOf(Workspace:FindFirstChild(StadiumRigNames.ConesFolder)) do
		local beam = carrier:FindFirstChildWhichIsA("Beam")
		if beam ~= nil then
			local e = emitter(carrier.Name, beam)
			e.byLens, e.lens = true, lenses[carrier.Name]
			table.insert(out, e)
		end
	end
	return out
end

-- the stadium's drawn pools: its cones' pool parts' beams
local function stadiumPools(): { Beam }
	local out: { Beam } = {}
	local folder = Workspace:FindFirstChild(StadiumRigNames.ConesFolder)
	if folder ~= nil then
		for _, d in folder:GetDescendants() do
			if d.Name == StadiumRigNames.Pool and d:IsA("BasePart") then
				local quad = d:FindFirstChildWhichIsA("Beam")
				if quad ~= nil then
					table.insert(out, quad)
				end
			end
		end
	end
	return out
end

local function stadiumStrobes(rig: Model): { Emitter }
	local out: { Emitter } = {}
	for _, d in rig:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute(StadiumRigNames.Attr.Family) == FAMILY.LedBar then
			local light = lampOf(d:FindFirstChild(R.Lens, true))
			if light ~= nil then
				table.insert(out, emitter(d.Name, light))
			end
		end
	end
	return out
end

-- every family's fixtures, and the pools, of the venue's rig alone
local function fixturesOf(rig: Model, isEclipse: boolean): Fixtures
	local families: { [string]: { Emitter } } = { [FAM.Lasers] = lasersOf(rig) }
	if isEclipse then
		families[FAM.Heads] = eclipseHeads(rig)
		families[FAM.Strobes] = lensLights(rig:FindFirstChild(R.Strobes))
		families[FAM.Pars] = lensLights(rig:FindFirstChild(R.Pars), false)
		families[FAM.Led] = eclipsePanels(rig)
	else
		families[FAM.Heads] = stadiumCones(rig)
		families[FAM.Strobes] = stadiumStrobes(rig)
	end
	local spots: { SpotLight } = {}
	local under: { Instance } = if isEclipse then rig:GetDescendants() else {}
	for _, d in under do
		if d:IsA("SpotLight") then
			table.insert(spots, d)
		end
	end
	return {
		families = families,
		pools = if isEclipse then {} else stadiumPools(),
		spots = spots,
		ecl = isEclipse,
		headWhite = Color3.new(),
	}
end

local function stateOf(e: Emitter, white: Color3)
	local inst = e.inst
	if inst:IsA("Beam") then
		local opacity = 1 - leastTransparency(inst.Transparency)
		e.lit = inst.Enabled and opacity > 0
		local lens = e.lens
		e.level = if not e.byLens then opacity elseif lens ~= nil then 1 - lens.Transparency else 0
		e.white = e.lit and inst.Color.Keypoints[1].Value == white
	elseif inst:IsA("Light") then
		e.level = inst.Brightness
		e.lit = inst.Brightness > 0 and (inst.Enabled or not e.ownsEnabled)
		e.white = e.lit and inst.Color == white
	elseif inst:IsA("BasePart") then
		e.level = 1 - inst.Transparency
		e.lit = inst.Transparency < Kit.Detail.LED_DIM
		e.white = e.lit and inst.Color == white
	end
end

-- a family's signature with each fixture's state read now
local function signature(list: { Emitter }, white: Color3): string
	local sig = table.create(#list)
	for i, e in list do
		stateOf(e, white)
		sig[i] = if e.white then CHAR.White elseif e.lit then CHAR.Lit else CHAR.Dark
	end
	return table.concat(sig)
end

local function tripleOf(v: Vector3): Dir
	return { v.X, v.Y, v.Z }
end

-- a beam's unit direction from its start to its end (PlayKitRecipeCoordRules.carried): in its start's part's frame when
-- carried, else in the world
local function beamDir(beam: Beam, carried: boolean): Dir?
	local a0, a1 = beam.Attachment0, beam.Attachment1
	if a0 == nil or a1 == nil then
		return nil
	end
	local part = a0.Parent
	local cf = if carried and part ~= nil and part:IsA("BasePart") then part.CFrame else CFrame.identity
	local axes = { tripleOf(cf.RightVector), tripleOf(cf.UpVector), tripleOf(-cf.LookVector) }
	return PlayKitRecipeCoordRules.carried(tripleOf(a0.WorldPosition), tripleOf(a1.WorldPosition), axes)
end

local function laserDir(e: Emitter): Dir?
	local inst = e.inst
	return if inst:IsA("Beam") then beamDir(inst, true) else nil
end

local function headDir(e: Emitter): Dir?
	local inst = e.inst
	if inst:IsA("Beam") then
		return beamDir(inst, false)
	elseif inst:IsA("SpotLight") then
		local lens = inst.Parent
		if lens ~= nil and lens:IsA("BasePart") then
			return tripleOf(lens.CFrame:VectorToWorldSpace(Vector3.FromNormalId(inst.Face)))
		end
	end
	return nil
end

-- the directions to write for a family: each lit fixture's that lit since the last frame or turned past the record
-- angle from its last written one; changed whether any was written
local function directions(list: { Emitter }, dirOf: (e: Emitter) -> Dir?): ({ [string]: Dir }, boolean)
	local out: { [string]: Dir } = {}
	local changed = false
	for i, e in list do
		if not e.lit then
			e.dir = nil
		else
			local d = dirOf(e)
			local last = e.dir
			if d ~= nil and (last == nil or last[1] * d[1] + last[2] * d[2] + last[3] * d[3] < RECORD_COS) then
				e.dir = d
				out[tostring(i)] = d
				changed = true
			end
		end
	end
	return out, changed
end

local function stringOf(attr: any): string?
	return if type(attr) == "string" then attr else nil
end

-- a SpotLight in the landing light's form (PlayKitRecipeCoordLanding.formed)
local function formed(light: SpotLight): boolean
	local lit = light.Enabled and light.Brightness > 0
	return PlayKitRecipeCoordLanding.formed({ lit = lit, angle = light.Angle, shadows = light.Shadows }, LANDING_FORM)
		== nil
end

local function landingOf(s: Sample, venue: string, fx: Fixtures)
	local folder = Workspace:FindFirstChild(LandingLights.folderName(venue))
	for _, d in childrenOf(folder) do
		for _, light in d:GetChildren() do
			if light:IsA("SpotLight") and formed(light) then
				s.lights += 1
			end
		end
	end
	for _, light in fx.spots do
		if formed(light) then
			s.lights += 1
		end
	end
	if fx.ecl then
		for _, fam in { FAM.Heads, FAM.Pars } do
			for _, e in fx.families[fam] do
				local inst = e.inst
				if e.lit and inst:IsA("Light") and not inst.Enabled then
					s.owned += 1
				end
			end
		end
	end
	for _, quad in fx.pools do
		if quad.Enabled then
			s.pools += 1
		end
	end
	s.cones = if fx.ecl then 0 else PlayKitRecipeCoordRules.lit(s, FAM.Heads)
end

-- one frame's sample; turned whether any aim or heading was written (such a frame always counts as new)
local function sampleOf(
	rig: Model,
	venue: string,
	fx: Fixtures,
	white: Color3,
	t: number,
	at: number
): (Sample, boolean)
	local fixtures: { [string]: string } = {}
	for fam, list in fx.families do
		fixtures[fam] = signature(list, if fam == FAM.Heads then fx.headWhite else white)
	end
	local heads = fx.families[FAM.Heads]
	local headLit, headLevels = table.create(#heads), table.create(#heads)
	for i, e in heads do
		headLit[i], headLevels[i] = e.lit, e.level
	end
	local aims, aimed = directions(fx.families[FAM.Lasers], laserDir)
	local heading, headed = directions(heads, headDir)
	local stage = rig:GetAttribute(ATTR.Stage)
	local s: Sample = {
		t = t,
		at = at,
		pattern = stringOf(rig:GetAttribute(ATTR.Pattern)),
		stage = if type(stage) == "number" then stage else 0,
		lead = stringOf(rig:GetAttribute(ATTR.Lead)),
		variant = stringOf(rig:GetAttribute(ATTR.Variant)),
		reduce = Players.LocalPlayer:GetAttribute(Kit.House.ReduceMotion) == true,
		fixtures = fixtures,
		peaks = PlayKitRecipeCoordRules.peakSignature(headLit, headLevels),
		aims = aims,
		heading = heading,
		lights = 0,
		pools = 0,
		cones = 0,
		owned = 0,
	}
	landingOf(s, venue, fx)
	return s, aimed or headed
end

-- whether two samples differ in anything but their clock and directions
local function same(a: Sample, b: Sample): boolean
	if
		a.pattern ~= b.pattern
		or a.stage ~= b.stage
		or a.lead ~= b.lead
		or a.variant ~= b.variant
		or a.reduce ~= b.reduce
		or a.peaks ~= b.peaks
		or a.lights ~= b.lights
		or a.pools ~= b.pools
		or a.cones ~= b.cones
		or a.owned ~= b.owned
	then
		return false
	end
	for fam, sig in a.fixtures do
		if b.fixtures[fam] ~= sig then
			return false
		end
	end
	return true
end

-- a white as a renderer that keeps each channel in `steps` steps shows it (FixturePose.light's colour)
local function renderedWhite(white: Color3, steps: number): Color3
	return Color3.new(
		FixturePose.level(white.R, steps),
		FixturePose.level(white.G, steps),
		FixturePose.level(white.B, steps)
	)
end

-- the head limits this client runs: the stadium page's and its Kit's head inputs
local function limitsNow(): { [string]: any }
	return { stadium = SeoulShowPlan.Production.HeadLimits, inputs = PlayKitRecipeCoordLimits.inputs(Kit) }
end

local function censusOf(venue: string, fx: Fixtures): Census
	local ids: { [string]: { string } } = {}
	for fam, list in fx.families do
		local named = table.create(#list)
		for i, e in list do
			named[i] = e.id
		end
		ids[fam] = named
	end
	return { venue = venue, ids = ids }
end

-- one Heartbeat's sample into run, stamped with the RenderStepped read (t) and the read now (at)
local function step(run: Run, rig: Model, venue: string, fx: Fixtures, white: Color3, t: number?, at: number?)
	if t == nil or at == nil then
		run.unread += 1
		return
	end
	local last = run.last
	if last ~= nil and t < last.t then
		-- the recipe's seek reaching this client's copy (MusicSync) after sampling began: the samples before it are the
		-- old position's, so the run starts again here and the samples stay in time order
		table.clear(run.samples)
		run.last = nil
		last = nil
	end
	local now, turned = sampleOf(rig, venue, fx, white, t, at)
	if last == nil or turned or not same(last, now) then
		table.insert(run.samples, now)
	end
	run.last = now
end

-- samples the rig for durationS seconds (the header's Coord.Sample)
local function sampleFor(rig: Model, venue: string, zone: any, durationS: number): Run & { fx: Fixtures }
	local isEclipse = venue == Kit.ShowVenues.eclipse.Id
	local fx = fixturesOf(rig, isEclipse)
	local _, white = CoordVenueLamps.colours(Kit)
	fx.headWhite = if isEclipse then white else renderedWhite(white, Kit.Detail.BEAM_FADE_STEPS)
	local watch = MusicState.watch(zone)
	local function position(): number?
		local player = watch.player()
		return if player ~= nil and player.IsPlaying then player.TimePosition else nil
	end
	local run: Run = { samples = {}, unread = 0, last = nil }
	local rendered: number? = nil
	local renderConn = RunService.RenderStepped:Connect(function()
		rendered = position()
	end)
	local started = os.clock()
	local ok, err = pcall(function()
		while os.clock() - started < durationS and rig.Parent ~= nil do
			RunService.Heartbeat:Wait()
			step(run, rig, venue, fx, white, rendered, position())
			rendered = nil
		end
	end)
	renderConn:Disconnect()
	watch.destroy()
	if not ok then
		error(err, 0)
	end
	return { samples = run.samples, unread = run.unread, last = run.last, fx = fx }
end

local function sampleRig(req: { [string]: any }): { [string]: any }
	local venue = req.venue
	local limits = limitsNow()
	local rig = if type(venue) == "string" then rigOf(venue) else nil
	if rig == nil or type(venue) ~= "string" then
		return {
			found = false,
			why = "no show rig of venue " .. tostring(venue) .. " in the client's world",
			limits = limits,
		}
	end
	local durationS = if type(req.durationS) == "number" then req.durationS else 0
	local run = sampleFor(rig, venue, req.zone, durationS)
	return {
		found = true,
		census = censusOf(venue, run.fx),
		samples = run.samples,
		unread = run.unread,
		landingFolder = Workspace:FindFirstChild(LandingLights.folderName(venue)) ~= nil,
		limits = limits,
	}
end

local function readLog(req: { [string]: any }): { [string]: any }
	local errors: { { message: string, count: number } } = {}
	local warnings: { { message: string, count: number } } = {}
	local read = PlayKitLog.read(if type(req.since) == "number" then req.since else 0)
	for _, e in read.errors do
		table.insert(errors, { message = e.message, count = e.count })
	end
	for _, e in read.warnings do
		table.insert(warnings, { message = e.message, count = e.count })
	end
	return { errors = errors, warnings = warnings }
end

-- a Coord.Setting request's answer (the header's)
local function setting(req: { [string]: any }): { [string]: any }
	local player = Players.LocalPlayer
	local gui = player:FindFirstChild(SettingsNames.Roblox.PlayerGui)
	local panel = if gui ~= nil then gui:FindFirstChild(SettingsNames.Inst.Gui) else nil
	local hook = if panel ~= nil then panel:FindFirstChild(SettingsNames.Inst.Hook) else nil
	if hook == nil or not hook:IsA("BindableFunction") then
		return { found = false, why = "no settings panel test entry on the client" }
	end
	local name = req.name
	if type(name) ~= "string" then
		return { found = false, why = "a setting request with no name" }
	end
	local taken = false
	if req.value ~= nil then
		taken = hook:Invoke(name, req.value) == true
	end
	return { found = true, taken = taken, value = player:GetAttribute(Kit.Settings.Client.Prefix .. name) }
end

-- the answer to a Kind.Coord request (PlayKitRecipeClient's); what the request is for is its `what`
function PlayKitRecipeCoordClient.answer(req: { [string]: any }): { [string]: any }
	local folder = PlayKitStaged.of(script)
	if req.what == Coord.Sample then
		return sampleRig(req)
	elseif req.what == Coord.Setting then
		return setting(req)
	elseif req.what == Coord.Log then
		local since = req.since
		if since == nil then
			since = folder:GetAttribute(PlayKitNames.Attr.OpenedAt)
		end
		return readLog({ since = since })
	end
	return { found = false, why = "unknown coord request " .. tostring(req.what) }
end

return table.freeze(PlayKitRecipeCoordClient)
