--!strict
-- Offline test of SeoulFingerprint (brief 47 step 3) on seoul_mock with the real Snapshot.
-- - Fixtures: a tag, Locked, an attribute, Light.Enabled, an attachment move, a name change, a moved part, an unknown class
--   (changed even against itself), an unreadable property, a value of an unknown type, a loose part under a descended
--   container, repeated sibling names with one twin differing, sibling order swapped (equal), a chunk crossing the cap, a
--   descended container's own line, the swap stamp (read by no print), the fields of every class FIELDS names, real
--   values of each constructor-set class and property group (unions, spawns, sign frames, modules, sign text, emitters,
--   beams, prompts, a part's pivot), references, the yield pace.
-- - A ring row (SeoulRows' union of a cylinder less its bore) built twice: equal, its union counted as one part.
-- - Real sections: the six built twice from this tree by the real constructors (seoul_patch_real.luau), the real Walls
--   included: equal, 0 unknown classes and 0 cross-chunk references, printing each section's counts and the classes seen.
-- - The partial-rebuilds report's claim, by running it: Snapshot.rows(BelowSection, true) errors on a name with "/" and
--   Snapshot.rows(seoulRoot, true) doesn't.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_fingerprint.luau kit studio/build/Snapshot.luau studio/context/SeoulTree.luau studio/context/SeoulFingerprint.luau studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulTowersFacade.luau studio/context/SeoulTowers.luau studio/context/SeoulStadium.luau studio/context/SeoulRoof.luau studio/context/Context.luau studio/context/SeoulBelow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/context/StreetKit.luau studio/context/SeoulSite.luau studio/build/Build/Walls.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
local kitSrc, snapshotSrc, treeSrc, fingerprintSrc, partsSrc, readSrc, rowsSrc, showSrc, facadeSrc, towersSrc, stadiumSrc, roofSrc, contextSrc, belowSrc, productionSrc, soundSrc, streetSrc, siteSrc, wallsSrc =
	...
assert(wallsSrc, "run through luau_bundle.py with the sources in the header")
local Mock = require("./seoul_mock")
local Real = require("./seoul_patch_real")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local DistrictPlan = require("../DistrictPlan")
local VenueNames = require("../../club/client/VenueNames")
local BuildNames = require("../../build/BuildNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local Snapshot = Mock.load(snapshotSrc, "Snapshot", {})
local SeoulTree = Mock.load(treeSrc, "SeoulTree", {})
-- the real swap stamp module: the fingerprint reads only its attribute's name
local SwapStamp = require("../../build/SwapStamp")
local STAMP = "SwapStamp"
local dalbitBuild = Mock.new("Folder")
dalbitBuild[STAMP] = STAMP
local SeoulFingerprint = Mock.load(
	fingerprintSrc,
	"SeoulFingerprint",
	{ SeoulTree = SeoulTree, DalbitBuild = dalbitBuild, [STAMP] = SwapStamp }
)
local Reason = SeoulFingerprint.Reason

-- a fixture's cap: its section holds more, each of its chunks fewer
local CAP = 4
local DEPS = { Snapshot = Snapshot, cap = CAP }

local SECTION, CHUNK_A, CHUNK_B = "Section", "Chunk A", "Chunk B"
local PART, MODEL, FOLDER, LIGHT, ATTACHMENT = "Part", "Model", "Folder", "PointLight", "Attachment"
local TWIN = "Twin"
-- the slash Snapshot.rows refuses in a name on a row key
local SLASH = "/"

local function value(src: string): any
	return Mock.load("return " .. src, "value", {})
end

local function new(class: string, name: string, parent: any): any
	local d = Mock.new(class)
	d.Name = name
	d.Parent = parent
	return d
end

local function part(name: string, x: number, parent: any): any
	local p = new(PART, name, parent)
	p.Position = value(`Vector3.new({x}, 0, 0)`)
	return p
end

-- a section over the cap holding two chunks of three parts each; chunk A's first part holds a light and an attachment
local function fixture(): any
	local section = new(MODEL, SECTION, nil)
	local a, b = new(MODEL, CHUNK_A, section), new(MODEL, CHUNK_B, section)
	for i = 1, 3 do
		part("A" .. i, i, a)
		part("B" .. i, 10 + i, b)
	end
	local first = a:FindFirstChild("A1")
	new(LIGHT, LIGHT, first).Enabled = true
	new(ATTACHMENT, ATTACHMENT, first)
	return section
end

local function compared(live: any, kit: any, deps: any?): any
	local d = deps or DEPS
	return SeoulFingerprint.compare(SeoulFingerprint.take(live, d), SeoulFingerprint.take(kit, d))
end

local function path(...: string): string
	local out = SECTION
	for _, name in { ... } do
		out = SeoulTree.child(out, name)
	end
	return out
end

-- the fixture edited on its kit side lists exactly chunk A, with the reason
local function changesChunkA(what: string, edit: (any) -> ())
	local kit = fixture()
	edit(kit)
	local c = compared(fixture(), kit)
	check(
		not c.equal
			and #c.changed == 1
			and c.changed[1].path == path(CHUNK_A)
			and c.changed[1].reason == Reason.Content
			and #c.onlyLive == 0
			and #c.onlyKit == 0
			and #c.unknownClasses == 0,
		what
	)
end

local function firstOf(section: any): any
	return section:FindFirstChild(CHUNK_A):FindFirstChild("A1")
end

-- ---------------------------------------------------------------- what Snapshot can't see
do
	local c = compared(fixture(), fixture())
	check(c.equal and #c.changed == 0 and c.total.live == 2 and c.total.kit == 2, "two builds of a fixture are equal")
end
changesChunkA("a tag", function(s)
	firstOf(s):AddTag("Tag")
end)
changesChunkA("Locked", function(s)
	firstOf(s).Locked = true
end)
changesChunkA("an attribute", function(s)
	firstOf(s):SetAttribute("Attribute", 1)
end)
do
	local x, y = fixture(), fixture()
	firstOf(x):SetAttribute("Attribute", 1)
	firstOf(y):SetAttribute("Attribute", "1")
	check(#compared(x, y).changed == 1, "an attribute's type counts")
end
changesChunkA("Light.Enabled", function(s)
	firstOf(s):FindFirstChild(LIGHT).Enabled = false
end)
changesChunkA("an attachment's move", function(s)
	firstOf(s):FindFirstChild(ATTACHMENT).Position = value("Vector3.new(1, 2, 3)")
end)
changesChunkA("a part's name", function(s)
	firstOf(s).Name = "Renamed"
end)
changesChunkA("a part's move", function(s)
	firstOf(s).Position = value("Vector3.new(1.01, 0, 0)")
end)
do
	local kit = fixture()
	local moved = kit:FindFirstChild(CHUNK_A):FindFirstChild("A2")
	moved.Parent = kit:FindFirstChild(CHUNK_B)
	local c = compared(fixture(), kit)
	check(
		#c.changed == 2 and c.changed[1].path == path(CHUNK_A) and c.changed[2].path == path(CHUNK_B),
		"a part moved between chunks changes both"
	)
	check(c.changed[1].partsLive == 3 and c.changed[1].partsKit == 2, "a changed unit's part counts on each side")
end
do
	local kit = fixture()
	kit:FindFirstChild(CHUNK_A).Name = "Chunk C"
	local c = compared(fixture(), kit)
	check(
		#c.changed == 0
			and #c.onlyLive == 1
			and c.onlyLive[1].path == path(CHUNK_A)
			and c.onlyLive[1].parts == 3
			and #c.onlyKit == 1
			and c.onlyKit[1].path == path("Chunk C")
			and not c.equal,
		"a chunk's new name is one on each side"
	)
end
do
	local x, y = fixture(), fixture()
	local kids = x:GetChildren()
	x:FindFirstChild(CHUNK_A).Parent = nil
	kids[1].Parent = x
	check(compared(x, y).equal, "sibling order doesn't count")
end

-- ---------------------------------------------------------------- gaps fail towards swapping
local UNKNOWN = "MeshPart"
do
	local function withUnknown(): any
		local s = fixture()
		new(UNKNOWN, "Mesh", firstOf(s))
		return s
	end
	local c = compared(withUnknown(), withUnknown())
	check(
		not c.equal and #c.changed == 1 and c.changed[1].path == path(CHUNK_A) and c.changed[1].reason == Reason.Unknown,
		"an unknown class changes its chunk even against itself"
	)
	check(#c.unknownClasses == 1 and c.unknownClasses[1] == UNKNOWN, "and the result names it")
	local both = compared(withUnknown(), fixture())
	check(#both.changed == 1 and both.unknownClasses[1] == UNKNOWN, "an unknown class on one side only is named too")
end
do
	-- a script or module whose Source can't be read at this capability
	local function closedScript(class: string): any
		local s = fixture()
		local script_ = Mock.new(class)
		local closed = setmetatable({}, {
			__index = function(_, k)
				if k == "Source" then
					error("the current thread cannot read Source")
				end
				local v = script_[k]
				if type(v) == "function" then
					return function(_self, ...)
						return v(script_, ...)
					end
				end
				return v
			end,
		})
		table.insert(assert(rawget(s:FindFirstChild(CHUNK_B), "_c")), closed)
		return s
	end
	for _, class in { "Script", "ModuleScript" } do
		local c = compared(closedScript(class), closedScript(class))
		check(
			not c.equal and c.changed[1].path == path(CHUNK_B) and c.changed[1].reason == Reason.Unknown,
			`an unreadable {class} Source changes its chunk`
		)
		check(c.unknownClasses[1] == class .. ".Source", "and the result names it")
	end
end
do
	local function odd(): any
		local s = fixture()
		firstOf(s):SetAttribute("Odd", {})
		return s
	end
	local c = compared(odd(), odd())
	check(
		not c.equal and c.changed[1].reason == Reason.Unknown and c.unknownClasses[1] == "Part.Odd",
		"a value of an unknown type changes its chunk and is named"
	)
end

-- ---------------------------------------------------------------- the partition
do
	local function withLoose(x: number): any
		local s = fixture()
		part("Loose", x, s)
		return s
	end
	local c = compared(withLoose(50), withLoose(60))
	check(
		#c.changed == 1 and c.changed[1].path == path("Loose") and c.changed[1].loose and c.changed[1].parent == SECTION,
		"a loose part under a descended container is its own unit"
	)
	check(c.total.live == 3, "and counts as a unit")
end
do
	local function twins(x: number): any
		local s = fixture()
		for i = 1, 3 do
			part(TWIN, 100 + i, new(MODEL, TWIN, s))
		end
		part(TWIN, x, s:GetChildren()[3])
		return s
	end
	check(compared(twins(200), twins(200)).equal, "equal twins pair by hash")
	local c = compared(twins(200), twins(300))
	check(#c.changed == 1 and c.changed[1].path == path(TWIN), "one twin differing lists it once")
	check(#c.onlyLive == 0 and #c.onlyKit == 0, "and leaves no twin unmatched")
	local extra = twins(200)
	part(TWIN, 400, new(MODEL, TWIN, extra))
	local e = compared(twins(200), extra)
	check(#e.changed == 0 and #e.onlyKit == 1 and e.onlyKit[1].path == path(TWIN), "a surplus twin is on one side only")
end
do
	-- chunk A crosses the cap: on the kit side it holds more and a nested model
	local function grown(): any
		local s = fixture()
		local a = s:FindFirstChild(CHUNK_A)
		local inner = new(MODEL, "Inner", a)
		for i = 1, 3 do
			part("Grown" .. i, 30 + i, inner)
		end
		return s
	end
	local outerHoldsModel = fixture()
	new(MODEL, "Inner", outerHoldsModel:FindFirstChild(CHUNK_A))
	local c = compared(outerHoldsModel, grown())
	check(
		#c.changed == 1 and c.changed[1].path == path(CHUNK_A, "Inner") and c.changed[1].partsKit == 3,
		"a chunk over the cap on one side descends when both hold containers"
	)
	local flat = compared(fixture(), grown())
	check(
		#flat.changed == 1 and flat.changed[1].path == path(CHUNK_A) and flat.changed[1].partsKit == 6,
		"and stays whole when one side holds none"
	)
end
do
	local kit = fixture()
	kit:SetAttribute("Attribute", 1)
	local c = compared(fixture(), kit)
	check(
		#c.changed == 1 and c.changed[1].path == SECTION and c.changed[1].reason == Reason.OwnLine,
		"a descended container's own line makes it a changed unit"
	)
	local stamped = fixture()
	SwapStamp.writeToken(stamped, "token")
	SwapStamp.writeToken(firstOf(stamped), "token")
	check(compared(stamped, fixture()).equal, "no print reads the swap stamp, on the section or below it")
end

-- ---------------------------------------------------------------- every class's fields count
do
	local misses = {}
	for class, set in SeoulFingerprint.Fields do
		for _, list in { set.values, set.guarded } do
			for _, field in list do
				local x, y = fixture(), fixture()
				new(class, "Probe", firstOf(x))[field] = 2
				new(class, "Probe", firstOf(y))[field] = 3
				local c = compared(x, y)
				if #c.changed ~= 1 or #c.unknownClasses > 0 then
					table.insert(misses, class .. "." .. field)
				end
			end
		end
	end
	table.sort(misses)
	check(#misses == 0, "every field FIELDS names changes its chunk " .. table.concat(misses, " "))
end
-- each constructor-set class and property group, with two real values that differ
local CONSTRUCTOR_SET: { { string } } = {
	{ "UnionOperation", "TopSurface", "Enum.SurfaceType.Smooth", "Enum.SurfaceType.Studs" },
	{ "UnionOperation", "AudioCanCollide", "true", "false" },
	{ "UnionOperation", "PivotOffset", "CFrame.new(1, 2, 3)", "CFrame.new(3, 2, 1)" },
	{ "UnionOperation", "UsePartColor", "true", "false" },
	{ "UnionOperation", "Locked", "true", "false" },
	{ "SpawnLocation", "Duration", "0", "5" },
	{ "SpawnLocation", "CanQuery", "true", "false" },
	{ "SpawnLocation", "PivotOffset", "CFrame.new(1, 2, 3)", "CFrame.new(3, 2, 1)" },
	{ "Frame", "Size", "UDim2.new(1, 0, 1, 0)", "UDim2.new(0.5, 0, 1, 0)" },
	{ "Frame", "Position", "UDim2.new(0, 4, 0, 4)", "UDim2.new(0, 8, 0, 4)" },
	{ "Frame", "BackgroundTransparency", "1", "0" },
	{ "ModuleScript", "Source", '"return 1"', '"return 2"' },
	{ "TextLabel", "TextSize", "14", "28" },
	{ "TextLabel", "LineHeight", "1", "1.2" },
	{ "TextLabel", "TextXAlignment", "Enum.TextXAlignment.Left", "Enum.TextXAlignment.Right" },
	{ "TextLabel", "Rotation", "0", "90" },
	{ "ParticleEmitter", "EmissionDirection", "Enum.NormalId.Top", "Enum.NormalId.Right" },
	{ "Beam", "Brightness", "1", "2" },
	{ "Beam", "Texture", '"rbxassetid://1"', '"rbxassetid://2"' },
	{ "Beam", "TextureMode", "Enum.TextureMode.Stretch", "Enum.TextureMode.Wrap" },
	{ "Beam", "TextureLength", "1", "2" },
	{ "ProximityPrompt", "ObjectText", '"A"', '"B"' },
	{ "ProximityPrompt", "MaxActivationDistance", "10", "20" },
	{ "Part", "PivotOffset", "CFrame.new(1, 2, 3)", "CFrame.new(3, 2, 1)" },
	{ "WedgePart", "PivotOffset", "CFrame.Angles(0, 0, 0)", "CFrame.Angles(0, 1, 0)" },
	{ "Seat", "PivotOffset", "CFrame.new(1, 2, 3)", "CFrame.new(3, 2, 1)" },
}
do
	local function probed(class: string, field: string, src: string): any
		local s = fixture()
		new(class, "Probe", firstOf(s))[field] = value(src)
		return s
	end
	for _, t in CONSTRUCTOR_SET do
		local class, field = t[1], t[2]
		local same = compared(probed(class, field, t[3]), probed(class, field, t[3]))
		local differs = compared(probed(class, field, t[3]), probed(class, field, t[4]))
		check(same.equal and #same.unknownClasses == 0, `{class}.{field}: the same value is equal`)
		check(
			#differs.changed == 1 and differs.changed[1].reason == Reason.Content and #differs.unknownClasses == 0,
			`{class}.{field}: a different value changes its chunk`
		)
	end
	local parts = SeoulFingerprint.take(probed("UnionOperation", "Name", '"Cut"'), DEPS).parts
	check(
		parts == SeoulFingerprint.take(probed("SpawnLocation", "Name", '"Spawn"'), DEPS).parts,
		"a union and a spawn count alike"
	)
	check(parts == SeoulFingerprint.take(probed("Part", "Name", '"Plain"'), DEPS).parts, "and both count as parts")
end
-- a ring row built twice by SeoulRows: the two prints are equal and the ring's union counts as one part
do
	local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
	local deps = { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan }
	local SeoulRowsRead = Mock.load(readSrc, "SeoulRowsRead", deps)
	local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
		SeoulNames = SeoulNames,
		SeoulParts = SeoulParts,
		SeoulRowsRead = SeoulRowsRead,
		SeoulPlan = SeoulPlan,
	})
	local R = SeoulNames.Rows
	local PC, BC = R.Columns.Parts, R.Columns.RingBores
	local ringRow = table.create(PC.model, 0)
	ringRow[PC.shape], ringRow[PC.finish], ringRow[PC.flags] = 1, 2, R.NoString
	ringRow[PC.sx], ringRow[PC.sy], ringRow[PC.sz] = 0.2, 4, 4
	local bore = table.create(BC.inner, 0)
	bore[BC.part], bore[BC.inner] = 1, 3
	local function ringed(): any
		local section = new(MODEL, SECTION, nil)
		local tables: { [string]: unknown } = {
			[R.Key.Parts] = { table.clone(ringRow) },
			[R.Key.RingBores] = { table.clone(bore) },
			[R.Key.Strings] = { R.Shape.Ring, R.Finish.Palette .. "Brass" },
		}
		SeoulRows.build(section, tables, SeoulPlan, Mock.seoulKit(kitSrc))
		return section
	end
	local x, y = ringed(), ringed()
	local c = compared(x, y)
	check(c.equal and #c.unknownClasses == 0, "a ring row built twice is equal")
	check(SeoulFingerprint.take(x, DEPS).parts == 1, "and its union counts as one part")
end
-- each Roblox type's values, two that differ
local TYPED = {
	{ "Vector3.new(1, 2, 3)", "Vector3.new(3, 2, 1)" },
	{ "Vector2.new(1, 2)", "Vector2.new(2, 1)" },
	{ "CFrame.new(1, 2, 3)", "CFrame.new(3, 2, 1)" },
	{ "CFrame.Angles(0, 0, 0)", "CFrame.Angles(0, 1, 0)" },
	{ "Color3.new(1, 0, 0)", "Color3.new(0, 1, 0)" },
	{ "UDim2.new(1, 0, 1, 0)", "UDim2.new(0, 1, 0, 1)" },
	{ "Rect.new(1, 2, 3, 4)", "Rect.new(1, 2, 3, 5)" },
	{ "NumberRange.new(1, 2)", "NumberRange.new(2, 3)" },
	{ "NumberSequence.new(0.5)", "NumberSequence.new(0.25)" },
	{ "ColorSequence.new(Color3.new(1, 0, 0))", "ColorSequence.new(Color3.new(0, 1, 0))" },
	{ 'Font.new("a", Enum.FontWeight.Bold)', 'Font.new("b", Enum.FontWeight.Bold)' },
	{ "Enum.Some.One", "Enum.Some.Other" },
}
for _, t in TYPED do
	local x, y, z = fixture(), fixture(), fixture()
	firstOf(x):SetAttribute("Typed", value(t[1]))
	firstOf(y):SetAttribute("Typed", value(t[1]))
	firstOf(z):SetAttribute("Typed", value(t[2]))
	check(compared(x, y).equal and #compared(x, z).changed == 1, `{t[1]} encodes by its value`)
end
do
	local x, y = fixture(), fixture()
	firstOf(x):SetAttribute("Typed", 0.1)
	firstOf(y):SetAttribute("Typed", 0.1 + 1e-5)
	check(compared(x, y).equal, "a number rounds as Snapshot's")
	local n, m = fixture(), fixture()
	firstOf(n):SetAttribute("Typed", value("Vector3.new(-0, 0, 0)"))
	firstOf(m):SetAttribute("Typed", value("Vector3.new(0, 0, 0)"))
	check(compared(n, m).equal, "-0 reads as 0")
end

-- ---------------------------------------------------------------- references
do
	local function beamed(crossing: boolean): any
		local s = fixture()
		local holder = firstOf(s)
		local a0 = holder:FindFirstChild(ATTACHMENT)
		local far = if crossing then s:FindFirstChild(CHUNK_B):FindFirstChild("B1") else holder
		local a1 = new(ATTACHMENT, "Far", far)
		local beam = new("Beam", "Beam", holder)
		beam.Attachment0, beam.Attachment1 = a0, a1
		return s
	end
	check(#compared(beamed(false), beamed(false)).crossReferences == 0, "a beam inside its chunk crosses nothing")
	local c = compared(beamed(true), beamed(true))
	check(#c.crossReferences == 2, "a beam across two chunks is listed, on each side")
	check(
		c.crossReferences[1].field == "Attachment1"
			and c.crossReferences[1].from == path(CHUNK_A, "A1", "Beam")
			and c.crossReferences[1].to == path(CHUNK_B, "B1", "Far"),
		"naming its field and both ends"
	)
	check(c.equal, "and two equal builds stay equal")
	local outside = fixture()
	local ref = new("ObjectValue", "Ref", firstOf(outside))
	ref.Value = new(FOLDER, "Elsewhere", nil)
	local o = compared(outside, fixture())
	check(#o.crossReferences == 1 and o.crossReferences[1].to == "Elsewhere", "a target outside the section is listed")
	-- a reference's target twin counts, not just its path
	local function twinRef(x: number): any
		local s = fixture()
		local chunk = s:FindFirstChild(CHUNK_A)
		part(TWIN, 70, chunk)
		local target = part(TWIN, x, chunk)
		local r = new("ObjectValue", "Ref", chunk)
		r.Value = target
		return s
	end
	check(compared(twinRef(80), twinRef(80)).equal, "a reference to a twin matches itself")
	check(#compared(twinRef(80), twinRef(90)).changed == 1, "a reference to another twin differs")
	local nested = fixture()
	local place = new(ATTACHMENT, "Place", firstOf(nested))
	local list = new(FOLDER, "Seats", place)
	new("ObjectValue", "Seat", list).Value = firstOf(nested)
	check(#compared(nested, nested).crossReferences == 0, "a folder inside a part's attachment stays in its unit")
end

-- ---------------------------------------------------------------- the pace
do
	local big = new(MODEL, SECTION, nil)
	local n = SeoulFingerprint.YIELD_EVERY * 2
	for i = 1, n do
		new(FOLDER, "F" .. i, big)
	end
	local waits = Mock.waits
	local print_ = SeoulFingerprint.take(big, DEPS)
	check(Mock.waits == waits + 2, "one task.wait per YIELD_EVERY instances")
	check(print_.instances == n + 1 and print_.parts == 0, "a print counts its instances and parts")
end
do
	local bad = { Snapshot = Snapshot, cap = CAP + 1 }
	local x, y = SeoulFingerprint.take(fixture(), DEPS), SeoulFingerprint.take(fixture(), bad)
	check(not pcall(SeoulFingerprint.compare, x, y), "prints of different caps are refused")
end

-- ---------------------------------------------------------------- the real sections
local build = Real.builder(Mock, {
	SeoulNames = SeoulNames,
	SeoulPlan = SeoulPlan,
	VenueNames = VenueNames,
	BuildNames = BuildNames,
	DistrictPlan = DistrictPlan,
}, {
	kit = kitSrc,
	parts = partsSrc,
	read = readSrc,
	rows = rowsSrc,
	show = showSrc,
	facade = facadeSrc,
	towers = towersSrc,
	stadium = stadiumSrc,
	roof = roofSrc,
	context = contextSrc,
	below = belowSrc,
	production = productionSrc,
	sound = soundSrc,
	street = streetSrc,
	site = siteSrc,
	walls = wallsSrc,
})
local REAL_DEPS = { Snapshot = Snapshot, cap = SeoulPlan.Root.chunk }
local P = SeoulNames.Plan
local SECTIONS = { P.Site, P.Stadium, P.Production, P.Towers, P.Below, P.Roof }

local classesSeen: { [string]: number } = {}
local function noteClasses(root: any)
	for _, d in root:GetDescendants() do
		classesSeen[d.ClassName] = (classesSeen[d.ClassName] or 0) + 1
	end
end

for _, section in SECTIONS do
	local first = build(section)
	noteClasses(first)
	local a = SeoulFingerprint.take(first, REAL_DEPS)
	local b = SeoulFingerprint.take(build(section), REAL_DEPS)
	local c = SeoulFingerprint.compare(a, b)
	print(
		`{section}: {a.instances} instances, {a.parts} parts, {c.total.live} units, {#c.changed} changed, {#c.unknownClasses} unknown, {#c.crossReferences} cross`
	)
	for _, name in c.unknownClasses do
		print(`{section}: unknown {name}`)
	end
	for i = 1, math.min(#c.crossReferences, 5) do
		local r = c.crossReferences[i]
		print(`{section}: cross {r.side} {r.from} {r.field} {r.to}`)
	end
	check(c.equal, `{section}: two builds are equal`)
	check(#c.unknownClasses == 0, `{section}: no unknown class`)
	check(#c.crossReferences == 0, `{section}: no cross-chunk reference`)
end

local seen = {}
for class, n in classesSeen do
	table.insert(seen, `{class} {n}`)
end
table.sort(seen)
print("classes built: " .. table.concat(seen, ", "))

-- ---------------------------------------------------------------- the report's claim about Snapshot.rows
do
	local below = build(P.Below)
	local hasSlash = false
	for _, c in below:GetChildren() do
		hasSlash = hasSlash or string.find(c.Name, SLASH, 1, true) ~= nil
	end
	check(hasSlash, "Below has a top-level name with a slash")
	local ok = pcall(Snapshot.rows, below, true)
	check(not ok, "Snapshot.rows(BelowSection, true) errors on it")
	local root = new(MODEL, SeoulNames.Root, nil)
	below.Parent = root
	check((pcall(Snapshot.rows, root, true)), "Snapshot.rows(seoulRoot, true) doesn't")
end

print(if failures > 0 then `DONE {failures} failures` else "DONE ALL PASS")
if failures > 0 then
	error(`seoul_fingerprint: {failures} failures`)
end
