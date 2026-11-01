--!strict
-- Party seating and JOIN MY TABLE on each client (brief 29; 6c-design decision 32; HostDesk's header), drawn to the HUD
-- spec's party panel (docs/ui-spec/moonlight-hud/docs/panels/13-party-and-desk.md) with the shared HUD components
-- (HudChips, HudIcons; docs/detail-notes/36/hud-components.md) and PartyLook's marker:
--   TABLE FOR N: while the server offers the local player a table (the Player attribute Kit.Party.OfferAttribute, the
--     group's size), a ProximityPrompt made on this client alone reads TABLE FOR N on its own key (TableKey,
--     TableGamepad; AlwaysShow); a press sends Verbs.Table. It is disabled while there is no offer. It stands in its
--     own client Attachment (TablePoint, untagged) at the host desk's point (the Attachment tagged DeskTag), gone with
--     it, and its UIOffset lifts its pill PartyLayout.promptRise (at the HUD scale) over the desk's DESK prompt's pill
--     at that point, so the two stack apart. Its look is the house prompt renderer's (HousePrompts, which moves a pill
--     by its prompt's UIOffset);
--   the marker: the server's (Verbs.Lead, key, point, words) puts a label (YOUR TABLE, or YOUR SEAT for an invitee)
--     over the held table at point: PartyLook's brass label with the table glyph before the words, and the brass
--     chevron under it pointing down, MarkerWidth studs wide, the label MarkerHeight tall (the chevron adds its share
--     below, the two centred on the point); the brass frame and the chevron's line draw at least RingWidth screen px
--     at any distance (PartyLook.weigh, on every change of the board's size); it is hidden while photo mode is on (the
--     LocalPlayer's Kit.PhotoMode.Attribute, watched by its attribute signal), so a photo never shows it; it goes on
--     (Verbs.Lead) with nothing, or once the player's place is at that table (their Dine folder's Key, watched by its
--     attribute signal);
--   the JOIN picker (PartyClient.openJoin, the MENU panel's JOIN chip): a card PanelWidth wide (its edge line
--     included), PanelPadding inside it plus RingWidth for its buttons' rings drawn outside their boxes (the spec's
--     PanelPadding to a button's outer edge), at the bottom centre (the switch card's place), moved left while the MENU
--     panel is open (the LocalPlayer's EdgeOpenAttribute names Kit.Food.Menu.EdgeSelf) so it stands ButtonGap clear of
--     the panel's left edge (PartyLayout.cardX; the panel's place is MenuShell's SettingsRules.panel), drawn smaller
--     than the HUD scale where the room left of the panel is narrower (PartyLayout.cardScale, MinScale at least; a
--     screen too narrow even then warns once), titled INVITE TO YOUR TABLE, a Footer chip with the user glyph per other
--     player in the server in an equal PickerColumns grid across the card's content width (PickerRows of them shown,
--     the rest scroll, the scroller reaching RingWidth past the grid so the rings show whole; NO ONE ELSE HERE when
--     alone; a name too wide for its chip is cut to fit) and a Cancel chip (CANCEL) across the same width; a name sends
--     (Verbs.Invite, userId) and closes it; openJoin again closes it;
--   the invitee's card: the server's (Verbs.Invite, id, words) shows the words at the message size, then HudChips.pair:
--     JOIN (a lit Footer) and NOT NOW (Cancel); JOIN sends (Verbs.Join, id), NOT NOW (or CardTimeout with no choice)
--     (Verbs.Decline, id). It replaces the picker and stands InviteBottom up, over PlaceClient's switch card, so the two
--     never overlap; across, it stands where the picker does, clear of an open MENU panel.
-- Lifetimes: the script's connections are in `session`, ended when its card GUI goes; a card's instances in
-- `cardScope`, destroyed when the card is cleared (a chip's press connection is on its own button and goes with it); the
-- marker's (its photo mode watch included) in `markerScope`, ended when it goes.
-- Values: Kit.Party, Kit.Food.Place, Kit.Food.Menu (the MENU panel's width, spacing and EdgeSelf), Kit.Display,
-- Kit.PhotoMode (its Attribute). Names:
-- PartyNames, HudNames, HudIcons.Name.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.PartyHud. Mirror of studio/npc/client/PartyHud.client.luau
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
local HudNames = require(ReplicatedStorage.DalbitPlayer.HudNames)
local HudChips = require(ReplicatedStorage.DalbitPlayer.HudChips)
local HudIcons = require(ReplicatedStorage.DalbitPlayer.HudIcons)
local SettingsRules = require(ReplicatedStorage.DalbitPlayer.SettingsRules)
local PartyClient = require(ReplicatedStorage.DalbitFood.PartyClient)
local PartyNames = require("./PartyNames")
local PartyLayout = require("./PartyLayout")
local PartyLook = require("./PartyLook")

local player = Players.LocalPlayer
local P, PL, MV, D = Kit.Party, Kit.Food.Place, Kit.Food.Menu, Kit.Display
local V, INST, STATE, KIND, ICON = P.Verbs, PartyNames.Inst, HudNames.State, HudNames.ChipKind, HudIcons.Name
local PHOTO = Kit.PhotoMode.Attribute -- true on the LocalPlayer while photo mode is on
local remotes = ReplicatedStorage.DalbitFood:WaitForChild(Kit.Food.Eat.RemotesName)
local remote = remotes:WaitForChild(P.Remote) :: RemoteEvent
local playerGui = player:WaitForChild(INST.PlayerGui)

local session = Scope.new()

-- the card's padding: PanelPadding to its buttons' outer edges, whose rings draw RingWidth outside their boxes
local PAD = D.PanelPadding + D.RingWidth
-- the card's content width: PanelWidth less its edge line and padding
local INNER = PartyLayout.inner(P.PanelWidth, D.RingWidth, PAD)
-- the text rows: a heading, a line of chip text, a message
local HEADING_H, LINE_H, MESSAGE_H = D.LabelHeight, D.ChipTextSize + D.Unit, D.MessageTextSize + D.Unit

-- ---------------------------------------------------------------- TABLE FOR N
-- by desk point: the prompt's own Attachment there and the prompt
type Offer = { point: Attachment, prompt: ProximityPrompt }
local prompts: { [Attachment]: Offer } = {}
-- the prompt's keys by their Kit names; a name Roblox doesn't know leaves Roblox's default key, with a warning
local function keyCode(name: string): Enum.KeyCode?
	local code = Enum.KeyCode:FromName(name)
	if code == nil then
		warn("PartyHud: Kit.Party names no KeyCode " .. name .. "; TABLE FOR N keeps the default key")
	end
	return code
end
local TABLE_KEY, TABLE_PAD = keyCode(P.TableKey), keyCode(P.TableGamepad)
local function offer(): number?
	local n = player:GetAttribute(P.OfferAttribute)
	return if type(n) == "number" then n else nil
end
-- the TABLE FOR N pill's lift over the DESK pill at the same point: px at the HUD scale now (HousePrompts' scale)
local function lift(): Vector2
	local camera = workspace.CurrentCamera
	local s = HudLayout.scale(if camera ~= nil then camera.ViewportSize.Y else nil, D)
	return Vector2.new(0, PartyLayout.promptRise(D.KeyCapSize, D.RowGap, D.RingWidth) * s)
end
local function liftPrompts()
	local offset = lift()
	for _, o in prompts do
		o.prompt.UIOffset = offset
	end
end
-- a desk point gone: its prompt's Attachment (and the prompt in it) goes with it
local function dropPrompt(at: Attachment)
	local o = prompts[at]
	if o ~= nil then
		prompts[at] = nil
		o.point:Destroy()
	end
end
local function refreshPrompts()
	local n = offer()
	for at, o in prompts do
		local prompt = o.prompt
		if at.Parent == nil then
			dropPrompt(at)
		else
			prompt.Enabled = n ~= nil
			if n ~= nil then
				prompt.ActionText = string.format(P.TableFormat, n)
			end
		end
	end
end
local function addPrompt(at: Instance)
	if not at:IsA("Attachment") then
		return
	end
	local existing: Offer? = prompts[at]
	if existing ~= nil then
		return
	end
	local point = Instance.new("Attachment")
	point.Name = P.TablePoint
	point.CFrame = at.CFrame -- the desk point's place: the two share a parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = P.TablePrompt
	prompt.HoldDuration = Kit.Seats.HoldDuration
	prompt.MaxActivationDistance = P.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	if TABLE_KEY ~= nil then
		prompt.KeyboardKeyCode = TABLE_KEY
	end
	if TABLE_PAD ~= nil then
		prompt.GamepadKeyCode = TABLE_PAD
	end
	prompt.UIOffset = lift()
	session:add(prompt.Triggered:Connect(function()
		if offer() ~= nil then
			remote:FireServer(V.Table)
		end
	end))
	session:add(at.Destroying:Connect(function()
		dropPrompt(at)
	end))
	prompt.Parent = point
	point.Parent = at.Parent
	prompts[at] = { point = point, prompt = prompt }
	refreshPrompts()
end
session:add(CollectionService:GetInstanceAddedSignal(P.DeskTag):Connect(addPrompt))
for _, at in CollectionService:GetTagged(P.DeskTag) do
	addPrompt(at)
end
session:add(player:GetAttributeChangedSignal(P.OfferAttribute):Connect(refreshPrompts))

-- ---------------------------------------------------------------- the marker
-- a BillboardGui on a client Attachment at the point, over a design frame (the label a chip's height tall, the chevron
-- under it) scaled to the board
local markerScope = Scope.new()
session:add(markerScope)
local markerKey: string? = nil
local function dropMarker()
	markerKey = nil
	markerScope:clean()
end
-- the place is at the marked table: the marker has done its work
local function checkArrived()
	local dine = player:FindFirstChild(PL.DineFolder)
	if markerKey ~= nil and dine ~= nil and dine:GetAttribute(PL.KeyAttribute) == markerKey then
		dropMarker()
	end
end
local function showMarker(key: string, at: Vector3, words: string)
	dropMarker()
	local designH = D.ChipHeight
	local designW = designH * P.MarkerWidth / P.MarkerHeight
	local tallH = designH + P.ChevronHeight
	local anchor = markerScope:add(Instance.new("Attachment"))
	anchor.Name = INST.Marker
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	local board = markerScope:add(Instance.new("BillboardGui"))
	board.Name = INST.Marker
	board.Adornee = anchor
	board.Size = UDim2.fromScale(P.MarkerWidth, P.MarkerHeight * tallH / designH)
	board.LightInfluence = 0
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	-- hidden while photo mode is on
	local function photo()
		board.Enabled = player:GetAttribute(PHOTO) ~= true
	end
	photo()
	markerScope:add(player:GetAttributeChangedSignal(PHOTO):Connect(photo))
	board.Parent = playerGui
	local holder = Instance.new("Frame")
	holder.Name = INST.Canvas
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(designW, tallH)
	holder.Parent = board
	local label = PartyLook.brassLabel(holder, words, ICON.table, designH)
	local chevron = PartyLook.chevron(holder, D.LabelFrame)
	chevron.root.AnchorPoint = Vector2.new(0.5, 0)
	chevron.root.Position = UDim2.new(0.5, 0, 0, designH)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function fit()
		local now = board.AbsoluteSize.X / designW
		if now == scale.Scale then
			return
		end
		scale.Scale = now
		PartyLook.weigh(label, chevron, now)
	end
	markerScope:add(board:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()
	markerKey = key
	checkArrived()
end
local dineScope = Scope.new()
session:add(dineScope)
local function watchDine(dine: Instance)
	dineScope:clean()
	dineScope:add(dine:GetAttributeChangedSignal(PL.KeyAttribute):Connect(checkArrived))
	checkArrived()
end
session:add(player.ChildAdded:Connect(function(child: Instance)
	if child.Name == PL.DineFolder then
		watchDine(child)
	end
end))
local dine = player:FindFirstChild(PL.DineFolder)
if dine ~= nil then
	watchDine(dine)
end

-- ---------------------------------------------------------------- the card (the picker and the invite)
local gui = Instance.new("ScreenGui")
gui.Name = INST.PartyCard
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = PL.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local card = Instance.new("Frame")
card.Name = INST.Card
card.AnchorPoint = Vector2.new(0.5, 1)
card.Visible = false
HudText.plate(card, HudText.PlateRole.Panel)
HudLayout.corner(card, UDim.new(0, D.CornerRadius))
HudLayout.pad(card, PAD, PAD)
card.Parent = gui
local cardScale = Instance.new("UIScale")
cardScale.Parent = card
local cardList = Instance.new("UIListLayout")
cardList.FillDirection = Enum.FillDirection.Vertical
cardList.HorizontalAlignment = Enum.HorizontalAlignment.Left
cardList.SortOrder = Enum.SortOrder.LayoutOrder
cardList.Padding = UDim.new(0, D.SectionGap)
cardList.Parent = card
gui.Parent = playerGui

local bottom = PL.CardBottom -- the picker's; the invitee's card stands higher (InviteBottom), clear of the switch card
-- the MENU panel's left edge in px (its edge line included) while it is open, else nil: MenuShell's place, its right
-- edge ButtonGap left of the column of edge discs (SettingsRules.panel)
local function menuLeft(screen: Vector2, viewH: number?): number?
	if player:GetAttribute(D.EdgeOpenAttribute) ~= MV.EdgeSelf then
		return nil
	end
	local s = SettingsRules.scale(if viewH ~= nil then viewH else MV.ReferenceHeight, MV)
	local right =
		SettingsRules.panel(screen.X - MV.ScreenMargin * s, screen.Y / 2, MV.ButtonSize * s, 0, screen.Y, s, MV)
	return right - (MV.PanelWidth + D.RingWidth) * s
end
local cramped = false -- warned that the card can't clear the MENU panel at this screen size
local function placeCard()
	local camera = workspace.CurrentCamera
	local viewH = if camera ~= nil then camera.ViewportSize.Y else nil
	local s = HudLayout.scale(viewH, D)
	local screen = gui.AbsoluteSize
	local left = menuLeft(screen, viewH)
	local gap, margin = D.ButtonGap * s, D.ScreenMargin * s
	local designW = card.Size.X.Offset + 2 * D.RingWidth
	local cs = PartyLayout.cardScale(s, designW, left, gap, margin, D.MinScale)
	cardScale.Scale = cs
	local cardW = designW * cs
	local x = PartyLayout.cardX(screen.X, cardW, left, gap, margin)
	local clear = PartyLayout.clears(x, cardW, left, gap)
	if not clear and not cramped then
		warn("PartyHud: the screen is too narrow for the party card beside the MENU panel; the card overlaps it")
	end
	cramped = not clear
	-- the bottom edge at the HUD scale, as the switch card's, so InviteBottom keeps clearing it
	card.Position = UDim2.new(0, x, 1, -bottom * s)
	liftPrompts()
end
session:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard))
session:add(player:GetAttributeChangedSignal(D.EdgeOpenAttribute):Connect(placeCard))

