--!strict
-- Seated rider sheet over SkyCarHudView. The ride controller still owns
-- input, guard, server clock, refusal lifetime and destination presses.
local Fusion = require("../Packages/Fusion")
local Host = require("../DalbitPlayer/HudHost")
local Names = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
local Types = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")
local Layout = require("./TravelLayout")
local Parts = require("./TravelParts")
local Slot = require("./TravelSlot")
local View = require("./SkyCarHudView")
local SkyCarTravel = {}
local D = Kit.Display
local TITLE = Kit.SkyCar.Screen.Words.Title
local T = Names.Tier
local PITCH = Parts.Pitch
local ROUTE = Layout.RouteHeight + D.ScreenGap
export type Props = {
	show: HudProps.UsedAs<View.Show>,
	cap: HudProps.UsedAs<string?>,
	pending: HudProps.UsedAs<number?>,
	origin: HudProps.UsedAs<string>,
	progress: HudProps.UsedAs<number>,
	press: (number) -> (),
	back: () -> (),
}
local function action(
	scope: HudProps.Scope,
	slot: Slot.Slot,
	props: Props,
	index: number,
	y: number,
	pick: boolean
): TextButton
	local cell = Parts.cell(scope, slot.body, y)
	local notice = scope:Computed(function(use): string
		local act = use(props.show).acts[index]
		return if act ~= nil then act.notice or "" else ""
	end)
	local label = Parts.label(scope, cell, slot.compact, notice, T.Action)
	local hit = Parts.button(
		scope,
		cell,
		slot.compact,
		scope:Computed(function(use): Types.ButtonSpec
			local act = use(props.show).acts[index]
			local pending = use(props.pending)
			return {
				text = if act ~= nil then act.text else "",
				key = if pick then nil else use(props.cap),
				role = if act ~= nil and act.filled then Names.Role.Primary else Names.Role.Secondary,
				state = if pending == index then Names.ButtonState.Pending else Names.ButtonState.Rest,
				onActivated = function()
					props.press(index)
				end,
			}
		end)
	)
	hit.Selectable = pick
	scope:Observer(notice):onBind(function()
		label.Visible = Fusion.peek(notice) ~= ""
		hit.Visible = not label.Visible
	end)
	return hit
end

function SkyCarTravel.new(scope: HudProps.Scope, props: Props): Slot.Slot
	local slot = Slot.new(scope, Slot.Root.Ride, function(m)
		local s = Fusion.peek(props.show)
		return if s.kind == View.Kind.Pick then Layout.rows(#s.acts + 1, m) else Layout.rows(4, m) + ROUTE
	end)
	local body, compact = slot.body, slot.compact
	Parts.label(scope, Parts.cell(scope, body, 0, 1, 2), compact, TITLE, T.Heading)
	local page: HudProps.Scope? = nil
	local function clean()
		if page ~= nil then
			Fusion.doCleanup(page)
		end
		page = nil
	end
	table.insert(scope, clean)
	local shape = scope:Computed(function(use): number
		local show = use(props.show)
		return if show.kind == View.Kind.None then -1 elseif show.kind == View.Kind.Pick then #show.acts else 0
	end)
	scope:Observer(shape):onBind(function()
		local count = Fusion.peek(shape)
		slot.picker(nil, nil)
		clean()
		slot.open(count >= 0)
		if count < 0 then
			return
		end
		local layer: HudProps.Scope = Fusion.scoped(Fusion)
		page = layer
		body.CanvasPosition = Vector2.zero
		if count > 0 then
			local first: TextButton? = nil
			for i = 1, count do
				local button = action(layer, slot, props, i, i * PITCH, true)
				if first == nil and button.Visible then
					first = button
				end
			end
			slot.picker(props.back, first)
		else
			Parts.label(layer, Parts.cell(layer, body, 0, 2, 2), compact, props.origin, T.Meta, true)
			Parts.label(
				layer,
				Parts.cell(layer, body, PITCH),
				compact,
				layer:Computed(function(use)
					return use(props.show).title
				end),
				T.Figure
			)
			Parts.route(layer, body, 2 * PITCH, props.progress)
			local status = Parts.cell(layer, body, 2 * PITCH + ROUTE)
			status.Size = UDim2.new(1, -D.ScreenMeterValue, 0, D.ScreenTarget)
			Parts.label(
				layer,
				status,
				compact,
				layer:Computed(function(use)
					local show = use(props.show)
					return if use(props.pending) ~= nil
							and show.acts[1] ~= nil
							and show.acts[1].verb == View.Verb.Skip
						then "SKIPPING"
						else show.label
				end),
				T.Action
			)
			local clock = Parts.cell(layer, body, 2 * PITCH + ROUTE)
			clock.Size = UDim2.fromOffset(D.ScreenMeterValue, D.ScreenTarget)
			clock.Position = UDim2.new(1, -D.ScreenMeterValue, 0, 2 * PITCH + ROUTE)
			Parts.label(
				layer,
				clock,
				compact,
				layer:Computed(function(use)
					return use(props.show).clock
				end),
				T.Figure,
				true
			)
			action(layer, slot, props, 1, 3 * PITCH + ROUTE, false)
		end
		Host.invalidate()
	end)
	return slot
end
return table.freeze(SkyCarTravel)
