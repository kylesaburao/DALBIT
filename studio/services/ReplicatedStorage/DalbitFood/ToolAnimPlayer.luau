--!strict
-- ToolAnimPlayer: a tool use's gesture played at once on the player's own Animator (brief 37 answers 5, 25, 84; the
-- server corrects a refusal). Thin Roblox glue over ToolAnim: the animation is Kit.Food.Tools.UseAnims' Kit.Npc.Anim
-- key for the use (LEFT-HANDED by Kit.Food.Hand.LeftHandedAttr on the player), played once at Kit.Food.Tools.UsePriority
-- (above the hold pose) with Kit.Food.Eat.AnimFade, loaded once per Animator and id. The Animator replicates it, so
-- others see the bite (answer 46). An id Kit does not name, or a load that fails, plays nothing (warned once per key).
--   A use holds the hand busy for ToolAnim.window: the gesture's length or the act's gap (Kit.Food.Eat.Gaps), the longer;
-- busy until then, a press is ignored (answer 25). The same span is when the hand's IK lets go of the arm (pausedUntil,
-- a server time HandArm.pauseWeight reads, as Hand.ATTR.HandPause).
--
--   ToolAnimPlayer.new(Kit) -> Player
--   player:play(character, use) -> boolean   false (warned once) when there is nothing to play; busy either way
--   player:stop()                            the gesture stopped and the hand free again (a refused use)
--   player:busy() -> boolean
--   player:pausedUntil() -> number?          the server time the gesture ends, nil when none plays
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolAnimPlayer. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ToolAnimPlayer.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolAnim = require("./ToolAnim")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit)) -- a type only, never run

local ToolAnimPlayer = {}
ToolAnimPlayer.__index = ToolAnimPlayer

-- Roblox's own class names and the asset id's content prefix
local ROBLOX = table.freeze({ Humanoid = "Humanoid", Animator = "Animator" })
local ASSET = "rbxassetid://"
-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

type Fields = {
	kit: KitT,
	tracks: { [Animator]: { [number]: AnimationTrack } },
	current: AnimationTrack?,
	untilClock: number,
	untilServer: number?,
	warned: { [string]: boolean },
}
export type Player = typeof(setmetatable({} :: Fields, ToolAnimPlayer))

function ToolAnimPlayer.new(kit: KitT): Player
	local self: Fields = {
		kit = kit,
		tracks = {},
		current = nil,
		untilClock = 0,
		untilServer = nil,
		warned = {},
	}
	setmetatable(self.tracks, WEAK) -- weak-keyed: a gone character's Animator drops out
	return setmetatable(self, ToolAnimPlayer)
end

local function warnOnce(self: Player, key: string, why: string)
	if self.warned[key] ~= true then
		self.warned[key] = true
		warn("ToolAnimPlayer: " .. why)
	end
end

local function animatorOf(character: Model): Animator?
	local humanoid = character:FindFirstChildOfClass(ROBLOX.Humanoid)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(ROBLOX.Animator) else nil
	return if animator ~= nil and animator:IsA(ROBLOX.Animator) then animator :: Animator else nil
end

local function trackFor(self: Player, animator: Animator, id: number, key: string): AnimationTrack?
	local mine = self.tracks[animator]
	if mine == nil then
		mine = {}
		self.tracks[animator] = mine
	end
	local track: AnimationTrack? = mine[id]
	if track ~= nil then
		return track
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = ASSET .. id
	local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
	if not ok then
		warnOnce(
			self,
			key,
			"cannot load " .. key .. " (" .. id .. "): " .. tostring(loaded) .. "; the gesture is not shown"
		)
		return nil
	end
	local T = self.kit.Food.Tools
	local priority = Enum.AnimationPriority:FromName(T.UsePriority)
	if priority ~= nil then
		loaded.Priority = priority
	else
		warnOnce(
			self,
			T.UsePriority,
			"no Enum.AnimationPriority." .. T.UsePriority .. ": " .. key .. " plays at its own"
		)
	end
	loaded.Looped = false
	mine[id] = loaded
	return loaded
end

function ToolAnimPlayer.play(self: Player, character: Model, use: ToolAnim.Use): boolean
	local kit = self.kit
	local T, E = kit.Food.Tools, kit.Food.Eat
	local owner = Players:GetPlayerFromCharacter(character)
	local left = owner ~= nil and owner:GetAttribute(kit.Food.Hand.LeftHandedAttr) == true
	local key = ToolAnim.animKey(use, left, T.UseAnims)
	local ids: { [string]: number } = kit.Npc.Anim
	local id = if key ~= nil then ids[key] else nil
	local animator = animatorOf(character)
	local track = if id ~= nil
			and id ~= 0
			and animator ~= nil
			and key ~= nil
		then trackFor(self, animator, id, key)
		else nil
	local length = if track ~= nil then track.Length else 0
	local window = ToolAnim.window(length, ToolAnim.gapFor(use, E.Gaps))
	self.untilClock = os.clock() + window
	self.untilServer = workspace:GetServerTimeNow() + window
	if track == nil then
		warnOnce(self, use, "no gesture for " .. use .. " (Kit.Food.Tools.UseAnims, Kit.Npc.Anim): the use plays still")
		self.current = nil
		return false
	end
	track:Play(E.AnimFade)
	self.current = track
	return true
end

function ToolAnimPlayer.stop(self: Player)
	local track = self.current
	if track ~= nil then
		track:Stop(self.kit.Food.Eat.AnimFade)
	end
	self.current, self.untilClock, self.untilServer = nil, 0, nil
end

function ToolAnimPlayer.busy(self: Player): boolean
	return os.clock() < self.untilClock
end

function ToolAnimPlayer.pausedUntil(self: Player): number?
	return self.untilServer
end

return ToolAnimPlayer
