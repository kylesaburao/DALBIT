--!strict
-- The local player's wobbly walk (6b3-D D4; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md), on each client: while
-- the character's Kit.Food.Tipsy.LevelAttribute shows the walk (Tipsy.effects' Walk; REDUCE MOTION keeps it) and the
-- character runs faster than Kit.Food.Tipsy.Walk.Moving, the uploaded loop WobblyWalk (Walk.Anim) plays at Action
-- priority over Roblox's walk, blended in and out over Walk.Fade. Its rate is Tipsy.walkRate for the Humanoid's actual
-- WalkSpeed and the rig's height scale, so its feet stay planted: rate 1 at the tipsy walk speed Sprint.client sets,
-- SprintScale while sprinting. It stops in the air, seated and below the gate. The animation id is a stand-in of 0
-- until the user's upload: then nothing plays and it warns at most every Kit.Food.Tipsy.WarnGap seconds. The track is
-- the local player's own, so Roblox replicates it to everyone. NPCs' walk is the NPC side's.
-- Watched per character (its attribute and Humanoid signals, stored and disconnected when the character goes); nothing
-- runs per frame.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.TipsyWalk. Mirror of
-- studio/player/client/TipsyWalk.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAMES = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	Humanoid = "Humanoid",
	Animator = "Animator",
	AssetPrefix = "rbxassetid://",
})

-- the shared Kit's type from its static path; the runtime require below waits for it by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local this = script
local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local Tipsy = require("./Tipsy")

local RULES = Kit.Food.Tipsy
local WALK = RULES.Walk
local LEVEL: string = RULES.LevelAttribute
local ON_FOOT = table.freeze({
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
})

local player = Players.LocalPlayer
local lastWarn: number? = nil

local function warnMissing()
	local now = os.clock()
	if lastWarn ~= nil and now - lastWarn < RULES.WarnGap then
		return
	end
	lastWarn = now
	warn("TipsyWalk: WobblyWalk has no uploaded animation id yet (Kit.Food.Tipsy.Walk.Anim 0); the walk is not shown")
end

local characterConnections: { RBXScriptConnection } = {}
local stopTrack: (() -> ())? = nil

local function unwatch()
	for _, c in characterConnections do
		c:Disconnect()
	end
	table.clear(characterConnections)
	if stopTrack ~= nil then
		stopTrack()
		stopTrack = nil
	end
end

local function watch(character: Model)
	unwatch()
	local humanoid = character:WaitForChild(NAMES.Humanoid) :: Humanoid
	local animator = humanoid:WaitForChild(NAMES.Animator) :: Animator
	local speed = 0
	local onFoot = ON_FOOT[humanoid:GetState()] == true
	local track: AnimationTrack? = nil

	local function loaded(): AnimationTrack?
		if track ~= nil then
			return track
		end
		if WALK.Anim == 0 then
			warnMissing()
			return nil
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = NAMES.AssetPrefix .. WALK.Anim
		local ok, result = pcall(animator.LoadAnimation, animator, animation)
		if not ok then
			warn("TipsyWalk: cannot load WobblyWalk: " .. tostring(result))
			return nil
		end
		local made = result :: AnimationTrack
		made.Priority = Enum.AnimationPriority.Action
		made.Looped = true
		track = made
		return made
	end

	local function update()
		local value = character:GetAttribute(LEVEL)
		local level = if type(value) == "number" then value else 0
		local shows = Tipsy.effects(RULES, level, false).Walk and onFoot and speed > WALK.Moving
		local current = track
		if not shows then
			if current ~= nil and current.IsPlaying then
				current:Stop(WALK.Fade)
			end
			return
		end
		local walk = loaded()
		if walk == nil then
			return
		end
		local rate = Tipsy.walkRate(RULES, humanoid.WalkSpeed, Tipsy.heightScale(RULES, humanoid.HipHeight))
		if not walk.IsPlaying then
			walk:Play(WALK.Fade, 1, rate)
		else
			walk:AdjustSpeed(rate)
		end
	end

	stopTrack = function()
		local current = track
		if current ~= nil and current.IsPlaying then
			current:Stop(WALK.Fade)
		end
	end
	characterConnections[#characterConnections + 1] = character:GetAttributeChangedSignal(LEVEL):Connect(update)
	characterConnections[#characterConnections + 1] = humanoid.Running:Connect(function(s: number)
		speed = s
		update()
	end)
	characterConnections[#characterConnections + 1] = humanoid.StateChanged:Connect(function(_, new)
		onFoot = ON_FOOT[new] == true
		update()
	end)
	characterConnections[#characterConnections + 1] = humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(update)
	characterConnections[#characterConnections + 1] = humanoid:GetPropertyChangedSignal("HipHeight"):Connect(update)
	update()
end

-- the script's own connections: they last as long as the LocalPlayer does
local connections = {
	player.CharacterAdded:Connect(watch),
	player.CharacterRemoving:Connect(unwatch),
}
local stopping: RBXScriptConnection
stopping = this.Destroying:Connect(function()
	stopping:Disconnect()
	for _, c in connections do
		c:Disconnect()
	end
	unwatch()
end)

local character = player.Character
if character ~= nil then
	task.spawn(watch, character)
end
