--!strict
-- PlayerBody: what the jobs do on a player's own character: its root part and a bow (the house's Bow animation, played on
-- the player's animator; nothing plays while the animation is not uploaded). ModuleScript at
-- ServerScriptService.DalbitWork.PlayerBody.
--
--   PlayerBody.rootOf(player) -> BasePart?          the character's humanoid root part
--   PlayerBody.bow(player, id, say)                 the bow animation id (Kit.Npc.Anim.Bow) played once; a load that fails
--                                                   is said (say(reason, message)) and skipped
local WorkPaths = require("./WorkPaths")

local PlayerBody = {}

local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
local NO_ASSET = 0 -- a Kit.Npc.Anim id not uploaded yet

local function humanoidOf(player: Player): Humanoid?
	local h = if player.Character ~= nil then player.Character:FindFirstChildOfClass(WorkPaths.Class.Humanoid) else nil
	return if h ~= nil and h:IsA("Humanoid") then h else nil
end

function PlayerBody.rootOf(player: Player): BasePart?
	local humanoid = humanoidOf(player)
	return if humanoid ~= nil then humanoid.RootPart else nil
end

function PlayerBody.bow(player: Player, id: number, say: (reason: string, message: string) -> ())
	local humanoid = humanoidOf(player)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(WorkPaths.Class.Animator) else nil
	if animator == nil or not animator:IsA("Animator") or id == NO_ASSET then
		return
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = ASSET_URI .. id
	local ok, track = pcall(function(): AnimationTrack
		return animator:LoadAnimation(anim)
	end)
	if ok then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		track:Play()
	else
		say("bow", "DalbitWork.PlayerBody: the bow did not load: " .. tostring(track))
	end
end

return PlayerBody
