--!strict
-- Player-flown transit. The rider sees the same instruments without pilot
-- actions. Touch holds end with the initiating input or the sheet lifetime.
local Fusion = require("../Packages/Fusion")
local Host = require("../DalbitPlayer/HudHost")
local Icons = require("../DalbitPlayer/HudIcons")
local Names = require("../DalbitPlayer/HudNames")
local Props = require("../DalbitPlayer/HudProps")
local Text = require("../DalbitPlayer/HudText")
local Types = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")
local Flight = require("./SkyCarFlightNames")
local View = require("./SkyCarPilotHudView")
local State = require("./SkyCarPilotState")
local Layout = require("./TravelLayout")
local Parts = require("./TravelParts")
local Slot = require("./TravelSlot")
local PilotTravel = {}
local Mode = table.freeze({ None = "None", Pilot = "Pilot", Passenger = "Passenger" })
PilotTravel.Mode = Mode
local T = Names.Tier
local PITCH = Parts.Pitch
local WORDS = Kit.SkyCar.Screen.Words
local B = Flight.Button
local INPUT = "UserInputState"
export type Instruments = {
	mode: Props.UsedAs<string>,
	controls: Props.UsedAs<View.Controls>,
	pilotName: Props.UsedAs<string>,
	state: Props.UsedAs<string>,
	speed: Props.UsedAs<string>,
	height: Props.UsedAs<string>,
	clearance: Props.UsedAs<string>,
	alert: Props.UsedAs<string?>,
}
local function hold(scope: Props.Scope, hit: TextButton, button: Flight.Button, active: Props.UsedAs<boolean>)
	local watch: RBXScriptConnection? = nil
	local function release()
		if watch ~= nil then
			watch:Disconnect()
			watch = nil
			State.press(button, false)
		end
	end
	table.insert(scope, release)
	scope:Observer(active):onChange(function()
		if not Fusion.peek(active) then
			release()
		end
	end)
	table.insert(
		scope,
		hit.InputBegan:Connect(function(input)
			if not Fusion.peek(active) or watch ~= nil then
				return
			end
			if
				input.UserInputType ~= Enum.UserInputType.Touch
				and input.UserInputType ~= Enum.UserInputType.MouseButton1
			then
				return
			end
			State.press(button, true)
			watch = input:GetPropertyChangedSignal(INPUT):Connect(function()
				if
					input.UserInputState == Enum.UserInputState.End
					or input.UserInputState == Enum.UserInputState.Cancel
				then
					release()
				end
			end)
		end)
	)
end
local function control(
	scope: Props.Scope,
	cell: Frame,
	slot: Slot.Slot,
	read: (Fusion.Use) -> View.Control?,
	press: () -> (),
	icon: string?
): TextButton
	local hit = Parts.button(
		scope,
		cell,
		slot.compact,
		scope:Computed(function(use): Types.ButtonSpec
			local c = read(use)
			local state: Names.ButtonState = if c ~= nil and c.state == View.Look.Lit
				then Names.ButtonState.Lit
				elseif c == nil or c.state == View.Look.Unavailable then Names.ButtonState.Unavailable
				else Names.ButtonState.Rest
			return {
				role = Names.Role.Secondary,
				state = state,
				text = if c ~= nil then c.text else "",
				key = if c ~= nil then c.cap else nil,
				icon = if c ~= nil and c.cap ~= nil then nil else icon,
				onActivated = press,
			}
		end)
	)
	hit.Selectable = false
	return hit
end
local function noop() end
local function controls(
	scope: Props.Scope,
	slot: Slot.Slot,
	p: Instruments,
	touch: Props.UsedAs<boolean>,
	pilot: Props.UsedAs<boolean>
)
	local active = scope:Computed(function(use): boolean
		return use(touch) == true and use(slot.visible) == true
	end)
	local row = Parts.cell(scope, slot.body, 3 * PITCH)
	scope:Hydrate(row)({ Visible = touch })
	local function held(index: number, button: Flight.Button, read: (Fusion.Use) -> View.Control?)
		local hit = control(scope, Parts.cell(scope, row, 0, index, 3), slot, read, noop, nil)
		hold(scope, hit, button, active)
	end
	held(1, B.Up, function(use)
		return use(p.controls).up
	end)
	held(2, B.Down, function(use)
		return use(p.controls).down
	end)
	held(3, B.Boost, function(use)
		return use(p.controls).boost
	end)
	local pair = Parts.cell(scope, slot.body, 0)
	scope:Hydrate(pair)({
		Visible = pilot,
		Position = scope:Computed(function(use)
			return UDim2.fromOffset(0, if use(touch) then 4 * PITCH else 3 * PITCH)
		end),
	})
	control(scope, Parts.cell(scope, pair, 0, 1, 2), slot, function(use)
		return use(p.controls).lock
	end, State.lock, Icons.Name.lock)
	local exit = control(scope, Parts.cell(scope, pair, 0, 2, 2), slot, function(use)
		return use(p.controls).exit
	end, State.exit, nil)
	-- High exits stay dim but the pilot still gets the refusal.
	table.insert(
		scope,
		exit.Activated:Connect(function()
			if Fusion.peek(p.controls).exit.state == View.Look.Unavailable then
				State.exit()
			end
		end)
	)
end

function PilotTravel.new(scope: Props.Scope, p: Instruments): Slot.Slot
	local pilot = scope:Computed(function(use)
		return use(p.mode) == Mode.Pilot
	end)
	local touch = scope:Computed(function(use)
		return use(pilot) and use(p.controls).up ~= nil
	end)
	local rows = scope:Computed(function(use): number
		return if use(touch) then 5 elseif use(pilot) or use(p.mode) == Mode.Passenger then 4 else 0
	end)
	local slot = Slot.new(scope, Slot.Root.Flight, function(m)
		return Layout.rows(Fusion.peek(rows), m)
	end)
	local body, compact = slot.body, slot.compact
	Parts.label(scope, Parts.cell(scope, body, 0, 1, 2), compact, WORDS.Title, T.Heading)
	local state = Parts.label(
		scope,
		Parts.cell(scope, body, 0, 2, 2),
		compact,
		scope:Computed(function(use): string
			return use(p.alert) or use(p.state)
		end),
		T.Action,
		true
	)
	scope:Hydrate(state)({ Visible = pilot })
	local name =
		Parts.label(scope, Parts.cell(scope, body, PITCH), compact, p.pilotName, T.Action, false, Text.Keep.Typed)
	scope:Hydrate(name)({ Visible = scope:Computed(function(use)
		return use(p.mode) == Mode.Passenger
	end) })
	local facts = Parts.cell(scope, body, 0)
	scope:Hydrate(facts)({
		Position = scope:Computed(function(use)
			return UDim2.fromOffset(0, if use(pilot) then PITCH else 2 * PITCH)
		end),
	})
	local h = Kit.Display.ScreenTarget / 2
	for i, word in { WORDS.Speed, WORDS.Height } do
		Parts.label(scope, Parts.cell(scope, facts, 0, i, 2, h), compact, word, T.Meta)
		Parts.label(scope, Parts.cell(scope, facts, h, i, 2, h), compact, if i == 1 then p.speed else p.height, T.Value)
	end
	Parts.label(scope, Parts.cell(scope, facts, PITCH), compact, p.clearance, T.Meta)
	controls(scope, slot, p, touch, pilot)
	scope:Observer(rows):onBind(function()
		slot.open(Fusion.peek(rows) > 0)
		Host.invalidate()
	end)
	return slot
end
return table.freeze(PilotTravel)
