--!strict
-- The PlayKit play recipes' ask (brief 83 item 5): the server's one way to read what only a client has (PlayKitRecipeClient's
-- header). A RemoteEvent, PlayKitRecipeNames.Remote, lives in the staged client folder
-- (PlayerGui.<PlayKitNames.ClientFolder>); the server fires a request to the player and the armed client fires the
-- reply back. Server only, Play only; the remote is made on the first ask and recorded for undo (PlayKit.close()).
--   PlayKitRecipeAsk.ask(player, request) -> (reply?, why?)   fires the request (a table of plain values: the client's
--                                  header lists the kinds) and waits for its reply, at most the request's timeoutS
--                                  (else Timeout.Model) plus Timeout.AskSlack seconds. nil and a reason when the player
--                                  has no staged client folder (PlayKit.stageClient first) or no reply came (the client
--                                  is not armed: PlayKitRecipeClient.arm)
-- The first ask after the remote is made waits Timeout.Create seconds, so the client has the remote before it is fired.
-- Test: none offline (a remote round trip); proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeAsk. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeAsk.luau.

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitNames = require("./PlayKitNames")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitUndo = require("./PlayKitUndo")

local Names = PlayKitRecipeNames

local PlayKitRecipeAsk = {}

local nextId = 0

local function remoteOf(player: Player): (RemoteEvent?, string?)
	local gui = player:FindFirstChildOfClass(PlayKitNames.Class.PlayerGui)
	local folder = if gui ~= nil then gui:FindFirstChild(PlayKitNames.ClientFolder) else nil
	if folder == nil then
		return nil, "no staged client folder: call PlayKit.stageClient()"
	end
	local found = folder:FindFirstChild(Names.Remote)
	if found ~= nil and found:IsA("RemoteEvent") then
		return found, nil
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = Names.Remote
	PlayKitUndo.record(PlayKitNames.UndoKind.Destroy, { target = remote })
	remote.Parent = folder
	task.wait(Names.Timeout.Create)
	return remote, nil
end

function PlayKitRecipeAsk.ask(player: Player, request: { [string]: any }): ({ [string]: any }?, string?)
	PlayKitGuard.assertPlay()
	local remote, why = remoteOf(player)
	if remote == nil then
		return nil, why
	end
	nextId += 1
	local id = tostring(os.clock()) .. ":" .. tostring(nextId)
	local reply: { [string]: any }? = nil
	local connection = remote.OnServerEvent:Connect(function(who: Player, replyId: any, value: any)
		if who == player and replyId == id and type(value) == "table" then
			reply = value
		end
	end)
	remote:FireClient(player, id, request)
	local own = if type(request.timeoutS) == "number" then request.timeoutS else Names.Timeout.Model
	local deadline = os.clock() + own + Names.Timeout.AskSlack
	while reply == nil and os.clock() < deadline do
		task.wait(Names.Timeout.Poll)
	end
	connection:Disconnect()
	if reply == nil then
		return nil, "no reply from the client: arm it with PlayKitRecipeClient.arm()"
	end
	return reply, nil
end

return table.freeze(PlayKitRecipeAsk)
