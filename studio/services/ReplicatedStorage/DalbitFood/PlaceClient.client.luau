-- Telling a diner their table and seat, on their own client only (brief 22 items 28, 29 and 32, the user). Reads the
-- Folder the server's Setting keeps under the local Player while their place holds (Kit.Food.Place.DineFolder: Table,
-- Key, Seat, Away, the ObjectValue Place and the numbered Seats with their mats; Setting's header):
--   the first-sit label: on taking a place, a black-glass label in a brass hairline frame (FrameColor), cool-white type,
--     one row "TABLE 12 | SEAT 3" (LabelFormat; "SEAT 3", SeatOnlyFormat, at a table with no number), LabelLift over
--     the near edge of the place's mat, facing the camera, at least LabelWidth studs wide (wider for a longer text), the
--     card's padding round its row; it fades in, holds LabelHold and fades out. Again after a SWITCH, over the new place;
--   the lit place: a thin cool-white line (Kit.Display.Led, HairlineWidth) round the place's mat, shown only with the
--     labels (item 34, the user: on all the time it "looks like a bug"): it fades in with the first-sit label, the
--     switch note and a return to the place after being away, holds LabelHold and fades out (the label's Kit fades);
--     never on while the player simply sits;
--   the switch card (items 29 and 38): sitting in another chair of the table that holds no other diner's place shows,
--     at the bottom centre (CardBottom up), SWITCH TO SEAT 5? with SWITCH and KEEP SEAT 3; settling in a seat at
--     another table (the server's offer on Dine: OfferRef, OfferSeat, OfferTable, OfferJoin) shows SWITCH TO TABLE 14,
--     SEAT 2? at an empty table or JOIN TABLE 14, SEAT 2? where others sit, with KEEP TABLE 12, SEAT 3. SWITCH asks the server to move the
--     place there (Remotes.<Remote>, ("switch", seat)); KEEP, or CardTimeout with no choice, leaves it and shows the
--     note. Leaving the chair closes the card;
--   the switch note: the label reading YOUR PLACE IS TABLE 12, SEAT 3 (NoteTableFormat; SwitchFormat at a table with no
--     number) over the chair's place (at another table, its OfferMat), as the place's
--     line shows (the lit place); straight away in a chair where another diner's place is;
--   the way-back disc: while they are away, a small black-glass disc with a brass rim and their seat number, DiscLift
--     over the top of their place's chair, above its back (the chair's far side from the grill);
--   the away timer: a thin brass ring (FrameColor, AwayRingWidth) round the way-back disc that starts a full circle and
--     sweeps shut clockwise to nothing over Hold, from the server's away start (Dine's AwaySinceAttribute, a
--     workspace:GetServerTimeNow() time, so every client's ring agrees), with a small copy at the screen edge in the
--     EdgeSlot column (EdgeName, AwayScreenSize). The sweep's maths is AwayRing, its drawing AwayRingGui, its running
--     AwayTimer (started and stopped here with the disc); both go
--     when they sit back down or the place is released (the copy's EdgeShownAttribute on the LocalPlayer follows);
--   the tablets (item 32): a table tablet's menu prompt (Kit.Food.Table.PromptName) shows only at the table of their
--     place, or at the table the host desk holds for them on their way (brief 29, the Player attribute
--     Kit.Party.LedAttribute, which Setting.assigned counts on the server): every other one's MaxActivationDistance
--     is 0 on this client, put back when it is theirs (the server refuses the press too). A tablet place's (the
--     bars', Kit.Food.Table.TabletPlaceTag) is left to the server's seated rule.
-- The world labels draw on a CanvasGroup of the spacing system's px (a chip's height tall), scaled to the label's size
-- in studs; their text goes through HudText. Values: Kit.Food.Place, Kit.Display.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.PlaceClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local folder = script.Parent
local PlayerGuiClass = "PlayerGui" -- the class of the player's GUI container
local AwayTimerName = "AwayTimer" -- the ModuleScript beside this script that runs the away ring
local player = Players.LocalPlayer
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local HudText = require(playerFolder:WaitForChild("HudText"))
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))
local AwayTimer = require(folder:WaitForChild(AwayTimerName))

