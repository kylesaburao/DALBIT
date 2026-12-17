--!strict
-- The celebrity visits' pass (phase 6b2, docs/detail-notes/6b-design.md decisions 50, 51, 57, 72; Script
-- ServerScriptService.DalbitCeleb.CelebPass, RunContext Legacy by its meta file; named apart from the Celeb module, as
-- one folder's FindFirstChild can't tell two instances named Celeb apart). Every Kit.Celeb.Tick seconds it hands the
-- Celeb runtime the night (Celeb.step): the night's number from ReplicatedStorage.SkySync's count attribute
-- (Kit.Atmosphere.EventNights.CountAttribute, the sky's NightCount rule, README section 15 "Event nights") and how far
-- into it the sky is (ReplicatedStorage.DalbitSky.SkyClock.read's count and nightFraction over SkySync; the fraction
-- nil by day). With no sky running it passes no night, so no visit comes on its own; the STAFF row's still do. The
-- runtime then starts the night's visits when due, runs the meetings and offers the stars' prompts. The house
-- (ServerScriptService.DalbitNpcs' Life) brings the waiting visits in. Each pass it also publishes the acts in
-- (Celeb.visiting) and the visits waiting for a table (Celeb.waitingKeys) for the STAFF panel's VISIT chips:
-- ReplicatedStorage.<Kit.Celeb.State.folder>.<name> (a Configuration, made when missing) carries each comma-joined,
-- as its <visiting> and <waiting> attributes. At its start it spawns the stars' portrait templates' build
-- (CelebPortraits.publish) for the clients' living photocards.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local SkyClock = require(ReplicatedStorage.DalbitSky.SkyClock)
local SkyNames = require(ReplicatedStorage.DalbitSky.SkyNames)
local Celeb = require("./Celeb")
local CelebPortraits = require("./CelebPortraits")

-- the night now: { number, fraction }, or nil with no sky (SkySync absent, or without its clock or night count yet)
local function night(): { number: number, fraction: number? }?
	local sync = ReplicatedStorage:FindFirstChild(SkyNames.Inst.SkySync)
	if sync == nil then
		return nil
	end
	local clock = SkyClock.read(sync:GetAttributes(), Kit.Atmosphere, workspace:GetServerTimeNow())
	if clock == nil or clock.count == nil then
		return nil
	end
	return { number = clock.count, fraction = clock.nightFraction }
end

-- the STAFF chips' state (Kit.Celeb.State)
local STATE = Kit.Celeb.State
local stateFolder = ReplicatedStorage:FindFirstChild(STATE.folder)
if stateFolder == nil then
	stateFolder = Instance.new("Folder")
	stateFolder.Name = STATE.folder
	stateFolder.Parent = ReplicatedStorage
end
local state = stateFolder:FindFirstChild(STATE.name)
if state == nil then
	state = Instance.new("Configuration")
	state.Name = STATE.name
	state.Parent = stateFolder
end
-- one attribute of the chips' state, keys comma-joined, set when it changed
local function publishKeys(attribute: string, keys: { string })
	local joined = table.concat(keys, ",")
	if state:GetAttribute(attribute) ~= joined then
		state:SetAttribute(attribute, joined)
	end
end
local function publish()
	publishKeys(STATE.visiting, Celeb.visiting())
	publishKeys(STATE.waiting, Celeb.waitingKeys())
end

task.spawn(CelebPortraits.publish)

local removing = Players.PlayerRemoving:Connect(Celeb.forget)
local alive = true
local destroying = script.Destroying:Connect(function()
	alive = false
	removing:Disconnect()
end)

while alive do
	local ok, err = pcall(function()
		Celeb.step(night())
		publish()
	end)
	if not ok then
		warn("Celeb: " .. tostring(err))
	end
	task.wait(Kit.Celeb.Tick)
end
destroying:Disconnect()
