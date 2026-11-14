--!strict
-- The house's NPCs on each client (phase 6a; brief 22 item 45): the staff's lines as chat bubbles. When
-- ReplicatedStorage.DalbitHouse.HostLine fires with a part (a staff member's head) and a line, the line shows over the
-- part through TextChatService:DisplayBubble; fired with the part alone (the host's greeting) it shows the house's
-- HostLine attribute (Kit.Npc.Client: "어서 오세요" over "Welcome to MOONLIGHT"). The staff's lines are the server's
-- (StaffLines, rate-limited there). A part not streamed in arrives as nil and is skipped. A third argument, the server's
-- stamp (StaffSpeech.send, with the client animation switch on), holds the bubble until this client's ListenerClock
-- reaches it, so a listener sees a hype DJ's shout on the music it hears; with none it shows at once. The lifts' doors slide in
-- ReplicatedStorage.DalbitLifts.LiftClient.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.HouseClient. Mirror of studio/npc/client/HouseClient.client.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local ListenerClock = require("../DalbitMix/ListenerClock")
local NpcNames = require("./NpcNames")

local house = ReplicatedStorage:WaitForChild(NpcNames.Inst.DalbitHouse)
local hostLine = house:WaitForChild(NpcNames.Inst.HostLine) :: RemoteEvent

-- the bubble over part now, if part is still in the world
local function show(part: Instance, line: string)
	if not part:IsDescendantOf(workspace) then
		return
	end
	local ok, err = pcall(TextChatService.DisplayBubble, TextChatService, part, line)
	if not ok then
		warn("HouseClient: a staff bubble: " .. tostring(err))
	end
end

hostLine.OnClientEvent:Connect(function(part: any, text: any, at: any)
	local line = if type(text) == "string" then text else house:GetAttribute(NpcNames.Attr.HostLine)
	if part == nil or not part:IsA("BasePart") or type(line) ~= "string" then
		return
	end
	local wait = if type(at) == "number" then at - ListenerClock.now() else 0
	if wait > 0 then
		task.delay(wait, show, part, line)
	else
		show(part, line)
	end
end)
