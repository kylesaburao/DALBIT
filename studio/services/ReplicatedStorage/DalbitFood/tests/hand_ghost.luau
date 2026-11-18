-- Offline test of the placement ghost's make-up (ReplicatedStorage/DalbitFood/HandGhost.luau): the ghost of a held food
-- never carries its utensil. A platter strip lifted by hand is a strip on chopsticks under the character, with no
-- Tool, and its ghost on the grill must not show the chopsticks lying across the grate beside the meat.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand_ghost.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The attribute and part
-- names are the test's own; the instances are stand-ins with the methods HandGhost reads.
local HandGhost = require("../HandGhost")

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

local MARK = "TestUtensil"

-- a stand-in part or model: its class, attributes and children; Clone copies the subtree, Destroy takes it off its parent
local Node = {}
Node.__index = Node
local function node(class: string, name: string, attrs: { [string]: any }?, children: { any }?)
	local n = setmetatable({ class = class, name = name, attrs = attrs or {}, children = {}, parent = nil }, Node)
	for _, c in children or {} do
		c.parent = n
		table.insert(n.children, c)
	end
	return n
end
function Node:IsA(class: string): boolean
	return self.class == class
end
function Node:GetAttribute(name: string): any
	return self.attrs[name]
end
function Node:GetDescendants(): { any }
	local out = {}
	for _, c in self.children do
		table.insert(out, c)
		for _, d in c:GetDescendants() do
			table.insert(out, d)
		end
	end
	return out
end
function Node:Clone()
	local kids = {}
	for _, c in self.children do
		table.insert(kids, c:Clone())
	end
	local attrs = {}
	for k, v in self.attrs do
		attrs[k] = v
	end
	return node(self.class, self.name, attrs, kids)
end
function Node:Destroy()
	local p = self.parent
	if p ~= nil then
		for i, c in p.children do
			if c == self then
				table.remove(p.children, i)
				break
			end
		end
	end
	self.parent = nil
end
local function names(model): { string }
	local out = {}
	for _, d in model:GetDescendants() do
		table.insert(out, d.name)
	end
	table.sort(out)
	return out
end

-- a morsel on chopsticks, as EatHeldModel.utensilModel builds it: two marked sticks and an unmarked morsel
local function strip()
	return node("Model", "Held", nil, {
		node("BasePart", "Stick", { [MARK] = true }),
		node("BasePart", "Stick", { [MARK] = true }),
		node("BasePart", "Morsel"),
	})
end

test("a strip on chopsticks has a utensil, so its ghost is made without it", function()
	eq(HandGhost.hasUtensil(strip(), MARK), true, "chopsticks marked")
end)

test("the ghost of a strip on chopsticks is the morsel alone: no chopsticks lie across the grate", function()
	local ghost = HandGhost.without(strip(), MARK)
	local left = names(ghost)
	eq(#left, 1, "parts left")
	eq(left[1], "Morsel", "the part left")
end)

test("making the ghost leaves the held model whole", function()
	local held = strip()
	HandGhost.without(held, MARK)
	eq(#held:GetDescendants(), 3, "the hand's own model keeps its chopsticks")
end)

test("a cosmetic pair's sticks and band are all left out of a spoonful's ghost", function()
	local held = node("Model", "Held", nil, {
		node("BasePart", "Stick", { [MARK] = true }),
		node("BasePart", "Band", { [MARK] = true }),
		node("BasePart", "Broth"),
	})
	local left = names(HandGhost.without(held, MARK))
	eq(#left, 1, "parts left")
	eq(left[1], "Broth", "the part left")
end)

test("a whole item carries no utensil: nothing to leave out", function()
	local glass = node("Model", "Held", nil, { node("BasePart", "Glass"), node("BasePart", "Liquid") })
	eq(HandGhost.hasUtensil(glass, MARK), false, "a glass")
end)

test("only a part counts: a marked non-part is no utensil, and nested parts are found", function()
	local nested = node("Model", "Held", nil, {
		node("Model", "Inner", nil, { node("BasePart", "Chopstick", { [MARK] = true }) }),
		node("Folder", "Tag", { [MARK] = true }),
	})
	eq(HandGhost.hasUtensil(nested, MARK), true, "a nested stick")
	local left = names(HandGhost.without(nested, MARK))
	eq(#left, 2, "the model and the folder stay, the stick goes")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
