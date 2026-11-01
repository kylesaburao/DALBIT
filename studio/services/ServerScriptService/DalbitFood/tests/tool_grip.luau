-- Offline tests for a carried Tool's copy going back into a hand (brief 37: EatHeldModel's toolLook, toolModel and
-- gripModel, ServerScriptService/DalbitFood/EatHeldModel.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/tool_grip.luau studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau
-- EatHeldModel's source is passed in and loaded on stand-ins for Instance, CFrame, Vector3 and typeof (the CLI has
-- none), as studio/club/tests/djgear.luau loads Club. Every stand-in Instance is one record behind any number of
-- wrappers: each read of an Instance (a child, a parent, a part) hands out a new wrapper, as Roblox does once the old
-- wrapper has been collected. So a copy fetched again from its Tool (tool:FindFirstChild) is a new wrapper, and the
-- copy's grip offset has to live on the copy itself, not in a Luau table keyed by its wrapper. The collection itself
-- can't happen offline (a test's stand-ins are plain tables, held for as long as the test holds them); the new wrapper
-- per read is what it leaves behind, and that is what these tests drive. The values are the tests' own (not Kit's).
-- Exits with an error when a test fails.
local ehmSrc = ...
assert(ehmSrc ~= nil, "pass EatHeldModel.luau's source (see the header)")

local EatNames = require("../EatNames")
local PART = EatNames.PART

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- stand-ins
-- CFrame: a translation only (the grip offsets under test have no rotation)
local CF = {}
CF.__index = CF
CF.__eq = function(a, b)
	return math.abs(a.x - b.x) < 1e-9 and math.abs(a.y - b.y) < 1e-9 and math.abs(a.z - b.z) < 1e-9
end
CF.__mul = function(a, b)
	return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, CF)
end
CF.__tostring = function(a)
	return string.format("CFrame(%g, %g, %g)", a.x, a.y, a.z)
end
function CF:ToObjectSpace(other)
	return setmetatable({ x = other.x - self.x, y = other.y - self.y, z = other.z - self.z }, CF)
end
local CFrame = {
	new = function(x, y, z)
		return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, CF)
	end,
}
CFrame.identity = CFrame.new(0, 0, 0)
local Vector3 = {
	new = function(x, y, z)
		return { X = x, Y = y, Z = z }
	end,
}

-- an Instance: one record, a new wrapper at every read
local REC = {} -- the wrapper's key to its record
local wrap
local function unwrap(v)
	if type(v) == "table" and rawget(v, REC) ~= nil then
		return rawget(v, REC)
	end
	return v
end
local function isRecord(v)
	return type(v) == "table" and v.isRecord == true
end
local methods = {}
function methods.FindFirstChild(self, name)
	for _, c in unwrap(self).children do
		if c.Name == name then
			return wrap(c)
		end
	end
	return nil
end
function methods.GetDescendants(self)
	local out = {}
	local function walk(r)
		for _, c in r.children do
			table.insert(out, wrap(c))
			walk(c)
		end
	end
	walk(unwrap(self))
	return out
end
function methods.IsA(self, class)
	local r = unwrap(self)
	return r.ClassName == class or (class == "BasePart" and r.ClassName == "Part")
end
function methods.GetAttribute(self, name)
	return unwrap(self).attrs[name]
end
function methods.SetAttribute(self, name, value)
	unwrap(self).attrs[name] = value
end
function methods.GetPivot(self)
	local r = unwrap(self)
	if r.ClassName == "Model" then
		local primary = r.PrimaryPart or r.children[1]
		return if r.pivot ~= nil then r.pivot else primary.CFrame
	end
	return r.CFrame
end
function methods.PivotTo(self, cf)
	unwrap(self).pivot = cf
end
function methods.GetExtentsSize(self)
	return Vector3.new(1, unwrap(self).height or 1, 1)
end
function methods.Destroy(self)
	wrap(unwrap(self)).Parent = nil
