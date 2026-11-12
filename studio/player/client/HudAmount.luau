--!strict
-- The house Amount primitive (brief 61 items 171 and 179; docs/ui-spec/moonlight-hud/components.md section 2
-- "Amount"): a currency and its number as one unit that never splits or wraps. Its words are HudAmountRules' (pure,
-- offline tested) on Kit.MoonPanel's; Amount draws them (MOON: the coin, Kit.Display.MoonCoinImage, before the number,
-- or the word MOON in its place until the coin's id is set; Robux: R$, a space and the number), at the spec's tier and
-- strength (HudType.look).
-- API (HudTypes.AmountApi):
--   HudAmount.new(parent, spec: HudTypes.AmountSpec) -> Amount   the amount in parent; `root` is the run's clear Frame,
--       as wide as the run and one line tall (you set Position, AnchorPoint and LayoutOrder; a column of amounts
--       right-aligns with AnchorPoint x 1); `run` is its Amount (Amount.new's handle: run.role and run.show restyle it)
--   HudAmount.set(amount, value)     a new number, laid out anew
-- The amount ends with its root (amount.run.destroy(), or the root destroyed with its parent).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudAmount. Mirror of studio/player/client/HudAmount.luau in the project
-- folder.
local AmountRun = require("./Amount")
local HudAmountRules = require("./HudAmountRules")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")

export type Amount = { root: Frame, run: AmountRun.Amount, spec: HudTypes.AmountSpec }

local WORDS: HudAmountRules.Words = Kit.MoonPanel

local function new(parent: Instance, spec: HudTypes.AmountSpec): Amount
	local look = HudType.look(spec.tier, spec.strength)
	local own = table.clone(spec)
	local run = AmountRun.new(parent, HudAmountRules.words(own, WORDS), { size = look.size, role = look.role })
	return { root = run.root, run = run, spec = own }
end

local function set(amount: Amount, value: number)
	amount.spec.value = value
	amount.run.set(HudAmountRules.words(amount.spec, WORDS))
end

local HudAmount: HudTypes.AmountApi<Amount> = table.freeze({ new = new, set = set })

return HudAmount
