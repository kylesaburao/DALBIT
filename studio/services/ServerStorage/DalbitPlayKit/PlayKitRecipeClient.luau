--!strict
-- The PlayKit play recipes' client half (brief 83 item 5). A table's food models and the tablet screens exist only in a
-- client's data model (TableDetailClient builds into the client's own Workspace folder; the tablet's SurfaceGui is in
-- PlayerGui), so a recipe the server runs (PlayKitRecipe) asks the client for snapshots through a RemoteEvent in the
-- staged client folder. Staged with the rest of the client (PlayKit.stageClient), then armed once in the Client data
-- model:
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitRecipeClient).arm()
--   PlayKitRecipeClient.arm() -> string   binds the staged folder's PlayKitRecipeNames.Remote (now, or when the server
--                                  makes it) so each request is answered; JSON { armed = true }, or { armed = "already" }.
--                                  The binding lasts until the staged folder goes (a second stageClient, close)
-- A request is (id, table) over the remote, answered by firing the remote back with (id, reply):
--   { kind = Kind.Model, key, name, stage?, notStage?, timeoutS? }   the client's model of the table `key`'s entry (or
--                                  grill slab) `name` (its ItemId), as PlayKitRecipeSnap.take reads it. It waits up to
--                                  timeoutS (default Timeout.Model) for the model to exist and, when given, to show
--                                  stage `stage` or any stage but `notStage`; the reply is the snapshot with settled true
--                                  when they held, and { found = false, why } when no model was built
--   { kind = Kind.Coord, what, ... }   a show rig's samples or the client's log: PlayKitRecipeCoordClient's header
--   { kind = Kind.Mixer, what, ... }   the Mixer's group faders: PlayKitRecipeMixerClient's header
--   { kind = Kind.Gui, gui }       the SurfaceGuis named `gui` in PlayerGui: { found, surfaces = { { adornee, enabled,
--                                  texts, sample } } }, texts the count of TextLabels with words and sample the first
--                                  Max.Texts of them
-- Reads only; nothing in the place changes. Test: the judgements are tests/playkit_recipe_rules.luau's; this glue is
-- proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeClient (staged to
-- PlayerGui.DalbitPlayKitClient). Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitRecipeCoordClient = require("./PlayKitRecipeCoordClient")
local PlayKitRecipeMixerClient = require("./PlayKitRecipeMixerClient")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitRecipeSnap = require("./PlayKitRecipeSnap")
local PlayKitStaged = require("./PlayKitStaged")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)

local Names = PlayKitRecipeNames
local DETAIL, MENU = Kit.Food.Detail, Kit.Food.Menu
local CLASS =
	{ Model = "Model", Surface = "SurfaceGui", Text = "TextLabel", Remote = "RemoteEvent", PlayerGui = "PlayerGui" }

type GuiReply = {
	found: boolean,
	surfaces: { { adornee: string, enabled: boolean, texts: number, sample: { string } } },
}

local PlayKitRecipeClient = {}

-- the client's model of an entry (or a grill slab) `name` at table `key`: the Model carrying that TableKey and ItemId
local function findModel(key: string, name: string): Instance?
	local root = Workspace:FindFirstChild(DETAIL.ClientFolder)
	if root == nil then
		return nil
	end
	for _, d in root:GetDescendants() do
		if
			d:IsA(CLASS.Model)
			and d:GetAttribute(DETAIL.Attr.TableKey) == key
			and d:GetAttribute(DETAIL.Attr.ItemId) == name
		then
			return d
		end
	end
	return nil
end

local function readModel(req: { [string]: any }): PlayKitRecipeRules.ModelSnap
	local timeoutS = if type(req.timeoutS) == "number" then req.timeoutS else Names.Timeout.Model
	local deadline = os.clock() + timeoutS
	local last: { [string]: any } =
		{ found = false, why = "no model built for " .. tostring(req.key) .. "/" .. tostring(req.name), parts = {} }
	repeat
		local model = findModel(req.key, req.name)
		if model ~= nil then
			local snap = PlayKitRecipeSnap.take(model)
			local stage = snap.stage
			local held = (req.stage == nil or stage == req.stage) and (req.notStage == nil or stage ~= req.notStage)
			snap.settled = held
			last = snap
			if held then
				return last
			end
		end
		task.wait(Names.Timeout.Poll)
	until os.clock() > deadline
	return last
end

