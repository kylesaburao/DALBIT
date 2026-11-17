--!strict
-- Every player's character in the sky car's Characters collision group (brief 69 item 73: people never hold a sky car
-- off), through the group's owner, ServerScriptService.DalbitSkyCar.SkyCarBodies.join, at each spawn. A character's
-- join connection lives in its player's scope until the next spawn, the character's removal or the player leaving.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.BodyGroups. Mirror of
-- studio/player/BodyGroups.server.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local SkyCarBodies = require(ServerScriptService.DalbitSkyCar.SkyCarBodies)

-- each player's events and the current character's join, cleaned when the player leaves
type Watch = { player: Scope.Scope, character: Scope.Scope }
local watching: { [Player]: Watch } = {}

local function watch(player: Player)
	local w: Watch = { player = Scope.new(), character = Scope.new() }
	watching[player] = w
	local function bind(character: Model)
		w.character:clean()
		w.character:add(SkyCarBodies.join(character))
	end
	w.player:add(player.CharacterAdded:Connect(bind))
	w.player:add(player.CharacterRemoving:Connect(function()
		w.character:clean()
	end))
	if player.Character ~= nil then
		bind(player.Character)
	end
end

-- the Players events last as long as the script
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	local w = watching[player]
	if w ~= nil then
		watching[player] = nil
		w.character:clean()
		w.player:clean()
	end
end)
