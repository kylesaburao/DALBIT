--!strict
-- Offline test of SeoulBuild.swap's mover (brief 47) on seoul_mock, with the real Kit and SeoulPlan. A meter wrapped
-- round the stand-in Instance's metatable counts every Parent write, the parts it carries and the parts and writes
-- between yields, reads the root count in Workspace at each one, and clears a Model's PrimaryPart when that part leaves
-- it. It checks: a deep tree gets one out-and-back per piece with no doubling per level; a just-over container moves
-- whole; flat, part-held and mixed over-limit containers are split with no write over the limit; between yields no more
-- than the limit, across both trees of a swap; one scan per tree, before any write; a tree identical after the swap, as
-- the live root and as the backup; a split Model keeps its PrimaryPart; each swapped root's new swap stamp (SwapStamp,
-- with a counter for its GUIDs), different from the one before; the refusals, each with nothing moved.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_swap.luau kit studio/context/SeoulParts.luau studio/context/SwapMover.luau studio/context/SeoulBuild.luau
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

local KIT = "Kit"
local Kit = Mock.kit(kitSrc)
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
local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SwapMover = Mock.load(moverSrc, "SwapMover", {})
local SeoulBuild = Mock.load(buildSrc, "SeoulBuild", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SwapMover = SwapMover,
	SeoulPlan = SeoulPlan,
	DalbitBuild = dalbitBuild,
	[KIT] = Kit,
	[STAMP] = swapStamp,
})

local LIMIT: number = SeoulPlan.Root.chunk + Kit.SeoulSwap.overCap
-- what the margin is there to fit: Gust's RoofSeat, over Root.chunk by this many parts (seoul_towers_roof_seat.py)
local ROOF_SEAT_OVER = 80
local ROOT = SeoulNames.Root
local BACKUP = ROOT .. SeoulNames.BackupSuffix
local PARENT, PRIMARY = "Parent", "PrimaryPart"
local MODEL, PART, FOLDER = "Model", "Part", "Folder"

-- ---------------------------------------------------------------- the meter
local meta: any = getmetatable(Mock.new(FOLDER))
local setProp = meta.__newindex
local descendants = meta.GetDescendants

type Meter = {
	writes: number, -- every Parent write
	liveWrites: number, -- those into or out of the DataModel
	maxParts: number, -- the most parts one write carried
	maxStretchParts: number, -- the most parts between two yields, live writes only
	maxStretchWrites: number, -- the most live writes between two yields
	maxRoots: number, -- the most roots Workspace held at any write
	perInst: { [any]: number }, -- Parent writes per instance
	scans: number, -- GetDescendants calls by the mover
	scansAfterWrite: number, -- those after its first write
	waitsBeforeWrite: number?, -- yields before its first write
	waitsAtStart: number,
	waitsAtLast: number,
	stretchParts: number,
	stretchWrites: number,
}

local meter: Meter? = nil

local function partsIn(inst: any): number
	local n = if inst:IsA("BasePart") then 1 else 0
	for _, d in descendants(inst) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function rootsInWorkspace(): number
	local n = 0
	for _, c in Mock.workspace:GetChildren() do
		if c.Name == ROOT then
			n += 1
		end
	end
	return n
end

local function record(m: Meter, inst: any, parent: any)
	local parts = partsIn(inst)
	m.writes += 1
	m.perInst[inst] = (m.perInst[inst] or 0) + 1
	m.maxParts = math.max(m.maxParts, parts)
	if m.waitsBeforeWrite == nil then
		m.waitsBeforeWrite = Mock.waits - m.waitsAtStart
	end
	local live = inst:IsDescendantOf(Mock.game) or (parent ~= nil and parent:IsDescendantOf(Mock.game))
	if not live then
		return
	end
	m.liveWrites += 1
	if Mock.waits ~= m.waitsAtLast then
		m.waitsAtLast = Mock.waits
		m.stretchParts, m.stretchWrites = 0, 0
	end
	m.stretchParts += parts
	m.stretchWrites += 1
	m.maxStretchParts = math.max(m.maxStretchParts, m.stretchParts)
	m.maxStretchWrites = math.max(m.maxStretchWrites, m.stretchWrites)
