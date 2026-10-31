-- A dev-only demo of the screen text roles (Kit.Display's Text<Role>, through ReplicatedStorage.DalbitPlayer.HudText)
-- side by side, for the after captures. Not part of the place: nothing maps docs/ into Studio, and nothing runs it.
-- Run it in Play (Studio's execute_luau, server or client): it waits for ReplicatedStorage.DalbitDisplay, which the
-- server publishes at start, builds a ScreenGui HudRolesDemo in the local player's PlayerGui (or every player's, run
-- on the server), and destroys it after HOLD seconds, so a forgotten run leaves nothing.
-- On one black-glass panel (Kit.Display's spacing system, at scale 1): a row per role (PRIMARY, SECONDARY, DISABLED)
-- as a label at LabelTextSize and a pill at ChipTextSize, the pill lit (RingLit) for Primary and at rest (Ring) for
-- the others; then INVERTED on an InvertField pill; then a heading row as the panels draw it (CROWD, Primary, with
-- EVENT on its right, Secondary).
local HOLD = 20 -- seconds on screen: time for a capture

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local look = ReplicatedStorage:WaitForChild("DalbitDisplay")
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText"))
local function kit(name: string): any
	return look:GetAttribute(name)
end
local pad, gap = kit("PanelPadding"), kit("RowGap")
-- a demo pill: wide enough for SECONDARY at ChipTextSize
local chipH, labelH, chipW = kit("ChipHeight"), kit("LabelHeight"), 40 * kit("Unit")

local function ring(parent: Instance, color: Color3, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color, s.Transparency, s.Thickness = color, transparency, kit("RingWidth")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function build(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "HudRolesDemo"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = look:WaitForChild("Loading"):GetAttribute("DisplayOrder") -- the loading screen's: over every HUD
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.AutomaticSize = Enum.AutomaticSize.XY
	panel.BackgroundColor3, panel.BackgroundTransparency = kit("Glass"), kit("GlassTransparency")
	corner(panel, UDim.new(0, kit("CornerRadius")))
	ring(panel, kit("GlassEdge"), kit("GlassEdgeTransparency"))
	panel.Parent = gui
	local p = Instance.new("UIPadding")
	p.PaddingTop, p.PaddingBottom = UDim.new(0, pad), UDim.new(0, pad)
	p.PaddingLeft, p.PaddingRight = UDim.new(0, pad), UDim.new(0, pad)
	p.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, gap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local order = 0
	local function row(): Frame
		order += 1
		local r = Instance.new("Frame")
		r.BackgroundTransparency = 1
		r.Size = UDim2.fromOffset(2 * chipW + gap, chipH)
		r.LayoutOrder = order
		r.Parent = panel
		return r
	end
	local function pill(parent: Instance, text: string, role: string, x: number, lit: boolean, field: Color3?)
		local b = HudText.new("TextButton", parent, { text = text, role = role })
		b.Position, b.Size = UDim2.fromOffset(x, 0), UDim2.fromOffset(chipW, chipH)
		b.BackgroundColor3 = field or kit("Button")
		b.BackgroundTransparency = if field then 0 else kit("ButtonTransparency")
		corner(b, UDim.new(0.5, 0))
		ring(b, if lit then kit("RingLit") else kit("Ring"), if lit then 0 else kit("RingTransparency"))
	end

	for _, role in { "Primary", "Secondary", "Disabled" } do
		local r = row()
		local l = HudText.new("TextLabel", r, { text = role, size = "Label", role = role })
		l.Size = UDim2.fromOffset(chipW, chipH)
		l.TextXAlignment = Enum.TextXAlignment.Left
		pill(r, role, role, chipW + gap, role == "Primary")
	end
	pill(row(), "Inverted", "Inverted", chipW + gap, false, kit("InvertField"))
	local heading = row()
	heading.Size = UDim2.fromOffset(2 * chipW + gap, labelH)
	local left = HudText.new("TextLabel", heading, { text = "Crowd", size = "Label" })
	left.Size = UDim2.fromScale(1, 1)
	left.TextXAlignment = Enum.TextXAlignment.Left
	local right = HudText.new("TextLabel", heading, { text = "Event", size = "Label", role = "Secondary" })
	right.Size = UDim2.fromScale(1, 1)
	right.TextXAlignment = Enum.TextXAlignment.Right
	gui.Parent = playerGui
	task.delay(HOLD, function()
		gui:Destroy()
	end)
end

local targets = if Players.LocalPlayer then { Players.LocalPlayer } else Players:GetPlayers()
for _, player in targets do
	build(player:WaitForChild("PlayerGui"))
end
