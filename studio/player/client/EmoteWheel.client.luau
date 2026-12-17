--!strict
-- The emote wheel (phase 5q; the HUD spec's panel 06): a radial menu of the non-dance emotes, the 6a gestures a player
-- can use and Roblox's default ones, opened by the EMOTE edge disc (touch, mouse) or Kit.Emotes.Key and drawn from
-- the values ServerScriptService.DalbitPlayer.Emotes publishes on ReplicatedStorage.DalbitPlayer.Emotes (Kit.Emotes: the
-- List and Groups as JSON; only the List's entries on a Groups page), read through DanceClient by EmoteNames.Attr's
-- names. Every dance, the paired Jumpstyle and the glowsticks are the DANCE panel's (DanceHud), not the wheel's (brief
-- 18 item 34). The shop's emotes (decision 25) are on a page of their own after Kit.Emotes' (Kit.MoonPanel's EmotePage,
-- MOON), each listed whether the player owns it or not: one the player may not use
-- (ReplicatedStorage.DalbitPlayer.ProfileState.playable: not owned and not STAFF, or no profile yet) shows dimmed, the
-- lock icon over its price, and a press on it closes the wheel and opens the MOON panel's SHOP at that item
-- (ProfileState.openShop); the wheel redraws on each State (ProfileState.changed), and an emote the player can no
-- longer use stops.
-- Wheel. A round glass disc (HudText's Panel plate), centred, drawn in px at Kit.Display.ReferenceHeight under a
-- UIScale at the HUD scale (SettingsRules.scale), its geometry Kit.Emotes' (Wheel for the gestures and POSES pages,
-- ShopWheel for the MOON page; studio/player/client/Wheel.luau works out every place): MaxSlices slots round the hub, slot 1 straight up and
-- the rest clockwise, a hairline spoke (HudLines' rule) between neighbours. A page's slices fill its first slots, each a
-- round chip (Kit.Display's Button face at ButtonTransparency, a ring in HudText's ring roles) holding its line icon
-- (HudIcons, Kit.Emotes.Icons by its anim key or default emote, PoseIcon for a pose, LockIcon over the price for a
-- locked shop emote) over its name on the wheel (EmotePages.wheelName: a short name from Kit.Emotes.ShortNames or
-- SeatPoses.Short where it has one; HudText, on one row inside the chip's ChipLabelInset: at the Label size, or, still
-- too long, shrunk just enough to fit, never below ChipNameMinTextSize; HudLayout.fitText); the other slots are empty, a
-- dashed ring of short rules. A chip is Rest (ring Rest, icon and name Secondary), Lit (the slot the pointer is on and
-- the emote or pose playing: ring Lit, Primary) or Unavailable (a locked emote or an unready pose: ring and text
-- Disabled). One group shows at a time; the hub (Kit.Display's PlateSolid face, its own ring) shows the group's name over
-- its page counter (Kit.Emotes.PageFormat, "1 / 2"), and a press on it steps to the next page (EmotePages.step). While
-- the wheel is open, Kit.Emotes.PageBackKey and PageNextKey (Q, E) turn its page back and on, bound through
-- ContextActionService one step over Roblox's High priority and sunk, ahead of any action bound to them at a lower
-- priority; on a keyboard, with more than one page, their hint stands SectionGap under the wheel: the two keys' caps
-- (HudChips.key) and PageHint (Secondary, the Label size), RowGap apart. A press or tap anywhere in a slot's wedge
-- (Wheel.index by angle) plays that slot's emote and closes the wheel; pressing the one playing stops it; a press on an
-- empty slot or outside the wheel, the disc or the key again closes it. Hover lights a slot under the mouse and lifts the hub's ring
-- (HoverRingTransparency). Gamepads reach the disc and the hub through Roblox's GUI selection.
-- Layers. The open wheel and its sheet stand in a ScreenGui of their own (EmoteNames.Gui.SheetScreen) at
-- Kit.Emotes.SheetDisplayOrder, one step under the house HUDs, and the EMOTE disc in the HUDs' (Kit.Emotes.DisplayOrder):
-- every other HUD stands over the sheet and takes its own press (another disc's panel opening closes the wheel), and a
-- press on empty screen reaches the sheet and closes it. While the wheel shows it publishes the wheel's disc's box
-- (EdgeBox; not the full-screen sheet's), so the tools' hotbar keeps clear of it, and holds the free mouse
-- (HudModal.shared, under its EdgeSelf), so first person can point at a slot.
-- Disc. An EdgeDisc (Kit.Emotes.ButtonIcon, its hover label ButtonLabel) at the right edge, at its place in
-- Kit.Display.EdgeButtons among the discs the player has (EdgeSlot: above SETTINGS, STAFF when present, and DANCE),
-- sized in screen px with the viewport as the dance HUD's; lit while the wheel is open.
-- Playing. On the local character's Animator, so it replicates as the player's own: a custom emote (a Kit.Npc.Anim id)
-- or a default one (an Animation under the Animate script's StringValue of its name, one picked when it has several;
-- skipped when there is none) is loaded once and played at Priority, looped as the List says, once its animation has
-- arrived (DancePlay.loaded: its track's Length, waited on at most LoadWait seconds, so a once-off emote's first play
-- runs whole), so every emote ends the same way (Humanoid:PlayEmote only knows the HumanoidDescription's emotes, so the
-- default ones are not played by it). One emote at a time. It ends when the character's flat root speed is over
-- StopSpeed, when its Humanoid enters a StopStates state, when it finishes, or at respawn.
-- The server is told the emote playing (DanceClient's Emote remote: its anim key or default emote, nil when none, once
-- per change; a pick over a playing emote reports the new one only), so it puts food away meanwhile (brief 37 answer
-- 87). CHEERS TO ALL (the published CheersEmote) asks the server first (Cheers): reply Glass, a drink is out and the
-- food's toast raises the real glass, so nothing plays here; Empty, the emote plays as above (answer 88).
-- Seated poses (brief 34). While the character sits on any seat the wheel shows the pose page instead of the emote
-- pages (the hub names it, reads "1 / 1" and doesn't step): ReplicatedStorage.DalbitPlayer.SeatPosePlayer's page, its
-- poses played and ended by it (SeatPoseRules), apart from the emotes; a pose not uploaded yet (id 0) or picked while
-- holding something shows dimmed, and a press on it leaves the wheel open. The open wheel redraws as the character
-- sits, stands or picks something up.
-- Values: the published ones (EmoteNames.Attr) for the protocol, the disc and playing; the wheel's drawing values
-- from the client's Kit (ReplicatedStorage.DalbitShared.Kit: Kit.Emotes' Wheel, ShopWheel and Icons are tables, which
-- the Configuration doesn't carry), and every look value Kit.Display's through HudLook and HudText.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.EmoteWheel. Mirror of
-- studio/player/client/EmoteWheel.client.luau in the project folder.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local player = Players.LocalPlayer
local folder = script.Parent
local LatestReply = require("../DalbitShared/LatestReply")
local PlayerNames = require("./PlayerNames")
local N = require("./EmoteNames")
local ROBLOX, GUI, SHARED = PlayerNames.Roblox, N.Gui, PlayerNames.Shared
local DanceClient = require("./DanceClient")
local dance = DanceClient.open(folder)
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local display = ReplicatedStorage:WaitForChild(P.Display)
local Wheel = require("./Wheel")
local EdgeSlot = require("./EdgeSlot")
local EdgeBox = require("./EdgeBox")
local EdgeDisc = require("./EdgeDisc")
local HudText = require("./HudText")
local HudLook = require("./HudLook")
local HudLayout = require("./HudLayout")
local HudViewport = require("./HudViewport")
local HudNames = require("./HudNames")
local HudIcons = require("./HudIcons")
local HudLines = require("./HudLines")
local HudChips = require("./HudChips")
local SettingsRules = require("./SettingsRules")
local EmotePages = require("./EmotePages")
local ProfileState = require("./ProfileState")
local DancePlay = require("./DancePlay")
local SeatPosePlayer = require("./SeatPosePlayer")
local HudModal = require("./HudModal")

local E = Kit.Emotes
local LOOK, STATE, ROLE, RING = HudLook.Name, HudNames.State, HudText.Role, HudText.RingRole

-- a warning naming the module, once per reason
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn("EmoteWheel: " .. reason)
	end
end

local function cfg(name: string): any
	return dance.config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end

-- the script's own connections (the GUI's, the inputs', the profile's, the character events'): they last as long as the
-- LocalPlayer does, and the script's Destroying disconnects them (below)
local scriptConnections: { RBXScriptConnection } = {}
local function keep(connection: RBXScriptConnection)
	table.insert(scriptConnections, connection)
end

-- ---------------------------------------------------------------- the pages
-- a slice and a page as EmotePages splits the published List (EmoteList's slices)
type Slice = { [string]: any }
type Page = { group: { key: string, name: string }, slices: { Slice } }

-- one page per group that has slices, in the Groups' order (the DANCE panel's tabs are not pages: EmotePages)
local pages: { Page } = {}
local published = EmotePages.split(dance.list, dance.groups)
for _, page in published do
	if #page.slices > 0 then
		table.insert(pages, page)
	end
end
if #pages == 0 then
	warnOnce("no page of the published emotes has a slice, so no wheel")
	return
end

-- ---------------------------------------------------------------- the look
local SLOTS: number = E.MaxSlices
local SHOP_PAGE: string = Kit.MoonPanel.EmotePage
local ICONS: { [string]: string } = E.Icons
local SHORT_NAMES: { [string]: string } = E.ShortNames
local RING_WIDTH, HAIRLINE = HudLook.number(LOOK.RingWidth), HudLook.number(LOOK.Hairline)
-- a chip state's ring and text roles (the icon takes the text's)
local RING_OF: { [HudNames.State]: string } =
	table.freeze({ [STATE.Rest] = RING.Rest, [STATE.Lit] = RING.Lit, [STATE.Unavailable] = RING.Disabled })
local TEXT_OF: { [HudNames.State]: string } =
	table.freeze({ [STATE.Rest] = ROLE.Secondary, [STATE.Lit] = ROLE.Primary, [STATE.Unavailable] = ROLE.Disabled })

-- each wheel's empty-slot dashes, worked out once
local dashesOf: { [Wheel.Geometry]: { Wheel.Bar } } = {}
for _, g in { E.Wheel, E.ShopWheel } do
	dashesOf[g] = Wheel.dashes(g.Slot, E.EmptyDashes, E.EmptyDashShare, RING_WIDTH)
end

-- a frame placed by a Bar (its centre from its parent's centre, its length, its rotation), `thickness` px across
local function placeBar(f: GuiObject, bar: Wheel.Bar, thickness: number, parent: Instance)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.new(0.5, bar.x, 0.5, bar.y)
	f.Size = UDim2.fromOffset(bar.length, thickness)
	f.Rotation = bar.rotation
	f.Parent = parent
end

-- a clear square frame `size` px across, centred `x`, `y` px from its parent's centre
local function square(size: number, x: number, y: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.new(0.5, x, 0.5, y)
	f.Size = UDim2.fromOffset(size, size)
	return f
end

-- children stacked down the middle of a frame, `gap` px apart, centred together
local function stack(f: GuiObject, gap: number)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = f
end

-- A slot's chip: its icon (or nil when Kit.Emotes names none) over its name, both in the state's roles.
type Chip = { root: Frame, ring: UIStroke, icon: Frame?, label: TextLabel }

local function chipState(c: Chip, state: HudNames.State)
	HudText.ringRole(c.ring, RING_OF[state])
	HudText.role(c.label, TEXT_OF[state])
	if c.icon ~= nil then
		HudIcons.tint(c.icon, TEXT_OF[state])
	end
end

-- a chip name's width at the Label size (HudText.width, which yields and never raises: past its tries it estimates and
-- warns), measured once per name
local nameWidths: { [string]: number } = {}
local function nameWidth(words: string): number
	local known = nameWidths[words]
	if known ~= nil then
		return known
	end
	local width = HudText.width(words, HudText.Size.Label)
	nameWidths[words] = width
	return width
end

-- the name's text size on one row inside its box `room` px wide (HudLayout.fitText from the Label size `px`, never
-- below ChipNameMinTextSize)
local function nameSize(words: string, room: number, px: number): number
	local width = nameWidth(words)
	local size, fits = HudLayout.fitText(width, room, px, E.ChipNameMinTextSize)
	if not fits then
		warnOnce("a chip name is wider than its chip at ChipNameMinTextSize, so it overhangs its box: " .. words)
	end
	return size
end

-- a round chip `g.Slot` across at x, y: the glass face, the Rest ring, `glyph` over `words` (one row, its size fitted)
local function chip(g: Wheel.Geometry, x: number, y: number, glyph: string?, words: string): Chip
	local root = square(g.Slot, x, y)
	root.BackgroundColor3 = HudLook.color(LOOK.Button)
	root.BackgroundTransparency = HudLook.number(LOOK.ButtonTransparency)
	HudLook.corner(root)
	stack(root, E.ChipIconGap)
	local icon: Frame? = nil
	if glyph ~= nil then
		local drawn = HudIcons.new(root, glyph, { size = HudNames.IconSize.M, role = ROLE.Secondary })
		drawn.LayoutOrder = 1
		icon = drawn
	end
	local label = HudText.new("TextLabel", nil, { text = words, size = HudText.Size.Label }) :: TextLabel
	local room, px = g.Slot - 2 * E.ChipLabelInset, label.TextSize
	local size = nameSize(words, room, px)
	if size ~= px then
		HudText.scale(label, size / px)
	end
	label.TextWrapped = false
	label.Size = UDim2.fromOffset(room, size)
	label.LayoutOrder = 2
	label.Parent = root
	local c = { root = root, ring = HudText.ring(root, RING.Rest), icon = icon, label = label }
	chipState(c, STATE.Rest)
	return c
end

-- an empty slot at x, y: a dashed ring of short rules
local function emptySlot(g: Wheel.Geometry, x: number, y: number): Frame
	local root = square(g.Slot, x, y)
	for _, bar in dashesOf[g] do
		placeBar(HudLines.rule(nil), bar, RING_WIDTH, root)
	end
	return root
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = GUI.Screen
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg(N.Attr.DisplayOrder)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the open wheel's own ScreenGui, one step under the house HUDs (Kit.Emotes.SheetDisplayOrder), so every other HUD's
-- disc and panel stands over its sheet and takes its own press
local sheetGui = Instance.new("ScreenGui")
sheetGui.Name = GUI.SheetScreen
sheetGui.ResetOnSpawn = false
sheetGui.DisplayOrder = E.SheetDisplayOrder
sheetGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- a full-screen sheet under the wheel: it takes the pointer's hover, press and tap, and a press outside the wheel
local sheet = HudText.new("TextButton")
sheet.Name = GUI.Sheet
sheet.Size = UDim2.fromScale(1, 1)
sheet.BackgroundTransparency = 1
sheet.Visible = false
sheet.ZIndex = 1
sheet.Parent = sheetGui

-- the wheel's disc, its px under the HUD scale (rescale sets it)
local disc = Instance.new("Frame")
disc.Name = GUI.Wheel
disc.AnchorPoint = Vector2.new(0.5, 0.5)
disc.Position = UDim2.fromScale(0.5, 0.5)
HudText.plate(disc, HudText.PlateRole.Panel)
HudLook.corner(disc)
disc.Visible = false
disc.ZIndex = 2
local wheelScale = Instance.new("UIScale")
wheelScale.Parent = disc
disc.Parent = sheetGui

-- the hub: the page's name over its counter, on the PlateSolid face with its own ring; a press steps the page
local hubButton = HudText.new("TextButton") :: TextButton
hubButton.Name = GUI.Hub
hubButton.AnchorPoint = Vector2.new(0.5, 0.5)
hubButton.Position = UDim2.fromScale(0.5, 0.5)
hubButton.BackgroundColor3 = HudLook.color(LOOK.PlateSolid)
hubButton.BackgroundTransparency = E.HubFillTransparency
hubButton.BorderSizePixel = 0
hubButton.ZIndex = 3
HudLook.corner(hubButton)
local hubRing = HudLook.stroke(hubButton, HudLook.color(LOOK.Led), E.HubRingTransparency, RING_WIDTH)
stack(hubButton, E.HubLineGap)
local hubName = HudText.new("TextLabel", nil, { size = HudText.Size.Label }) :: TextLabel
local hubPage = HudText.new("TextLabel", nil, { size = HudText.Size.Label, role = ROLE.Secondary }) :: TextLabel
for order, line in { hubName, hubPage } do
	line.Size = UDim2.new(1, 0, 0, HudLook.number(LOOK.LabelHeight))
	line.LayoutOrder = order
	line.ZIndex = 3
	line.Parent = hubButton
end
hubButton.Parent = disc

-- the page keys' hint under the wheel, SectionGap below its rim: their key caps (HudChips.key), then PageHint in the
-- Secondary role at the Label size, RowGap apart on one row; shown by showPage
local PAGE_BACK, PAGE_NEXT = Enum.KeyCode:FromName(E.PageBackKey), Enum.KeyCode:FromName(E.PageNextKey)
local pageHint = Instance.new("Frame")
pageHint.Name = GUI.PageHint
pageHint.AnchorPoint = Vector2.new(0.5, 0)
pageHint.Position = UDim2.new(0.5, 0, 1, HudLook.number(LOOK.SectionGap))
pageHint.Size = UDim2.new()
pageHint.AutomaticSize = Enum.AutomaticSize.XY
pageHint.BackgroundTransparency = 1
pageHint.Visible = false
local hintRow = Instance.new("UIListLayout")
hintRow.FillDirection = Enum.FillDirection.Horizontal
hintRow.VerticalAlignment = Enum.VerticalAlignment.Center
hintRow.SortOrder = Enum.SortOrder.LayoutOrder
hintRow.Padding = UDim.new(0, HudLook.number(LOOK.RowGap))
hintRow.Parent = pageHint
for order, key in { E.PageBackKey, E.PageNextKey } do
	HudChips.key(pageHint, key).root.LayoutOrder = order
end
local hintWords =
	HudText.new("TextLabel", nil, { text = E.PageHint, size = HudText.Size.Label, role = ROLE.Secondary }) :: TextLabel
hintWords.Size = UDim2.fromOffset(0, HudLook.number(LOOK.LabelHeight))
hintWords.AutomaticSize = Enum.AutomaticSize.X
hintWords.LayoutOrder = 3
hintWords.Parent = pageHint
pageHint.Parent = disc
if PAGE_BACK == nil or PAGE_NEXT == nil then
	warnOnce("Kit.Emotes' PageBackKey or PageNextKey is no KeyCode, so no key turns the page")
end

local EDGE, PRESENCE, SELF = look(LOOK.EdgeButtons), look(LOOK.EdgePresence), cfg(N.Attr.EdgeSelf)
local JUMP: string = look(LOOK.EdgeJumpAttribute) -- the touch jump button's box, which the discs stand over
local COVER: string = look(LOOK.EdgeCoverAttribute) -- the disc a panel covering the rail keeps (EdgeSlot.shows)
-- the one edge panel open at a time (EdgeSlot.panel, set below): the EMOTE disc and the key toggle the wheel
local edge: EdgeSlot.Panel
-- the EMOTE disc (EdgeDisc: Kit.Emotes.ButtonIcon, its hover label ButtonLabel), lit while the wheel is open, sized in
-- screen px by rescale; over the sheet, which leaves its presses to it
local edgeDisc = EdgeDisc.new(gui, {
	name = SELF,
	icon = E.ButtonIcon,
	label = cfg(N.Attr.ButtonLabel),
	onActivated = function()
		edge.toggle()
	end,
})
edgeDisc.root.AnchorPoint = Vector2.new(1, 0.5)
edgeDisc.root.ZIndex = 3

-- the disc's place among the right-edge discs: EdgeSlot puts it at its position in Kit.Display.EdgeButtons among the
-- discs present (Kit.Display.EdgePresence), on the screen under the topbar's inset at the HUD scale; re-placed when a
-- disc comes or goes and when the viewport does. The wheel takes the same scale.
local SPACING: SettingsRules.Sizes & EdgeSlot.Spacing = table.freeze({
	ReferenceHeight = cfg(N.Attr.ReferenceHeight),
	MinScale = cfg(N.Attr.MinScale),
	MaxScale = cfg(N.Attr.MaxScale),
	ScreenMargin = cfg(N.Attr.ScreenMargin),
	ButtonSize = cfg(N.Attr.ButtonSize),
	ButtonGap = cfg(N.Attr.ButtonGap),
	RowGap = cfg(N.Attr.RowGap),
	TargetSpacing = cfg(N.Attr.TargetSpacing),
})

local function rescale()
	local camera = workspace.CurrentCamera
	if camera == nil then
		warnOnce("no camera, so the wheel and its disc are scaled for ReferenceHeight")
	end
	local s = SettingsRules.scale(HudViewport.height(SPACING.ReferenceHeight), SPACING)
	wheelScale.Scale = s
	local jump = EdgeBox.read(player, JUMP, gui.AbsolutePosition)
	local jumpTop = if jump ~= nil then jump.y else nil
	local shown, safeRight = EdgeSlot.shown(player, PRESENCE), HudViewport.safeRight(gui)
	local slot = EdgeSlot.place(EDGE, SELF, shown, HudViewport.area(gui).Y, s, SPACING, jumpTop, safeRight)
	edgeDisc.root.Visible = slot ~= nil and EdgeSlot.shows(SELF, player:GetAttribute(COVER))
	if slot ~= nil then
		edgeDisc.root.Size = UDim2.fromOffset(slot.size, slot.size)
		edgeDisc.root.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
end
for _, c in EdgeSlot.watch(player, PRESENCE, rescale, JUMP, COVER) do
	keep(c)
end
keep(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
for _, c in HudViewport.watch(rescale) do
	keep(c)
end
local startCamera = workspace.CurrentCamera
if startCamera ~= nil then
	keep(startCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
else
	warnOnce("no camera at start, so the wheel's disc follows the screen's size but not the viewport's")
end

local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
sheetGui.Parent = playerGui
gui.Parent = playerGui
HudViewport.confine(sheetGui)
HudViewport.confine(gui)
rescale() -- the screen height is known once the gui is parented

-- ---------------------------------------------------------------- playing
-- Kit.Emotes' enum names, resolved once (a name Roblox lacks stops the script here, as indexing it would)
local function enumItem(enum: Enum, name: string): EnumItem
	local item = enum:FromName(name)
	assert(item ~= nil, "EmoteWheel: Kit.Emotes names no " .. tostring(enum) .. " " .. name)
	return item
end
local PRIORITY = enumItem(Enum.AnimationPriority, cfg(N.Attr.Priority)) :: Enum.AnimationPriority
local FADE = cfg(N.Attr.FadeTime)
local STOP_SPEED = cfg(N.Attr.StopSpeed)
local LOAD_WAIT = cfg(N.Attr.LoadWait)
local STOP_STATES: { [EnumItem]: boolean } = {}
for _, name in string.split(cfg(N.Attr.StopStates), ",") do
	STOP_STATES[enumItem(Enum.HumanoidStateType, name)] = true
end

local pageIndex = 1
local page = pages[1]
local hovered: number? = nil
local playing: Slice? = nil -- the slice playing, or nil
local current: AnimationTrack? = nil -- its track
local humanoid: Humanoid? = nil
local animator: Animator? = nil
local root: BasePart? = nil
local tracks: { [string]: AnimationTrack } = {} -- the emotes loaded on this character, by AnimationId
local connections: { RBXScriptConnection } = {} -- the bound character's

-- the seated poses (SeatPosePlayer): their page replaces the emote pages while the character sits
local poses = SeatPosePlayer.new(PRIORITY)

-- a slice the player may play: a pose ready to play, a free emote, or a shop emote they may use (ProfileState)
local function playable(slice: Slice): boolean
	if slice.pose ~= nil then
		return poses.ready(slice.pose)
	end
	return ProfileState.playable(slice)
end

-- the server's Emote and Cheers remotes (Kit.Emotes.RemoteEmote, RemoteCheers) and CHEERS TO ALL's key (CheersEmote)
local remotes = dance.remotes()
local CHEERS_EMOTE = dance.protocol.cheersEmote
local reported: string? = nil -- the emote last reported playing, nil when none

-- tells the server (Emote) the emote now playing, its anim key or default emote, or nil when none, on each change: it
-- puts food away while one plays
local function report(key: string?)
	if key ~= reported then
		reported = key
		remotes.emote:FireServer(key)
	end
end

-- the page's chips, by slot (a slot with no slice has none), and the wheel the page is drawn on
local chips: { [number]: Chip } = {}
local geometry: Wheel.Geometry = E.Wheel

local function refresh()
	for i, c in chips do
		local slice = page.slices[i]
		if not playable(slice) then
			chipState(c, STATE.Unavailable)
		else
			local posed = slice.pose ~= nil and slice.pose == poses.playing()
			chipState(c, if i == hovered or slice == playing or posed then STATE.Lit else STATE.Rest)
		end
	end
end

-- stops the emote's track without telling the server: a new pick reports what follows it, so food stays put away
-- from one emote to the next
local function stopTrack()
	local track = current
	current, playing = nil, nil
	if track ~= nil then
		track:Stop(FADE)
	end
end

-- ends the emote
local function stopEmote()
	stopTrack()
	report(nil)
	refresh()
end

-- the Animation a slice plays: a custom emote's (a Kit.Npc.Anim id), or a default emote's, one of the Animation
-- children of the StringValue named for it in the character's Animate script (none, or no Animate script: nil)
local function animationOf(slice: Slice, character: Instance): Animation?
	if slice.id ~= nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. slice.id
		return animation
	end
	local animate = character:FindFirstChild(ROBLOX.Animate)
	local entry = if animate ~= nil then animate:FindFirstChild(slice.emote) else nil
	local options: { Animation } = {}
	if entry ~= nil then
		for _, child in entry:GetChildren() do
			if child:IsA("Animation") then
				table.insert(options, child)
			end
		end
	end
	if #options == 0 then
		warnOnce("the character's Animate script has no " .. tostring(slice.emote) .. " animation, so it doesn't play")
		return nil
	end
	return options[math.random(#options)]
end

-- the track a slice plays on, loaded on first use (once per animation id) and looped as the List says
local function trackOf(slice: Slice, character: Instance, loader: Animator): AnimationTrack?
	local animation = animationOf(slice, character)
	if animation == nil then
		return nil
	end
	local loaded: AnimationTrack? = tracks[animation.AnimationId]
	local track: AnimationTrack
	if loaded ~= nil then
		track = loaded
	else
		track = loader:LoadAnimation(animation)
		track.Priority = PRIORITY
		tracks[animation.AnimationId] = track
	end
	track.Looped = slice.loop == true
	return track
end

local latest: {}? = nil -- the newest play call's token: an older call that yielded (LoadAnimation, the load's wait) in
-- between gives up
local asked: LatestReply.Stream<Slice> = LatestReply.new() -- CHEERS TO ALL waiting on the server's Cheers reply; a newer pick or a respawn clears it

-- plays a slice; the one before it stops. One that doesn't play (warned) reports no emote; one a newer pick or a
-- respawn took over reports nothing, as the newer one does
local function play(slice: Slice)
	LatestReply.clear(asked)
	stopTrack()
	refresh()
	local who, loader = humanoid, animator
	local character = if who ~= nil then who.Parent else nil
	if who == nil or loader == nil or character == nil then
		warnOnce("an emote picked with no character bound doesn't play")
		report(nil)
		return
	end
	-- no emote while seated, jumping, falling or dead: the states that end one
	if STOP_STATES[who:GetState()] == true then
		warnOnce("an emote picked while seated, jumping, falling or dead doesn't play")
		report(nil)
		return
	end
	local token = {}
	latest = token
	local track = trackOf(slice, character, loader)
	-- a newer pick or a respawn while it loaded takes over: this one is no longer wanted
	if latest ~= token or humanoid ~= who then
		return
	elseif track == nil then
		report(nil) -- no animation for it (animationOf warned)
		return
	end
	if not DancePlay.loaded(track, LOAD_WAIT) then
		warnOnce("an emote's animation did not load within LoadWait, so it plays as it loads")
	end
	if latest ~= token or humanoid ~= who then
		return
	end
	if STOP_STATES[who:GetState()] == true then
		warnOnce("an emote whose character sat, jumped, fell or died while it loaded doesn't play")
		report(nil)
		return
	end
	track:Play(FADE)
	current, playing = track, slice
	report(if slice.key ~= nil then slice.key else slice.emote)
	-- fires once, when this track stops (stopEmote, its end or the character's Animator going)
	track.Stopped:Once(function()
		if current == track then
			stopEmote()
		end
	end)
	refresh()
end

local function unbind()
	latest = nil
	LatestReply.clear(asked)
	stopEmote()
	poses.unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(tracks)
	humanoid, animator, root = nil, nil, nil
end

local function bind(character: Model)
	unbind()
	local who = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	local loader = who:WaitForChild(ROBLOX.Animator) :: Animator
	animator = loader
	root = character:WaitForChild(ROBLOX.HumanoidRootPart) :: BasePart
	humanoid = who
	poses.bind(character, who, loader)
	table.insert(
		connections,
		who.StateChanged:Connect(function(_, state)
			if STOP_STATES[state] == true then
				stopEmote()
			end
		end)
	)
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			local part = root
			if current ~= nil and part ~= nil then
				local v = part.AssemblyLinearVelocity
				if math.sqrt(v.X * v.X + v.Z * v.Z) > STOP_SPEED then -- the flat speed, with no Vector2 made per frame
					stopEmote()
				end
			end
		end)
	)
end

-- ---------------------------------------------------------------- the wheel
-- a slice's icon: a locked shop emote's lock, a pose's, or Kit.Emotes.Icons' by its anim key or default emote (nil,
-- warned, when Kit names none)
-- CHEERS TO ALL asks the server first (Cheers): with a drink out the real glass is raised through the food's toast
-- (reply Glass: nothing plays here, the toast plays the raise), else the emote plays as it is (Empty), the empty-hand
-- version. Only the newest ask's reply plays
local function askCheers(slice: Slice)
	latest = nil
	stopTrack()
	refresh()
	remotes.cheers:FireServer(LatestReply.send(asked, slice))
end
keep(remotes.cheers.OnClientEvent:Connect(function(reply: unknown, id: unknown)
	local slice = LatestReply.take(asked, id)
	if slice == nil then
		return -- a newer pick or a respawn took over since the ask: nothing of this one is wanted
	elseif reply == N.Cheers.Empty then
		task.spawn(play, slice)
		return
	elseif reply ~= N.Cheers.Glass then
		warnOnce("a Cheers reply that is neither Glass nor Empty plays nothing")
	end
	report(nil) -- the toast raises the glass, no emote: a drink stays in hand anyway
end))

local function iconOf(slice: Slice, locked: boolean): string?
	if locked then
		return E.LockIcon
	elseif slice.pose ~= nil then
		return E.PoseIcon
	end
	local key = if slice.key ~= nil then slice.key else slice.emote
	local glyph = if key ~= nil then ICONS[key] else nil
	if glyph == nil then
		warnOnce("Kit.Emotes.Icons names no icon for " .. tostring(key) .. ", so its chip shows its name alone")
	end
	return glyph
end

-- a slot's words: a locked shop emote's price, else its name on the wheel (EmotePages.wheelName: its short name where
-- it has one)
local function wordsOf(slice: Slice): (string, boolean)
	local locked = slice.price ~= nil and not playable(slice)
	return if locked then tostring(slice.price) else EmotePages.wheelName(slice, SHORT_NAMES), locked
end

-- the page's spokes, chips and empty slots, drawn afresh in a clear frame on the disc (the old page's goes). Every
-- name is measured first (nameWidth yields the first time), so nothing yields between the old frame's end and the new
-- one's start; a later draw that starts meanwhile (the page changed) supersedes this one, which then stops
local content: Frame? = nil
local draws = 0 -- drawSlots calls so far: the latest one builds
local function drawSlots()
	draws += 1
	local this = draws
	for k = 1, math.min(#page.slices, SLOTS) do
		nameWidth((wordsOf(page.slices[k])))
	end
	if this ~= draws then
		return -- a later draw of the new page builds instead
	end
	local old = content
	if old ~= nil then
		old:Destroy()
	end
	table.clear(chips)
	local g = geometry
	local frame = square(g.Diameter, 0, 0)
	frame.ZIndex = 2
	for k = 1, SLOTS do
		placeBar(HudLines.rule(nil), Wheel.spoke(k, SLOTS, g.Hub, g.Diameter, E.SpokeInset), HAIRLINE, frame)
		local x, y = Wheel.slot(k, SLOTS, g.Radius)
		local slice = page.slices[k]
		if slice == nil then
			emptySlot(g, x, y).Parent = frame
		else
			-- a locked shop emote: the lock over its price; else its icon over its name
			local words, locked = wordsOf(slice)
			local c = chip(g, x, y, iconOf(slice, locked), words)
			c.root.Parent = frame
			chips[k] = c
		end
	end
	frame.Parent = disc
	content = frame
end

local function showPage()
	local seated = poses.seated()
	page = if seated then poses.page() else pages[pageIndex]
	if #page.slices > SLOTS then
		warnOnce("a page holds more slices than Kit.Emotes.MaxSlices, so the wheel shows its first " .. SLOTS)
	end
	geometry = if page.group.key == SHOP_PAGE then E.ShopWheel else E.Wheel
	disc.Size = UDim2.fromOffset(geometry.Diameter, geometry.Diameter)
	hubButton.Size = UDim2.fromOffset(geometry.Hub, geometry.Hub)
	HudText.text(hubName, page.group.name)
	local at, count = if seated then 1 else pageIndex, if seated then 1 else #pages
	HudText.text(hubPage, string.format(E.PageFormat, at, count))
	-- the page keys' hint on a keyboard, while there is a page to turn to
	local keys = PAGE_BACK ~= nil and PAGE_NEXT ~= nil and UserInputService.KeyboardEnabled
	pageHint.Visible = keys and not seated and #pages > 1
	drawSlots()
	hovered = nil
	refresh()
end

-- turns the page `by` pages (the hub and the page keys); the pose page is the only one while seated, so it stays
local function turn(by: number)
	if not poses.seated() then
		pageIndex = EmotePages.step(pageIndex, #pages, by)
	end
	showPage()
end

-- the page keys, bound while the wheel is open one step over Roblox's High actions, and sunk: while it is open, Q and E
-- turn its page, ahead of any action bound to them at a lower priority
local PAGE_PRIORITY = Enum.ContextActionPriority.High.Value + 1
local function pageKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		turn(if input.KeyCode == PAGE_BACK then -1 else 1)
	end
	return Enum.ContextActionResult.Sink
end

local function setOpen(open: boolean)
	sheet.Visible = open
	HudModal.shared().hold(SELF, open)
	disc.Visible = open
	EdgeDisc.lit(edgeDisc, open)
	if open then
		showPage()
	end
	if open and PAGE_BACK ~= nil and PAGE_NEXT ~= nil then
		ContextActionService:BindActionAtPriority(N.Action.Page, pageKey, false, PAGE_PRIORITY, PAGE_BACK, PAGE_NEXT)
	else
		ContextActionService:UnbindAction(N.Action.Page)
	end
end
-- another disc's panel opening closes the wheel
edge = EdgeSlot.panel(player, look(LOOK.EdgeOpenAttribute), PRESENCE, SELF, setOpen)
for _, c in edge.connections do
	keep(c)
end
-- the wheel's box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
for _, c in EdgeBox.publish(player, disc, EdgeBox.name(Kit.Display.EdgeBoxAttribute, SELF)) do
	keep(c)
end

-- whether a pointer position (screen pixels, the GUI's own space) is on round GuiObject `round`: the hub or the EMOTE
-- disc
local function onRound(round: GuiObject, position: Vector3): boolean
	local centre = round.AbsolutePosition + round.AbsoluteSize / 2
	return (Vector2.new(position.X, position.Y) - centre).Magnitude <= round.AbsoluteSize.X / 2
end

-- the slot under a pointer position, in screen pixels (the GUI's own space, below the topbar's inset), worked out in
-- the wheel's own px (the disc's on-screen size over its Diameter is the HUD scale)
local function slotAt(position: Vector3): number?
	local perPx = disc.AbsoluteSize.X / geometry.Diameter
	if perPx <= 0 then
		return nil
	end
	local centre = disc.AbsolutePosition + disc.AbsoluteSize / 2
	local dx, dy = (position.X - centre.X) / perPx, (position.Y - centre.Y) / perPx
	return Wheel.index(dx, dy, SLOTS, geometry.Hub / 2, geometry.Diameter / 2)
end

keep(sheet.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local i = slotAt(input.Position)
		if i ~= hovered then
			hovered = i
			refresh()
		end
	end
end))
-- a press on the sheet is outside the hub (the hub takes its own): a slice's wedge plays it, anywhere else closes
keep(sheet.InputBegan:Connect(function(input)
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
		return
	end
	-- the hub and the EMOTE disc take their own presses (a page step; a toggle): the sheet, behind them, leaves them be
	if onRound(hubButton, input.Position) or onRound(edgeDisc.root, input.Position) then
		return
	end
	local i = slotAt(input.Position)
	local slice = if i ~= nil then page.slices[i] else nil
	if slice ~= nil then
		LatestReply.clear(asked)
	end
	-- a pose: played, swapped or stopped (closing the wheel), or refused with a warning (the wheel stays open)
	if slice ~= nil and slice.pose ~= nil then
		if poses.pick(slice.pose) then
			edge.close()
		end
		return
	end
	edge.close()
	if slice ~= nil then
		if not playable(slice) then
			ProfileState.openShop(slice.item)
		elseif slice == playing then
			stopEmote()
		elseif slice.key == CHEERS_EMOTE then
			askCheers(slice)
		else
			task.spawn(play, slice)
		end
	end
end))

keep(hubButton.Activated:Connect(function()
	turn(1)
end))
-- over the hub the sheet gets no hover, so the hub clears the slot and lifts its own ring
keep(hubButton.MouseEnter:Connect(function()
	hovered = nil
	refresh()
	hubRing.Transparency = HudLook.number(LOOK.HoverRingTransparency)
end))
keep(hubButton.MouseLeave:Connect(function()
	hubRing.Transparency = E.HubRingTransparency
end))

local KEY = enumItem(Enum.KeyCode, cfg(N.Attr.Key))
keep(UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == KEY then
		edge.toggle()
	end
end))

-- each State: an emote the player can no longer use stops; the open wheel redraws its page
keep(ProfileState.changed:Connect(function()
	if playing ~= nil and not playable(playing) then
		stopEmote()
	end
	if disc.Visible then
		showPage()
	end
end))

-- the character sat, stood or picked something up, or a pose started or ended: the open wheel redraws its page
keep(poses.changed:Connect(function()
	if disc.Visible then
		showPage()
	else
		refresh()
	end
end))

keep(player.CharacterAdded:Connect(bind))
keep(player.CharacterRemoving:Connect(function()
	unbind()
	edge.close()
end))
keep(script.Destroying:Connect(function()
	for _, c in scriptConnections do
		c:Disconnect()
	end
	table.clear(scriptConnections)
	ContextActionService:UnbindAction(N.Action.Page)
	HudModal.shared().hold(SELF, false)
	unbind()
	poses.destroy()
end))
if player.Character ~= nil then
	task.spawn(bind, player.Character)
end
