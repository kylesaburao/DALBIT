--!strict
-- Telling a diner their table and seat, on their own client only (brief 22 items 28, 29 and 32, the user; brief 36
-- panel 12). Reads the Folder the server's Setting keeps under the local Player while their place holds
-- (Kit.Food.Place.DineFolder: Table, Key, Seat, Away, the ObjectValue Place and the numbered Seats with their mats;
-- Setting's header). The in-world parts (the label, the note, the lit place, the way-back disc and its caption) are in
-- the house sign type (HudText's world face, HudText.Face.World: brief 36 answer 3); the switch card is screen UI
-- (PlaceCard, with the shared chips). The words are PlaceWords'.
--   the first-sit label: on taking a place, a black-glass label in a brass hairline frame, cool-white type, one row
--     "TABLE 12 | SEAT 3" (PlaceWords.label), LabelLift over the near edge of the place's mat, facing the camera, at
--     least LabelWidth studs wide (wider for a longer text), the card's padding round its row, joined to the mat's edge
--     by a brass hairline (FrameColor, HairlineWidth, LinkTransparency); it fades in, holds LabelHold and fades out.
--     Again after a SWITCH, over the new place;
--   the lit place: a thin cool-white line (Kit.Display.Led, HairlineWidth) round the place's mat, shown only with the
--     labels (item 34, the user: on all the time it "looks like a bug"): it fades in with the first-sit label, the
--     switch note and a return to the place after being away, holds LabelHold and fades out (the label's Kit fades);
--     never on while the player simply sits;
--   the switch card (items 29 and 38; PlaceCard): sitting in another chair of the table that holds no other diner's
--     place shows SWITCH TO SEAT 5? with SWITCH and KEEP SEAT 3; settling in a seat at another table (the server's offer
--     on Dine: OfferRef, OfferSeat, OfferTable, OfferJoin) shows SWITCH TO TABLE 14, SEAT 2? at an empty table or JOIN
--     TABLE 14, SEAT 2? where others sit, with KEEP TABLE 12, SEAT 3 (PlaceWords.seatCard, offerCard). SWITCH or JOIN
--     asks the server to move the place there (Remotes.<Remote>, (SwitchAction, seat)); KEEP, or CardTimeout with no
--     choice, leaves it and shows the note. Leaving the chair closes the card;
--   the switch note: the label reading YOUR PLACE IS TABLE 12, SEAT 3 (PlaceWords.note), the shared pin glyph
--     (HudIcons pin, IconSmall) before its words, over the chair's place (at
--     another table, its OfferMat), as the place's line shows (the lit place); straight away in a chair where another
--     diner's place is;
--   the taken note: with no place at the table, settling in a chair where another diner's place is (the server's
--     TakenMat and TakenMatSize on the Player, Kit.Food.Place), the same label reading SOMEONE'S PLACE (TakenText) with
--     the pin over that place's mat, with no lit place (they have none);
--   the way-back disc: while they are away, a small black-glass disc with a brass rim and their seat number, DiscLift
--     over the top of their place's chair, above its back (the chair's far side from the grill), captioned WAY BACK
--     (WayBackText) under it;
--   the away timer: AwayTimer's ring round the way-back disc and its screen-edge copy (started and stopped here with
--     the disc);
--   the tablets (item 32): a table tablet's menu prompt (Kit.Food.Table.PromptName) shows only at the table of their
--     place, or at the table the host desk holds for them on their way (brief 29, the Player attribute
--     Kit.Party.LedAttribute): every other one's MaxActivationDistance is 0 on this client, put back when it is theirs
--     (the server refuses the press too). A tablet place's (the bars', Kit.Food.Table.TabletPlaceTag) is left to the
--     server's seated rule.
-- The brass label glass is Kit.Display's world label (Glass at LabelGlassTransparency, a LabelFrame hairline). The
-- connections last as long as this script, except
-- the Dine folder's and the character's, each dropped when a new one replaces it.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.PlaceClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- the modules and instances this script finds by name (their one definition here)
local NAMES = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	PlayerFolder = "DalbitPlayer",
	HudText = "HudText",
	SettingsRules = "SettingsRules",
	AwayTimer = "AwayTimer",
	PlaceWords = "PlaceWords",
	PlaceCard = "PlaceCard",
	HudChips = "HudChips",
	HudNames = "HudNames",
	HudIcons = "HudIcons",
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
	SeatPart = "SeatPart",
	Label = "DalbitPlaceLabel",
	Disc = "DalbitPlaceDisc",
	Caption = "DalbitPlaceCaption",
	Line = "DalbitPlaceLine",
	Link = "DalbitPlaceLink",
	Canvas = "Canvas",
})

