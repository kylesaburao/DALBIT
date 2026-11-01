--!strict
-- The glowstick throw (docs/detail-notes/b4-features-design.md item 6, "Club only"): the owner of the thrown sticks on
-- ECLIPSE's floor. A player's throw comes through the player system's sticks remote (Kit.Emotes.RemoteSticks, which
-- checks the verb, the aim, its own limiter, the Glowsticks attribute and a live character, then calls throw); the
-- crowd's come from ClubLifeDancer on a peak drop (throwFrom). Values ClubThrowConfig; rules ClubThrowRules; names
-- ClubThrowNames (ReplicatedStorage.DalbitClub); the stick's look ClubStick, the held sticks' own. It requires none of
-- the ClubLife graph (ClubLifeDeps waits for the NPC and sound modules): Kit by a typed require, the club's boxes from
-- ClubLife's published attributes (ClubNames.Geometry), read at each throw.
--
--   ClubThrow.throw(player, aim) -> boolean   a player's throw along aim (a unit vector): false, and nothing thrown,
--       -- with no character root, outside the club (the club box less its vestibule, ClubZone.inClub, from the boxes
--       -- ClubLife publishes on ReplicatedStorage.ClubLife; none published, no throw), within
--       -- Gap seconds of that player's last throw, or with a throw already in hand; else true
--   ClubThrow.throwFrom(model, aim) -> boolean -- any body's throw (a character or a crowd NPC), no zone or gap check:
--       -- false with a throw already in its hand. The OverarmThrow animation (AnimId) plays on its Animator and the
--       -- stick leaves the right hand at the animation's Release marker, or ReleaseTime after the start if no marker
--       -- comes first; with no Animator, or an animation that does not load, it leaves at ReleaseTime (warned); with
--       -- AnimId 0 it leaves at once
--   ClubThrow.start() -> Folder               the floor folder Workspace.<ClubThrowNames.Inst.Floor> (its Gap attribute
--       -- published for the DANCE HUD's cooldown) and the player-leave hook, made once; throw and throwFrom call it,
--       -- and ClubLifeSetup at the club's start
--   ClubThrow.stop()                          everything taken down: the hooks, the throws in hand, the floor's timers
--       -- and the folder with its sticks (ClubLifeSetup.teardown)
--
-- A thrown stick: one ClubStick (lit), HandOffset ahead of the right hand along the aim, unanchored and collidable, the
-- server its network owner, launched at Speed along the aim plus Arc up (ClubThrowRules.velocity) and tumbling at
-- Spin. It lands and lies loose, so anyone can kick it; there is no pickup. It glows Glow seconds, then fades over
-- FadeTime and is destroyed. At most MaxOnFloor glow at once: one more and the oldest fades first. The floor sticks
-- outlive their thrower (a player who leaves only loses the gap record). Each client colours them with the club's wash
-- (StickColor).
-- State: this module owns `state` (below), written here alone: the folder, its connections, each player's last throw,
-- the glowing sticks oldest first, every stick record with its timer, the throws in hand and the warnings' times.
-- ModuleScript at ServerScriptService.DalbitClub.ClubThrow. Mirror of studio/club/ClubThrow.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local LifeNames = require("./ClubLifeNames")
local ClubStick = require("./ClubStick")
local Config = require("./ClubThrowConfig")
local Rules = require("./ClubThrowRules")

local M = LifeNames.Module
-- the other folders' modules: each one's type from its fixed location (never run)
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ThrowNames = typeof(require(ReplicatedStorage.DalbitClub.ClubThrowNames))
type ClubZone = typeof(require(ReplicatedStorage.DalbitClub.ClubZone))
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local ClubNames = require(Shared:WaitForChild(M.ClubNames)) :: ClubNames
local ATTR = ClubNames.Geometry
local Names = require(Shared:WaitForChild(M.ClubThrowNames)) :: ThrowNames
local ClubZone = require(Shared:WaitForChild(M.ClubZone)) :: ClubZone

local Kit = require(ServerStorage:WaitForChild(M.DalbitBuild):WaitForChild(M.Kit)) :: Kit
local CLASS = Names.Class
local RIGHT = ClubStick.HANDS[1]
local MIN_AIM = 1e-3 -- an aim shorter than this has no direction
-- the warnings' reasons (keys of state.warned)
local WHY = table.freeze({
	Body = "body",
	Boxes = "boxes",
	Zone = "zone",
	Gap = "gap",
	Busy = "busy",
	Hand = "hand",
	Anim = "anim",
})

local ClubThrow = {}

-- a stick on the floor and its timer (its glow's end, then its fade's)
type Stick = { part: Part, light: PointLight?, timer: thread? }
-- a throw in hand, waiting for its release
type Pending = { connections: { RBXScriptConnection }, timer: thread? }

local state = {
	folder = nil :: Folder?,
	connections = {} :: { RBXScriptConnection },
	last = {} :: { [Player]: number },
	glowing = {} :: { Stick },
	sticks = {} :: { [Stick]: boolean },
	pending = {} :: { [Model]: Pending },
	warned = {} :: { [string]: number },
}

-- a warning, at most one per reason every WarnGap seconds
local function say(reason: string, text: string)
	local now = os.clock()
	local at = state.warned[reason]
	if at == nil or now - at >= Config.WarnGap then
		state.warned[reason] = now
		warn("ClubThrow: " .. text)
	end
end

function ClubThrow.start(): Folder
	local folder = state.folder
	if folder ~= nil and folder.Parent ~= nil then
		return folder
	end
	ClubThrow.stop()
	local old = workspace:FindFirstChild(Names.Inst.Floor)
	if old ~= nil then
		old:Destroy()
	end
	local made = Instance.new(CLASS.Folder) :: Folder
	made.Name = Names.Inst.Floor
	made:SetAttribute(Names.Attr.Gap, Config.Gap)
	made.Parent = workspace
	state.folder = made
	table.insert(
		state.connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			state.last[player] = nil
			local character = player.Character
			if character ~= nil then
				local p = state.pending[character]
				if p ~= nil then
					for _, c in p.connections do
						c:Disconnect()
					end
					if p.timer ~= nil then
						task.cancel(p.timer)
					end
					state.pending[character] = nil
				end
			end
		end)
	)
	return made