local P, D, T, E = Kit.Food.Place, Kit.Display, Kit.Food.Table, Kit.Food.Eat
local remote = folder:WaitForChild(Kit.Food.Menu.RemotesName):WaitForChild(P.Remote) :: RemoteEvent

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
-- black glass with the lift displays' brass hairline as its frame
local function brassGlass(inst: GuiObject)
	local edge = HudText.plate(inst :: Frame, "Panel")
	edge.Color = P.FrameColor
	edge.Transparency = 0
end

-- A world label: a BillboardGui on a client Attachment at `at`, `w` by `h` studs, holding a CanvasGroup of design px
-- (`designH` tall, `w` / `h` as wide) scaled to it; returns the canvas, the billboard and the attachment
local function worldLabel(at: Vector3, w: number, h: number, designH: number, name: string)
	local anchor = Instance.new("Attachment")
	anchor.Name = name
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Name = name
	board.Adornee = anchor
	board.Size = UDim2.fromScale(w, h)
	board.LightInfluence = 0
	board.ResetOnSpawn = false
	board.Parent = player:WaitForChild("PlayerGui")
	local designW = designH * w / h
	local canvas = Instance.new("CanvasGroup")
	canvas.Name = "Canvas"
	canvas.Size = UDim2.fromOffset(designW, designH)
	canvas.BorderSizePixel = 0
	canvas.Parent = board
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local function fit()
		scale.Scale = board.AbsoluteSize.X / designW
	end
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return canvas, board, anchor
end

-- ---------------------------------------------------------------- the dining state
local dine: Folder? = nil
local function seatsOf(): Instance?
	return dine and dine:FindFirstChild(P.SeatsFolder)
end
-- a seat of the place's table: its numbered entry (ObjectValue), or nil
local function entryOf(seat: Instance?): ObjectValue?
	local seats = seatsOf()
	if seat and seats then
		for _, v in seats:GetChildren() do
			if v:IsA("ObjectValue") and v.Value == seat then
				return v
			end
		end
	end
	return nil
end
local function placeSeat(): Instance?
	local ref = dine and dine:FindFirstChild(P.PlaceRef)
	return ref and (ref :: ObjectValue).Value
end
local function seatPart(): Instance?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.SeatPart
end

-- ---------------------------------------------------------------- the label
local label: { board: BillboardGui, anchor: Attachment }? = nil
local function dropLabel()
	if label then
		label.board:Destroy()
		label.anchor:Destroy()
		label = nil
	end
end
-- the label `text` over the near edge of a mat (its centre and size); fades in, holds, fades out
local function showLabelAt(mat: any, size: any, text: string)
	dropLabel()
	if typeof(mat) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return
	end
	local at = (mat * CFrame.new(0, P.LabelLift, size.Z / 2)).Position
	-- the text's row is a chip's row LabelHeight studs tall, inside the card's padding (PanelPadding round it); at least
	-- LabelWidth wide, wider for a longer text so it is never squeezed
	local studs = P.LabelHeight / D.ChipHeight -- studs per design px
	local designH = D.ChipHeight + 2 * D.PanelPadding
	local fitW = math.ceil((HudText.width(text, "Chip") + 2 * D.PanelPadding) / D.Unit) * D.Unit
	local designW = math.max(P.LabelWidth / studs, fitW)
	local canvas, board, anchor = worldLabel(at, designW * studs, designH * studs, designH, "DalbitPlaceLabel")
	brassGlass(canvas)
	corner(canvas, UDim.new(0, D.Unit))
	pad(canvas, D.PanelPadding, D.PanelPadding)
	local words = HudText.new("TextLabel", canvas, { text = text, size = "Chip", role = "Primary" })
	words.Size = UDim2.fromScale(1, 1)
	words.TextXAlignment = Enum.TextXAlignment.Center
	canvas.GroupTransparency = 1
	local mine = { board = board, anchor = anchor }
	label = mine
	TweenService:Create(canvas, TweenInfo.new(P.LabelFadeIn), { GroupTransparency = 0 }):Play()
	task.delay(P.LabelFadeIn + P.LabelHold, function()
		if label ~= mine then
			return
		end
		TweenService:Create(canvas, TweenInfo.new(P.LabelFadeOut), { GroupTransparency = 1 }):Play()
		task.delay(P.LabelFadeOut, function()
			if label == mine then
				dropLabel()
			end
		end)
	end)
