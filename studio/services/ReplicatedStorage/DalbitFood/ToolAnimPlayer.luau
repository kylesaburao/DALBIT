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
--   A clip played by key (playClip: the blow on a hot piece) is held the same way: busy for the clip's length, the
-- hand's IK let go of the arm for it. A reaction (react: brief 74 item 4, a nod or a huff) is a second short track
-- that starts when the use gesture ends: it never holds the hand busy or pauses the IK, so a nod never slows eating,
-- and it is cancelled by stop(), a newer react or use, or a character that has gone.
--
--   ToolAnimPlayer.new(Kit) -> Player
--   player:play(character, use) -> boolean   false (warned once) when there is nothing to play; busy either way
--   player:playClip(character, key, left) -> boolean   plays Kit.Npc.Anim `key` (a Kit.Food.Eat.React.Clips Key; its Left
--                                            key when `left`, ToolAnim.clipKey) at use priority, busy for its length
--                                            (a missing id: false, warned once, busy for no time)
--   player:react(character, key, delaySeconds)   plays Kit.Npc.Anim `key` (the reaction's, its Left already chosen by
--                                            ToolReact) delaySeconds from now, at use priority, without busy or pause;
--                                            a missing id skips it (warned once)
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
	reaction: AnimationTrack?,
	reactToken: number,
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
		reaction = nil,
		reactToken = 0,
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

-- the Animator's track for a Kit.Npc.Anim key, nil (warned once when Kit has no id or the load fails) when there is none
local function trackOfKey(self: Player, character: Model, key: string?): AnimationTrack?
	if key == nil then
		return nil
	end
	local ids: { [string]: number } = self.kit.Npc.Anim
	local id = ids[key]
	local animator = animatorOf(character)
	if id == nil or id == 0 or animator == nil then
		return nil
	end
	return trackFor(self, animator, id, key)
end

-- a new gesture or a stop ends a reaction waiting to start or playing
local function endReaction(self: Player)
	self.reactToken += 1
	local playing = self.reaction
	if playing ~= nil then
		playing:Stop(self.kit.Food.Eat.AnimFade)
		self.reaction = nil
	end
end

-- plays the gesture `key` names, held busy for ToolAnim.window of its length and `gap`; false (warned once under
-- `warnKey`) when there is nothing to play
local function gesture(self: Player, character: Model, key: string?, gap: number, warnKey: string): boolean
	endReaction(self)
	local track = trackOfKey(self, character, key)
	local length = if track ~= nil then track.Length else 0
	local window = ToolAnim.window(length, gap)
	self.untilClock = os.clock() + window
	self.untilServer = workspace:GetServerTimeNow() + window
	if track == nil then
		warnOnce(
			self,
			warnKey,
			"no gesture for " .. warnKey .. " (Kit.Food.Tools.UseAnims, Kit.Npc.Anim): the use plays still"
		)
		self.current = nil
		return false
	end
	track:Play(self.kit.Food.Eat.AnimFade)
	self.current = track
	return true
end

function ToolAnimPlayer.play(self: Player, character: Model, use: ToolAnim.Use): boolean
	local kit = self.kit
	local owner = Players:GetPlayerFromCharacter(character)
	local left = owner ~= nil and owner:GetAttribute(kit.Food.Hand.LeftHandedAttr) == true
	local key = ToolAnim.animKey(use, left, kit.Food.Tools.UseAnims)
	return gesture(self, character, key, ToolAnim.gapFor(use, kit.Food.Eat.Gaps), use)
end

function ToolAnimPlayer.playClip(self: Player, character: Model, key: string, left: boolean): boolean
	local clipKey = ToolAnim.clipKey(key, left, self.kit.Food.Eat.React.Clips)
	return gesture(self, character, clipKey, 0, clipKey)
end

function ToolAnimPlayer.react(self: Player, character: Model, key: string, delaySeconds: number)
	endReaction(self)
	local mine = self.reactToken
	local function start()
		if self.reactToken ~= mine or character.Parent == nil then
			return
		end
		local track = trackOfKey(self, character, key)
		if track == nil then
			warnOnce(self, key, "no reaction clip " .. key .. " (Kit.Npc.Anim has no id for it yet): it is skipped")
			return
		end
		track:Play(self.kit.Food.Eat.AnimFade)
		self.reaction = track
	end
	if delaySeconds <= 0 then
		start()
	else
		task.delay(delaySeconds, start)
	end
end

function ToolAnimPlayer.stop(self: Player)
	endReaction(self)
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