-- the card's two kinds, and what it shows now
local PICKER, INVITE = "Picker", "Invite"
type Open = { kind: string, id: number? }
local open: Open? = nil
local cardScope = Scope.new()
session:add(cardScope)
local function closeCard()
	open = nil
	card.Visible = false
	cardScope:clean()
end
-- a line of text across the card at `order`
local function line(text: string, size: string, role: string, h: number, width: number, order: number)
	local t: TextLabel = cardScope:add(HudText.new("TextLabel", card, { text = text, size = size, role = role }))
	t.LayoutOrder = order
	t.Size = UDim2.fromOffset(width, h)
	t.TextXAlignment = Enum.TextXAlignment.Left
end
local function show(kind: string, id: number?, inner: number, rows: { number }): Open
	bottom = if kind == INVITE then P.InviteBottom else PL.CardBottom
	card.Size =
		UDim2.fromOffset(PartyLayout.frame(inner, PAD), PartyLayout.frame(PartyLayout.stack(rows, D.SectionGap), PAD))
	placeCard()
	card.Visible = true
	local mine: Open = { kind = kind, id = id }
	open = mine
	return mine
end

-- the invitee's card: the words, JOIN and NOT NOW; NOT NOW once CardTimeout passes with no choice
local function showInvite(id: number, words: string)
	cardScope:clean()
	local inner = math.max(INNER, PartyLayout.units(HudText.width(words, HudText.Size.Message), D.Unit))
	line(words, HudText.Size.Message, HudText.Role.Primary, MESSAGE_H, inner, 1)
	-- the card's answer, once: a later press or the timeout finds another card (or none) open and does nothing
	local mine: Open? = nil
	local function answer(verb: string)
		if mine ~= nil and open == mine then
			closeCard()
			remote:FireServer(verb, id)
		end
	end
	local _, _, row = HudChips.pair(card, {
		text = P.JoinText,
		kind = KIND.Footer,
		state = STATE.Lit,
		onActivated = function()
			answer(V.Join)
		end,
	}, {
		text = P.NotNowText,
		kind = KIND.Cancel,
		onActivated = function()
			answer(V.Decline)
		end,
	})
	row.Name = INST.Buttons
	row.LayoutOrder = 2
	cardScope:add(row)
	mine = show(INVITE, id, inner, { MESSAGE_H, D.ChipHeight })
	task.delay(P.CardTimeout, answer, V.Decline)
