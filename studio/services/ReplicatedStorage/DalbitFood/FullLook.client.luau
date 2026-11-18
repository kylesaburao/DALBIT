--!strict
-- The full diner's look on the player's own client (brief 74 item 15), thin wiring over the pure FullRules. FoodMeals
-- sets the player attribute MealFullAt (server time, EatDepthNames.ATTR.MealFullAt) when a meal's bites pass
-- Kit.Food.Eat.Full.Bites. From then a try runs every GapMin to GapMax seconds (a task.delay chain, no polling): it
-- plays a sigh or a pat (SlowSigh, SlowPat, LEFT-HANDED the mirrored arm) when its roll falls under the chance, which
-- fades to 0 over FadeSeconds, and only while the player is seated or idle with no use gesture playing (an Animator
-- track at Kit.Food.Tools.UsePriority) and no emote or dance (Kit.Food.Tools.StowFoodAttribute). It plays as a
-- ToolAnimPlayer reaction, so it never holds the hand busy; an id Kit.Npc.Anim has not got yet skips it, warned once.
-- Look only: eating is never limited. A new MealFullAt (or none) starts or ends the chain.
-- Script (RunContext Client by its meta file) at ReplicatedStorage.DalbitFood.FullLook. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FullLook.client.luau.
local Players = game:GetService("Players")

local EatDepthNames = require("./EatDepthNames")
local FullRules = require("./FullRules")
local Scope = require("./Scope")
local ToolAnimPlayer = require("./ToolAnimPlayer")
local Kit = require("../DalbitShared/Kit")

local session = Scope.new() -- the script's own lifetime
local player = Players.LocalPlayer
local E, T = Kit.Food.Eat, Kit.Food.Tools
local anim = ToolAnimPlayer.new(Kit)
local rng = Random.new()
local token = 0 -- a new chain, or none, invalidates the one waiting
local ROBLOX = table.freeze({ Humanoid = "Humanoid", Animator = "Animator" })

-- whether any of the character's Animator tracks is a use gesture playing
local function usingNow(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass(ROBLOX.Humanoid)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(ROBLOX.Animator) else nil
	local use = Enum.AnimationPriority:FromName(T.UsePriority)
	if animator == nil or use == nil or not animator:IsA(ROBLOX.Animator) then
		return false
	end
	for _, track in (animator :: Animator):GetPlayingAnimationTracks() do
		if track.Priority == use then
			return true
		end
	end
	return false
end

local function stateOf(character: Model, humanoid: Humanoid): FullRules.State
	return {
		seated = humanoid.Sit,
		idle = humanoid.MoveDirection.Magnitude == 0,
		using = usingNow(character),
		emoting = character:GetAttribute(T.StowFoodAttribute) == true,
	}
end

-- plays the roll's clip on the character, the LEFT-HANDED arm for a LEFT-HANDED player
local function play(character: Model, roll: number)
	local clip = E.React.Clips[FullRules.pick(roll)]
	local left = player:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
	anim:react(character, if left then clip.Left else clip.Key, 0)
end

local function attempt(fullAt: number)
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	if character == nil or humanoid == nil or not humanoid:IsA(ROBLOX.Humanoid) then
		return
	end
	if
		FullRules.mayPlay(stateOf(character, humanoid :: Humanoid))
		and FullRules.due(rng:NextNumber(), workspace:GetServerTimeNow(), fullAt, E.Full)
	then
		play(character, rng:NextNumber())
	end
end

local function schedule(fullAt: number)
	token += 1
	local mine = token
	local function wait()
		if FullRules.chance(workspace:GetServerTimeNow(), fullAt, E.Full) <= 0 then
			return
		end
		task.delay(FullRules.gap(rng:NextNumber(), E.Full), function()
			if token ~= mine then
				return
			end
			attempt(fullAt)
			wait()
		end)
	end
	wait()
end

local function restart()
	token += 1
	local fullAt = player:GetAttribute(EatDepthNames.ATTR.MealFullAt)
	if type(fullAt) == "number" then
		schedule(fullAt)
	end
end

session:add(player:GetAttributeChangedSignal(EatDepthNames.ATTR.MealFullAt):Connect(restart))
session:add(function()
	token += 1
	anim:stop()
end)
restart()
