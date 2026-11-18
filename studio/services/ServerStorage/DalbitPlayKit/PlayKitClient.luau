--!strict
-- The PlayKit's client half (brief 70 item 2). A Client data model can't reach ServerStorage, so PlayKit.stageClient()
-- copies this module and the ones it requires (PlayKitNames.ClientModules) into one Folder,
-- PlayerGui.<PlayKitNames.ClientFolder>, whose OpenedAt attribute is the run's mark; the copies require each other as
-- siblings there exactly as here. A Client execute_luau then calls it (each call a fresh require, so the mark lives on
-- the folder):
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitClient).log()
--   PlayKitClient.log(opts?) -> string   JSON { since, errors, warnings, dropped, droppedSample }: the client's log from the folder's
--                                        mark, noise dropped (PlayKitNoise); errors a list of { message, count, at },
--                                        warnings their count, or their list with opts.warnings = true;
--                                        opts.maxChars raises the reply's length limit (PlayKitJson)
--   PlayKitClient.mark() -> string       moves the client's mark to now (on this client's copy of the folder); JSON
--                                        { since }
-- Both error outside Studio or Play, and when the module is not in a staged folder (stageClient first).
-- Test: the filter and the JSON are tests/playkit_noise.luau's and tests/playkit_json.luau's; this glue has none
-- offline. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitClient (staged to PlayerGui.DalbitPlayKitClient). Mirror
-- of studio/services/ServerStorage/DalbitPlayKit/PlayKitClient.luau.

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitLog = require("./PlayKitLog")
local PlayKitNames = require("./PlayKitNames")

export type LogOptions = { warnings: boolean?, maxChars: number? }

local Attr = PlayKitNames.Attr

local PlayKitClient = {}

-- the staged folder holding this module, and its mark
local function staged(): (Instance, number)
	PlayKitGuard.assertPlay()
	local folder: Instance? = script.Parent
	local mark = if folder ~= nil then folder:GetAttribute(Attr.OpenedAt) else nil
	if folder == nil or type(mark) ~= "number" then
		error("PlayKitClient: not staged; call PlayKit.stageClient() on the server first", 3)
	end
	return folder, mark
end

function PlayKitClient.log(opts: LogOptions?): string
	local _, since = staged()
	local read = PlayKitLog.read(since)
	local listWarnings = opts ~= nil and opts.warnings == true
	return PlayKitJson.encode({
		since = since,
		errors = read.errors,
		warnings = if listWarnings then read.warnings else #read.warnings,
		dropped = read.dropped,
		droppedSample = read.droppedSample,
	}, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

function PlayKitClient.mark(): string
	local folder = staged()
	local now = PlayKitLog.now()
	folder:SetAttribute(Attr.OpenedAt, now)
	return PlayKitJson.encode({ since = now })
end

return table.freeze(PlayKitClient)
