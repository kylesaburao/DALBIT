-- Party seating and JOIN MY TABLE on each client (brief 29; 6c-design decision 32; HostDesk's header), in the house
-- UI kit (Kit.Display, every text through HudText) and PlaceClient's look for world labels and its switch card's:
--   TABLE FOR N: while the server offers the local player a table (the Player attribute Kit.Party.OfferAttribute, the
--     group's size), a ProximityPrompt made on this client alone in the host desk's point (the Attachment tagged
--     DeskTag) reads TABLE FOR N on its own key (TableKey, TableGamepad; AlwaysShow, beside the desk's DESK prompt);
--     a press sends ("table"). It is disabled while there is no offer;
--   the marker: the server's ("lead", key, point, words) puts a label (YOUR TABLE, or YOUR SEAT for an invitee) over
--     the held table at point, PlaceClient's black glass in a brass hairline, MarkerWidth by MarkerHeight studs; it
--     goes on ("lead") with nothing, or once the player's place is at that table (their Dine folder's Key);
--   the JOIN picker (PartyClient.openJoin, the MENU panel's JOIN chip): a card at the bottom centre (the switch card's
--     place) titled INVITE TO YOUR TABLE, a chip per other player in the server (PickerRows show, the rest scroll; NO
--     ONE ELSE IS HERE when alone) and CANCEL; a name sends ("invite", userId) and closes it; openJoin again closes it;
--   the invitee's card: the server's ("invite", id, words) shows the words with JOIN (lit) and NOT NOW; JOIN sends
--     ("join", id), NOT NOW (or CardTimeout with no choice) ("decline", id). It replaces the picker and stands
--     InviteBottom up, over PlaceClient's switch card, so the two never overlap.
-- Values: Kit.Party, Kit.Food.Place (the label's and the card's look), Kit.Display.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.PartyHud. Mirror of studio/npc/client/PartyHud.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local HudText = require(playerFolder:WaitForChild("HudText"))
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))
local food = ReplicatedStorage:WaitForChild("DalbitFood")
local PartyClient = require(food:WaitForChild("PartyClient"))

