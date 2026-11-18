--!strict
-- The PlayKit's staged folder for client tools (brief 70 item 2): a client tool module (PlayKitAudio, PlayKitStream) finds
-- the Folder stageClient made, whose OpenedAt attribute is the run's mark, and keeps its state in that folder's
-- attributes (each execute_luau call requires a fresh copy of the module). One of the modules stageClient copies to the
-- client (PlayKit's header).
--   PlayKitStaged.of(module) -> Instance   the folder holding `module` (pass the caller's `script`); errors outside Studio
--                                  or Play, and when the module is not in a staged folder (PlayKit.stageClient first)
-- Test: none offline (an Instance read). ModuleScript at ServerStorage.DalbitPlayKit.PlayKitStaged. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitStaged.luau.

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitNames = require("./PlayKitNames")

local PlayKitStaged = {}

function PlayKitStaged.of(module: Instance): Instance
	PlayKitGuard.assertPlay()
	local folder = module.Parent
	if folder == nil or type(folder:GetAttribute(PlayKitNames.Attr.OpenedAt)) ~= "number" then
		error("PlayKit: " .. module.Name .. " is not staged; call PlayKit.stageClient() on the server first", 3)
	end
	return folder
end

return table.freeze(PlayKitStaged)
