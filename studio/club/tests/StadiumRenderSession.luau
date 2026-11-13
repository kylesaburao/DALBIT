--!strict
-- The session's half of the stadium_render suites' world, over StadiumRenderKit's World. Not a suite.
--   StadiumRenderSession.add(K), after any direct rig has let go: what RigStadium needs. The fake stage and show handle, the
--     session's modules, the dressed venue (K.venue), the floor's raycast stub, the cones' helpers and
--     K.startSession(venue, handle).
--   StadiumRenderSession.addLeds(K), after add: the strips, bars, reveals and lines as built, and their helpers.
local StadiumRenderKit = require("./StadiumRenderKit")

type World = StadiumRenderKit.World

local StadiumRenderSession = {}

local function fakeStage(K: World)
	K.standing = K.bodyModel("StandingBody")
	K.standingPlayer = K.Mock.new("Player")
	K.standingPlayer.Character = K.standing
	K.standingPlayer.CharacterAdded = K.signal()
	K.runService = K.Mock.new("RunService")
	K.runService.Parent = K.Mock.game
	K.render = K.signal()
	K.runService.RenderStepped = K.render
	-- the shared folder holding the stadium's plan module, which the session finds by its entry's Plan name
	K.replicated = K.Mock.new("ReplicatedStorage")
	K.replicated.Parent = K.Mock.game
	K.skyFolder = K.Mock.new("Folder")
	K.skyFolder.Name = K.SkyNames.Folder
	K.skyFolder.Parent = K.replicated
	K.bowlRoofModule = K.Mock.new("ModuleScript")
	K.bowlRoofModule.Name = K.SkyNames.Module.BowlRoof
	K.bowlRoofModule.Parent = K.skyFolder
	-- the sky's lit rule beside it, the client's Lighting at the sky's noon and the shared clock at 0: day, so no wall breathes
	K.skyLitModule = K.Mock.new("ModuleScript")
	K.skyLitModule.Name = K.SkyNames.Module.SkyLit
	K.skyLitModule.Parent = K.skyFolder
	K.lighting = K.Mock.new("Lighting")
	K.lighting.ClockTime = (K.Kit.Atmosphere.Sun.rise + K.Kit.Atmosphere.Sun.set) / 2
	K.lighting.Parent = K.Mock.game
	K.Mock.workspace.DistributedGameTime = 0
	K.shared = K.Mock.new("Folder")
	K.shared.Name = K.PlaceNames.Shared
	K.shared.Parent = K.replicated
	K.planModule = K.Mock.new("ModuleScript")
	K.planModule.Name = K.Kit.ShowVenues.hanmadang.Plan
	K.planModule.Parent = K.shared
	-- the venue's Configuration, where the server publishes the DJs' stage (none published: every DJ front light plays)
	K.venueConfig = K.Mock.new("Configuration")
	K.venueConfig.Name = K.Kit.ShowVenues.hanmadang.Names.Config
	K.venueConfig.AttributeChanged = K.signal()
	K.venueConfig.Parent = K.replicated
	K.tagAdded, K.tagRemoved = K.signal(), K.signal()
	-- the fixture tag's signals, apart from the music's
	K.fixtureAdded, K.fixtureRemoved = K.signal(), K.signal()
	K.CS = K.Mock.CollectionService
	rawset(K.CS, "GetTagged", function(_, tag: string)
		return K.tagged(K.Mock.game, tag)
	end)
	rawset(K.CS, "GetInstanceAddedSignal", function(_, tag: string)
		return if tag == K.VenueNames.Tag.Fixture then K.fixtureAdded else K.tagAdded
	end)
	rawset(K.CS, "GetInstanceRemovedSignal", function(_, tag: string)
		return if tag == K.VenueNames.Tag.Fixture then K.fixtureRemoved else K.tagRemoved
	end)
	K.music = K.tagged(K.section, K.Kit.Sound.PlacedTag)[1]
	K.TRACK = "TestTrack"
	K.music:SetAttribute(K.SoundNames.Attr.Track, K.TRACK)
	K.music.TimePosition, K.music.TimeLength, K.music.PlaybackSpeed = 10, 200, 1

	-- a fake venue session: records each step's input and gives one frame (every head at tilt 0, full)
	K.inputs = {}
	K.frame = K.aimAll(0, 0, 1)
	K.fakeSession = {
		step = function(input: any)
			table.insert(K.inputs, table.clone(input))
			return K.frame
		end,
		trackOf = function()
			return nil
		end,
	}
	K.comfort = { flashMaxRate = 0, reduceMotion = false }
	K.stopped = 0
	K.handle = {
		session = K.fakeSession,
		stepper = K.VenueStep.new(K.fakeSession, {}, K.comfort),
		manifest = K.manifest,
		tracks = {},
		room = { laserHost = {} },
		comfort = K.comfort,
		stop = function()
			K.stopped += 1
		end,
	}
	K.modules.RaveRigVenue = {}
	K.modules.ClubRave = K.ClubRave
	K.modules.ClubWarn = K.ClubWarn
	K.modules.RaveShow = K.RaveShow
	-- the real levels, with the frame's event seen and the flash boost forced while forceBoost is set
	K.forceBoost = nil
	K.lastEvent = nil
	K.levelsSeen = table.clone(K.VenueHeadLevels)
	K.levelsSeen.write = function(h: any, bus: any, key: any, t: number, swell: number, calm: boolean, event: boolean)
		K.lastEvent = event
		K.VenueHeadLevels.write(h, bus, key, t, swell, calm, event)
	end
	K.levelsSeen.flashBoost = function(h: any, baseline: boolean, hit: boolean): number?
		return if K.forceBoost ~= nil then K.forceBoost else K.VenueHeadLevels.flashBoost(h, baseline, hit)
	end