local folder = script.Parent
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type SettingsRulesT = typeof(require(ReplicatedStorage.DalbitPlayer.SettingsRules))
type AwayTimerT = typeof(require(script.Parent.AwayTimer))
type PlaceWordsT = typeof(require(script.Parent.PlaceWords))
type PlaceCardT = typeof(require(script.Parent.PlaceCard))
type HudChipsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
type HudNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.HudNames))
type HudIconsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
local player = Players.LocalPlayer
local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local playerFolder = ReplicatedStorage:WaitForChild(NAMES.PlayerFolder)
local HudText = require(playerFolder:WaitForChild(NAMES.HudText)) :: HudTextT
local SettingsRules = require(playerFolder:WaitForChild(NAMES.SettingsRules)) :: SettingsRulesT
local AwayTimer = require(folder:WaitForChild(NAMES.AwayTimer)) :: AwayTimerT
local PlaceWords = require(folder:WaitForChild(NAMES.PlaceWords)) :: PlaceWordsT
local PlaceCard = require(folder:WaitForChild(NAMES.PlaceCard)) :: PlaceCardT
local HudChips = require(playerFolder:WaitForChild(NAMES.HudChips)) :: HudChipsT
local HudNames = require(playerFolder:WaitForChild(NAMES.HudNames)) :: HudNamesT
local HudIcons = require(playerFolder:WaitForChild(NAMES.HudIcons)) :: HudIconsT

local P, T, E = Kit.Food.Place, Kit.Food.Table, Kit.Food.Eat
local D = Kit.Display
local remote = folder:WaitForChild(Kit.Food.Menu.RemotesName):WaitForChild(P.Remote) :: RemoteEvent
local playerGui = player:WaitForChild(NAMES.PlayerGui)
local CENTRE = 0.5
local CLEAR = 1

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
-- the world label's black glass in its brass hairline frame (Kit.Display's world label)
local function brassGlass(inst: GuiObject)
	inst.BackgroundColor3 = D.Glass
	inst.BackgroundTransparency = D.LabelGlassTransparency
	inst.BorderSizePixel = 0
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = D.LabelFrame
	edge.Thickness = D.Hairline
	edge.Parent = inst
end
-- an in-world text filling `parent`, one row, centred unless told otherwise
local function worldWords(parent: Instance, text: string, size: string, role: string, align: Enum.TextXAlignment?)
	local words =
		HudText.new("TextLabel", parent, { text = text, size = size, role = role, face = HudText.Face.World }) :: TextLabel
	words.Size = UDim2.fromScale(1, 1)
	words.TextXAlignment = if align ~= nil then align else Enum.TextXAlignment.Center
	return words
end

-- A world label: a BillboardGui on a client Attachment at `at`, `w` by `h` studs, holding a CanvasGroup of design px
-- (`designH` tall, `w` / `h` as wide) scaled to it; returns the canvas, the billboard and the attachment. The fit's
-- connection is the billboard's own, so it goes with it.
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
	board.Parent = playerGui
	local designW = designH * w / h
	local canvas = Instance.new("CanvasGroup")
	canvas.Name = NAMES.Canvas
	canvas.Size = UDim2.fromOffset(designW, designH)
	canvas.BackgroundTransparency = CLEAR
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