end

-- Roblox clears a Model's PrimaryPart when the part leaves the Model; the stand-in doesn't, so the meter does.
local function clearPrimary(inst: any)
	local holder = inst.Parent
	if holder ~= nil and holder[PRIMARY] == inst then
		holder[PRIMARY] = nil
	end
end

meta.__newindex = function(t: any, k: any, v: any)
	if k == PARENT then
		clearPrimary(t)
		if meter ~= nil then
			record(meter, t, v)
		end
	end
	setProp(t, k, v)
	if k == PARENT and meter ~= nil then
		meter.maxRoots = math.max(meter.maxRoots, rootsInWorkspace())
	end
end

meta.GetDescendants = function(self: any)
	if meter ~= nil then
		meter.scans += 1
		if meter.writes > 0 then
			meter.scansAfterWrite += 1
		end
	end
	return descendants(self)
end

-- Runs fn under a new meter and returns the meter.
local function metered(fn: () -> ()): Meter
	local m: Meter = {
		writes = 0,
		liveWrites = 0,
		maxParts = 0,
		maxStretchParts = 0,
		maxStretchWrites = 0,
		maxRoots = 0,
		perInst = {},
		scans = 0,
		scansAfterWrite = 0,
		waitsBeforeWrite = nil,
		waitsAtStart = Mock.waits,
		waitsAtLast = Mock.waits,
		stretchParts = 0,
		stretchWrites = 0,
	}
	meter = m
	fn()
	meter = nil
	return m
end

local function mostPerInst(m: Meter): number
	local most = 0
	for _, n in m.perInst do
		most = math.max(most, n)
	end
	return most
end

-- ---------------------------------------------------------------- fixtures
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

-- One signature for a tree: class and name, children sorted, so order doesn't count and repeats do.
local function signature(inst: any, name: string?): string
	local kids = {}
	for _, c in inst:GetChildren() do
		table.insert(kids, signature(c))
	end
	table.sort(kids)
	local shown = if name ~= nil then name else inst.Name
	return `{inst.ClassName}:{shown}[{table.concat(kids, ",")}]`
end

local function clearPlace()
	for _, holder in { Mock.workspace, Mock.ServerStorage } do
		for _, c in holder:GetChildren() do
			c.Parent = nil
		end
	end
end

-- Depth levels, each over the limit: a model, a loose part and a small chunk, then the next level; the last holds two
-- chunks of half the limit and a loose part.
local DEPTH = 10
local SMALL = 10
local function deepTree(): (any, any)
	local top = Mock.new(MODEL)
	local at = top
	for level = 1, DEPTH do
		make(PART, "loose", at)
		fill(make(MODEL, "small", at), SMALL)
		at = make(MODEL, `level{level}`, at)
	end
	local half = math.ceil(LIMIT / 2)
	fill(make(MODEL, "a", at), half)
	fill(make(MODEL, "b", at), half)
	return top, make(PART, "deepest", at)
end