end

local function loadSessionModules(K: World)
	K.modules.VenueHeadLevels = K.levelsSeen
	-- the laser engine's frames (StadiumLasers, stubbed): the suite's K.engineNow each frame (nil: none), a flash any lit
	-- beam in one
	K.engineNow = nil
	K.modules.StadiumLasers = {
		new = function(): any
			return {}
		end,
		step = function(): any
			return K.engineNow
		end,
		flash = function(frame: any): boolean
			if frame == nil then
				return false
			end
			for _, beams in frame.out.beams do
				for _, b in beams do
					if b.lit and b.flash then
						return true
					end
				end
			end
			return false
		end,
	}
	-- the glowsticks' wash (the publisher's own test is studio/club/tests/show/stick_venues.luau): what the session gives it
	K.stickCalls = { write = 0, clear = 0, wash = nil :: any }
	K.modules.VenueAt = K.VenueAt
	K.modules.VenueStickWash = {
		new = function(_: string?, _: any): any
			return {}
		end,
		write = function(_: any, wash: any)
			K.stickCalls.write += 1
			K.stickCalls.wash = wash
		end,
		clear = function(_: any)
			K.stickCalls.clear += 1
		end,
	}
	-- the venue's own event, a Configuration read: the test's switch stands in for it
	K.eventOn = false
	K.modules.VenueEvent = {
		new = function(_: string): any
			return {}
		end,
		on = function(_: any): boolean
			return K.eventOn
		end,
	}
	K.modules.VenueBeams = K.VenueBeams
	K.modules.StadiumHazePlan = K.StadiumHazePlan
	K.modules.HazeSwell = K.HazeSwell
	K.modules.StadiumLedSeams = require("../client/StadiumLedSeams")
	K.modules.StadiumLedPatterns = require("../client/StadiumLedPatterns")
	K.modules["../DalbitShared/PlaceNames"] = K.PlaceNames
	K.modules[K.planModule] = K.SeoulShowPlan
	K.modules[K.bowlRoofModule] = K.BowlRoof
	K.modules[K.skyLitModule] = require("../../sky/client/SkyLit")
	K.modules["../DalbitSky/SkyNames"] = K.SkyNames
	K.modules.RoomBus = K.RoomBus
	K.modules.RigFamilies = K.RigFamilies
	K.modules.RoomLed = K.RoomLed
	K.modules.StepTint = K.StepTint
	K.modules.UndersideMap = K.UndersideMap
	K.modules.VenueNames = K.VenueNames
	-- ClubRigLed's requires are its types'; the strips read nothing of them
	K.modules.ClubRigFixtures = {}
	K.modules.ClubRigState = {}
	K.modules.ClubRigLed = K.Mock.load(K.ledSrc, "ClubRigLed", K.modules)
	K.modules.RigWatch = K.Mock.load(K.watchSrc, "RigWatch", K.modules)
	K.RigWatch = K.modules.RigWatch
	-- the shared beat, which ClubBeatPlace reads from the published Configuration, over the same tracks and the venue's values;
	-- the mock's task has no spawn, and the source answers at once
	K.Mock.load("return task", "task", {}).spawn = function(fn: (...any) -> ())
		fn()
	end
	K.modules.ClubBeatPlace = {
		source = function(_: string): any
			local beat = K.Kit.ShowVenues.hanmadang.Beat
			return K.modules.ClubBeat.new({
				venue = "hanmadang",
				tracks = require("../client/Show/TrackData"),
				tempo = {},
				beatsPerBar = K.Kit.ClubLife.BarBeats,
				params = { energyStep = beat.EnergyStep, maxLate = beat.MaxLate, accent = nil },
				cuesOf = function(_: string): any
					return {}
				end,
			})
		end,
	}
	K.modules.StadiumRings = K.Mock.load(K.ringsSrc, "StadiumRings", K.modules)
	K.StadiumRings = K.modules.StadiumRings
	K.modules.VenueLevel = K.VenueLevel
	K.modules.StadiumStrips = K.Mock.load(K.stripsSrc, "StadiumStrips", K.modules)
	K.StadiumStrips = K.modules.StadiumStrips
	K.modules.StadiumStrobes = K.Mock.load(K.strobesSrc, "StadiumStrobes", K.modules)
	K.modules.VenuePlans = K.Mock.load(K.plansSrc, "VenuePlans", K.modules)
	K.modules.StadiumHaze = K.Mock.load(K.hazeSrc, "StadiumHaze", K.modules)
	-- the blasts' calls the session makes (their parts are ClubBlasts'; their plan studio/club/tests/show/stadium_blasts.luau)
	K.blastCalls = { start = 0, frame = 0, idle = 0, stop = 0 }
	K.modules.StadiumBlasts = {
		start = function(deps: any): any
			K.blastCalls.start += 1
			K.blastCalls.deps = deps
			return {}
		end,
		frame = function()
			K.blastCalls.frame += 1
			-- the colours the blasts see this frame
			K.blastCalls.wash = K.blastCalls.deps.colours.wash
		end,
		idle = function()
			K.blastCalls.idle += 1
		end,
		stop = function()
			K.blastCalls.stop += 1
		end,
	}
	-- the staff's LIGHTS cues' calls and what step gives
	K.StadiumLightsRules = require("../client/StadiumLightsRules")
	K.ClubLightsNames = require("../client/ClubLightsNames")
	K.ClubLightsConfig = require("../client/ClubLightsConfig")
	K.cueCalls = { start = 0, clear = 0, stop = 0, over = nil }
	K.modules.StadiumLightsCues = {
		start = function(deps: any): any
			K.cueCalls.start += 1
			K.cueCalls.deps = deps
			return {}
		end,
		step = function(): any
			return K.cueCalls.over
		end,
		clear = function()
			K.cueCalls.clear += 1
		end,
		stop = function()
			K.cueCalls.stop += 1
		end,
	}
	K.HazeNames = K.modules.StadiumHaze.Names
	K.bus = K.RaveBuses.new()
	K.GLOW = assert(K.ClubRave.params(K.Kit.ClubLife.Client)).cones.Glow
	-- whether every manifest head's bus level is level (nil: none on the bus)
	function K.busAt(level: number?): boolean
		for n = 1, #K.manifest.fixtures do
			if K.bus.heads[n] ~= level then
				return false
			end
		end
		return true
	end
	K.modules.RoomSettings = K.RoomSettings
	K.modules.EclipseShow = K.EclipseShow
	K.modules.SeoulRoom = K.SeoulRoom
	K.modules.ClubNames = K.ClubNames
	K.modules.StadiumFixtures = K.Mock.load(K.fixturesSrc, "StadiumFixtures", K.modules)
	K.modules.DjLight = K.Mock.load(K.djLightSrc, "DjLight", K.modules)
	K.modules.StadiumDjStands = require("../client/StadiumDjStands") -- pure: no Roblox API
	K.modules["../DalbitMix/MixShowStands"] = require("../../services/ReplicatedStorage/DalbitMix/MixShowStands") -- pure
	K.modules.StadiumDjLights = K.Mock.load(K.djLightsSrc, "StadiumDjLights", K.modules)
	K.modules.RaveBuses = K.RaveBuses
	K.modules.RigSession = K.Mock.load(K.rigSessionSrc, "RigSession", K.modules)
	K.modules.RigStadiumSetup = K.Mock.load(K.rigSetupSrc, "RigStadiumSetup", K.modules)
	K.modules.RigStadium = K.Mock.load(K.rigStadiumSrc, "RigStadium", K.modules)
	K.RigStadium = K.modules.RigStadium
