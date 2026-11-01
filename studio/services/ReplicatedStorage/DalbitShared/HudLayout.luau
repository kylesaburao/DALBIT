--!strict
-- HudLayout: the house HUD's layout pieces every screen UI client builds by hand (docs/ops/rules.md "Screen UI"; README
-- section 15, "House UI kit"): a panel's rounded corners and inner padding, the HUD scale, and a Configuration's
-- attributes read as a table. Every value is Kit.Display's, passed in as a Display record (Kit.Display itself from the
-- DalbitShared Kit link, or HudLayout.attributes over ReplicatedStorage.DalbitDisplay), so nothing here names a number.
-- Text, rings and glass plates are HudText's (ReplicatedStorage.DalbitPlayer.HudText); this module doesn't require it,
-- so a panel's caller sets its plate with HudText.plate(frame, "Panel") beside HudLayout.panel.
--
-- Pure (offline tested):
--   HudLayout.scale(viewH, d) -> number   the HUD's UIScale for a viewport viewH px tall: viewH over d.ReferenceHeight,
--       within d.MinScale..d.MaxScale (the house HUDs' one scale); a nil viewH (no camera yet) counts as
--       d.ReferenceHeight
--   HudLayout.proxy(read) -> { [string]: any }   a table whose t[name] is read(name) at each index: values read by name
--       (a Configuration's attributes, which change while the client runs)
-- Runtime glue (Roblox API; checked in Play by the clients that switch to it):
--   HudLayout.attributes(inst) -> { [string]: any }   HudLayout.proxy over inst:GetAttribute; over
--       ReplicatedStorage.DalbitDisplay it is cast to the record it stands for (`:: HudLayout.Display`)
--   HudLayout.corner(inst, radius) -> UICorner        a UICorner of radius (a UDim: half the scale is fully round)
--   HudLayout.pad(inst, x, y) -> UIPadding           x px left and right, y px top and bottom
--   HudLayout.panel(frame, d)                         a panel's corners (d.CornerRadius) and padding (d.PanelPadding
--       on every side)
-- Types: Display (the Kit.Display values read here).
-- Shared: every screen UI client (the party HUD, the host desk, the place card, the menu, the MOON panel, the dance HUD,
-- the sky panel, the lift HUD). Owner: b6. Offline test: tests/hudlayout.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.HudLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau.
local HudLayout = {}

export type Display = {
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	CornerRadius: number,
	PanelPadding: number,
}

function HudLayout.scale(viewH: number?, d: Display): number
	local h = if viewH ~= nil then viewH else d.ReferenceHeight
	return math.clamp(h / d.ReferenceHeight, d.MinScale, d.MaxScale)
end

type Reader = { __index: (values: { [string]: any }, name: string) -> any }

-- gives `values` its reader. A function of its own, because the checker retypes a local that setmetatable is called
-- on to the metatable's shape, which no longer matches the { [string]: any } the proxy hands out
local function attach(values: { [string]: any }, reader: Reader)
	setmetatable(values, reader)
end

function HudLayout.proxy(read: (name: string) -> any): { [string]: any }
	local values: { [string]: any } = {}
	attach(values, {
		__index = function(_, name: string): any
			return read(name)
		end,
	})
	return values
end

function HudLayout.attributes(inst: Instance): { [string]: any }
	return HudLayout.proxy(function(name: string): any
		return inst:GetAttribute(name)
	end)
end

function HudLayout.corner(inst: Instance, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
	return c
end

function HudLayout.pad(inst: Instance, x: number, y: number): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, x)
	p.PaddingRight = UDim.new(0, x)
	p.PaddingTop = UDim.new(0, y)
	p.PaddingBottom = UDim.new(0, y)
	p.Parent = inst
	return p
end

function HudLayout.panel(frame: GuiObject, d: Display)
	HudLayout.corner(frame, UDim.new(0, d.CornerRadius))
	HudLayout.pad(frame, d.PanelPadding, d.PanelPadding)
end

return table.freeze(HudLayout)
