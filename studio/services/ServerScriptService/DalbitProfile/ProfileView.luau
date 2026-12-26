--!strict
-- ProfileView: the State the profile server sends a player, as JSON (to its own player only: points and stats stay
-- private). Pure Luau on the values passed in: the encoder is a function, so the offline tests drive it.
--
--   ProfileView.json(d, v, saving, welcome, staff, canGift, canBuy) -> string
--       d: { canGiftMoon (server accepts MOON gifts), encode, Catalogue, Rules, R, passKeys, multiplier, momentsOf } (Rules: ProfileRules' statRows and R its
--       values; passKeys: the game passes in the order they are listed; multiplier: ProfileMultiplier's; momentsOf: the
--       bought moments' view); v: ProfileRules.view's value; saving: the store is known, so this
--       session saves; welcome: true in the one State that first shows the welcome; staff: STAFF, every sold item usable,
--       none of it owned unless in owned; canGift: the player's own policy lets them gift Robux items (Store.mayGift);
--       canBuy: it lets them buy with Robux (Store.mayBuy).
-- The JSON: { balance: number, earned: number, owned: [{ id, from (the giver's display name, absent unless a gift) }] in
-- the catalogue's order, equipped: [{ slot, id }] in Catalogue.Slots' order, album: [{ star, at (the card's time) }]
-- oldest first, statRows: [{ group, name, value }] in the STATS tab's order, passes: [pass key] the game passes held, in
-- passKeys' order, multiplier (the factor on MOON earned by play: 1, 1.5, 2 or 3, ProfileMultiplier; 1 for STAFF),
-- moments: d.momentsOf(v, staff) (MomentRules.View), saving, welcome, staff, canGiftMoon, canGift, canBuy }. Arrays throughout: JSON
-- makes an empty table an array.
-- Types: Deps. Owner: the profile server. Offline test: tests/profile_view.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileView. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileView.luau.
local ProfileMultiplier = require("../../ReplicatedStorage/DalbitProfile/ProfileMultiplier")

local ProfileView = {}

export type Deps = {
	canGiftMoon: boolean,
	encode: (value: any) -> string,
	Catalogue: any,
	Rules: any,
	R: any,
	passKeys: { string },
	multiplier: ProfileMultiplier.Multiplier,
	momentsOf: (v: any, staff: boolean) -> any, -- the bought moments' view (Moments.view)
}

function ProfileView.json(
	d: Deps,
	v: any,
	saving: boolean,
	welcome: boolean,
	staff: boolean,
	canGift: boolean,
	canBuy: boolean
): string
	local owned, equipped, album, passes = {}, {}, {}, {}
	for _, item in d.Catalogue.List do
		if v.owned[item.id] ~= nil then
			table.insert(owned, { id = item.id, from = v.gifts[item.id] })
		end
	end
	for _, slot in d.Catalogue.Slots do
		if v.equipped[slot] ~= nil then
			table.insert(equipped, { slot = slot, id = v.equipped[slot] })
		end
	end
	for star, at in v.album do
		table.insert(album, { star = star, at = at })
	end
	table.sort(album, function(a, b)
		return if a.at ~= b.at then a.at < b.at else a.star < b.star
	end)
	for _, key in d.passKeys do
		if v.passes[key] ~= nil then
			table.insert(passes, key)
		end
	end
	return d.encode({
		balance = v.balance,
		earned = v.earned,
		owned = owned,
		equipped = equipped,
		album = album,
		statRows = d.Rules.statRows(v, d.R),
		passes = passes,
		multiplier = d.multiplier.of(v.passes, staff),
		moments = d.momentsOf(v, staff),
		saving = saving,
		welcome = welcome,
		staff = staff,
		canGiftMoon = d.canGiftMoon,
		canGift = canGift,
		canBuy = canBuy,
	})
end

return table.freeze(ProfileView)
