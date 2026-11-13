--!strict
-- The stadium_render suites' shared world (stadium_render_heads, _lasers, _session, _leds, _moment, _rings and _fixtures in this folder, each
-- naming its own command). Not a suite. It loads the sources each suite hands in as its `...`, builds the REAL stadium rig
-- (SeoulProduction.build over SeoulPlan's own Production, as studio/context/tests/seoul_production_real.luau does, on
-- seoul_mock with the real Kit and VenueNames) and the renderer's real modules over it, with fake signals a suite fires
-- itself, and hands back one table a suite reads by field. Each suite process builds one world of its own.
--   StadiumRenderKit.new(...) -> World: the sources in the suites' header order, the required modules, check and the
--     tally, the built room, the fake signals and services, the renderer's modules and the head and laser helpers;
--     K.finish() errors on a failed check, else prints "DONE ALL PASS".
--   StadiumRenderKit.directRig(K): StadiumRig.new over the rig with its watch (K.rig and K.scope), and its first frame at rest.
--   StadiumRenderSession.add(K) and addLeds(K) (StadiumRenderSession.luau) add a session's stage and the LED parts.
-- The fields a stub reads (K.laserHit, K.playerList and, with the session's, K.frame, K.floorStub, K.standingY, K.wallStub,
-- K.forceBoost, K.eventOn and the like) are a suite's to write.
local StadiumRenderKit = {}

local LaserScan = require("../client/LaserScan")
local ConeShape = require("../client/ConeShape")
local RoomTypes = require("../client/Show/RoomTypes")
local ShowTypes = require("../client/Show/ShowTypes")
local VenueShow = require("../client/VenueShow")

export type Vec3 = ShowTypes.Vec3
export type Fixture = ShowTypes.Fixture
export type FixtureIntent = ShowTypes.FixtureIntent
export type RestPose = ShowTypes.RestPose
export type Limits = ShowTypes.Limits
export type ColourRole = RoomTypes.ColourRole
export type RoomAccent = RoomTypes.RoomAccent
export type Projector = RoomTypes.Projector
export type LaserFrame = RoomTypes.LaserFrame
export type Frame = VenueShow.Frame
export type Window = LaserScan.Window
export type Vec = ConeShape.Vec
type Conn = { fn: (...any) -> (), live: boolean, Disconnect: (Conn) -> () }
type Signal = { conns: { Conn }, Connect: (Signal, (...any) -> ()) -> Conn, Fire: (Signal, ...any) -> () }
export type Lit = { part: any, key: string, col: number, built: number, colour: any }