local function readGui(req: { [string]: any }): GuiReply
	local gui = Players.LocalPlayer:FindFirstChildOfClass(CLASS.PlayerGui)
	local surfaces = {}
	if gui ~= nil then
		for _, s in gui:GetDescendants() do
			if s.Name == req.gui and s:IsA(CLASS.Surface) then
				local surface = s :: SurfaceGui
				local sample, texts = {}, 0
				for _, d in surface:GetDescendants() do
					if d:IsA(CLASS.Text) and (d :: TextLabel).Text ~= "" then
						texts += 1
						if #sample < Names.Max.Texts then
							table.insert(sample, (d :: TextLabel).Text)
						end
					end
				end
				local adorned = surface.Adornee :: Instance?
				table.insert(surfaces, {
					adornee = if adorned ~= nil then adorned:GetFullName() else "",
					enabled = surface.Enabled,
					texts = texts,
					sample = sample,
				})
			end
		end
	end
	return { found = #surfaces > 0, surfaces = surfaces }
end

type OrderReply = PlayKitRecipeRules.OrderSnap

-- fires an order as the MENU panel does and reports the server's answer to its seq
local function readOrder(req: { [string]: any }): OrderReply
	local folder = ReplicatedStorage:FindFirstChild(MENU.Folder)
	local remotes = if folder ~= nil then folder:FindFirstChild(MENU.RemotesName) else nil
	local found = if remotes ~= nil then remotes:FindFirstChild(MENU.RemoteOrder) else nil
	if found == nil or not found:IsA(CLASS.Remote) then
		return { sent = false, answered = false, taken = false, why = "no " .. MENU.RemoteOrder .. " remote" }
	end
	local order = found :: RemoteEvent
	if type(req.key) ~= "string" or type(req.items) ~= "table" or type(req.seq) ~= "number" then
		return { sent = false, answered = false, taken = false, why = "an order needs a key, items and a seq" }
	end
	local timeoutS = if type(req.timeoutS) == "number" then req.timeoutS else Names.Timeout.Model
	local answered, taken = false, false
	local connection = order.OnClientEvent:Connect(function(seq: any, ok: any)
		if seq == req.seq then
			answered, taken = true, ok == true
		end
	end)
	order:FireServer(req.key, req.items, req.seq)
	local deadline = os.clock() + timeoutS
	while not answered and os.clock() < deadline do
		task.wait(Names.Timeout.Poll)
	end
	connection:Disconnect()
	return { sent = true, answered = answered, taken = taken, why = nil }
end

local function answer(remote: RemoteEvent, id: any, req: any)
	local reply: PlayKitRecipeRules.ModelSnap | GuiReply | OrderReply | { [string]: any }
	if type(req) ~= "table" then
		reply = { found = false, why = "bad request", parts = {} }
	elseif req.kind == Names.Kind.Model then
		reply = readModel(req)
	elseif req.kind == Names.Kind.Gui then
		reply = readGui(req)
	elseif req.kind == Names.Kind.Order then
		reply = readOrder(req)
	elseif req.kind == Names.Kind.Coord then
		reply = PlayKitRecipeCoordClient.answer(req)
	elseif req.kind == Names.Kind.Mixer then
		reply = PlayKitRecipeMixerClient.answer(req)
	else
		reply = { found = false, why = "unknown kind " .. tostring(req.kind), parts = {} }
	end
	remote:FireServer(id, reply)
end

local function bind(remote: RemoteEvent)
	remote.OnClientEvent:Connect(function(id: any, req: any)
		task.spawn(answer, remote, id, req)
	end)
end

function PlayKitRecipeClient.arm(): string
	PlayKitGuard.assertPlay()
	local folder = PlayKitStaged.of(script)
	if folder:GetAttribute(Names.Attr.Armed) == true then
		return PlayKitJson.encode({ armed = "already" })
	end
	folder:SetAttribute(Names.Attr.Armed, true)
	local existing = folder:FindFirstChild(Names.Remote)
	if existing ~= nil and existing:IsA(CLASS.Remote) then
		bind(existing :: RemoteEvent)
	end
	folder.ChildAdded:Connect(function(child: Instance)
		if child.Name == Names.Remote and child:IsA(CLASS.Remote) then
			bind(child :: RemoteEvent)
		end
	end)
	return PlayKitJson.encode({ armed = true })
end

return table.freeze(PlayKitRecipeClient)
