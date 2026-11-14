--!strict
-- The names of the Seoul 2100 development (brief 42): its Workspace root, the six section models and their
-- constructor modules, the keys of the generated SeoulPlan, the attributes every built object carries, the tags, the
-- backup's suffix, the part rows' names (Rows: keys, columns, shapes, flags, streams, finish prefixes, kinds) and the
-- Scripts rows' allowlist (Scripts). Names only, no logic; every Seoul module reads its names here instead of writing a
-- literal.
-- The core block is s1's. Each section's own names go in that section's block below (its owner adds them there), so
-- the section owners never edit the same lines.
-- ModuleScript at ServerStorage.DalbitContext.SeoulNames. Mirror of studio/context/SeoulNames.luau in the project
-- folder.

-- ------------------------------------------------------------------ core (s1's seoul_plan.py and SeoulBuild)

-- the Workspace root model the development builds as (Workspace.DalbitSeoul)
local ROOT = "DalbitSeoul"

-- the six section models under the root, by section key
local Models = table.freeze({
	Site = "Site",
	Stadium = "Stadium",
	Production = "Production",
	Towers = "Towers",
	Below = "Below",
	Roof = "Roof",
})

-- each section's constructor module, a sibling of SeoulBuild in ServerStorage.DalbitContext
local Modules = table.freeze({
	Site = "SeoulSite",
	Stadium = "SeoulStadium",
	Production = "SeoulProduction",
	Towers = "SeoulTowers",
	Below = "SeoulBelow",
	Roof = "SeoulRoof",
})

-- the generated SeoulPlan's top-level keys (seoul_plan.py's ROOT_KEY and SECTIONS' keys)
local Plan = table.freeze({
	Root = "Root",
	Site = "Site",
	Stadium = "Stadium",
	Production = "Production",
	Towers = "Towers",
	Below = "Below",
	Roof = "Roof",
})

-- each section's version attribute on the root, by section model name: the Root.version of the plan the section last
-- matched. It sits on the root because SeoulFingerprint reads a section model's own attributes.
local SectionVersion: { [string]: string } = table.freeze({
	[Models.Site] = "BuildVersion_Site",
	[Models.Stadium] = "BuildVersion_Stadium",
	[Models.Production] = "BuildVersion_Production",
	[Models.Towers] = "BuildVersion_Towers",
	[Models.Below] = "BuildVersion_Below",
	[Models.Roof] = "BuildVersion_Roof",
})

-- the attributes every built object carries (answer 39 item 7): its archive object id, the archive's group, the
-- piece's component type, the placement group it belongs to; and the root's: the plan version of its last whole build
-- and each section's version
local Attr = table.freeze({
	SourceObjectId = "SourceObjectId",
	SemanticGroup = "SemanticGroup",
	ComponentType = "ComponentType",
	PlacementGroup = "PlacementGroup",
	BuildVersion = "BuildVersion",
	SectionVersion = SectionVersion,
	-- a lit strip's show data domain (b3's RoomTypes.ArchDomain id, the section's ArchDomains row) and its 1-based
	-- sample index in that domain (answer 63)
	ShowDomain = "ShowDomain",
	ShowSample = "ShowSample",
})

-- the CollectionService tags the development gives (none in the core)
local Tag = table.freeze({})

-- the live root's backup in ServerStorage during a swap: <Root><BackupSuffix>
local BACKUP_SUFFIX = "_PreSeoul"

-- the chunk models' names: <prefix><ChunkSeparator><n>
local CHUNK_SEPARATOR = "_"

-- The part rows' names (docs/detail-notes/seoul/rows.md, SeoulRows), the same strings and numbers as seoul_rows.py's
-- KEY_*, COLUMNS, SHAPE_*, FLAG_*, STREAM_*, FINISH_*, LIGHT_*, EMITTER_*, SIGN_*, ATTR_*, BOOL_* and NO_STRING
-- constants, and seoul-core's rows::names (tools/rs/seoul-core), which adds Stream.Nonatomic, AttrKind's CFrame and
-- Color3, ModelTail and the Scripts key (the Python pages never write them). Columns gives each encoded key's column
-- positions in a row (1-based, COLUMNS' order): every cell is a number, a string cell an index into the table set's
-- Strings (NoString for an empty optional one), a boolean 0 or 1.
local Rows = table.freeze({
	Key = table.freeze({
		Models = "Models",
		Parts = "Parts",
		Meta = "Meta",
		PartNames = "PartNames",
		PartTags = "PartTags",
		PartAttrs = "PartAttrs",
		Lights = "Lights",
		Attachments = "Attachments",
		Beams = "Beams",
		Gates = "Gates",
		Emitters = "Emitters",
		Signs = "Signs",
		Interiors = "Interiors",
		TabletPlaces = "TabletPlaces",
		TabletSeats = "TabletSeats",
		Scripts = "Scripts",
		RingBores = "RingBores",
		AttachTags = "AttachTags",
		AttachAttrs = "AttachAttrs",
		LightTags = "LightTags",
		LightAttrs = "LightAttrs",
		ModelAttrs = "ModelAttrs",
		ModelTags = "ModelTags",
		Strings = "Strings",
	}),
	Columns = table.freeze({
		Models = table.freeze({
			name = 1,
			parent = 2,
			stream = 3,
			pivotAttr = 4,
			px = 5,
			py = 6,
			pz = 7,
			pyaw = 8,
			ppitch = 9,
			proll = 10,
		}),
		ModelAttrs = table.freeze({ model = 1, name = 2, kind = 3, value = 4 }),
		ModelTags = table.freeze({ model = 1, tag = 2 }),
		Parts = table.freeze({
			shape = 1,
			cx = 2,
			cy = 3,
			cz = 4,
			sx = 5,
			sy = 6,
			sz = 7,
			yaw = 8,
			pitch = 9,
			roll = 10,
			finish = 11,
			meta = 12,
			flags = 13,
			model = 14,
		}),
		Meta = table.freeze({ sourceId = 1, group = 2, component = 3, placement = 4 }),
		PartNames = table.freeze({ part = 1, name = 2 }),
		PartTags = table.freeze({ part = 1, tag = 2 }),
		PartAttrs = table.freeze({ part = 1, name = 2, kind = 3, value = 4 }),
		Lights = table.freeze({
			part = 1,
			class = 2,
			face = 3,
			range = 4,
			angle = 5,
			brightness = 6,
			colour = 7,
			shadows = 8,
			enabled = 9,
		}),
		Attachments = table.freeze({ part = 1, name = 2, ox = 3, oy = 4, oz = 5 }),
		Beams = table.freeze({
			part0 = 1,
			att0 = 2,
			part1 = 3,
			att1 = 4,
			width0 = 5,
			width1 = 6,
			emission = 7,
			segments = 8,
			faceCamera = 9,
			enabled = 10,
			colour = 11,
			transparency = 12,
		}),
		Gates = table.freeze({
			model = 1,
			hx = 2,
			hy = 3,
			hz = 4,
			width = 5,
			cx = 6,
			cy = 7,
			openYaw = 8,
			carrier = 9,
			sound = 10,
		}),
		Emitters = table.freeze({ part = 1, kind = 2, enabled = 3 }),
		Signs = table.freeze({ part = 1, face = 2, text = 3, font = 4, colour = 5, style = 6 }),
		Interiors = table.freeze({ part = 1, entry = 2 }),
		TabletPlaces = table.freeze({ part = 1, place = 2, key = 3, name = 4, tablet = 5 }),
		TabletSeats = table.freeze({ list = 1, seat = 2, name = 3 }),
		Scripts = table.freeze({ model = 1, key = 2 }),
		-- a ring part's bore: its inner diameter (seoul-core's RingBores; Rust only)
		RingBores = table.freeze({ part = 1, inner = 2 }),
		-- a tag and an attribute on an Attachments row's Attachment and on a Lights row's Light (Rust only)
		AttachTags = table.freeze({ attachment = 1, tag = 2 }),
		AttachAttrs = table.freeze({ attachment = 1, name = 2, kind = 3, value = 4 }),
		LightTags = table.freeze({ light = 1, tag = 2 }),
		LightAttrs = table.freeze({ light = 1, name = 2, kind = 3, value = 4 }),
	}),
	-- a Models row's optional cells after Columns.Models (seoul-core's MODEL_COLUMN_LEVEL_OF_DETAIL and
	-- MODEL_COLUMNS_WORLD_PIVOT): levelOfDetail (a Strings index, NoString for none), then the world pivot's
	-- PivotLength cells {x, y, z, yaw, pitch, roll} from worldPivot, which a row holds only with levelOfDetail before it
	ModelTail = table.freeze({ levelOfDetail = 11, worldPivot = 12 }),
	-- a TabletPlaces row's optional cells after Columns.TabletPlaces (seoul-core's TABLET_PLACE_COLUMNS_OFFSET): the
	-- place's offset from its part, PivotLength cells {x, y, z, yaw, pitch, roll} in the part's own plan axes from
	-- offset; a row without them puts the place at its part's own CFrame
	TabletPlaceTail = table.freeze({ offset = 6 }),
	-- a ring is a cyl less a coaxial bore, its inner diameter its one RingBores row's, built as one union
	Shape = table.freeze({ Box = "box", Wedge = "wedge", Cyl = "cyl", Ball = "ball", Ring = "ring" }),
	-- a part's flag letters: decor (no collide, no touch), structural (Kit.structural), no shadow, a Seat
	Flag = table.freeze({ Decor = "d", Structural = "s", NoShadow = "n", Seat = "S" }),
	Stream = table.freeze({
		Atomic = "atomic",
		Persistent = "persistent",
		Default = "default",
		Nonatomic = "nonatomic",
	}),
	-- a finish key's prefixes: a Kit.Palette entry, a Context.Finish entry, "<Kit table><KitSeparator><entry>" (that
	-- Kit table's Finish entry)
	Finish = table.freeze({ Palette = "P:", Context = "F:", Kit = "K:", KitSeparator = "." }),
	-- a finish key's optional tone: <key><ToneSeparator><signed integer>, its colour toned by Kit.tone that many steps
	ToneSeparator = "@",
	-- the field of a Kit table that holds its finishes (a K: key's Kit[table].Finish)
	FinishTable = "Finish",
	-- a light row's classes, and the prefix of a Kit.Light kind
	Light = table.freeze({ Spot = "spot", Surface = "surface", Point = "point", Kit = "kit:" }),
	Emitter = table.freeze({ Haze = "haze" }),
	Sign = table.freeze({ Plate = "plate", Exit = "exit" }),
	-- a haze emitter's name, as ECLIPSE's wash haze (Club.hazeBox) names its emitters
	HazeEmitter = "Haze",
	-- a ring's union's name before any PartNames row names it, and its bore cutter's while it cuts
	Ring = table.freeze({ Union = "Ring", Bore = "RingBore" }),
	-- the pivot's length: {x, y, z, yaw, pitch, roll}
	PivotLength = 6,
	-- the Strings index of an empty optional string, and a boolean's two numbers
	NoString = 0,
	Bool = table.freeze({ False = 0, True = 1 }),
	-- an attribute row's kind: its value a number, a Strings index or a boolean's number (one value cell each), a
	-- CFrame (PivotLength cells, a pivot's {x, y, z, yaw, pitch, roll}) or a Color3 (Rgb.Length cells {r, g, b})
	AttrKind = table.freeze({ Number = 1, String = 2, Boolean = 3, CFrame = 4, Color3 = 5 }),
	-- the value cells of a number, string or boolean attribute
	AttrScalarLength = 1,
	-- a Color3 attribute's value: Rgb.Length whole numbers from Least to Most, Color3.fromRGB's scale (the engine's)
	Rgb = table.freeze({ Length = 3, Least = 0, Most = 255 }),
})

-- The Scripts rows' allowlist (docs/detail-notes/seoul/rows.md, SeoulRows; seoul-core's rows::names SCRIPT_KEYS mirrors
-- its keys, and tools/rs/seoul-core/tests/script_keys.rs checks the two agree): each source key names the scripts, by
-- name, that SeoulRows clones from ServerStorage.DalbitContext into the row's model, in this order, and optionally the
-- Kit table whose values go on that model as attributes (SeoulRowsRead.kitAttrs). Nothing outside it is ever cloned.
--   SkyGlow: the Sky Garden ceiling's night glow (README section 27): its recolour queue first (Kit.SkyArt.QueueModule;
--     studio/context/tests/seoul_rows.luau checks the two agree), so the glow finds it as it starts, then the glow
--     template; Kit.SkyArt's values on the model. The glow reads the model's parent as the garden.
export type ScriptSource = { scripts: { string }, kit: string? }
local Scripts: { [string]: ScriptSource } = table.freeze({
	SkyGlow = table.freeze({
		scripts = table.freeze({ "SkyCeilingQueue", "SkyCeilingGlow" }),
		kit = "SkyArt",
	} :: ScriptSource),
})