end

-- the label over the mat of `entry`'s seat (a seat of the place's table)
local function showLabel(entry: ObjectValue?, text: string)
	showLabelAt(entry and entry:GetAttribute(P.MatAttribute), entry and entry:GetAttribute(P.MatSizeAttribute), text)
end

-- ---------------------------------------------------------------- the lit place
local lines: { BasePart } = {}
local linesAt: CFrame? = nil -- the mat the lines were drawn round
local glowing = 0 -- counts glows, so only the latest fades the line out
local function dropLines()
	for _, part in lines do
		part:Destroy()
	end
	table.clear(lines)
	linesAt = nil
end
-- the line round the place's mat, hidden until a glow; drawn again only when the place's mat moves
local function drawLines()
	local entry = entryOf(placeSeat())
	local mat, size = entry and entry:GetAttribute(P.MatAttribute), entry and entry:GetAttribute(P.MatSizeAttribute)
	if typeof(mat) ~= "CFrame" or typeof(size) ~= "Vector3" then
		dropLines()
		return
	end
	if linesAt == mat and #lines > 0 then
		return
	end
	dropLines()
	linesAt = mat
	local w = P.HairlineWidth
	local base = mat * CFrame.new(0, P.HairlineLift + w / 2, 0)
	for _, side in { { 0, size.Z / 2, size.X + w, w }, { 0, -size.Z / 2, size.X + w, w },
		{ size.X / 2, 0, w, size.Z + w }, { -size.X / 2, 0, w, size.Z + w } } do
		local part = Instance.new("Part")
		part.Name = "DalbitPlaceLine"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.Neon
		part.Color = D.Led
		part.Transparency = 1
		part.Size = Vector3.new(side[3], w, side[4])
		part.CFrame = base * CFrame.new(side[1], 0, side[2])
		part.Parent = workspace
		table.insert(lines, part)
	end
