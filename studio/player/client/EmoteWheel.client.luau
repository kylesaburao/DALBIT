--!strict
-- The emote wheel (phase 5q): a radial menu of the non-dance emotes, the 6a gestures a player can use and Roblox's
-- default ones, opened by a small on-screen button (touch, mouse) or Kit.Emotes.Key and drawn from the values
-- ServerScriptService.DalbitPlayer.Emotes publishes on ReplicatedStorage.DalbitPlayer.Emotes (Kit.Emotes: the List and
-- Groups as JSON; only the List's entries on a Groups page), read through DanceClient by EmoteNames.Attr's names. Every dance, the paired Jumpstyle and the glowsticks are
-- the DANCE panel's (DanceHud), not the wheel's (brief 18 item 34). The shop's emotes (decision 25) are on a page of
-- their own after Kit.Emotes' (Kit.MoonPanel's EmotePage, MOON), each listed whether the player owns it or not: one the
-- player may not use (ReplicatedStorage.DalbitPlayer.ProfileState.playable: not owned and not STAFF, or no profile yet)
-- shows dimmed, its chip's ring and name in the Disabled roles with its price under the name (MOON 300: a LabelTextSize
-- line at the HUD scale, LabelHeight tall, Unit under the name, the two centred together; a chip's width can't carry
-- the name and the price on one row at a legible size), and a press on it closes the wheel and opens the MOON panel's
-- SHOP at that item (ProfileState.openShop); the wheel redraws on each State (ProfileState.changed), and an emote the
-- player can no longer use stops.
-- Wheel. A black glass disc, centred, with a hub and a ring of slice chips round it, in the lift HUD's design language:
-- every colour, transparency, font and line width is an attribute of ReplicatedStorage.DalbitDisplay (Kit.Display).
-- The glass and its edge are Glass and GlassEdge; a chip is a flush Button with a Ring; its English name goes through
-- HudText (studio/player/client/HudText.luau: LabelFont, capitals), in the Secondary role while unlit; the slice the
-- pointer is on, and the emote playing, are ringed in RingLit with their name in the Primary role. One group of at most
-- MaxSlices slices shows at a time; the hub, which shows the group's name and its place in the order (Primary), steps
-- to the next. A press or tap anywhere in a
-- slice's wedge (studio/player/Wheel.luau picks it by angle) plays that emote and closes the wheel; pressing the one
-- playing stops it; a press outside the wheel, the button or the key again closes it. Hover lights a slice under the
-- mouse. Gamepads reach the button and the hub through Roblox's GUI selection.
-- Button. A black glass disc at the right edge, at its place in Kit.Display.EdgeButtons among the discs the player has
-- (EdgeSlot: above SETTINGS, STAFF when present, and DANCE), sized and scaled with the viewport as the dance HUD's, its word at
-- the spacing system's LabelTextSize as the other discs' are; lit while the wheel is open.
-- Playing. On the local character's Animator, so it replicates as the player's own: a custom emote (a Kit.Npc.Anim id)
-- or a default one (an Animation under the Animate script's StringValue of its name, one picked when it has several;
-- skipped when there is none) is loaded once and played at Priority, looped as the List says, once its animation has
-- arrived (DancePlay.loaded: its track's Length, waited on at most LoadWait seconds, so a once-off emote's first play
-- runs whole), so every emote ends the same way (Humanoid:PlayEmote only knows the HumanoidDescription's emotes, so the
-- default ones are not played by it). One emote at a time. It ends when the character's flat root speed is over
-- StopSpeed, when its Humanoid enters a StopStates state, when it finishes, or at respawn.
-- Seated poses (brief 34). While the character sits on any seat the wheel shows the pose page instead of the emote
-- pages (the hub names it and doesn't step): ReplicatedStorage.DalbitPlayer.SeatPosePlayer's page, its poses played and
-- ended by it (SeatPoseRules), apart from the emotes; a pose not uploaded yet (id 0) or picked while holding something
-- shows dimmed, and a press on it leaves the wheel open. The open wheel redraws as the character sits, stands or
-- picks something up.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.EmoteWheel. Mirror of studio/player/client/EmoteWheel.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local player = Players.LocalPlayer
local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local N = require("./EmoteNames")
local ROBLOX, GUI, SHARED = PlayerNames.Roblox, N.Gui, PlayerNames.Shared
local DanceClient = require("./DanceClient")
local dance = DanceClient.open(folder)
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local display = ReplicatedStorage:WaitForChild(P.Display)
local Wheel = require("./Wheel")
local EdgeSlot = require("./EdgeSlot")
local HudText = require("./HudText")
local EmotePages = require("./EmotePages")
local ProfileState = require("./ProfileState")
local DancePlay = require("./DancePlay")
local SeatPosePlayer = require("./SeatPosePlayer")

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

-- ---------------------------------------------------------------- the look (Kit.Display)
-- HudText's role and size names this script uses (HudText's own, written once here): a chip's ring roles, which are
-- also its states, the text roles, the wheel's plate role and the price line's text size
local RING = table.freeze({ Lit = "Lit", Rest = "Rest", Disabled = "Disabled" })
local TEXT = table.freeze({ Primary = "Primary", Secondary = "Secondary", Disabled = "Disabled" })
local PLATE_PANEL, SIZE_LABEL = "Panel", "Label"
local LABEL_PAD = cfg(N.Attr.LabelPad)

