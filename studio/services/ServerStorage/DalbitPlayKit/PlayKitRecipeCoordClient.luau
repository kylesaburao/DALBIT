--!strict
-- The coordinated-firing play recipes' client half (brief 85, PlayKitRecipesCoord). What a player sees of a venue's rig
-- exists only in the Client data model: the rig's coordination attributes (CoordVenue.mark), the lights and beams its scripts
-- write, the landing light's client Folder and the stadium heads' drawn cones, so the server recipe asks for them through
-- PlayKitRecipeClient's remote. Staged with the rest of the client (PlayKit.stageClient) and handed each Kind.Coord request
-- by PlayKitRecipeClient:
--   { kind = Kind.Coord, what = Coord.Sample, venue, zone, durationS }   samples the venue's rig every frame for durationS
--       seconds and replies { found, census, samples, unread }: found false (and why) when no rig of that venue is in the
--       client's Workspace (a tagged copy elsewhere is never read); the census of fixtures found; samples
--       (PlayKitRecipeCoordRules.Sample) only for a frame whose state differs from the last one, t the zone's song second
--       on the clock the lights follow: the zone player's own
--       TimePosition (MusicState.watch's player, the AudioPlayer each rig reads: RigStadium's and RigClub's input, which
--       MusicSync keeps within its tolerance of the published stamps, so the stamps over ListenerClock are not the rig's
--       clock); a backward jump (the recipe's seek reaching this client after sampling began) drops the samples before
--       it, so they stay in time order; unread the frames skipped for want of a playing track
--   { kind = Kind.Coord, what = Coord.Log, since }   the client's errors since `since` (PlayKitLog, noise dropped):
--       { errors = { { message, count } } }
--   { kind = Kind.Coord, what = Coord.Setting, name, value }   a player setting (its name, SettingsNames') changed as the
--       panel's own control changes it, through the panel's test entry (SettingsNames.Inst.Hook under its ScreenGui), when
--       value is given (nil: only read): { found, taken, value }: found false (and why) with no entry, taken whether the
--       panel took the change, value the setting's player attribute as this client reads it (Kit.Settings.Client.Prefix ..
--       name)
-- What a fixture of each family is, and when it is lit:
--   lasers   every Beam under the rig that ends on an attachment named StadiumRigNames.TargetPrefix .. k: lit while Enabled
--            and its Transparency's least keypoint is under 1; white by its colour. aimMoved counts lit beams whose end
--            (Attachment1.WorldPosition) moved since the last frame they were lit
--   heads    ECLIPSE: the SpotLight of each lens under rig.Heads.<head>.Pan.Tilt: lit while its Brightness is over 0 (its
--            own Enabled is the landing light's, ClubRigHeads.landed); the stadium: each cone carrier in the client's
--            StadiumRigNames.ConesFolder, lit while a Beam directly under it is Enabled
--   strobes  ECLIPSE: the Light on each lens under rig.Strobes; the stadium: the Light on the lens of each model whose
--            Family attribute is the plan's LedBar: lit while Enabled with Brightness over 0
--   led      ECLIPSE's LED panels a pattern drives (PATTERN_PANELS: each Led element's wall, its parts with a Col
--            attribute): lit while their Transparency is under Kit.Detail.LED_DIM. The console's LedFace is steady decor no
--            Led element addresses, so it is not read (the director's ruling on REDUCE MOTION's "no white": the pattern's
--            white hits and flashes); the stadium's LED is not read here
--   peaks    the heads lit brighter than the rest (PlayKitRecipeCoordRules.peakSignature over each head's level: an
--            ECLIPSE lens light's Brightness, a stadium cone beam's opacity), for a pointer that walks by level
--   white    a lit fixture whose colour is CoordVenueLamps.colours' white (Kit.LightColorLed) as its owner renders it:
--            the stadium's cones take StadiumHeads' colour, each channel kept in Kit.Detail.BEAM_FADE_STEPS steps
--            (FixturePose.level, RigStadiumSetup's head steps), so their white is that quantised white
--   landing  lights: the SpotLights lit (Enabled, Brightness over 0) in the landing light's Folder (LandingRig's Names.Folder);
--            pools: the stadium cones' pool parts (StadiumRigNames.Pool) whose beam is Enabled; cones: the stadium's lit
--            heads (each may draw a pool); owned: ECLIPSE heads lit with their own lens light off
-- Reads only; nothing in the place changes. Test: the judgements are tests/playkit_recipe_coord_rules.luau's; this glue is
-- proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordClient (staged to
-- PlayerGui.DalbitPlayKitClient). Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlayKitLog = require("./PlayKitLog")
local PlayKitNames = require("./PlayKitNames")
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
local LandingRig = require(ReplicatedStorage.DalbitClub.LandingRig)
local MusicState = require(ReplicatedStorage.DalbitSound.MusicState)
local SeoulShowPlan = require(ReplicatedStorage.DalbitShared.SeoulShowPlan)
local StadiumRigNames = require(ReplicatedStorage.DalbitClub.StadiumRigNames)
local SettingsNames = require(ReplicatedStorage.DalbitPlayer.SettingsNames)
local VenueNames = require(ReplicatedStorage.DalbitClub.VenueNames)

type Sample = PlayKitRecipeCoordRules.Sample
type Census = PlayKitRecipeCoordRules.Census

local R = BuildNames.Rig
local Coord = PlayKitRecipeNames.Coord
local FAMILY = SeoulShowPlan.Production.Names.Family
local ATTR = CoordVenue.Attr
local LIT, DARK = "1", "0"
-- ECLIPSE's LED panel walls by the pattern slot's Led element (CoordSites.LedId) that drives them: the Wall element
-- shows on the LedWall (ClubRigLed); the other elements are lights, the halo and the corona, not panels
local PATTERN_PANELS: { [string]: string } = table.freeze({ [CoordSites.LedId.Wall] = ClubRigNames.Rig.LedWall })

-- one fixture's reader: whether it is lit, and whether it shows white
-- level: how bright it shows (a Light's Brightness, a Beam's 1 less its least transparency, a part's 1 less its
-- Transparency), compared only within one family for the heads' peaks
type Emitter = {
	inst: Instance,
	lit: boolean,
	white: boolean,
	level: number,
	end0: Vector3?,
	was: boolean,
	ownsEnabled: boolean,
}

local PlayKitRecipeCoordClient = {}

local function leastTransparency(sequence: NumberSequence): number
	local least = 1
	for _, key in sequence.Keypoints do
		least = math.min(least, key.Value)
	end
	return least
end

local function firstColour(sequence: ColorSequence): Color3
	return sequence.Keypoints[1].Value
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
local function emitter(inst: Instance, ownsEnabled: boolean?): Emitter
	return {
		inst = inst,
		lit = false,
		white = false,
		level = 0,
		end0 = nil,
		was = false,
		ownsEnabled = ownsEnabled ~= false,
	}
end

type Fixtures = {
	lasers: { Emitter },
	heads: { Emitter },
	strobes: { Emitter },
	led: { Emitter },
	pools: { Beam },
	ecl: boolean,
	-- the heads' white as rendered (the stadium's cones: quantised; ECLIPSE's: the white itself)
	headWhite: Color3,
}

local function lampOf(lens: Instance?): Light?
	return if lens ~= nil then lens:FindFirstChildWhichIsA("Light") else nil
end

local function childrenOf(parent: Instance?): { Instance }
	return if parent ~= nil then parent:GetChildren() else {}
end

-- the laser beams under the rig, and the ECLIPSE families by the rig's own folders
local function fixturesOf(rig: Model, isEclipse: boolean): Fixtures
	local out: Fixtures =
		{ lasers = {}, heads = {}, strobes = {}, led = {}, pools = {}, ecl = isEclipse, headWhite = Color3.new() }
	for _, d in rig:GetDescendants() do
		if d:IsA("Beam") then
			local target = d.Attachment1
			if
				target ~= nil
				and string.sub(target.Name, 1, #StadiumRigNames.TargetPrefix) == StadiumRigNames.TargetPrefix
			then
				table.insert(out.lasers, emitter(d))
			end
		end
	end
	if isEclipse then
		for _, head in childrenOf(rig:FindFirstChild(R.Heads)) do
			local pan = head:FindFirstChild(R.Pan)
			local tilt = if pan ~= nil then pan:FindFirstChild(R.Tilt) else nil
			local spot = if tilt ~= nil then tilt:FindFirstChild(R.Lens) else nil
			local light = if spot ~= nil then spot:FindFirstChildWhichIsA("SpotLight") else nil
			if light ~= nil then
				table.insert(out.heads, emitter(light, false))
			end
		end
		for _, strobe in childrenOf(rig:FindFirstChild(R.Strobes)) do
			local light = lampOf(strobe:FindFirstChild(R.Lens))
			if light ~= nil then
				table.insert(out.strobes, emitter(light))
			end
		end
		for _, wallName in PATTERN_PANELS do
			for _, panel in childrenOf(rig:FindFirstChild(wallName)) do
				if panel:IsA("BasePart") and panel:GetAttribute(R.Col) ~= nil then
					table.insert(out.led, emitter(panel))
				end
			end
		end
	else
		for _, d in rig:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute(StadiumRigNames.Attr.Family) == FAMILY.LedBar then
				local light = lampOf(d:FindFirstChild(R.Lens, true))
				if light ~= nil then
					table.insert(out.strobes, emitter(light))
				end
			end
		end
	end
	return out
end

-- the stadium's cones now: the folder's carriers, lit by a Beam directly under one; pools their pool parts' beams
local function conesNow(): { Emitter }
	local out: { Emitter } = {}
	local folder = Workspace:FindFirstChild(StadiumRigNames.ConesFolder)
	for _, carrier in childrenOf(folder) do
		local beam = carrier:FindFirstChildWhichIsA("Beam")
		if beam ~= nil then
			table.insert(out, emitter(beam))
		end
	end
	return out
end

local function poolsNow(): { Beam }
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

-- what LandingRig exports of its names: its Folder, once it exports them
type LandingRigNames = { Names: { Folder: string }? }

local function landingFolder(): Instance?
	local exported = LandingRig :: unknown
	local names = (exported :: LandingRigNames).Names
	return if names ~= nil then Workspace:FindFirstChild(names.Folder) else nil
end

local function stateOf(e: Emitter, white: Color3)
	local inst = e.inst
	if inst:IsA("Beam") then
		e.level = 1 - leastTransparency(inst.Transparency)
		e.lit = inst.Enabled and e.level > 0
		e.white = e.lit and firstColour(inst.Color) == white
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

-- counts and the signature over a family's emitters, their state read now
local function tally(list: { Emitter }, white: Color3, edges: boolean): (number, number, string, number)
	local lit, shown, onEdges = 0, 0, 0
	local sig = table.create(#list)
	for i, e in list do
		stateOf(e, white)
		if e.lit then
			lit += 1
			sig[i] = LIT
			if edges and not e.was then
				onEdges += 1
			end
		else
			sig[i] = DARK
		end
		if e.white then
			shown += 1
		end
		e.was = e.lit
	end
	return lit, shown, table.concat(sig), onEdges
end

local function numberOf(attr: any): number
	return if type(attr) == "number" then attr else 0
end

local function stringOf(attr: any): string?
	return if type(attr) == "string" then attr else nil
end

local function sampleOf(rig: Model, fx: Fixtures, white: Color3, song: number): Sample
	local lasers, whiteLasers, sigLasers = tally(fx.lasers, white, false)
	local aimMoved = 0
	for _, e in fx.lasers do
		local beam = e.inst :: Beam
		local end1 = if beam.Attachment1 ~= nil then beam.Attachment1.WorldPosition else nil
		if e.lit and end1 ~= nil then
			if e.end0 ~= nil and e.end0 ~= end1 then
				aimMoved += 1
			end
			e.end0 = end1
		else
			e.end0 = nil
		end
	end
	local headList: { Emitter } = if fx.ecl then fx.heads else conesNow()
	local heads, whiteHeads, sigHeads = tally(headList, fx.headWhite, false)
	local headLit, headLevels = table.create(#headList), table.create(#headList)
	for i, e in headList do
		headLit[i], headLevels[i] = e.lit, e.level
	end
	local strobes, whiteStrobes, sigStrobes, edges = tally(fx.strobes, white, true)
	local led, whiteLed = tally(fx.led, white, false)
	local lights, owned = 0, 0
	local folder = landingFolder()
	for _, d in childrenOf(folder) do
		for _, light in d:GetChildren() do
			if light:IsA("SpotLight") and light.Enabled and light.Brightness > 0 then
				lights += 1
			end
		end
	end
	if fx.ecl then
		for _, e in fx.heads do
			local spot = e.inst :: SpotLight
			if e.lit and not spot.Enabled then
				owned += 1
			end
		end
	end
	local pools = 0
	for _, quad in poolsNow() do
		if quad.Enabled then
			pools += 1
		end
	end
	return {
		t = song,
		pattern = stringOf(rig:GetAttribute(ATTR.Pattern)),
		stage = numberOf(rig:GetAttribute(ATTR.Stage)),
		lead = stringOf(rig:GetAttribute(ATTR.Lead)),
		variant = stringOf(rig:GetAttribute(ATTR.Variant)),
		lasers = lasers,
		heads = heads,
		strobes = strobes,
		led = led,
		whiteLasers = whiteLasers,
		whiteHeads = whiteHeads,
		whiteStrobes = whiteStrobes,
		whiteLed = whiteLed,
		edges = edges,
		sigLasers = sigLasers,
		sigHeads = sigHeads,
		sigStrobes = sigStrobes,
		sigHeadPeaks = PlayKitRecipeCoordRules.peakSignature(headLit, headLevels),
		aimMoved = aimMoved,
		lights = lights,
		pools = pools,
		cones = if fx.ecl then 0 else heads,
		owned = owned,
	}
end

-- whether two samples differ in anything but their song second (a sample with a moved aim always counts as new)
local function same(a: Sample, b: Sample): boolean
	return a.pattern == b.pattern
		and a.stage == b.stage
		and a.lead == b.lead
		and a.variant == b.variant
		and a.lasers == b.lasers
		and a.heads == b.heads
		and a.strobes == b.strobes
		and a.led == b.led
		and a.whiteLasers == b.whiteLasers
		and a.whiteHeads == b.whiteHeads
		and a.whiteStrobes == b.whiteStrobes
		and a.whiteLed == b.whiteLed
		and a.edges == b.edges
		and a.sigLasers == b.sigLasers
		and a.sigHeads == b.sigHeads
		and a.sigStrobes == b.sigStrobes
		and a.sigHeadPeaks == b.sigHeadPeaks
		and a.aimMoved == 0
		and b.aimMoved == 0
		and a.lights == b.lights
		and a.pools == b.pools
		and a.cones == b.cones
		and a.owned == b.owned
end

-- a white as a renderer that keeps each channel in `steps` steps shows it (FixturePose.light's colour)
local function renderedWhite(white: Color3, steps: number): Color3
	return Color3.new(
		FixturePose.level(white.R, steps),
		FixturePose.level(white.G, steps),
		FixturePose.level(white.B, steps)
	)
end

local function sampleRig(req: { [string]: any }): { [string]: any }
	local venue = req.venue
	local rig = if type(venue) == "string" then rigOf(venue) else nil
	if rig == nil then
		return { found = false, why = "no show rig of venue " .. tostring(venue) .. " in the client's world" }
	end
	local isEclipse = venue == Kit.ShowVenues.eclipse.Id
	local fx = fixturesOf(rig, isEclipse)
	local _, white = CoordVenueLamps.colours(Kit)
	fx.headWhite = if isEclipse then white else renderedWhite(white, Kit.Detail.BEAM_FADE_STEPS)
	local watch = MusicState.watch(req.zone)
	local census: Census = {
		lasers = #fx.lasers,
		heads = if isEclipse then #fx.heads else #conesNow(),
		strobes = #fx.strobes,
		led = #fx.led,
		pools = #poolsNow(),
	}
	local samples: { Sample } = {}
	local unread = 0
	local last: Sample? = nil
	local started = os.clock()
	while os.clock() - started < req.durationS and rig.Parent ~= nil do
		local player = watch.player()
		local seconds = if player ~= nil and player.IsPlaying then player.TimePosition else nil
		if seconds == nil then
			unread += 1
		else
			if last ~= nil and seconds < last.t then
				-- the recipe's seek reaching this client's copy (MusicSync) after sampling began: the samples before it
				-- are the old position's, so the run starts again here and the samples stay in time order
				table.clear(samples)
				last = nil
			end
			local now = sampleOf(rig, fx, white, seconds)
			if last == nil or not same(last, now) then
				table.insert(samples, now)
			end
			last = now
		end
		RunService.Heartbeat:Wait()
	end
	watch.destroy()
	local landing = landingFolder()
	return { found = true, census = census, samples = samples, unread = unread, landingFolder = landing ~= nil }
end

local function readLog(req: { [string]: any }): { [string]: any }
	local errors = {}
	for _, e in PlayKitLog.read(if type(req.since) == "number" then req.since else 0).errors do
		table.insert(errors, { message = e.message, count = e.count })
	end
	return { errors = errors }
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
