-- The emote wheel (phase 5q): a radial menu of the 6a and 6e animations a player can use and Roblox's default emotes,
-- opened by a small on-screen button (touch, mouse) or Kit.Emotes.Key and drawn from the values ServerScriptService.
-- DalbitPlayer.Emotes publishes on ReplicatedStorage.DalbitPlayer.Emotes (Kit.Emotes: the List and Groups as JSON).
-- Wheel. A black glass disc, centred, with a hub and a ring of slice chips round it, in the lift HUD's design language:
-- every colour, transparency, font and line width is an attribute of ReplicatedStorage.DalbitDisplay (Kit.Display).
-- The glass and its edge are Glass and GlassEdge; a chip is a flush Button with a Ring; its Korean and English names
-- are LabelFont in Led, LedDim while unlit; the slice the pointer is on, and the emote playing, are ringed in RingLit
-- with their text at full Led. One group of at most MaxSlices slices shows at a time; the hub, which shows the group's
-- name and its place in the order (Font, the dot-matrix digits), steps to the next. A press or tap anywhere in a
-- slice's wedge (studio/player/Wheel.luau picks it by angle) plays that emote and closes the wheel; pressing the one
-- playing stops it; a press outside the wheel, the button or the key again closes it. Hover lights a slice under the
-- mouse. Gamepads reach the button and the hub through Roblox's GUI selection.
-- Button. A black glass disc at the right edge, at its place in Kit.Display.EdgeButtons among the discs the player has
-- (below the staff disc for staff), sized and scaled with the viewport as the dance HUD's; lit while the wheel is open.
-- Playing. On the local character's Animator, so it replicates as the player's own: a custom emote (a Kit.Npc.Anim id) is
-- loaded once and played at Priority, looped as the List says; a default emote goes through Humanoid:PlayEmote and the
-- track it starts is caught from the Animator, so it ends the same way. One emote at a time. It ends when the character's
-- flat root speed is over StopSpeed, when its Humanoid enters a StopStates state, when it finishes, or at respawn.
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

local function cfg(name: string): any
	return emotes:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end

-- ---------------------------------------------------------------- the pages
-- one page per group that has slices, in the Groups' order
local pages = {}
do
	local list = HttpService:JSONDecode(cfg("List"))
	for _, group in HttpService:JSONDecode(cfg("Groups")) do
		local slices = {}
		for _, slice in list do
			if slice.group == group.key then
				table.insert(slices, slice)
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
local DOT_FONT = Font.new(look("Font"), Enum.FontWeight[look("FontWeight")])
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
-- through to the wheel), a Ring, and its two name lines starting top of its height. lit() rings it in RingLit.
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
	local ko = text(disc, LABEL_FONT, top, cfg("LabelKoShare"), LABEL_PAD, 1 - 2 * LABEL_PAD)
	local en = text(disc, LABEL_FONT, top + cfg("LabelKoShare"), cfg("LabelEnShare"), LABEL_PAD, 1 - 2 * LABEL_PAD)
	return { disc = disc, ring = stroke(disc, look("Ring"), look("RingTransparency")), texts = { ko, en } }
end

local function names(c: Chip, ko: string, en: string)
	c.texts[1].Text, c.texts[2].Text = ko, en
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

local chips: { Chip } = {}
for i = 1, cfg("MaxSlices") do
	local c = chip("Frame", look("Button"), look("ButtonTransparency"), (1 - cfg("LabelKoShare") - cfg("LabelEnShare")) / 2)
	c.disc.ZIndex = 2
	lit(c, false)
	chips[i] = c
end

-- the hub: the group's names over its place in the order
local hubTop = cfg("HubTop")
local hub = chip("TextButton", look("Button"), look("ButtonTransparency"), hubTop)
hub.disc.Name = "Hub"
hub.disc.ZIndex = 3
local hubPage = text(
	hub.disc,
	DOT_FONT,
	hubTop + cfg("LabelKoShare") + cfg("LabelEnShare") + cfg("HubPageGap"),
	cfg("HubPageShare"),
	cfg("HubPagePad"),
	1 - 2 * cfg("HubPagePad")
)
place(hub, cfg("HubShare"), 0, 0, 0)
lit(hub, false)

