--!strict
-- The bounce (brief 18 item 33, the user: "plus a per-beat bounce layer for energy"; per venue, brief 46 item 42): while
-- the venue the local player is in is hyped, every dancing body in that venue dips its root on each beat of the playing
-- track's grid, laid on its dance on this client alone (no animation, nothing replicated). Outside every venue
-- (VenueHere.at nil: ECLIPSE's vestibule too) the venue taken is ECLIPSE, whose crowd bounces wherever it is seen from. The dip is DanceTempo.dip's (Kit.ClubLife
-- BounceDepth, BounceAttack, BounceDecay), none for an airborne move (DanceBeats' airborne), for a BounceSkip move (the
-- DJs' deck loops, whose hands stay on the decks) or with reduce motion on (the player attribute ClubLife's ReduceMotion
-- names).
-- Hyped: in ECLIPSE DanceTempo.hyped (a hard track, or the event, SkySync's: DancePlay.eventOf). In any other venue a key
-- of its own hard set by the same rule, as its crowd reads it (DanceTempo.hyped's hard: VenueSets.hardOf, Kit.Sound.Party's
-- list its Kit.ShowVenues entry's Lists.Hard names), or its own event (VenueSets.eventOf: VenueCrowdRules.eventAttribute
-- on ReplicatedStorage.<Kit.ShowCrowd.folder>.<name>, which the crowd's VenueSignals.mirror reads too).
-- Who dances: every BounceScan seconds, the models in Workspace.<CrowdFolder> (the venue's Configuration's: its crowd
-- and DJs) and the players' characters VenueHere.at places in the same venue (tested here for every player since the
-- InEclipse attribute is each client's own and does not replicate), each with an R15 LowerTorso Root joint (a Motor6D,
-- or an AnimationConstraint on Roblox's newer rigs, which the place's characters and crowd have; both carry Transform),
-- whose Animator plays a track whose animation id is a DanceBeats animation's (ClubLife's Anim_<Name>: the ids are one
-- set, every venue's Configuration the same); the first such track playing is its dance. A body streamed out
-- isn't in the folder, and one walking in plays no dance, so neither is held. Each frame (RunService.Stepped, after the
-- Animator has written the joints' Transform) a dancer whose dance still plays has its Root joint's Transform lowered by
-- the dip. A scan's dancers and venue change together, so a crossing never lays one venue's beat on another's bodies.
-- A venue's pieces are built on first use in a spawned setup (VenueSets). Its track's bpm is its Configuration's
-- Tempo_<key> (Kit.Emotes' TempoPrefix), its downbeat the first cue of CueMap_<key> (CueMapPrefix), its key and time
-- VenueMusic.song's (DanceTempo.track's on its house AudioPlayer, or while a player DJ holds the venue's music the deck
-- on air's key and TimePosition; the dip is a beat's phase, so the deck's PlaybackSpeed changes nothing). A hyped track
-- with no Tempo attribute has no bounce, and warns once per track; a venue other than ECLIPSE with no AudioPlayer warns
-- once. With its ShowBeatDancers attribute on the beat is the show's shared one instead (DanceTempo.grids over
-- ClubBeatPlace.source(id), dipAt), so a tempo that drifts moves the bounce with it; off, or no shared beat for the
-- track (warned once), the Tempo and CueMap grid above. Every name is ClubClientNames'.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DanceBounce. Mirror of
-- studio/club/client/DanceBounce.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local DanceTempo = require("./DanceTempo")
-- the generated beats table (studio/anim/build_anims.py), typed as DanceTempo reads it
local DanceBeats: { [string]: DanceTempo.Beat } = require("./DanceBeats")
local ClubBeatPlace = require("./ClubBeatPlace")
local ClubMusic = require("./ClubMusic")
local ClubWarn = require("./ClubWarn")
local VenueHere = require("./VenueHere")
local VenueMusic = require("./VenueMusic")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local C, CLASS, BODY = N.Config, N.Class, N.Character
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
local eventOn = DancePlay.eventOf(life)
-- DalbitSky has arrived: eventOf has required from it
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")
-- everything this script connects, cleaned when it goes
local scope = Scope.new()

-- the DanceBeats animations by their uploaded id's digits (ids of 0 are not uploaded)
local names: { [string]: string } = {}
for name in DanceBeats do
	local id = tonumber(cfg(N.AnimPrefix .. name))
	if id ~= nil and id ~= 0 then
		names[tostring(id)] = name
	end
end

-- one venue's pieces (the header's)
type Venue = {
	id: string,
	config: Configuration,
	song: ClubMusic.Song,
	grid: ((key: string?) -> DanceTempo.Grid?)?,
	hyped: (key: string) -> boolean,
	downbeats: { [string]: number }, -- each track's first downbeat, parsed once
}

-- whether a key is in the venue's hyped set, by the header's rule
local function hypedOf(id: string): (key: string) -> boolean
	if id == VenueNames.Default then
		return function(key: string): boolean
			return DanceTempo.hyped(eventOn(), key)
		end
	end
	local hard = VenueSets.hardOf(Kit.ShowVenues[id], Kit.Sound.Party)
	local attribute = VenueCrowdRules.eventAttribute(Kit.ShowCrowd, id)
	return function(key: string): boolean
		return DanceTempo.hyped(VenueSets.eventOf(ReplicatedStorage, Kit.ShowCrowd, attribute, warnOnce), key, hard)
	end
end

-- builds a venue's pieces (its source and music may wait, so VenueSets runs it in its own thread)
local function buildVenue(id: string): Venue
	local config = VenueHere.config(id)
	if config == nil then
		error("its Configuration has not arrived")
	end
	local ok, source = pcall(ClubBeatPlace.source, id)
	if not ok then
		warnOnce("no shared beat source, so the bounce keeps the cue map's grid", id .. ": " .. tostring(source))
	end
	return {
		id = id,
		config = config,
		song = VenueMusic.song(id, scope, warnOnce),
		grid = if ok
			then DanceTempo.grids(source, function(): boolean
				return config:GetAttribute(C.ShowBeatDancers) == true
			end, warnOnce)
			else nil,
		hyped = hypedOf(id),
		downbeats = {},
	}
end
local venues = VenueSets.new(buildVenue, function(fn: () -> ())
	task.spawn(fn)
end, warnOnce, "the venue's pieces failed to build: no bounce there")

-- a dancer: its Root joint (one of motor and constraint is set, the joint's own class) and its dance
type Dancer =
	{ joint: Instance, motor: Motor6D?, constraint: AnimationConstraint?, track: AnimationTrack, name: string }
local dancers: { Dancer } = {}
local venue: Venue? = nil -- the venue dancers were scanned in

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

-- the venue a body's root stands in; nil outside them all or with no root
local function venueOf(body: Model?): string?
	local root = if body ~= nil then body:FindFirstChild(BODY.RootPart) else nil
	if root == nil or not root:IsA(CLASS.BasePart) then
		return nil
	end
	return VenueHere.at((root :: BasePart).Position)
end

-- the dancers of the local player's venue (ECLIPSE outside them all): its crowd folder and the players in it
local function scan()
	local here = VenueSets.scanVenue(venueOf(player.Character), VenueNames.Default)
	local v = venues.get(here)
	local found = {}
	if v ~= nil then
		local function add(body: Instance)
			local d = dancerOf(body)
			if d ~= nil then
				table.insert(found, d)
			end
		end
		local crowd = workspace:FindFirstChild(v.config:GetAttribute(C.CrowdFolder))
		if crowd ~= nil then
			for _, body in crowd:GetChildren() do
				add(body)
			end
		end
		for _, p in Players:GetPlayers() do
			local body = p.Character
			if body ~= nil and VenueSets.scanned(here, venueOf(body)) then
				add(body)
			end
		end
	end
	dancers, venue = found, v
end

-- the scan runs every BounceScan seconds while this script lives
local alive = true
task.spawn(function()
	while alive do
		scan()
		task.wait(cfg(C.BounceScan))
	end
end)

-- the track's first downbeat in the venue, parsed once per track
local function downbeatOf(v: Venue, key: string): number
	local known = v.downbeats[key]
	if known ~= nil then
		return known
	end
	local map = v.config:GetAttribute(CUE_PREFIX .. key)
	local downbeat = DanceTempo.downbeat(if type(map) == "string" then map else nil)
	v.downbeats[key] = downbeat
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
	local v = venue
	if v == nil or #dancers == 0 or (calm ~= nil and player:GetAttribute(calm) == true) then
		return
	end
	local audio, key, seconds = v.song()
	if audio == nil then
		-- ECLIPSE's streams in with its Rig, and its dancers with it
		if v.id ~= VenueNames.Default then
			warnOnce("no AudioPlayer streamed in: no bounce", v.id)
		end
		return
	end
	if key == nil or seconds == nil or not v.hyped(key) then
		return
	end
	local grid = if v.grid ~= nil then v.grid(key) else nil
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
	local bpm = v.config:GetAttribute(TEMPO_PREFIX .. key)
	if type(bpm) ~= "number" then
		warnOnce("no Tempo attribute for a hyped track: no bounce", key)
		return
	end
	local downbeat = downbeatOf(v, key)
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
	scope:clean()
end)
