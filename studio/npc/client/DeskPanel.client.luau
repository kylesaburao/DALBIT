-- The DESK panel (brief 29; 6c-design decision 33): the host desk tablet's list of the private rooms, on each client, in
-- the house UI kit (Kit.Display; every text through HudText). The server's ("desk"), sent when a player who is not the
-- player host presses the desk tablet's DESK prompt (HostDesk), opens it, and again closes it; it also closes when the
-- player walks off past the prompt's reach (PromptDistance + PromptReach from the desk point) and when another edge panel
-- opens (EdgeSlot.panel under Kit.Party.EdgeSelf: one panel at a time, so it has no close button). It stands where the
-- MENU panel does: centred on the right, clear of the column of edge discs (SettingsRules.panel).
-- One glass plate (the Panel plate role), PanelPadding inside: the title PRIVATE ROOMS, then a row per room
-- (Kit.Party.Rooms): its name, FREE or BOOKED (Secondary; Primary on the local player's own booking), and a chip:
-- BOOK on a free room (Disabled while the player has a booking: one per player), RELEASE (lit) on their own, none on
-- another player's. BOOK sends ("book", id), RELEASE ("release"); the rows follow the server's Configuration
-- ReplicatedStorage.DalbitFood.<Kit.Party.RoomsConfig> (<id>: the booker's name, <id>By: their UserId).
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.DeskPanel. Mirror of studio/npc/client/DeskPanel.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local HudText = require(playerFolder:WaitForChild("HudText"))
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))
local EdgeSlot = require(playerFolder:WaitForChild("EdgeSlot"))
local food = ReplicatedStorage:WaitForChild("DalbitFood")

local P, D = Kit.Party, Kit.Display
local remote = food:WaitForChild(Kit.Food.Eat.RemotesName):WaitForChild(P.Remote) :: RemoteEvent
local rooms = food:WaitForChild(P.RoomsConfig) :: Configuration

-- ---------------------------------------------------------------- the GUI pieces
local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end
local function pad(inst: Instance, x: number, y: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom =
		UDim.new(0, x), UDim.new(0, x), UDim.new(0, y), UDim.new(0, y)
	p.Parent = inst
end
local function frame(parent: Instance, name: string, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end
local function units(px: number): number
	return math.ceil(px / D.Unit) * D.Unit
end
local function chipWidth(...: string): number
	local w = 0
	for _, text in { ... } do
		w = math.max(w, HudText.width(text, "Chip"))
	end
	return units(w + 2 * D.ChipPaddingX)
end

-- ---------------------------------------------------------------- the panel
-- the columns: the room's name, its state, its chip, RowGap apart
local nameW = 0
for _, room in P.Rooms do
	nameW = math.max(nameW, HudText.width(room.name, "Chip"))
end
nameW = units(nameW)
local stateW = units(math.max(HudText.width(P.FreeText, "Label"), HudText.width(P.BookedText, "Label")))
local chipW = chipWidth(P.BookText, P.ReleaseText)
local innerW = math.max(units(HudText.width(P.DeskTitle, "Label")), nameW + stateW + chipW + 2 * D.RowGap)
-- the panel's height: PanelPadding over and under its content, the title row (LabelHeight), SectionGap, and the rows
-- (each ChipHeight, RowGap between)
local listH = #P.Rooms * D.ChipHeight + (#P.Rooms - 1) * D.RowGap
local contentH = 2 * D.PanelPadding + D.LabelHeight + D.SectionGap + listH

local gui = Instance.new("ScreenGui")
gui.Name = "DalbitDesk"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge panels' GUIs
gui.DisplayOrder = Kit.Food.Place.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(innerW + 2 * D.PanelPadding, contentH)
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, D.CornerRadius))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel
pad(panel, D.PanelPadding, D.PanelPadding)
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, D.SectionGap)
layout.Parent = panel

local title = HudText.new("TextLabel", panel, { text = P.DeskTitle, size = "Label", role = "Primary" })
title.LayoutOrder = 1
title.Size = UDim2.fromOffset(innerW, D.LabelHeight)
title.TextXAlignment = Enum.TextXAlignment.Left
-- its words at the top of their LabelHeight row, so the title's letters stand PanelPadding under the panel's top edge as
-- the last row's chips stand PanelPadding over its bottom (the row's spare height goes below them, into the SectionGap)
title.TextYAlignment = Enum.TextYAlignment.Top