-- a thin anchored part of the world displays, never in the way (no collisions, queries, touches or shadows), clear
-- until faded in
local function thinPart(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = material
	part.Color = color
	part.Transparency = CLEAR
	part.Size = size
	part.CFrame = at
	part.Parent = workspace
	return part
end

-- ---------------------------------------------------------------- the dining state
local dine: Folder? = nil
local function attr(name: string): any
	local d = dine
	return if d ~= nil then d:GetAttribute(name) else nil
end
local function refOf(name: string): Instance?
	local d = dine
	local ref = if d ~= nil then d:FindFirstChild(name) else nil
	return if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
end
-- a seat of the place's table: its numbered entry (ObjectValue), or nil
local function entryOf(seat: Instance?): ObjectValue?
	local d = dine
	local seats = if d ~= nil then d:FindFirstChild(P.SeatsFolder) else nil
	if seat == nil or seats == nil then
		return nil
	end
	for _, v in seats:GetChildren() do
		if v:IsA("ObjectValue") and v.Value == seat then
			return v
		end
	end
	return nil
end
local function placeSeat(): Instance?
	return refOf(P.PlaceRef)
end
local function seatPart(): Instance?
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(NAMES.Humanoid) else nil
	return if humanoid ~= nil and humanoid:IsA("Humanoid") then humanoid.SeatPart else nil
end
local function matOf(entry: ObjectValue?): (any, any)
	if entry == nil then
		return nil, nil
	end
	return entry:GetAttribute(P.MatAttribute), entry:GetAttribute(P.MatSizeAttribute)
end

-- ---------------------------------------------------------------- the label
type Shown = { board: BillboardGui, anchor: Attachment, link: BasePart? }
local label: Shown? = nil
local function dropLabel()
	local l = label
	if l ~= nil then
		l.board:Destroy()
		l.anchor:Destroy()
		if l.link ~= nil then
			l.link:Destroy()
		end
		label = nil
	end
end
-- the brass hairline from the mat's near edge (HairlineLift over its top) up to the label's foot
local function linkPart(mat: CFrame, size: Vector3, footY: number): BasePart
	local w = P.HairlineWidth
	local edge = (mat * CFrame.new(0, P.HairlineLift, size.Z / 2)).Position
	local tall = math.max(w, footY - edge.Y)
	local at = CFrame.new(edge + Vector3.new(0, tall / 2, 0))
	return thinPart(NAMES.Link, Vector3.new(w, tall, w), at, P.FrameColor, Enum.Material.SmoothPlastic)
end
-- fades a shown label (its canvas and its link) in, holds it, fades it out and drops it
local function fadeLabel(mine: Shown, canvas: CanvasGroup)
	local link = mine.link
	TweenService:Create(canvas, TweenInfo.new(P.LabelFadeIn), { GroupTransparency = 0 }):Play()
	if link ~= nil then
		TweenService:Create(link, TweenInfo.new(P.LabelFadeIn), { Transparency = P.LinkTransparency }):Play()
	end
	task.delay(P.LabelFadeIn + P.LabelHold, function()
		if label ~= mine then
			return
		end
		TweenService:Create(canvas, TweenInfo.new(P.LabelFadeOut), { GroupTransparency = CLEAR }):Play()
		if link ~= nil then
			TweenService:Create(link, TweenInfo.new(P.LabelFadeOut), { Transparency = CLEAR }):Play()
		end
		task.delay(P.LabelFadeOut, function()
			if label == mine then
				dropLabel()
			end
		end)
	end)
end
-- the label `text` over the near edge of a mat (its centre and size), with the pin glyph before it when `pin`; fades
-- in, holds, fades out
local function showLabelAt(mat: any, size: any, text: string, pin: boolean?)
	dropLabel()
	if typeof(mat) ~= "CFrame" or typeof(size) ~= "Vector3" then
		warn("PlaceClient: no mat to show " .. text .. " over")
		return
	end
	local at = (mat * CFrame.new(0, P.LabelLift, size.Z / 2)).Position
	-- the text's row is a chip's row LabelHeight studs tall, inside the card's padding (PanelPadding round it); at least
	-- LabelWidth wide, wider for a longer text so it is never squeezed
	local studs = P.LabelHeight / D.ChipHeight -- studs per design px
	local designH = D.ChipHeight + 2 * D.PanelPadding
	local glyphW = if pin == true then D.IconSmall + D.RowGap else 0
	local textW = HudText.width(text, HudText.Size.Chip, nil, HudText.Face.World)
	local fitW = math.ceil((glyphW + textW + 2 * D.PanelPadding) / D.Unit) * D.Unit
	local designW = math.max(P.LabelWidth / studs, fitW)
	local canvas, board, anchor = worldLabel(at, designW * studs, designH * studs, designH, NAMES.Label)
	brassGlass(canvas)
	corner(canvas, UDim.new(0, D.CornerRadius))
	pad(canvas, D.PanelPadding, D.PanelPadding)
	if pin == true then
		-- the pin and the words as one row, centred in the label: the pin RowGap before the words
		local row = Instance.new("Frame")
		row.BackgroundTransparency = CLEAR
		row.BorderSizePixel = 0
		row.AnchorPoint = Vector2.new(CENTRE, CENTRE)
		row.Position = UDim2.fromScale(CENTRE, CENTRE)
		row.Size = UDim2.new(0, glyphW + textW, 1, 0)
		row.Parent = canvas
		local glyph = HudIcons.new(row, HudIcons.Name.pin, { size = HudNames.IconSize.S })
		glyph.AnchorPoint = Vector2.new(0, CENTRE)
		glyph.Position = UDim2.fromScale(0, CENTRE)
		local words = worldWords(row, text, HudText.Size.Chip, HudText.Role.Primary, Enum.TextXAlignment.Left)
		words.Position = UDim2.fromOffset(glyphW, 0)
		words.Size = UDim2.new(1, -glyphW, 1, 0)
	else
		worldWords(canvas, text, HudText.Size.Chip, HudText.Role.Primary)
	end
	canvas.GroupTransparency = CLEAR
	local link = linkPart(mat, size, at.Y - designH * studs * CENTRE)
	local mine: Shown = { board = board, anchor = anchor, link = link }
	label = mine
	fadeLabel(mine, canvas)
end

-- the label over the mat of `entry`'s seat (a seat of the place's table)
local function showLabel(entry: ObjectValue?, text: string, pin: boolean?)
	local mat, size = matOf(entry)
	showLabelAt(mat, size, text, pin)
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
	local mat, size = matOf(entryOf(placeSeat()))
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
	local sides = {
		{ 0, size.Z / 2, size.X + w, w },
		{ 0, -size.Z / 2, size.X + w, w },
		{ size.X / 2, 0, w, size.Z + w },
		{ -size.X / 2, 0, w, size.Z + w },
	}
	for _, side in sides do
		local at = base * CFrame.new(side[1], 0, side[2])
		table.insert(lines, thinPart(NAMES.Line, Vector3.new(side[3], w, side[4]), at, D.Led, Enum.Material.Neon))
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
			TweenService:Create(part, TweenInfo.new(P.LabelFadeOut), { Transparency = CLEAR }):Play()
		end
	end)
