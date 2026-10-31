-- The table flair on this client (phase 6c1): registers the profile's flair builders (ProfileFlair) on this client's
-- TableDetail (Kit.Profile.Hooks.TableDetail), the one TableDetailClient builds the tables with, so a place whose entry
-- carries a FlairId shows that item in place of the house piece.
-- An entry built before this registers shows the house piece until it is rebuilt (an attribute change, or its table
-- going far and near again): TableDetailClient builds every entry it finds at its start.
-- Script (RunContext Client) at ReplicatedStorage.DalbitProfile.ProfileFlairClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local ProfileFlair = require(script.Parent:WaitForChild("ProfileFlair"))

local names = string.split(Kit.Profile.Hooks.TableDetail, ".")
local at: Instance = game:GetService(names[1])
for i = 2, #names do
	at = at:WaitForChild(names[i])
end
ProfileFlair.register(require(at :: ModuleScript))
