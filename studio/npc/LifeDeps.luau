--!strict
-- The modules the house life uses (6b3-L, the Life split), required once here in the order Life.server always required
-- them (Kit and Plan from ServerStorage.DalbitBuild, DalbitNpcs' own, the lifts' contract, the kitchen's), each waited
-- for by name (LifeNames.Module), so the Life modules share one copy and no module name is written twice. Owns
-- nothing else: no state, no instances.
--
--   LifeDeps.Kit, .Plan, .Circulation          -- the build's data and the lift hall's pieces (Build.Circulation)
--   LifeDeps.BuildingFrame                     -- the building frame's conversions (Kit's sibling; the frame is
--                                              -- Kit.Building)
--   LifeDeps.FloorLanding                      -- a lift floor's landing (Kit's sibling): the staff teleport's spot
--                                              -- and every floor's plan points (LifeGeo.floorWorld)
--   LifeDeps.Machine, .Service, .Seating, .Population, .Staff, .Claims, .SeatGroups, .NpcBody, .NpcWalk, .NpcLooks,
--   .HouseLooks, .ClubSpots, .HouseRules, .Clubbers, .Kitchen, .FoodBus, .StaffBus, .StaffLines
--                                              -- ServerScriptService.DalbitNpcs'
--   LifeDeps.Lifts                             -- ServerScriptService.DalbitLifts.Lifts
--   LifeDeps.Tipsy, .SprintRules               -- ReplicatedStorage.DalbitPlayer's: the tipsy rules and the walk speed
--                                              -- rule the player's walk shares (pure)
--   LifeDeps.DalbitNpcs                        -- the folder (ServerScriptService.DalbitNpcs) the Life modules live in
-- Mirror of studio/npc/LifeDeps.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitNpcs = script.Parent
local M = (require(DalbitNpcs.LifeNames) :: any).Module

-- the lifts' contract and the building frame, their types from their fixed locations (never run)
type LiftsApi = typeof(require(ServerScriptService.DalbitLifts.Lifts))
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))

local LifeDeps = {}

local DalbitBuild = ServerStorage:WaitForChild(M.DalbitBuild)
LifeDeps.Kit = require(DalbitBuild:WaitForChild(M.Kit)) :: any
LifeDeps.BuildingFrame = require(DalbitBuild:WaitForChild(M.BuildingFrame)) :: BuildingFrameApi
LifeDeps.FloorLanding = require(DalbitBuild:WaitForChild(M.FloorLanding)) :: FloorLandingApi
LifeDeps.Plan = require(DalbitBuild:WaitForChild(M.Plan)) :: any
LifeDeps.Circulation = require(DalbitBuild:WaitForChild(M.Build):WaitForChild(M.Circulation)) :: any
LifeDeps.DalbitNpcs = DalbitNpcs
LifeDeps.Machine = require(DalbitNpcs:WaitForChild(M.Machine)) :: any
LifeDeps.Service = require(DalbitNpcs:WaitForChild(M.Service)) :: any
LifeDeps.Seating = require(DalbitNpcs:WaitForChild(M.Seating)) :: any
LifeDeps.Population = require(DalbitNpcs:WaitForChild(M.Population)) :: any
LifeDeps.Staff = require(DalbitNpcs:WaitForChild(M.Staff)) :: any
LifeDeps.Claims = require(DalbitNpcs:WaitForChild(M.Claims)) :: any
LifeDeps.SeatGroups = require(DalbitNpcs:WaitForChild(M.SeatGroups)) :: any
LifeDeps.NpcBody = require(DalbitNpcs:WaitForChild(M.NpcBody)) :: any
LifeDeps.NpcWalk = require(DalbitNpcs:WaitForChild(M.NpcWalk)) :: any
LifeDeps.NpcLooks = require(DalbitNpcs:WaitForChild(M.NpcLooks)) :: any
LifeDeps.HouseLooks = require(DalbitNpcs:WaitForChild(M.HouseLooks)) :: any
LifeDeps.ClubSpots = require(DalbitNpcs:WaitForChild(M.ClubSpots)) :: any
LifeDeps.HouseRules = require(DalbitNpcs:WaitForChild(M.HouseRules)) :: any
LifeDeps.Clubbers = require(DalbitNpcs:WaitForChild(M.Clubbers)) :: any
LifeDeps.Lifts = require(ServerScriptService:WaitForChild(M.DalbitLifts):WaitForChild(M.Lifts)) :: LiftsApi
LifeDeps.Kitchen = require(DalbitNpcs:WaitForChild(M.Kitchen)) :: any
LifeDeps.FoodBus = require(DalbitNpcs:WaitForChild(M.FoodBus)) :: any
LifeDeps.StaffBus = require(DalbitNpcs:WaitForChild(M.StaffBus)) :: any
LifeDeps.StaffLines = require(DalbitNpcs:WaitForChild(M.StaffLines)) :: any
local DalbitPlayer = ReplicatedStorage:WaitForChild(M.DalbitPlayer)
LifeDeps.Tipsy = require(DalbitPlayer:WaitForChild(M.Tipsy)) :: any
LifeDeps.SprintRules = require(DalbitPlayer:WaitForChild(M.SprintRules)) :: any

return table.freeze(LifeDeps)