-- ---------------------------------------------------------------- a deep tree
do
	local top, deepest = deepTree()
	local want = signature(top, ROOT)
	local m = metered(function()
		SeoulBuild.swap(top)
	end)
	print(`deep tree: built in {m.writes} writes, {m.liveWrites} live, {Mock.waits - m.waitsAtStart} yields`)
	check(mostPerInst(m) == 2, `built deep tree: at most one out and one back per piece ({mostPerInst(m)})`)
	check(m.perInst[deepest] == 2, "built deep tree: the deepest leaf is written twice, not per level")
	check(m.maxParts <= LIMIT, `built deep tree: no write over the limit ({m.maxParts})`)
	check(m.maxStretchParts <= LIMIT, `built deep tree: no stretch over the limit ({m.maxStretchParts})`)
	check(m.scans == 1 and m.scansAfterWrite == 0, `built deep tree: one scan, before the first write ({m.scans})`)
	check(signature(top) == want and top.Parent == Mock.workspace, "built deep tree: the same tree, live in Workspace")
	local firstStamp = SwapStamp.read(top)
	check(firstStamp ~= nil, "built deep tree: the swapped root carries a swap stamp")

	local second, secondDeepest = deepTree()
	local wantBackup = signature(top, BACKUP)
	local n = metered(function()
		SeoulBuild.swap(second)
	end)
	print(`deep tree: live out and new in, {n.writes} writes, {n.liveWrites} live`)
	check(mostPerInst(n) == 2, `live deep tree: at most one out and one back per piece ({mostPerInst(n)})`)
	check(n.perInst[deepest] == 2 and n.perInst[secondDeepest] == 2, "live deep tree: each deepest leaf written twice")
	check(n.maxParts <= LIMIT and n.maxStretchParts <= LIMIT, "live deep tree: no write or stretch over the limit")
	check(n.scans == 2 and n.scansAfterWrite == 0, `one scan per tree, before any write ({n.scans})`)
	check(n.maxRoots <= 1, "the swap never holds two roots in Workspace")
	local kept = Mock.ServerStorage:FindFirstChild(BACKUP)
	check(kept == top and signature(kept) == wantBackup, "the live root is the backup, the same tree")
	check(rootsInWorkspace() == 1 and second.Parent == Mock.workspace, "one root in Workspace after the swap")
	local secondStamp = SwapStamp.read(second)
	check(
		secondStamp ~= nil and secondStamp ~= firstStamp,
		"the swapped root carries a new stamp, different from before"
	)
	clearPlace()
end

-- ---------------------------------------------------------------- a just-over container
do
	check(Kit.SeoulSwap.overCap >= ROOF_SEAT_OVER, "the margin fits RoofSeat's overshoot")
	local top = Mock.new(MODEL)
	local seat = fill(make(MODEL, "RoofSeat", top), LIMIT - SMALL)
	local inner = fill(make(MODEL, "inner", seat), SMALL)
	local other = fill(make(MODEL, "other", top), SMALL)
	local m = metered(function()
		SeoulBuild.swap(top)
	end)
	check(m.perInst[seat] == 2, "a container at the limit, holding a container, moves whole")
	check(m.perInst[inner] == nil and m.perInst[seat:GetChildren()[1]] == nil, "its children aren't written")
	check(m.maxParts == LIMIT, `its write carries the limit ({m.maxParts})`)
	check(m.perInst[other] == 2, "its sibling moves whole")
	clearPlace()

	local whole = fill(Mock.new(MODEL), LIMIT)
	local w = metered(function()
		SeoulBuild.swap(whole)
	end)
	check(w.writes == 1, `a root at the limit is one write ({w.writes})`)
	clearPlace()
end