-- the world: a fake one on seoul_mock, so its values are dynamic; a field here is one the kit or a suite sets
export type World = {
	check: (ok: boolean, what: string) -> (),
	failures: number,
	finish: () -> (),
	A: any,
	ACCENT: any,
	ACCENT_A: any,
	ACCENT_B: any,
	B: any,
	BAR_KEY: any,
	BASE: any,
	BEAMS: any,
	BLUE: any,
	BuildNames: any,
	BuildingFrame: any,
	COLOURED: any,
	COLUMNS_CHUNK: any,
	CFrameMock: any,
	CROWD_ROOT: any,
	CS: any,
	ClubLightsConfig: any,
	ClubLightsNames: any,
	ClubNames: any,
	ClubRave: any,
	ClubWarn: any,
	ConeShape: any,
	D: any,
	BowlRoof: any,
	EPS: any,
	EclipseShow: any,
	FAR_VIEWER: any,
	FLOOR_Y: any,
	FX: any,
	FixturePose: any,
	GLOW: any,
	HazeNames: any,
	INTENT_WHITE: any,
	Kit: any,
	LEAN: any,
	LaserScan: any,
	Mock: any,
	NEON: any,
	NumberSequenceMock: any,
	P: any,
	POOL_IMAGE: any,
	PlaceNames: any,
	R: any,
	RED: any,
	REST: any,
	REST_ROUNDING: any,
	REVEALS: any,
	RaveBuses: any,
	RaveShow: any,
	RigFamilies: any,
	RigStadium: any,
	RigWatch: any,
	RoomBus: any,
	RoomLed: any,
	RoomNames: any,
	RoomSettings: any,
	RoomTypes: any,
	SN: any,
	STEPS: any,
	Scope: any,
	SeoulManifest: any,
	SeoulNames: any,
	SeoulParts: any,
	SeoulPlan: any,
	SeoulProduction: any,
	SeoulProductionSound: any,
	SeoulRoom: any,
	SeoulRows: any,
	SeoulRowsRead: any,
	SeoulShow: any,
	SeoulShowPlan: any,
	ShowNames: any,
	ShowTypes: any,
	SkyNames: any,
	SoundNames: any,
	StadiumHazePlan: any,
	HazeSwell: any,
	StadiumLightsRules: any,
	StadiumRig: any,
	StadiumRings: any,
	StadiumRigNames: any,
	StadiumStrips: any,
	StepTint: any,
	TRACK: any,
	UP: any,
	UndersideMap: any,
	VIOLET: any,
	Vector3Mock: any,
	VenueAt: any,
	VenueBeams: any,
	VenueColours: any,
	VenueHeadLevels: any,
	VenueLevel: any,
	VenueNames: any,
	VenueShow: any,
	VenueShows: any,
	VenueStep: any,
	WHITE: any,
	added: any,
	aimAll: any,
	allAtBuilt: any,
	allLit: any,
	axisOf: any,
	bars: any,
	beamsOf: any,
	blastCalls: any,
	bodyModel: any,
	buildErr: any,
	built: any,
	builtCF: any,
	builtLook: any,
	builtTargets: any,
	builtWidth: any,
	bus: any,
	busAt: any,
	busClear: any,
	busHoldsArch: any,
	busWritten: any,
	camera: any,
	carrierOf: any,
	castSrc: any,
	casts: any,
	cfNear: any,
	colourMethods: any,
	colours: any,
	comfort: any,
	compoundsSrc: any,
	conesFolder: any,
	conesSrc: any,
	coreOf: any,
	cornerBuilt: any,
	cornerParts: any,
	cornersAtBuilt: any,
	crowdRoot: any,
	cueCalls: any,
	djLightSrc: any,
	djLightsSrc: any,
	bowlRoofModule: any,
	eventOn: any,
	fakeSession: any,
	fanSrc: any,
	firstValueOnly: any,
	fixtureAdded: any,
	fixtureRemoved: any,
	fixturesSrc: any,
	floorStub: any,
	forceBoost: any,
	frame: any,
	frameModel: any,
	framePySrc: any,
	handle: any,
	hazeSrc: any,
	headCount: any,
	headParts: any,
	headValues: any,
	headsFrame: any,
	headsSrc: any,
	inputs: any,
	key1: any,
	keyIndex: any,
	kit: any,
	kitSrc: any,
	laserBeams: any,
	laserEnd: any,
	laserCasts: any,
	laserCount: any,
	laserHit: any,
	laserKeys: any,
	laserValues: any,
	LaserNames: any,
	noHeads: any,
	PAIR: any,
	laserOrigin: any,
	engineFrame: any,
	epochs: any,
	latchData: any,
	LaserLatch: any,
	builtDir: any,
	builtFrame: any,
	renderLasers: any,
	engineNow: any,
	lastEvent: any,
	lastMoved: any,
	ledSrc: any,
	ledT: any,
	lens1: any,
	lerpable: any,
	levelAt: any,
	levelsSeen: any,
	lighting: any,
	limitSrc: any,
	lineChunk: any,
	lineParts: any,
	lineStrip: any,
	lines: any,
	litAtBuilt: any,
	litOf: any,
	live: any,
	localPlayer: any,
	manifest: any,
	models: any,
	modules: any,
	moves: any,
	music: any,
	near: any,
	otherNeon: any,
	partsSrc: any,
	planModule: any,
	plansSrc: any,
	playerAdded: any,
	playerList: any,
	players: any,
	poolHidden: any,
	poolOf: any,
	poolShown: any,
	prodSrc: any,
	pySrc: any,
	quadOf: any,
	raysShow: any,
	readSrc: any,
	realBeams: any,
	record: any,
	removing: any,
	render: any,
	replicated: any,
	revealModels: any,
	reveals: any,
	rig: any,
	rigModel: any,
	rigRuns: any,
	rigSessionSrc: any,
	ringsSrc: any,
	rigSetupSrc: any,
	rigSrc: any,
	rigStadiumSrc: any,
	rigs: any,
	roomFrame: any,
	rowsSrc: any,
	runService: any,
	runSignals: any,
	scanClasses: any,
	scope: any,
	section: any,
	sectionAdded: any,
	sectionRemoved: any,
	sensorsModel: any,
	seoulRoot: any,
	shareAt: any,
	shared: any,
	showSrc: any,
	shows: any,
	showsLevels: any,
	showsTint: any,
	signal: any,
	skyFolder: any,
	skyLitModule: any,
	soundSrc: any,
	spotOf: any,
	stadiumAdded: any,
	stadiumBuilt: any,
	stadiumErr: any,
	stadiumRemoved: any,
	stadiumSection: any,
	standing: any,
	standingPlayer: any,
	standingY: any,
	startSession: any,
	stickCalls: any,
	stopped: any,
	stopsSrc: any,
	stripNear: any,
	strips: any,
	stripsSrc: any,
	strobesSrc: any,
	systemSrc: any,
	tagAdded: any,
	tagRemoved: any,
	tagged: any,
	vecNear: any,
	vecOf: any,
	venue: any,
	venueConfig: any,
	wallStub: any,
	warnedWith: any,
	washedFrame: any,
	watchSrc: any,
	workspaceAdded: any,
	VenueFrame: any,
	place: any,
}

