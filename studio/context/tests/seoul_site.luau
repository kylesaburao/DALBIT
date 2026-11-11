--!strict
-- Offline test of the Seoul 2100 site's constructor (brief 42): SeoulSite.build on seoul_mock with the real Kit, the
-- real SeoulRows and SeoulRowsRead, and the real StreetKit (over stand-ins for the house's Fitout and Hall, Context's
-- finishes and Roblox's Random, which the luau CLI lacks: StreetKit's and SeoulSite's sources get `local Random = ...`
-- on their first line, a comment, so their line numbers stay). It builds SeoulPlan.Site when the generated plan carries the site's
-- Pieces, else a small table of its own (one part row and a piece of every kind); then it checks every Pieces kind
-- resolves to a StreetKit constructor and builds parts, every chunk model holds at most Root.chunk parts, a piece
-- stands at plan.Root.z + its z, bad Pieces rows error naming SeoulSite before anything is built, and each kind's
-- locks (Kit.structural on every part but those that give light or are planting: the tree whole, the lamp's lens,
-- the planter's shrubs). Prints the parts per model kind and per piece kind, and how many are locked.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_site.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/StreetKit.luau studio/context/SeoulSite.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, streetSrc, siteSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and streetSrc and siteSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows, StreetKit and SeoulSite (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local DistrictPlan = require("../DistrictPlan")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local N = SeoulNames.Site
local R = SeoulNames.Rows
local K, C = R.Key, R.Columns

-- ---------------------------------------------------------------- stand-ins
local RandomStandIn = Mock.Random

-- the house's Build modules StreetKit calls: Fitout.planter puts a part and returns its soil's height; Hall isn't
-- called
local fitoutCalls = 0
local Fitout = {
	planter = function(m, _r: { number }, z: number, _finish): number
		fitoutCalls += 1
		local p = Mock.new("Part")
		p.Name = "PlanterBox"
		p.Anchored = true -- as Kit's boxes are, so Kit.structural takes it
		p.Parent = m
		return z + 1
	end,
}
local Hall = {}
local Context = {
	Finish = setmetatable({}, {
		__index = function()
			return { "Material", { R = 0, G = 0, B = 0 } }
		end,
	}),
}

local kit = Mock.seoulKit(kitSrc)
local walls = 0
kit.Walls = {
	park = function()
		walls += 1
	end,
	swing = function()
		walls += 1
	end,
}
local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local deps = { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan }
local SeoulRowsRead = Mock.load(readSrc, "SeoulRowsRead", deps)
local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulPlan = SeoulPlan,
})
-- StreetKit as it resolves in DalbitContext: BuildRoot names DalbitBuild's Kit and Build modules
local BuildRoot = { Kit = "Kit", Build = { Fitout = "Fitout", Hall = "Hall" } }
local StreetKit = Mock.load("local Random = require('Random'); " .. streetSrc, "StreetKit", {
	Random = RandomStandIn,
	BuildRoot = BuildRoot,
	Kit = kit.Kit,
	Fitout = Fitout,
	Hall = Hall,
	Context = Context,
	DistrictPlan = DistrictPlan,
})
local SeoulSite = Mock.load("local Random = require('Random'); " .. siteSrc, "SeoulSite", {
	Random = RandomStandIn,
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRows = SeoulRows,
	StreetKit = StreetKit,
	SeoulPlan = SeoulPlan,
})

-- ---------------------------------------------------------------- the table
-- a row of key from its fields by name (SeoulNames.Rows.Columns); a field left out is 0
local function row(cols: { [string]: number }, fields: { [string]: number }): { number }
	local width = 0
	for _, pos in cols do
		width = math.max(width, pos)
	end
	local out = table.create(width, 0)
	for name, v in fields do
		assert(cols[name] ~= nil, `seoul_site test: no column {name}`)
		out[cols[name]] = v
	end
	return out
end

local KINDS =
	{ N.Piece.Tree, N.Piece.Grate, N.Piece.Lamp, N.Piece.Bench, N.Piece.Bollard, N.Piece.Bin, N.Piece.Planter }
local PIECE_Z = 0.5 -- a stand-in piece's floor over the street
local SEED = 42

type Site = { [string]: any }
local function ownTable(): Site
	local strings = { "Plaza", R.Stream.Atomic, R.Shape.Box, R.Finish.Palette .. "Stone", R.Flag.Structural }
	local t: Site = {}
	t[K.Strings] = strings
	t[K.Models] = { row(C.Models, { name = 1, stream = 2 }) }
	t[K.Parts] = {
		row(C.Parts, {
			shape = 3,
			cx = SeoulPlan.Root.x,
			cy = SeoulPlan.Root.y,
			cz = -0.25,
			sx = 8,
			sy = 8,
			sz = 0.5,
			finish = 4,
			flags = 5,
			model = 1,
		}),
	}
	local pieces = {}
	for i in KINDS do
		local x = SeoulPlan.Root.x + 10 * i
		local fields = { kind = i, x = x, y = SeoulPlan.Root.y, z = PIECE_Z, yaw = 90, seed = SEED + i }
		table.insert(pieces, row(N.PieceColumns, fields))
	end
	t[N.Key.Pieces] = pieces
	t[N.Key.PieceKinds] = KINDS
	return t
end

local raw: unknown = SeoulPlan.Site
local generated = type(raw) == "table" and (raw :: { [string]: unknown })[N.Key.Pieces] ~= nil
local site: Site = if generated then raw :: Site else ownTable()
print(`building {if generated then "SeoulPlan.Site (generated)" else "the test's own table"}`)

