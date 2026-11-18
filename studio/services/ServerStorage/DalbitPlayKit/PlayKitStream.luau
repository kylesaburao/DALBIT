--!strict
-- The PlayKit's streaming count (brief 70 item 2; docs/ops/gates.md "Persistent streaming check in Play mode"):
-- StreamingEnabled is on, so a client holds only the parts streamed in. count() counts the BaseParts under
-- workspace.DalbitContext on the client, by row, keyed as studio/snapshots/context.sums keys its rows (a Folder path
-- then the row Model's name; PlayKitStreamRules), with each row Model's streaming mode, so the Persistent rows can be
-- read against that file. Client data model, Play only, after PlayKit.stageClient. In the Client data model:
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitStream).count()
--   PlayKitStream.count(opts?) -> string   JSON { total, persistent, models, offset, more, compare, rows }: total the
--                                  client's BaseParts under the Context, persistent those in Persistent row Models,
--                                  models the row count, rows a page of { key, parts, mode } in key order (opts.offset
--                                  and opts.limit; default PAGE_SIZE rows), more the rows left after the page.
--                                  Errors when the Context is not in the workspace
-- The comparison is done offline: no source the client can read holds the build's counts (studio/snapshots/context.sums
-- is a repo file, and its rows count lines, which are BaseParts, lights and audio instances, not BaseParts), so the
-- reply carries the client's counts by key and says so in `compare`; an agent reads a Persistent row against the same
-- key in the file (a row's lines are at least its BaseParts). The tree is counted with a yield every CHUNK_PARTS parts, so
-- a large Context never holds the client in one step. Reads only; nothing is changed in the place.
-- Test: the key and the tally are tests/playkit_stream_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitStream (staged to PlayerGui.DalbitPlayKitClient). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitStream.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitStaged = require("./PlayKitStaged")
local PlayKitStreamRules = require("./PlayKitStreamRules")

export type Options = { offset: number?, limit: number?, maxChars: number? }

-- the rows a page lists when the caller gives no limit (the Context has about a dozen)
local PAGE_SIZE = 30
-- the parts counted between yields: a few milliseconds of counting, then a frame for the client
local CHUNK_PARTS = 20000
local COMPARE =
	"offline: read each Persistent row against the same key in studio/snapshots/context.sums; its count is lines (BaseParts, lights, audio), so it is at least the row's parts"

local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)

local PlayKitStream = {}

-- the BaseParts in `inst` and under it
local function countParts(inst: Instance): number
	local n = if inst:IsA("BasePart") then 1 else 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- one entry per row Model under `node`, and one for the parts loose under its Folders, appended to `entries`
local function walk(
	node: Instance,
	folders: { string },
	entries: { PlayKitStreamRules.Entry },
	pace: { counted: number }
)
	local loose = 0
	for _, child in node:GetChildren() do
		if child:IsA("Folder") then
			local inner = table.clone(folders)
			table.insert(inner, child.Name)
			walk(child, inner, entries, pace)
		elseif child:IsA("Model") then
			local parts = countParts(child)
			table.insert(entries, {
				key = PlayKitStreamRules.key(folders, child.Name),
				parts = parts,
				mode = child.ModelStreamingMode.Name,
			})
			pace.counted += parts
			if pace.counted >= CHUNK_PARTS then
				pace.counted = 0
				task.wait()
			end
		else
			loose += countParts(child)
		end
	end
	if loose > 0 then
		table.insert(entries, { key = PlayKitStreamRules.key(folders, nil), parts = loose })
	end
end

function PlayKitStream.count(opts: Options?): string
	PlayKitGuard.assertPlay()
	PlayKitStaged.of(script)
	local context = Workspace:FindFirstChild(PlaceNames.Context)
	if context == nil then
		error("PlayKitStream.count: the workspace has no " .. PlaceNames.Context .. " on this client", 2)
	end
	local entries: { PlayKitStreamRules.Entry } = {}
	walk(context, {}, entries, { counted = 0 })
	local tally = PlayKitStreamRules.tally(entries)
	local persistent = 0
	for _, row in tally.rows do
		if row.mode == Enum.ModelStreamingMode.Persistent.Name then
			persistent += row.parts
		end
	end
	local offset = if opts ~= nil and opts.offset ~= nil then opts.offset else 0
	local limit = if opts ~= nil and opts.limit ~= nil then opts.limit else PAGE_SIZE
	local page = {}
	for i = offset + 1, math.min(offset + limit, #tally.rows) do
		table.insert(page, tally.rows[i])
	end
	return PlayKitJson.encode({
		total = tally.total,
		persistent = persistent,
		models = #tally.rows,
		offset = offset,
		more = math.max(0, #tally.rows - offset - limit),
		compare = COMPARE,
		rows = page,
	}, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

return table.freeze(PlayKitStream)
