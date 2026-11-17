--!strict
-- The PlayKit's log reader (brief 70 item 2): LogService's history as PlayKitNoise entries, and the clock its timestamps
-- use, so a run's mark and the log compare. Thin glue over LogService; works on the server and the client, and is one of
-- the modules stageClient copies to the client (PlayKit's header).
--   PlayKitLog.now() -> number                    epoch seconds with milliseconds (LogService's clock)
--   PlayKitLog.entries() -> { PlayKitNoise.Entry }   this data model's log history, each entry's kind from its
--                                  MessageType (MessageError an Error, MessageWarning a Warning, the rest Info)
--   PlayKitLog.read(since, origin?) -> PlayKitNoise.Filtered  PlayKitNoise.filter over entries()
-- Test: none offline (LogService glue; the filter's test is tests/playkit_noise.luau). ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitLog. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitLog.luau.

local LogService = game:GetService("LogService")

local PlayKitNames = require("./PlayKitNames")
local PlayKitNoise = require("./PlayKitNoise")

local MS_PER_S = 1000

local PlayKitLog = {}

function PlayKitLog.now(): number
	return DateTime.now().UnixTimestampMillis / MS_PER_S
end

local function kindOf(messageType: Enum.MessageType): PlayKitNames.LogKind
	if messageType == Enum.MessageType.MessageError then
		return PlayKitNames.LogKind.Error
	elseif messageType == Enum.MessageType.MessageWarning then
		return PlayKitNames.LogKind.Warning
	end
	return PlayKitNames.LogKind.Info
end

function PlayKitLog.entries(): { PlayKitNoise.Entry }
	local out: { PlayKitNoise.Entry } = {}
	for _, item in LogService:GetLogHistory() do
		table.insert(out, { message = item.message, kind = kindOf(item.messageType), timestamp = item.timestamp })
	end
	return out
end

function PlayKitLog.read(since: number, origin: number?): PlayKitNoise.Filtered
	return PlayKitNoise.filter(PlayKitLog.entries(), since, origin)
end

return table.freeze(PlayKitLog)
