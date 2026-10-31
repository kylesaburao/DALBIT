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
-- (DancePlay.eventOf).
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DanceBounce. Mirror of
-- studio/club/client/DanceBounce.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local emotes = playerFolder:WaitForChild("Emotes") -- Kit.Emotes, published
local DancePlay = require(playerFolder:WaitForChild("DancePlay"))
local DanceTempo = require(script.Parent:WaitForChild("DanceTempo"))
local DanceBeats = require(script.Parent:WaitForChild("DanceBeats"))
local function cfg(name: string): any
	return life:GetAttribute(name)
end

local ROOT_JOINT = "Root" -- R15's LowerTorso joint to the HumanoidRootPart (Roblox's name)
local TEMPO_PREFIX: string = emotes:GetAttribute("TempoPrefix")
local CUE_PREFIX: string = emotes:GetAttribute("CueMapPrefix")
local music = DancePlay.musicOf()
local eventOn = DancePlay.eventOf(life)

-- the DanceBeats animations by their uploaded id's digits (ids of 0 are not uploaded)
local names: { [string]: string } = {}
for name in DanceBeats do
	local id = tonumber(cfg("Anim_" .. name))
	if id and id ~= 0 then
		names[tostring(id)] = name
	end
end

local function inBox(p: Vector3, lo: Vector3, hi: Vector3): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

local downbeats: { [string]: number } = {} -- each track's first downbeat, parsed once

type Dancer = { joint: Motor6D | AnimationConstraint, track: AnimationTrack, name: string }
local dancers: { Dancer } = {}

-- the body's dance, if it has an R15 Root joint and plays a DanceBeats animation
local function dancerOf(body: Instance): Dancer?
	local torso = body:FindFirstChild("LowerTorso")
	local joint = torso and torso:FindFirstChild(ROOT_JOINT)
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) and animator) then
		return nil
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		local name = names[string.match(track.Animation and track.Animation.AnimationId or "", "%d+") or ""]
		if name then
			return { joint = joint, track = track, name = name }
		end
	end
	return nil
end

local function scan()
	local found = {}
	local function add(body: Instance)
		local d = dancerOf(body)
		if d then
			table.insert(found, d)
		end
	end
	local crowd = workspace:FindFirstChild(cfg("CrowdFolder"))
	if crowd then
		for _, body in crowd:GetChildren() do
			add(body)
		end
	end
	local clubMin, clubMax, vestMin, vestMax = cfg("ClubMin"), cfg("ClubMax"), cfg("VestibuleMin"), cfg("VestibuleMax")
	for _, p in Players:GetPlayers() do
		local body = p.Character
		local root = body and body:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local at = root.Position
			if inBox(at, clubMin, clubMax) and not inBox(at, vestMin, vestMax) then
				add(body :: Model)
			end
		end
	end
	dancers = found
end

task.spawn(function()
	while true do
		scan()
		task.wait(cfg("BounceScan"))
	end
end)

RunService.Stepped:Connect(function()
	local calm = cfg("ReduceMotion")
	if #dancers == 0 or (calm and player:GetAttribute(calm) == true) then
		return
	end
	local audio = music()
	if not audio then
		return
	end
	local key, seconds = DanceTempo.track(audio)
	if not (key and seconds and DanceTempo.hyped(eventOn(), key)) then
		return
	end
	local bpm = cfg(TEMPO_PREFIX .. key)
	if type(bpm) ~= "number" then
		return
	end
	if downbeats[key] == nil then
		local map = cfg(CUE_PREFIX .. key)
		downbeats[key] = DanceTempo.downbeat(if type(map) == "string" then map else nil)
	end
	local downbeat = downbeats[key]
	for _, d in dancers do
		if d.track.IsPlaying and d.joint.Parent then
			local dip = DanceTempo.dip(d.name, bpm, seconds, downbeat)
			if dip > 0 then
				d.joint.Transform = CFrame.new(0, -dip, 0) * d.joint.Transform
			end
		end
	end
end)
