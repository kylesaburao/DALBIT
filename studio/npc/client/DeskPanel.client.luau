--!strict
-- The DESK panel (brief 29; 6c-design decision 33): the host desk tablet's list of the private rooms, on each client,
-- drawn to the HUD spec's host desk panel (docs/ui-spec/moonlight-hud/docs/panels/13-party-and-desk.md) with the shared
-- HUD components (HudChips, HudIcons, HudLines; docs/detail-notes/36/hud-components.md). The server's Verbs.Desk, sent when a player who is not the player host presses the desk tablet's DESK
-- prompt (HostDesk), opens it, and again closes it; it also closes when the player walks off: as it opens, where the
-- player is already past the prompt's reach (PromptDistance + PromptReach from the nearest desk point, or no body or
-- desk), and while it is open, when the DESK prompt (Kit.Party.DeskPrompt, in that desk point) hides on this client,
-- past its MaxActivationDistance (PromptDistance) or with every prompt off (photo mode); and when another edge panel
-- opens (EdgeSlot.panel under Kit.Party.EdgeSelf: one panel at a time, so it has no close button). It stands where the
-- MENU panel does: centred on the right, clear of the column of edge discs (SettingsRules.panel). While it shows, its
-- plate's box is published for the HUD that keeps clear of it (EdgeBox.publish under EdgeBox.name(Kit.Display.
-- EdgeBoxAttribute, Kit.Party.EdgeSelf): the tools' hotbar); the plate shows inside EdgeSlot.panel's apply callback,
-- which also holds the free mouse while it shows (HudModal.shared, under Kit.Party.EdgeSelf), so first person can
-- click it.
-- One glass plate PanelWidth wide (the Panel plate role), PanelPadding inside: the title PRIVATE ROOMS, HudLines' rule,
-- then a row per room (Kit.Party.Rooms) RoomRowHeight tall: HudIcons' door glyph (IconSize.M), the room's name over its
-- status, and a HudChips RowAction at the right, as DeskRows says: FREE with BOOK (unavailable while the player has a booking: one per player), BOOKED |
-- YOU with RELEASE lit (the glyph and status at full strength), or BOOKED with BOOK unavailable. An unavailable BOOK
-- (DeskRows' faint) has its text and ring at Kit.Party.BookUnavailableTransparency, written on the chip's label and
-- ring after HudChips.state draws the Unavailable look (each render redraws the state first). BOOK sends
-- (Verbs.Book, id), RELEASE Verbs.Release; the rows follow the server's Configuration
-- ReplicatedStorage.DalbitFood.<Kit.Party.RoomsConfig> (<id>: the booker's name, <id>By: their UserId).
-- Lifetimes: every connection is in `session`, ended when the panel's GUI goes; the open panel's watch on the DESK prompt
-- in `openScope`, ended when it closes; a row action's press connection is on its own button and goes with the GUI.
-- Values: Kit.Party, Kit.Display. Names: PartyNames, HudNames, HudIcons.Name.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.DeskPanel. Mirror of studio/npc/client/DeskPanel.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the shared modules, required by path below, are in the place's first snapshot
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local HudLayout = require(ReplicatedStorage.DalbitShared.HudLayout)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)
local HudViewport = require(ReplicatedStorage.DalbitPlayer.HudViewport)
local SettingsRules = require(ReplicatedStorage.DalbitPlayer.SettingsRules)
local EdgeSlot = require(ReplicatedStorage.DalbitPlayer.EdgeSlot)
local EdgeBox = require(ReplicatedStorage.DalbitPlayer.EdgeBox)
local HudNames = require(ReplicatedStorage.DalbitPlayer.HudNames)
local HudChips = require(ReplicatedStorage.DalbitPlayer.HudChips)
local HudIcons = require(ReplicatedStorage.DalbitPlayer.HudIcons)
local HudLines = require(ReplicatedStorage.DalbitPlayer.HudLines)
local HudModal = require(ReplicatedStorage.DalbitPlayer.HudModal)
local DeskRows = require("./DeskRows")
local PartyNames = require("./PartyNames")
local PartyLayout = require("./PartyLayout")

local player = Players.LocalPlayer
local P, D = Kit.Party, Kit.Display
local V, INST, KIND, ICON, SIZE = P.Verbs, PartyNames.Inst, HudNames.ChipKind, HudIcons.Name, HudNames.IconSize
local CLASS = PartyNames.Class
local food = ReplicatedStorage.DalbitFood
local remote = food:WaitForChild(Kit.Food.Eat.RemotesName):WaitForChild(P.Remote) :: RemoteEvent
local rooms = food:WaitForChild(P.RoomsConfig) :: Configuration
local playerGui = player:WaitForChild(INST.PlayerGui)

local session = Scope.new()

-- the words for DeskRows' statuses and actions
local STATUS_TEXT: { [string]: string } = {
	[DeskRows.Status.Free] = P.FreeText,
	[DeskRows.Status.Booked] = P.BookedText,
	[DeskRows.Status.BookedYou] = P.BookedYouText,
}
local ACTION_TEXT: { [string]: string } = {
	[DeskRows.Action.Book] = P.BookText,
	[DeskRows.Action.Release] = P.ReleaseText,
}

-- ---------------------------------------------------------------- the panel
-- the content: PanelWidth less the edge line and padding; the title (LabelHeight), the rule and the rows, SectionGap
-- apart; each row RoomRowHeight, RowGap between; in a row the name (a chip text's line) over the status (a heading's),
-- Unit apart
local innerW = PartyLayout.inner(P.PanelWidth, D.RingWidth, D.PanelPadding)
local nameH = D.ChipTextSize + D.Unit
local listH = PartyLayout.stack(table.create(#P.Rooms, P.RoomRowHeight), D.RowGap)
local contentH =
	PartyLayout.frame(PartyLayout.stack({ D.LabelHeight, D.Hairline, listH }, D.SectionGap), D.PanelPadding)
local glyphW = D.IconMedium
local textX = glyphW + D.RowGap
local textW = innerW - textX - D.RowActionWidth - D.SectionGap

local gui = Instance.new("ScreenGui")
gui.Name = INST.Desk
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge panels' GUIs
gui.DisplayOrder = Kit.Food.Place.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local panel = Instance.new("Frame")
panel.Name = INST.Panel
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(PartyLayout.frame(innerW, D.PanelPadding), contentH)
panel.Visible = false
HudText.plate(panel, HudText.PlateRole.Panel)
HudLayout.panel(panel, D)
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, D.SectionGap)
layout.Parent = panel

local title: TextLabel = HudText.new("TextLabel", panel, { text = P.DeskTitle, size = HudText.Size.Label })
title.LayoutOrder = 1
title.Size = UDim2.fromOffset(innerW, D.LabelHeight)
title.TextXAlignment = Enum.TextXAlignment.Left
HudLines.rule(panel).LayoutOrder = 2

local list = Instance.new("Frame")
list.Name = INST.Rooms
list.BackgroundTransparency = 1
list.Size = UDim2.fromOffset(innerW, listH)
list.LayoutOrder = 3
list.Parent = panel
local listLayout = Instance.new("UIListLayout")
listLayout.FillDirection = Enum.FillDirection.Vertical
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, D.RowGap)
listLayout.Parent = list

-- the rooms' bookers as the Configuration stands, and whether the player is one of them
local function byOf(id: string): unknown
	return rooms:GetAttribute(string.format(P.ByAttribute, id))
end
local function holding(): boolean
	local bys: { unknown } = {}
	for _, room in P.Rooms do
		table.insert(bys, byOf(room.id))
	end
	return DeskRows.holds(bys, player.UserId)
end

type Row = { id: string, glyph: Frame, status: TextLabel, chip: HudChips.Chip }
local rows: { Row } = {}

-- a press on a row's action: what DeskRows says the room's row sends now
local function press(id: string)
	local send = DeskRows.row(byOf(id), player.UserId, holding()).send
	if send == DeskRows.Action.Book then
		remote:FireServer(V.Book, id)
	elseif send == DeskRows.Action.Release then
		remote:FireServer(V.Release)
	end
end

local function makeRow(i: number, id: string, name: string)
	local row = Instance.new("Frame")
	row.Name = id
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(innerW, P.RoomRowHeight)
	row.LayoutOrder = i
	row.Parent = list
	local glyph = HudIcons.new(row, ICON.door, { size = SIZE.M, role = HudText.Role.Secondary })
	glyph.AnchorPoint = Vector2.new(0, 0.5)
	glyph.Position = UDim2.fromScale(0, 0.5)
	local top = (P.RoomRowHeight - nameH - D.Unit - D.LabelHeight) / 2
	local label: TextLabel = HudText.new("TextLabel", row, { text = name, size = HudText.Size.Chip })
	label.Position = UDim2.fromOffset(textX, top)
	label.Size = UDim2.fromOffset(textW, nameH)
	label.TextXAlignment = Enum.TextXAlignment.Left
	local status: TextLabel =
		HudText.new("TextLabel", row, { text = P.FreeText, size = HudText.Size.Label, role = HudText.Role.Secondary })
	status.Position = UDim2.fromOffset(textX, top + nameH + D.Unit)
	status.Size = UDim2.fromOffset(textW, D.LabelHeight)
	status.TextXAlignment = Enum.TextXAlignment.Left
	local chip = HudChips.chip(row, {
		text = P.BookText,
		kind = KIND.RowAction,
		onActivated = function()
			press(id)
		end,
	})
	chip.root.AnchorPoint = Vector2.new(1, 0.5)
	chip.root.Position = UDim2.fromScale(1, 0.5)
	table.insert(rows, { id = id, glyph = glyph, status = status, chip = chip })
end
for i, room in P.Rooms do
	makeRow(i, room.id, room.name)
end

-- the rows as the Configuration stands
local function render()
	local mine = holding()
	for _, r in rows do
		local look = DeskRows.row(byOf(r.id), player.UserId, mine)
		local role = if look.strong then HudText.Role.Primary else HudText.Role.Secondary
		HudText.text(r.status, STATUS_TEXT[look.status])
		HudText.role(r.status, role)
		HudIcons.tint(r.glyph, role)
		HudChips.text(r.chip, ACTION_TEXT[look.action])
		HudChips.state(r.chip, look.state)
		if look.faint then
			r.chip.label.TextTransparency = P.BookUnavailableTransparency
			r.chip.ring.Transparency = P.BookUnavailableTransparency
		end
	end
end
session:add(rooms.AttributeChanged:Connect(function()
	if panel.Visible then
		render()
	end
end))
gui.Parent = playerGui

-- ---------------------------------------------------------------- the layout
local function place()
	local camera = workspace.CurrentCamera
	local screen = HudViewport.area(gui)
	local s = HudLayout.scale(if camera ~= nil then camera.ViewportSize.Y else nil, D)
	local right, top, h =
		SettingsRules.panel(screen.X - D.ScreenMargin * s, screen.Y / 2, D.ButtonSize * s, contentH * s, screen.Y, s, D)
	panel.Position = UDim2.fromOffset(right, top)
	panel.Size = UDim2.fromOffset(PartyLayout.frame(innerW, D.PanelPadding), h / s)
	scale.Scale = s
	-- on a phone the open panel takes the rail's room: its cover leaves its own disc alone in the edge column
	-- (EdgeSlot.cover; the house rule of every open edge panel)
	local phone = EdgeSlot.phone(screen.X, screen.Y, D.PhoneShortSide)
	EdgeSlot.cover(player, D.EdgeCoverAttribute, P.EdgeSelf, panel.Visible and phone)
end
session:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
local cameraScope = Scope.new()
session:add(cameraScope)
local function watchCamera()
	cameraScope:clean()
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		cameraScope:add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(place))
	end
	place()
