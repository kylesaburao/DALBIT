--!strict
-- The pool, mezzanines and stairs share their setting out with the clients.
-- Resolve the same module in Studio's service tree and on disk in Luau.
type Api = typeof(require(game.ReplicatedStorage.DalbitShared.Residence93StructurePlan))
local Plan = require(
	if script
		then require("../KitForward").shared(script.Name)
		else "../../services/ReplicatedStorage/DalbitShared/Residence93StructurePlan"
) :: Api

export type Rect = typeof(Plan.void)
export type Basin = typeof(Plan.basins.lap)
export type Flight = typeof(Plan.flights.library)
return Plan
