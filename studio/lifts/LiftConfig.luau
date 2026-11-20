--!strict
-- The lifts' client values (phase 5o; Lifts' header lists them under "To the clients"): ReplicatedStorage.DalbitLifts'
-- Config (the live floors with their numbers and names, Kit.Lifts' entries the clients read by their own names
-- (LiftNames.Published), the held strips' colours, the moving kind's name (Moving), every Kit.Lifts.Hud and Kit.Lifts.Rumble entry), the cars' state
-- folder (Cars), the hall lamps (Kit.Lifts.HallsName) and the request remote (LiftRequest), each made afresh.
-- The other banks' floors, the tower banks' (LiftTowers) and the park lift's (ParkLift), are published beside
-- Moonlight's, a group per bank: Towers (those banks' names, comma-separated; set only while one runs), Tower_<bank>
-- (its floor keys, lowest first) and, per floor, N_, Ko_, En_ as Moonlight's and Fig_<key> (the figure it shows: its
-- label). Moonlight's floors show their keys and carry no Fig_.
--   LiftConfig.make(floors, groups) -> (Cars, LiftRequest, Halls)   -- floors: Moonlight's live floor keys, lowest
--       first; groups: the other banks' (Group: each one's name, live floors, lowest first, and floors' records)
-- ModuleScript at ServerScriptService.DalbitLifts.LiftConfig. Mirror of studio/lifts/LiftConfig.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local LiftGeometry = require("./LiftGeometry")
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi

local L = Kit.Lifts

local LiftConfig = {}

-- a bank group's floors for the clients (a tower bank's or the park lift's): its bank's name, its live floor keys
-- (lowest first) and its floors' records
export type Group = { id: string, floors: { string }, served: LiftGeometry.Served }

-- config's attributes for the floor key: its counter number, its names and, given, its figure
local function floorValues(config: Configuration, key: string, f: LiftGeometry.FloorRec, figure: string?)
	config:SetAttribute(N.Prefix.Number .. key, f.n)
	config:SetAttribute(N.Prefix.Ko .. key, f.ko)
	config:SetAttribute(N.Prefix.En .. key, f.en)
	if figure ~= nil then
		config:SetAttribute(N.Prefix.Figure .. key, figure)
	end
end

-- publishes the client values (ReplicatedStorage.DalbitLifts.Config) and returns the cars' state folder, the request
-- remote and the hall lamps; the folder is kept, the rest replaced
function LiftConfig.make(floors: { string }, groups: { Group }): (Folder, RemoteEvent, Configuration)
	local found = ReplicatedStorage:FindFirstChild(L.Folder)
	local folder: Instance
	if found ~= nil then
		folder = found
	else
		local made = Instance.new("Folder")
		made.Name = L.Folder
		made.Parent = ReplicatedStorage
		folder = made
	end
	for _, name in { N.Inst.Config, N.Inst.Cars, N.Inst.Request, L.HallsName } do
		local old = folder:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
	end
	local config = Instance.new("Configuration")
	config.Name = N.Inst.Config
	config:SetAttribute(N.Config.Floors, table.concat(floors, N.Separator))
	for _, key in floors do
		floorValues(config, key, L.Floors[key], nil)
	end
	local ids = {}
	for _, group in groups do
		table.insert(ids, group.id)
		config:SetAttribute(N.Prefix.Tower .. group.id, table.concat(group.floors, N.Separator))
		for _, key in group.floors do
			local f = group.served.floors[key]
			floorValues(config, key, f, if f.label ~= nil then f.label else key)
		end
	end
	if #ids > 0 then
		config:SetAttribute(N.Config.Towers, table.concat(ids, N.Separator))
	end
	for _, name in N.Published do
		config:SetAttribute(name, L[name])
	end
	-- the held strips' colours, dark and amber (their Neon is LiftBuild's)
	config:SetAttribute(N.Config.HeldOff, Kit.Finish.LiftHeldOff[2])
	config:SetAttribute(N.Config.HeldLit, Kit.Finish.LiftHeldLit[2])
	-- the Kind a moving car's state carries (its client glides it: LiftGlide)
	config:SetAttribute(N.Config.Moving, L.Kind.Moving)
	for _, entries in { L.Hud, L.Rumble } do
		for name, value in entries do
			config:SetAttribute(name, value)
		end
	end
	local states = Instance.new("Folder")
	states.Name = N.Inst.Cars
	local remote = Instance.new("RemoteEvent")
	remote.Name = N.Inst.Request
	local lamps = Instance.new("Configuration")
	lamps.Name = L.HallsName
	-- the cars' state, the hall lamps and the remote first, so a client that sees Config finds them
	states.Parent = folder
	lamps.Parent = folder
	remote.Parent = folder
	config.Parent = folder
	return states, remote, lamps
end

return LiftConfig
