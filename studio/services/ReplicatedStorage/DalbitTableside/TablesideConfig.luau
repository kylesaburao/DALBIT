--!strict
-- TablesideConfig: TABLESIDE GRILL's values, read from Kit by name (brief 61 item 57), so nothing here is a copy of a
-- number. Pure: TablesideConfig.from takes Kit's tables as passed in. ReplicatedStorage.DalbitTableside.TablesideConfig.
--
--   TablesideConfig.from(kit) -> Config   kit: { Food: { Grill, GrillFor, Menu }, Npc: { ActTime } }
--     Pieces       pieces a finished visit has taken (Kit.Food.GrillFor.Pieces)
--     IdleSeconds  seconds a request waits with nothing on the grill before it closes unpaid (Kit.Food.GrillFor)
--     TableGap     seconds between two paid visits nobody asked for at one table (Kit.Food.GrillFor)
--     GrillGap     seconds between one player's REQUEST GRILL presses (Kit.Food.Menu.GrillGap)
--     ActSeconds   seconds an NPC server acts at the table before its visit (Kit.Npc.ActTime.GrillFor)
--     Grill        the grill's own Config (Kit.Food.Grill), for the piece readings
local GrillPiece = require("../DalbitFood/GrillPiece")

export type Config = {
	Pieces: number,
	IdleSeconds: number,
	TableGap: number,
	GrillGap: number,
	ActSeconds: number,
	Grill: GrillPiece.Config,
}

export type KitView = {
	Food: {
		Grill: GrillPiece.Config,
		GrillFor: { Pieces: number, IdleSeconds: number, TableGap: number },
		Menu: { GrillGap: number },
	},
	Npc: { ActTime: { GrillFor: number } },
}

local TablesideConfig = {}

function TablesideConfig.from(kit: KitView): Config
	local f = kit.Food.GrillFor
	return table.freeze({
		Pieces = f.Pieces,
		IdleSeconds = f.IdleSeconds,
		TableGap = f.TableGap,
		GrillGap = kit.Food.Menu.GrillGap,
		ActSeconds = kit.Npc.ActTime.GrillFor,
		Grill = kit.Food.Grill,
	})
end

return table.freeze(TablesideConfig)