local function round(inst: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = inst
end

-- a text line through HudText (`opts` its HudText.new options), placed in shares of its parent
local function text(parent: Instance, y: number, h: number, x: number, w: number, opts: { [string]: any }): TextLabel
	local t = HudText.new("TextLabel", nil, opts)
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.Parent = parent
	return t
end

-- A round chip in the shared look: a disc of the given face (a class: a TextButton takes presses, a Frame lets them
-- through to the wheel), a ring in the Rest ring role, and its one name line, LabelShare of its height, starting top of
-- its height, scaled to that line unless `size` names a HudText size. look() sets its ring and text roles.
type Chip = { disc: GuiObject, ring: UIStroke, texts: { TextLabel } }
local function chip(class: string, face: Color3, faceTransparency: number, top: number, size: string?): Chip
	local disc = if class == "TextButton" then HudText.new("TextButton") else Instance.new(class)
	disc.BackgroundColor3 = face
	disc.BackgroundTransparency = faceTransparency
	disc.BorderSizePixel = 0
	round(disc)
	local opts = if size ~= nil then { size = size } else { scaled = true }
	local name = text(disc, top, cfg(N.Attr.LabelShare), LABEL_PAD, 1 - 2 * LABEL_PAD, opts)
	return { disc = disc, ring = HudText.ring(disc, RING.Rest), texts = { name } }
end

local function setName(c: Chip, name: string)
	HudText.text(c.texts[1], name)
end

-- a chip's look, one of RING's: Lit (the Lit ring, Primary text), Rest (Rest, Secondary) or Disabled (both Disabled)
local function chipLook(c: Chip, state: string)
	HudText.ringRole(c.ring, state)
	local role = if state == RING.Lit then TEXT.Primary elseif state == RING.Rest then TEXT.Secondary else TEXT.Disabled
	for _, t in c.texts do
		HudText.role(t, role)
	end
end

local function lit(c: Chip, on: boolean)
	chipLook(c, if on then RING.Lit else RING.Rest)
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = GUI.Screen
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg(N.Attr.DisplayOrder)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- a full-screen sheet under the wheel: it takes the pointer's hover, press and tap, and a press outside the wheel
local sheet = HudText.new("TextButton")
sheet.Name = GUI.Sheet
sheet.Size = UDim2.fromScale(1, 1)
sheet.BackgroundTransparency = 1
sheet.Visible = false
sheet.ZIndex = 1
sheet.Parent = gui

-- the wheel's disc: square, WheelHeight of the screen's height each way
local disc = Instance.new("Frame")
disc.Name = GUI.Wheel
disc.AnchorPoint = Vector2.new(0.5, 0.5)
disc.Position = UDim2.fromScale(0.5, 0.5)
disc.SizeConstraint = Enum.SizeConstraint.RelativeYY
disc.Size = UDim2.fromScale(cfg(N.Attr.WheelHeight), cfg(N.Attr.WheelHeight))
HudText.plate(disc, PLATE_PANEL)
disc.Visible = false
disc.ZIndex = 2
round(disc)
disc.Parent = gui

local function place(c: Chip, share: number, dx: number, dy: number, ring: number)
	c.disc.AnchorPoint = Vector2.new(0.5, 0.5)
	c.disc.Position = UDim2.fromScale(0.5 + ring * dx, 0.5 + ring * dy)
	c.disc.Size = UDim2.fromScale(share, share)
	c.disc.Parent = disc
end

-- a lone name line is centred in its chip
local CENTRED = (1 - cfg(N.Attr.LabelShare)) / 2
-- two lines, the hub's name over its smaller page line, centred together
local hubTop = (1 - cfg(N.Attr.LabelShare) - cfg(N.Attr.HubPageGap) - cfg(N.Attr.HubPageShare)) / 2
local SECOND_TOP = hubTop + cfg(N.Attr.LabelShare) + cfg(N.Attr.HubPageGap)

-- each slice chip: its name line, and a price line under it shown only for a dimmed shop emote (placed by placeName)
local chips: { Chip } = {}
local prices: { TextLabel } = {}
for i = 1, cfg(N.Attr.MaxSlices) do
	local c = chip("Frame", look("Button"), look("ButtonTransparency"), CENTRED)
	c.disc.ZIndex = 2
	prices[i] = text(c.disc, 0, 0, LABEL_PAD, 1 - 2 * LABEL_PAD, { size = SIZE_LABEL })
	prices[i].Visible = false
	table.insert(c.texts, prices[i])
	lit(c, false)
	chips[i] = c
end

-- the hub: the group's name over its place in the order, the two lines centred together
local hub = chip("TextButton", look("Button"), look("ButtonTransparency"), hubTop)
hub.disc.Name = GUI.Hub
hub.disc.ZIndex = 3
local hubPage = text(
	hub.disc,
	SECOND_TOP,
	cfg(N.Attr.HubPageShare),
	cfg(N.Attr.HubPagePad),
	1 - 2 * cfg(N.Attr.HubPagePad),
	{ scaled = true }
)
place(hub, cfg(N.Attr.HubShare), 0, 0, 0)
lit(hub, false)

-- the on-screen button
local button = chip("TextButton", look("Glass"), look("GlassTransparency"), CENTRED, SIZE_LABEL)
button.disc.Name = GUI.Button
button.disc.AnchorPoint = Vector2.new(1, 0.5)
button.disc.ZIndex = 3
setName(button, cfg(N.Attr.ButtonLabel))
lit(button, false)
button.disc.Parent = gui

-- the button's place among the right-edge discs: EdgeSlot puts it at its position in Kit.Display.EdgeButtons among the
-- discs present (Kit.Display.EdgePresence), on the screen under the topbar's inset at the HUD scale, its word at
-- LabelTextSize at that scale (the other discs' UIScale); re-placed when a disc comes or goes and when the viewport
-- does
local EDGE, PRESENCE, SELF = look("EdgeButtons"), look("EdgePresence"), cfg(N.Attr.EdgeSelf)
local SPACING = {
	ScreenMargin = cfg(N.Attr.ScreenMargin),
	ButtonSize = cfg(N.Attr.ButtonSize),
	ButtonGap = cfg(N.Attr.ButtonGap),
	RowGap = cfg(N.Attr.RowGap),
}
local UNIT, LABEL_H = cfg(N.Attr.Unit), cfg(N.Attr.LabelHeight)
local hudScale = 1
local pricedChip: { [number]: boolean } = {} -- the chips showing a price

-- chip i's name line, centred alone, or with its price line (LabelHeight, Unit under it, at the HUD scale) when
-- priced, the two centred together
local function placeName(i: number, priced: boolean)
	pricedChip[i] = priced
	local name, price = chips[i].texts[1], prices[i]
	local below = (UNIT + LABEL_H) * hudScale -- the price line and its gap
	name.Position = UDim2.new(LABEL_PAD, 0, CENTRED, if priced then -below / 2 else 0)
	price.Position = UDim2.new(LABEL_PAD, 0, CENTRED + cfg(N.Attr.LabelShare), UNIT * hudScale - below / 2)
	price.Size = UDim2.new(1 - 2 * LABEL_PAD, 0, 0, LABEL_H * hudScale)
	HudText.scale(price, hudScale)
	price.Visible = priced
end

local function rescale()
	local camera = workspace.CurrentCamera
	if camera == nil then
		warnOnce("no camera, so the wheel's button is scaled for ReferenceHeight")
	end
	local viewH = if camera ~= nil then camera.ViewportSize.Y else cfg(N.Attr.ReferenceHeight)
	local s = math.clamp(viewH / cfg(N.Attr.ReferenceHeight), cfg(N.Attr.MinScale), cfg(N.Attr.MaxScale))
	hudScale = s
	for i in chips do
		placeName(i, pricedChip[i] == true)
	end
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), gui.AbsoluteSize.Y, s, SPACING)
	button.disc.Visible = slot ~= nil
	if slot ~= nil then
		button.disc.Size = UDim2.fromOffset(slot.size, slot.size)
		button.disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	HudText.scale(button.texts[1], s)
