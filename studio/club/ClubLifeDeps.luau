--!strict
-- The modules the club life uses (ClubLife, the club's crowd), required once here in the order ClubLife has always
-- required them (Kit and Plan from ServerStorage.DalbitBuild, the club's own, ReplicatedStorage.DalbitClub's shared
-- ones, the sound's Transport, ServerScriptService.DalbitNpcs' shared NPC modules), each waited for by name
-- (ClubLifeNames.Module), so the ClubLife modules share one copy and no module name is written twice. Owns nothing
-- else: no state, no instances. The first require of this module yields until each is there.
--
--   ClubLifeDeps.Kit, .Plan                          -- the build's data
--   ClubLifeDeps.ClubLooks, .EventLooks, .B2B, .CueClock, .EarlyDjs, .GuestSet, .ClubDance, .ClubberLookData
--                                                    -- ServerScriptService.DalbitClub's
--   ClubLifeDeps.ClubCues, .DanceTempo, .GlassHold, .DjPlan, .DjGearTimes -- ReplicatedStorage.DalbitClub's
--   ClubLifeDeps.Transport                           -- ReplicatedStorage.DalbitSound.Transport
--   ClubLifeDeps.NpcBody, .NpcWalk, .Claims, .HouseRules, .ClubSpots, .SeatGroups, .Clubbers
--                                                    -- ServerScriptService.DalbitNpcs'
-- Mirror of studio/club/ClubLifeDeps.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitClub = script.Parent
local M = require(DalbitClub.ClubLifeNames).Module

local ClubLifeDeps = {}

local DalbitBuild = ServerStorage:WaitForChild(M.DalbitBuild)
ClubLifeDeps.Kit = require(DalbitBuild:WaitForChild(M.Kit)) :: any
ClubLifeDeps.Plan = require(DalbitBuild:WaitForChild(M.Plan)) :: any
ClubLifeDeps.ClubLooks = require(DalbitClub:WaitForChild(M.ClubLooks)) :: any
ClubLifeDeps.EventLooks = require(DalbitClub:WaitForChild(M.EventLooks)) :: any
ClubLifeDeps.B2B = require(DalbitClub:WaitForChild(M.B2B)) :: any
ClubLifeDeps.CueClock = require(DalbitClub:WaitForChild(M.CueClock)) :: any
ClubLifeDeps.EarlyDjs = require(DalbitClub:WaitForChild(M.EarlyDjs)) :: any
ClubLifeDeps.GuestSet = require(DalbitClub:WaitForChild(M.GuestSet)) :: any
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
ClubLifeDeps.ClubCues = require(Shared:WaitForChild(M.ClubCues)) :: any
ClubLifeDeps.Transport = require(ReplicatedStorage:WaitForChild(M.DalbitSound):WaitForChild(M.Transport)) :: any
ClubLifeDeps.ClubDance = require(DalbitClub:WaitForChild(M.ClubDance)) :: any
ClubLifeDeps.DanceTempo = require(Shared:WaitForChild(M.DanceTempo)) :: any
ClubLifeDeps.GlassHold = require(Shared:WaitForChild(M.GlassHold)) :: any
ClubLifeDeps.DjPlan = require(Shared:WaitForChild(M.DjPlan)) :: any
ClubLifeDeps.DjGearTimes = require(Shared:WaitForChild(M.DjGearTimes)) :: any
ClubLifeDeps.ClubberLookData = require(DalbitClub:WaitForChild(M.ClubberLookData)) :: any
local DalbitNpcs = ServerScriptService:WaitForChild(M.DalbitNpcs)
ClubLifeDeps.NpcBody = require(DalbitNpcs:WaitForChild(M.NpcBody)) :: any
ClubLifeDeps.NpcWalk = require(DalbitNpcs:WaitForChild(M.NpcWalk)) :: any
ClubLifeDeps.Claims = require(DalbitNpcs:WaitForChild(M.Claims)) :: any
ClubLifeDeps.HouseRules = require(DalbitNpcs:WaitForChild(M.HouseRules)) :: any
ClubLifeDeps.ClubSpots = require(DalbitNpcs:WaitForChild(M.ClubSpots)) :: any
ClubLifeDeps.SeatGroups = require(DalbitNpcs:WaitForChild(M.SeatGroups)) :: any
ClubLifeDeps.Clubbers = require(DalbitNpcs:WaitForChild(M.Clubbers)) :: any

return table.freeze(ClubLifeDeps)
