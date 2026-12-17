--!strict
-- The PlayKit's source-size scan (brief 70 item 2, tool 8): the place side of `msizes` (tools/rs/README.md "msizes"),
-- with the data model passed in so the offline test drives it with a mock tree. Its output is byte for byte what the
-- snippets `msizes snippet <disk.tsv> --digest` and `--folder` print for the same place (tools/rs/msizes/src/snippet.rs
-- defines the walk, the hash and the line format; tools/rs/msizes/tests/digest.rs diffs the two outputs on a mock tree).
-- Pure apart from the Roblox types: no service is read here.
--   Scan.digest(dataModel, roots) -> string            one line per folder, sorted by folder: `<folder> TAB <script
--                                  count> TAB <hash>`, the folder a script's parent's full name, the hash FNV-1a 32-bit
--                                  as 8 lower-case hex digits over the folder's sorted `<name> TAB <class> TAB <size>`
--                                  rows joined by LF (size is #Source)
--   Scan.folders(dataModel, roots, folders) -> string  `# <n> rows`, then `#folders TAB <names>` and the rows `<full name> TAB <class> TAB <size>`
--                                  sorted, LF-joined, of the scripts whose parent's full name is in folders
--   Scan.fnv1a(text) -> number                         the digest hash
--   Scan.digestOf(entries) / Scan.rowsOf(entries, folders)   the same two texts from plain entries, for the test
--   Scan.NAMES                                         the text format's separators and the scanned class
-- The scripts are every LuaSourceContainer under each root (a root's full name, dot-joined, without the DataModel:
-- ServerStorage.DalbitFood, Workspace.README) and each root itself. A bad roots list or a missing root errors.
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitSizesScan. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau.

export type Entry = {
	fullName: string,
	-- the parent's full name, "" for a script with no parent
	folder: string,
	name: string,
	class: string,
	size: number,
}

local NAMES = table.freeze({
	Container = "LuaSourceContainer",
	NameSeparator = ".",
	Field = "\t",
	Line = "\n",
	FoldersHeader = "#folders",
	RowsHeader = "# %d rows",
	DigestLine = "%s\t%d\t%08x",
})

-- FNV-1a 32-bit (the definition is msizes's snippet.rs `fnv1a`): start at OFFSET; per byte xor it in, then multiply by
-- PRIME modulo 2^32. The product is split as `h << PRIME_SHIFT` plus `h * PRIME_LOW` so no step passes 2^53.
local FNV_OFFSET = 2166136261
local FNV_PRIME = 16777619
local PRIME_SHIFT = 24
local PRIME_LOW = FNV_PRIME - bit32.lshift(1, PRIME_SHIFT)
local MODULUS = 2 ^ 32

local Scan = {}
Scan.NAMES = NAMES

function Scan.fnv1a(text: string): number
	local hash = FNV_OFFSET
	for i = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, i))
		hash = (bit32.lshift(hash, PRIME_SHIFT) + hash * PRIME_LOW) % MODULUS
	end
	return hash
end

local function fullRow(entry: Entry): string
	return entry.fullName .. NAMES.Field .. entry.class .. NAMES.Field .. entry.size
end

function Scan.digestOf(entries: { Entry }): string
	local byFolder: { [string]: { string } } = {}
	for _, entry in entries do
		local rows = byFolder[entry.folder] or {}
		byFolder[entry.folder] = rows
		table.insert(rows, entry.name .. NAMES.Field .. entry.class .. NAMES.Field .. entry.size)
	end
	local names: { string } = {}
	for folder in byFolder do
		table.insert(names, folder)
	end
	table.sort(names)
	local lines: { string } = {}
	for _, folder in names do
		local rows = byFolder[folder]
		table.sort(rows)
		table.insert(lines, string.format(NAMES.DigestLine, folder, #rows, Scan.fnv1a(table.concat(rows, NAMES.Line))))
	end
	return table.concat(lines, NAMES.Line)
end

function Scan.rowsOf(entries: { Entry }, folders: { string }): string
	local wanted: { [string]: boolean } = {}
	for _, folder in folders do
		wanted[folder] = true
	end
	local rows: { string } = {}
	for _, entry in entries do
		if wanted[entry.folder] then
			table.insert(rows, fullRow(entry))
		end
	end
	table.sort(rows)
	local scope = NAMES.FoldersHeader .. NAMES.Field .. table.concat(folders, NAMES.Field)
	return table.concat({ string.format(NAMES.RowsHeader, #rows), scope, table.concat(rows, NAMES.Line) }, NAMES.Line)
end

local function checkList(label: string, list: { string })
	if type(list) ~= "table" or #list == 0 then
		error("PlayKitSizes: " .. label .. " must be a non-empty list of full names", 3)
	end
	for _, name in list do
		if type(name) ~= "string" or name == "" then
			error("PlayKitSizes: " .. label .. " must hold only non-empty strings", 3)
		end
	end
end

-- Source is not in the pinned Roblox definitions (it needs plugin security), so the container is read as dynamic
local function sourceLength(container: LuaSourceContainer): number
	local dynamic: any = container
	local source: string = dynamic.Source
	return #source
end

local function entryOf(container: LuaSourceContainer): Entry
	local parent = container.Parent
	return {
		fullName = container:GetFullName(),
		folder = if parent ~= nil then parent:GetFullName() else "",
		name = container.Name,
		class = container.ClassName,
		size = sourceLength(container),
	}
end

local function rootOf(dataModel: DataModel, full: string): Instance
	local names = string.split(full, NAMES.NameSeparator)
	local root: Instance = dataModel:GetService(names[1])
	for i = 2, #names do
		root = root:FindFirstChild(names[i]) or error("PlayKitSizes: no root " .. full, 3)
	end
	return root
end

-- every script under each root and each root itself that is one, in the order the roots list them
local function collect(dataModel: DataModel, roots: { string }): { Entry }
	checkList("roots", roots)
	local entries: { Entry } = {}
	for _, full in roots do
		local root = rootOf(dataModel, full)
		local list = root:GetDescendants()
		table.insert(list, root)
		for _, instance in list do
			if instance:IsA(NAMES.Container) then
				table.insert(entries, entryOf(instance :: LuaSourceContainer))
			end
		end
	end
	return entries
end

function Scan.digest(dataModel: DataModel, roots: { string }): string
	return Scan.digestOf(collect(dataModel, roots))
end

function Scan.folders(dataModel: DataModel, roots: { string }, folders: { string }): string
	checkList("folders", folders)
	return Scan.rowsOf(collect(dataModel, roots), folders)
end

return table.freeze(Scan)