end

-- ---------------------------------------------------------------- the away timer
local awayTimer = AwayTimer.new({
	kit = Kit,
	player = player,
	gui = playerGui,
	worldLabel = worldLabel,
	brassGlass = brassGlass,
	corner = corner,
})

-- ---------------------------------------------------------------- the way-back disc
local disc: { Shown } = {} -- the disc and its caption
local function dropDisc()
	awayTimer.stop()
	for _, shown in disc do
		shown.board:Destroy()
		shown.anchor:Destroy()
	end
	table.clear(disc)
end
-- a point DiscLift over the top of the seat's chair, above its back: the chair's furthest reach from the grill along the
-- place (its mat's axis), a disc's radius in
local function overChair(seat: BasePart): Vector3
	local mat = matOf(entryOf(seat))
	local away = if typeof(mat) == "CFrame" then -mat.LookVector else Vector3.zero
	away = Vector3.new(away.X, 0, away.Z)
	local chair = seat.Parent
	local at, size = seat.CFrame, seat.Size
	if chair ~= nil and chair:IsA("Model") then
		at, size = chair:GetBoundingBox()
	end
	local top = at.Position.Y + size.Y / 2
	local reach = 0
	if away.Magnitude > 0 then
		away = away.Unit
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local point = (at * CFrame.new(sx * size.X / 2, 0, sz * size.Z / 2)).Position
				reach = math.max(reach, (point - seat.Position):Dot(away))
			end
		end
	end
	local back = seat.Position + away * math.max(0, reach - P.DiscSize / 2)
	return Vector3.new(back.X, top + P.DiscLift, back.Z)
end

-- WAY BACK under the disc: its row LabelHeight design px at the disc's scale, RowGap under the disc's rim
local function caption(above: Vector3)
	local studs = P.DiscSize / D.ButtonSize -- studs per design px of the disc
	local designH = D.LabelHeight
	local textW = HudText.width(P.WayBackText, HudText.Size.Label, nil, HudText.Face.World)
	local designW = math.ceil((textW + 2 * D.RowGap) / D.Unit) * D.Unit
	local drop = P.DiscSize * CENTRE + (D.RowGap + designH * CENTRE) * studs
	local at = above - Vector3.new(0, drop, 0)
	local canvas, board, anchor = worldLabel(at, designW * studs, designH * studs, designH, NAMES.Caption)
	worldWords(canvas, P.WayBackText, HudText.Size.Label, HudText.Role.Secondary)
	table.insert(disc, { board = board, anchor = anchor })
end

local function drawDisc()
	dropDisc()
	local d = dine
	local seat = placeSeat()
	local n = attr(P.SeatAttribute)
	if d == nil or attr(P.AwayAttribute) ~= true or seat == nil or not seat:IsA("BasePart") or type(n) ~= "number" then
		return
	end
	local above = overChair(seat)
	local canvas, board, anchor = worldLabel(above, P.DiscSize, P.DiscSize, D.ButtonSize, NAMES.Disc)
	brassGlass(canvas)
	corner(canvas, UDim.new(CENTRE, 0))
	worldWords(canvas, tostring(n), HudText.Size.Chip, HudText.Role.Primary)
	table.insert(disc, { board = board, anchor = anchor })
	caption(above)
	awayTimer.start(above, n, d)
end

-- ---------------------------------------------------------------- the switch card (item 29)
type Open = { seat: Instance, epoch: number }
local open: Open? = nil
local epoch = 0
-- the card's words (PlaceWords.Card) and the card itself (PlaceCard.Card), made below once its choices' handlers exist
type CardWords = { ask: string, yes: string, keep: string, join: boolean }
local card: { show: (CardWords) -> (), hide: () -> (), destroy: () -> () }? = nil
local function closeCard()
	open = nil
	if card ~= nil then
		card.hide()
	end
end
-- the offer's seat at another table (item 38), while the player sits on it
local function offerSeat(): Instance?
	return refOf(P.OfferRef)
end
-- the note over the chair's place (YOUR PLACE IS TABLE 12, SEAT 3), and the place's line with it
local function keepNote(chair: Instance)
	local words = PlaceWords.note(P, attr(P.TableAttribute), attr(P.SeatAttribute))
	if words == nil then
		return
	end
	local entry = entryOf(chair)
	if entry ~= nil then
		showLabel(entry, words, true)
	elseif chair == offerSeat() then
		showLabelAt(attr(P.OfferMatAttribute), attr(P.OfferMatSizeAttribute), words, true)
	end
	glow()
end
local function keep()
	local o = open
	closeCard()
	if o ~= nil and seatPart() == o.seat then
		keepNote(o.seat)
	end
end
local function yes()
	local o = open
	closeCard()
	if o ~= nil and seatPart() == o.seat then
		remote:FireServer(P.SwitchAction, o.seat)
	end
end
card = PlaceCard.new(playerGui, Kit, {
	HudText = HudText,
	SettingsRules = SettingsRules,
	choice = PlaceCard.chips(HudChips, HudNames),
	onYes = yes,
	onKeep = keep,
})
local function openCard(chair: Instance, words: CardWords)
	epoch += 1
	local mine: Open = { seat = chair, epoch = epoch }
	open = mine
	if card ~= nil then
		card.show(words)
	end
	task.delay(P.CardTimeout, function()
		if open == mine then
			keep()
		end
	end)
end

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
	while node ~= nil and node ~= workspace do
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
	return if food ~= nil then food:FindFirstChild(T.TabletsFolder) else nil
end
-- the tables whose tablet is theirs: their place's, and the one the host desk holds for them (brief 29)
local function mineKeys(): (any, any)
	return attr(P.KeyAttribute), player:GetAttribute(Kit.Party.LedAttribute)
end
local function sortPrompt(prompt: Instance, mine: any, led: any, places: { [string]: boolean })
	if not prompt:IsA("ProximityPrompt") or prompt.Name ~= T.PromptName then
		return
	end
	local key = tabletKey(prompt)
	local shown = key == nil or key == mine or key == led or places[key] == true
	local own = kept[prompt]
	if shown and own ~= nil then
		prompt.MaxActivationDistance = own
		kept[prompt] = nil
	elseif not shown and own == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end
local function sortTablets()
	local root = tabletsRoot()
	local mine, led = mineKeys()
	local places = placeKeys()
	if root ~= nil then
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
local rootAdded: RBXScriptConnection? = nil
local function watchTablets()
	local root = tabletsRoot()
	if root ~= nil and root ~= watchedRoot then
		watchedRoot = root
		if rootAdded ~= nil then
			rootAdded:Disconnect()
		end
		rootAdded = root.DescendantAdded:Connect(function(d)
			-- a tablet's model is filled after it arrives: sorted once it has its key
			local mine, led = mineKeys()
			task.defer(sortPrompt, d, mine, led, placeKeys())
		end)
	end
	sortTablets()
end
local _workspaceAdded = workspace.DescendantAdded:Connect(function(d)
	if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then
		task.defer(watchTablets)
	end
end)
local _placeTagged = CollectionService:GetInstanceAddedSignal(T.TabletPlaceTag):Connect(sortTablets)
local _ledChanged = player:GetAttributeChangedSignal(Kit.Party.LedAttribute):Connect(sortTablets)

-- ---------------------------------------------------------------- the taken note
-- another diner's place the player sits on with none of their own (the server's TakenMat, written after its size)
local function onTaken()
	local mat = player:GetAttribute(P.TakenMatAttribute)
	if mat ~= nil then
		showLabelAt(mat, player:GetAttribute(P.TakenMatSizeAttribute), P.TakenText, true)
	end
