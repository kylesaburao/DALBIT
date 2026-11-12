--!strict
-- The house Toggle control (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 3 "Toggle"), a
-- Fusion component: on or off (REDUCE MOTION, a staff switch), a thin row over HudInputs.switch. The row is ButtonHeight
-- tall and its parent's width, all of it the hit area; its label is on the Heading tier (HudType) at the left, the
-- switch (SwitchWidth x SwitchHeight) at the right. Its gamepad focus ring is the Led ring round the row
-- (HudChips.focus).
-- API (HudProps.ToggleApi):
--   HudToggle.Toggle(scope, { spec: UsedAs<HudTypes.ToggleSpec> }) -> TextButton   the switch shows spec.on and the
--       label spec.label, following the spec state (the caller owns `on`); a press anywhere on the row (or on the
--       switch) flips the switch at once and calls spec.onChange with the new value. Cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudToggle. Mirror of studio/player/client/HudToggle.luau in the
-- project folder.
local Fusion = require("../Packages/Fusion")
local HudChips = require("./HudChips")
local HudInputs = require("./HudInputs")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")

local peek, Children, OnEvent = Fusion.peek, Fusion.Children, Fusion.OnEvent
local N = HudLook.Name
local CLEAR = 1 -- a fully clear face (Roblox's transparency scale)
local EVENT = table.freeze({ Activated = "Activated" })

local function Toggle(scope: HudProps.Scope, props: HudProps.ToggleProps): TextButton
	local first: HudTypes.ToggleSpec = peek(props.spec)
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, root)
	HudLook.corner(root)
	HudChips.focus(root)
	local label = HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			local spec: HudTypes.ToggleSpec = use(props.spec)
			return { tier = HudNames.Tier.Heading, text = spec.label }
		end),
	})
	scope:Hydrate(label)({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -(HudLook.number(N.SwitchWidth) + HudLook.number(N.RowGap)), 0, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local function flip(on: boolean)
		local spec: HudTypes.ToggleSpec = peek(props.spec)
		spec.onChange(on)
	end
	local switch = HudInputs.switch(nil, { on = first.on, onChange = flip })
	scope:Hydrate(switch.root)({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Selectable = false, -- the row is the one gamepad stop
	})
	scope:Observer(props.spec):onChange(function()
		local spec: HudTypes.ToggleSpec = peek(props.spec)
		HudInputs.setOn(switch, spec.on)
	end)
	local kids: { Fusion.Child } = { label, switch.root }
	scope:Hydrate(root)({
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.ButtonHeight)),
		[Children] = kids,
		[OnEvent(EVENT.Activated)] = function()
			local on = not switch.on
			HudInputs.setOn(switch, on)
			flip(on)
		end,
	})
	return root
end

local HudToggle: HudProps.ToggleApi = table.freeze({ Toggle = Toggle })

return HudToggle
