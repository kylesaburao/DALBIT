--!strict
-- Runtime dependencies at the server boundary. All handlers share the
-- same contract and Kit. The session script owns all mutable records.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
type Kit = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type Names = typeof(require(ReplicatedStorage.DalbitShared.Residence93Names))
type Rules = typeof(require(ReplicatedStorage.DalbitShared.Residence93Rules))
type Sight = typeof(require(ReplicatedStorage.DalbitShared.Residence93Sight))
type Janitor = typeof(require(ReplicatedStorage.DalbitShared.Scope))
type Limit = typeof(require(ReplicatedStorage.DalbitShared.Limiter))
type Say = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))
type Seats = typeof(require(game.ServerScriptService.DalbitNpcs.SeatPrompt))

local M = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	Names = "Residence93Names",
	Rules = "Residence93Rules",
	Sight = "Residence93Sight",
	Scope = "Scope",
	Limit = "Limiter",
	Say = "SayOnce",
	Npcs = "DalbitNpcs",
	Seats = "SeatPrompt",
})
local folder = ReplicatedStorage:WaitForChild(M.Shared)
local npcs = game:GetService("ServerScriptService"):WaitForChild(M.Npcs)
local Scope = require(folder:WaitForChild(M.Scope)) :: Janitor
local N = require(folder:WaitForChild(M.Names)) :: Names
local Rules = require(folder:WaitForChild(M.Rules)) :: Rules
export type Lifetime = typeof(Scope.new())
export type DeviceState = typeof(Rules.device())
export type Device = typeof(Rules.Kinds.device[""])
export type Deck = typeof(Rules.Kinds.deck[""])
export type Control = typeof(Rules.Kinds.control[""])
export type Slide = typeof(Rules.Kinds.slide[""])
export type Pose = typeof(Rules.Kinds.pose[""])
export type RoomState = typeof(Rules.room(""))
export type Measure = (player: Player, prompt: ProximityPrompt, point: Attachment, excluded: Instance?) -> Humanoid?

return table.freeze({
	Humanoid = "Humanoid",
	Kit = require(folder:WaitForChild(M.Kit)) :: Kit,
	Names = N,
	Rules = Rules,
	Sight = require(folder:WaitForChild(M.Sight)) :: Sight,
	Scope = Scope,
	Limiter = require(folder:WaitForChild(M.Limit)) :: Limit,
	Say = require(folder:WaitForChild(M.Say)) :: Say,
	Seats = require(npcs:WaitForChild(M.Seats)) :: Seats,
})
