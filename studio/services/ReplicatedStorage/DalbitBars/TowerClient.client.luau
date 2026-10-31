-- The champagne tower's POUR prompt for its orderer alone (phase 6b2, decision 73; Kit.Bars.Tower.Prompt): every
-- ProximityPrompt tagged Prompt.Tag whose Prompt.OwnerAttribute is not the local player's UserId is switched off on this
-- client, as it arrives (streamed in or made). The server makes the prompt on and never changes Enabled, so the local
-- value holds, and it refuses anyone's press but the owner's as well (ServerScriptService.DalbitBars.Tower).
-- Script (RunContext Client) at ReplicatedStorage.DalbitBars.TowerClient.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local P = Kit.Bars.Tower.Prompt
local me = Players.LocalPlayer.UserId

local function sort(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and prompt:GetAttribute(P.OwnerAttribute) ~= me then
		prompt.Enabled = false
	end
end

CollectionService:GetInstanceAddedSignal(P.Tag):Connect(sort)
for _, prompt in CollectionService:GetTagged(P.Tag) do
	sort(prompt)
end
