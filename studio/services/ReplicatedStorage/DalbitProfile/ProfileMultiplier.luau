--!strict
-- ProfileMultiplier: the multiplier on the MOON a player earns by play (brief 61 items 27, 28 and 43), pure Luau with no
-- Roblox API. VIP earns Multiplier.Vip, DOUBLE MOON Multiplier.DoubleMoon, both Multiplier.Both; STAFF earn none. It is
-- applied when a grant is credited (ProfileRules' grant rules), so the ledger entry and the toast carry the final points;
-- the merge never scales anything.
--
--   ProfileMultiplier.new(cfg) -> Multiplier     cfg: Kit.Store (Multiplier, VipPass, DoublePass)
--   multiplier.of(passes, staff) -> number       the factor: 1 for STAFF or no pass; passes: { [pass key]: held }
--   multiplier.scale(kind, points, factor) -> number
--       points scaled by factor and rounded to the nearest whole, halves up (5 at 1.5 is 8), when kind is one of
--       ProfileKinds.Multiplied; any other kind's points, or points of 0 or less (a debit), come back as they are
-- Types: Config, Multiplier. Owner: ProfileRules. Values: Kit.Store. Offline test: tests/profile_multiplier.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileMultiplier. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileMultiplier.luau.
local ProfileKinds = require("./ProfileKinds")

local ProfileMultiplier = {}

export type Config = {
	Multiplier: { Vip: number, DoubleMoon: number, Both: number },
	VipPass: string,
	DoublePass: string,
}
export type Multiplier = {
	of: (passes: { [string]: any }, staff: boolean) -> number,
	scale: (kind: string, points: number, factor: number) -> number,
}

function ProfileMultiplier.new(cfg: Config): Multiplier
	local factors = cfg.Multiplier
	local function of(passes: { [string]: any }, staff: boolean): number
		if staff then
			return 1
		end
		local vip = passes[cfg.VipPass] ~= nil
		local double = passes[cfg.DoublePass] ~= nil
		if vip and double then
			return factors.Both
		elseif vip then
			return factors.Vip
		elseif double then
			return factors.DoubleMoon
		end
		return 1
	end
	local function scale(kind: string, points: number, factor: number): number
		if ProfileKinds.Multiplied[kind] ~= true or points <= 0 then
			return points
		end
		return math.floor(points * factor + 0.5)
	end
	return { of = of, scale = scale }
end

return table.freeze(ProfileMultiplier)
