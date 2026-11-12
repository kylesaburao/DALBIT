--!strict
-- MixVenueShare: the two pieces of state Mix.server's venues share, kept pure so they are tested offline (brief 61 items 140 and
-- 146 to 148). Pure Luau, no Roblox API; requires MixVenueNames (types).
--   MixVenueShare.counted(take) -> () -> (() -> ())   one claim counted over its holders: take() takes the resource and returns
--       its give back. Each call of the result is one holder and returns that holder's release: the first holder takes, the
--       last release gives back (a later holder takes again), and a release called twice counts once. Mix.server counts the
--       line chip's deck's claim (DalbitWork's DeckHooks.claimHall) over every venue's decks
--   MixVenueShare.owners(release) -> Owners   the venue whose line writes each player's own attributes:
--     sync(id, owner)   the owning venue now (nil for none); when it differs from the last one recorded (not nil), release(was,
--                       id) first, so the old owner clears what it wrote before the new owner publishes
--     of(id) -> VenueId?   the venue last recorded
--     forget(id)        a player who left the server: dropped with no release
-- Types: Owners. ModuleScript at ServerScriptService.DalbitMix.MixVenueShare. Tested by tests/mix_venue_share.luau.
local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")

type VenueId = MixVenueNames.VenueId
export type Owners = {
	sync: (id: number, owner: VenueId?) -> (),
	of: (id: number) -> VenueId?,
	forget: (id: number) -> (),
}

local MixVenueShare = {}

function MixVenueShare.counted(take: () -> () -> ()): () -> () -> ()
	local holders = 0
	local giveBack: (() -> ())? = nil
	return function(): () -> ()
		holders += 1
		if holders == 1 then
			giveBack = take()
		end
		local held = true
		return function()
			if not held then
				return
			end
			held = false
			holders -= 1
			local give = giveBack
			if holders == 0 and give ~= nil then
				giveBack = nil
				give()
			end
		end
	end
end

function MixVenueShare.owners(release: (venue: VenueId, id: number) -> ()): Owners
	local owners: { [number]: VenueId } = {}
	return {
		sync = function(id: number, owner: VenueId?)
			local was = owners[id]
			if was ~= nil and was ~= owner then
				release(was, id)
			end
			if owner ~= nil then
				owners[id] = owner
			else
				owners[id] = nil
			end
		end,
		of = function(id: number): VenueId?
			return owners[id]
		end,
		forget = function(id: number)
			owners[id] = nil
		end,
	}
end

return table.freeze(MixVenueShare)
