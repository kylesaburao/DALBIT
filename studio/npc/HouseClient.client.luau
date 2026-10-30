-- The house's NPCs on each client (phase 6a): the host's greeting as a chat bubble. When ReplicatedStorage.
-- DalbitHouse.HostLine fires with the host's head, its line (the attribute HostLine, Kit.Npc.Client: "어서 오세요"
-- over "Welcome to DALBIT") shows over it through TextChatService:DisplayBubble. A head not streamed in arrives as nil
-- and is skipped. The lifts' doors are the lift stub's (ReplicatedStorage.DalbitLifts.LiftStub).
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.HouseClient. Mirror of studio/npc/HouseClient.client.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local house = ReplicatedStorage:WaitForChild("DalbitHouse")
local hostLine = house:WaitForChild("HostLine")

hostLine.OnClientEvent:Connect(function(head)
	local line = house:GetAttribute("HostLine")
	if head and head:IsA("BasePart") and head:IsDescendantOf(workspace) and line then
		local ok, err = pcall(TextChatService.DisplayBubble, TextChatService, head, line)
		if not ok then
			warn("HouseClient: the host's bubble: " .. tostring(err))
		end
	end
end)
