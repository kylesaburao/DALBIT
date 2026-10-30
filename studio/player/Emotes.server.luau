-- The emote wheel's values for the clients (Kit.Emotes): ReplicatedStorage.DalbitPlayer.Emotes (a Configuration) carries
-- one attribute per Kit.Emotes number and string, and List and Groups as JSON. A List entry's anim key is resolved to its
-- id from Kit.Npc.Anim (an entry whose id is 0 or missing, not uploaded yet, is left out); EmoteWheel, the client
-- script, reads it.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Emotes. Mirror of studio/player/Emotes.server.luau in
-- the project folder.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")

local old = folder:FindFirstChild("Emotes")
if old then
	old:Destroy()
end

local list = {}
for _, entry in Kit.Emotes.List do
	local slice = { group = entry.group, ko = entry.ko, en = entry.en, loop = entry.loop, emote = entry.emote }
	if entry.anim then
		slice.id = Kit.Npc.Anim[entry.anim]
	end
	if entry.emote or (slice.id and slice.id ~= 0) then
		table.insert(list, slice)
	end
end

local config = Instance.new("Configuration")
config.Name = "Emotes"
for name, value in Kit.Emotes do
	if type(value) ~= "table" then
		config:SetAttribute(name, value)
	end
end
config:SetAttribute("List", HttpService:JSONEncode(list))
config:SetAttribute("Groups", HttpService:JSONEncode(Kit.Emotes.Groups))
config.Parent = folder
