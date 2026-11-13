--!strict
-- Offline test of the Seoul 2100 core (brief 42) on seoul_mock: SeoulNames, SeoulParts, SeoulBuild and the generated
-- SeoulPlan, with the real Kit. It runs SeoulBuild.buildWith with no section modules (every section skipped, each with
-- a warning) and with one stand-in section, whose build stamps a part and fills two chunks through SeoulParts; with
-- every section's table non-empty and a stand-in for each but Roof (the five build in order, Roof warns that its module
-- is absent), then with Roof's stand-in present and its table empty (it isn't run and warns); then SeoulBuild.swap
-- twice into the mock Workspace (the second keeps the first as the backup, each root a new swap stamp) and a third,
-- refused. The root carries all six section versions and no section model carries an attribute.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_core.luau kit studio/context/SeoulParts.luau studio/context/SwapMover.luau studio/context/SeoulBuild.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, moverSrc, buildSrc = ...
assert(kitSrc and partsSrc and moverSrc and buildSrc, "pass the sources the header names")
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local kit = Mock.seoulKit(kitSrc)
-- SeoulBuild's DalbitBuild holds Kit, which require answers by name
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
	[KIT] = kit.Kit,
	[STAMP] = swapStamp,
})
local M = SeoulNames.Models
local ORDER = { M.Site, M.Stadium, M.Production, M.Towers, M.Below, M.Roof }

-- the core alone: every section skipped
local folder = Mock.new("Folder")
local root = SeoulBuild.buildWith(folder, { plan = SeoulPlan, kit = kit, sections = {} })
check(root.Name == SeoulNames.Root, "the root is named " .. SeoulNames.Root)
check(root.Parent == folder, "the root is parented into the folder it was given")
local kids = root:GetChildren()
local names = {}
for i, c in kids do
	names[i] = c.Name
end
check(
	table.concat(names, ",") == table.concat(ORDER, ","),
	"the six section models in order: " .. table.concat(names, ",")
)
check(root:GetAttribute(SeoulNames.Attr.BuildVersion) == SeoulPlan.Root.version, "BuildVersion is Root.version")
for _, section in ORDER do
	local attr = SeoulNames.Attr.SectionVersion[section]
	check(attr ~= nil and root:GetAttribute(attr) == SeoulPlan.Root.version, `{section}'s version is Root.version`)
	check(next(root:FindFirstChild(section):GetAttributes()) == nil, `the {section} model carries no attribute`)