local function loadModules(K: World)
	K.Mock = require("../../context/tests/seoul_mock")
	K.SeoulNames = require("../../context/SeoulNames")
	K.SeoulPlan = require("../../context/SeoulPlan")
	K.SeoulShowPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
	K.Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
	K.BuildNames = require("../../build/BuildNames")
	K.BuildingFrame = require("../../build/BuildingFrame")
	K.VenueFrame = require("../client/VenueFrame")
	K.PlaceNames = require("../../build/PlaceNames")
	K.SoundNames = require("../../sound/client/SoundNames")
	K.SkyNames = require("../../sky/client/SkyNames")
	K.BowlRoof = require("../../sky/client/BowlRoof")
	K.ConeShape = require("../client/ConeShape")
	K.FixturePose = require("../client/FixturePose")
	K.SeoulManifest = require("../client/SeoulManifest")
	K.StadiumRigNames = require("../client/StadiumRigNames")
	K.StadiumHazePlan = require("../client/StadiumHazePlan")
	K.HazeSwell = require("../client/HazeSwell")
	K.VenueNames = require("../client/VenueNames")
	K.VenueShow = require("../client/VenueShow")
	K.VenueShows = require("../client/VenueShows")
	K.VenueStep = require("../client/VenueStep")
	K.ClubRave = require("../client/ClubRave")
	K.ClubWarn = require("../client/ClubWarn")
	K.RaveBuses = require("../client/RaveBuses")
	K.RaveShow = require("../client/RaveShow")
	K.RoomSettings = require("../client/RoomSettings")
	K.VenueColours = require("../client/VenueColours")
	K.VenueAt = require("../client/VenueAt")
	K.VenueHeadLevels = require("../client/VenueHeadLevels")
	K.VenueBeams = require("../client/VenueBeams")
	K.LaserScan = require("../client/LaserScan")
	K.RoomBus = require("../client/RoomBus")
	K.RigFamilies = require("../client/RigFamilies")
	K.RoomLed = require("../client/RoomLed")
	K.SeoulRoom = require("../client/SeoulRoom")
	K.EclipseShow = require("../client/EclipseShow")
	K.VenueLevel = require("../client/VenueLevel")
	K.ClubNames = require("../client/ClubNames")
	K.StepTint = require("../client/StepTint")
	K.UndersideMap = require("../client/UndersideMap")
	K.RoomNames = require("../client/Show/RoomNames")
	K.LaserNames = require("../client/Show/Laser/LaserNames")
	K.ShowNames = require("../client/Show/ShowNames")
	K.RoomTypes = require("../client/Show/RoomTypes")
	K.ShowTypes = require("../client/Show/ShowTypes")
end

local function addCheck(K: World)
	K.failures = 0
	function K.check(ok: boolean, what: string)
		print((if ok then "PASS " else "FAIL ") .. what)
		if not ok then
			K.failures += 1
		end
	end

	K.EPS = 1e-6
	-- the renderer's warn: recorded in seoul_mock's warnings, as the mock's own warn does
	function K.record(message: string)
		table.insert(K.Mock.warnings, message)
	end
	K.A = K.StadiumRigNames.Attr
	K.R = K.BuildNames.Rig
end

