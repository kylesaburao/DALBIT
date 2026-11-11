--!strict
-- LineNames: the names THE LINE's rules and config share (brief 61 item 52), each defined once and frozen. Pure data,
-- requires nothing. ReplicatedStorage.DalbitLine.LineNames.
--
--   LineNames.Step     the cook's timed steps (the names of WorkConfig.Cook.Methods' steps)
--   LineNames.Kind     how a timed step is judged: Hold (a prompt held), Gap (FRY to FLIP), Ring (a cycling ring tapped)
--   LineNames.Mark     a step's or a dish's grade
--   LineNames.PayloadKey  the key the dish's mark rides under on its ticket's payload
--   LineNames.GlintAttr   the boolean attribute FoodLay sets on a laid Perfect dish's entry, which a client sparkles
--   LineNames.Folder      the folder under ReplicatedStorage that holds the remote
--   LineNames.Remote      the RemoteEvent the server creates there and fires to the cook only: (State?) while a timed step
--                         is current, nil when none is (a plain step, finished, dropped)
-- Types: State (the remote's payload: the step and its kind, since when it became current on the server's clock, for
-- FLIP the FRY press, the station part the ring is drawn over, and the dish's kitchen cook seconds when FLIP's bar
-- should show the grill's stages).
export type State = {
	step: string,
	kind: string,
	since: number,
	station: Instance?,
	cookSeconds: number?,
}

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
	Folder = "DalbitLine",
	Remote = "LineState",
	GlintAttr = "LinePerfect", -- the boolean attribute on a laid dish's entry: its ticket's mark was Perfect
})

return LineNames
