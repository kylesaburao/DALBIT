--!strict
-- DjOnAirChange: whether a cue clock's change is a new track for the DJs' on-air swap (DjMix.step; brief 61 item 193), on the
-- server, in ClubLifeMusic's drop tick (ECLIPSE) and VenueStageMix (a show venue). CueClock reads a new track as a new key or
-- the same key's position moving back past its seek jump. While the venue's zone is handed to a player DJ's decks
-- (ClubLifeHold.handed; a show venue's st.held), the same key moving back is the deck on air jumping within its track (a hot
-- cue jumping back, a CUE return, a loop wrap), so it is no new track; a new key still is. Otherwise (the house) the change
-- is CueClock's, the same track started again among them. Pure Luau, no Roblox API; requires ClubLifeNames.
--   DjOnAirChange.of(change, lastKey, key, handed) -> string?   the change DjMix.step is given: CueClock.step's change for key,
--       lastKey the clock's track before that step (nil before its first), handed whether the zone is handed to the decks
-- ModuleScript at ServerScriptService.DalbitClub.DjOnAirChange. Tested by studio/club/tests/djonairchange.luau.
local ClubLifeNames = require("./ClubLifeNames")

local NEW = ClubLifeNames.Change.New

local DjOnAirChange = {}

function DjOnAirChange.of(change: string?, lastKey: string?, key: string, handed: boolean): string?
	if handed and change == NEW and key == lastKey then
		return nil
	end
	return change
end

return table.freeze(DjOnAirChange)
