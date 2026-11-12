--!strict
-- The moving looks of worn pieces on this client (brief 61 item 29; 6c-design decision 25): the HOLO LIGHTSTICK
-- shimmers and, like the UNBROKEN LIGHTSTICK, pulses on the beat in ECLIPSE and the hall; the AURORA SCARF's colour drifts slowly; the
-- MOON HALO breathes. A part is one when ProfileParts built it with an effect: the tag Kit.Profile.Effects.Tag and the
-- attribute Kit.Profile.Effects.Attr (a Catalogue.Fx name; ToAttr names a Drift piece's target finish). Parts are found
-- by the tag's added and removed signals, on any character, and driven by one RenderStepped connection over the set.
-- Nothing is sent to the server and the server does no per-frame work.
-- The beat is ClubRig's: the Beat attribute (ClubNames.Signal.Beat) of the Rig model under Workspace.Dalbit.Building,
-- found as ClubShake finds it. A glow reads it only while its part is inside ECLIPSE (VenueHere.at). In the entrance hall
-- the beat is the hall lights': the attribute MixNames.Lights.Pulse on the Folder MixNames.Lights.Folder that HallPulse
-- makes under this player's PlayerGui, read while the part is inside the hall's gate (HallPulseRules.inGateWorld, the
-- gate HallPulse runs on). ProfileFxRules.beatAt picks between them; anywhere else, while the Rig is not streamed in, and
-- while the hall lights are idle on this client, a lightstick stays lit as built. A glow's level (ProfileFxRules) shows as the part's
-- transparency (a number write, nothing allocated); a drifting part's Color is set from its own colour and its target
-- finish's. With the player's reduce motion on (the attribute Kit.House.ReduceMotion names) every part is held at its
-- own look. Colours are existing Kit.Profile.Finish colours. Every connection is on a Scope, dropped when this script
-- goes. A part with an effect or target the catalogue doesn't name is left as built and warned once.
-- Script (RunContext Client) at ReplicatedStorage.DalbitProfile.ProfileFxClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Catalogue = require("../DalbitShared/Catalogue")
local ClubClientNames = require("../DalbitClub/ClubClientNames")
local HallPulseRules = require("../DalbitMix/HallPulseRules")
local Kit = require("../DalbitShared/Kit")
local MixNames = require("../DalbitMix/MixNames")
local Plan = require("../DalbitShared/Plan")
local ProfileFxRules = require("./ProfileFxRules")
local ProfileParts = require("./ProfileParts")
local Scope = require("../DalbitShared/Scope")
local VenueHere = require("../DalbitClub/VenueHere")
local VenueNames = require("../DalbitClub/VenueNames")

local E, Fx = Kit.Profile.Effects, Catalogue.Fx
local INST, RIG = ClubClientNames.Inst, ClubClientNames.Rig
local LIGHTS = MixNames.Lights
local PLAYER_GUI = "PlayerGui" -- Roblox's name for the player's PlayerGui
local hallGate = HallPulseRules.gate(Plan.DJ_FRONT[1], Plan.DJ_FRONT[2], Plan.Z_MAIN, Plan.Z_SOFFIT)

type Entry = { part: BasePart, effect: string, restTransparency: number, restColour: Color3, targetColour: Color3? }

local scope = Scope.new()
local entries: { Entry } = {}
local indexOf: { [Instance]: number } = {}
local warned: { [string]: boolean } = {}
local reduce = false

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("ProfileFxClient: " .. message)
	end
end

-- the effect a part's attributes name: its Catalogue.Fx name and, for Drift, its target finish's colour
local function effectOf(part: BasePart): (string?, Color3?)
	local effect = part:GetAttribute(E.Attr)
	if type(effect) ~= "string" or Fx[effect] == nil then
		warnOnce("fx:" .. tostring(effect), part:GetFullName() .. " has no known effect (" .. tostring(effect) .. ")")
		return nil, nil
	end
	if effect ~= Fx.Drift then
		return effect, nil
	end
	local target = part:GetAttribute(E.ToAttr)
	if type(target) ~= "string" or Kit.Profile.Finish[target] == nil then
		warnOnce(
			"to:" .. tostring(target),
			part:GetFullName() .. " drifts toward no finish (" .. tostring(target) .. ")"
		)
		return nil, nil
	end
	return effect, ProfileParts.finish(Kit, target)[2]
end

local function rest(e: Entry)
	e.part.Transparency = e.restTransparency
	e.part.Color = e.restColour
end

local function add(inst: Instance)
	if not inst:IsA("BasePart") or indexOf[inst] ~= nil then
		return
	end
	local effect, target = effectOf(inst)
	if effect == nil then
		return
	end
	table.insert(entries, {
		part = inst,
		effect = effect,
		restTransparency = inst.Transparency,
		restColour = inst.Color,
		targetColour = target,
	})
	indexOf[inst] = #entries
end

local function remove(inst: Instance)
	local at = indexOf[inst]
	if at == nil then
		return
	end
	local last = entries[#entries]
	entries[at] = last
	indexOf[last.part] = at
	table.remove(entries)
	indexOf[inst] = nil
end

-- the Rig model (the one holding the ClubRig script), streamed in and out whole
local rig: Model? = nil
local function takeRig(inst: Instance)
	local model = inst.Parent
	if inst.Name == INST.ClubRig and model ~= nil and model:IsA("Model") and model.Name == INST.Rig then
		rig = model
	end
end

local function beatNow(): number?
	local model = rig
	if model == nil or model.Parent == nil then
		return nil
	end
	local beat = model:GetAttribute(RIG.Beat)
	return if type(beat) == "number" then beat else nil
end

-- the hall lights' Folder (HallPulse's, under this player's PlayerGui), kept as it comes and goes
local hallFolder: Instance? = nil
local function takeHallFolder(inst: Instance)
	if inst.Name == LIGHTS.Folder and inst:IsA("Folder") then
		hallFolder = inst
	end
end

local function hallPulseNow(): number?
	local folder = hallFolder
	if folder == nil or folder.Parent == nil then
		return nil
	end
	local pulse = folder:GetAttribute(LIGHTS.Pulse)
	return if type(pulse) == "number" then pulse else nil
end

local function frame()
	if reduce then
		return
	end
	local t = os.clock()
	local beat = beatNow()
	local hall = hallPulseNow()
	local mix = ProfileFxRules.mix(E, t)
	for _, e in entries do
		if ProfileFxRules.isGlow(Fx, e.effect) then
			local p = e.part.Position
			local inClub = beat ~= nil and VenueHere.at(p) == VenueNames.Default
			local inHall = hall ~= nil and HallPulseRules.inGateWorld(p.X, p.Y, p.Z, Kit.Y0, hallGate)
			local here = ProfileFxRules.beatAt(beat, inClub, hall, inHall)
			e.part.Transparency =
				ProfileFxRules.transparency(e.restTransparency, ProfileFxRules.level(Fx, E, e.effect, t, here))
		elseif e.targetColour ~= nil then
			e.part.Color = e.restColour:Lerp(e.targetColour, mix)
		end
	end
end

local player = Players.LocalPlayer
local function syncReduce()
	reduce = player:GetAttribute(Kit.House.ReduceMotion) == true
	if reduce then
		for _, e in entries do
			rest(e)
		end
	end
end

local building = workspace:WaitForChild(INST.Dalbit):WaitForChild(INST.Building)
for _, d in building:GetDescendants() do
	takeRig(d)
end
scope:add(building.DescendantAdded:Connect(takeRig))

local playerGui = player:WaitForChild(PLAYER_GUI)
for _, child in playerGui:GetChildren() do
	takeHallFolder(child)
end
scope:add(playerGui.ChildAdded:Connect(takeHallFolder))

syncReduce()
scope:add(player:GetAttributeChangedSignal(Kit.House.ReduceMotion):Connect(syncReduce))
scope:add(CollectionService:GetInstanceAddedSignal(E.Tag):Connect(add))
scope:add(CollectionService:GetInstanceRemovedSignal(E.Tag):Connect(remove))
for _, tagged in CollectionService:GetTagged(E.Tag) do
	add(tagged)
end
scope:add(RunService.RenderStepped:Connect(frame))
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