end
-- the line fades in with a label, holds as long and fades out (the label's fades and hold)
local function glow()
	glowing += 1
	local mine = glowing
	for _, part in lines do
		TweenService:Create(part, TweenInfo.new(P.LabelFadeIn), { Transparency = P.HairlineTransparency }):Play()
	end
	task.delay(P.LabelFadeIn + P.LabelHold, function()
		if glowing ~= mine then
			return
		end
		for _, part in lines do
			TweenService:Create(part, TweenInfo.new(P.LabelFadeOut), { Transparency = 1 }):Play()
		end
	end)
end

-- ---------------------------------------------------------------- the away timer
local awayTimer = AwayTimer.new({
	kit = Kit,
	player = player,
	gui = player:FindFirstChildOfClass(PlayerGuiClass),
	worldLabel = worldLabel,
	brassGlass = brassGlass,
	corner = corner,
})

-- ---------------------------------------------------------------- the way-back disc
local disc: { board: BillboardGui, anchor: Attachment }? = nil
local function dropDisc()
	awayTimer.stop()
	if disc then
		disc.board:Destroy()
		disc.anchor:Destroy()
		disc = nil
	end
end
-- a point DiscLift over the top of the seat's chair, above its back: the chair's furthest reach from the grill along the
-- place (its mat's axis), a disc's radius in
local function overChair(seat: BasePart): Vector3
	local entry = entryOf(seat)
	local mat = entry and entry:GetAttribute(P.MatAttribute)
	local away = if typeof(mat) == "CFrame" then -mat.LookVector else Vector3.zero
	away = Vector3.new(away.X, 0, away.Z)
	local chair = seat.Parent
	local at, size = seat.CFrame, seat.Size
	if chair and chair:IsA("Model") then
		at, size = chair:GetBoundingBox()
	end
	local top = at.Position.Y + size.Y / 2
	local reach = 0
	if away.Magnitude > 0 then
		away = away.Unit
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = (at * CFrame.new(sx * size.X / 2, 0, sz * size.Z / 2)).Position
				reach = math.max(reach, (corner - seat.Position):Dot(away))
			end
		end
	end
	local back = seat.Position + away * math.max(0, reach - P.DiscSize / 2)
	return Vector3.new(back.X, top + P.DiscLift, back.Z)
end

local function drawDisc()
	dropDisc()
	local seat = placeSeat()
	local n = dine and dine:GetAttribute(P.SeatAttribute)
	if not (dine and dine:GetAttribute(P.AwayAttribute) and seat and seat:IsA("BasePart") and n) then
		return
	end
	local above = overChair(seat :: BasePart)
	local canvas, board, anchor = worldLabel(above, P.DiscSize, P.DiscSize, D.ButtonSize,
		"DalbitPlaceDisc")
	brassGlass(canvas)
	corner(canvas, UDim.new(0.5, 0))
	local words = HudText.new("TextLabel", canvas, { text = tostring(n), size = "Title", role = "Primary" })
	words.Size = UDim2.fromScale(1, 1)
	words.TextXAlignment = Enum.TextXAlignment.Center
	disc = { board = board, anchor = anchor }
	awayTimer.start(above, n, dine)
end

-- ---------------------------------------------------------------- the switch card (item 29)
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitPlaceCard"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = P.DisplayOrder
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
local stack = Instance.new("UIListLayout")
stack.FillDirection = Enum.FillDirection.Vertical
stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
stack.SortOrder = Enum.SortOrder.LayoutOrder
stack.Padding = UDim.new(0, D.SectionGap)
stack.Parent = card
local ask = HudText.new("TextLabel", card, { text = "", size = "Chip", role = "Primary" })
ask.LayoutOrder = 1
ask.TextXAlignment = Enum.TextXAlignment.Center
local row = Instance.new("Frame")
row.Name = "Buttons"
row.BackgroundTransparency = 1
row.LayoutOrder = 2
row.Parent = card
local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowLayout.Padding = UDim.new(0, D.RowGap)
rowLayout.Parent = row
-- a flush pill with a thin ring, lit for the suggested choice
local function chip(order: number, lit: boolean): TextButton
	local button = HudText.new("TextButton", row, { text = "", role = if lit then "Primary" else "Secondary" })
	button.LayoutOrder = order
	button.BackgroundColor3 = D.Button
	button.BackgroundTransparency = D.ButtonTransparency
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	corner(button, UDim.new(0.5, 0))
	pad(button, D.ChipPaddingX, 0)
	HudText.ring(button, if lit then "Lit" else "Rest")
	return button
end
local switchChip = chip(1, true)
local keepChip = chip(2, false)
gui.Parent = player:WaitForChild("PlayerGui")

-- a chip's width for its text, whole Units
local function chipWidth(text: string): number
	return math.ceil((HudText.width(text, "Chip") + 2 * D.ChipPaddingX) / D.Unit) * D.Unit
end
local function placeCard()
	local camera = workspace.CurrentCamera
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else D.ReferenceHeight, D)
	cardScale.Scale = s
	card.Position = UDim2.new(0.5, 0, 1, -P.CardBottom * s)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard)

local open: { seat: Instance, epoch: number }? = nil
local epoch = 0
local function closeCard()
	open = nil
	card.Visible = false
end
-- the place's table and seat in a format: "%s ... %d" with its table's name, else the seat-only one
local function placeWords(withName: string, seatOnly: string): string?
	local n = dine and dine:GetAttribute(P.SeatAttribute)
	if not n then
		return nil
	end
	local name = dine:GetAttribute(P.TableAttribute)
	return if type(name) == "string" and name ~= "" then string.format(withName, name, n) else string.format(seatOnly, n)
end
-- the offer's seat at another table (item 38), while the player sits on it
local function offerSeat(): Instance?
	local ref = dine and dine:FindFirstChild(P.OfferRef)
	return ref and (ref :: ObjectValue).Value
end
-- the note over the chair's place (YOUR PLACE IS TABLE 12, SEAT 3), and the place's line with it
local function keepNote(chair: Instance)
	local words = placeWords(P.NoteTableFormat, P.SwitchFormat)
	if not words then
		return
	end
	local entry = entryOf(chair)
	if entry then
		showLabel(entry, words)
	elseif dine and chair == offerSeat() then
		showLabelAt(dine:GetAttribute(P.OfferMatAttribute), dine:GetAttribute(P.OfferMatSizeAttribute), words)
	end
	glow()
