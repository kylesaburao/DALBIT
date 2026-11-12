--!strict
-- The house PriceBlock's rules (brief 61 items 171 and 179; docs/ui-spec/moonlight-hud/components.md section 4
-- "PriceBlock"): its fixed height on the grid and the words of its two lines. Pure Luau, no Roblox API: HudPriceBlock
-- draws from it and the offline test (studio/player/tests/hud_price_block.luau) drives it on Kit.Display's sizes and
-- Kit.MoonPanel's words.
--   HudPriceBlockRules.lineBox(px, lineHeight, unit) -> px   a text line's box on the grid: px x lineHeight rounded up
--       to a whole unit
--   HudPriceBlockRules.height(valuePx, metaPx, lineHeight, unit, tightGap) -> px   the block: the VALUE line's box,
--       tightGap, the META line's box; fixed, so the META line's room stays when that line is empty
--   HudPriceBlockRules.price(spec) -> HudTypes.AmountSpec?   the price line: spec.price on the Value tier, or nil (a
--       block of its META line alone)
--   HudPriceBlockRules.meta(meta?, W) -> MetaLine   the META line: its word, then its amount on the Meta tier: Left
--       W.BalanceLeft (the balance after), Need W.Need (the shortfall), Have W.YouHave (the balance), Becomes W.Becomes
--       (the balance with a pack); Status its words alone; none, an empty line
-- `W` is Kit.MoonPanel, as far as these read it (Words).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPriceBlockRules. Mirror of
-- studio/player/client/HudPriceBlockRules.luau in the project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local Kind, Tier = HudNames.PriceMetaKind, HudNames.Tier

-- Kit.MoonPanel's words a META line reads
export type Words = { BalanceLeft: string, Need: string, YouHave: string, Becomes: string }

-- a META line: its word and its amount (nil for a Status or no line)
export type MetaLine = { word: string, amount: HudTypes.AmountSpec? }

local HudPriceBlockRules = {}

function HudPriceBlockRules.lineBox(px: number, lineHeight: number, unit: number): number
	return math.ceil(px * lineHeight / unit) * unit
end

function HudPriceBlockRules.height(
	valuePx: number,
	metaPx: number,
	lineHeight: number,
	unit: number,
	tightGap: number
): number
	local lineBox = HudPriceBlockRules.lineBox
	return lineBox(valuePx, lineHeight, unit) + tightGap + lineBox(metaPx, lineHeight, unit)
end

-- an amount moved to a tier, its currency, number and sign kept
local function onTier(amount: HudTypes.AmountSpec, tier: HudNames.Tier): HudTypes.AmountSpec
	return { currency = amount.currency, value = amount.value, sign = amount.sign, tier = tier }
end

function HudPriceBlockRules.price(spec: HudTypes.PriceSpec): HudTypes.AmountSpec?
	local price = spec.price
	return if price ~= nil then onTier(price, Tier.Value) else nil
end

local function worded(word: string, amount: HudTypes.AmountSpec): MetaLine
	return { word = word, amount = onTier(amount, Tier.Meta) }
end

function HudPriceBlockRules.meta(meta: HudTypes.PriceMeta?, W: Words): MetaLine
	if meta == nil then
		return { word = "", amount = nil }
	elseif meta.kind == Kind.Left then
		return worded(W.BalanceLeft, meta.amount)
	elseif meta.kind == Kind.Need then
		return worded(W.Need, meta.amount)
	elseif meta.kind == Kind.Have then
		return worded(W.YouHave, meta.amount)
	elseif meta.kind == Kind.Becomes then
		return worded(W.Becomes, meta.amount)
	end
	return { word = meta.text, amount = nil }
end

return table.freeze(HudPriceBlockRules)