local function buildProduction(K: World)
	-- ---------------------------------------------------------------- the real build
	K.SeoulParts = K.Mock.load(K.partsSrc, "SeoulParts", { SeoulNames = K.SeoulNames, SeoulPlan = K.SeoulPlan })
	K.SeoulRowsRead = K.Mock.load(
		K.readSrc,
		"SeoulRowsRead",
		{ SeoulNames = K.SeoulNames, SeoulParts = K.SeoulParts, SeoulPlan = K.SeoulPlan }
	)
	K.SeoulRows = K.Mock.load(K.rowsSrc, "SeoulRows", {
		SeoulNames = K.SeoulNames,
		SeoulParts = K.SeoulParts,
		SeoulRowsRead = K.SeoulRowsRead,
		SeoulPlan = K.SeoulPlan,
	})
	K.SeoulShow = K.Mock.load(
		K.showSrc,
		"SeoulShow",
		{ SeoulNames = K.SeoulNames, SeoulParts = K.SeoulParts, SeoulRowsRead = K.SeoulRowsRead }
	)
	K.SeoulProductionSound = K.Mock.load(
		K.soundSrc,
		"SeoulProductionSound",
		{ SeoulNames = K.SeoulNames, SeoulParts = K.SeoulParts, SeoulRowsRead = K.SeoulRowsRead }
	)
	K.SeoulProduction = K.Mock.load(K.prodSrc, K.SeoulNames.Modules.Production, {
		SeoulNames = K.SeoulNames,
		SeoulProductionSound = K.SeoulProductionSound,
		SeoulParts = K.SeoulParts,
		SeoulRowsRead = K.SeoulRowsRead,
		SeoulRows = K.SeoulRows,
		SeoulShow = K.SeoulShow,
		SeoulPlan = K.SeoulPlan,
	})
	K.kit = K.Mock.seoulKit(K.kitSrc)
	K.kit.VenueNames = K.VenueNames
	K.kit.Walls = { park = function() end, swing = function() end }
	K.Kit = K.kit.Kit

	-- the root holding the two sections the session reads: Production (the rig) and Stadium (the reveals)
	K.seoulRoot = K.Mock.new("Model")
	K.seoulRoot.Parent = K.Mock.workspace
	K.section = K.Mock.new("Model")
	K.section.Name = K.SeoulNames.Models.Production
	K.section.Parent = K.seoulRoot
	K.built, K.buildErr = pcall(K.SeoulProduction.build, K.section, K.SeoulPlan, K.kit)
	K.stadiumSection = K.Mock.new("Model")
	K.stadiumSection.Name = K.SeoulNames.Models.Stadium
	K.stadiumSection.Parent = K.seoulRoot
	K.stadiumBuilt, K.stadiumErr = pcall(K.SeoulRows.build, K.stadiumSection, K.SeoulPlan.Stadium, K.SeoulPlan, K.kit)
	function K.tagged(root: any, tag: string): { any }
		local out = {}
		for _, d in root:GetDescendants() do
			if d:HasTag(tag) then
				table.insert(out, d)
			end
		end
		return out
	end
	K.rigs = K.tagged(K.section, K.VenueNames.Tag.Rig)
	K.rigModel = K.rigs[1]
end

local function fakeServices(K: World)
	-- ---------------------------------------------------------------- the mock's signals and services
	function K.signal(): Signal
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
	function K.live(s: Signal): number
		local n = 0
		for _, c in s.conns do
			n += if c.live then 1 else 0
		end
		return n
	end

	-- the Players service and the workspace's signals, which the rig's watch connects; playerList is GetPlayers' answer
	K.players = K.Mock.new("Players")
	K.players.Parent = K.Mock.game
	K.localPlayer = K.Mock.new("Player")
	K.players.LocalPlayer = K.localPlayer
	K.playerList = {}
	rawset(K.players, "GetPlayers", function(): { any }
		return K.playerList
	end)
	K.playerAdded, K.workspaceAdded = K.signal(), K.signal()
	K.players.PlayerAdded = K.playerAdded
	K.Mock.workspace.ChildAdded = K.workspaceAdded
	K.added, K.removing = K.signal(), K.signal()
	K.rigModel.DescendantAdded, K.rigModel.DescendantRemoving = K.added, K.removing
	K.stadiumAdded, K.stadiumRemoved = K.signal(), K.signal()
	K.stadiumSection.ChildAdded, K.stadiumSection.ChildRemoved = K.stadiumAdded, K.stadiumRemoved
	K.stadiumSection.DescendantAdded, K.stadiumSection.DescendantRemoving = K.signal(), K.signal()
	K.moves = 0
	K.lastMoved = {}
	rawset(K.Mock.workspace, "BulkMoveTo", function(_, parts: { any }, frames: { any })
		K.moves += 1
		K.lastMoved = table.clone(parts)
		for i, p in parts do
			p.CFrame = frames[i]
		end
	end)
end