end

local function dressVenue(K: World)
	K.venue = table.clone(K.Kit.ShowVenues.hanmadang)
	-- these checks want every head lit, so they run with no head cap; the cap's checks (stadium_render_heads) take the real Beams
	do
		local uncappedBeams: any = table.clone(K.venue.Beams)
		uncappedBeams.HeadLitShare = nil
		K.venue.Beams = table.freeze(uncappedBeams)
	end
	K.venue.Show, K.venue.Rave = K.Kit.ClubLife.Show, K.Kit.ClubLife.Rave
	-- a stand-in for the uploaded pool image, so the renderer's pools draw whatever Kit's PatchImage holds
	K.POOL_IMAGE = "rbxassetid://stub-pool-image"
	K.venue.Beams = table.clone(K.venue.Beams)
	K.venue.Beams.PatchImage = K.POOL_IMAGE
	-- the stadium's LED fixtures on the fake handle, and every part's Color able to lerp, as a Color3 is (the mock's isn't)
	K.handle.fixtures = K.SeoulRoom.fixtures(K.SeoulShowPlan, K.Kit, K.bus.LED)
	K.colourMethods = {
		Lerp = function(a: any, b: any, t: number): any
			return { R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }
		end,
	}
	function K.lerpable(c: any): any
		return setmetatable({ R = c.R, G = c.G, B = c.B }, { __index = K.colourMethods })
	end
	-- a run model's signals, which the mock's instances lack
	function K.runSignals(run: any)
		run.DescendantAdded, run.DescendantRemoving = K.signal(), K.signal()
	end
	K.rigRuns = K.tagged(K.section, K.VenueNames.Tag.Fixture)
	for _, run in K.rigRuns do
		K.runSignals(run)
		for _, d in run:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = K.lerpable(d.Color)
			end
		end
	end
	-- the generator's column chunk and the lit finish's material, as the mock prints it
	K.COLUMNS_CHUNK = string.match(K.framePySrc, '\nCHUNK_COLUMNS = "(%w+)"')
	K.NEON = "Enum.Material.Neon"
	-- the rig's steel: the Frame's signals, its underside lines (their Color able to lerp) and its column-corner strips
	K.frameModel = K.section:FindFirstChild(K.StadiumRigNames.FrameModel)
	K.sensorsModel = K.section:FindFirstChild(K.StadiumRigNames.SensorsModel)
	K.sensorsModel.DescendantAdded, K.sensorsModel.DescendantRemoving = K.signal(), K.signal()
	K.runSignals(K.frameModel)
	K.lineChunk = K.frameModel:FindFirstChild(K.StadiumRigNames.RingLinesChunk)
	K.lineParts = {}
	K.cornerParts = {}
	K.otherNeon = 0
	for _, chunk in K.frameModel:GetChildren() do
		for _, d in chunk:GetDescendants() do
			if d:IsA("BasePart") and tostring(d.Material) == K.NEON then
				if chunk == K.lineChunk then
					d.Color = K.lerpable(d.Color)
					table.insert(K.lineParts, d)
				elseif chunk.Name == K.COLUMNS_CHUNK then
					table.insert(K.cornerParts, d)
				else
					K.otherNeon += 1
				end
			end
		end
	end
	-- the reveal models: their signals, and their parts' Color able to lerp
	K.REVEALS = assert(K.SeoulRoom.keys(K.SeoulShowPlan).reveals, "the plan has reveals")
	K.revealModels = {}
	for key in K.REVEALS.samples do
		local m = K.stadiumSection:FindFirstChild(key)
		if m ~= nil then
			K.runSignals(m)
			table.insert(K.revealModels, m)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Color = K.lerpable(d.Color)
				end
			end
		end
	end
	-- the fixtures' own lenses (the bars' among them) able to lerp, as a frame with a room tints the bars
	for _, m in K.models do
		local lens = m:FindFirstChild(K.R.Lens)
		if lens ~= nil then
			lens.Color = K.lerpable(lens.Color)
		end
	end
	K.B = K.venue.Beams
