--!strict
-- The house's visits, walla and doors in the pass (6b3-L, the Life split): a player sitting at a free table gets a
-- server's visit once per sitting (HouseRules.visits; posted only in a served area, Food.served); each walla zone's
-- level (0..1) comes from its seat zones' seated count (HouseRules.walla) and goes to the sound system's walla owner,
-- Ambience.walla (ServerScriptService.DalbitSound.Ambience, found by SoundNames' names), every pass; and the swing doors
-- no walk needs now are let go.
--
--   LifeVisits.visitsAndWalla(players, now)
--   LifeVisits.releaseDoors()
-- Kit values: Kit.Npc (Walla, WallaFull; read by HouseRules.walla).
-- Mirror of studio/npc/LifeVisits.luau in the project folder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- the sound modules' types from their static paths; the runtime requires below wait for them by name
type SoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))
type AmbienceT = typeof(require(ServerScriptService.DalbitSound.Ambience))

-- the names this module needs before it has the sound system's names table: its folder and the names module in it
-- (SoundNames.Module.Folder and .Names own them)
local BOOT = table.freeze({
	Sound = "DalbitSound",
	SoundNames = "SoundNames",
})

local SN = require(ReplicatedStorage:WaitForChild(BOOT.Sound):WaitForChild(BOOT.SoundNames)) :: SoundNamesT
local Ambience =
	require(ServerScriptService:WaitForChild(SN.Module.Folder):WaitForChild(SN.Module.Ambience)) :: AmbienceT

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local Food = require(DalbitNpcs.LifeFood) :: any

local Kit, Service = D.Kit, D.Service
local Claims, HouseRules = D.Claims, D.HouseRules
local C = Kit.Npc
local planOf = LifeGeo.planOf
local served = Food.served

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeVisits = {}

local function visitsAndWalla(players: { any }, now: number)
	local characters = {}
	for _, player in players do
		if player.Character then
			characters[player.Character] = true
		end
	end
	local sitting: { [string]: boolean }, seated: { [string]: number } = {}, {}
	for _, g in S.groups do
		local playerSits, partyHeld = false, false
		for _, s in g.seats do
			local occupant = s.Occupant
			if occupant then
				seated[g.zone] = (seated[g.zone] or 0) + 1
				if characters[occupant.Parent] then
					playerSits = true
				end
			end
			if S.partySet[Claims.owner(s)] then
				partyHeld = true
			end
		end
		if playerSits and not partyHeld then
			local key = N.Key.Visit .. g.key
			sitting[key] = true
			S.visitGroup[key] = g
		end
	end
	local started, ended = HouseRules.visits(S.visitOpen, sitting)
	for _, key in started do
		local g = S.visitGroup[key]
		local _, y = planOf(g.centre)
		local area = HouseRules.area(g.zone, y, C)
		if served[area] then
			Service.post(S.q, N.Job.Visit, key, area, now)
		end
	end
	for _, key in ended do
		Service.drop(S.q, key)
		S.visitGroup[key] = nil
	end
	for name, level in HouseRules.walla(seated, S.seatsByZone, C) do
		Ambience.walla(name, level)
	end
end

-- let go of the doors no walk needs now
local function releaseDoors()
	local need = {}
	local function add(r)
		if r.walking and r.doorVenues then
			for v in r.doorVenues do
				need[v] = true
			end
		end
	end
	for _, p in S.parties do
		for _, m in p.members do
			add(m)
		end
	end
	for _, s in S.staff do
		add(s)
	end
	for door in S.held do
		if not need[S.doors[door]] or not door.Parent then
			S.held[door] = nil
			if door.Parent then
				door:SetAttribute(N.Attr.HoldOpen, nil)
			end
		end
	end
end

LifeVisits.visitsAndWalla = visitsAndWalla
LifeVisits.releaseDoors = releaseDoors

return LifeVisits