end

-- the other players in the server, by name
local function others(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a: Player, b: Player): boolean
		return string.upper(a.DisplayName) < string.upper(b.DisplayName)
	end)
	return list
end

-- the picker's grid of player buttons in a scrolling frame; returns its height. The scroller reaches RingWidth past
-- the grid's box all round, padded by as much, so it never clips the buttons' rings
local function playerGrid(list: { Player }): number
	local grid = PartyLayout.grid(#list, P.PickerColumns, P.PickerRows, INNER, D.RowGap, D.RowGap)
	local h = grid.shownRows * D.ChipHeight + math.max(grid.shownRows - 1, 0) * D.RowGap
	local ring = D.RingWidth
	local box = cardScope:add(Instance.new("Frame"))
	box.Name = INST.Players
	box.LayoutOrder = 2
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Size = UDim2.fromOffset(INNER, h)
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = INST.Scroller
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.Position = UDim2.fromOffset(-ring, -ring)
	scroller.Size = UDim2.fromOffset(INNER + 2 * ring, h + 2 * ring)
	HudLayout.pad(scroller, ring, ring)
	scroller.CanvasSize = UDim2.new()
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ScrollBarThickness = if grid.scrolls then D.ScrollBarWidth else 0
	scroller.ScrollBarImageColor3 = D.Ring
	scroller.ScrollBarImageTransparency = D.RingTransparency
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(grid.cellWidth, D.ChipHeight)
	layout.CellPadding = UDim2.fromOffset(D.RowGap, D.RowGap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroller
	scroller.Parent = box
	box.Parent = card
	for i, p in list do
		local userId = p.UserId
		local chip = HudChips.chip(scroller, {
			text = p.DisplayName,
			icon = ICON.user,
			kind = KIND.Footer,
			onActivated = function()
				closeCard()
				remote:FireServer(V.Invite, userId)
			end,
		})
		chip.root.LayoutOrder = i
	end
	return h
end

-- the JOIN picker: a button per other player in the server, and CANCEL
local function showPicker()
	cardScope:clean()
	local list = others()
	line(P.JoinTitle, HudText.Size.Label, HudText.Role.Primary, HEADING_H, INNER, 1)
	local bodyH
	if #list == 0 then
		line(P.NoPlayersText, HudText.Size.Chip, HudText.Role.Secondary, LINE_H, INNER, 2)
		bodyH = LINE_H
	else
		bodyH = playerGrid(list)
	end
	local cancel = HudChips.chip(card, { text = P.CancelText, kind = KIND.Cancel, onActivated = closeCard })
	cancel.root.LayoutOrder = 3
	cardScope:add(cancel.root)
	show(PICKER, nil, INNER, { HEADING_H, bodyH, D.ChipHeight })
end

PartyClient.bind(function()
	local now = open
	if now ~= nil and now.kind == PICKER then
		closeCard()
	elseif now == nil or now.kind ~= INVITE then
		showPicker()
	end
end)

-- ---------------------------------------------------------------- the server's word
session:add(remote.OnClientEvent:Connect(function(verb: unknown, a: unknown, b: unknown, c: unknown)
	if verb == V.Lead then
		if type(a) == "string" and typeof(b) == "Vector3" and type(c) == "string" then
			showMarker(a, b, c)
		else
			dropMarker()
		end
	elseif verb == V.Invite and type(a) == "number" and type(b) == "string" then
		showInvite(a, b)
	end
end))

session:add(gui.Destroying:Connect(function()
	session:clean()
end))
placeCard()
