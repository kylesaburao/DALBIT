--!strict
-- Offline test of Build5o's seoul kind (brief 42) on seoul_mock: Build5o.seoul builds the Seoul root through SeoulBuild
-- and returns its counts, its root holding the six section models in order (SeoulNames.Models, Roof last);
-- Build5o.swap("seoul", ...) takes the folder or the root model and hands it to SeoulBuild.swap
-- (the second swap keeps the first root as the backup); Build5o.status reads "no job" before a spawn; spawn and swap
-- refuse a kind Build5o.Kinds doesn't name. SeoulBuild runs with the real SeoulPlan and Kit and no section modules
-- (SeoulBuild.deps needs Studio, so the stand-in's build is buildWith with no sections).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_build5o.luau kit studio/context/SeoulParts.luau studio/context/SeoulBuild.luau studio/context/Build5o.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, buildSrc, b5oSrc = ...
assert(kitSrc and partsSrc and buildSrc and b5oSrc, "pass Kit, SeoulParts, SeoulBuild and Build5o as sources (header)")
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local SkyGardenPlan = require("../SkyGardenPlan")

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
local dalbitBuild = Mock.new("Folder")
dalbitBuild[KIT] = KIT
local SeoulBuild = Mock.load(buildSrc, "SeoulBuild", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulPlan = SeoulPlan,
	DalbitBuild = dalbitBuild,
	[KIT] = seoulKit.Kit,
})
-- SeoulBuild with build bound to the offline deps; swap is the real one
local seoulBuild = {
	build = function(folder)
		return SeoulBuild.buildWith(folder, { plan = SeoulPlan, kit = seoulKit, sections = {} })
	end,
	swap = SeoulBuild.swap,
}
local Build5o = Mock.load(b5oSrc, "Build5o", {
	BuildRoot = { [KIT] = KIT },
	[KIT] = seoulKit.Kit,
	SkyGardenPlan = SkyGardenPlan,
	SeoulNames = SeoulNames,
	SeoulBuild = seoulBuild,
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

-- a second build, swapped with the root model: the first becomes the backup
local second = Mock.new("Folder")
Build5o.seoul(second)
local secondRoot = second:FindFirstChild(ROOT)
Build5o.swap(SEOUL, secondRoot)
local backup = ROOT .. SeoulNames.BackupSuffix
check(secondRoot.Parent == Mock.workspace, "a swap with the root model puts it in Workspace")
check(Mock.ServerStorage:FindFirstChild(backup) == first, "the live root is kept as ServerStorage." .. backup)
local roots = 0
for _, c in Mock.workspace:GetChildren() do
	if c.Name == ROOT then
		roots += 1
	end
end
check(roots == 1, "one root in Workspace after the swaps")
check(not pcall(Build5o.swap, SEOUL, Mock.new("Folder")), "a swap with no root in what was built is refused")

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
