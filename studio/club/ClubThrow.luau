--!strict
-- The glowstick throw (docs/detail-notes/b4-features-design.md item 6, "Club only"): the owner of the thrown sticks on
-- a show venue's floor (Kit.ShowVenues; one folder for every venue). A player's throw comes through the player system's sticks remote (Kit.Emotes.RemoteSticks, which
-- checks the verb, the aim, its own limiter, the Glowsticks attribute and a live character, then calls throw); the
-- crowds' come from ClubCrowdThrow on a peak drop, each venue's on this same floor (throwFrom). Values ClubThrowConfig
-- (the gap, the crowd's) and ClubThrowFlight (the flight and the floor, ReplicatedStorage.DalbitClub's); rules
-- ClubThrowRules; names ClubThrowNames (ReplicatedStorage.DalbitClub); the floor's keeper ClubStickFloor; the stick's
-- look ClubStick, the held sticks' own. It requires none of
-- the ClubLife graph (ClubLifeDeps waits for the NPC and sound modules): Kit by a typed require, the venues' boxes through
-- VenueHere (each venue's published ClubNames.Geometry attributes), read at each throw.
--
--   ClubThrow.throw(player, aim) -> boolean   a player's throw along aim (a unit vector): false, and nothing thrown,
--       -- with no character root, outside every show venue (VenueHere.at: a venue's box less its vestibule, from the
--       -- attributes it publishes on its Configuration; one not published holds nobody), within
--       -- Gap seconds of that player's last throw, or with a throw already in hand; else true
--   ClubThrow.throwFrom(model, aim) -> boolean -- any body's throw (a character or a crowd NPC), no zone or gap check:
--       -- false with a throw already in its hand. With the client animation switch on (NpcAnimSlots.enabled, brief 61
--       -- item 242) a body NpcAnimSlots holds (an NPC's) throws on the clients alone: the throw (ClubNpcThrow: the
--       -- server time and the aim) is written on its model's ClubThrowNames.Attr.Throw, the throw animation published
--       -- as its Shot record at the same time, and each client releases its own stick at its own track's Release
--       -- marker (ClubNpcSticks); the server makes no stick, and holds the hand busy ReleaseTime. An NPC the switch
--       -- finds unregistered throws as below, warned. Otherwise the OverarmThrow animation (AnimId) plays on its Animator and the
--       -- stick leaves the right hand at the animation's Release marker, or ReleaseTime after the start if no marker
--       -- comes first; with no Animator, or an animation that does not load, it leaves at ReleaseTime (warned); with
--       -- AnimId 0 it leaves at once
--   ClubThrow.start() -> Folder               the floor folder Workspace.<ClubThrowNames.Inst.Floor> (its Gap attribute
--       -- published for the DANCE HUD's cooldown) and the player-leave hook, made once; throw and throwFrom call it,
--       -- and ClubLifeSetup at the club's start
--   ClubThrow.stop()                          everything taken down: the hooks, the throws in hand, the floor's timers
--       -- and the folder with its sticks (ClubLifeSetup.teardown)
--
-- A thrown stick: one ClubStick (lit), physics alone (no venue's floor height is assumed), HandOffset ahead of the right hand along the aim, unanchored and collidable, the
-- server its network owner, launched at Speed along the aim plus Arc up (ClubThrowFlight.velocity) and tumbling at
-- Spin. It lands and lies loose, so anyone can kick it; there is no pickup. It glows Glow seconds, then fades over
-- FadeTime and is destroyed. At most MaxOnFloor of the server's glow at once (ClubStickFloor): one more and the oldest
-- fades first; the NPCs' client-only sticks are each client's own pool and never count here. The floor sticks
-- outlive their thrower (a player who leaves only loses the gap record). Each client colours them with the club's wash
-- (StickColor).
-- State: this module owns `state` (below), written here alone: the folder, its connections, each player's last throw,
-- the floor's keeper, the throws in hand, the NPC animation modules once found and the warnings' times.
-- ModuleScript at ServerScriptService.DalbitClub.ClubThrow. Mirror of studio/club/ClubThrow.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local LifeNames = require("./ClubLifeNames")
local ClubStick = require("./ClubStick")
local Config = require("./ClubThrowConfig")
local Rules = require("./ClubThrowRules")

local M = LifeNames.Module
-- the other folders' modules: each one's type from its fixed location (never run)
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type VenueNames = typeof(require(ReplicatedStorage.DalbitClub.VenueNames))
type ThrowNames = typeof(require(ReplicatedStorage.DalbitClub.ClubThrowNames))
type VenueHere = typeof(require(ReplicatedStorage.DalbitClub.VenueHere))
type Flight = typeof(require(ReplicatedStorage.DalbitClub.ClubThrowFlight))
type StickFloor = typeof(require(ReplicatedStorage.DalbitClub.ClubStickFloor))
type NpcThrow = typeof(require(ReplicatedStorage.DalbitClub.ClubNpcThrow))
type NpcAnimSlots = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimSlots))
type NpcAnimNames = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimNames))
type SlotNpc = typeof(assert(require(ServerScriptService.DalbitNpcs.NpcAnimSlots).forModel(nil :: never), "a body"))
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local VenueNames = require(Shared:WaitForChild(M.VenueNames)) :: VenueNames
local Names = require(Shared:WaitForChild(M.ClubThrowNames)) :: ThrowNames
local VenueHere = require(Shared:WaitForChild(M.VenueHere)) :: VenueHere
local Flight = require(Shared:WaitForChild(Names.Module.ClubThrowFlight)) :: Flight
local StickFloor = require(Shared:WaitForChild(Names.Module.ClubStickFloor)) :: StickFloor
local NpcThrow = require(Shared:WaitForChild(Names.Module.ClubNpcThrow)) :: NpcThrow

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
	Unheld = "unheld",
})

