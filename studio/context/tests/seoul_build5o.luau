--!strict
-- Offline test of Build5o's seoul kind (brief 42) on seoul_mock: Build5o.seoul builds the Seoul root through SeoulBuild
-- and returns its counts, its root holding the six section models in order (SeoulNames.Models, Roof last);
-- Build5o.swap("seoul", ...) takes the folder or the root model and hands it to SeoulBuild.swap
-- (the second swap keeps the first root as the backup, and each new root carries a new swap stamp); Build5o.status reads "no job" before a spawn; spawn and swap
-- refuse a kind Build5o.Kinds doesn't name, the retired garden kind among them. The district and context kinds go
-- through SwapMover under a meter of every Parent write: the write count of a known tree, no write or stretch over that
-- kind's limit (its plan chunk plus Kit.SeoulSwap.overCap), the backups and refusals, a split Model's PrimaryPart, each
-- swapped root's new swap stamp (SwapStamp, with a counter for its GUIDs), different from the one before, and a
-- context rebuild sending a garden model left in the live context to the backup with the rest (the context build makes
-- no garden: README section 24). SeoulBuild runs with the real SeoulPlan and Kit and no section modules
-- (SeoulBuild.deps needs Studio, so the stand-in's build is buildWith with no sections).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_build5o.luau kit studio/context/SeoulParts.luau studio/context/SwapMover.luau studio/context/SeoulBuild.luau studio/context/Build5o.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, moverSrc, buildSrc, b5oSrc = ...
assert(kitSrc and partsSrc and moverSrc and buildSrc and b5oSrc, "pass the sources the header names")
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local SkyGardenPlan = require("../SkyGardenPlan")
local DistrictPlan = require("../DistrictPlan")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local seoulKit = Mock.seoulKit(kitSrc)
-- SeoulBuild's DalbitBuild and Build5o's BuildRoot hold Kit, which require answers by name
local KIT = "Kit"
-- the swap stamp with a counter for HttpService's GUIDs (the real module's token needs Studio)
local SwapStamp = require("../../build/SwapStamp")
local STAMP = "SwapStamp"
local tokens = 0
local swapStamp = table.freeze({
	Attr = SwapStamp.Attr,
	read = SwapStamp.read,
	write = function(root: Instance): string
		tokens += 1
		return SwapStamp.writeToken(root, `token {tokens}`)
	end,
})
local dalbitBuild = Mock.new("Folder")
dalbitBuild[KIT] = KIT
dalbitBuild[STAMP] = STAMP
local SwapMover = Mock.load(moverSrc, "SwapMover", {})
local SeoulBuild = Mock.load(buildSrc, "SeoulBuild", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SwapMover = SwapMover,
	SeoulPlan = SeoulPlan,
	DalbitBuild = dalbitBuild,
	[KIT] = seoulKit.Kit,
	[STAMP] = swapStamp,
})
dalbitBuild[KIT] = KIT
-- SeoulBuild with build bound to the offline deps; swap is the real one
local seoulBuild = {
	build = function(folder)
		return SeoulBuild.buildWith(folder, { plan = SeoulPlan, kit = seoulKit, sections = {} })
	end,
	swap = SeoulBuild.swap,
}
-- The real Kit adds the street floor only with its context folder beside it, which this harness hasn't, so a fixture's
-- The district's root name is Kit.WorldRoots.District, never the first segment of the street lobby's path: under
-- Kit.Arrival = Gust that path starts at Dalbit's own root (the Building and the ground hall), which a district swap
-- must leave alone.
-- GARDEN_ROOT stands for the retired garden model a live context may still hold, and GARDEN_KIND for its retired kind.
local DISTRICT_ROOT, GARDEN_ROOT, CONTEXT_ROOT = seoulKit.Kit.WorldRoots.District, "FixtureGarden", "DalbitContext"
local DALBIT_ROOT = seoulKit.Kit.WorldRoots.Dalbit
local GARDEN_KIND = "garden"
local fixtureBuild = Mock.new("Folder")
fixtureBuild[KIT] = KIT
fixtureBuild[STAMP] = STAMP
local Build5o = Mock.load(b5oSrc, "Build5o", {
	BuildRoot = { [KIT] = KIT },
	[KIT] = seoulKit.Kit,
	[STAMP] = swapStamp,
	SkyGardenPlan = SkyGardenPlan,
	DistrictPlan = DistrictPlan,
	SeoulNames = SeoulNames,
	SeoulBuild = seoulBuild,
	SwapMover = SwapMover,
	DalbitBuild = fixtureBuild,
})
local SEOUL = Build5o.Kinds.seoul
local ROOT = SeoulNames.Root