end
local _takenChanged = player:GetAttributeChangedSignal(P.TakenMatAttribute):Connect(onTaken)
onTaken()

-- ---------------------------------------------------------------- following the Dine folder and the chair
local shownKey: any = nil -- the table the first-sit label was shown for
local shownSeat: any = nil
local function onPlace()
	drawLines()
	drawDisc()
	sortTablets()
	local key, n = attr(P.KeyAttribute), attr(P.SeatAttribute)
	if key == nil or n == nil then
		return
	end
	local chair = seatPart()
	if chair ~= nil and chair == placeSeat() and (key ~= shownKey or n ~= shownSeat) then
		-- a first sit at this table, or a SWITCH: the label over the place, and the place's line with it
		local words = PlaceWords.label(P, attr(P.TableAttribute), n)
		if words ~= nil then
			showLabel(entryOf(chair), words)
			glow()
		end
	end
	shownKey, shownSeat = key, n
end
local function onChair()
	local chair = seatPart()
	local o = open
	if o ~= nil and o.seat ~= chair then
		closeCard()
	end
	if chair == nil or dine == nil then
		return
	end
	local mine = placeSeat()
	local entry = entryOf(chair)
	local n = if entry ~= nil then tonumber(entry.Name) else nil
	local from = attr(P.SeatAttribute)
	if entry == nil or n == nil or type(from) ~= "number" or mine == nil or chair == mine then
		return
	end
	if entry:GetAttribute(P.HeldAttribute) == true then
		keepNote(chair) -- another diner's place is there: theirs stays, and the note says where
	else
		openCard(chair, PlaceWords.seatCard(P, n, from))
	end
