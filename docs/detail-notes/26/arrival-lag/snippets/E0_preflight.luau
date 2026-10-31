-- datamodel Edit. Read-only. Run first. Lists what TestPlace3 holds and which client scripts the patch would touch.
-- Pass: "lifts serve floors" names the floors the lifts can serve (the lobbies built); the ride sequence needs G, 150 and 151.
local ServerStorage = game:GetService("ServerStorage")
local out = {}
local function add(s)
	table.insert(out, s)
end
add("placeId " .. game.PlaceId .. " (TestPlace3 is 115358272845375)")
local okKit, Kit = pcall(function()
	return require(ServerStorage.DalbitBuild.Kit)
end)
if not okKit then
	return "STOP: ServerStorage.DalbitBuild.Kit does not load: " .. tostring(Kit)
end
local function find(root, path)
	local node = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end
local building = workspace:FindFirstChild("Dalbit") and workspace.Dalbit:FindFirstChild("Building")
add("Workspace.Dalbit.Building: " .. tostring(building ~= nil))
local served = {}
for key, f in Kit.Lifts.Floors do
	local lobby = f.lobby and ((building and find(building, f.lobby)) or find(workspace, f.lobby))
	add(("floor %s lobby %s: %s"):format(key, tostring(f.lobby), tostring(lobby ~= nil)))
	if lobby then
		table.insert(served, key)
	end
end
table.sort(served)
add("lifts serve floors (Lifts.start would): " .. table.concat(served, ","))
for _, path in {
	"ServerScriptService.DalbitLifts.Lifts", "ServerScriptService.DalbitNpcs.Life", "ReplicatedStorage.DalbitLifts.LiftClient",
	"ReplicatedStorage.DalbitFood.TableDetailClient", "ReplicatedStorage.DalbitFood.TableDetail",
	"ReplicatedStorage.DalbitFood.FoodRecipes", "ServerScriptService.DalbitFood.Tables",
} do
	add(("%s: %s"):format(path, tostring(find(game, path) ~= nil)))
end
add("StreamingEnabled: " .. tostring(workspace.StreamingEnabled))
local okSignal, signal = pcall(function()
	return workspace.SignalBehavior
end)
add("SignalBehavior: " .. (if okSignal then tostring(signal) else "unreadable"))
add("leftovers: __ArrivalLag in ReplicatedStorage: " .. tostring(game.ReplicatedStorage:FindFirstChild("__ArrivalLag") ~= nil))
-- the client scripts a patch touches: LocalScripts and Scripts with RunContext Client, in the services that run them
local roots = { workspace, game.ReplicatedStorage, game.StarterPlayer, game.StarterGui, game.SoundService }
local n, withRS = 0, 0
for _, root in roots do
	for _, d in root:GetDescendants() do
		if (d:IsA("LocalScript") or (d:IsA("Script") and d.RunContext == Enum.RunContext.Client)) and not string.find(d.Name, "^__ArrivalLag") then
			n += 1
			local src = d.Source
			if string.find(src, 'game:GetService("RunService")', 1, true) then
				withRS += 1
			end
			add(("  client script %s (Enabled %s, %d chars)"):format(d:GetFullName(), tostring(d.Enabled), #src))
		end
	end
end
add(("client scripts: %d, of which %d fetch RunService with game:GetService(\"RunService\")"):format(n, withRS))
return table.concat(out, "\n")
