-- The emote wheel (phase 5q): a radial menu of the 6a and 6e animations a player can use and Roblox's default emotes,
-- opened by a small on-screen button (touch, mouse) or Kit.Emotes.Key and drawn from the values ServerScriptService.
-- DalbitPlayer.Emotes publishes on ReplicatedStorage.DalbitPlayer.Emotes (Kit.Emotes: the List and Groups as JSON).
-- Wheel. A black glass disc, centred, with a hub and a ring of slice chips round it, in the lift HUD's design language:
-- every colour, transparency, font and line width is an attribute of ReplicatedStorage.DalbitDisplay (Kit.Display).
-- The glass and its edge are Glass and GlassEdge; a chip is a flush Button with a Ring; its English name
-- is LabelFont in Led, LedDim while unlit; the slice the pointer is on, and the emote playing, are ringed in RingLit
-- with their text at full Led. One group of at most MaxSlices slices shows at a time; the hub, which shows the group's
-- name and its place in the order (LabelFont), steps to the next. A press or tap anywhere in a
-- slice's wedge (studio/player/Wheel.luau picks it by angle) plays that emote and closes the wheel; pressing the one
-- playing stops it; a press outside the wheel, the button or the key again closes it. Hover lights a slice under the
-- mouse. Gamepads reach the button and the hub through Roblox's GUI selection.
-- Button. A black glass disc at the right edge, at its place in Kit.Display.EdgeButtons among the discs the player has
-- (below the staff disc for staff), sized and scaled with the viewport as the dance HUD's; lit while the wheel is open.
-- Playing. On the local character's Animator, so it replicates as the player's own: a custom emote (a Kit.Npc.Anim id)
-- or a default one (an Animation under the Animate script's StringValue of its name, one picked when it has several;
-- skipped when there is none) is loaded once and played at Priority, looped as the List says, so every emote ends the
-- same way (Humanoid:PlayEmote only knows the HumanoidDescription's emotes, so the default ones are not played by it).
-- One emote at a time. It ends when the character's
-- flat root speed is over StopSpeed, when its Humanoid enters a StopStates state, when it finishes, or at respawn.
-- Dances. A dance (a slice of a DanceGroups group) plays as ReplicatedStorage.DalbitPlayer.DancePlay says: in ECLIPSE at
-- the playing track's tempo times the DANCE disc's speed slider, started on the beat. The wheel tells the server which
-- dance it plays (the Playing remote on the Emotes Configuration) and when it ends, so the server can show a Glowsticks
-- dancer's sticks to everyone and run the paired Jumpstyle (Emotes.server): the pair slice dances the first half; when a
-- player joins, the server sets the second in front, and both start on the server's clock (Start), the joiner on the
-- partner half; when the other leaves, the server says Solo and the player swaps to the first half; Stop is the server
-- ending the dance. The pair's JOIN prompt on the player's own character is drawn by the others only (its Style is Custom
-- here, which draws nothing).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.EmoteWheel. Mirror of studio/player/client/EmoteWheel.client.luau
-- in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent
local emotes = folder:WaitForChild("Emotes")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local Wheel = require(folder:WaitForChild("Wheel"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local DancePlay = require(folder:WaitForChild("DancePlay"))
local DanceTempo = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("DanceTempo"))
local life = ReplicatedStorage:WaitForChild("ClubLife")

local function cfg(name: string): any
	return emotes:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end

-- ---------------------------------------------------------------- the pages
-- one page per group that has slices, in the Groups' order
local pages = {}
local pairSlice = nil -- the pair slice, if it is uploaded
do
	local list = HttpService:JSONDecode(cfg("List"))
	for _, group in HttpService:JSONDecode(cfg("Groups")) do
		local slices = {}
		for _, slice in list do
			if slice.group == group.key then
				table.insert(slices, slice)
			end
			if slice.pair then
				pairSlice = slice
			end
		end
		if #slices > 0 then
			table.insert(pages, { group = group, slices = slices })
		end
	end
end
if #pages == 0 then
	return
end

-- ---------------------------------------------------------------- the look (Kit.Display)
local LED, LED_DIM = look("Led"), look("LedDim")
local LABEL_FONT = Font.new(look("LabelFont"), Enum.FontWeight[look("LabelFontWeight")])
local RING_WIDTH = look("RingWidth")
local LABEL_PAD = cfg("LabelPad")

local function round(inst: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = inst
end

local function stroke(parent: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = RING_WIDTH
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function text(parent: Instance, font: Font, y: number, h: number, x: number, w: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.FontFace = font
	t.TextColor3 = LED
	t.TextScaled = true
	t.Text = ""
	t.Parent = parent
	return t
end

-- A round chip in the shared look: a disc of the given face (a class: a TextButton takes presses, a Frame lets them
-- through to the wheel), a Ring, and its one name line, LabelShare of its height, starting top of its height. lit() rings
-- it in RingLit.
type Chip = { disc: GuiObject, ring: UIStroke, texts: { TextLabel } }
local function chip(class: string, face: Color3, faceTransparency: number, top: number): Chip
	local disc = Instance.new(class)
	disc.BackgroundColor3 = face
	disc.BackgroundTransparency = faceTransparency
	disc.BorderSizePixel = 0
	if class == "TextButton" then
		disc.Text = ""
		disc.AutoButtonColor = false
	end
	round(disc)
	local name = text(disc, LABEL_FONT, top, cfg("LabelShare"), LABEL_PAD, 1 - 2 * LABEL_PAD)
	return { disc = disc, ring = stroke(disc, look("Ring"), look("RingTransparency")), texts = { name } }
end

local function setName(c: Chip, name: string)
	c.texts[1].Text = name
end

local function lit(c: Chip, on: boolean)
	c.ring.Color = if on then look("RingLit") else look("Ring")
	c.ring.Transparency = if on then 0 else look("RingTransparency")
	for _, t in c.texts do
		t.TextTransparency = if on then 0 else LED_DIM
	end
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "EmoteWheel"
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- a full-screen sheet under the wheel: it takes the pointer's hover, press and tap, and a press outside the wheel
local sheet = Instance.new("TextButton")
sheet.Name = "Sheet"
sheet.Size = UDim2.fromScale(1, 1)
sheet.BackgroundTransparency = 1
sheet.Text = ""
sheet.AutoButtonColor = false
sheet.Visible = false
sheet.ZIndex = 1
sheet.Parent = gui

-- the wheel's disc: square, WheelHeight of the screen's height each way
local disc = Instance.new("Frame")
disc.Name = "Wheel"
disc.AnchorPoint = Vector2.new(0.5, 0.5)
disc.Position = UDim2.fromScale(0.5, 0.5)
disc.SizeConstraint = Enum.SizeConstraint.RelativeYY
disc.Size = UDim2.fromScale(cfg("WheelHeight"), cfg("WheelHeight"))
disc.BackgroundColor3 = look("Glass")
disc.BackgroundTransparency = look("GlassTransparency")
disc.BorderSizePixel = 0
disc.Visible = false
disc.ZIndex = 2
round(disc)
stroke(disc, look("GlassEdge"), look("GlassEdgeTransparency"))
disc.Parent = gui

local function place(c: Chip, share: number, dx: number, dy: number, ring: number)
	c.disc.AnchorPoint = Vector2.new(0.5, 0.5)
	c.disc.Position = UDim2.fromScale(0.5 + ring * dx, 0.5 + ring * dy)
	c.disc.Size = UDim2.fromScale(share, share)
	c.disc.Parent = disc
end

-- a lone name line is centred in its chip
local CENTRED = (1 - cfg("LabelShare")) / 2

local chips: { Chip } = {}
for i = 1, cfg("MaxSlices") do
	local c = chip("Frame", look("Button"), look("ButtonTransparency"), CENTRED)
	c.disc.ZIndex = 2
	lit(c, false)
	chips[i] = c
end

-- the hub: the group's name over its place in the order, the two lines centred together
local hubTop = (1 - cfg("LabelShare") - cfg("HubPageGap") - cfg("HubPageShare")) / 2
local hub = chip("TextButton", look("Button"), look("ButtonTransparency"), hubTop)
hub.disc.Name = "Hub"
hub.disc.ZIndex = 3
local hubPage = text(
	hub.disc,
	LABEL_FONT,
	hubTop + cfg("LabelShare") + cfg("HubPageGap"),
	cfg("HubPageShare"),
	cfg("HubPagePad"),
	1 - 2 * cfg("HubPagePad")
)
place(hub, cfg("HubShare"), 0, 0, 0)
lit(hub, false)

-- the on-screen button
local button = chip("TextButton", look("Glass"), look("GlassTransparency"), CENTRED)
button.disc.Name = "Button"
button.disc.AnchorPoint = Vector2.new(1, 0.5)
button.disc.ZIndex = 3
setName(button, cfg("ButtonLabel"))
lit(button, false)
button.disc.Parent = gui

-- the button's place among the right-edge discs: EdgeSlot puts it at its position in Kit.Display.EdgeButtons among the
-- discs this player has (the staff disc comes and goes with the Player attribute StaffAttribute, as the sky panel's,
-- and the dance disc below it with DanceShown, set by the dance HUD), on the screen under the topbar's inset at the HUD
-- scale; re-placed when either changes and when the viewport does
local EDGE = look("EdgeButtons")
local STAFF = cfg("StaffAttribute")
local DANCE, DANCE_SHOWN = cfg("EdgeDance"), cfg("DanceShown")
local SPACING = { ScreenMargin = cfg("ScreenMargin"), ButtonSize = cfg("ButtonSize"), ButtonGap = cfg("ButtonGap") }
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else cfg("ReferenceHeight")
	local s = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local has = { Staff = player:GetAttribute(STAFF) == true, [DANCE] = player:GetAttribute(DANCE_SHOWN) == true }
	local slot = EdgeSlot.place(EDGE, "Emote", has, gui.AbsoluteSize.Y, s, SPACING)
	button.disc.Visible = slot ~= nil
	if slot then
		button.disc.Size = UDim2.fromOffset(slot.size, slot.size)
		button.disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
end
player:GetAttributeChangedSignal(STAFF):Connect(rescale)
player:GetAttributeChangedSignal(DANCE_SHOWN):Connect(rescale)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

gui.Parent = player:WaitForChild("PlayerGui")
rescale() -- the screen height is known once the gui is parented

-- ---------------------------------------------------------------- playing
local PRIORITY = Enum.AnimationPriority[cfg("Priority")]
local FADE = cfg("FadeTime")
local STOP_SPEED = cfg("StopSpeed")
local STOP_STATES = {}
for _, name in string.split(cfg("StopStates"), ",") do
	STOP_STATES[Enum.HumanoidStateType[name]] = true
end

local pageIndex = 1
local page = pages[1]
local hovered: number? = nil
local playing = nil -- the slice playing, or nil
local mirrored = false -- whether it plays the partner half
local current: AnimationTrack? = nil -- its track
local following: DancePlay.Handle? = nil -- the tempo's hold on it, for a dance
local reported = false -- whether the server has been told of the dance playing
local humanoid: Humanoid? = nil
local animator: Animator? = nil
local root: BasePart? = nil
local tracks: { [string]: AnimationTrack } = {} -- the emotes loaded on this character, by AnimationId
local connections = {}

local function refresh()
	for i, c in chips do
		lit(c, page.slices[i] ~= nil and (i == hovered or page.slices[i] == playing))
	end
end

local playingRemote = emotes:WaitForChild(cfg("RemotePlaying")) :: RemoteEvent

-- tells the server the dance now playing (a slice, with whether it is the pair) or that none is
local function report(slice, pair: boolean)
	reported = slice ~= nil
	playingRemote:FireServer(slice and slice.key, pair)
end

-- ends the emote; quiet when the server asked for it or is changing it itself, so nothing is reported back
local function stopEmote(quiet: boolean?)
	local track = current
	current, playing, mirrored = nil, nil, false
	if following then
		following.stop()
		following = nil
	end
	if track then
		track:Stop(FADE)
	end
	if reported and not quiet then
		report(nil, false)
	end
	refresh()
end

-- the Animation a slice plays: a custom emote's (a Kit.Npc.Anim id; the pair's partner half when mirror), or a default
-- emote's, one of the Animation children of the StringValue named for it in the character's Animate script (none, or no
-- Animate script: nil)
local function animationOf(slice, character: Model, mirror: boolean): Animation?
	if slice.id then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. (if mirror then slice.pairId else slice.id)
		return animation
	end
	local animate = character:FindFirstChild("Animate")
	local entry = animate and animate:FindFirstChild(slice.emote)
	local options = {}
	if entry then
		for _, child in entry:GetChildren() do
			if child:IsA("Animation") then
				table.insert(options, child)
			end
		end
	end
	return options[math.random(#options)]
end

-- the track a slice plays on, loaded on first use (once per animation id) and looped as the List says
local function trackOf(slice, character: Model, loader: Animator, mirror: boolean): AnimationTrack?
	local animation = animationOf(slice, character, mirror)
	if not animation then
		return nil
	end
	local track = tracks[animation.AnimationId]
	if not track then
		track = loader:LoadAnimation(animation)
		track.Priority = PRIORITY
		tracks[animation.AnimationId] = track
	end
	track.Looped = slice.loop
	return track
end

local latest = nil -- the newest play call's token: an older call that yielded (LoadAnimation) in between gives up

local dance = DancePlay.new({
	tempo = DanceTempo,
	life = life,
	player = player,
	music = DancePlay.musicOf(),
	inClub = function()
		return player:GetAttribute(DANCE_SHOWN) == true
	end,
	clubChanged = player:GetAttributeChangedSignal(DANCE_SHOWN),
	now = function()
		return workspace:GetServerTimeNow()
	end,
	speedAttribute = cfg("SpeedAttribute"),
	speedDefault = cfg("SpeedDefault"),
	tempoPrefix = cfg("TempoPrefix"),
	cuePrefix = cfg("CueMapPrefix"),
})

-- plays a slice (the pair's partner half when mirror; sync: where a pair's dance starts, DancePlay.Sync)
local function play(slice, mirror: boolean?, sync: DancePlay.Sync?)
	stopEmote()
	local half = mirror == true
	local who, loader = humanoid, animator
	local character = who and who.Parent
	-- no emote while seated, jumping, falling or dead: the states that end one
	if not who or not loader or not character or STOP_STATES[who:GetState()] then
		return
	end
	local token = {}
	latest = token
	local track = trackOf(slice, character, loader, half)
	if not track or latest ~= token or humanoid ~= who then
		return
	end
	track:Play(FADE)
	current, playing, mirrored = track, slice, half
	if slice.dance then
		following = dance.follow(track, if half then slice.pair else slice.key, sync)
	end
	track.Stopped:Once(function()
		if current == track then
			stopEmote()
		end
	end)
	refresh()
end

-- a pick on the wheel: plays it and tells the server the dance (and that it offers the pair)
local function pick(slice)
	play(slice)
	if playing == slice and slice.dance then
		report(slice, slice.pair ~= nil)
	end
end

-- the server's call to play a half of the pair: the server already has this player's dance, so nothing is reported,
-- except when it cannot be played here
local function replay(slice, mirror: boolean, sync: DancePlay.Sync?)
	stopEmote(true)
	reported = false
	play(slice, mirror, sync)
	if playing == slice then
		reported = true
	else
		playingRemote:FireServer(nil, false)
	end
end

local remotes = {}
for _, name in { cfg("RemoteStart"), cfg("RemoteSolo"), cfg("RemoteStop") } do
	remotes[name] = emotes:WaitForChild(name) :: RemoteEvent
end
-- the pair began: the joiner (mirror) plays the partner half; the picker, already dancing, is set to the start
remotes[cfg("RemoteStart")].OnClientEvent:Connect(function(mirror: boolean, startedAt: number)
	if not pairSlice then
		return
	end
	if mirror then
		task.spawn(replay, pairSlice, true, { startedAt = startedAt })
	elseif playing == pairSlice and current then
		if following then
			following.stop()
		end
		following = dance.follow(current, pairSlice.key, { startedAt = startedAt })
	end
end)
-- the other left: the partner half swaps to the first, from where it is; the first carries on under the slider again
remotes[cfg("RemoteSolo")].OnClientEvent:Connect(function()
	if not (pairSlice and playing == pairSlice and current) then
		return
	end
	if mirrored then
		task.spawn(replay, pairSlice, false, { position = current.TimePosition })
	else
		-- the picker carries on: its speed is the slider's again
		if following then
			following.stop()
		end
		following = dance.follow(current, pairSlice.key, nil)
	end
end)
remotes[cfg("RemoteStop")].OnClientEvent:Connect(function()
	reported = false
	stopEmote(true)
end)

local function unbind()
	latest = nil
	stopEmote()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(tracks)
	humanoid, animator, root = nil, nil, nil
end

local function bind(character: Model)
	unbind()
	local who = character:WaitForChild("Humanoid") :: Humanoid
	animator = who:WaitForChild("Animator") :: Animator
	root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid = who
	-- the pair's JOIN prompt on this character is for the others
	local function hideOwn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == cfg("PairPromptName") then
			inst.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	for _, d in character:GetDescendants() do
		hideOwn(d)
	end
	table.insert(connections, character.DescendantAdded:Connect(hideOwn))
	table.insert(connections, who.StateChanged:Connect(function(_, state)
		if STOP_STATES[state] then
			stopEmote()
		end
	end))
	table.insert(connections, RunService.Heartbeat:Connect(function()
		local part = root
		if current and part then
			local v = part.AssemblyLinearVelocity
			if Vector2.new(v.X, v.Z).Magnitude > STOP_SPEED then
				stopEmote()
			end
		end
	end))
end

-- ---------------------------------------------------------------- the wheel
local function showPage()
	page = pages[pageIndex]
	local n = #page.slices
	setName(hub, page.group.name)
	hubPage.Text = pageIndex .. "/" .. #pages
	for i, c in chips do
		local slice = page.slices[i]
		c.disc.Visible = slice ~= nil
		if slice then
			local dx, dy = Wheel.direction(i, n)
			place(c, cfg("ChipShare"), dx, dy, cfg("RingShare"))
			setName(c, slice.name)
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
	return Wheel.index(offset.X, offset.Y, #page.slices, cfg("HubShare") / 2, 0.5)
end

sheet.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local i = sliceAt(input.Position)
		if i ~= hovered then
			hovered = i
			refresh()
		end
	end
end)
-- a press on the sheet is outside the hub (the hub takes its own): a slice's wedge plays it, anywhere else closes
sheet.InputBegan:Connect(function(input)
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
		return
	end
	-- the hub and the open button take their own presses (a page step; a toggle): the sheet, behind them, leaves them be
	if onHub(input.Position) or onButton(input.Position) then
		return
	end
	local i = sliceAt(input.Position)
	setOpen(false)
	local slice = i and page.slices[i]
	if slice then
		if slice == playing then
			stopEmote()
		else
			task.spawn(pick, slice)
		end
	end
end)

local hubButton, openButton = hub.disc :: TextButton, button.disc :: TextButton
hubButton.Activated:Connect(function()
	pageIndex = pageIndex % #pages + 1
	showPage()
end)
-- over the hub the sheet gets no hover, so the hub clears the slice and lights itself
hubButton.MouseEnter:Connect(function()
	hovered = nil
	refresh()
	lit(hub, true)
end)
hubButton.MouseLeave:Connect(function()
	lit(hub, false)
end)
openButton.Activated:Connect(function()
	setOpen(not disc.Visible)
end)

local KEY = Enum.KeyCode[cfg("Key")]
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == KEY then
		setOpen(not disc.Visible)
	end
end)

player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(function()
	unbind()
	setOpen(false)
end)
if player.Character then
	task.spawn(bind, player.Character)
end