end
session:add(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))
for _, connection in HudViewport.watch(place) do
	session:add(connection)
end
watchCamera()

-- ---------------------------------------------------------------- open and close
-- the desk point nearest the player (HostDesks' tagged Attachments, one per desk; with no body, the first)
local function deskPoint(): Attachment?
	local character = player.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	local best: Attachment?, bestDistance = nil, math.huge
	for _, at in CollectionService:GetTagged(P.DeskTag) do
		if at:IsA(CLASS.Attachment) and at:IsDescendantOf(workspace) then
			local point = at :: Attachment
			local distance = if root ~= nil then (root.Position - point.WorldPosition).Magnitude else 0
			if distance < bestDistance then
				best, bestDistance = point, distance
			end
		end
	end
	return best
end
-- whether the player is past the prompt's reach of the desk point (or has no body, or there is no desk)
local function walkedOff(at: Attachment?): boolean
	local character = player.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	return root == nil or at == nil or (root.Position - at.WorldPosition).Magnitude > P.PromptDistance + P.PromptReach
end

-- the open panel's watch on the walk away: the DESK prompt hiding closes it (ended when the panel closes)
local openScope = Scope.new()
session:add(openScope)
local edge: EdgeSlot.Panel
local function watchWalk()
	openScope:clean()
	local at = deskPoint()
	if at == nil then
		warn("DeskPanel: no desk point in the Workspace; the panel closes")
	end
	if walkedOff(at) then
		task.defer(edge.close)
		return
	end
	local found = if at ~= nil then at:FindFirstChild(P.DeskPrompt) else nil
	if found == nil or not found:IsA(CLASS.ProximityPrompt) then
		warn("DeskPanel: the desk point has no DESK prompt; the panel closes only by DESK or another edge panel")
		return
	end
	local prompt = found :: ProximityPrompt
	openScope:add(prompt.PromptHidden:Connect(function()
		edge.close()
	end))
end
edge = EdgeSlot.panel(player, D.EdgeOpenAttribute, D.EdgePresence, P.EdgeSelf, function(on: boolean)
	panel.Visible = on
	HudModal.shared().hold(P.EdgeSelf, on)
	place() -- sets or clears the panel's cover
	if on then
		render()
		watchWalk()
	else
		openScope:clean()
	end
end)
for _, connection in edge.connections do
	session:add(connection)
end
-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
for _, connection in EdgeBox.publish(player, panel, EdgeBox.name(D.EdgeBoxAttribute, P.EdgeSelf)) do
	session:add(connection)
end

session:add(remote.OnClientEvent:Connect(function(verb: unknown)
	if verb == V.Desk then
		edge.toggle()
	end
end))
session:add(function()
	HudModal.shared().hold(P.EdgeSelf, false)
	EdgeSlot.cover(player, D.EdgeCoverAttribute, P.EdgeSelf, false)
end)
session:add(gui.Destroying:Connect(function()
	session:clean()
end))