end

-- the stick fades out, then is gone
local function fade(s: Stick)
	local i = table.find(state.glowing, s)
	if i ~= nil then
		table.remove(state.glowing, i)
	end
	local part = s.part
	local info = TweenInfo.new(Config.FadeTime)
	TweenService:Create(part, info, { Transparency = 1 }):Play()
	if s.light ~= nil then
		TweenService:Create(s.light, info, { Brightness = 0 }):Play()
	end
	s.timer = task.delay(Config.FadeTime, function()
		s.timer = nil
		state.sticks[s] = nil
		part:Destroy()
	end)
end

-- the stick is on the floor: it glows Glow seconds, and the oldest fade past MaxOnFloor
local function keep(part: Part)
	local s: Stick = { part = part, light = ClubStick.light(part), timer = nil }
	state.sticks[s] = true
	table.insert(state.glowing, s)
	for _ = 1, Rules.overflow(#state.glowing, Config.MaxOnFloor) do
		local oldest = state.glowing[1]
		if oldest.timer ~= nil then
			task.cancel(oldest.timer)
			oldest.timer = nil
		end
		fade(oldest)
	end
	s.timer = task.delay(Config.Glow, function()
		s.timer = nil
		fade(s)
	end)
end

-- the right hand (R15's, else R6's arm)
local function handOf(model: Model): BasePart?
	local hand = model:FindFirstChild(RIGHT.hand) or model:FindFirstChild(RIGHT.arm)
	if hand ~= nil and hand:IsA(CLASS.BasePart) then
		return hand :: BasePart
	end
	return nil
end

-- the stick leaves model's right hand along aim
local function release(model: Model, aim: Vector3)
	local folder = ClubThrow.start()
	local hand = handOf(model)
	if hand == nil then
		say(WHY.Hand, model.Name .. " has no right hand: its throw is lost")
		return
	end
	local at = hand.Position + aim * Config.HandOffset
	local stick = ClubStick.new(Kit, true)
	stick.Anchored = false
	stick.CanCollide = true
	stick.CanTouch = true
	stick.CFrame = CFrame.lookAt(at, at + aim)
	stick.Parent = folder
	stick:SetNetworkOwner(nil)
	local vx, vy, vz = Rules.velocity(aim.X, aim.Y, aim.Z, Config.Speed, Config.Arc)
	stick.AssemblyLinearVelocity = Vector3.new(vx, vy, vz)
	stick.AssemblyAngularVelocity = stick.CFrame.RightVector * Config.Spin
	keep(stick)
end

-- the throw animation on model's Animator, loaded and played; nil (warned) when it cannot play
local function playThrow(model: Model): AnimationTrack?
	local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(CLASS.Animator) else nil
	if animator == nil then
		say(WHY.Anim, model.Name .. " has no Animator: the stick leaves at ReleaseTime, without the throw animation")
		return nil
	end
	local anim = Instance.new(CLASS.Animation) :: Animation
	anim.AnimationId = Names.AssetPrefix .. tostring(Config.AnimId)
	local ok, loaded = pcall(function(): AnimationTrack
		return (animator :: Animator):LoadAnimation(anim)
	end)
	if not ok then
		anim:Destroy()
		say(WHY.Anim, "the throw animation did not load (" .. tostring(loaded) .. "): the stick leaves at ReleaseTime")
		return nil
	end
	local track = loaded :: AnimationTrack
	track.Stopped:Once(function()
		track:Destroy()
		anim:Destroy()
	end)
	track:Play()
	return track
end

-- whether p is in the club (less its vestibule), by the boxes ClubLife publishes; nil while none are published
local function inClub(p: Vector3): boolean?
	local config = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	if config == nil then
		return nil
	end
	local lo, hi = config:GetAttribute(ATTR.ClubMin), config:GetAttribute(ATTR.ClubMax)
	local vLo, vHi = config:GetAttribute(ATTR.VestibuleMin), config:GetAttribute(ATTR.VestibuleMax)
	if typeof(lo) ~= "Vector3" or typeof(hi) ~= "Vector3" or typeof(vLo) ~= "Vector3" or typeof(vHi) ~= "Vector3" then
		return nil
	end
	return ClubZone.inClub(p, lo, hi, vLo, vHi)
end

function ClubThrow.throwFrom(model: Model, aim: Vector3): boolean
	if state.pending[model] ~= nil then
		say(WHY.Busy, model.Name .. " already has a throw in hand: this one is refused")
		return false
	end
	if Config.AnimId == 0 then
		release(model, aim)
		return true
	end
	local track = playThrow(model)
	local p: Pending = { connections = {}, timer = nil }
	state.pending[model] = p
	local function done()
		state.pending[model] = nil
		for _, c in p.connections do
			c:Disconnect()
		end
		if p.timer ~= nil then
			task.cancel(p.timer)
			p.timer = nil
		end
	end
	local function go()
		if state.pending[model] == p then
			done()
			release(model, aim)
		end
	end
	if track ~= nil then
		table.insert(p.connections, track:GetMarkerReachedSignal(Names.Marker.Release):Connect(go))
	end
	table.insert(
		p.connections,
		model.AncestryChanged:Connect(function()
			if model.Parent == nil then
				done()
			end
		end)
	)
	p.timer = task.delay(Config.ReleaseTime, function()
		p.timer = nil
		go()
	end)
	return true
end

function ClubThrow.throw(player: Player, aim: Vector3): boolean
	local character = player.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	if character == nil or root == nil or aim.Magnitude < MIN_AIM then
		say(WHY.Body, player.Name .. "'s throw has no character root or no aim: refused")
		return false
	end
	local here = inClub(root.Position)
	if here == nil then
		say(
			WHY.Boxes,
			"ReplicatedStorage.ClubLife has no club boxes (ClubLife not running): " .. player.Name .. "'s throw refused"
		)
		return false
	end
	if not here then
		say(WHY.Zone, player.Name .. " threw outside the club: refused")
		return false
	end
	local now = os.clock()
	if not Rules.ready(state.last[player], now, Config.Gap) then
		say(WHY.Gap, player.Name .. " threw within the gap of the last throw: refused")
		return false
	end
	if not ClubThrow.throwFrom(character, aim.Unit) then
		return false
	end
	state.last[player] = now
	return true
end

function ClubThrow.stop()
	for _, c in state.connections do
		c:Disconnect()
	end
	table.clear(state.connections)
	for _, p in state.pending do
		for _, c in p.connections do
			c:Disconnect()
		end
		if p.timer ~= nil then
			task.cancel(p.timer)
		end
	end
	table.clear(state.pending)
	for s in state.sticks do
		if s.timer ~= nil then
			task.cancel(s.timer)
		end
	end
	table.clear(state.sticks)
	table.clear(state.glowing)
	table.clear(state.last)
	local folder = state.folder
	state.folder = nil
	if folder ~= nil then
		folder:Destroy()
	end
end

return table.freeze(ClubThrow)