end

local function fakeRaycast(K: World)
	-- the surface the stubbed raycast hits: level, at the plan's floor (the cones stop there whatever the cast finds), or
	-- none when floorStub is nil (the floor not streamed in); the casts' params recorded
	K.Vector3Mock = K.Mock.load("return Vector3", "Vector3", {})
	-- the mock's NumberSequence keeps its two values as keypoints: here it also keeps its last, as End, so a cone beam's far end shows
	K.NumberSequenceMock = K.Mock.load("return NumberSequence", "NumberSequence", {})
	K.firstValueOnly = K.NumberSequenceMock.new
	K.NumberSequenceMock.new = function(first: any, second: any): any
		local made = K.firstValueOnly(first, second)
		made.End = if type(first) == "table" then first[#first].Value else second
		return made
	end
	-- the viewer, too far from any cone to dim one, until a check moves it
	K.CFrameMock = K.Mock.load("return CFrame", "CFrame", {})
	K.FAR_VIEWER = K.CFrameMock.new(K.Vector3Mock.new(0, 100 * K.B.ConeReach, 0))
	K.camera = { CFrame = K.FAR_VIEWER }
	rawset(K.Mock.workspace, "CurrentCamera", K.camera)
	K.UP = K.Vector3Mock.new(0, 1, 0)
	K.FLOOR_Y = K.SeoulShowPlan.Root.z + K.SeoulShowPlan.Production.Spots.Floor.Z
	K.floorStub = K.FLOOR_Y
	-- a character under every head's axis while set: the surface a cast meets unless its params exclude the character
	K.standingY = nil
	-- while set, every cast hits a vertical face this many studs along its axis, facing back along the axis's bearing
	K.wallStub = nil
	K.casts = {}
	rawset(K.Mock.workspace, "Raycast", function(_, origin: any, dir: any, params: any): any
		table.insert(K.casts, params)
		if K.wallStub ~= nil then
			local along = dir.Unit
			return {
				Position = origin + along * K.wallStub,
				Normal = K.Vector3Mock.new(-along.X, 0, -along.Z).Unit,
				Distance = K.wallStub,
			}
		end
		local surface = K.floorStub
		if K.standingY ~= nil and table.find(params.FilterDescendantsInstances, K.standing) == nil then
			surface = K.standingY
		end
		if dir.Y >= 0 or surface == nil then
			return nil
		end
		local t = (surface - origin.Y) / dir.Y
		if t < 0 or t > 1 then
			return nil
		end
		return { Position = origin + dir * t, Normal = K.UP, Distance = dir.Magnitude * t }
	end)
end

local function addConeHelpers(K: World)
	K.P = K.StadiumRigNames.Pool
	-- a carrier's pool part and its one Beam (nil unless it holds exactly one)
	function K.poolOf(carrier: any): any
		return carrier:FindFirstChild(K.P)
	end
	function K.quadOf(carrier: any): any
		local found = nil
		for _, c in K.poolOf(carrier):GetChildren() do
			if c.ClassName == "Beam" then
				if found ~= nil then
					return nil
				end
				found = c
			end
		end
		return found
	end
	function K.poolHidden(carrier: any): boolean
		local quad = K.quadOf(carrier)
		return quad ~= nil and not quad.Enabled
	end
	function K.poolShown(carrier: any): boolean
		local quad = K.quadOf(carrier)
		return quad ~= nil and quad.Enabled
	end
	-- a head's carrier (by its model's name), its lens's core beam start in the world and its beam's world direction
	function K.carrierOf(key: string): any
		return if K.conesFolder ~= nil then K.conesFolder:FindFirstChild(key) else nil
	end
	-- a head's built core beam: the narrower of its lens's two
	function K.coreOf(key: string): any
		local _, _, _, lens = K.headParts(key)
		local beams = K.beamsOf(lens)
		return if beams[1].Width0 <= beams[2].Width0 then beams[1] else beams[2]
	end
	function K.axisOf(key: string): (any, any)
		local _, _, _, lens = K.headParts(key)
		local core = K.coreOf(key)
		local from = lens.CFrame * core.Attachment0.Position
		return from, (lens.CFrame * core.Attachment1.Position - from).Unit
	end
	K.LEAN = 0.4
	function K.startSession(v: any, h: any): any
		return K.RigStadium.start({
			rig = K.rigModel,
			venueId = v.Id,
			venue = v,
			show = h,
			bus = K.bus,
			track = K.SoundNames.Attr.Track,
			warn = K.record,
		})
	end
