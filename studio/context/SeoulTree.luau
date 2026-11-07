--!strict
-- Pairs two Seoul trees of the same shape, instance by instance, for tools that compare a live section with its sibling
-- build (brief 47: SeoulPatch, and the fingerprint's path handling). It reads instances only and writes nothing; it
-- uses no global and no service, so it runs on studio/context/tests/seoul_mock.luau as in Studio. Snapshot
-- (studio/build/Snapshot.luau) is handed in, because the module lives in another folder of the place.
--   SeoulTree.pair(a, b, Snapshot) -> (pairs, unmatched):
--     pairs: { a, b } records, the two roots first, then every matched descendant, parents before children.
--     unmatched: readable paths, sorted, of the instances with no partner, each ending in ONLY_IN_A or ONLY_IN_B. A
--       container whose contents differ is listed itself, once per side, without going inside it.
--   SeoulTree.child(path, name) -> string: a child's readable path. The root's path is its own Name.
--   SeoulTree.twinned(d, Snapshot) -> boolean: a sibling of d has the same class, name and subtree contents, so a pairing
--     can't tell the two apart.
-- Siblings match by key: ClassName, Name and content, where content is Snapshot.line(d) for a part, light or audio
-- instance and, for anything else, the checksum of its sorted Snapshot.lines. Sibling order never matters: keys are
-- walked in sorted order. Siblings with one key have equal geometry, so any pairing is correct; they pair in the order
-- of their subtrees' contents (names, lines, tags, Locked, attributes), so the result doesn't depend on child order and
-- twins that already agree pair with each other.
-- A path is for reading only and is never split: names can hold "/" (Gallery A/1), and SEPARATOR is a display choice.
-- What Snapshot doesn't read isn't compared by a key (an Attachment's position, an emitter's rate).
-- ModuleScript at ServerStorage.DalbitContext.SeoulTree. Mirror of studio/context/SeoulTree.luau in the project folder.
-- Test: studio/context/tests/seoul_patch.luau; twinned in studio/context/tests/seoul_graft.luau.

-- What these modules read from studio/build/Snapshot.luau.
export type SnapshotApi = {
	line: (Instance) -> string?,
	lines: (Instance) -> { string },
	rows: (Instance, boolean) -> string,
	sum: (string) -> number,
}

export type Pair = { a: Instance, b: Instance }

local SEPARATOR = " > "
local ONLY_IN_A = " (only in a)"
local ONLY_IN_B = " (only in b)"
-- Between a key's or a signature's fields, and between the lines a container's checksum covers: neither appears in a
-- name or a Snapshot line.
local FIELD_JOIN = "\0"
local RECORD_JOIN = "\1"
local LINE_JOIN = "\n"
local NO_CONTENT = ""
local LOCKED_MARK = "locked"

local NO_INSTANCES: { Instance } = table.freeze({})

local SeoulTree = {}

SeoulTree.ONLY_IN_A = ONLY_IN_A
SeoulTree.ONLY_IN_B = ONLY_IN_B

function SeoulTree.child(path: string, name: string): string
	return path .. SEPARATOR .. name
end

local function contentOf(d: Instance, snapshot: SnapshotApi): string
	local line = snapshot.line(d)
	if line ~= nil then
		return line
	end
	return tostring(snapshot.sum(table.concat(snapshot.lines(d), LINE_JOIN)))
end

local function keyOf(d: Instance, snapshot: SnapshotApi): string
	return d.ClassName .. FIELD_JOIN .. d.Name .. FIELD_JOIN .. contentOf(d, snapshot)
end

local function sortedAttributes(d: Instance): { string }
	local out = {}
	for name, value in d:GetAttributes() do
		table.insert(out, name .. FIELD_JOIN .. tostring(value))
	end
	table.sort(out)
	return out
end

-- Everything a pair's owner may compare in d's subtree, as one string, independent of child order.
local function signature(d: Instance, snapshot: SnapshotApi): string
	local tags = d:GetTags()
	table.sort(tags)
	local kids = {}
	for _, c in d:GetChildren() do
		table.insert(kids, signature(c, snapshot))
	end
	table.sort(kids)
	return table.concat({
		d.ClassName,
		d.Name,
		snapshot.line(d) or NO_CONTENT,
		if d:IsA("BasePart") and d.Locked then LOCKED_MARK else NO_CONTENT,
		table.concat(tags, FIELD_JOIN),
		table.concat(sortedAttributes(d), FIELD_JOIN),
		table.concat(kids, RECORD_JOIN),
	}, RECORD_JOIN)
end

function SeoulTree.twinned(d: Instance, snapshot: SnapshotApi): boolean
	local parent = d.Parent
	if parent == nil then
		return false
	end
	local mine: string? = nil
	for _, sibling in parent:GetChildren() do
		if sibling ~= d and sibling.ClassName == d.ClassName and sibling.Name == d.Name then
			mine = mine or signature(d, snapshot)
			if signature(sibling, snapshot) == mine then
				return true
			end
		end
	end
	return false
end

local function sortTwins(list: { Instance }, snapshot: SnapshotApi)
	local signatures: { [Instance]: string } = {}
	for _, d in list do
		signatures[d] = signature(d, snapshot)
	end
	table.sort(list, function(x, y)
		return signatures[x] < signatures[y]
	end)
end

-- parent's children by key, with each key's twins in signature order
local function childrenByKey(parent: Instance, snapshot: SnapshotApi): { [string]: { Instance } }
	local out: { [string]: { Instance } } = {}
	for _, c in parent:GetChildren() do
		local key = keyOf(c, snapshot)
		local list = out[key]
		if list == nil then
			out[key] = { c }
		else
			table.insert(list, c)
		end
	end
	for _, list in out do
		if #list > 1 then
			sortTwins(list, snapshot)
		end
	end
	return out
end

local function sortedKeys(x: { [string]: { Instance } }, y: { [string]: { Instance } }): { string }
	local keys = {}
	for key in x do
		table.insert(keys, key)
	end
	for key in y do
		if x[key] == nil then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return keys
end

local function walk(a: Instance, b: Instance, path: string, snapshot: SnapshotApi, out: { Pair }, unmatched: { string })
	table.insert(out, { a = a, b = b })
	local left, right = childrenByKey(a, snapshot), childrenByKey(b, snapshot)
	for _, key in sortedKeys(left, right) do
		local x, y = left[key] or NO_INSTANCES, right[key] or NO_INSTANCES
		for i = 1, math.max(#x, #y) do
			local p: Instance?, q: Instance? = x[i], y[i]
			if p ~= nil and q ~= nil then
				walk(p, q, SeoulTree.child(path, p.Name), snapshot, out, unmatched)
			elseif p ~= nil then
				table.insert(unmatched, SeoulTree.child(path, p.Name) .. ONLY_IN_A)
			elseif q ~= nil then
				table.insert(unmatched, SeoulTree.child(path, q.Name) .. ONLY_IN_B)
			end
		end
	end
end

function SeoulTree.pair(a: Instance, b: Instance, snapshot: SnapshotApi): ({ Pair }, { string })
	local out: { Pair } = {}
	local unmatched: { string } = {}
	walk(a, b, a.Name, snapshot, out, unmatched)
	table.sort(unmatched)
	return out, unmatched
end

return table.freeze(SeoulTree)
