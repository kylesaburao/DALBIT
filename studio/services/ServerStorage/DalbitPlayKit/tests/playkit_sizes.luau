--!strict
-- Offline tests for the PlayKit's source-size scan (ServerStorage.DalbitPlayKit.PlayKitSizesScan; brief 70 item 2, tool
-- 8). They catch: the hash not FNV-1a 32-bit (the published vectors, a multi-byte name); a digest line not
-- `<folder> TAB <count> TAB <hash>` sorted by folder with the folder's rows sorted, or a script with no parent not under
-- ""; the folder rows not filtered by the parent's full name, not sorted, or without the `# n rows` line (an empty
-- result is `# 0 rows` and its requested scope); and the walk of a mock tree: a root that is itself a script, two scripts of one
-- name in one folder, a script parented to a script, non-script instances skipped, a missing root and a bad roots or
-- folders list erroring. The same text against the msizes snippets is tools/rs/msizes/tests/digest.rs. Test data only.
-- Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Scan = require("../PlayKitSizesScan")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function same(got: any, want: any)
	if got ~= want then
		error("got " .. tostring(got) .. ", want " .. tostring(want), 2)
	end
end
local function fails(fn: () -> (), part: string)
	local ok, err = pcall(fn :: () -> any)
	if ok then
		error("expected an error containing " .. part, 2)
	end
	if not string.find(tostring(err), part, 1, true) then
		error("error " .. tostring(err) .. " lacks " .. part, 2)
	end
end

local F, L = Scan.NAMES.Field, Scan.NAMES.Line

local function entry(full: string, class: string, size: number): Scan.Entry
	local dot = string.find(full, "%.[^.]*$")
	local folder = if dot ~= nil then string.sub(full, 1, dot - 1) else ""
	local name = if dot ~= nil then string.sub(full, dot + 1) else full
	return { fullName = full, folder = folder, name = name, class = class, size = size }
end

test("the hash is FNV-1a 32-bit", function()
	same(Scan.fnv1a(""), 0x811c9dc5)
	same(Scan.fnv1a("a"), 0xe40c292c)
	same(Scan.fnv1a("foobar"), 0xbf9cf968)
	-- 0xc3 0xa9, the high bytes of an accented letter
	same(string.format("%08x", Scan.fnv1a("\xc3\xa9")), string.format("%08x", Scan.fnv1a("\u{e9}")))
end)

test("digest: one sorted line per folder, rows sorted inside it", function()
	local text = Scan.digestOf({
		entry("A.B.Y", "ModuleScript", 2),
		entry("A.B.X", "ModuleScript", 1),
		entry("A.C", "Script", 3),
		entry("Lone", "Script", 4),
	})
	local rows = "X" .. F .. "ModuleScript" .. F .. "1" .. L .. "Y" .. F .. "ModuleScript" .. F .. "2"
	local want = {
		"" .. F .. "1" .. F .. string.format("%08x", Scan.fnv1a("Lone" .. F .. "Script" .. F .. "4")),
		"A" .. F .. "1" .. F .. string.format("%08x", Scan.fnv1a("C" .. F .. "Script" .. F .. "3")),
		"A.B" .. F .. "2" .. F .. string.format("%08x", Scan.fnv1a(rows)),
	}
	same(text, table.concat(want, L))
	same(Scan.digestOf({}), "")
end)

test("rows: only the named folders, sorted, with the count line", function()
	local entries = {
		entry("A.B.Y", "ModuleScript", 2),
		entry("A.B.X", "ModuleScript", 1),
		entry("A.C.Z", "Script", 3),
	}
	same(
		Scan.rowsOf(entries, { "A.B" }),
		"# 2 rows\n#folders\tA.B"
			.. L
			.. "A.B.X"
			.. F
			.. "ModuleScript"
			.. F
			.. "1"
			.. L
			.. "A.B.Y"
			.. F
			.. "ModuleScript"
			.. F
			.. "2"
	)
	same(Scan.rowsOf(entries, { "Nope" }), "# 0 rows\n#folders\tNope" .. L)
	same(select(2, string.gsub(Scan.rowsOf(entries, { "A.B", "A.C" }), L, "")), 4)
end)