end
local Meta = {}
Meta.__index = function(self, k)
	if methods[k] ~= nil then
		return methods[k]
	end
	local v = rawget(self, REC)[k]
	return if isRecord(v) then wrap(v) else v
end
Meta.__newindex = function(self, k, v)
	local r = rawget(self, REC)
	v = unwrap(v)
	if k == "Parent" then
		local old = r.Parent
		if old ~= nil then
			local i = table.find(old.children, r)
			if i ~= nil then
				table.remove(old.children, i)
			end
		end
		if v ~= nil then
			table.insert(v.children, r)
		end
	end
	r[k] = v
end
Meta.__eq = function(a, b)
	return rawget(a, REC) == rawget(b, REC)
end
wrap = function(r)
	return setmetatable({ [REC] = r }, Meta)
end
local function record(class, name)
	return { isRecord = true, ClassName = class, Name = name or class, attrs = {}, children = {} }
end
local Instance = {
	new = function(class)
		return wrap(record(class))
	end,
}
local function typeof(v)
	if type(v) == "table" and rawget(v, REC) ~= nil then
		return "Instance"
	elseif getmetatable(v) == CF then
		return "CFrame"
	end
	return type(v)
end
local warnings = {}
local function warnStub(message)
	table.insert(warnings, message)
end

-- ---------------------------------------------------------------- EatHeldModel, loaded on the stand-ins
local function load()
	local env = setmetatable({
		require = function(path)
			assert(path == "./EatNames", "tool_grip: no shim for require(" .. tostring(path) .. ")")
			return EatNames
		end,
		CFrame = CFrame,
		Vector3 = Vector3,
		Instance = Instance,
		typeof = typeof,
		warn = warnStub,
	}, { __index = _G })
	local f = assert(loadstring(ehmSrc, "EatHeldModel"))
	setfenv(f, env)
	return f()
end
local EatHeldModel = load()

local V = {
	GripPart = "RightHand",
	GripPartR6 = "Right Arm",
	GripDown = 0.25,
	GripOut = 0.5,
	HeldName = "Held",
	Piece = "Piece",
	Chopsticks = { L = 1, W = 0.1, Gap = 0.2, Finish = { "Wood", "Brown" } },
	Morsel = { W = 0.2, H = 0.1, L = 0.3 },
}
local A = { Held = "Held", TableKey = "TableKey", ItemId = "ItemId", Fill = "Fill", Recipe = "Recipe", Food = "Food" }
local KIT = {
	Food = {
		Tools = { UtensilAttribute = "TestUtensil", GripAttribute = "TestGrip" },
		Hand = { Tools = { Spoon = { L = 1.2, W = 0.15, Gap = 0, Finish = { "Metal", "Grey" } } } },
	},
}
local NONE = table.freeze({}) -- TableItems.NONE: the attribute cleared
local function newWorld()
	local world = {}
	world.kindOf = function()
		return "Other"
	end
	EatHeldModel.install(world, {
		V = V,
		A = A,
		Kit = KIT,
		FoodModels = {},
		Grill = {},
		TableDetail = {},
		TableItems = {
			NONE = NONE,
			set = function(entry, attrs)
				for k, v in attrs do
					entry:SetAttribute(k, if v == NONE then nil else v)
				end
			end,
		},
	})
	return world
end

-- a character with its hand at `at`
local function character(at)
	local char = Instance.new("Model")
	local hand = Instance.new("Part")
	hand.Name = V.GripPart
	hand.CFrame = at
	hand.Parent = char
	return char
end
-- a drink's look built elsewhere: a glass and its liquid, `height` tall
local function drinkLook(height)
	local model = Instance.new("Model")
	model.height = height
	for _, spec in { { "Glass", 1, height, 1 }, { PART.Liquid, 0.8, height * 0.5, 0.8 } } do
		local p = Instance.new("Part")
		p.Name = spec[1]
		p.Size = Vector3.new(spec[2], spec[3], spec[4])
		p.CFrame = CFrame.new(1, 2, 3)
		p.Parent = model
	end
	return model
