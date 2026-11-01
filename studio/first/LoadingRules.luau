--!strict
-- The loading screen's ready rule (studio/first/LoadingScreen.luau), pure: no Roblox API, the facts passed in.
-- The world has streamed in round the spawn when the game is loaded and the local character has a Humanoid that
-- stands on a floor or sits in a seat. A seated Humanoid's FloorMaterial reads Air, so a seat counts as a floor: the
-- seat is a part, and a part streams to the client before the character can sit on it.
-- ModuleScript at ReplicatedFirst.LoadingRules, beside LoadingScreen. Test (run from the repo root):
--     luau studio/first/tests/loading_rules.luau

-- What the loading screen reads each frame: game:IsLoaded(), whether the local character has a Humanoid, whether
-- that Humanoid's FloorMaterial is not Air, and whether its SeatPart is set.
export type Facts = {
	loaded: boolean,
	hasHumanoid: boolean,
	onFloor: boolean,
	seated: boolean,
}

local function ready(facts: Facts): boolean
	return facts.loaded and facts.hasHumanoid and (facts.onFloor or facts.seated)
end

return table.freeze({
	ready = ready,
})