-- ---------------------------------------------------------------- build
local plan = table.clone(SeoulPlan)
plan.Site = site
local model = Mock.new("Model")
local ok, err = pcall(SeoulSite.build, model, plan, kit)
check(ok, "SeoulSite.build runs" .. (if ok then "" else `: {err}`))

local function parts(inst): { any }
	local out = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local rowsParts = #site[K.Parts]
local piecesModels, rowModels, worst = 0, 0, 0
local pieceParts = 0
for _, c in model:GetChildren() do
	local n = #parts(c)
	worst = math.max(worst, n)
	if string.sub(c.Name, 1, #N.PiecesModel + 1) == N.PiecesModel .. SeoulNames.ChunkSeparator then
		piecesModels += 1
		pieceParts += n
	else
		rowModels += 1
	end
end
local total = #parts(model)
print(
	`parts: {total} ({total - pieceParts} from {rowsParts} part rows in {rowModels} models, {pieceParts} in pieces in {piecesModels} chunks)`
)
local function lockedOf(list: { any }): number
	local n = 0
	for _, p in list do
		if p.Locked == true then
			n += 1
		end
	end
	return n
end
local locked = lockedOf(parts(model))
print(`locks: {locked} of {total} parts locked, {total - locked} editable`)
check(total - pieceParts == rowsParts, "every part row built one part")
check(worst <= SeoulPlan.Root.chunk, `every chunk model holds at most Root.chunk parts (the most {worst})`)

-- every kind resolves and builds: each piece built alone through the same constructor
local kinds = site[N.Key.PieceKinds]
local byKind: { [string]: number } = {}
local seen: { [string]: boolean } = {}
for _, p in site[N.Key.Pieces] do
	seen[kinds[p[N.PieceColumns.kind]]] = true
end
-- one piece of kind built alone through SeoulSite.build: (built, the error, the model)
local function buildOne(kind: string): (boolean, any, any)
	local t: Site = {}
	t[N.Key.PieceKinds] = { kind }
	t[N.Key.Pieces] = {
		row(
			N.PieceColumns,
			{ kind = 1, x = SeoulPlan.Root.x, y = SeoulPlan.Root.y, z = PIECE_Z, yaw = 0, seed = SEED }
		),
	}
	local one = table.clone(SeoulPlan)
	one.Site = t
	local m = Mock.new("Model")
	local built, why = pcall(SeoulSite.build, m, one, kit)
	return built, why, m
end
for kind in seen do
	local built, why, m = buildOne(kind)
	byKind[kind] = #parts(m)
	check(
		built and byKind[kind] > 0,
		`the {kind} piece resolves and StreetKit builds it ({byKind[kind]} parts)` .. (if built then "" else `: {why}`)
	)
	if kind == N.Piece.Bollard then
		local low = math.huge
		for _, p in parts(m) do
			low = math.min(low, p.CFrame.Position.Y)
		end
		local h = DistrictPlan.GROUND.street.D.bollard.h
		local floor = SeoulPlan.Root.z + PIECE_Z
		check(
			low > floor and low < floor + h,
			`a piece stands at Root.z + z (the bollard's lowest centre {low - floor} over its floor)`
		)
	end
end
check(fitoutCalls > 0 or not seen[N.Piece.Planter], "the planter goes through Fitout.planter")

-- the locks (SeoulSite's header): catches a piece part left editable that neither gives light nor is planting, or a
-- light or planting part locked. Each kind's editable parts, counted apart from SeoulSite's rule: the tree's every
-- part, the lamp's parts carrying a light (its lens), the planter's shrubs (the street's count); none of the others.
local function lit(list: { any }): number
	local n = 0
	for _, p in list do
		for _, c in p:GetChildren() do
			if c:IsA("Light") then
				n += 1
				break
			end
		end
	end
	return n
end
local STREET = DistrictPlan.GROUND.street.D
for _, kind in KINDS do
	local built, why, m = buildOne(kind)
	local all = parts(m)
	local want = if kind == N.Piece.Tree
		then #all
		elseif kind == N.Piece.Lamp then lit(all)
		elseif kind == N.Piece.Planter then STREET.planter.shrubs
		else 0
	local open, marked = #all - lockedOf(all), 0
	for _, p in all do
		if p.Locked == true and p:GetAttribute(kit.Kit.STRUCTURAL) == true then
			marked += 1
		end
	end
	check(
		built and #all > 0 and open == want and marked == #all - open and (kind ~= N.Piece.Lamp or want == 1),
		`the {kind}'s locks: {open} of {#all} parts editable (want {want}), every locked one marked {kit.Kit.STRUCTURAL}`
			.. (if built then "" else `: {why}`)
	)
end

-- bad rows error naming SeoulSite, building nothing
local function bad(pieces: { { number } }, what: string)
	local t: Site = {}
	t[N.Key.PieceKinds] = KINDS
	t[N.Key.Pieces] = pieces
	local p = table.clone(SeoulPlan)
	p.Site = t
	local m = Mock.new("Model")
	local built, why = pcall(SeoulSite.build, m, p, kit)
	check(
		not built and string.find(tostring(why), "SeoulSite", 1, true) ~= nil and #m:GetChildren() == 0,
		`{what} errors naming SeoulSite and builds nothing`
	)
end
bad({ row(N.PieceColumns, { kind = #KINDS + 1, x = 0, y = 0 }) }, "a kind index past PieceKinds")
local short = row(N.PieceColumns, { kind = 1 })
table.remove(short)
bad({ short }, "a row missing a column")

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