local list = frame(panel, "Rooms", UDim2.fromOffset(innerW, listH))
list.LayoutOrder = 2
local listLayout = Instance.new("UIListLayout")
listLayout.FillDirection = Enum.FillDirection.Vertical
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, D.RowGap)
listLayout.Parent = list

type Row = { id: string, state: TextLabel, chip: TextButton, ring: UIStroke }
local rows: { Row } = {}
for i, room in P.Rooms do
	local row = frame(list, room.id, UDim2.fromOffset(innerW, D.ChipHeight))
	row.LayoutOrder = i
	local name = HudText.new("TextLabel", row, { text = room.name, size = "Chip", role = "Primary" })
	name.Size = UDim2.fromOffset(nameW, D.ChipHeight)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local state = HudText.new("TextLabel", row, { text = P.FreeText, size = "Label", role = "Secondary" })
	state.Position = UDim2.fromOffset(nameW + D.RowGap, 0)
	state.Size = UDim2.fromOffset(stateW, D.ChipHeight)
	state.TextXAlignment = Enum.TextXAlignment.Left
	local button = HudText.new("TextButton", row, { text = P.BookText, role = "Secondary" })
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, 0, 0, 0)
	button.Size = UDim2.fromOffset(chipW, D.ChipHeight)
	button.BackgroundColor3 = D.Button
	button.BackgroundTransparency = D.ButtonTransparency
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	corner(button, UDim.new(0.5, 0))
	pad(button, D.ChipPaddingX, 0)
	local ring = HudText.ring(button, "Rest")
	local id = room.id
	button.Activated:Connect(function()
		local by = rooms:GetAttribute(string.format(P.ByAttribute, id))
		if by == player.UserId then
			remote:FireServer("release")
		elseif by == 0 or by == nil then
			remote:FireServer("book", id)
		end
	end)
	table.insert(rows, { id = id, state = state, chip = button, ring = ring })
end

-- the rows as the Configuration stands
local function render()
	local mine = false
	for _, r in rows do
		if rooms:GetAttribute(string.format(P.ByAttribute, r.id)) == player.UserId then
			mine = true
		end
	end
	for _, r in rows do
		local by = rooms:GetAttribute(string.format(P.ByAttribute, r.id))
		local own, free = by == player.UserId, by == 0 or by == nil
		HudText.text(r.state, if free then P.FreeText else P.BookedText)
		HudText.role(r.state, if own then "Primary" else "Secondary")
		r.chip.Visible = free or own
		HudText.text(r.chip, if own then P.ReleaseText else P.BookText)
		local role = if own then "Lit" elseif mine then "Disabled" else "Rest"
		HudText.ringRole(r.ring, role)
		HudText.role(r.chip, if role == "Lit" then "Primary" elseif role == "Disabled" then "Disabled" else "Secondary")
		r.chip.Active = role ~= "Disabled"
	end
end
rooms.AttributeChanged:Connect(function()
	if panel.Visible then
		render()
	end
end)
gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the layout
local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else D.ReferenceHeight, D)
	local right, top, h = SettingsRules.panel(screen.X - D.ScreenMargin * s, screen.Y / 2, D.ButtonSize * s,
		contentH * s, screen.Y, s, D)
	panel.Position = UDim2.fromOffset(right, top)
	panel.Size = UDim2.fromOffset(innerW + 2 * D.PanelPadding, h / s)
	scale.Scale = s
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- open and close
local edge = EdgeSlot.panel(player, D.EdgeOpenAttribute, D.EdgePresence, P.EdgeSelf, function(on: boolean)
	panel.Visible = on
	if on then
		render()
	end
end)

-- the desk point (HostDesk's tagged Attachment): the panel closes once the player is past the prompt's reach of it
local function deskAt(): Vector3?
	for _, at in CollectionService:GetTagged(P.DeskTag) do
		if at:IsA("Attachment") and at:IsDescendantOf(workspace) then
			return at.WorldPosition
		end
	end
	return nil
end
task.spawn(function()
	while true do
		if edge.isOpen() then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local at = deskAt()
			if not (root and at) or (root.Position - at).Magnitude > P.PromptDistance + P.PromptReach then
				edge.close()
			end
		end
		task.wait(P.Tick)
	end
end)

remote.OnClientEvent:Connect(function(action: any)
	if action == "desk" then
		edge.toggle()
	end
end)