-- ---------------------------------------------------------------- flat over-limit containers
do
	local PARTS = 3 * LIMIT + SMALL
	local top = fill(Mock.new(MODEL), PARTS)
	local want = signature(top, ROOT)
	local m = metered(function()
		SeoulBuild.swap(top)
	end)
	print(`flat tree: {PARTS} parts in {m.writes} writes, {m.liveWrites} live`)
	check(m.maxParts <= 1, `a flat root over the limit moves part by part ({m.maxParts})`)
	check(m.maxStretchParts <= LIMIT, `flat root: no stretch over the limit ({m.maxStretchParts})`)
	check(signature(top) == want, "flat root: the same tree")
	check((m.waitsBeforeWrite :: number) >= 2, "the scan yields over a large tree")
	clearPlace()

	local justOver = Mock.new(MODEL)
	local flat = fill(make(MODEL, "flat", justOver), LIMIT + 1)
	local j = metered(function()
		SeoulBuild.swap(justOver)
	end)
	check(j.maxParts == 1, `one part over the limit is split ({j.maxParts})`)
	check(#flat:GetChildren() == LIMIT + 1, "and its parts all come back")
	clearPlace()

	-- parts held by a part: no Model or Folder in the tree, and the same limit
	local holder = Mock.new(MODEL)
	local plate = fill(make(PART, "plate", holder), LIMIT + 1)
	local h = metered(function()
		SeoulBuild.swap(holder)
	end)
	check(h.maxParts == 1 and h.perInst[plate] == 2, `a part holding parts over the limit is split ({h.maxParts})`)
	check(plate.Parent == holder and #plate:GetChildren() == LIMIT + 1, "and it holds them again")
	clearPlace()

	-- loose parts, whole chunks and empty folders together: writes that carry nothing still count towards a yield
	local mixed = Mock.new(MODEL)
	fill(mixed, LIMIT)
	local chunk = fill(make(MODEL, "chunk", mixed), LIMIT)
	for i = 1, 2 * LIMIT do
		make(FOLDER, `empty{i}`, mixed)
	end
	local x = metered(function()
		SeoulBuild.swap(mixed)
	end)
	check(x.perInst[chunk] == 2 and x.maxParts == LIMIT, "a chunk under a split root moves whole")
	check(x.maxStretchParts <= LIMIT, `mixed: no stretch over the limit in parts ({x.maxStretchParts})`)
	check(x.maxStretchWrites <= LIMIT, `mixed: no stretch over the limit in writes ({x.maxStretchWrites})`)
	clearPlace()
end

-- ---------------------------------------------------------------- pacing: across both trees, and by parts
do
	local first = fill(Mock.new(MODEL), LIMIT)
	SeoulBuild.swap(first)
	local second = fill(Mock.new(MODEL), LIMIT)
	local m = metered(function()
		SeoulBuild.swap(second)
	end)
	check(m.writes == 2 and m.maxStretchParts == LIMIT, `the old root's write and the new one's yield between them`)
	clearPlace()

	local chunks = Mock.new(MODEL)
	for i = 1, SMALL do
		fill(make(MODEL, `chunk{i}`, chunks), 2 * SMALL)
	end
	fill(make(MODEL, "big", chunks), LIMIT)
	local c = metered(function()
		SeoulBuild.swap(chunks)
	end)
	local paced = Mock.waits - c.waitsAtStart - (c.waitsBeforeWrite :: number)
	check(
		paced <= 2,
		`small writes share a stretch instead of a yield each ({paced} yields, {c.liveWrites} live writes)`
	)
	clearPlace()
end

-- ---------------------------------------------------------------- PrimaryPart
do
	local top = fill(Mock.new(MODEL), LIMIT + 1)
	local primary = top:GetChildren()[1]
	top[PRIMARY] = primary
	SeoulBuild.swap(top)
	check(top[PRIMARY] == primary, "a split Model keeps its PrimaryPart")
	clearPlace()
end

-- ---------------------------------------------------------------- refusals
do
	local inPlace = make(MODEL, "elsewhere", Mock.workspace)
	check(not pcall(SeoulBuild.swap, inPlace), "a built root already in the DataModel is refused")
	check(inPlace.Parent == Mock.workspace, "and it stays where it was")
	clearPlace()

	local a, b = make(MODEL, ROOT, Mock.workspace), make(MODEL, ROOT, Mock.workspace)
	local built = fill(Mock.new(MODEL), SMALL)
	check(not pcall(SeoulBuild.swap, built), "two roots in Workspace are refused")
	check(a.Parent == Mock.workspace and b.Parent == Mock.workspace and built.Parent == nil, "and nothing moved")
	clearPlace()

	local liveRoot = make(MODEL, ROOT, Mock.workspace)
	local standing = make(MODEL, BACKUP, Mock.ServerStorage)
	check(not pcall(SeoulBuild.swap, built), "a backup already standing is refused")
	check(
		liveRoot.Parent == Mock.workspace and liveRoot.Name == ROOT and standing.Parent == Mock.ServerStorage,
		"and the live root stays, named as it was"
	)
	check(built.Parent == nil, "and the build stays out")
	clearPlace()
end

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