end
local function keep()
	local o = open
	closeCard()
	if o and seatPart() == o.seat then
		keepNote(o.seat)
	end
end
local function openCard(chair: Instance, words: string, keepWords: string, yesWords: string?)
	epoch += 1
	local mine = { seat = chair, epoch = epoch }
	open = mine
	HudText.text(ask, words)
	local yes = yesWords or P.SwitchText
	HudText.text(switchChip, yes)
	HudText.text(keepChip, keepWords)
	local sw, kw = chipWidth(yes), chipWidth(keepWords)
	switchChip.Size = UDim2.fromOffset(sw, D.ChipHeight)
	keepChip.Size = UDim2.fromOffset(kw, D.ChipHeight)
	local inner = math.max(HudText.width(words, "Chip"), sw + D.RowGap + kw)
	inner = math.ceil(inner / D.Unit) * D.Unit
	ask.Size = UDim2.fromOffset(inner, D.LabelHeight)
	row.Size = UDim2.fromOffset(inner, D.ChipHeight)
	card.Size = UDim2.fromOffset(inner + 2 * D.PanelPadding, 2 * D.PanelPadding + D.LabelHeight + D.SectionGap
		+ D.ChipHeight)
	placeCard()
	card.Visible = true
	task.delay(P.CardTimeout, function()
		if open == mine then
			keep()
		end
	end)
end
switchChip.Activated:Connect(function()
	local o = open
	closeCard()
	if o and seatPart() == o.seat then
		remote:FireServer("switch", o.seat)
	end
end)
keepChip.Activated:Connect(keep)

-- ---------------------------------------------------------------- the tablets (item 32)
local kept: { [ProximityPrompt]: number } = {} -- a hidden prompt -> its own MaxActivationDistance
local function placeKeys(): { [string]: boolean }
	local keys = {}
	for _, a in CollectionService:GetTagged(T.TabletPlaceTag) do
		local key = a:GetAttribute(T.TabletPlaceKeyAttribute)
		if type(key) == "string" then
			keys[key] = true
		end
	end
	return keys
end
local function tabletKey(prompt: Instance): string?
	local node = prompt.Parent
	while node and node ~= workspace do
		local key = node:GetAttribute(Kit.Grills.Key)
		if type(key) == "string" then
			return key
		end
		node = node.Parent
	end
	return nil
end
local function tabletsRoot(): Instance?
	local food = workspace:FindFirstChild(E.WorkspaceFolder)
	return food and food:FindFirstChild(T.TabletsFolder)
end
-- the tables whose tablet is theirs: their place's, and the one the host desk holds for them (brief 29)
local function mineKeys(): (string?, string?)
	return dine and dine:GetAttribute(P.KeyAttribute), player:GetAttribute(Kit.Party.LedAttribute)
end
local function sortPrompt(prompt: Instance, mine: string?, led: string?, places: { [string]: boolean })
	if not (prompt:IsA("ProximityPrompt") and prompt.Name == T.PromptName) then
		return
	end
	local key = tabletKey(prompt)
	local shown = key == nil or key == mine or key == led or places[key] == true
	if shown and kept[prompt] ~= nil then
		prompt.MaxActivationDistance = kept[prompt]
		kept[prompt] = nil
	elseif not shown and kept[prompt] == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end
local function sortTablets()
	local root = tabletsRoot()
	local mine, led = mineKeys()
	local places = placeKeys()
	if root then
		for _, d in root:GetDescendants() do
			sortPrompt(d, mine, led, places)
		end
	end
	for prompt in kept do
		if prompt.Parent == nil then
			kept[prompt] = nil
		end
	end
end
local watchedRoot: Instance? = nil
local function watchTablets()
	local root = tabletsRoot()
	if root and root ~= watchedRoot then
		watchedRoot = root
		root.DescendantAdded:Connect(function(d)
			-- a tablet's model is filled after it arrives: sorted once it has its key
			local mine, led = mineKeys()
			task.defer(sortPrompt, d, mine, led, placeKeys())
		end)
	end
	sortTablets()