local function loadRenderer(K: World)
	-- ---------------------------------------------------------------- the renderer
	K.modules = {
		ConeShape = K.ConeShape,
		FixturePose = K.FixturePose,
		StadiumHeadCap = require("../client/StadiumHeadCap"),
		StadiumRigNames = K.StadiumRigNames,
		VenueShow = K.VenueShow,
		VenueShows = K.VenueShows,
		VenueStep = K.VenueStep,
		VenueColours = K.VenueColours,
		StadiumMoments = require("../client/StadiumMoments"),
		ClubBeat = require("../client/ClubBeat"),
		RingRipple = require("../client/RingRipple"),
		["Show/Aim"] = require("../client/Show/Aim"),
		["Show/ShowTypes"] = K.ShowTypes,
		["Show/Comfort"] = require("../client/Show/Comfort"),
		["Show/FlashGuard"] = require("../client/Show/FlashGuard"),
		["Show/RoomNames"] = K.RoomNames,
		["Show/RoomTypes"] = K.RoomTypes,
		["Show/Laser/LaserDraw"] = require("../client/Show/Laser/LaserDraw"),
		["Show/Laser/LaserNames"] = require("../client/Show/Laser/LaserNames"),
		["Show/Laser/LaserEngine"] = require("../client/Show/Laser/LaserEngine"),
		["Show/Laser/LaserHeadroom"] = require("../client/Show/Laser/LaserHeadroom"),
		ClubWarn = K.ClubWarn,
		LaserLatch = require("../client/LaserLatch"),
		EngineLaserPass = require("../client/EngineLaserPass"),
		RigTypes = require("../client/RigTypes"),
		VenueFrame = K.VenueFrame,
		["../DalbitShared/BuildNames"] = K.BuildNames,
		["../DalbitShared/BuildingFrame"] = K.BuildingFrame,
		["../DalbitShared/Scope"] = K.Scope,
		["../DalbitShared/Kit"] = K.Kit,
	}
	-- the stadium's frame, as RigStadium hands it in: the site's (Kit.Site) at its plan's Root.z
	K.place = K.VenueFrame.place(K.BuildingFrame, K.VenueFrame.raised(K.Kit.Site, K.SeoulShowPlan.Root.z))
	K.modules.StadiumHeads = K.Mock.load(K.headsSrc, "StadiumHeads", K.modules)
	K.modules.BeamCast = K.Mock.load(K.castSrc, "BeamCast", K.modules)
	K.modules.StadiumCones = K.Mock.load(K.conesSrc, "StadiumCones", K.modules)
	K.modules.BeamLimit = K.Mock.load(K.limitSrc, "BeamLimit", K.modules)
	K.modules.LaserSystem = K.Mock.load(K.systemSrc, "LaserSystem", K.modules)
	K.modules.LaserScan = K.LaserScan
	K.modules.LaserFan = K.Mock.load(K.fanSrc, "LaserFan", K.modules)
	K.modules.StadiumLaserStops = K.Mock.load(K.stopsSrc, "StadiumLaserStops", K.modules)
	K.LaserLatch = K.modules.LaserLatch
	K.StadiumRig = K.Mock.load(K.rigSrc, "StadiumRig", K.modules)
	K.modules.StadiumRig = K.StadiumRig

	K.manifest = K.SeoulManifest.build(K.SeoulShowPlan, nil)
	K.laserKeys = {}
	for _, row in K.SeoulShowPlan.Production.Fixtures do
		if row.Family == K.SeoulShowPlan.Production.Names.Family.Laser then
			table.insert(K.laserKeys, row.BindingKey)
		end
	end
	K.STEPS = K.Kit.Detail.BEAM_FADE_STEPS
	K.headValues = {
		brightness = K.Kit.Light.ClubHead.Brightness,
		coreT = K.Kit.Detail.BEAM_T,
		glowT = K.Kit.Detail.BEAM_GLOW_T,
		steps = K.STEPS,
		dim = K.Kit.Detail.LED_DIM,
	}
	K.realBeams = K.VenueBeams.of(
		K.Kit.ShowVenues.hanmadang,
		K.ClubWarn.new("stadium_render", function(message: string)
			error(message)
		end)
	)
	K.scanClasses = K.VenueBeams.laserScan(K.realBeams)
	assert(K.scanClasses ~= nil, "the real Kit's stadium entry sets every scan field")
	K.laserValues = {
		laserT = K.Kit.ClubLife.Show.RoomClub.LaserT,
		brightness = K.Kit.ClubLife.Show.RoomClub.LaserBrightness,
		width = K.Kit.ClubLife.Show.RoomClub.LaserWidth,
		steps = K.STEPS,
		dim = K.Kit.Detail.LED_DIM,
		refresh = 0.25,
		step = 0.1,
	}
	K.sectionAdded, K.sectionRemoved = K.signal(), K.signal()
	K.section.ChildAdded, K.section.ChildRemoved = K.sectionAdded, K.sectionRemoved
	-- the lasers' casts: laserHit answers each (nil: no hit), and every cast is counted
	K.laserCasts = 0
	K.laserHit = nil
	rawset(K.Mock.workspace, "Raycast", function(_, origin: any, dir: any, params: any): any
		K.laserCasts += 1
		return if K.laserHit ~= nil then K.laserHit(origin, dir, params) else nil
	end)
	-- the rig's colours, Kit's, by RoomSettings.Accents' pairing as the session's; the bus's head whites by manifest index
	function K.vecOf(c: any): ShowTypes.Vec3
		return { x = c.R, y = c.G, z = c.B }
	end
	K.ACCENT_A = K.RoomNames.Accent.AccentA :: RoomTypes.RoomAccent
	K.ACCENT_B = K.RoomNames.Accent.AccentB :: RoomTypes.RoomAccent
	K.WHITE, K.BLUE = K.vecOf(K.Kit.LightColorLed), K.vecOf(K.Kit.LightColorBlue)
	K.VIOLET, K.RED = K.vecOf(K.Kit.LightColorUv), K.vecOf(K.Kit.ClubLife.Rave.RedLight)
	K.colours = K.VenueColours.new({
		white = K.WHITE,
		blue = K.BLUE,
		accents = { [K.ACCENT_A] = K.VIOLET, [K.ACCENT_B] = K.RED },
	}, K.RaveBuses.new().ROLE, K.record)
	-- whether a Color3 shows the colour, in the level's steps per channel as a head's light writes it
	function K.shows(c: any, v: ShowTypes.Vec3): boolean
		return math.abs(c.R - K.FixturePose.level(v.x, K.STEPS)) < K.EPS
			and math.abs(c.G - K.FixturePose.level(v.y, K.STEPS)) < K.EPS
			and math.abs(c.B - K.FixturePose.level(v.z, K.STEPS)) < K.EPS
	end
	-- a coloured intent, any but white: the head takes the wash
	K.COLOURED = { x = 0, y = 0, z = 1 }
	K.INTENT_WHITE = { x = 1, y = 1, z = 1 }
	K.CROWD_ROOT = K.Kit.ShowVenues.hanmadang.Names.Crowd