-- ------------------------------------------------------------------ Site (s1's seoul_site; s1 adds its names here)
-- The Site table's own keys beside its part rows (seoul_landscape.py's KEY_PIECES, KEY_KINDS); a Pieces row's columns
-- (all numbers: kind an index into PieceKinds, plan x and y, z above the street, yaw the facing, seed a tree's draw);
-- the piece kinds, StreetKit's constructors (seoul_landscape.py's PIECE_KINDS); the pieces' chunk models
-- (<Pieces><ChunkSeparator><n>) and the scratch model a piece is built in before it joins its chunk.
local Site = table.freeze({
	Key = table.freeze({ Pieces = "Pieces", PieceKinds = "PieceKinds" }),
	PieceColumns = table.freeze({ kind = 1, x = 2, y = 3, z = 4, yaw = 5, seed = 6 }),
	Piece = table.freeze({
		Tree = "tree",
		Grate = "grate",
		Lamp = "lamp",
		Bench = "bench",
		Bollard = "bollard",
		Bin = "bin",
		Planter = "planter",
	}),
	PiecesModel = "Pieces",
	PieceScratch = "Piece",
})

-- ------------------------------------------------------------------ Stadium (s2's seoul_stadium; s2 adds its names here)
-- The stadium section's names, the same strings as seoul_stadium*.py's (the section's model is Models.Stadium).
local Stadium = table.freeze({
	-- its top-level models (seoul_stadium_floor's, _drum's, _entrances' and _stage's MODEL_*, and seoul_stadium_dims'
	-- GALLERIES, ARRIVAL and EXITS): a numbered model is <prefix><n in NumberFormat> (Floor01, Set02)
	Model = table.freeze({
		Floor = "Floor",
		Drum = "Drum",
		Concourse = "Concourse",
		InnerWall = "InnerWall",
		Exit = "Exit",
		Stage = "Stage",
		Reveal = "Reveal",
		Set = "Set",
		Galleries = table.freeze({ "GalleryA", "GalleryB", "GalleryC" }),
		Arrival = "Arrival",
	}),
	NumberFormat = "%02d",
	-- named parts (seoul_stadium_stage's TASK_LIGHT): a DJ set's task light is <TaskLight><n in NumberFormat>
	Part = table.freeze({ TaskLight = "TaskLight" }),
	-- the attributes its models carry: a DJ set's Set and Reveal its number and a Set its facing yaw
	-- (seoul_stadium_stage's ATTR_*), an exit its archive exit_route id (seoul_stadium_entrances' ATTR_ROUTE_ID)
	Attr = table.freeze({ Station = "Station", FacingYaw = "FacingYaw", RouteId = "RouteId" }),
	-- the section table's keys beside the row tables (seoul_stadium's *_KEY, the drum's and the stage's RECORD_KEY)
	Key = table.freeze({
		Entrances = "entrances",
		Interfaces = "interfaces",
		Omitted = "omitted",
		Built = "built",
		DrumRecord = "DrumRecord",
		StageRecord = "StageRecord",
	}),
	-- the fields of StageRecord (seoul_stadium_stage's REC_* and seoul_stadium_djgear's): its models (name -> Models
	-- index) and its DJ sets, each with its number, its archive-style id and its Set's and Reveal's names
	StageRecord = table.freeze({
		Models = "models",
		Sets = "sets",
		Set = "set",
		Id = "id",
		Model = "model",
		Reveal = "reveal",
	}),
})

-- ------------------------------------------------------------------ Production (s3's seoul_production; s3 adds its names
-- here)
local Production = table.freeze({
	-- the show's plain data in SeoulPlan.Production (seoul_production.py's Show), which SeoulProduction marks through
	-- SeoulShow: Show = { Venue = <venue id>, Rig = <Models index>, Runs = { { Model = <Models index>, Run = <run id> } } }
	Show = table.freeze({
		Key = "Show",
		Venue = "Venue",
		Rig = "Rig",
		Runs = "Runs",
		RunModel = "Model",
		RunId = "Run",
	}),
	-- the stadium's music zone (SeoulProductionSound): the model holding its emitters' carriers and its player
	Sound = table.freeze({
		Model = "Sound",
	}),
})

-- ------------------------------------------------------------------ Towers (s4's seoul_towers; s4 adds its names here)
local Towers = table.freeze({})

-- ------------------------------------------------------------------ Below (s5's seoul_below; s5 adds its names here)
local Below = table.freeze({})

-- ------------------------------------------------------------------ Roof (b1's seoul_roof; b1 adds its names here)
-- The stadium roof's names (the section's model is Models.Roof), the same strings as seoul_roof.py's. Client: its
-- SeoulShowPlan.Roof keys (seoul_roof.client): Section the plan key, DryZone the dry space under the shell (studio/sky's
-- rain reads it, answer 129): Polygons (convex plan pieces of {x, y} points), ZMin and ZMax (the street and the shell's
-- lowest underside, studs above the street).
local Roof = table.freeze({
	Client = table.freeze({
		Section = "Roof",
		DryZone = "DryZone",
		Polygons = "Polygons",
		ZMin = "ZMin",
		ZMax = "ZMax",
		X = "x",
		Y = "y",
	}),
})

-- ------------------------------------------------------------------ StadiumDoors (b5's Rust Stadium emits them; b3's
-- runtime moves them)
-- The stadium's dark-glass sliding doors (brief 65 answer 1): each leaf is its own Model, a child of its entrance's model
-- (Stadium.Model.Arrival, an Exit or one of Stadium.Model.Galleries), named Leaf and tagged Tag, built in its open pose.
-- Its attributes (Attr): Entrance (string, its entrance model's name), Side (-1 or 1), Track (1 the outer, 2 the
-- inner), OpenPivot and ClosedPivot (world CFrames). The client mirror is ReplicatedStorage.DalbitClub.StadiumDoorNames
-- (studio/club/tests/stadiumdoors.luau checks the two agree).
local StadiumDoors = table.freeze({
	Leaf = "DoorLeaf",
	Tag = "SeoulStadiumDoorLeaf",
	Attr = table.freeze({
		Entrance = "Entrance",
		Side = "Side",
		Track = "Track",
		OpenPivot = "OpenPivot",
		ClosedPivot = "ClosedPivot",
	}),
})

return table.freeze({
	Root = ROOT,
	Models = Models,
	Modules = Modules,
	Plan = Plan,
	Attr = Attr,
	Tag = Tag,
	BackupSuffix = BACKUP_SUFFIX,
	ChunkSeparator = CHUNK_SEPARATOR,
	Rows = Rows,
	Scripts = Scripts,
	Site = Site,
	Stadium = Stadium,
	Production = Production,
	Towers = Towers,
	Below = Below,
	Roof = Roof,
	StadiumDoors = StadiumDoors,
})