end
check(#Mock.warnings == #ORDER, `each skipped section warns once ({#Mock.warnings} warnings)`)
for i, w in Mock.warnings do
	local module = SeoulNames.Modules[ORDER[i]]
	check(string.find(w, module, 1, true) ~= nil, "the warning names " .. module)
end

-- A stand-in plan: the real Root, Site's table, one table for Stadium, Production, Towers and Below, and Roof's (a
-- section table is non-empty when it holds Lowest).
type StubTable = { Lowest: number? }
local LOW: StubTable = { Lowest = 0 }
local NONE: StubTable = {}
local function stubPlan(site: StubTable, rest: StubTable, roof: StubTable)
	return {
		Root = SeoulPlan.Root,
		Site = site,
		Stadium = rest,
		Production = rest,
		Towers = rest,
		Below = rest,
		Roof = roof,
	}
end

-- one stand-in section: Site's table non-empty, its build stamps a part and fills two chunks
local Z = 5
local plan = stubPlan(LOW, NONE, NONE)
local seen = {}
local site = {
	build = function(parent, p, k)
		seen.plan, seen.kit = p, k
		local W = SeoulParts.parts(k, p)
		local chunks = SeoulParts.chunker(k, p, parent, M.Site, false)
		local half = p.Root.chunk / 2 + 1
		local first = W.boxAt(chunks.take(half), "Probe", p.Root.x, p.Root.y, Z, 1, 1, 1, 0, k.Kit.Palette.Stone)
		seen.part = SeoulParts.stamp(first, "site.grade_slab.001", "site", "slab", M.Site)
		chunks.take(half)
		chunks.finish()
	end,
}
Mock.clearWarnings()
local built = SeoulBuild.buildWith(Mock.new("Folder"), {
	plan = plan,
	kit = kit,
	sections = { [SeoulNames.Modules.Site] = site },
})
check(seen.plan == plan and seen.kit == kit, "the section's build gets the whole plan and the kit")
check(#Mock.warnings == #ORDER - 1, "the five empty sections still warn")
local A = SeoulNames.Attr
local part = seen.part
local stamped = part ~= nil
for _, a in { A.SourceObjectId, A.SemanticGroup, A.ComponentType, A.PlacementGroup } do
	stamped = stamped and part:GetAttribute(a) ~= nil
end
check(stamped, "a stamped part carries SourceObjectId, SemanticGroup, ComponentType and PlacementGroup")
check(part.CFrame.Position.Y == SeoulPlan.Root.z + Z, "a part's z is above the street (world Root.z + z)")
local siteModel = built:FindFirstChild(M.Site)
local chunkNames = {}
for _, c in siteModel:GetChildren() do
	table.insert(chunkNames, c.Name)
end
local sep = SeoulNames.ChunkSeparator
check(
	table.concat(chunkNames, ",") == M.Site .. sep .. 1 .. "," .. M.Site .. sep .. 2,
	"two chunks past Root.chunk: " .. table.concat(chunkNames, ",")
)
check(tostring(siteModel:GetChildren()[1].ModelStreamingMode) == "Enum.ModelStreamingMode.Atomic", "chunks are Atomic")
check(
	tostring(SeoulParts.model(nil, M.Towers, true).ModelStreamingMode) == "Enum.ModelStreamingMode.Persistent",
	"a persistent model is Persistent"
)

-- every section's table non-empty: a stand-in module for each section but Roof, each recording its model when built
local S = SeoulNames.Modules
local BUT_ROOF = { S.Site, S.Stadium, S.Production, S.Towers, S.Below }
local EVERY = { S.Site, S.Stadium, S.Production, S.Towers, S.Below, S.Roof }
local everyPlan = stubPlan(LOW, LOW, LOW)
local order: { string } = {}
local function standIns(modules: { string })
	local out = {}
	for _, name in modules do
		out[name] = {
			build = function(parent)
				table.insert(order, parent.Name)
			end,
		}
	end
	return out
end
Mock.clearWarnings()
local noRoof = SeoulBuild.buildWith(Mock.new("Folder"), {
	plan = everyPlan,
	kit = kit,
	sections = standIns(BUT_ROOF),
})
local FIVE = { M.Site, M.Stadium, M.Production, M.Towers, M.Below }
check(
	table.concat(order, ",") == table.concat(FIVE, ","),
	"with SeoulRoof absent the five build in order: " .. table.concat(order, ",")
)
check(#noRoof:GetChildren() == #ORDER, "with SeoulRoof absent the root still holds the six section models")
local roofModel = noRoof:FindFirstChild(M.Roof)
check(roofModel ~= nil and #roofModel:GetChildren() == 0, "with SeoulRoof absent the Roof model is left empty")
check(
	#Mock.warnings == 1 and string.find(Mock.warnings[1], S.Roof, 1, true) ~= nil,
	"with SeoulRoof absent one warning names " .. S.Roof
)

-- Roof's module present and its table empty: it isn't run, and it warns
local emptyRoof = stubPlan(LOW, LOW, NONE)
table.clear(order)
Mock.clearWarnings()
SeoulBuild.buildWith(Mock.new("Folder"), { plan = emptyRoof, kit = kit, sections = standIns(EVERY) })
check(table.concat(order, ",") == table.concat(FIVE, ","), "with SeoulPlan.Roof empty SeoulRoof isn't run")
check(
	#Mock.warnings == 1 and string.find(Mock.warnings[1], "SeoulPlan." .. M.Roof, 1, true) ~= nil,
	"with SeoulPlan.Roof empty one warning names SeoulPlan." .. M.Roof
)

-- Roof's module present and its table non-empty: it builds last, after Towers and Below
table.clear(order)
Mock.clearWarnings()
SeoulBuild.buildWith(Mock.new("Folder"), { plan = everyPlan, kit = kit, sections = standIns(EVERY) })
check(table.concat(order, ",") == table.concat(ORDER, ","), "with every module present the six build in order")
check(#Mock.warnings == 0, "with every module present nothing warns")

-- the swap: a first root, a second (the first becomes the backup), a third refused while the backup stands
local backup = SeoulNames.Root .. SeoulNames.BackupSuffix
local first = SeoulBuild.swap(root)
check(first.Parent == Mock.workspace and first.Name == SeoulNames.Root, "a first swap puts the root in Workspace")
local second = SeoulBuild.swap(built)
local kept = Mock.ServerStorage:FindFirstChild(backup)
check(second.Parent == Mock.workspace and kept == first, "a second swap keeps the live root as " .. backup)
local firstStamp, secondStamp = SwapStamp.read(first), SwapStamp.read(second)
check(
	firstStamp ~= nil and secondStamp ~= nil and secondStamp ~= firstStamp,
	"each swapped root carries a new swap stamp, different from before"
)
local roots = 0
for _, c in Mock.workspace:GetChildren() do
	if c.Name == SeoulNames.Root then
		roots += 1
	end
end
check(roots == 1, "one root in Workspace after the swaps")
local refused = not pcall(
	SeoulBuild.swap,
	SeoulBuild.buildWith(Mock.new("Folder"), {
		plan = SeoulPlan,
		kit = kit,
		sections = {},
	})
)
check(refused, "a swap with the backup standing is refused")

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
