--!strict
-- LineNames: the names THE LINE's rules and config share (brief 61 item 52), each defined once and frozen. Pure data,
-- requires nothing. ReplicatedStorage.DalbitLine.LineNames.
--
--   LineNames.Step     the cook's timed steps (the names of WorkConfig.Cook.Methods' steps)
--   LineNames.Kind     how a timed step is judged: Hold (a prompt held), Gap (FRY to FLIP), Ring (a cycling ring tapped)
--   LineNames.Mark     a step's or a dish's grade
--   LineNames.PayloadKey  the key the dish's mark rides under on its ticket's payload
--   LineNames.GlintAttr   the boolean attribute FoodLay sets on a laid Perfect dish's entry, which a client sparkles
local LineNames = table.freeze({
	Step = table.freeze({
		Simmer = "Simmer",
		Steam = "Steam",
		Brew = "Brew",
		Flip = "Flip",
		Plate = "Plate",
		Assemble = "Assemble",
		Scoop = "Scoop",
	}),
	Kind = table.freeze({ Hold = "Hold", Gap = "Gap", Ring = "Ring" }),
	Mark = table.freeze({ Perfect = "Perfect", Good = "Good", Plain = "Plain" }),
	PayloadKey = "lineMark",
	GlintAttr = "LinePerfect", -- the boolean attribute on a laid dish's entry: its ticket's mark was Perfect
})

return LineNames
