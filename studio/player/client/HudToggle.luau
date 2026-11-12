--!strict
-- The house Toggle control (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 3 "Toggle"): on or off
-- (REDUCE MOTION, a staff switch), a thin row over HudInputs.switch. The row is ButtonHeight tall and its parent's width,
-- all of it the hit area; its label is on the Heading tier (HudType) at the left, the switch (SwitchWidth x
-- SwitchHeight) at the right. Its gamepad focus ring is the Led ring round the row (HudChips.focus).
-- API (HudTypes.ToggleApi):
--   HudToggle.new(parent, spec: HudTypes.ToggleSpec) -> Toggle   a press anywhere on the row (or on the switch) flips it
--       and calls spec.onChange(on); you set the root's Position and LayoutOrder
--   HudToggle.set(toggle, on)        a value set by code: the switch moves, onChange doesn't fire
-- Its connections end when its root is destroyed.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudToggle. Mirror of studio/player/client/HudToggle.luau in the
-- project folder.
local HudChips = require("./HudChips")
local HudInputs = require("./HudInputs")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Scope = require("../DalbitShared/Scope")

local N = HudLook.Name
local CLEAR = 1 -- a fully clear face (Roblox's transparency scale)

export type Toggle = { root: TextButton, label: TextLabel, switch: HudInputs.Switch, scope: Scope.Scope }

local function new(parent: Instance, spec: HudTypes.ToggleSpec): Toggle
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	root.Size = UDim2.new(1, 0, 0, HudLook.number(N.ButtonHeight))
	HudLook.corner(root)
	HudChips.focus(root)
	local label = HudType.text(root, { tier = HudNames.Tier.Heading, text = spec.label })
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.fromScale(0, 0.5)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Size = UDim2.new(1, -(HudLook.number(N.SwitchWidth) + HudLook.number(N.RowGap)), 0, 0)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	local switch = HudInputs.switch(root, { on = spec.on, onChange = spec.onChange })
	switch.root.AnchorPoint = Vector2.new(1, 0.5)
	switch.root.Position = UDim2.fromScale(1, 0.5)
	switch.root.Selectable = false -- the row is the one gamepad stop
	local toggle: Toggle = { root = root, label = label, switch = switch, scope = Scope.new() }
	toggle.scope:add(root.Activated:Connect(function()
		local on = not switch.on
		HudInputs.setOn(switch, on)
		spec.onChange(on)
	end))
	root.Destroying:Once(function()
		toggle.scope:clean()
	end)
	root.Parent = parent
	return toggle
end

local function set(toggle: Toggle, on: boolean)
	HudInputs.setOn(toggle.switch, on)
end

local HudToggle: HudTypes.ToggleApi<Toggle> = table.freeze({ new = new, set = set })

return HudToggle
