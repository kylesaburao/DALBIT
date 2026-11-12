--!strict
-- The house Notice group (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 4 "Notice"), a
-- Fusion component: a result or a state shown in place of an action (BOUGHT, GIFT SENT, BUY FAILED, ECLIPSE ONLY),
-- never a disabled button. One stack slot: ButtonHeight tall and its parent's width, its parts in one row RowGap apart
-- (a UIListLayout), centred down it: the kind's glyph (HudNoticeRules.glyph) at IconSize S in the words' role, the
-- HEADING words, then the optional META detail (a state or a number, never an explanation). Words only: its follow-up
-- action (TRY AGAIN) is a Stack button in the next slot.
-- API (HudProps.NoticeApi):
--   HudNotice.Notice(scope, { spec: UsedAs<HudTypes.NoticeSpec> }) -> Frame   it follows the spec state (a new kind
--       swaps its glyph); cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudNotice. Mirror of studio/player/client/HudNotice.luau in the project
-- folder.
local Fusion = require("../Packages/Fusion")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudNoticeRules = require("./HudNoticeRules")
local HudProps = require("./HudProps")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")

local peek, Children = Fusion.peek, Fusion.Children
local N = HudLook.Name
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local LAYOUT = table.freeze({ Icon = 0, Words = 1, Detail = 2 })

local function Notice(scope: HudProps.Scope, props: HudProps.NoticeProps): Frame
	local glyphName = scope:Computed(function(use): string
		local spec: HudTypes.NoticeSpec = use(props.spec)
		return HudNoticeRules.glyph(spec.kind)
	end)
	local wordsSpec = scope:Computed(function(use): HudTypes.TextSpec
		local spec: HudTypes.NoticeSpec = use(props.spec)
		return { tier = HudNames.Tier.Heading, text = spec.text }
	end)
	local detailSpec = scope:Computed(function(use): HudTypes.TextSpec
		local spec: HudTypes.NoticeSpec = use(props.spec)
		return { tier = HudNames.Tier.Meta, text = if spec.detail ~= nil then spec.detail else "" }
	end)
	local words = HudType.Label(scope, { spec = wordsSpec })
	words.LayoutOrder = LAYOUT.Words
	local detail = HudType.Label(scope, { spec = detailSpec })
	detail.LayoutOrder = LAYOUT.Detail
	local root = scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.ButtonHeight)),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLook.number(N.RowGap)),
			}),
			words,
			detail,
		},
	}) :: Frame
	scope:Hydrate(detail)({
		Visible = scope:Computed(function(use): boolean
			local spec: HudTypes.NoticeSpec = use(props.spec)
			return spec.detail ~= nil and spec.detail ~= ""
		end),
	})
	-- the glyph, drawn anew when the kind changes, in the words' role
	local glyph: Frame? = nil
	scope:Observer(glyphName):onBind(function()
		if glyph ~= nil then
			glyph:Destroy()
		end
		local role = HudType.look(HudNames.Tier.Heading).role
		local made = HudIcons.new(root, peek(glyphName), { size = HudNames.IconSize.S, role = role })
		made.LayoutOrder = LAYOUT.Icon
		glyph = made
	end)
	table.insert(scope, function()
		if glyph ~= nil then
			glyph:Destroy()
		end
	end)
	return root
end

local HudNotice: HudProps.NoticeApi = table.freeze({ Notice = Notice })

return HudNotice
