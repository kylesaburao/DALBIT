--!strict
-- The house Amount primitive (brief 61 items 171, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 2
-- "Amount"), a Fusion component: a currency and its number as one unit that never splits or wraps. Its words are
-- HudAmountRules' (pure, offline tested) on Kit.MoonPanel's; the Amount run (Amount.new) draws them (MOON: the coin,
-- Kit.Display.MoonCoinImage, before the number, or the word MOON in its place until the coin's id is set; Robux: R$, a
-- space and the number), at the spec's tier and strength (HudType.look).
-- API (HudProps.AmountApi):
--   HudAmount.Amount(scope, { spec: UsedAs<HudTypes.AmountSpec> }) -> Frame   a clear frame as wide and tall as the
--       run (AutomaticSize XY; a column of amounts right-aligns with AnchorPoint x 1). It follows the spec state: a new
--       number sets the run's words in place, a new tier or strength draws the run anew. Cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudAmount. Mirror of studio/player/client/HudAmount.luau in the project
-- folder.
local AmountRun = require("./Amount")
local Fusion = require("../Packages/Fusion")
local HudAmountRules = require("./HudAmountRules")
local HudProps = require("./HudProps")
local HudLook = require("./HudLook")
local HudTypeRules = require("./HudTypeRules")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")

local peek = Fusion.peek

local WORDS: HudAmountRules.Words = Kit.MoonPanel
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)

local REGULAR = HudTypeRules.screenSizes(HudLook.screen(false))
local COMPACT = HudTypeRules.screenSizes(HudLook.screen(true))
local function Amount(scope: HudProps.Scope, props: HudProps.AmountProps): Frame
	local holder = scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		AutomaticSize = Enum.AutomaticSize.XY,
	}) :: Frame
	local run: AmountRun.Amount? = nil
	local previousScale: number? = nil
	local compact = props.compact
	local drawn: HudTypes.TierLook? = nil
	table.insert(scope, function()
		if run ~= nil then
			run.destroy()
		end
	end)
	-- a new look (tier or strength) draws the run anew at its size; new words alone set it in place
	local function update()
		local spec: HudTypes.AmountSpec = peek(props.spec)
		local l = HudType.look(spec.tier, spec.strength)
		local words = HudAmountRules.words(spec, WORDS)
		local scale = if compact == nil
			then 1
			else (if peek(compact) then COMPACT else REGULAR)(spec.tier) / HudLook.number(l.size .. "TextSize")
		if previousScale == scale and run ~= nil and drawn ~= nil and drawn.size == l.size and drawn.role == l.role then
			run.set(words)
			return
		end
		if run ~= nil then
			run.destroy()
		end
		local made = AmountRun.new(holder, words, { size = l.size, role = l.role, scale = scale })
		run, drawn, previousScale = made, l, scale
	end
	scope:Observer(props.spec):onBind(update)
	if compact ~= nil then
		scope:Observer(compact):onChange(update)
	end
	return holder
end

local HudAmount: HudProps.AmountApi = table.freeze({ Amount = Amount })

return HudAmount
