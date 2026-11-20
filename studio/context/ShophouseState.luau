--!strict
-- The district buildings' one shared build state (Shophouse and its siblings ShophouseParts, ShophouseUpper,
-- ShophouseShells and ShophouseHall). Owner: Shophouse.build, which resets it at the start of each build; the siblings
-- read and write its fields during that build.
--
-- Contract:
--   ShophouseState.state.made        parts made through ShophouseParts.add since the reset (the chunks' sizes and the
--                                    families' counts read differences of it)
--   ShophouseState.state.rects       every building's plan rect by its id (runs round a building stop where another
--                                    stands by it)
--   ShophouseState.state.pending     { m, flush, parent } per enterable shop's chunk, flushed after the rows
--   ShophouseState.state.services    the G hall's ceiling services placed so far (each takes the next of the shop
--                                    services' kinds in turn); not reset by a build
--   ShophouseState.reset()           made, rects and pending back to empty
-- ModuleScript at ServerStorage.DalbitContext.ShophouseState. Mirror of studio/context/ShophouseState.luau in the
-- project folder.

-- an enterable shop's chunk, flushed into its block's model after the rows
export type Pending = { m: Model, flush: (Instance) -> Model, parent: Instance }
export type State = {
	made: number,
	rects: { [number]: { number } },
	pending: { Pending },
	services: number,
}

local ShophouseState = {}

local state: State = { made = 0, rects = {}, pending = {}, services = 0 }
ShophouseState.state = state

function ShophouseState.reset()
	state.made = 0
	state.rects = {}
	state.pending = {}
end

return table.freeze(ShophouseState)
