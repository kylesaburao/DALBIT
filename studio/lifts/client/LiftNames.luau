--!strict
-- The lifts' names (README section on the lifts; ServerScriptService.DalbitLifts.Lifts' header has the contract): every
-- string the DalbitLifts scripts use as a name for something the system makes, publishes or finds, so no lift script
-- writes one as a literal. Pure Luau, no Roblox API: the server (ServerScriptService.DalbitLifts), the client
-- (LiftClient) and the offline tests (studio/lifts/tests/liftnames.luau) read one table. Kit.Lifts keeps the names it
-- already owns (Folder, CarName, DoorName, the tags, PlayerAttribute, HeldAttribute, HallsName, Ways).
--   LiftNames.Module.<m>   -- the modules and the folders they are found in (another system's where the lifts read it:
--                          -- DalbitBuild.Kit, DalbitPlayer's HudText, HudChips, HudLines, HudIcons, HudNames and HudViewport, DalbitDisplay, DalbitShared.Scope, Limiter and
--                          -- SayOnce), and the client's parts beside LiftClient
--   LiftNames.Inst.<i>     -- instances found or made by name: ReplicatedStorage.DalbitLifts' Config, Cars and
--                          -- LiftRequest, Workspace.Dalbit.Building, a core's Doors model, the HUD's frames
--   LiftNames.Class.<c>    -- Roblox class names the scripts find children by or test with IsA
--   LiftNames.Attr.<a>     -- attributes: a car state's (Cars.<car>), a leaf's, a display's, a call panel's and LED's
--   LiftNames.Config.<c>   -- Config's attributes (Kit.Lifts' entries by their names, and HeldOff, HeldLit, Moving)
--   LiftNames.Published    -- the Kit.Lifts entries Config carries by their own names, in order
--   LiftNames.Prefix.<p>   -- the prefixes of names built per floor, way or key
--   LiftNames.Suffix.<s>   -- the suffixes of names built from another name
--   LiftNames.Action.<a>   -- LiftRequest's actions
--   LiftNames.Door.<d>     -- the door states a car state's DoorState carries (Dispatch.Door's, which owns them)
--   LiftNames.Part.<p>     -- the parts and GUI objects LiftBuild makes (decor and fittings included)
--   LiftNames.Look.<k>     -- Kit.Display's entries the client reads from ReplicatedStorage.DalbitDisplay
--   LiftNames.Role.<r>, LiftNames.Size.<s>  -- HudText's text roles and sizes the HUD uses
--   LiftNames.Bind.<b>     -- the passenger view's render step bindings
--   LiftNames.Kit.<k>      -- Kit keys the build passes by name (Kit.light's)
--   LiftNames.Type.<t>     -- value types an attribute is tested for (typeof's names)
--   LiftNames.Separator    -- what joins a list attribute's keys (Floors, Calls, Halls, LiftServes)
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftNames. Mirror of studio/lifts/client/LiftNames.luau in the project
-- folder.
local LiftNames = {}

LiftNames.Module = table.freeze({
	Names = "LiftNames",
	Gui = "LiftGui",
	Rumble = "Rumble",
	Build = "DalbitBuild",
	Kit = "Kit",
	BuildingFrame = "BuildingFrame",
	FloorLanding = "FloorLanding",
	-- the context folder in ServerStorage and its Seoul plan, which the server reads for the Seoul banks (SeoulBanks)
	Context = "DalbitContext",
	SeoulPlan = "SeoulPlan",
	Player = "DalbitPlayer",
	HudText = "HudText",
	HudChips = "HudChips",
	HudLines = "HudLines",
	HudIcons = "HudIcons",
	HudNames = "HudNames",
	HudViewport = "HudViewport",
	Display = "DalbitDisplay",
	Shared = "DalbitShared",
	Sky = "DalbitSky",
	Interior = "Interior",
	Scope = "Scope",
	Limiter = "Limiter",
	SayOnce = "SayOnce",
	-- the client's parts beside LiftClient (each waited for by name, then required)
	Read = "LiftRead",
	Wake = "LiftWake",
	World = "LiftWorld",
	Doors = "LiftDoors",
	Displays = "LiftDisplays",
	Hud = "LiftHud",
	Travel = "LiftTravel",
	HudLayout = "LiftHudLayout",
	Ride = "LiftRide",
	Prompts = "LiftPrompts",
	Load = "LiftLoad",
	Glide = "Glide",
	LiftGlide = "LiftGlide",
})

LiftNames.Inst = table.freeze({
	Config = "Config",
	Cars = "Cars",
	Request = "LiftRequest",
	Dalbit = "Dalbit",
	Building = "Building",
	Doors = "Doors",
	PlayerGui = "PlayerGui",
	Hud = "LiftHud",
	Panel = "Panel",
	Title = "Title",
	Floor = "Floor",
	Loading = "Loading",
	Arrow = "Arrow",
	Floors = "Floors",
	DoorRow = "Doors",
	Open = "Open",
	Close = "Close",
	Up = "Up",
	Down = "Down",
	Symbol = "Symbol",
	RuleTop = "RuleTop",
	RuleBottom = "RuleBottom",
	TrailFar = "TrailFar",
	TrailNear = "TrailNear",
	Head = "Head",
	Number = "Number",
	En = "En",
})

LiftNames.Class = table.freeze({
	Humanoid = "Humanoid",
	BasePart = "BasePart",
	Model = "Model",
	Frame = "Frame",
	TextLabel = "TextLabel",
	TextButton = "TextButton",
	SurfaceGui = "SurfaceGui",
	ProximityPrompt = "ProximityPrompt",
	ModuleScript = "ModuleScript",
})

LiftNames.Attr = table.freeze({
	-- a car state's (ReplicatedStorage.DalbitLifts.Cars.<car>)
	Bank = "Bank",
	Number = "Number",
	Floors = "Floors",
	Floor = "Floor",
	Dir = "Dir",
	Riding = "Riding",
	RideFrom = "RideFrom",
	RideTo = "RideTo",
	RideT0 = "RideT0",
	RideDuration = "RideDuration",
	RideCab = "RideCab", -- residence ride's destination Cab, false on other stationary rides
	Ride = "Ride",
	Loading = "Loading",
	DoorState = "DoorState",
	DoorT0 = "DoorT0",
	DoorFrom = "DoorFrom",
	DoorDuration = "DoorDuration",
	Calls = "Calls",
	Kind = "Kind", -- how the car rides (Kit.Lifts.Kind's), set once with Bank
	GlideSoft = "GlideSoft", -- a moving car's soft start and stop (Kit.Lifts.Park.Soft), set once with Bank
	GlideFrom = "GlideFrom", -- a moving car's pivot at the ride's start and end (CFrames), while it rides
	GlideTo = "GlideTo",
	-- a leaf's, a held strip's, a display's
	LiftCar = "LiftCar",
	LiftFloor = "LiftFloor",
	LiftSlide = "LiftSlide", -- full opening travel in Cab space for a car leaf, in world space for a landing
	LiftShut = "LiftShut",
	LiftServes = "LiftServes",
	FloorUnit = "FloorUnit",
	Halls = "Halls",
	-- a call panel's and its LED's, an LED line's
	LiftBank = "LiftBank",
	Lit = "Lit",
	Hall = "Hall",
})

LiftNames.Config = table.freeze({
	Floors = "Floors",
	Towers = "Towers", -- the tower banks' names (LiftConfig), each with its Tower_<bank> floor list
	GroundN = "GroundN", -- the street's counter number (LiftRead.counter)
	LeafTag = "LeafTag",
	DisplayTag = "DisplayTag",
	CallTag = "CallTag",
	PlayerAttribute = "PlayerAttribute",
	RideFar = "RideFar",
	HeldAttribute = "HeldAttribute",
	HeldTag = "HeldTag",
	HeldPulse = "HeldPulse",
	InvertStates = "InvertStates",
	CallLedTag = "CallLedTag",
	HallsName = "HallsName",
	LoadQuiet = "LoadQuiet",
	LoadQuietMost = "LoadQuietMost",
	HeldOff = "HeldOff",
	HeldLit = "HeldLit",
	Folder = "Folder", -- Workspace's folder of cars and landings (Kit.Lifts.Folder)
	Moving = "Moving", -- the Kind a moving car's state carries (Kit.Lifts.Kind.Moving)
	-- Kit.Lifts.Hud's and Kit.Lifts.Rumble's entries the client reads by name
	DisplayOrder = "DisplayOrder",
	LoadingText = "LoadingText",
	ReduceMotion = "ReduceMotion",
	SmallBelow = "SmallBelow",
	SmallColumns = "SmallColumns",
	FloorColumns = "FloorColumns",
	SmallBottom = "SmallBottom",
	Side = "Side",
	Width = "Width",
	ArrowSize = "ArrowSize",
	ArrowInk = "ArrowInk",
	TrailNear = "TrailNear",
	TrailFar = "TrailFar",
	TrailNearStrength = "TrailNearStrength",
	TrailFarStrength = "TrailFarStrength",
	MeasureTries = "MeasureTries",
	MeasureGap = "MeasureGap",
	JoltTime = "JoltTime",
	JoltCycles = "JoltCycles",
	JoltMove = "JoltMove",
	JoltRoll = "JoltRoll",
	RampIn = "RampIn",
	RampOut = "RampOut",
	RumbleFreq = "RumbleFreq",
	RumbleMove = "RumbleMove",
	RumbleRoll = "RumbleRoll",
	SettleTime = "SettleTime",
	SettleMove = "SettleMove",
	SettleRoll = "SettleRoll",
})

local C = LiftNames.Config
LiftNames.Published = table.freeze({
	C.GroundN,
	C.LeafTag,
	C.DisplayTag,
	C.CallTag,
	C.PlayerAttribute,
	C.RideFar,
	C.HeldAttribute,
	C.HeldTag,
	C.HeldPulse,
	C.InvertStates,
	C.CallLedTag,
	C.HallsName,
	C.LoadQuiet,
	C.LoadQuietMost,
	C.Folder,
})

LiftNames.Prefix = table.freeze({
	Number = "N_", -- Config's floor counter numbers, N_<key>
	Ko = "Ko_", -- and its names
	En = "En_",
	Figure = "Fig_", -- a tower floor's figure, Fig_<key> (its label; Moonlight's floors show their keys)
	Tower = "Tower_", -- a tower bank's live floor keys, Tower_<bank>
	Landing = "Landing_", -- a landing's model, Landing_<floor>
	Prompt = "Prompt_", -- a call panel's prompt attachment, Prompt_<way>
	Row = "Row_", -- a directory board's row, Row_<key>
	FloorButton = "Floor_", -- the HUD's floor button, Floor_<key>
	TextRole = "Text", -- Kit.Display's text role colours, Text<Role> and Text<Role>Transparency
})

LiftNames.Suffix = table.freeze({
	Transparency = "Transparency", -- Text<Role>Transparency
	Glass = "Glass", -- a display's or a directory's faceplate, <name>Glass
	Bezel = "Bezel", -- a faceplate's bezel, <name>Bezel
})

LiftNames.Action = table.freeze({
	Floor = "Floor",
	Open = "Open",
	Close = "Close",
	Loaded = "Loaded",
})

LiftNames.Door = table.freeze({
	Closed = "Closed",
	Opening = "Opening",
	Open = "Open",
	Closing = "Closing",
})

LiftNames.Part = table.freeze({
	-- a car
	CarFloor = "CarFloor",
	CarSill = "CarSill",
	CarJamb = "CarJamb",
	CarHead = "CarHead",
	CarWall = "CarWall",
	CarBack = "CarBack",
	CarCeiling = "CarCeiling",
	CarDiffuser = "CarDiffuser",
	DiffuserFrame = "DiffuserFrame",
	Handrail = "Handrail",
	CarPanel = "CarPanel",
	CarDisplay = "CarDisplay",
	HeldStrip = "HeldStrip",
	CarDoor = "CarDoor",
	Cab = "Cab",
	Hum = "Hum",
	Chime = "Chime",
	-- the service car's own
	FloorRib = "FloorRib",
	GateRib = "GateRib",
	Bumper = "Bumper",
	Lamp = "Lamp",
	LampCage = "LampCage",
	RackShelf = "RackShelf",
	RackLip = "RackLip",
	RackPost = "RackPost",
	RackCaster = "RackCaster",
	RackSlot = "RackSlot",
	BlanketHook = "BlanketHook",
	Blanket = "Blanket",
	BlanketFold = "BlanketFold",
	BlanketQuilt = "BlanketQuilt",
	-- a landing
	CallPanel = "CallPanel",
	CallLed = "CallLed",
	Display = "Display",
	Directory = "Directory",
	-- a button
	ButtonRing = "ButtonRing",
	Button = "Button",
	Mark = "Mark",
	Dot = "Dot",
	-- a display's and an LED's SurfaceGui
	Field = "Field",
	Car = "Car",
	CarUnit = "CarUnit",
	Rule = "Rule",
	ArrowBox = "ArrowBox",
	Arrow = "Arrow",
	Number = "Number",
	Unit = "Unit",
	Name = "Name",
	-- a directory board's
	Title = "Title",
	Here = "Here",
	Key = "Key",
	Venues = "Venues",
})

LiftNames.Look = table.freeze({
	ArrowGlide = "ArrowGlide",
	ArrowPeriod = "ArrowPeriod",
	Led = "Led",
	InvertInk = "InvertInk",
	InvertField = "InvertField",
	InvertFade = "InvertFade",
	RingWidth = "RingWidth",
	GlyphWeight = "GlyphWeight",
	Glass = "Glass",
	GlassTransparency = "GlassTransparency",
	GlassEdge = "GlassEdge",
	GlassEdgeTransparency = "GlassEdgeTransparency",
	CornerRadius = "CornerRadius",
	Button = "Button",
	ButtonTransparency = "ButtonTransparency",
	Ring = "Ring",
	RingLit = "RingLit",
	RingTransparency = "RingTransparency",
	ReferenceHeight = "ReferenceHeight",
	MinScale = "MinScale",
	MaxScale = "MaxScale",
	Unit = "Unit",
	ChipPaddingX = "ChipPaddingX",
	ChipHeight = "ChipHeight",
	RowGap = "RowGap",
	PanelPadding = "PanelPadding",
	SectionGap = "SectionGap",
	ScreenMargin = "ScreenMargin",
	ArrowAspect = "ArrowAspect",
	ArrowRound = "ArrowRound",
	CarPulse = "CarPulse",
	CarPulseDim = "CarPulseDim",
	TextPrimary = "TextPrimary",
	TextPrimaryTransparency = "TextPrimaryTransparency",
	TitleTextSize = "TitleTextSize",
	ButtonSize = "ButtonSize",
	Hairline = "Hairline",
})

LiftNames.Role = table.freeze({
	Primary = "Primary",
	Secondary = "Secondary",
})

LiftNames.Size = table.freeze({
	Title = "Title",
	Chip = "Chip",
})

LiftNames.Bind = table.freeze({
	Carry = "LiftCarryView",
	Undo = "LiftRumbleUndo",
	Shake = "LiftRumble",
})

LiftNames.Kit = table.freeze({
	Light = "LiftCar", -- Kit.Light.LiftCar, the cab's light (Kit.light)
})

LiftNames.Type = table.freeze({
	Vector3 = "Vector3",
})

LiftNames.Separator = ","

return table.freeze(LiftNames)