end
for _, c in EdgeSlot.watch(player, PRESENCE, rescale) do
	keep(c)
end
keep(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
local startCamera = workspace.CurrentCamera
if startCamera ~= nil then
	keep(startCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
else
	warnOnce("no camera at start, so the wheel's button follows the screen's size but not the viewport's")
end

gui.Parent = player:WaitForChild(ROBLOX.PlayerGui)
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

local function refresh()
	for i, c in chips do
		local slice = page.slices[i]
		if slice ~= nil and not playable(slice) then
			chipLook(c, RING.Disabled)
		else
			local posed = slice ~= nil and slice.pose ~= nil and slice.pose == poses.playing()
			lit(c, slice ~= nil and (i == hovered or slice == playing or posed))
		end
	end
end

-- ends the emote
local function stopEmote()
	local track = current
	current, playing = nil, nil
	if track ~= nil then
		track:Stop(FADE)
	end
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

-- plays a slice
local function play(slice: Slice)
	stopEmote()
	local who, loader = humanoid, animator
	local character = if who ~= nil then who.Parent else nil
	if who == nil or loader == nil or character == nil then
		warnOnce("an emote picked with no character bound doesn't play")
		return
	end
	-- no emote while seated, jumping, falling or dead: the states that end one
	if STOP_STATES[who:GetState()] == true then
		warnOnce("an emote picked while seated, jumping, falling or dead doesn't play")
		return
	end
	local token = {}
	latest = token
	local track = trackOf(slice, character, loader)
	-- a newer pick or a respawn while it loaded takes over: this one is no longer wanted
	if track == nil or latest ~= token or humanoid ~= who then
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
		return
	end
	track:Play(FADE)
	current, playing = track, slice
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
local function showPage()
	local seated = poses.seated()
	page = if seated then poses.page() else pages[pageIndex]
	local n = #page.slices
	setName(hub, page.group.name)
	HudText.text(hubPage, if seated then 1 .. "/" .. 1 else pageIndex .. "/" .. #pages)
	for i, c in chips do
		local slice = page.slices[i]
		c.disc.Visible = slice ~= nil
		if slice ~= nil then
			local dx, dy = Wheel.direction(i, n)
			place(c, cfg(N.Attr.ChipShare), dx, dy, cfg(N.Attr.RingShare))
			setName(c, slice.name)
			-- a dimmed shop emote: its name over its price; else its name alone, centred
			local priced = slice.price ~= nil and not playable(slice)
			placeName(i, priced)
			if priced then
				HudText.text(prices[i], ProfileState.price(slice.price))
			end
		end
	end
	hovered = nil
	refresh()
end

local function setOpen(open: boolean)
	sheet.Visible = open
	disc.Visible = open
	lit(button, open)
	if open then
		showPage()
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): the button and the key toggle the wheel, another disc's panel
-- closes it
local edge = EdgeSlot.panel(player, look("EdgeOpenAttribute"), PRESENCE, SELF, setOpen)
for _, c in edge.connections do
	keep(c)
end

-- whether a pointer position (screen pixels, the GUI's own space) is on the round hub, or in the open button's rectangle
local function onHub(position: Vector3): boolean
	local d = hub.disc
	local centre = d.AbsolutePosition + d.AbsoluteSize / 2
	return (Vector2.new(position.X, position.Y) - centre).Magnitude <= d.AbsoluteSize.X / 2
end

local function onButton(position: Vector3): boolean
	local d = button.disc
	local at, size = d.AbsolutePosition, d.AbsoluteSize
	return position.X >= at.X and position.X <= at.X + size.X and position.Y >= at.Y and position.Y <= at.Y + size.Y
end

-- the slice under a pointer position, in screen pixels (the GUI's own space, below the topbar's inset)
local function sliceAt(position: Vector3): number?
	local size = disc.AbsoluteSize.X
	local centre = disc.AbsolutePosition + disc.AbsoluteSize / 2
	local offset = (Vector2.new(position.X, position.Y) - centre) / size
	return Wheel.index(offset.X, offset.Y, #page.slices, cfg(N.Attr.HubShare) / 2, 0.5)
end

keep(sheet.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local i = sliceAt(input.Position)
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
	-- the hub and the open button take their own presses (a page step; a toggle): the sheet, behind them, leaves them be
	if onHub(input.Position) or onButton(input.Position) then
		return
	end
	local i = sliceAt(input.Position)
	local slice = if i ~= nil then page.slices[i] else nil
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
		else
			task.spawn(play, slice)
		end
	end
end))

local hubButton, openButton = hub.disc :: TextButton, button.disc :: TextButton
keep(hubButton.Activated:Connect(function()
	-- the pose page is the only one while seated: the hub doesn't step it
	if not poses.seated() then
		pageIndex = pageIndex % #pages + 1
	end
	showPage()
end))
-- over the hub the sheet gets no hover, so the hub clears the slice and lights itself
keep(hubButton.MouseEnter:Connect(function()
	hovered = nil
	refresh()
	lit(hub, true)
end))
keep(hubButton.MouseLeave:Connect(function()
	lit(hub, false)
end))
keep(openButton.Activated:Connect(edge.toggle))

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
	unbind()
	poses.destroy()
end))
if player.Character ~= nil then
	task.spawn(bind, player.Character)
end
