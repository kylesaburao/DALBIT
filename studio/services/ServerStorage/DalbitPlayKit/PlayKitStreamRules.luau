--!strict
-- The PlayKit's streaming-count rules (brief 70 item 2; docs/ops/gates.md "Persistent streaming check in Play mode"):
-- the row a part counts under and the rows' tally, keyed as studio/snapshots/context.sums keys its rows (Snapshot.rows
-- with modelRows true), so a client count reads against that file by key. Pure Luau; PlayKitStream (the client glue) walks
-- the tree and hands each part's place here. One of the modules stageClient copies to the client.
--   PlayKitStreamRules.ROOT_KEY       the key of parts with no Folder or row Model above them ("(root)")
--   PlayKitStreamRules.KEY_SEPARATOR  the separator of a key's Folder names ("/")
--   PlayKitStreamRules.key(folders, model?) -> string   the key of a part under the Folders `folders` (outermost first)
--                                  and, when it sits in a row Model, that Model's name, which ends the key
--   PlayKitStreamRules.tally(entries) -> Tally   Tally { rows, total }: entries { key, parts, mode? } merged by key (the
--                                  parts added, the first mode kept), rows sorted by key, total the parts over all rows
-- Types: Entry { key, parts, mode? }, Row (an Entry), Tally { rows, total }.
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_stream_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitStreamRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitStreamRules.luau.

export type Entry = { key: string, parts: number, mode: string? }
export type Tally = { rows: { Entry }, total: number }

local ROOT_KEY = "(root)"
local KEY_SEPARATOR = "/"

local PlayKitStreamRules = {}
PlayKitStreamRules.ROOT_KEY = ROOT_KEY
PlayKitStreamRules.KEY_SEPARATOR = KEY_SEPARATOR

function PlayKitStreamRules.key(folders: { string }, model: string?): string
	local names = table.clone(folders)
	if model ~= nil then
		table.insert(names, model)
	end
	if #names == 0 then
		return ROOT_KEY
	end
	return table.concat(names, KEY_SEPARATOR)
end

function PlayKitStreamRules.tally(entries: { Entry }): Tally
	local byKey: { [string]: Entry } = {}
	local rows: { Entry } = {}
	local total = 0
	for _, e in entries do
		total += e.parts
		local row = byKey[e.key]
		if row == nil then
			row = { key = e.key, parts = 0, mode = e.mode }
			byKey[e.key] = row
			table.insert(rows, row)
		end
		row.parts += e.parts
	end
	table.sort(rows, function(a: Entry, b: Entry): boolean
		return a.key < b.key
	end)
	return { rows = rows, total = total }
end

return table.freeze(PlayKitStreamRules)
