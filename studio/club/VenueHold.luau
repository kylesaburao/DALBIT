--!strict
-- VenueHold: a show venue's house hold driven by its music zone's hand (brief 61 item 181): while the zone is handed to a player
-- DJ's decks (DalbitSound's Handed_<zone>), the stage holds (VenueStage's Handle.hold on, with the music on air and the stands that
-- make room); at the release it lets go. Pure Luau, no Roblox API: every seam is passed in, so the offline test
-- (studio/club/tests/venuehold.luau) drives it; VenueHoldWire is the glue. Owns no module state.
--   VenueHold.new(deps) -> Hold
--       deps: hold (the stage's Handle.hold), source (the music on air while held), spot (where the hold puts the stage: the
--       player's stand, the stands that make room and how far), lit (the stands lit for the player), stands (writes the lit
--       stands' value, nil to clear), encode (the lit stands' value: DalbitMix's MixShowStands.encode)
--   hold.handed(on)   the zone's hand now: a change to on calls hold(true, source, spot) and writes the lit stands' value
--       (encode(lit)); a change to off calls hold(false) and clears them; the same value again does nothing
--   hold.held() -> boolean
-- Types: Deps, Hold.
-- Mirror of studio/club/VenueHold.luau in the project folder.
export type Deps<Source, Spot> = {
	hold: (on: boolean, source: Source?, spot: Spot?) -> (),
	source: Source,
	spot: Spot,
	lit: { number },
	stands: (value: string?) -> (),
	encode: (stands: { number }) -> string,
}
export type Hold = {
	handed: (on: boolean) -> (),
	held: () -> boolean,
}

local VenueHold = {}

function VenueHold.new<Source, Spot>(deps: Deps<Source, Spot>): Hold
	local held = false
	local litValue = deps.encode(deps.lit)
	return {
		handed = function(on: boolean)
			if on == held then
				return
			end
			held = on
			if on then
				deps.hold(true, deps.source, deps.spot)
				deps.stands(litValue)
			else
				deps.hold(false, nil, nil)
				deps.stands(nil)
			end
		end,
		held = function(): boolean
			return held
		end,
	}
end

return table.freeze(VenueHold)
