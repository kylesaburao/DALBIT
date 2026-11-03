--!strict
-- The names of the Seoul 2100 development (brief 42): its Workspace root, the five section models and their
-- constructor modules, the keys of the generated SeoulPlan, the attributes every built object carries, the tags and
-- the backup's suffix. Names only, no logic; every Seoul module reads its names here instead of writing a literal.
-- The core block is s1's. Each section's own names go in that section's block below (its owner adds them there), so
-- the five builders never edit the same lines.
-- ModuleScript at ServerStorage.DalbitContext.SeoulNames. Mirror of studio/context/SeoulNames.luau in the project
-- folder.

-- ------------------------------------------------------------------ core (s1's seoul_plan.py and SeoulBuild)

-- the Workspace root model the development builds as (Workspace.DalbitSeoul)
local ROOT = "DalbitSeoul"

-- the five section models under the root, by section key
local Models = table.freeze({
	Site = "Site",
	Stadium = "Stadium",
	Production = "Production",
	Towers = "Towers",
	Below = "Below",
})

-- each section's constructor module, a sibling of SeoulBuild in ServerStorage.DalbitContext
local Modules = table.freeze({
	Site = "SeoulSite",
	Stadium = "SeoulStadium",
	Production = "SeoulProduction",
	Towers = "SeoulTowers",
	Below = "SeoulBelow",
})

-- the generated SeoulPlan's top-level keys (seoul_plan.py's PLAN_KEYS) and Root's fields
local Plan = table.freeze({
	Root = "Root",
	Site = "Site",
	Stadium = "Stadium",
	Production = "Production",
	Towers = "Towers",
	Below = "Below",
})

-- the attributes every built object carries (answer 39 item 7): its archive object id, the archive's group, the
-- piece's component type, the placement group it belongs to; and the root's plan version
local Attr = table.freeze({
	SourceObjectId = "SourceObjectId",
	SemanticGroup = "SemanticGroup",
	ComponentType = "ComponentType",
	PlacementGroup = "PlacementGroup",
	BuildVersion = "BuildVersion",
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

-- ------------------------------------------------------------------ Site (s1's seoul_site; s1 adds its names here)
local Site = table.freeze({})

-- ------------------------------------------------------------------ Stadium (s2's seoul_stadium; s2 adds its names here)
local Stadium = table.freeze({})

-- ------------------------------------------------------------------ Production (s3's seoul_production; s3 adds its names
-- here)
local Production = table.freeze({})

-- ------------------------------------------------------------------ Towers (s4's seoul_towers; s4 adds its names here)
local Towers = table.freeze({})

-- ------------------------------------------------------------------ Below (s5's seoul_below; s5 adds its names here)
local Below = table.freeze({})

return table.freeze({
	Root = ROOT,
	Models = Models,
	Modules = Modules,
	Plan = Plan,
	Attr = Attr,
	Tag = Tag,
	BackupSuffix = BACKUP_SUFFIX,
	ChunkSeparator = CHUNK_SEPARATOR,
	Site = Site,
	Stadium = Stadium,
	Production = Production,
	Towers = Towers,
	Below = Below,
})