end
-- a seat at another table (item 38): the server's offer, once they have settled in it
local function onOffer()
	local chair = offerSeat()
	local n = attr(P.OfferSeatAttribute)
	local o = open
	if chair == nil or type(n) ~= "number" or seatPart() ~= chair or (o ~= nil and o.seat == chair) then
		return
	end
	if attr(P.OfferHeldAttribute) == true then
		keepNote(chair)
		return
	end
	local keepWords = PlaceWords.keep(P, attr(P.TableAttribute), attr(P.SeatAttribute))
	if keepWords == nil then
		warn("PlaceClient: an offer with no place of theirs to keep; no card")
		return
	end
	local offer = { name = attr(P.OfferTableAttribute), seat = n, join = attr(P.OfferJoinAttribute) == true }
	openCard(chair, PlaceWords.offerCard(P, offer, keepWords))
end

local dineChanged: RBXScriptConnection? = nil
local function onDineAttribute(name: string)
	if name == P.SeatAttribute or name == P.KeyAttribute then
		onPlace()
	elseif name == P.OfferSeatAttribute then
		onOffer()
	elseif name == P.AwayAttribute or name == P.AwaySinceAttribute then
		drawDisc()
		-- back in their own chair after being away: the place's line shows again, once
		if name == P.AwayAttribute and attr(P.AwayAttribute) ~= true and seatPart() == placeSeat() then
			glow()
		end
	end
