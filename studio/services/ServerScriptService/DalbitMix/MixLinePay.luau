--!strict
-- MixLinePay: the MOON one SHIFT and one JOB of the hall DJ line pay a player, as the profile credits them (brief 61 item
-- 169.1): the base pay (Kit.Profile.Earn's Shift and Job) with the play multiplier applied by the profile's own rule
-- (ProfileMultiplier: the player's held passes and STAFF give the factor, and each grant is rounded on its own). The turn-end
-- card is built before the shift book credits the SHIFT, so the card reads the same rule rather than the granted amount. Pure
-- Luau, no Roblox API: a player's attributes come through cfg.attribute, so tests/mix_line_pay.luau drives it.
--   MixLinePay.new(cfg) -> MixLineTypes.Pay
--     cfg.store            Kit.Store: Multiplier, VipPass, DoublePass, PassOrder (every pass key) and PassAttributePrefix (each
--                          held pass is the Player attribute <prefix><key>, true while held)
--     cfg.earn             Kit.Profile.Earn: Shift and Job
--     cfg.staffAttribute   Kit.Atmosphere.Staff.attribute (true for a STAFF player, who earns no multiplier)
--     cfg.attribute(id, name) -> unknown   the attribute of the player with user id `id`, nil when they have left (who then
--                          read as holding nothing: the base pay)
-- Types: Config. ModuleScript at ServerScriptService.DalbitMix.MixLinePay.
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local ProfileMultiplier = require("../../ReplicatedStorage/DalbitProfile/ProfileMultiplier")
local MixLineTypes = require("./MixLineTypes")

export type Store = {
	Multiplier: { Vip: number, DoubleMoon: number, Both: number },
	VipPass: string,
	DoublePass: string,
	PassOrder: { string },
	PassAttributePrefix: string,
}
export type Config = {
	store: Store,
	earn: { Shift: number, Job: number },
	staffAttribute: string,
	attribute: (id: number, name: string) -> unknown,
}

local Kind = ProfileKinds.Kind

local MixLinePay = {}

function MixLinePay.new(cfg: Config): MixLineTypes.Pay
	local store = cfg.store
	local multiplier = ProfileMultiplier.new({
		Multiplier = store.Multiplier,
		VipPass = store.VipPass,
		DoublePass = store.DoublePass,
	})
	-- the player's factor now: only the passes they hold (a pass published false is not held), and STAFF
	local function factorOf(id: number): number
		local passes: { [string]: boolean } = {}
		for _, key in store.PassOrder do
			if cfg.attribute(id, store.PassAttributePrefix .. key) == true then
				passes[key] = true
			end
		end
		return multiplier.of(passes, cfg.attribute(id, cfg.staffAttribute) == true)
	end
	return {
		shift = function(id: number): number
			return multiplier.scale(Kind.Shift, cfg.earn.Shift, factorOf(id))
		end,
		job = function(id: number): number
			return multiplier.scale(Kind.Job, cfg.earn.Job, factorOf(id))
		end,
	}
end

return table.freeze(MixLinePay)