end

local function gatherLeds(K: World)
	K.SN = K.StadiumStrips.Names
	K.D = K.Kit.Detail
	K.FX = K.handle.fixtures
	K.BAR_KEY = K.FX.bars.key
	function K.litOf(part: any, key: string, col: number): StadiumRenderKit.Lit
		return { part = part, key = key, col = col, built = part.Transparency, colour = part.Color }
	end
	K.strips = {}
	for _, run in K.rigRuns do
		for _, d in run:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute(K.SN.ShowDomain) ~= nil then
				table.insert(K.strips, K.litOf(d, d:GetAttribute(K.SN.ShowDomain), d:GetAttribute(K.SN.ShowSample)))
			end
		end
	end
	K.bars = {}
	for key, sample in K.FX.bars.samples do
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		table.insert(K.bars, K.litOf(lens, K.BAR_KEY, sample))
	end
	K.reveals = {}
	for _, m in K.revealModels do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(K.reveals, K.litOf(d, K.REVEALS.key, K.REVEALS.samples[m.Name]))
			end
		end
	end
	-- each underside line with the side strip nearest it, found here over every strip
	function K.stripNear(part: any): StadiumRenderKit.Lit
		local at, best, found = part.CFrame.Position, math.huge, K.strips[1]
		for _, l in K.strips do
			local q = l.part.CFrame.Position
			local d = (at.X - q.X) ^ 2 + (at.Z - q.Z) ^ 2
			if d < best then
				best, found = d, l
			end
		end
		return found
	end
	K.lines = {}
	K.lineStrip = {}
	for _, part in K.lineParts do
		local neighbour = K.stripNear(part)
		K.lineStrip[part] = neighbour
		table.insert(K.lines, K.litOf(part, neighbour.key, neighbour.col))
	end
	K.cornerBuilt = {}
	for _, part in K.cornerParts do
		K.cornerBuilt[part] = { t = part.Transparency, c = part.Color }
	end
	function K.cornersAtBuilt(): boolean
		for part, b in K.cornerBuilt do
			if part.Transparency ~= b.t or not rawequal(part.Color, b.c) then
				return false
			end
		end
		return true
	end
	K.allLit = table.clone(K.strips)
	table.move(K.bars, 1, #K.bars, #K.allLit + 1, K.allLit)
	table.move(K.reveals, 1, #K.reveals, #K.allLit + 1, K.allLit)
	table.move(K.lines, 1, #K.lines, #K.allLit + 1, K.allLit)
end

local function addLedHelpers(K: World)
	function K.ledT(on: number): number
		return K.D.LED_DIM * (1 - on)
	end
	function K.litAtBuilt(list: { StadiumRenderKit.Lit }): boolean
		for _, l in list do
			if l.part.Transparency ~= l.built or l.part.Color.R ~= l.colour.R or l.part.Color.B ~= l.colour.B then
				return false
			end
		end
		return true
	end
	-- a sample's level and accent share in the stubbed frame
	function K.levelAt(k: number, col: number, scale: number): number
		return math.clamp(scale * (0.3 + 0.01 * k + 0.01 * col), 0, 1)
	end
	function K.shareAt(col: number, share: number): number
		return if col % 2 == 0 then share else 0
	end
	-- a frame with a room row: every fixture's domain at levelAt, its shares at shareAt
	function K.roomFrame(scale: number, share: number, accent: any): any
		local arch = {}
		for k, f in K.FX.led.LedWalls do
			local levels, shares = {}, {}
			for col = 1, f.cols do
				levels[col], shares[col] = K.levelAt(k, col, scale), K.shareAt(col, share)
			end
			arch[k] = { domainId = f.domainId, levels = levels, accentShares = shares }
		end
		local out = K.headsFrame(function(x: StadiumRenderKit.Fixture): StadiumRenderKit.FixtureIntent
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
	K.keyIndex = {}
	for k, f in K.FX.led.LedWalls do
		K.keyIndex[f.key] = k
	end
	function K.showsLevels(list: { StadiumRenderKit.Lit }, scale: number): boolean
		for _, l in list do
			if not K.near(l.part.Transparency, K.ledT(K.levelAt(K.keyIndex[l.key], l.col, scale))) then
				return false
			end
		end
		return true
	end
	-- whether every part shows its built colour lerped toward the accent by t
	function K.showsTint(list: { StadiumRenderKit.Lit }, t: number, accent: StadiumRenderKit.Vec3): boolean
		for _, l in list do
			local c, b = l.part.Color, l.colour
			if not K.near(c.R, b.R + (accent.x - b.R) * t) or not K.near(c.B, b.B + (accent.z - b.B) * t) then
				return false
			end
		end
		return true
	end

	-- whether the venue's bus holds the stubbed frame's arch: exactly the walls' keys, each its levels on every row
	function K.busHoldsArch(scale: number): boolean
		local held = K.bus.led
		if held == nil then
			return false
		end
		local keys = 0
		for _ in held do
			keys += 1
		end
		if keys ~= #K.FX.led.LedWalls then
			return false
		end
		for k, f in K.FX.led.LedWalls do
			local list = held[f.key]
			if list == nil or #list ~= f.cols * f.rows then
				return false
			end
			for row = 1, f.rows do
				for col = 1, f.cols do
					if not K.near(list[(row - 1) * f.cols + col], K.levelAt(k, col, scale)) then
						return false
					end
				end
			end
		end
		return true
	end
	-- a stubbed room frame with an ambient wash at the venue's floor too
	function K.washedFrame(): any
		local out = K.roomFrame(1, 0, K.ACCENT_A)
		out.room.hasWash = true
		out.room.wash = { role = K.RoomNames.ColourRole.Ambient, mix = K.venue.Show.Arch.floor }
		return out
	end
	-- whether every room field the stadium has is written from washedFrame, at no strobe
	function K.busWritten(): boolean
		return K.busHoldsArch(1) and K.bus.wash ~= nil and K.bus.strobe == false
	end
	function K.busClear(): boolean
		return K.bus.led == nil and K.bus.wash == nil and K.bus.strobe == nil and K.bus.vip == nil
	end

	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.Mock.clearWarnings()
	function K.warnedWith(text: string): number
		local n = 0
		for _, message in K.Mock.warnings do
			n += if string.find(message, text, 1, true) ~= nil then 1 else 0
		end
		return n
	end
end

function StadiumRenderSession.add(K: World)
	-- a suite that ran the beam-list checks has the crowd folder already
	if K.crowdRoot == nil then
		K.crowdRoot = K.bodyModel(K.CROWD_ROOT)
	end
	fakeStage(K)
	loadSessionModules(K)
	dressVenue(K)
	fakeRaycast(K)
	addConeHelpers(K)
end

function StadiumRenderSession.addLeds(K: World)
	gatherLeds(K)
	addLedHelpers(K)
end

return StadiumRenderSession
