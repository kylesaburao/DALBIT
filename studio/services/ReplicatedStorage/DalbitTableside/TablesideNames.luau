--!strict
-- TablesideNames: the names TABLESIDE GRILL's rules and the REQUEST GRILL chip share (brief 61 item 57,
-- docs/detail-notes/61/phase3-design.md), each defined once and frozen. Pure data, requires nothing.
-- ReplicatedStorage.DalbitTableside.TablesideNames.
--
--   TablesideNames.Chip      the REQUEST GRILL chip's state, as the server sends it on Kit.Food.Menu.RemoteGrillState:
--                            Request (nothing asked: a press asks), Asked (a press cancels), OrderFirst (nothing on the
--                            grill or the table to grill: a press asks for nothing)
--   TablesideNames.Press     what a press on the chip does: Post (a request opens), Cancel (it closes), Refuse (nothing
--                            to grill)
--   TablesideNames.Reason    why a request is refused
--   TablesideNames.Stat      the profile counter a PERFECT visit adds to (a Kit.Profile.Counters name)
--   TablesideNames.Module    the instance names the staff visit's servers look up (Food.server, Tableside.server)
local TablesideNames = table.freeze({
	Chip = table.freeze({ Request = "Request", Asked = "Asked", OrderFirst = "OrderFirst" }),
	Press = table.freeze({ Post = "Post", Cancel = "Cancel", Refuse = "Refuse" }),
	Reason = table.freeze({ NothingToGrill = "NothingToGrill" }),
	Stat = table.freeze({ PerfectDishes = "perfectDishes" }),
	Module = table.freeze({
		Build = "DalbitBuild",
		Kit = "Kit",
		Npcs = "DalbitNpcs",
		FoodBus = "FoodBus",
		Work = "DalbitWork",
		Plan = "Plan",
		TablesideHooks = "TablesideHooks",
		Profile = "DalbitProfile",
		ProfileApi = "ProfileApi",
		Line = "DalbitLine",
		LineRules = "LineRules",
		LineNames = "LineNames",
		Tableside = "DalbitTableside",
		TablesideRules = "TablesideRules",
		TablesideConfig = "TablesideConfig",
	}),
})

export type Chip = string
export type Press = string

return TablesideNames