end

local function addHeadHelpers(K: World)
	-- every fixture model by name, and every part's built frame
	K.models = {}
	K.builtCF = {}
	-- each part's Transparency and Color as built, before any frame writes them
	K.builtLook = {}
	for _, d in K.rigModel:GetDescendants() do
		if d.ClassName == "Model" and d:GetAttribute(K.A.Family) ~= nil then
			K.models[d.Name] = d
		end
		if d:IsA("BasePart") then
			K.builtCF[d] = d.CFrame
			K.builtLook[d] = { t = d.Transparency, c = d.Color }
		end
	end
	K.builtTargets = {}
	K.builtWidth = {}
	for _, key in K.laserKeys do
		for _, d in K.models[key]:GetDescendants() do
			if d.ClassName == "Attachment" then
				K.builtTargets[d] = d.Position
			elseif d.ClassName == "Beam" then
				K.builtWidth[d] = d.Width0
			end
		end
	end

	function K.cfNear(a: any, b: any): boolean
		if (a.Position - b.Position).Magnitude > K.EPS then
			return false
		end
		for i = 1, 9 do
			if math.abs(a.R[i] - b.R[i]) > K.EPS then
				return false
			end
		end
		return true
	end
	function K.vecNear(a: any, b: any, eps: number?): boolean
		return (a - b).Magnitude <= (if eps ~= nil then eps else K.EPS)
	end
	function K.allAtBuilt(): boolean
		for p, cf in K.builtCF do
			if not K.cfNear(p.CFrame, cf) then
				return false
			end
		end
		return true
	end

	-- a frame of heads, each intent from fn(fixture)
	function K.headsFrame(fn: (ShowTypes.Fixture) -> ShowTypes.FixtureIntent): VenueShow.Frame
		local intents = {}
		for i, f in K.manifest.fixtures do
			intents[i] = fn(f)
		end
		return { heads = intents, headCount = #intents, room = nil, row = nil, accent = K.ACCENT_A, energy = 0 } :: any
	end
	function K.aimAll(pan: number?, tilt: number?, intensity: number, extra: { [string]: any }?): VenueShow.Frame
		return K.headsFrame(function(f: ShowTypes.Fixture): ShowTypes.FixtureIntent
			local i: any = { fixtureId = f.id, pan = pan, tilt = tilt, intensity = intensity, valid = true }
			if extra ~= nil then
				for k, v in extra do
					i[k] = v
				end
			end
			return i
		end)
	end
	function K.headParts(key: string): (any, any, any, any)
		local m = K.models[key]
		local pan = m:FindFirstChild(K.R.Pan)
		local tilt = pan:FindFirstChild(K.R.Tilt)
		return m, pan, tilt, tilt:FindFirstChild(K.R.Lens)
	end
	function K.spotOf(lens: any): any
		for _, c in lens:GetChildren() do
			if c.ClassName == "SpotLight" then
				return c
			end
		end
		return nil
	end
	function K.beamsOf(lens: any): { any }
		local out = {}
		for _, c in lens:GetChildren() do
			if c.ClassName == "Beam" then
				table.insert(out, c)
			end
		end
		return out
	end
	K.REST = K.manifest.fixtures[1].rest :: ShowTypes.RestPose
	-- how far a beam may sit from its aim through the plan's rounding: Production.HeadRest's Tilt is straight down to the
	-- plan's three decimals, while the build is exactly straight down, so a pose measured from the rest is off by under
	-- that rounding
	K.REST_ROUNDING = 1e-3
	K.key1 = K.manifest.fixtures[1].bindingKey
	K.lens1 = select(4, K.headParts(K.key1))
end

local function addLaserHelpers(K: World)
	-- the frame with no heads and no room the laser checks render with
	K.noHeads = { heads = {}, headCount = 0, accent = K.ACCENT_A, energy = 0 } :: any
	K.PAIR = { hero = K.ACCENT_A, accent = K.ACCENT_B }
	-- a laser's origin in the world, from its model's name
	function K.laserOrigin(key: string): any
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		return lens.CFrame * lens:FindFirstChild(K.R.Origin).Position
	end
	-- the hit test's venue data (StadiumRig.Lasers' venue, emitters, partner and bounds), as the engine's layout has them
	-- on the real plan and Kit: RigRows' emitters in K.laserKeys' order, their mirror partners by index, and the clearance
	-- bounds of the plan's anchors under the venue's Rig.Clearance
	do
		local RigRows = require("../client/RigRows")
		local RigTypes = require("../client/RigTypes")
		local LaserHeadroom = require("../client/Show/Laser/LaserHeadroom")
		local venueId = K.SeoulRoom.Venue
		local P = K.SeoulShowPlan.Production
		local rig = K.Kit.ShowVenues[venueId].Rig
		local production: RigTypes.StadiumProduction =
			{ Names = { Family = { Laser = P.Names.Family.Laser } }, Fixtures = P.Fixtures, Anchors = P.Anchors }
		local rows = RigRows.stadium(production, rig, K.Kit.LaserRigNames, K.ClubWarn.new("StadiumRenderKit", K.record))
		local byId: { [string]: any } = {}
		for _, e in rows do
			byId[e.id] = e
		end
		local index: { [string]: number } = {}
		local emitters: { any } = {}
		for i, key in K.laserKeys do
			index[key] = i
			emitters[i] = assert(byId[key], key)
		end
		local partner: { [number]: number } = {}
		for i, e in emitters do
			local j = if e.partner ~= nil then index[e.partner] else nil
			if j ~= nil then
				partner[i] = j
			end
		end
		K.latchData = {
			venue = venueId,
			emitters = emitters,
			partner = partner,
			bounds = LaserHeadroom.bounds(RigRows.stadiumAnchors(P.Anchors), rig.Clearance),
		}
	end
	-- an engine frame (StadiumRig.Lasers) over every laser of the plan, in its rows' order: fn gives beam k of the laser
	-- at world origin o its level (0: dark), world unit direction and world target (nil: TARGET_RUN studs along it);
	-- colour its role (nil: white), flash whether it is in a flash. Each frame made is a new shape (its own Out and
	-- epoch), each lit beam on the hero layer; K.latchData gives its venue data
	local TARGET_RUN = 100
	K.epochs = 0
	function K.engineFrame(
		fn: (key: string, k: number, o: any) -> (number, any, any?),
		colour: string?,
		flash: boolean?
	): any
		local beams = {}
		local rootZ = K.SeoulShowPlan.Root.z
		for i, key in K.laserKeys do
			local o = K.laserOrigin(key)
			local row = {}
			for k = 1, K.SeoulShowPlan.Production.LaserBeams do
				local level, d, target = fn(key, k, o)
				local at = if target ~= nil then target else o + d * TARGET_RUN
				row[k] = {
					lit = level > 0,
					layer = if level > 0
						then K.modules["Show/Laser/LaserEngine"].Layers.Hero
						else K.modules["Show/Laser/LaserEngine"].Layers.None,
					bright = level,
					colour = if colour ~= nil then colour else K.LaserNames.Colour.White,
					flash = flash == true,
					x = at.X,
					y = -at.Z,
					z = at.Y - rootZ,
					dx = d.X,
					dy = -d.Z,
					dz = d.Y,
				}
			end
			beams[i] = row
		end
		K.epochs += 1
		local data = K.latchData
		return {
			out = { beams = beams, epoch = K.epochs },
			ids = K.laserKeys,
			pair = K.PAIR,
			venue = data.venue,
			emitters = data.emitters,
			partner = data.partner,
			bounds = data.bounds,
		}
	end
	-- beam k's built line from its origin, as a world unit direction
	function K.builtDir(key: string, k: number): any
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		local b = K.laserBeams(key)[k]
		return (lens.CFrame * K.builtTargets[b.Attachment1] - K.laserOrigin(key)).Unit
	end
	-- every beam along its built line at level, in colour
	function K.builtFrame(level: number, colour: string?, flash: boolean?): any
		return K.engineFrame(function(key: string, k: number): (number, any)
			return level, K.builtDir(key, k)
		end, colour, flash)
	end
	-- the engine frame through the direct rig, with no heads
	function K.renderLasers(engine: any, dt: number, over: any?)
		K.StadiumRig.render(K.rig, K.noHeads, K.colours, dt, over, nil, nil, engine)
	end
	K.BEAMS = K.SeoulShowPlan.Production.LaserBeams
	function K.laserBeams(key: string): { [number]: any }
		local out = {}
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		for _, c in lens:GetChildren() do
			if c.ClassName == "Beam" then
				out[tonumber(string.sub(c.Attachment1.Name, #K.StadiumRigNames.TargetPrefix + 1)) :: number] = c
			end
		end
		return out
	end
	-- a laser's beam k ends in the world: its origin, the end now and the end as built
	function K.laserEnd(key: string, k: number): (any, any, any)
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		local b = K.laserBeams(key)[k]
		return lens.CFrame * lens:FindFirstChild(K.R.Origin).Position,
			lens.CFrame * b.Attachment1.Position,
			lens.CFrame * K.builtTargets[b.Attachment1]
	end
	K.BASE = K.RoomNames.ColourRole.Base :: RoomTypes.ColourRole
	K.ACCENT = K.RoomNames.ColourRole.Accent :: RoomTypes.ColourRole
	function K.bodyModel(name: string): any
		local m = K.Mock.new("Model")
		m.Name = name
		m.Parent = K.Mock.workspace
		return m
	end
	-- whether every beam of every laser shows the colour, exactly: a ray's colour is the palette's own, in no steps
	function K.raysShow(v: ShowTypes.Vec3): boolean
		for _, key in K.laserKeys do
			for _, b in K.laserBeams(key) do
				local c = b.Color.Color
				if math.abs(c.R - v.x) > K.EPS or math.abs(c.G - v.y) > K.EPS or math.abs(c.B - v.z) > K.EPS then
					return false
				end
			end
		end
		return true
	end
	function K.near(a: number, b: number): boolean
		return math.abs(a - b) < K.EPS
	end
end

function StadiumRenderKit.new(...): World
	local K: World = {} :: any
	K.kitSrc, K.partsSrc, K.readSrc, K.rowsSrc, K.showSrc, K.prodSrc, K.soundSrc, K.headsSrc, K.fanSrc, K.rigSrc, K.pySrc, K.conesSrc, K.hazeSrc, K.plansSrc, K.limitSrc, K.stopsSrc, K.compoundsSrc, K.castSrc, K.systemSrc, K.framePySrc, K.stripsSrc, K.ledSrc, K.watchSrc, K.fixturesSrc, K.djLightSrc, K.djLightsSrc, K.strobesSrc, K.rigSetupSrc, K.rigStadiumSrc, K.rigSessionSrc, K.ringsSrc =
		...
	assert(K.ringsSrc ~= nil, "pass the sources the header lists")
	loadModules(K)
	addCheck(K)
	function K.finish()
		if K.failures > 0 then
			error(`{K.failures} check(s) failed`)
		end
		print("DONE ALL PASS")
	end
	buildProduction(K)
	fakeServices(K)
	loadRenderer(K)
	addHeadHelpers(K)
	addLaserHelpers(K)
	return K
end

function StadiumRenderKit.directRig(K: World)
	K.Mock.clearWarnings()
	K.rig = K.StadiumRig.new(K.rigModel, {
		manifest = K.manifest,
		heads = K.headValues,
		lasers = K.laserValues,
		plan = K.SeoulShowPlan,
		place = K.place,
		bowlRoof = K.BowlRoof,
		bodies = { K.CROWD_ROOT },
		warn = K.record,
	})
	K.scope = K.Scope.new()
	K.StadiumRig.watch(K.rig, K.scope)
	K.StadiumRig.render(K.rig, K.aimAll(K.REST.pan, K.REST.tilt, 0), K.colours, 1 / 60)
	K.headCount, K.laserCount = K.StadiumRig.counts(K.rig)
end

return StadiumRenderKit