end
workspace.DescendantAdded:Connect(function(d)
	if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then
		task.defer(watchTablets)
	end
end)
CollectionService:GetInstanceAddedSignal(T.TabletPlaceTag):Connect(sortTablets)
player:GetAttributeChangedSignal(Kit.Party.LedAttribute):Connect(sortTablets)

-- ---------------------------------------------------------------- following the Dine folder and the chair
local shownKey: string? = nil -- the table the first-sit label was shown for
local shownSeat: number? = nil
local function onPlace()
	drawLines()
	drawDisc()
	sortTablets()
	local key, n = dine and dine:GetAttribute(P.KeyAttribute), dine and dine:GetAttribute(P.SeatAttribute)
	if not (key and n) then
		return
	end
	local chair = seatPart()
	if chair and chair == placeSeat() and (key ~= shownKey or n ~= shownSeat) then
		-- a first sit at this table, or a SWITCH: the label over the place, and the place's line with it
		local name = dine:GetAttribute(P.TableAttribute)
		showLabel(entryOf(chair), if type(name) == "string" and name ~= "" then string.format(P.LabelFormat, name, n)
			else string.format(P.SeatOnlyFormat, n))
		glow()
	end
	shownKey, shownSeat = key, n
end
local function onChair()
	local chair = seatPart()
	if open and open.seat ~= chair then
		closeCard()
	end
	if not (chair and dine) then
		return
	end
	local mine = placeSeat()
	local entry = entryOf(chair)
	local n, from = entry and tonumber(entry.Name), dine:GetAttribute(P.SeatAttribute)
	if not (entry and n and from and mine) or chair == mine then
		return
	end
	if entry:GetAttribute(P.HeldAttribute) then
		keepNote(chair) -- another diner's place is there: theirs stays, and the note says where
	else
		openCard(chair, string.format(P.AskFormat, n), string.format(P.KeepFormat, from))
	end
end
-- a seat at another table (item 38): the server's offer, once they have settled in it
local function onOffer()
	local chair = offerSeat()
	local n = dine and dine:GetAttribute(P.OfferSeatAttribute)
	if not (chair and n and seatPart() == chair) or (open and open.seat == chair) then
		return
	end
	if dine:GetAttribute(P.OfferHeldAttribute) then
		keepNote(chair)
		return
	end
	local name = dine:GetAttribute(P.OfferTableAttribute)
	local named = type(name) == "string" and name ~= ""
	local join = dine:GetAttribute(P.OfferJoinAttribute) == true
	local words = if join
		then (if named then string.format(P.JoinFormat, name, n) else string.format(P.JoinSeatFormat, n))
		else (if named then string.format(P.AskTableFormat, name, n) else string.format(P.AskFormat, n))
	openCard(chair, words, placeWords(P.KeepTableFormat, P.KeepFormat) or "", if join then P.JoinText else nil)
end

local function setDine(d: Instance?)
	dine = if d and d:IsA("Folder") then d else nil
	if not dine then
		dropLines()
		dropDisc()
		closeCard()
		shownKey, shownSeat = nil, nil
		sortTablets()
		return
	end
	dine.AttributeChanged:Connect(function(name)
		if name == P.SeatAttribute or name == P.KeyAttribute then
			onPlace()
		elseif name == P.OfferSeatAttribute then
			onOffer()
		elseif name == P.AwayAttribute or name == P.AwaySinceAttribute then
			drawDisc()
			-- back in their own chair after being away: the place's line shows again, once
			if name == P.AwayAttribute and not dine:GetAttribute(P.AwayAttribute) and seatPart() == placeSeat() then
				glow()
			end
		end
	end)
	onPlace()
end
player.ChildAdded:Connect(function(c)
	if c.Name == P.DineFolder then
		setDine(c)
	end
end)
player.ChildRemoved:Connect(function(c)
	if c == dine then
		setDine(nil)
	end
end)

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		-- the server's pass follows the sit within Kit.Food.Table.Tick; the card reads the folder as it stands now
		onChair()
		onPlace()
	end)
end
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
player.CharacterAdded:Connect(watchCharacter)

setDine(player:FindFirstChild(P.DineFolder))
watchTablets()
placeCard()