local function contains(s: string, part: string): boolean
	return string.find(s, part, 1, true) ~= nil
end

check(Build5o[SEOUL] ~= nil, "Build5o.Kinds.seoul names a build function")
check(Build5o.status(SEOUL) == SEOUL .. ": no job", "status reads no job before a spawn")
check(not pcall(Build5o.spawn, "nowhere", Mock.new("Folder")), "spawn refuses a kind Build5o.Kinds doesn't name")
check(not pcall(Build5o.swap, "nowhere", Mock.new("Folder")), "swap refuses a kind Build5o.Kinds doesn't name")
check(Build5o.Kinds[GARDEN_KIND] == nil and Build5o[GARDEN_KIND] == nil, "Build5o has no garden kind or build")
check(not pcall(Build5o.spawn, GARDEN_KIND, Mock.new("Folder")), "spawn refuses the retired garden kind")
check(not pcall(Build5o.swap, GARDEN_KIND, Mock.new("Folder")), "swap refuses the retired garden kind")

-- a build into a folder, swapped with the folder
local folder = Mock.new("Folder")
local counts = Build5o.seoul(folder)
local first = folder:FindFirstChild(ROOT)
check(first ~= nil, "Build5o.seoul builds the root into the folder")
check(contains(counts, "." .. ROOT .. " parts "), "Build5o.seoul returns the root's counts: " .. counts)
local M = SeoulNames.Models
local ORDER = { M.Site, M.Stadium, M.Production, M.Towers, M.Below, M.Roof }
local names = {}
for i, c in first:GetChildren() do
	names[i] = c.Name
end
check(
	table.concat(names, ",") == table.concat(ORDER, ","),
	"the root holds the six section models: " .. table.concat(names, ",")
)
local swapped = Build5o.swap(SEOUL, folder)
check(first.Parent == Mock.workspace, "a swap with the folder puts its root in Workspace")
check(contains(swapped, "Workspace." .. ROOT .. " parts "), "the swap returns the new root's counts: " .. swapped)
local seoulStamp = SwapStamp.read(first)
check(seoulStamp ~= nil, "seoul: the swapped root carries a swap stamp")

-- a second build, swapped with the root model: the first becomes the backup
local second = Mock.new("Folder")
Build5o.seoul(second)
local secondRoot = second:FindFirstChild(ROOT)
Build5o.swap(SEOUL, secondRoot)
local backup = ROOT .. SeoulNames.BackupSuffix
check(secondRoot.Parent == Mock.workspace, "a swap with the root model puts it in Workspace")
check(Mock.ServerStorage:FindFirstChild(backup) == first, "the live root is kept as ServerStorage." .. backup)
local seoulNewStamp = SwapStamp.read(secondRoot)
check(
	seoulNewStamp ~= nil and seoulNewStamp ~= seoulStamp,
	"seoul: the swapped root carries a new stamp, different from before"
)
local roots = 0
for _, c in Mock.workspace:GetChildren() do
	if c.Name == ROOT then
		roots += 1
	end
end
check(roots == 1, "one root in Workspace after the swaps")
check(not pcall(Build5o.swap, SEOUL, Mock.new("Folder")), "a swap with no root in what was built is refused")

