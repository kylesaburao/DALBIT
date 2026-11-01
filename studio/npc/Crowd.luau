--!strict
-- The crowd level's owner (phase 5q's level, behind the NPCs' API): the API other servers call to read, set and
-- follow the level. The sky still writes the attribute itself until it calls Crowd.set. The level lives on ReplicatedStorage.<Kit.Npc.Crowd.folder>.<Kit.Npc.Crowd.name> (a Configuration) as
-- the string attribute Kit.Npc.Crowd.attribute, one of Kit.Npc.CrowdScale's keys. Each call finds that Configuration,
-- making it (and its folder) when missing, with the default level (Kit.Npc.Crowd.default) when the attribute is
-- missing; it keeps nothing between calls. Clients read the attribute themselves with Kit's names (the STAFF panel).
--
--   Crowd.get(): string                      -- the level in force; a missing or unknown value reads as the default
--   Crowd.set(level: string): boolean        -- puts `level` in force; false, with a warning, when it is not one of
--                                            -- Kit.Npc.CrowdScale's levels (nothing changes)
--   Crowd.changed(fn: (level: string) -> ()): RBXScriptConnection
--                                            -- calls fn with the level in force (Crowd.get) on each change; the
--                                            -- caller owns the connection and disconnects it with its lifetime
-- Validation is CrowdRules' (pure, tested offline). Server only: ServerScriptService.DalbitNpcs.Crowd.
-- Kit values: Kit.Npc (Crowd, CrowdScale).
-- Mirror of studio/npc/Crowd.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CrowdRules = require("./CrowdRules")
local N = require("./LifeNames")

-- Kit's type from its static path; the runtime require below waits for it by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.DalbitBuild):WaitForChild(N.Module.Kit)) :: KitT

local CROWD = Kit.Npc.Crowd
local SCALE: CrowdRules.Scale = Kit.Npc.CrowdScale
local WARN = "Crowd: not a crowd level, so the level stays as it is: "

local Crowd = {}

-- the level's Configuration, made (with its folder and the default level) when missing
local function config(): Instance
	local folder = ReplicatedStorage:FindFirstChild(CROWD.folder)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = CROWD.folder
		made.Parent = ReplicatedStorage
		folder = made
	end
	local found = (folder :: Instance):FindFirstChild(CROWD.name)
	if found == nil then
		local made = Instance.new("Configuration")
		made.Name = CROWD.name
		made.Parent = folder
		found = made
	end
	local c = found :: Instance
	if c:GetAttribute(CROWD.attribute) == nil then
		c:SetAttribute(CROWD.attribute, CROWD.default)
	end
	return c
end

function Crowd.get(): string
	return CrowdRules.read(config():GetAttribute(CROWD.attribute), SCALE, CROWD.default)
end

function Crowd.set(level: string): boolean
	local valid = CrowdRules.level(level, SCALE)
	if valid == nil then
		warn(WARN .. tostring(level))
		return false
	end
	config():SetAttribute(CROWD.attribute, valid)
	return true
end

function Crowd.changed(fn: (level: string) -> ()): RBXScriptConnection
	return config():GetAttributeChangedSignal(CROWD.attribute):Connect(function()
		fn(Crowd.get())
	end)
end

return table.freeze(Crowd)
