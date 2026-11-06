--!strict
-- A venue's club life instances and signals (ClubLife), made at start in the order ClubLifeVenues calls them, and
-- taken down when its Script goes. Every call takes the venue's ClubLifeState first (S) and names everything by the
-- venue's names (S.venue.names: ECLIPSE's are today's). Owns: ReplicatedStorage.<names.config> (the client values),
-- Workspace.<names.crowd> (the crowd), the club event's folder ServerStorage.<names.event.folder> with its event and
-- count attributes (made when missing), its drop signal (Kit.ClubLife.DropSignal) and the guest set's end
-- (Kit.ClubLife.GuestSet.Ended), BindableEvents made when missing, which their listeners keep across a restart of the
-- Script. Fills the state's instances, S.cfg and S.beatSource.
--
--   ClubLifeSetup.publish(S, owner)   -- S.script = owner (the ClubLife Script); the venue's beat source
--       -- (ClubLifeDeps.sourceFor: its id, TrackData, Kit.ClubLife.Tempo, BarBeats, its Beat values' EnergyStep and
--       -- MaxLate, its maps the CueMap_<key> on its Configuration); the old client values and crowd removed; the
--       -- Configuration made with one attribute per Kit.ClubLife.Client entry (same name and value) but each of the
--       -- venue's tracks' (S.venue.lists, its Kit.ShowVenues Lists) CueMap_<key>, which is CueMaps.resolve's: its hand
--       -- map (Kit.ClubLife.Cues), else its analysis's cues (Show/TrackData), else "" (each of CueMaps' warning lines
--       -- warned once), and each of its tracks' <TempoAttribute><key> where Kit.ClubLife.Tempo has none, BeatMap.meanBpm
--       -- of its TrackData (a track with no Kit tempo and no TrackData has none); the club's geometry (S.geo: ClubMin and
--       -- ClubMax: the club box; VestibuleMin and VestibuleMax; PitCenter; PitRadii) and one Anim_<Name> per
--       -- Kit.ClubLife.Anim id; the crowd folder made; the thrown sticks' floor (ClubThrow.start)
--   ClubLifeSetup.floorExclude(S)     -- S.cfg: Kit.ClubLife's values, with the floor raycast ignoring the crowd and
--       -- the house's NPCs (the Life script's Workspace.DalbitHouse, whenever it exists), and Kit.Npc.WalkFail's, so a
--       -- club walk that finally gives up warns its walk-failure line (NpcWalk.reportFail) as the house's and the
--       -- streets' do
--   ClubLifeSetup.event(S)            -- the club event's folder, S.eventOn and its changes (each counted in
--       -- S.eventGen, each end in S.endGen, which starts ClubLifeBooth.eventEnded), the drop signal and the guest
--       -- set's end
--   ClubLifeSetup.teardown(S)         -- the Script is going: the crowd and the client values removed, its NPCs'
--       -- seats and spots freed, its held doors let go (ClubLifeDoors.stop), its connections disconnected, the thrown
--       -- sticks taken down (ClubThrow.stop)
--   ClubLifeSetup.findBuilding(S)     -- waits for Workspace.Dalbit.Building and the venue's seat zone under it
--       -- (names.seatZone: ECLIPSE's Lower.Eclipse); S.dalbit
--   ClubLifeSetup.startDance(S)       -- S.clubDance (ClubDance.start: the moves, crowd moments, pairs and glowsticks;
--       -- it hears the drop signal; its shared beat S.beatSource)
--   ClubLifeSetup.listenDrops(S)      -- the DJs' drop moves on the drop signal (ClubLifeMusic.onDrop) and the pit's
--       -- glowstick throws on a peak (ClubLifeDancer.throwOnDrop)
-- Mirror of studio/club/ClubLifeSetup.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Music = require("./ClubLifeMusic")
local Booth = require("./ClubLifeBooth")
local Dancer = require("./ClubLifeDancer")
local Doors = require("./ClubLifeDoors")
local ClubThrow = require("./ClubThrow")

local Kit, Claims, ClubDance, NpcBody = D.Kit, D.Claims, D.ClubDance, D.NpcBody
local C = Kit.ClubLife
local SHARED = D.ClubNames
local GEOMETRY = SHARED.Geometry

type S = State.State

local ClubLifeSetup = {}

-- each of the venue's tracks' cue map on config: its hand map, else its analysis's cues, else none (CueMaps.resolve)
local function publishCueMaps(S: S, config: Configuration)
	local maps, lines = D.CueMaps.resolve(S.venue.lists, C.Cues, D.TrackData, D.CueMaps.params(C.Show.Cues))
	for _, line in lines do
		warn(line)
	end
	for key, map in maps do
		config:SetAttribute(C.CueMapAttribute .. key, map)
	end
end

-- each of the venue's tracks' tempo on config where Kit has none (Kit's are Client entries): its analysis's own,
-- BeatMap.meanBpm of its TrackData; a track with neither has no tempo attribute, which the B2B reads as none, and is
-- warned
local function publishTempos(S: S, config: Configuration)
	for _, list in S.venue.lists do
		for _, key in list do
			local analysis = D.TrackData[key]
			if C.Tempo[key] == nil and analysis ~= nil then
				local bpm = D.BeatMap.meanBpm(analysis)
				if bpm ~= nil then
					config:SetAttribute(C.TempoAttribute .. key, bpm)
				else
					warn("ClubLifeSetup: " .. key .. " has no Kit tempo and its beat knots give none")
				end
			end
		end
	end
end

local function cleanOld(parent: Instance, name: string)
	local old = parent:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
end

-- the venue's shared beat source over its values, its cue maps published on its Configuration
local function beatSourceOf(S: S): State.BeatSource
	local v = S.venue
	return D.sourceFor({
		name = v.id,
		tracks = D.TrackData,
		tempo = C.Tempo,
		beatsPerBar = C.BarBeats,
		energyStep = v.beat.energyStep,
		maxLate = v.beat.maxLate,
		config = v.names.config,
		cueMapAttribute = C.CueMapAttribute,
	})
end

function ClubLifeSetup.publish(S: S, owner: Script)
	local names, geo = S.venue.names, S.geo
	S.script = owner
	S.beatSource = beatSourceOf(S)
	S.onAir = Music.PLAYERS[1]
	cleanOld(ReplicatedStorage, names.config)
	cleanOld(workspace, names.crowd)
	local config = Instance.new(N.Class.Configuration) :: Configuration
	config.Name = names.config
	for name, value in C.Client do
		config:SetAttribute(name, value)
	end
	publishTempos(S, config)
	publishCueMaps(S, config)
	config:SetAttribute(GEOMETRY.ClubMin, geo.clubMin)
	config:SetAttribute(GEOMETRY.ClubMax, geo.clubMax)
	config:SetAttribute(GEOMETRY.VestibuleMin, geo.vestMin)
	config:SetAttribute(GEOMETRY.VestibuleMax, geo.vestMax)
	config:SetAttribute(GEOMETRY.PitCenter, geo.pitCenter)
	config:SetAttribute(GEOMETRY.PitRadii, geo.pitRadii)
	for name, id in C.Anim do
		config:SetAttribute(SHARED.AnimPrefix .. name, id)
	end
	config.Parent = ReplicatedStorage
	S.config = config
	local crowd = Instance.new(N.Class.Folder) :: Folder
	crowd.Name = names.crowd
	crowd.Parent = workspace
	S.crowd = crowd
	ClubThrow.start()
end

function ClubLifeSetup.floorExclude(S: S)
	local cfg: State.Cfg = table.clone(C)
	cfg.FloorExclude = { S.crowd }
	cfg.WalkFail = Kit.Npc.WalkFail
	S.cfg = cfg
	local function excludeHouse(child: Instance)
		if child.Name == N.Inst.DalbitHouse and child:IsA(N.Class.Folder) then
			cfg.FloorExclude[2] = child
		end
	end
	local houseFolder = workspace:FindFirstChild(N.Inst.DalbitHouse)
	if houseFolder ~= nil then
		excludeHouse(houseFolder)
	end
	table.insert(S.connections, workspace.ChildAdded:Connect(excludeHouse))
end

-- the folder's BindableEvent called name, made when missing
local function signal(folder: Instance, name: string): BindableEvent
	local found = folder:FindFirstChild(name)
	if found ~= nil and found:IsA(N.Class.BindableEvent) then
		return found :: BindableEvent
	end
	local made = Instance.new(N.Class.BindableEvent) :: BindableEvent
	made.Name = name
	made.Parent = folder
	return made
end

-- the venue's club event folder, made when missing (false, and no event dancers: the Life script brings those and
-- counts them)
local function eventFolder(S: S): Folder
	local EVENT = S.venue.names.event
	local clubState = ServerStorage:FindFirstChild(EVENT.folder) :: Folder?
	if clubState == nil then
		local made = Instance.new(N.Class.Folder) :: Folder
		made.Name = EVENT.folder
		made.Parent = ServerStorage
		clubState = made
	end
	local folder = clubState :: Folder
	if folder:GetAttribute(EVENT.event) == nil then
		folder:SetAttribute(EVENT.event, false)
	end
	if folder:GetAttribute(EVENT.count) == nil then
		folder:SetAttribute(EVENT.count, 0)
	end
	return folder
end

function ClubLifeSetup.event(S: S)
	local EVENT = S.venue.names.event
	local clubState = eventFolder(S)
	S.clubState = clubState
	S.eventOn = clubState:GetAttribute(EVENT.event) == true
	table.insert(
		S.connections,
		clubState:GetAttributeChangedSignal(EVENT.event):Connect(function()
			local was = S.eventOn
			S.eventOn = clubState:GetAttribute(EVENT.event) == true
			S.eventGen += 1
			if was and not S.eventOn then
				S.endGen += 1
				task.spawn(Booth.eventEnded, S)
			end
		end)
	)
	S.dropSignal = signal(clubState, C.DropSignal)
	S.guestEnded = signal(clubState, C.GuestSet.Ended)
end

function ClubLifeSetup.teardown(S: S)
	S.crowd:Destroy()
	S.config:Destroy()
	for _, npc in S.npcs do
		Claims.releaseAll(npc)
	end
	Doors.stop(S)
	for _, c in S.connections do
		c:Disconnect()
	end
	table.clear(S.connections)
	ClubThrow.stop()
end

function ClubLifeSetup.findBuilding(S: S)
	local dalbit = workspace:WaitForChild(N.Inst.Dalbit)
	local at = dalbit:WaitForChild(N.Inst.Building)
	for _, name in S.venue.names.seatZone do
		at = at:WaitForChild(name)
	end
	S.dalbit = dalbit
end

function ClubLifeSetup.startDance(S: S)
	S.clubDance = ClubDance.start({
		Kit = Kit,
		NpcBody = {
			-- ClubDance's dancers are ClubLife's NPCs (S.Npc): NpcBody's records, whose action setAction plays
			setAction = function(npc: State.DanceNpc, track: State.DanceTrack?)
				NpcBody.setAction(npc :: State.Npc, track)
			end,
			loadTrack = NpcBody.loadTrack,
			facing = NpcBody.facing,
		},
		clubState = S.clubState,
		player = function(): Instance?
			return Music.player(S)
		end,
		rng = S.rng,
		owner = S.script,
		beatSource = S.beatSource,
	})
end

function ClubLifeSetup.listenDrops(S: S)
	table.insert(
		S.connections,
		S.dropSignal.Event:Connect(function(payload: unknown)
			Music.onDrop(S, payload)
		end)
	)
	table.insert(
		S.connections,
		S.dropSignal.Event:Connect(function(payload: unknown)
			Dancer.throwOnDrop(S, payload)
		end)
	)
end

return table.freeze(ClubLifeSetup)
