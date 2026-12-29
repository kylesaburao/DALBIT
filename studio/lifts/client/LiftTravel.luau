--!strict
-- LiftClient's travel sheet. Keep the live floor keys, loading state and
-- counter on LiftWorld's clock. Reflow only when the served bank or screen density changes.
local Fusion = require("../Packages/Fusion")
local Look = require("../DalbitPlayer/HudLook")
local Host = require("../DalbitPlayer/HudHost")
local Icons = require("../DalbitPlayer/HudIcons")
local Names = require("../DalbitPlayer/HudNames")
local Props = require("../DalbitPlayer/HudProps")
local Types = require("../DalbitPlayer/HudTypes")
local Layout = require("../DalbitSkyCar/TravelLayout")
local Parts = require("../DalbitSkyCar/TravelParts")
local Slot = require("../DalbitSkyCar/TravelSlot")
local HudLayout = require("./LiftHudLayout")
local N = require("./LiftNames")
local World = require("./LiftWorld")
local LiftTravel = {}
local A = N.Attr
local ACTION = N.Action
local DOORS = table.freeze({
	{ action = ACTION.Open, text = "OPEN", icon = Icons.Name.dooropen },
	{ action = ACTION.Close, text = "CLOSE", icon = Icons.Name.doorclose },
})
export type Hud = { step: (string?, Instance?, number, boolean) -> () }
function LiftTravel.new(scope: Props.Scope, w: World.World): Hud
	local current: string? = nil
	local served: string? = nil
	local calls = scope:Value("")
	local title = scope:Value("")
	local count = 0
	local slot = Slot.new(scope, Slot.Root.Lift, function(m)
		return HudLayout.travelTitle(count, m == Look.screen(true), m) + m.Gap + Layout.rows(count + 1, m)
	end)
	local body, compact = slot.body, slot.compact
	local heading = Parts.cell(scope, body, 0, 1, 3)
	Parts.label(scope, heading, compact, "LIFT", Names.Tier.Heading)
	local counter = Parts.cell(scope, body, 0)
	counter.Position = UDim2.fromScale(1 / 3, 0)
	Parts.label(scope, counter, compact, title, Names.Tier.Figure, true)
	local cells: { [string]: Frame } = {}
	for _, key in w.floors do
		local cell = Parts.cell(scope, body, 0)
		cell.Visible = false
		cells[key] = cell
		local _, en = w.names(key)
		local words = HudLayout.label(w.figure(key), en)
		Parts.button(
			scope,
			cell,
			compact,
			scope:Computed(function(use): Types.ButtonSpec
				local lit = w.listed(use(calls), key)
				return {
					role = if lit then Names.Role.Primary else Names.Role.Secondary,
					text = words,
					icon = if lit then Icons.Name.check else nil,
					onActivated = function()
						if current ~= nil and cell.Visible then
							w.request:FireServer(current, ACTION.Floor, key)
						end
					end,
				}
			end)
		)
	end
	local doors = Parts.cell(scope, body, 0)
	for i, door in DOORS do
		Parts.button(scope, Parts.cell(scope, doors, 0, i, #DOORS), compact, {
			role = Names.Role.Secondary,
			text = door.text,
			icon = door.icon,
			onActivated = function()
				if current ~= nil then
					w.request:FireServer(current, door.action)
				end
			end,
		})
	end
	local function place()
		local phone = Fusion.peek(compact)
		local m = Look.screen(phone)
		local height = HudLayout.travelTitle(count, phone, m)
		heading.Size = UDim2.new(heading.Size.X.Scale, heading.Size.X.Offset, 0, height)
		counter.Size = UDim2.new(2 / 3, 0, 0, height)
		local y = height + m.Gap
		for i = #w.floors, 1, -1 do
			local cell = cells[w.floors[i]]
			if cell.Visible then
				cell.Position = UDim2.fromOffset(0, y)
				y += Parts.Pitch
			end
		end
		doors.Position = UDim2.fromOffset(0, y)
	end
	scope:Observer(compact):onChange(place)
	local function serve(list: string)
		if list == served then
			return
		end
		served = list
		count = 0
		for key, cell in cells do
			cell.Visible = w.listed(list, key)
			if cell.Visible then
				count += 1
			end
		end
		place()
		Host.invalidate()
	end
	return {
		step = function(car, s, t, _still)
			if current ~= car then
				slot.open(false)
			end
			current = car
			slot.open(s ~= nil)
			if s == nil then
				return
			end
			serve(w.attr(s, A.Floors) or w.cfg(N.Config.Floors))
			calls:set(w.attr(s, A.Calls) or "")
			local label = w.shown(s, t)
			local dir = w.attr(s, A.Dir) or 0
			title:set(
				if w.attr(s, A.Loading) == true
					then w.cfg(N.Config.LoadingText)
					elseif dir > 0 then label .. " ▲"
					elseif dir < 0 then label .. " ▼"
					else label
			)
		end,
	}
end
return table.freeze(LiftTravel)
