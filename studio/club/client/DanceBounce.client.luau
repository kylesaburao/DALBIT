--!strict
-- The bounce (brief 18 item 33, the user: "plus a per-beat bounce layer for energy"): while the club is hyped (a hard
-- track, or the event: DanceTempo.hyped), every dancing body in ECLIPSE dips its root on each beat of the playing
-- track's grid, laid on its dance on this client alone (no animation, nothing replicated). The dip is DanceTempo.dip's
-- (Kit.ClubLife BounceDepth, BounceAttack, BounceDecay), none for an airborne move (DanceBeats' airborne), for a
-- BounceSkip move (the DJs' deck loops, whose hands stay on the decks) or with reduce motion on (the player attribute
-- ClubLife's ReduceMotion names).
-- Who dances: every BounceScan seconds, the models in Workspace.<CrowdFolder> (ClubLife's crowd and DJs) and the
-- players' characters standing in the club (ClubMin..ClubMax, not the vestibule: the box DanceHud keeps the local
-- player's InEclipse attribute from, tested here for every player since that attribute is each client's own and does
-- not replicate), each with an R15 LowerTorso Root joint (a Motor6D, or an AnimationConstraint on Roblox's newer
-- rigs, which the place's characters and crowd have; both carry Transform), whose Animator plays a track whose animation id is a
-- DanceBeats animation's (ClubLife's Anim_<Name>); the first such track playing is its dance. Each frame (RunService.Stepped, after the Animator has written the joints'
-- Transform) a dancer whose dance still plays has its Root joint's Transform lowered by the dip.
-- The track's bpm is ClubLife's Tempo_<key> (Kit.Emotes' TempoPrefix), its downbeat the first cue of CueMap_<key>
-- (CueMapPrefix), its time DanceTempo.track's on the ECLIPSE AudioPlayer (DancePlay.musicOf); the event SkySync's
-- (DancePlay.eventOf). A hyped track with no Tempo attribute has no bounce, and warns once per track. With the Dancers
-- switch on (ClubLife's ShowBeatDancers) the beat is the show's shared one instead (DanceTempo.grid, dipAt), so a
-- tempo that drifts moves the bounce with it; off, or no shared beat for the track (DanceTempo warns once), the
-- Tempo and CueMap grid above. The club test is
-- ClubZone's, every name ClubClientNames'.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DanceBounce. Mirror of
-- studio/club/client/DanceBounce.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local DanceTempo = require("./DanceTempo")
-- the generated beats table (studio/anim/build_anims.py), typed as DanceTempo reads it
local DanceBeats: { [string]: DanceTempo.Beat } = require("./DanceBeats")
local ClubZone = require("./ClubZone")
local ClubWarn = require("./ClubWarn")
local C, G, CLASS, BODY = N.Config, N.Geometry, N.Class, N.Character
local warnOnce = ClubWarn.new(script.Name, warn)

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
local playerFolder = ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer)
local emotes = playerFolder:WaitForChild(N.Inst.Emotes) -- Kit.Emotes, published
-- required once its folder has arrived (a string require does not wait for replication)
local DancePlay = require("../DalbitPlayer/DancePlay")
-- an attribute of ReplicatedStorage.ClubLife: any, as attributes are (numbers, strings, vectors by name)
local function cfg(name: string): any
	return life:GetAttribute(name)
end

local TEMPO_PREFIX: string = emotes:GetAttribute(N.Emotes.TempoPrefix)
local CUE_PREFIX: string = emotes:GetAttribute(N.Emotes.CueMapPrefix)
local music = DancePlay.musicOf()
local eventOn = DancePlay.eventOf(life)

-- the DanceBeats animations by their uploaded id's digits (ids of 0 are not uploaded)
local names: { [string]: string } = {}
for name in DanceBeats do
	local id = tonumber(cfg(N.AnimPrefix .. name))
	if id ~= nil and id ~= 0 then
		names[tostring(id)] = name
	end
end

local downbeats: { [string]: number } = {} -- each track's first downbeat, parsed once

-- a dancer: its Root joint (one of motor and constraint is set, the joint's own class) and its dance
type Dancer =
	{ joint: Instance, motor: Motor6D?, constraint: AnimationConstraint?, track: AnimationTrack, name: string }
local dancers: { Dancer } = {}

-- the body's R15 Root joint and, by its class, the Motor6D or the AnimationConstraint it is; nil when it has neither
local function rootJoint(body: Instance): (Instance?, Motor6D?, AnimationConstraint?)
	local torso = body:FindFirstChild(BODY.LowerTorso)
	local joint = if torso ~= nil then torso:FindFirstChild(BODY.RootJoint) else nil
	if joint == nil then
		return nil, nil, nil
	elseif joint:IsA(CLASS.Motor6D) then
		return joint, joint :: Motor6D, nil
	elseif joint:IsA(CLASS.AnimationConstraint) then
		return joint, nil, joint :: AnimationConstraint
	end
	return nil, nil, nil
end

-- the body's dance, if it has an R15 Root joint and plays a DanceBeats animation
local function dancerOf(body: Instance): Dancer?
	local joint, motor, constraint = rootJoint(body)
	local humanoid = body:FindFirstChildOfClass(CLASS.Humanoid)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(CLASS.Animator) :: Animator? else nil
	if joint == nil or animator == nil then
		return nil
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		local animation: Animation? = track.Animation
		local digits = if animation ~= nil then string.match(animation.AnimationId, "%d+") else nil
		local name = if digits ~= nil then names[digits] else nil
		if name ~= nil then
			return { joint = joint, motor = motor, constraint = constraint, track = track, name = name }
		end
	end
	return nil
end

local function scan()
	local found = {}
	local function add(body: Instance)
		local d = dancerOf(body)
		if d ~= nil then
			table.insert(found, d)
		end
	end
	local crowd = workspace:FindFirstChild(cfg(C.CrowdFolder))
	if crowd ~= nil then
		for _, body in crowd:GetChildren() do
			add(body)
		end
	end
	local clubMin, clubMax, vestMin, vestMax = cfg(G.ClubMin), cfg(G.ClubMax), cfg(G.VestibuleMin), cfg(G.VestibuleMax)
	for _, p in Players:GetPlayers() do
		local body = p.Character
		local root = if body ~= nil then body:FindFirstChild(BODY.RootPart) else nil
		if body ~= nil and root ~= nil and root:IsA(CLASS.BasePart) then
			if ClubZone.inClub((root :: BasePart).Position, clubMin, clubMax, vestMin, vestMax) then
				add(body)
			end
		end
	end
	dancers = found
end

-- the scan runs every BounceScan seconds while this script lives
local alive = true
task.spawn(function()
	while alive do
		scan()
		task.wait(cfg(C.BounceScan))
	end
end)

-- the track's first downbeat, parsed once per track
local function downbeatOf(key: string): number
	local known = downbeats[key]
	if known ~= nil then
		return known
	end
	local map = cfg(CUE_PREFIX .. key)
	local downbeat = DanceTempo.downbeat(if type(map) == "string" then map else nil)
	downbeats[key] = downbeat
	return downbeat
end

-- lowers the dancer's Root joint by dip studs, over what the Animator wrote this frame
local function lower(d: Dancer, dip: number)
	local motor, constraint = d.motor, d.constraint
	if motor ~= nil then
		motor.Transform = CFrame.new(0, -dip, 0) * motor.Transform
	elseif constraint ~= nil then
		constraint.Transform = CFrame.new(0, -dip, 0) * constraint.Transform
	end
end

local stepped = RunService.Stepped:Connect(function()
	local calm = cfg(C.ReduceMotion)
	if #dancers == 0 or (calm ~= nil and player:GetAttribute(calm) == true) then
		return
	end
	local audio = music()
	if audio == nil then
		return
	end
	local key, seconds = DanceTempo.track(audio)
	if key == nil or seconds == nil or not DanceTempo.hyped(eventOn(), key) then
		return
	end
	local grid = DanceTempo.grid(key)
	if grid ~= nil then
		local beats = grid.at(seconds)
		if beats == nil then
			warnOnce("the shared beat has no beat at the track's time: no bounce", key)
			return
		end
		for _, d in dancers do
			if d.track.IsPlaying and d.joint.Parent ~= nil then
				local dip = DanceTempo.dipAt(d.name, beats)
				if dip > 0 then
					lower(d, dip)
				end
			end
		end
		return
	end
	local bpm = cfg(TEMPO_PREFIX .. key)
	if type(bpm) ~= "number" then
		warnOnce("no Tempo attribute for a hyped track: no bounce", key)
		return
	end
	local downbeat = downbeatOf(key)
	for _, d in dancers do
		if d.track.IsPlaying and d.joint.Parent ~= nil then
			local dip = DanceTempo.dip(d.name, bpm, seconds, downbeat)
			if dip > 0 then
				lower(d, dip)
			end
		end
	end
end)

script.Destroying:Connect(function()
	alive = false
	stepped:Disconnect()
end)
