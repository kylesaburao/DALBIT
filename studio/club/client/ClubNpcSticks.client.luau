--!strict
-- The NPCs' glowstick throws on this client (brief 61 item 242; the user's answer 3: each client shows the throw on its
-- own clock). With the client animation switch on, ClubThrow writes an NPC's throw on its model
-- (ClubThrowNames.Attr.Throw, packed by ClubNpcThrow: the server time and the aim) and publishes the throw animation as
-- its Shot record from the same stamp, which this client's NPC animation runner plays on the body's Animator. Here the
-- stick leaves the hand at that track's Release marker (the Animator's AnimationPlayed, or a track already playing when
-- the throw arrives), or at the stamp plus ClubThrowFlight.ReleaseTime on this client's ListenerClock if no marker comes
-- first; a throw already past (ClubNpcThrow.releaseIn: a body streaming in, a client joining) throws nothing.
-- The stick: a clone of the thrower's held stick (the lit one where it holds one: ClubDance.sticks lights the right
-- hand's), its weld dropped, HandOffset ahead of it along the aim, unanchored and collidable, launched as ClubThrow
-- launches a player's (ClubThrowFlight.velocity, Spin). It lies in Workspace.<ClubThrowNames.Inst.Floor>, the server's
-- floor folder, so StickColor paints it as it lands and the folder's end takes it; it glows and fades in this client's
-- own ClubStickFloor pool, MaxOnFloor of the NPCs' sticks apart from the server's players' sticks. It lives on this
-- client alone: nobody else can bump it. Bodies are found by NpcAnimNames.Tag.Body.
-- State: this script owns each tagged body's connection and each throw in hand (its connections and timer), dropped
-- with the body; every warning is said once per reason (ClubWarn).
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubNpcSticks. Mirror of
-- studio/club/client/ClubNpcSticks.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ListenerClock = require("../DalbitMix/ListenerClock")
local NpcAnimNames = require("../DalbitNpcs/NpcAnimNames")
local N = require("./ClubClientNames")
local ClubWarn = require("./ClubWarn")
local Flight = require("./ClubThrowFlight")
local Names = require("./ClubThrowNames")
local NpcThrow = require("./ClubNpcThrow")
local StickFloor = require("./ClubStickFloor")

local CLASS = Names.Class
local THROW_ID = Names.AssetPrefix .. tostring(Flight.AnimId)

local say = ClubWarn.new(script.Name, warn)
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
local floor = StickFloor.new(Flight)

-- a throw waiting for its release
type Pending = { connections: { RBXScriptConnection }, timer: thread? }
local pending: { [Model]: Pending } = {}
local watched: { [Model]: RBXScriptConnection? } = {}

local function drop(model: Model)
	local p = pending[model]
	if p == nil then
		return
	end
	pending[model] = nil
	for _, c in p.connections do
		c:Disconnect()
	end
	if p.timer ~= nil then
		task.cancel(p.timer)
	end
end

-- the held stick the throw copies: the lit one, else any
local function heldStick(model: Model): BasePart?
	local name = life:GetAttribute(N.Config.StickName)
	local any: BasePart? = nil
	for _, child in model:GetChildren() do
		if child.Name == name and child:IsA(CLASS.BasePart) then
			if child:FindFirstChildOfClass(CLASS.PointLight) ~= nil then
				return child :: BasePart
			end
			any = child :: BasePart
		end
	end
	return any
end

-- the stick leaves model's hand along aim
local function release(model: Model, aim: Vector3)
	local folder = workspace:FindFirstChild(Names.Inst.Floor)
	if folder == nil then
		say("no floor folder: an NPC's throw is lost", model.Name)
		return
	end
	local held = heldStick(model)
	if held == nil then
		say("no held stick: an NPC's throw is lost", model.Name)
		return
	end
	local stick = held:Clone()
	for _, child in stick:GetChildren() do
		if not child:IsA(CLASS.PointLight) then
			child:Destroy()
		end
	end
	local at = held.Position + aim * Flight.HandOffset
	stick.Anchored = false
	stick.Massless = false
	stick.CanCollide = true
	stick.CanTouch = true
	stick.CanQuery = true
	stick.CFrame = CFrame.lookAt(at, at + aim)
	local vx, vy, vz = Flight.velocity(aim.X, aim.Y, aim.Z, Flight.Speed, Flight.Arc)
	stick.AssemblyLinearVelocity = Vector3.new(vx, vy, vz)
	stick.AssemblyAngularVelocity = stick.CFrame.RightVector * Flight.Spin
	stick.Parent = folder
	floor:keep(stick)
end

-- the body's Animator, or nil
local function animatorOf(model: Model): Animator?
	local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid)
	return if humanoid ~= nil then humanoid:FindFirstChildOfClass(CLASS.Animator) :: Animator? else nil
end

local function isThrow(track: AnimationTrack): boolean
	local animation: Animation? = track.Animation
	return animation ~= nil and animation.AnimationId == THROW_ID
end

-- model's latest throw, released at its track's marker or its stamp's (the header)
local function onThrow(model: Model)
	drop(model)
	local text = model:GetAttribute(Names.Attr.Throw)
	if type(text) ~= "string" then
		return
	end
	local throw = NpcThrow.unpack(text)
	if throw == nil then
		say("a malformed throw", text)
		return
	end
	local wait = NpcThrow.releaseIn(throw.at, Flight.ReleaseTime, ListenerClock.now())
	if wait == nil then
		return
	end
	local aim = Vector3.new(throw.ax, throw.ay, throw.az)
	local p: Pending = { connections = {}, timer = nil }
	pending[model] = p
	local function go()
		if pending[model] == p then
			drop(model)
			release(model, aim)
		end
	end
	local function hook(track: AnimationTrack)
		if isThrow(track) then
			table.insert(p.connections, track:GetMarkerReachedSignal(Names.Marker.Release):Connect(go))
		end
	end
	local animator = animatorOf(model)
	if animator ~= nil then
		table.insert(p.connections, animator.AnimationPlayed:Connect(hook))
		for _, track in animator:GetPlayingAnimationTracks() do
			hook(track)
		end
	end
	p.timer = task.delay(wait, function()
		p.timer = nil
		go()
	end)
end

local function watch(instance: Instance)
	if not instance:IsA(CLASS.Model) or watched[instance :: Model] ~= nil then
		return
	end
	local model = instance :: Model
	watched[model] = model:GetAttributeChangedSignal(Names.Attr.Throw):Connect(function()
		onThrow(model)
	end)
	onThrow(model)
end

local function unwatch(instance: Instance)
	if not instance:IsA(CLASS.Model) then
		return
	end
	local model = instance :: Model
	drop(model)
	local c = watched[model]
	watched[model] = nil
	if c ~= nil then
		c:Disconnect()
	end
end

local tag = NpcAnimNames.Tag.Body
local added = CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
local removed = CollectionService:GetInstanceRemovedSignal(tag):Connect(unwatch)
for _, instance in CollectionService:GetTagged(tag) do
	watch(instance)
end

script.Destroying:Connect(function()
	added:Disconnect()
	removed:Disconnect()
	for model in watched do
		unwatch(model)
	end
	floor:clear()
end)
