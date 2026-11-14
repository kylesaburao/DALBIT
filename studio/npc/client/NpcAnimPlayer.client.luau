--!strict
-- The client runner of every NPC body's animation (brief 61 item 242): while the switch is on (NpcAnimSwitch.enabled,
-- watched, so a switch published after this script starts is seen), every model tagged NpcAnimNames.Tag.Body that
-- streams in is played on this client by NpcAnimBody (its slots, its base gait and its Path walk), and dropped when it
-- streams out (the models stream Atomic, so a body arrives whole). Server-clock records and walks are placed on
-- ListenerClock.now() (server time less this client's listener buffer, none for the DJ); a body's Music records on the
-- music this client hears in its venue (NpcAnimNames.Attr.Venue, read through VenueHeard, one reader per venue, read
-- once a frame), its looped dances kept on that beat by the beat lock (NpcAnimLock over DanceTempo). A track is placed
-- again when its clock jumps by more than half the listener buffer (MixConfig.Listener.BufferSeconds: this client taking
-- or leaving a deck moves ListenerClock by the whole buffer). Heartbeat steps
-- the slots and the gait; RenderStepped moves the anchored bodies along their walks. Switch off: it does nothing. The
-- player's reduce motion leaves the dances as they are (the bounce over them is DanceBounce's, which turns it off).
-- Kit values: Kit.Npc (Default, Fade, Drive.Rate and the gait's MovingSpeed, RunSpeed, WalkStride, RunStride,
-- StrideHipHeight).
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.NpcAnimPlayer.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NpcNames = require("./NpcNames")
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimSwitch = require("./NpcAnimSwitch")
local NpcAnimBody = require("./NpcAnimBody")
local NpcAnimLock = require("./NpcAnimLock")
local NpcAnimSlotRun = require("./NpcAnimSlotRun")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local NAMES = table.freeze({
	DalbitClub = "DalbitClub",
	DalbitMix = "DalbitMix",
	Model = "Model", -- a class name (IsA)
})
local MODULE = "NpcAnimPlayer"
local TAG = NpcAnimNames.Tag.Body

local holder = ReplicatedStorage:WaitForChild(NpcNames.Inst.DalbitNpcs)

-- the runner while on: its watches, its bodies, a music reader and a reused frame clock per venue
type Running = {
	scope: Scope.Scope,
	bodies: { [Model]: NpcAnimBody.Body },
	readers: { [string]: () -> NpcAnimLock.Heard? },
	nows: { [string]: NpcAnimSlotRun.Now },
	plain: NpcAnimSlotRun.Now, -- a body with no venue: the server clock alone
	env: NpcAnimBody.Env,
}
local running: Running? = nil
-- VenueHeard.of: a venue's music reader
type ReaderOf = (venue: string, scope: Scope.Scope) -> () -> NpcAnimLock.Heard?

-- the frame clock for a venue, its reader made on first use
local function nowOf(r: Running, venue: string, readerOf: ReaderOf): NpcAnimSlotRun.Now
	local now = r.nows[venue]
	if now ~= nil then
		return now
	end
	local read = readerOf(venue, r.scope)
	r.readers[venue] = read
	local made: NpcAnimSlotRun.Now = { server = r.plain.server, dt = r.plain.dt, heard = read() }
	r.nows[venue] = made
	return made
end

local function start()
	-- required once their folders have arrived (a string require does not wait for replication)
	ReplicatedStorage:WaitForChild(NAMES.DalbitClub)
	ReplicatedStorage:WaitForChild(NAMES.DalbitMix)
	local VenueHeard = require("../DalbitClub/VenueHeard")
	local DanceTempo = require("../DalbitClub/DanceTempo")
	local ClubWarn = require("../DalbitClub/ClubWarn")
	local ListenerClock = require("../DalbitMix/ListenerClock")
	local MixConfig = require("../DalbitMix/MixConfig")
	local r: Running = {
		scope = Scope.new(),
		bodies = {},
		readers = {},
		nows = {},
		plain = { server = ListenerClock.now(), dt = 0, heard = nil },
		env = {
			kit = Kit.Npc,
			beat = NpcAnimLock.new(DanceTempo),
			-- halfway between a steady clock (0) and a deck change (the whole buffer)
			jump = MixConfig.Listener.BufferSeconds / 2,
			warnOnce = ClubWarn.new(MODULE, warn),
		},
	}
	running = r
	local function add(inst: Instance)
		if inst:IsA(NAMES.Model) and r.bodies[inst :: Model] == nil then
			local body = NpcAnimBody.new(inst :: Model, r.env)
			if body ~= nil then
				r.bodies[inst :: Model] = body
			end
		end
	end
	local function remove(inst: Instance)
		local body = r.bodies[inst :: Model]
		if body ~= nil then
			r.bodies[inst :: Model] = nil
			NpcAnimBody.destroy(body)
		end
	end
	r.scope:add(CollectionService:GetInstanceAddedSignal(TAG):Connect(add))
	r.scope:add(CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove))
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	r.scope:add(RunService.Heartbeat:Connect(function(dt: number)
		local server = ListenerClock.now()
		r.plain.server, r.plain.dt = server, dt
		for venue, now in r.nows do
			now.server, now.dt, now.heard = server, dt, r.readers[venue]()
		end
		for _, body in r.bodies do
			local venue = NpcAnimBody.venue(body)
			NpcAnimBody.step(body, if venue ~= nil then nowOf(r, venue, VenueHeard.of) else r.plain)
		end
	end))
	r.scope:add(RunService.RenderStepped:Connect(function()
		local server = ListenerClock.now()
		for _, body in r.bodies do
			NpcAnimBody.move(body, server)
		end
	end))
end

local function stop()
	local r = running
	if r == nil then
		return
	end
	running = nil
	r.scope:clean()
	for _, body in r.bodies do
		NpcAnimBody.destroy(body)
	end
end

local function follow()
	local on = NpcAnimSwitch.enabled()
	if on and running == nil then
		start()
	elseif not on then
		stop()
	end
end

local switched = holder:GetAttributeChangedSignal(NpcAnimNames.Attr.ClientAnim):Connect(follow)
follow()

script.Destroying:Connect(function()
	switched:Disconnect()
	stop()
end)
