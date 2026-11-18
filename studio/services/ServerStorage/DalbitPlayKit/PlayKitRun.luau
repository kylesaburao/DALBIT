--!strict
-- The PlayKit's run state (brief 70 item 2). In Play every execute_luau call requires a fresh copy of the kit
-- (docs/ops/studio-mcp.md "require in Play gives a fresh copy"), so a run's state lives in the place, never in module
-- locals: one Folder, PlayKitNames.RunFolder, under ServerStorage, which never replicates. Its attribute OpenedAt is the
-- run's mark (PlayKitLog's clock); its child PlayKitNames.UndoFolder holds the undo records (PlayKitUndo). The folder
-- lives in the Play server's data model only (PlayKitGuard.assertPlay), so it ends with Play and a save never keeps it.
--   PlayKitRun.get() -> Folder?            the run folder, nil when no run is open
--   PlayKitRun.ensure() -> (Folder, boolean)   the run folder, made with its mark set to now when absent; the boolean
--                                          says it was made by this call (a repeated open keeps the first mark)
--   PlayKitRun.openedAt(run) -> number     the run's mark
--   PlayKitRun.undoFolder(run) -> Folder   the run's undo folder, made when absent
--   PlayKitRun.remove()                    destroys the run folder, if any
-- Test: none offline (ServerStorage glue). ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRun. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRun.luau.

local ServerStorage = game:GetService("ServerStorage")

local PlayKitLog = require("./PlayKitLog")
local PlayKitNames = require("./PlayKitNames")

local Attr = PlayKitNames.Attr

local PlayKitRun = {}

local function folderChild(parent: Instance, name: string): Folder?
	local child = parent:FindFirstChild(name)
	if child ~= nil and child:IsA("Folder") then
		return child
	end
	return nil
end

function PlayKitRun.get(): Folder?
	return folderChild(ServerStorage, PlayKitNames.RunFolder)
end

function PlayKitRun.ensure(): (Folder, boolean)
	local run = PlayKitRun.get()
	if run ~= nil then
		return run, false
	end
	local made = Instance.new("Folder")
	made.Name = PlayKitNames.RunFolder
	made:SetAttribute(Attr.OpenedAt, PlayKitLog.now())
	made.Parent = ServerStorage
	return made, true
end

function PlayKitRun.openedAt(run: Folder): number
	local mark = run:GetAttribute(Attr.OpenedAt)
	if type(mark) ~= "number" then
		error("PlayKitRun: the run folder has no " .. Attr.OpenedAt .. " mark", 2)
	end
	return mark
end

function PlayKitRun.undoFolder(run: Folder): Folder
	local undo = folderChild(run, PlayKitNames.UndoFolder)
	if undo ~= nil then
		return undo
	end
	local made = Instance.new("Folder")
	made.Name = PlayKitNames.UndoFolder
	made.Parent = run
	return made
end

function PlayKitRun.remove()
	local run = PlayKitRun.get()
	if run ~= nil then
		run:Destroy()
	end
end

return table.freeze(PlayKitRun)
