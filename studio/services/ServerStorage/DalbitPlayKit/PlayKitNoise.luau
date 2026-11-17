--!strict
-- The PlayKit's known console noise (brief 70 item 2; .claude/agents/playtest.md "Error gate first"): the Studio lines
-- that are not the game's errors, as a named list, and the filter that drops them from a log so the error gate reads only
-- the game's own errors and warnings. Pure Luau: entries come in plain (PlayKitLog maps LogService's history to them), so
-- the offline test drives it. One of the modules stageClient copies to the client (PlayKit's header).
--   PlayKitNoise.Patterns          the known noise, a frozen list of { name, all }: a message is that noise when it holds
--                                  every string of `all` (a plain substring match, never a Lua pattern)
--   PlayKitNoise.match(message) -> string?        the name of the first pattern the message matches, else nil
--   PlayKitNoise.filter(entries, since, origin?) -> Filtered   the entries at or after `since` (epoch seconds,
--                                  LogService's clock), noise dropped: errors and warnings each a list of Line in
--                                  first-seen order, one Line per distinct message with its count and the seconds after
--                                  `origin` (default `since`; negative before it) it first came; dropped counts the noise
--                                  entries. Info entries are neither kept nor counted.
-- Types: Entry { message, kind (a PlayKitNames.LogKind), timestamp }, Line { message, count, at }, Filtered { errors,
-- warnings, dropped }.
-- Adding a pattern: one row below, with the exact text seen in a console, as narrow as the line allows.
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_noise.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitNoise. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitNoise.luau.

local PlayKitNames = require("./PlayKitNames")

export type Entry = { message: string, kind: PlayKitNames.LogKind, timestamp: number }
export type Line = { message: string, count: number, at: number }
export type Filtered = { errors: { Line }, warnings: { Line }, dropped: number }
export type Pattern = { name: string, all: { string } }

local LogKind = PlayKitNames.LogKind

local Patterns: { Pattern } = table.freeze({
	-- the avatar loader's line for a character with no layered-clothing cage
	table.freeze({
		name = "CageData",
		all = table.freeze({ "No cage data exists for", "TemporaryReferenceId was not set" }),
	}),
	-- DataStores and other web APIs refused in a Studio session without API access
	table.freeze({ name = "StudioApiAccess", all = table.freeze({ "StudioAccessToApisNotAllowed" }) }),
	-- an asset ContentId that failed to download in Studio
	table.freeze({ name = "AssetHttpError", all = table.freeze({ "rbxassetid://", "HttpError" }) }),
	-- the Studio MCP's note after an execute_luau call that changed the camera's type
	table.freeze({ name = "McpCameraReset", all = table.freeze({ "The execute_luau changed camera type" }) }),
})

local PlayKitNoise = {}

function PlayKitNoise.match(message: string): string?
	for _, pattern in Patterns do
		local hit = true
		for _, part in pattern.all do
			if string.find(message, part, 1, true) == nil then
				hit = false
				break
			end
		end
		if hit then
			return pattern.name
		end
	end
	return nil
end

local function add(lines: { Line }, index: { [string]: Line }, entry: Entry, origin: number)
	local line = index[entry.message]
	if line ~= nil then
		line.count += 1
		return
	end
	line = { message = entry.message, count = 1, at = entry.timestamp - origin }
	index[entry.message] = line
	table.insert(lines, line)
end

function PlayKitNoise.filter(entries: { Entry }, since: number, origin: number?): Filtered
	local zero = if origin ~= nil then origin else since
	local out: Filtered = { errors = {}, warnings = {}, dropped = 0 }
	local errorIndex: { [string]: Line } = {}
	local warningIndex: { [string]: Line } = {}
	for _, entry in entries do
		local kept = entry.kind == LogKind.Error or entry.kind == LogKind.Warning
		if not kept or entry.timestamp < since then
			continue
		end
		if PlayKitNoise.match(entry.message) ~= nil then
			out.dropped += 1
		elseif entry.kind == LogKind.Error then
			add(out.errors, errorIndex, entry, zero)
		else
			add(out.warnings, warningIndex, entry, zero)
		end
	end
	return out
end

PlayKitNoise.Patterns = Patterns

return table.freeze(PlayKitNoise)
