--!strict
-- The house PriceBlock group (brief 61 items 171, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 4
-- "PriceBlock"), a Fusion component: what a spend costs and what it leaves, right above the ActionStack that pays it
-- (SectionGap over it, the container's to place). Two lines TightGap apart (a UIListLayout), each a line box on the grid
-- (HudPriceBlockRules.lineBox at Kit.Display.LineHeight and Unit): the price, a VALUE HudAmount (none for a block of
-- its META line alone, a held pass), then one META line, its word and an amount TightGap apart
-- (HudPriceBlockRules.meta: LEFT the balance after, NEED the shortfall, YOU HAVE the balance, BECOMES the balance with a
-- pack, in Kit.MoonPanel's words, or a Status word). Its height is fixed (HudPriceBlockRules.height), so a line's room
-- stays when it is empty; it is its parent's width, its lines from the left.
-- API (HudProps.PriceBlockApi):
--   HudPriceBlock.PriceBlock(scope, { spec: UsedAs<HudTypes.PriceSpec> }) -> Frame   both lines follow the spec state
--       in place; cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPriceBlock. Mirror of studio/player/client/HudPriceBlock.luau in
-- the project folder.
local Fusion = require("../Packages/Fusion")
local HudAmount = require("./HudAmount")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPriceBlockRules = require("./HudPriceBlockRules")
local HudProps = require("./HudProps")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")

local Children = Fusion.Children
local N = HudLook.Name
local Tier = HudNames.Tier
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
-- a text size's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"
local LAYOUT = table.freeze({ Price = 1, Meta = 2, Before = 1, Amount = 2 })

local WORDS: HudPriceBlockRules.Words = Kit.MoonPanel

local function tierPx(tier: HudNames.Tier): number
	return HudLook.number(HudType.look(tier).size .. SIZE_SUFFIX)
end

-- a line: its box tall and the block's width, its parts in a row from the left, TightGap apart
local function line(scope: HudProps.Scope, height: number, order: number, parts: { Fusion.Child }): Frame
	local kids: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, HudLook.number(N.TightGap)),
		}),
	}
	for _, part in parts do
		table.insert(kids, part)
	end
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
		[Children] = kids,
	}) :: Frame
end

-- an amount while `amountOf` gives one, made when it appears and ended when it goes, its number and look in place
local function optionalAmount(
	scope: HudProps.Scope,
	amountOf: (use: Fusion.Use) -> HudTypes.AmountSpec?,
	order: number
): Fusion.Child
	local present = scope:Computed(function(use): boolean
		return amountOf(use) ~= nil
	end)
	return scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
		if not use(present) then
			return {}
		end
		local last: HudTypes.AmountSpec? = nil
		local spec = inner:Computed(function(use2): HudTypes.AmountSpec
			local now = amountOf(use2)
			if now ~= nil then
				last = now
				return now
			end
			-- gone: this amount is about to end; it keeps the last it showed
			return last :: HudTypes.AmountSpec
		end)
		local made = HudAmount.Amount(inner, { spec = spec })
		made.LayoutOrder = order
		return made
	end)
end

local function PriceBlock(scope: HudProps.Scope, props: HudProps.PriceProps): Frame
	local lineHeight, unit = HudLook.number(N.TextLineHeight), HudLook.number(N.Unit)
	local valuePx, metaPx = tierPx(Tier.Value), tierPx(Tier.Meta)
	local metaLine = scope:Computed(function(use): HudPriceBlockRules.MetaLine
		local spec: HudTypes.PriceSpec = use(props.spec)
		return HudPriceBlockRules.meta(spec.meta, WORDS)
	end)
	local word = scope:Computed(function(use): string
		return use(metaLine).word
	end)
	local wordLabel = HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = Tier.Meta, text = use(word) }
		end),
	})
	scope:Hydrate(wordLabel)({
		LayoutOrder = LAYOUT.Before,
		Visible = scope:Computed(function(use): boolean
			return use(word) ~= ""
		end),
	})
	local priceLine = line(scope, HudPriceBlockRules.lineBox(valuePx, lineHeight, unit), LAYOUT.Price, {
		optionalAmount(scope, function(use)
			return HudPriceBlockRules.price(use(props.spec))
		end, LAYOUT.Price),
	})
	local metaRow = line(scope, HudPriceBlockRules.lineBox(metaPx, lineHeight, unit), LAYOUT.Meta, {
		wordLabel,
		optionalAmount(scope, function(use)
			return use(metaLine).amount
		end, LAYOUT.Amount),
	})
	return scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		Size = UDim2.new(
			1,
			0,
			0,
			HudPriceBlockRules.height(valuePx, metaPx, lineHeight, unit, HudLook.number(N.TightGap))
		),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLook.number(N.TightGap)),
			}),
			priceLine,
			metaRow,
		},
	}) :: Frame
end

local HudPriceBlock: HudProps.PriceBlockApi = table.freeze({ PriceBlock = PriceBlock })

return HudPriceBlock