end
-- a Tool holding the copy, as ToolWorld dresses it; its copy read again as ToolWorld.grip reads it
local function toolWith(copy)
	local tool = Instance.new("Tool")
	copy.Name = V.HeldName
	copy.Parent = tool
	return tool
end
local function grips(primary)
	local n = 0
	for _, c in unwrap(primary).children do
		if c.Name == PART.HeldGrip then
			n += 1
		end
	end
	return n
end

-- ---------------------------------------------------------------- tests
test("the stand-in hands out a new wrapper at each read (as a collected Roblox wrapper does)", function()
	local tool = toolWith(drinkLook(2))
	local a, b = tool:FindFirstChild(V.HeldName), tool:FindFirstChild(V.HeldName)
	eq(rawequal(a, b), false, "two reads are two wrappers")
	eq(a == b, true, "of one Instance")
	local weak = setmetatable({}, { __mode = "k" })
	weak[a] = true
	eq(weak[b], nil, "a table keyed by one wrapper misses the other")
end)

test("a drink's look (toolLook) goes back into a hand from its Tool, read as a new wrapper", function()
	local world = newWorld()
	local copy = world.toolLook(drinkLook(2))
	assert(copy ~= nil, "toolLook made a copy")
	local tool = toolWith(copy)
	local hand = CFrame.new(10, 5, 0)
	local char, entry = character(hand), Instance.new("Folder")
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripModel(char, entry, again), true, "gripped")
	local at = CFrame.new(0, -2 * V.GripDown, -V.GripOut)
	eq(again:GetPivot(), hand * at, "at the hand, its grip offset from toolLook")
	local weld = again.PrimaryPart:FindFirstChild(PART.HeldGrip)
	assert(weld ~= nil, "welded to the hand")
	eq(weld.Part0, char:FindFirstChild(V.GripPart), "to the character's hand")
	eq(entry:GetAttribute(A.Held), true, "the entry held")
end)

test("a food's copy on its utensil (toolModel) goes back into a hand from its Tool", function()
	local world = newWorld()
	local entry = Instance.new("Folder")
	local copy = world.toolModel(entry, "Spoon")
	assert(copy ~= nil, "toolModel made a copy")
	local tool = toolWith(copy)
	local hand = CFrame.new(0, 3, 4)
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripModel(character(hand), entry, again), true, "gripped")
	eq(again:GetPivot(), hand * CFrame.new(0, 0, -V.GripOut), "the utensil's foot at the hand")
end)

test("stowed and taken out again on a new character (a respawn), one grip weld at a time", function()
	local world = newWorld()
	local tool = toolWith(world.toolLook(drinkLook(1)))
	local entry = Instance.new("Folder")
	entry.Parent = Instance.new("Folder") -- the owner's carried folder
	local first = character(CFrame.new(0, 0, 0))
	eq(world.gripModel(first, entry, tool:FindFirstChild(V.HeldName)), true, "first hand")
	world.letGo(first, entry)
	eq(entry:GetAttribute(A.Held), nil, "let go")
	local primary = tool:FindFirstChild(V.HeldName).PrimaryPart
	eq(grips(primary), 0, "off the hand while stowed")
	local second = character(CFrame.new(5, 0, 0))
	eq(world.gripModel(second, entry, tool:FindFirstChild(V.HeldName)), true, "the new character's hand")
	eq(grips(primary), 1, "one grip weld")
	eq(tool:FindFirstChild(V.HeldName):GetPivot(), CFrame.new(5, -V.GripDown, -V.GripOut), "at the new hand")
end)

test("a copy no toolLook or toolModel made has no grip offset: refused and warned", function()
	local world = newWorld()
	local model = drinkLook(1)
	model.PrimaryPart = model:FindFirstChild("Glass")
	local before = #warnings
	eq(world.gripModel(character(CFrame.identity), Instance.new("Folder"), model), false, "refused")
	eq(#warnings, before + 1, "warned")
	assert(string.find(warnings[#warnings], KIT.Food.Tools.GripAttribute, 1, true) ~= nil, "names the attribute")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_grip: " .. table.concat(failed, "; "))
end
