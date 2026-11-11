--!strict
-- Offline test for DisplaySpare (ServerScriptService.DalbitProfile.DisplaySpare) on fake instances. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau
-- It prints one line per test and ends with the totals; it errors when a test fails. The names are the test's own.
local DisplaySpare = require("../DisplaySpare")

local names = {
	ItemAttribute = "I",
	Spare = {
		Top = "T",
		Link = "L",
		Pad = "P",
		Step = "S",
		SavedTransparency = "ST",
		SavedCanQuery = "SQ",
		HiddenTransparency = 1,
	},
}
local spare = DisplaySpare.new(names)

type Fake = any

local function node(class: string, name: string, parent: Fake?): Fake
	local n: Fake = { ClassName = class, Name = name, Parent = parent, attrs = {}, kids = {} }
	function n:GetAttribute(k: string)
		return self.attrs[k]
	end
	function n:SetAttribute(k: string, v: any)
		self.attrs[k] = v
	end
	function n:GetChildren()
		return self.kids
	end
	function n:FindFirstChild(k: string)
		for _, c in self.kids do
			if c.Name == k then
				return c
			end
		end
		return nil
	end
	function n:IsA(c: string)
		return self.ClassName == c or (c == "BasePart" and self.ClassName == "Part")
	end
	function n:GetFullName()
		return self.Name
	end
	if parent ~= nil then
		table.insert(parent.kids, n)
	end
	return n
end

local function part(name: string, transparency: number, canQuery: boolean): Fake
	local p = node("Part", name, nil)
	p.Transparency, p.CanQuery = transparency, canQuery
	return p
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): any
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

test("an empty riser hides plate and block, a fill restores their own values", function()
	local block, top = part("B", 0.25, true), part(names.Spare.Top, 0.5, false)
	local link = node("ObjectValue", names.Spare.Link, top)
	link.Value = block
	local a = node("Attachment", "A", top)
	spare.apply(a, false)
	spare.apply(a, false)
	assert(block.Transparency == 1 and not block.CanQuery and top.Transparency == 1)
	spare.apply(a, true)
	spare.apply(a, true)
	assert(block.Transparency == 0.25 and block.CanQuery)
	assert(top.Transparency == 0.5 and not top.CanQuery)
	assert(next(top.attrs) == nil and next(block.attrs) == nil)
end)

test("a pad hides only when every anchor on it is empty", function()
	local pad = part(names.Spare.Pad, 0.1, true)
	local a, b = node("Attachment", "A", pad), node("Attachment", "B", pad)
	b.attrs[names.ItemAttribute] = "x"
	spare.apply(a, false)
	assert(pad.Transparency == 0.1)
	b.attrs[names.ItemAttribute] = nil
	spare.apply(a, false)
	assert(pad.Transparency == 1 and not pad.CanQuery)
	spare.apply(a, true)
	assert(pad.Transparency == 0.1 and pad.CanQuery)
end)

test("a part with another name is left alone", function()
	local other = part("Other", 0.3, true)
	spare.apply(node("Attachment", "A", other), false)
	assert(other.Transparency == 0.3)
end)

print(string.format("%d passed, %d failed", passed, #failed))
assert(#failed == 0, "failed: " .. table.concat(failed, ", "))