local P, PL, D = Kit.Party, Kit.Food.Place, Kit.Display
local remote = food:WaitForChild(Kit.Food.Eat.RemotesName):WaitForChild(P.Remote) :: RemoteEvent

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
local function list(parent: Instance, horizontal: boolean, gap: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = parent
	return l
end
local function frame(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end
-- a chip's width for its text, whole Units
local function chipWidth(text: string): number
	return math.ceil((HudText.width(text, "Chip") + 2 * D.ChipPaddingX) / D.Unit) * D.Unit
end
local function units(px: number): number
	return math.ceil(px / D.Unit) * D.Unit
end
-- a flush pill with a thin ring, lit for the suggested choice
local function chip(parent: Instance, text: string, lit: boolean, order: number, width: number?): TextButton
	local button = HudText.new("TextButton", parent, { text = text, role = if lit then "Primary" else "Secondary" })
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(width or chipWidth(text), D.ChipHeight)
	button.BackgroundColor3 = D.Button
	button.BackgroundTransparency = D.ButtonTransparency
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.TextTruncate = Enum.TextTruncate.AtEnd
	corner(button, UDim.new(0.5, 0))
	pad(button, D.ChipPaddingX, 0)
	HudText.ring(button, if lit then "Lit" else "Rest")
	return button
end

-- ---------------------------------------------------------------- TABLE FOR N
local prompts: { [Attachment]: ProximityPrompt } = {}
local function offer(): number?
	local n = player:GetAttribute(P.OfferAttribute)
	return if type(n) == "number" then n else nil
end
local function refreshPrompts()
	local n = offer()
	for at, prompt in prompts do
		if at.Parent == nil then
			prompts[at] = nil
		else
			prompt.Enabled = n ~= nil
			if n then
				prompt.ActionText = string.format(P.TableFormat, n)
			end
		end
	end
end
local function addPrompt(at: Instance)
	if not at:IsA("Attachment") or prompts[at] then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = P.TablePrompt
	prompt.HoldDuration = Kit.Seats.HoldDuration
	prompt.MaxActivationDistance = P.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.KeyboardKeyCode = Enum.KeyCode[P.TableKey]
	prompt.GamepadKeyCode = Enum.KeyCode[P.TableGamepad]
	prompt.Triggered:Connect(function()
		if offer() then
			remote:FireServer("table")
		end
	end)
	prompt.Parent = at
	prompts[at] = prompt
	refreshPrompts()
end
CollectionService:GetInstanceAddedSignal(P.DeskTag):Connect(addPrompt)
for _, at in CollectionService:GetTagged(P.DeskTag) do
	addPrompt(at)
end
player:GetAttributeChangedSignal(P.OfferAttribute):Connect(refreshPrompts)

-- ---------------------------------------------------------------- the marker
-- a world label (PlaceClient's): a BillboardGui on a client Attachment at `at`, w by h studs, over a CanvasGroup of
-- design px (a chip's height tall) scaled to it
local marker: { key: string, board: BillboardGui, anchor: Attachment }? = nil
local function dropMarker()
	if marker then
		marker.board:Destroy()
		marker.anchor:Destroy()
		marker = nil
	end
end
local function showMarker(key: string, at: Vector3, words: string)
	dropMarker()
	local anchor = Instance.new("Attachment")
	anchor.Name = "DalbitPartyMarker"
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Name = "DalbitPartyMarker"
	board.Adornee = anchor
	board.Size = UDim2.fromScale(P.MarkerWidth, P.MarkerHeight)
	board.LightInfluence = 0
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.Parent = player:WaitForChild("PlayerGui")
	local designH = D.ChipHeight
	local designW = designH * P.MarkerWidth / P.MarkerHeight
	local canvas = Instance.new("CanvasGroup")
	canvas.Name = "Canvas"
	canvas.Size = UDim2.fromOffset(designW, designH)
	canvas.BorderSizePixel = 0
	canvas.Parent = board
	local edge = HudText.plate(canvas :: any, "Panel")
	edge.Color = PL.FrameColor
	edge.Transparency = 0
	corner(canvas, UDim.new(0, D.Unit))
	pad(canvas, D.ChipPaddingX, 0)
	local text = HudText.new("TextLabel", canvas, { text = words, size = "Chip", role = "Primary" })
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local function fit()
		scale.Scale = board.AbsoluteSize.X / designW
	end
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	marker = { key = key, board = board, anchor = anchor }
end
-- the place is at the marked table: the marker has done its work
task.spawn(function()
	while true do
		local dine = player:FindFirstChild(PL.DineFolder)
		if marker and dine and dine:GetAttribute(PL.KeyAttribute) == marker.key then
			dropMarker()
		end
		task.wait(P.Tick)
	end
end)

-- ---------------------------------------------------------------- the card (the picker and the invite)
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitPartyCard"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = PL.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 1)
card.Visible = false
HudText.plate(card, "Panel")
corner(card, UDim.new(0, D.CornerRadius))
card.Parent = gui
local cardScale = Instance.new("UIScale")
cardScale.Parent = card
pad(card, D.PanelPadding, D.PanelPadding)
list(card, false, D.SectionGap)
gui.Parent = player:WaitForChild("PlayerGui")

local bottom = PL.CardBottom -- the picker's; the invitee's card stands higher (InviteBottom), clear of the switch card
local function placeCard()
	local camera = workspace.CurrentCamera
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else D.ReferenceHeight, D)
	cardScale.Scale = s
	card.Position = UDim2.new(0.5, 0, 1, -bottom * s)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard)

local open: { kind: string, epoch: number, id: number? }? = nil
local epoch = 0
local function clearCard()
	for _, child in card:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end
local function closeCard()
	open = nil
	card.Visible = false
	clearCard()
end
-- the card's heading: one line across it
local function heading(text: string, width: number)
	local t = HudText.new("TextLabel", card, { text = text, size = "Chip", role = "Primary" })
	t.LayoutOrder = 1
	t.Size = UDim2.fromOffset(width, D.LabelHeight)
	t.TextXAlignment = Enum.TextXAlignment.Center
end
local function show(kind: string, id: number?, inner: number, contentH: number)
	bottom = if kind == "Invite" then P.InviteBottom else PL.CardBottom
	card.Size = UDim2.fromOffset(inner + 2 * D.PanelPadding, 2 * D.PanelPadding + contentH)
	placeCard()
	card.Visible = true
	epoch += 1
	open = { kind = kind, epoch = epoch, id = id }
	return open
end

-- the invitee's card: the words, JOIN and NOT NOW; NOT NOW once CardTimeout passes with no choice
local function showInvite(id: number, words: string)
	clearCard()
	local joinW, laterW = chipWidth(P.JoinText), chipWidth(P.NotNowText)
	local inner = units(math.max(HudText.width(words, "Chip"), joinW + D.RowGap + laterW))
	heading(words, inner)
	local row = frame(card, "Buttons")
	row.LayoutOrder = 2
	row.Size = UDim2.fromOffset(inner, D.ChipHeight)
	list(row, true, D.RowGap)
	local join = chip(row, P.JoinText, true, 1)
	local later = chip(row, P.NotNowText, false, 2)
	local mine = show("Invite", id, inner, D.LabelHeight + D.SectionGap + D.ChipHeight)
	local function answer(action: string)
		if open == mine then
			closeCard()
			remote:FireServer(action, id)
		end
	end
	join.Activated:Connect(function()
		answer("join")
	end)
	later.Activated:Connect(function()
		answer("decline")
	end)
	task.delay(P.CardTimeout, function()
		answer("decline")
	end)
end

-- the JOIN picker: a chip per other player in the server, and CANCEL
local function showPicker()
	clearCard()
	local others = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(others, p)
		end
	end
	table.sort(others, function(a, b)
		return string.upper(a.DisplayName) < string.upper(b.DisplayName)
	end)
	local inner = math.max(HudText.width(P.JoinTitle, "Chip"), chipWidth(P.CancelText),
		HudText.width(P.NoPlayersText, "Chip"))
	for _, p in others do
		inner = math.max(inner, chipWidth(p.DisplayName))
	end
	inner = units(inner)
	heading(P.JoinTitle, inner)
	local rows = math.min(#others, P.PickerRows)
	local bodyH
	if #others == 0 then
		local note = HudText.new("TextLabel", card, { text = P.NoPlayersText, size = "Chip", role = "Secondary" })
		note.LayoutOrder = 2
		note.Size = UDim2.fromOffset(inner, D.LabelHeight)
		note.TextXAlignment = Enum.TextXAlignment.Center
		bodyH = D.LabelHeight
	else
		bodyH = rows * D.ChipHeight + (rows - 1) * D.RowGap
		local scroller = Instance.new("ScrollingFrame")
		scroller.Name = "Players"
		scroller.LayoutOrder = 2
		scroller.BackgroundTransparency = 1
		scroller.BorderSizePixel = 0
		scroller.Size = UDim2.fromOffset(inner, bodyH)
		scroller.CanvasSize = UDim2.new()
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroller.ScrollingDirection = Enum.ScrollingDirection.Y
		scroller.ScrollBarThickness = if #others > rows then D.RingWidth else 0
		scroller.ScrollBarImageColor3 = D.Ring
		scroller.ScrollBarImageTransparency = D.RingTransparency
		scroller.Parent = card
		list(scroller, false, D.RowGap)
		for i, p in others do
			local userId = p.UserId
			local button = chip(scroller, p.DisplayName, false, i, inner - (if #others > rows then D.RowGap else 0))
			button.Activated:Connect(function()
				closeCard()
				remote:FireServer("invite", userId)
			end)
		end
	end
	local row = frame(card, "Buttons")
	row.LayoutOrder = 3
	row.Size = UDim2.fromOffset(inner, D.ChipHeight)
	list(row, true, D.RowGap)
	chip(row, P.CancelText, false, 1).Activated:Connect(closeCard)
	show("Picker", nil, inner, D.LabelHeight + bodyH + D.ChipHeight + 2 * D.SectionGap)
end

PartyClient.bind(function()
	if open and open.kind == "Picker" then
		closeCard()
	elseif not (open and open.kind == "Invite") then
		showPicker()
	end
end)

-- ---------------------------------------------------------------- the server's word
remote.OnClientEvent:Connect(function(action: any, a: any, b: any, c: any)
	if action == "lead" then
		if type(a) == "string" and typeof(b) == "Vector3" and type(c) == "string" then
			showMarker(a, b, c)
		else
			dropMarker()
		end
	elseif action == "invite" and type(a) == "number" and type(b) == "string" then
		showInvite(a, b)
	end
end)

placeCard()