end
local function setDine(d: Instance?)
	if dineChanged ~= nil then
		dineChanged:Disconnect()
		dineChanged = nil
	end
	local now: Folder? = if d ~= nil and d:IsA("Folder") then d else nil
	dine = now
	if now == nil then
		dropLines()
		dropDisc()
		closeCard()
		shownKey, shownSeat = nil, nil
		sortTablets()
		return
	end
	dineChanged = now.AttributeChanged:Connect(onDineAttribute)
	onPlace()
end
local _childAdded = player.ChildAdded:Connect(function(c)
	if c.Name == P.DineFolder then
		setDine(c)
	end
end)
local _childRemoved = player.ChildRemoved:Connect(function(c)
	if c == dine then
		setDine(nil)
	end
end)

local seatChanged: RBXScriptConnection? = nil
local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild(NAMES.Humanoid) :: Humanoid
	if seatChanged ~= nil then
		seatChanged:Disconnect()
	end
	seatChanged = humanoid:GetPropertyChangedSignal(NAMES.SeatPart):Connect(function()
		-- the server's pass follows the sit within Kit.Food.Table.Tick; the card reads the folder as it stands now
		onChair()
		onPlace()
	end)
end
local character = player.Character
if character ~= nil then
	task.spawn(watchCharacter, character)
end
local _characterAdded = player.CharacterAdded:Connect(watchCharacter)

setDine(player:FindFirstChild(P.DineFolder))
watchTablets()
