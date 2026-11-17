--!strict
-- The ground district's names that more than one place reads: the signal lamps' attributes (District writes them,
-- CarMotion's client reads them), the one ground model that streams by default, the modules District.build calls
-- when present, and the G hall's models Shophouse.build counts. Names only, no logic.
-- ModuleScript at ServerStorage.DalbitContext.DistrictNames. Mirror of studio/context/DistrictNames.luau in the
-- project folder.

local DistrictNames = table.freeze({
	-- a signal lamp's attributes (tagged DistrictPlan.TRAFFIC.lamp_tag)
	Lamp = table.freeze({
		Node = "Node",
		Phase = "Phase",
		Approach = "Approach",
		Colour = "Colour",
		LitColor = "LitColor",
	}),
	-- the ground plates' model, the one district model that streams Default (every other is Atomic)
	GroundModel = "Ground",
	-- the sibling modules District.build calls after the ground when they are present
	Modules = table.freeze({
		Shophouse = "Shophouse",
		Traffic = "Traffic",
		DistrictSound = "DistrictSound",
	}),
	-- the G hall's models (Shophouse.hall builds them; Shophouse.build counts them as the Hall family)
	Hall = table.freeze({
		Hall = "Hall",
		CoreG = "CoreG",
		Podium = "OwnTowerPodium",
	}),
})

return DistrictNames
