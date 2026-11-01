--!strict
-- The house's NPCs on each client (phase 6a; brief 22 item 45): the staff's lines as chat bubbles. When
-- ReplicatedStorage.DalbitHouse.HostLine fires with a part (a staff member's head) and a line, the line shows over the
-- part through TextChatService:DisplayBubble; fired with the part alone (the host's greeting) it shows the house's
-- HostLine attribute (Kit.Npc.Client: "어서 오세요" over "Welcome to MOONLIGHT"). The staff's lines are the server's
-- (StaffLines, rate-limited there). A part not streamed in arrives as nil and is skipped. The lifts' doors slide in
-- ReplicatedStorage.DalbitLifts.LiftClient.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.HouseClient. Mirror of studio/npc/client/HouseClient.client.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local NpcNames = require("./NpcNames")

local house = ReplicatedStorage:WaitForChild(NpcNames.Inst.DalbitHouse)
local hostLine = house:WaitForChild(NpcNames.Inst.HostLine) :: RemoteEvent

hostLine.OnClientEvent:Connect(function(part: any, text: any)
	local line = if type(text) == "string" then text else house:GetAttribute(NpcNames.Attr.HostLine)
	if part ~= nil and part:IsA("BasePart") and part:IsDescendantOf(workspace) and type(line) == "string" then
		local ok, err = pcall(TextChatService.DisplayBubble, TextChatService, part, line)
		if not ok then
			warn("HouseClient: a staff bubble: " .. tostring(err))
		end
	end
end)