-- a tree of plain tables standing for the place: an instance has Name, Parent, ClassName, kids and, for a script, Source
type Node = any
local function node(name: string, parent: Node?, class: string, source: string?): Node
	local n: Node = { Name = name, Parent = parent, ClassName = class, kids = {}, Source = source }
	if parent ~= nil then
		table.insert(parent.kids, n)
	end
	function n:IsA(c: string)
		return c == Scan.NAMES.Container and self.Source ~= nil
	end
	function n:GetFullName()
		if self.Parent == nil then
			return self.Name
		end
		if self.Parent.Parent == nil then
			return self.Parent.Name .. "." .. self.Name
		end
		return self.Parent:GetFullName() .. "." .. self.Name
	end
	function n:FindFirstChild(key: string)
		for _, kid in self.kids do
			if kid.Name == key then
				return kid
			end
		end
		return nil
	end
	function n:GetDescendants()
		local out = {}
		for _, kid in self.kids do
			table.insert(out, kid)
			for _, deeper in kid:GetDescendants() do
				table.insert(out, deeper)
			end
		end
		return out
	end
	return n
end

local function place(): DataModel
	local services: { [string]: Node } = {}
	local data: Node = {
		GetService = function(_, name: string)
			services[name] = services[name] or node(name, nil, "Folder", nil)
			return services[name]
		end,
	}
	local storage = data:GetService("ServerStorage")
	local food = node("Food", storage, "Folder", nil)
	node("Eat", food, "ModuleScript", string.rep("x", 300))
	node("Twin", food, "ModuleScript", string.rep("x", 10))
	node("Twin", food, "Script", string.rep("x", 20))
	local parentScript = node("Boss", food, "ModuleScript", string.rep("x", 5))
	node("Kid", parentScript, "ModuleScript", string.rep("x", 6))
	node("Plain", food, "Part", nil)
	local workspace = data:GetService("Workspace")
	node("README", workspace, "Script", string.rep("x", 7000))
	node("Other", workspace, "Script", string.rep("x", 1))
	return data :: any
end

test("the walk: roots, a root that is a script, twins, a script's script child", function()
	local data = place()
	local text = Scan.digest(data, { "ServerStorage", "Workspace.README" })
	local want = Scan.digestOf({
		entry("ServerStorage.Food.Eat", "ModuleScript", 300),
		entry("ServerStorage.Food.Twin", "ModuleScript", 10),
		entry("ServerStorage.Food.Twin", "Script", 20),
		entry("ServerStorage.Food.Boss", "ModuleScript", 5),
		entry("ServerStorage.Food.Boss.Kid", "ModuleScript", 6),
		entry("Workspace.README", "Script", 7000),
	})
	same(text, want)
	-- the script Boss is the parent of Kid: Kid's folder is the script's full name
	same(select(2, string.gsub(text, "ServerStorage.Food.Boss" .. F .. "1" .. F, "")), 1)
	same(select(2, string.gsub(text, "\n", "")), 2)
end)

test("the folder rows come from the walk and skip other roots' scripts", function()
	local data = place()
	local text = Scan.folders(data, { "ServerStorage", "Workspace.README" }, { "ServerStorage.Food", "Workspace" })
	same(select(1, string.match(text, "^# (%d+) rows")), "5")
	same(string.find(text, "Workspace.Other", 1, true), nil)
	same(string.find(text, "Plain", 1, true), nil)
end)

test("a missing root and a bad list error", function()
	local data = place()
	fails(function()
		Scan.digest(data, { "ServerStorage.Nope" })
	end, "no root ServerStorage.Nope")
	fails(function()
		Scan.digest(data, {})
	end, "roots must be a non-empty list")
	fails(function()
		Scan.folders(data, { "ServerStorage" }, {})
	end, "folders must be a non-empty list")
	fails(function()
		Scan.digest(data, { "" })
	end, "non-empty strings")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
