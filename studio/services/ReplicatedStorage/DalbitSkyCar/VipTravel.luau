--!strict
-- VIP content in the MOON sheet. Keep two fixed action slots, including
-- while a refusal, cooldown or platform request replaces one action.
local Fusion = require("../Packages/Fusion")
local Names = require("../DalbitPlayer/HudNames")
local Props = require("../DalbitPlayer/HudProps")
local Types = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")
local Layout = require("./TravelLayout")
local Parts = require("./TravelParts")
local VipTravel = {}
local D = Kit.Display
local FIRST = Parts.Pitch + Layout.RouteHeight + D.ScreenGap
VipTravel.Height = Layout.vipHeight(D.ScreenTarget, D.ScreenGap)
local function idle() end
local function action(
	scope: Props.Scope,
	root: Frame,
	compact: boolean,
	rows: Fusion.Value<{ Types.StackRow }>,
	index: number
)
	local cell = Parts.cell(scope, root, FIRST + (index - 1) * Parts.Pitch)
	local notice = Parts.label(
		scope,
		cell,
		compact,
		scope:Computed(function(use): string
			local row = use(rows)[index]
			return if row ~= nil and row.kind == Names.StackRowKind.Notice then row.notice.text else ""
		end),
		Names.Tier.Action
	)
	local button = Parts.button(
		scope,
		cell,
		compact,
		scope:Computed(function(use): Types.ButtonSpec
			local row = use(rows)[index]
			if row ~= nil and row.kind == Names.StackRowKind.One then
				return row.button
			end
			return { role = Names.Role.Secondary, state = Names.ButtonState.Unavailable, text = "", onActivated = idle }
		end)
	)
	scope:Observer(rows):onBind(function()
		local row = Fusion.peek(rows)[index]
		button.Visible = row ~= nil and row.kind == Names.StackRowKind.One
		notice.Visible = row ~= nil and row.kind == Names.StackRowKind.Notice
	end)
end
function VipTravel.panel(
	scope: Props.Scope,
	compact: boolean,
	plate: string,
	rows: Fusion.Value<{ Types.StackRow }>
): Frame
	local root = scope:New("Frame")({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, VipTravel.Height),
	}) :: Frame
	Parts.label(scope, Parts.cell(scope, root, 0, 1, 2), compact, Kit.SkyCar.Screen.Words.Title, Names.Tier.Heading)
	Parts.label(scope, Parts.cell(scope, root, 0, 2, 2), compact, plate, Names.Tier.Meta, true)
	Parts.route(
		scope,
		root,
		Parts.Pitch,
		scope:Computed(function(use): number
			local second = use(rows)[2]
			return if second ~= nil
					and second.kind == Names.StackRowKind.One
					and second.button.role == Names.Role.Secondary
				then 1
				else 0
		end)
	)
	for i = 1, Layout.VipActions do
		action(scope, root, compact, rows, i)
	end
	return root
end
return table.freeze(VipTravel)
