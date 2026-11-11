--!strict
-- GoalsDance: the rule for a dance goal's songs, pure Luau with no Roblox API (the facts are passed in). A song counts when
-- an ECLIPSE track changes after the player danced in ECLIPSE during that track and is still in ECLIPSE. ModuleScript at
-- ServerScriptService.DalbitGoals.GoalsDance. Offline test: tests/goals_run.luau.
--
--   GoalsDance.counts(seen, inEclipse, changed) -> boolean   whether one track change is a song for the player
--   GoalsDance.new(eclipse) -> Tracker                       one player's facts; eclipse is the area name that counts
--   tracker.setArea(area?)     the player's current area (an Enter or Visit's area; nil for none); leaving ECLIPSE drops
--                              what was seen
--   tracker.setDancing(on)     whether the character's dancing attribute is true now
--   tracker.trackChanged() -> boolean   the ECLIPSE track changed: counts the song and starts the next track's sighting
-- Types: Tracker.
export type Tracker = {
	setArea: (area: string?) -> (),
	setDancing: (on: boolean) -> (),
	trackChanged: () -> boolean,
}

local GoalsDance = {}

function GoalsDance.counts(seen: boolean, inEclipse: boolean, changed: boolean): boolean
	return changed and seen and inEclipse
end

function GoalsDance.new(eclipse: string): Tracker
	local inEclipse = false
	local dancing = false
	local seen = false
	local tracker = {} :: Tracker

	function tracker.setArea(area: string?)
		inEclipse = area == eclipse
		if inEclipse then
			seen = seen or dancing
		else
			seen = false
		end
	end

	function tracker.setDancing(on: boolean)
		dancing = on
		if on and inEclipse then
			seen = true
		end
	end

	function tracker.trackChanged(): boolean
		local counted = GoalsDance.counts(seen, inEclipse, true)
		seen = inEclipse and dancing
		return counted
	end

	return tracker
end

return table.freeze(GoalsDance)