local ClubThrow = {}

-- the NPC animation modules (ServerScriptService.DalbitNpcs'), found on the first throw
type NpcAnim = { slots: NpcAnimSlots, names: NpcAnimNames }
type Floor = typeof(StickFloor.new(nil :: never))
-- a throw in hand, waiting for its release
type Pending = { connections: { RBXScriptConnection }, timer: thread? }

local state = {
	folder = nil :: Folder?,
	connections = {} :: { RBXScriptConnection },
	last = {} :: { [Player]: number },
	floor = nil :: Floor?,
	npcAnim = nil :: NpcAnim?,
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
	state.floor = StickFloor.new(Flight)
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
	local at = hand.Position + aim * Flight.HandOffset
	local stick = ClubStick.new(Kit, true)
	stick.Anchored = false
	stick.CanCollide = true
	stick.CanTouch = true
	stick.CFrame = CFrame.lookAt(at, at + aim)
	stick.Parent = folder
	stick:SetNetworkOwner(nil)
	local vx, vy, vz = Flight.velocity(aim.X, aim.Y, aim.Z, Flight.Speed, Flight.Arc)
	stick.AssemblyLinearVelocity = Vector3.new(vx, vy, vz)
	stick.AssemblyAngularVelocity = stick.CFrame.RightVector * Flight.Spin
	local floor = state.floor
	if floor ~= nil then
		floor:keep(stick)
	end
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
	anim.AnimationId = Names.AssetPrefix .. tostring(Flight.AnimId)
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

-- the NPC animation modules, found once (nil, warned, while ServerScriptService.DalbitNpcs lacks them)
local function npcAnimOf(): NpcAnim?
	local found = state.npcAnim
	if found ~= nil then
		return found
	end
	local npcs = ServerScriptService:FindFirstChild(M.DalbitNpcs)
	local slots = if npcs ~= nil then npcs:FindFirstChild(Names.Module.NpcAnimSlots) else nil
	local names = if npcs ~= nil then npcs:FindFirstChild(Names.Module.NpcAnimNames) else nil
	if slots == nil or names == nil then
		say(WHY.Unheld, "ServerScriptService.DalbitNpcs has no NpcAnimSlots: every throw is the server's")
		return nil
	end
	found = {
		slots = require(slots :: ModuleScript) :: NpcAnimSlots,
		names = require(names :: ModuleScript) :: NpcAnimNames,
	}
	state.npcAnim = found
	return found
end

-- with the switch on, model's NPC body and the modules that publish its throw; nil for a player's character, with
-- the switch off, or for a body NpcAnimSlots does not hold (warned: it throws as the server's)
local function clientBody(model: Model): (SlotNpc?, NpcAnim?)
	if Players:GetPlayerFromCharacter(model) ~= nil then
		return nil, nil
	end
	local npcAnim = npcAnimOf()
	if npcAnim == nil or not npcAnim.slots.enabled() then
		return nil, nil
	end
	local npc = npcAnim.slots.forModel(model)
	if npc == nil then
		say(WHY.Unheld, model.Name .. " is no body NpcAnimSlots holds: its stick is the server's")
		return nil, nil
	end
	return npc, npcAnim
end

-- an NPC's client-only throw: its stamp and aim on the model, the throw animation as its Shot record from the same
-- stamp, and the hand busy ReleaseTime (the header)
local function clientThrow(npcAnim: NpcAnim, npc: SlotNpc, model: Model, aim: Vector3)
	ClubThrow.start() -- the floor folder each client's stick lands in
	local start = workspace:GetServerTimeNow()
	model:SetAttribute(Names.Attr.Throw, NpcThrow.pack({ at = start, ax = aim.X, ay = aim.Y, az = aim.Z }))
	local names = npcAnim.names
	npcAnim.slots.play(npc, names.Slot.Shot, {
		id = Flight.AnimId,
		clock = names.Clock.Server,
		start = start,
		rate = 1,
		looped = false,
	})
	local p: Pending = { connections = {}, timer = nil }
	state.pending[model] = p
	p.timer = task.delay(Flight.ReleaseTime, function()
		p.timer = nil
		if state.pending[model] == p then
			state.pending[model] = nil
		end
	end)
end

function ClubThrow.throwFrom(model: Model, aim: Vector3): boolean
	if state.pending[model] ~= nil then
		say(WHY.Busy, model.Name .. " already has a throw in hand: this one is refused")
		return false
	end
	if Flight.AnimId == 0 then
		release(model, aim)
		return true
	end
	local npc, npcAnim = clientBody(model)
	if npc ~= nil and npcAnim ~= nil then
		clientThrow(npcAnim, npc, model, aim)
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
	p.timer = task.delay(Flight.ReleaseTime, function()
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
	if VenueHere.at(root.Position) == nil then
		if VenueHere.config(VenueNames.Default) == nil then
			say(
				WHY.Boxes,
				"ECLIPSE's Configuration is not there (ClubLife not running): " .. player.Name .. "'s throw refused"
			)
		else
			say(WHY.Zone, player.Name .. " threw outside the show venues: refused")
		end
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
	local floor = state.floor
	state.floor = nil
	if floor ~= nil then
		floor:clear()
	end
	table.clear(state.last)
	local folder = state.folder
	state.folder = nil
	if folder ~= nil then
		folder:Destroy()
	end
end

return table.freeze(ClubThrow)