-- the on-screen button
local button = chip("TextButton", look("Glass"), look("GlassTransparency"), (1 - cfg("LabelKoShare") - cfg("LabelEnShare")) / 2)
button.disc.Name = "Button"
button.disc.AnchorPoint = Vector2.new(1, 0.5)
button.disc.ZIndex = 3
names(button, cfg("ButtonKo"), cfg("ButtonEn"))
lit(button, false)
button.disc.Parent = gui

-- the button's place among the right-edge discs: its position in Kit.Display.EdgeButtons among the discs this player has,
-- that many steps above the dance disc's spot (only the staff disc comes and goes: the Player attribute StaffAttribute, as the sky panel's), re-placed when that
-- changes and when the viewport does
local EDGE = string.split(look("EdgeButtons"), ",")
local STAFF = cfg("StaffAttribute")
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else cfg("ReferenceHeight")
	local s = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local size, step = cfg("ButtonSize") * s, (cfg("ButtonSize") + cfg("ButtonGap")) * s
	local slot = Wheel.slot(EDGE, "Emote", { Staff = player:GetAttribute(STAFF) == true })
	button.disc.Visible = slot ~= nil
	button.disc.Size = UDim2.fromOffset(size, size)
	button.disc.Position = UDim2.new(1, -cfg("ScreenMargin") * s, 0.5, -(slot or 0) * step)
end
rescale()
player:GetAttributeChangedSignal(STAFF):Connect(rescale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

gui.Parent = player:WaitForChild("PlayerGui")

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
local current: AnimationTrack? = nil -- its track
local humanoid: Humanoid? = nil
local animator: Animator? = nil
local root: BasePart? = nil
local tracks: { [number]: AnimationTrack } = {} -- the custom emotes loaded on this character, by animation id
local connections = {}

local function refresh()
	for i, c in chips do
		lit(c, page.slices[i] ~= nil and (i == hovered or page.slices[i] == playing))
	end
end

local function stopEmote()
	local track = current
	current, playing = nil, nil
	if track then
		track:Stop(FADE)
	end
	refresh()
end

-- the track a custom emote plays on, loaded on first use
local function customTrack(slice, loader: Animator): AnimationTrack
	local track = tracks[slice.id]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. slice.id
		track = loader:LoadAnimation(animation)
		track.Priority = PRIORITY
		tracks[slice.id] = track
	end
	track.Looped = slice.loop
	return track
end

-- a default emote, played by the Humanoid, and the track the Animator reports for it within the frame
local function defaultTrack(name: string, who: Humanoid, loader: Animator): AnimationTrack?
	local caught: AnimationTrack? = nil
	local connection = loader.AnimationPlayed:Connect(function(track)
		caught = caught or track
	end)
	local ok = who:PlayEmote(name)
	RunService.Heartbeat:Wait()
	connection:Disconnect()
	return if ok then caught else nil
end

local function play(slice)
	stopEmote()
	local who, loader = humanoid, animator
	if not who or not loader then
		return
	end
	local track
	if slice.id then
		track = customTrack(slice, loader)
		track:Play(FADE)
	else
		track = defaultTrack(slice.emote, who, loader)
	end
	if track then
		current, playing = track, slice
		track.Stopped:Once(function()
			if current == track then
				current, playing = nil, nil
				refresh()
			end
		end)
		refresh()
	end
end

local function unbind()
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
	names(hub, page.group.ko, page.group.en)
	hubPage.Text = pageIndex .. "/" .. #pages
	for i, c in chips do
		local slice = page.slices[i]
		c.disc.Visible = slice ~= nil
		if slice then
			local dx, dy = Wheel.direction(i, n)
			place(c, cfg("ChipShare"), dx, dy, cfg("RingShare"))
			names(c, slice.ko, slice.en)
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
	local i = sliceAt(input.Position)
	setOpen(false)
	local slice = i and page.slices[i]
	if slice then
		if slice == playing then
			stopEmote()
		else
			task.spawn(play, slice)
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