-- ---------------------------------------------------------------- the other kinds, through the one mover
local DISTRICT, CONTEXT = Build5o.Kinds.district, Build5o.Kinds.context
local BACKUP_SUFFIX = "_Pre5o"
local PARENT, PRIMARY = "Parent", "PrimaryPart"
local FOLDER, MODEL, PART = "Folder", "Model", "Part"
local DISTRICT_LIMIT: number = DistrictPlan.GROUND.D.chunk + seoulKit.Kit.SeoulSwap.overCap
-- the context's plan has no chunk value, so its swap takes SkyGardenPlan's (Build5o's limitOf)
local CONTEXT_LIMIT: number = SkyGardenPlan.CHUNK + seoulKit.Kit.SeoulSwap.overCap

local meta: any = getmetatable(Mock.new(FOLDER))
local setProp = meta.__newindex

type Meter = { writes: number, maxParts: number, maxStretch: number, stretch: number, waitsAtLast: number }
local meter: Meter? = nil

local function partsIn(inst: any): number
	local n = if inst:IsA("BasePart") then 1 else 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

meta.__newindex = function(t: any, k: any, v: any)
	if k == PARENT then
		-- Roblox clears a Model's PrimaryPart when the part leaves it; the stand-in doesn't, so the meter does
		local holder = t.Parent
		if holder ~= nil and holder[PRIMARY] == t then
			holder[PRIMARY] = nil
		end
		local m = meter
		if m ~= nil then
			local parts = partsIn(t)
			m.writes += 1
			m.maxParts = math.max(m.maxParts, parts)
			if t:IsDescendantOf(Mock.game) or (v ~= nil and v:IsDescendantOf(Mock.game)) then
				if Mock.waits ~= m.waitsAtLast then
					m.waitsAtLast = Mock.waits
					m.stretch = 0
				end
				m.stretch += parts
				m.maxStretch = math.max(m.maxStretch, m.stretch)
			end
		end
	end
	setProp(t, k, v)
end

local function metered(fn: () -> ()): Meter
	local m: Meter = { writes = 0, maxParts = 0, maxStretch = 0, stretch = 0, waitsAtLast = Mock.waits }
	meter = m
	fn()
	meter = nil
	return m
end

local function make(class: string, name: string, parent: any): any
	local inst = Mock.new(class)
	inst.Name = name
	inst.Parent = parent
	return inst
end

local function fill(parent: any, count: number): any
	for i = 1, count do
		make(PART, `p{i}`, parent)
	end
	return parent
end

local function signature(inst: any, name: string?): string
	local kids = {}
	for _, c in inst:GetChildren() do
		table.insert(kids, signature(c))
	end
	table.sort(kids)
	return `{inst.ClassName}:{if name ~= nil then name else inst.Name}[{table.concat(kids, ",")}]`
end

-- REGIONS Models of CHUNKS chunks, each chunk half the limit: every region is over it, every chunk moves whole
local REGIONS, CHUNKS = 3, 3
local function regions(limit: number): any
	local root = Mock.new(FOLDER)
	for r = 1, REGIONS do
		local region = make(MODEL, `Block{r}`, root)
		for c = 1, CHUNKS do
			fill(make(MODEL, `Chunk{c}`, region), math.ceil(limit / 2))
		end
	end
	return root
end
-- each region and each chunk leaves and returns, and the root moves once
local PIECES = REGIONS * (1 + CHUNKS)
local WRITES_PER_TREE = 2 * PIECES + 1

do
	check(DISTRICT_ROOT ~= DALBIT_ROOT, "the district's root name is not Dalbit's root name")
	local live = make(MODEL, DALBIT_ROOT, Mock.workspace)
	local firstRoot = regions(DISTRICT_LIMIT)
	local want = signature(firstRoot, DISTRICT_ROOT)
	local m = metered(function()
		Build5o.swap(DISTRICT, firstRoot)
	end)
	print(`district kind: {m.writes} writes, most parts in one {m.maxParts}, most in a stretch {m.maxStretch}`)
	check(m.writes == WRITES_PER_TREE, `district: one out and one back per piece ({m.writes} writes)`)
	check(
		m.maxParts <= DISTRICT_LIMIT and m.maxParts > 1,
		`district: chunks move whole, within its limit ({m.maxParts})`
	)
	check(m.maxStretch <= DISTRICT_LIMIT, `district: no stretch over its limit ({m.maxStretch})`)
	check(
		firstRoot.Parent == Mock.workspace and signature(firstRoot) == want,
		"district: the same tree, named Kit.WorldRoots.District"
	)
	local firstStamp = SwapStamp.read(firstRoot)
	check(firstStamp ~= nil, "district: the swapped root carries a swap stamp")
	check(
		live.Parent == Mock.workspace and Mock.ServerStorage:FindFirstChild(DALBIT_ROOT .. BACKUP_SUFFIX) == nil,
		`district: under Arrival {seoulKit.Kit.Arrival} the swap leaves Dalbit's root in Workspace`
	)

	local districtRoot = regions(DISTRICT_LIMIT)
	local n = metered(function()
		Build5o.swap(DISTRICT, districtRoot)
	end)
	check(n.writes == 2 * WRITES_PER_TREE, `district: the live tree out and the new in ({n.writes} writes)`)
	check(n.maxStretch <= DISTRICT_LIMIT, `district: no stretch over the limit across both trees ({n.maxStretch})`)
	check(
		Mock.ServerStorage:FindFirstChild(DISTRICT_ROOT .. BACKUP_SUFFIX) == firstRoot,
		"district: the live root is the backup"
	)
	local newStamp = SwapStamp.read(districtRoot)
	check(
		newStamp ~= nil and newStamp ~= firstStamp,
		"district: the swapped root carries a new stamp, different from before"
	)
	check(not pcall(Build5o.swap, DISTRICT, regions(DISTRICT_LIMIT)), "district: a standing backup is refused")
	check(
		districtRoot.Parent == Mock.workspace and districtRoot.Name == DISTRICT_ROOT,
		"district: and the live root stays"
	)
	check(not pcall(Build5o.swap, DISTRICT, second), "district: a root already in the DataModel is refused")

	local flat = Mock.new(FOLDER)
	local over = fill(make(MODEL, "Over", flat), DISTRICT_LIMIT + 1)
	local primary = over:GetChildren()[1]
	over[PRIMARY] = primary
	Mock.ServerStorage:FindFirstChild(DISTRICT_ROOT .. BACKUP_SUFFIX).Parent = nil
	local f = metered(function()
		Build5o.swap(DISTRICT, flat)
	end)
	check(f.maxStretch <= DISTRICT_LIMIT and over[PRIMARY] == primary, "district: a split Model keeps its PrimaryPart")
end

do
	local context = regions(CONTEXT_LIMIT)
	Build5o.swap(CONTEXT, context)
	check(context.Name == CONTEXT_ROOT and context.Parent == Mock.workspace, "context: the root is in Workspace")
	local contextStamp = SwapStamp.read(context)
	check(contextStamp ~= nil, "context: the swapped root carries a swap stamp")

	-- a garden model in the live context (Workspace.DalbitContext.SkyGarden, which no build makes)
	local garden = make(MODEL, GARDEN_ROOT, context)
	for c = 1, CHUNKS do
		fill(make(MODEL, `Chunk{c}`, garden), CONTEXT_LIMIT)
	end
	local wantGarden = signature(garden)
	local newContext = regions(CONTEXT_LIMIT)
	local c = metered(function()
		Build5o.swap(CONTEXT, newContext)
	end)
	check(newContext.Name == CONTEXT_ROOT and newContext.Parent == Mock.workspace, "context: the new root is live")
	check(newContext:FindFirstChild(GARDEN_ROOT) == nil, "context: the new context carries no garden across")
	local newContextStamp = SwapStamp.read(newContext)
	check(
		newContextStamp ~= nil and newContextStamp ~= contextStamp,
		"context: the swapped root carries a new stamp, different from before"
	)
	local kept = Mock.ServerStorage:FindFirstChild(CONTEXT_ROOT .. BACKUP_SUFFIX)
	check(
		kept == context and garden.Parent == context and signature(garden) == wantGarden,
		"context: the garden goes to the backup with the rest, the same tree"
	)
	check(
		c.maxParts <= CONTEXT_LIMIT and c.maxStretch <= CONTEXT_LIMIT,
		`context: no stretch over the limit across its trees ({c.maxStretch})`
	)
	check(not pcall(Build5o.swap, CONTEXT, regions(CONTEXT_LIMIT)), "context: a standing backup is refused")
	check(newContext.Parent == Mock.workspace, "context: and the live root stays")
end

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
