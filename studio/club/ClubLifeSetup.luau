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
--       -- venue's tracks' (S.venue.lists, its Kit.ShowVenues Lists) tempos and cue maps (VenueConfig.publishTracks over
--       -- them, each of its warning lines warned once); the club's geometry in the plate's terms (S.geo, each a
--       -- Vector3 of plan x, y and z: ClubMin and ClubMax, the club box; VestibuleMin and VestibuleMax; PitCenter; and
--       -- PitRadii on plan x and y; the clients take a point into the plate through the building frame, VenueHere.frame)
--       -- and one Anim_<Name> per
--       -- Kit.ClubLife.Anim id; the crowd folder made; the thrown sticks' floor (ClubThrow.start)
--   ClubLifeSetup.floorExclude(S)     -- S.cfg: Kit.ClubLife's values, with the floor raycast ignoring the crowd and
--       -- the house's NPCs (the Life script's Workspace.DalbitHouse, whenever it exists), and Kit.Npc.WalkFail's, so a
--       -- club walk that finally gives up warns its walk-failure line (NpcWalk.reportFail) as the house's and the
--       -- streets' do
--   ClubLifeSetup.event(S)            -- the club event's folder, S.eventOn and its changes (each counted in
--       -- S.eventGen, each end in S.endGen, which starts ClubLifeBooth.eventEnded but while the zone is handed to a
--       -- player DJ (ClubLifeHold.handed: Hina stays aside and the B2B DJs' trips take them out; her walk back at the
--       -- release, ClubLifeDeck, makes her primary), the drop signal and the guest set's end
--   ClubLifeSetup.teardown(S)         -- the Script is going: loans returned first, the crowd and the client values removed, its NPCs'
--       -- seats and spots freed, its held doors let go (ClubLifeDoors.stop), its connections disconnected, the thrown
--       -- sticks taken down (ClubThrow.stop), the guest set's flag cleared on the event's folder, which outlives the
--       -- Script (ClubLifeGuest.flag)
--   ClubLifeSetup.findBuilding(S)     -- waits for Workspace.Dalbit.Building and the venue's seat zone under it
--       -- (names.seatZone: ECLIPSE's Lower.Eclipse); S.dalbit
--   ClubLifeSetup.startDance(S)       -- S.clubDance (ClubDance.start over ECLIPSE's values, its zone, hard list, names
--       -- and event attribute: the moves, crowd moments, pairs and glowsticks; it hears the drop signal; its shared beat
--       -- S.beatSource; its music on air while handed, ClubLifeHold.onAir, with the deck's speed; its cheer on
--       -- DalbitMix's crowd bus, MixLineNames.Bus' Folder and Crowd)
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
local VenueConfig = require("./VenueConfig")
local VenueSignals = require("./VenueSignals")
local Hold = require("./ClubLifeHold")
local Guest = require("./ClubLifeGuest")
local Geo = require("./ClubLifeGeo")
local MixLineNames = require(ReplicatedStorage.DalbitMix.MixLineNames)

local Kit, Claims, ClubDance, NpcBody = D.Kit, D.Claims, D.ClubDance, D.NpcBody
local C = Kit.ClubLife
local SHARED = D.ClubNames
local GEOMETRY = SHARED.Geometry

type S = State.State

local ClubLifeSetup = {}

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

-- a plate point as the attribute's Vector3 (X plan x, Y plan y, Z plan z)
local function plateVector(p: Geo.Corner): Vector3
	return Vector3.new(p.X, p.Y, p.Z)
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
	VenueConfig.publishTracks(config, S.venue.lists, D)
	config:SetAttribute(GEOMETRY.ClubMin, plateVector(geo.clubMin))
	config:SetAttribute(GEOMETRY.ClubMax, plateVector(geo.clubMax))
	config:SetAttribute(GEOMETRY.VestibuleMin, plateVector(geo.vestMin))
	config:SetAttribute(GEOMETRY.VestibuleMax, plateVector(geo.vestMax))
	config:SetAttribute(GEOMETRY.PitCenter, plateVector(geo.pitPlate))
	config:SetAttribute(GEOMETRY.PitRadii, geo.pitRadii)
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

function ClubLifeSetup.event(S: S)
	local EVENT = S.venue.names.event
	-- made when missing false, and no event dancers: the Life script brings those and counts them
	local clubState = VenueSignals.stateFolder(ServerStorage, EVENT)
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
				if not Hold.handed(S) then
					task.spawn(Booth.eventEnded, S)
				end
			end
		end)
	)
	S.dropSignal = VenueSignals.bindable(clubState, C.DropSignal)
	S.guestEnded = VenueSignals.bindable(clubState, C.GuestSet.Ended)
end

function ClubLifeSetup.teardown(S: S)
	D.GuestSet.shutdown()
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
	Guest.flag(S, false)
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
		venue = S.venue.id,
		zone = C.SoundZone,
		hard = Kit.Sound.Party[C.SoundZone],
		config = S.venue.names.config,
		gridSwitch = N.Attr.ShowBeatDancers,
		eventAttribute = C.Event.event,
		dropSignal = C.DropSignal,
		clubState = S.clubState,
		player = function(): Instance?
			return Music.player(S)
		end,
		rng = S.rng,
		owner = S.script,
		beatSource = S.beatSource,
		onAir = function(): (boolean, string?, number?, number?)
			return Hold.onAir(S)
		end,
		cheer = { folder = MixLineNames.Bus.Folder, event = MixLineNames.Bus.Crowd },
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
