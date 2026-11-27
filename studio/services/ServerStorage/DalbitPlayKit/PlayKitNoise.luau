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
--                                  entries, and droppedSample names up to SAMPLE_MAX of the distinct noise patterns
--                                  dropped, each { name, count }, in first-seen order. Info entries are neither kept
--                                  nor counted.
--   PlayKitNoise.SAMPLE_MAX        the most patterns droppedSample lists; it keeps the reply short
-- Types: Entry { message, kind (a PlayKitNames.LogKind), timestamp }, Line { message, count, at }, Filtered { errors,
-- warnings, dropped, droppedSample }, Sample { name, count }.
-- Adding a pattern: one row below, with the exact text seen in a console, as narrow as the line allows.
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_noise.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitNoise. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitNoise.luau.

local PlayKitNames = require("./PlayKitNames")

export type Entry = { message: string, kind: PlayKitNames.LogKind, timestamp: number }
export type Line = { message: string, count: number, at: number }
export type Sample = { name: string, count: number }
export type Filtered = { errors: { Line }, warnings: { Line }, dropped: number, droppedSample: { Sample } }
export type Pattern = { name: string, all: { string } }

local LogKind = PlayKitNames.LogKind

-- the most distinct noise patterns droppedSample lists: the reply stays short
local SAMPLE_MAX = 3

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
	-- MusicSync's one warning for the sound recipe's probe player (PlayKitRecipeNames.Mixer.Folder, which carries the music
	-- tag but no Zone)
	table.freeze({ name = "RecipeProbeNoZone", all = table.freeze({ "RecipeMixerProbe", "has no Zone" }) }),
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

-- counts a dropped entry under its pattern's name; only the first SAMPLE_MAX distinct names are listed
local function sample(out: Filtered, index: { [string]: Sample }, name: string)
	local item = index[name]
	if item == nil and #out.droppedSample < SAMPLE_MAX then
		item = { name = name, count = 0 }
		index[name] = item
		table.insert(out.droppedSample, item)
	end
	if item ~= nil then
		item.count += 1
	end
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
	local out: Filtered = { errors = {}, warnings = {}, dropped = 0, droppedSample = {} }
	local errorIndex: { [string]: Line } = {}
	local warningIndex: { [string]: Line } = {}
	local sampleIndex: { [string]: Sample } = {}
	for _, entry in entries do
		local kept = entry.kind == LogKind.Error or entry.kind == LogKind.Warning
		if not kept or entry.timestamp < since then
			continue
		end
		local noise = PlayKitNoise.match(entry.message)
		if noise ~= nil then
			out.dropped += 1
			sample(out, sampleIndex, noise)
		elseif entry.kind == LogKind.Error then
			add(out.errors, errorIndex, entry, zero)
		else
			add(out.warnings, warningIndex, entry, zero)
		end
	end
	return out
end

PlayKitNoise.Patterns = Patterns
PlayKitNoise.SAMPLE_MAX = SAMPLE_MAX

return table.freeze(PlayKitNoise)
