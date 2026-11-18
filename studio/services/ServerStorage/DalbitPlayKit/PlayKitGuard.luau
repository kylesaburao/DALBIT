--!strict
-- The PlayKit's guard (brief 70 item 2): the kit is synced into MOONLIGHT and the test places, so every kit entry calls
-- this first and errors outside Studio; a player's server never runs kit code. One of the modules stageClient copies to
-- the client (PlayKit's header).
--   PlayKitGuard.assertStudio()    errors unless RunService:IsStudio() (Edit or Play in Studio)
--   PlayKitGuard.assertPlay()      assertStudio, then errors unless a Play session runs (RunService:IsRunning()), so run
--                                  state is never made in Edit, where a save would keep it
-- Test: none offline (it reads RunService only). ModuleScript at ServerStorage.DalbitPlayKit.PlayKitGuard. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitGuard.luau.

local RunService = game:GetService("RunService")

local PlayKitGuard = {}

function PlayKitGuard.assertStudio()
	if not RunService:IsStudio() then
		error("PlayKit: Studio only; this is not a Studio session", 2)
	end
end

function PlayKitGuard.assertPlay()
	PlayKitGuard.assertStudio()
	if not RunService:IsRunning() then
		error("PlayKit: this entry runs in Play only; start Play first", 2)
	end
end

return table.freeze(PlayKitGuard)
