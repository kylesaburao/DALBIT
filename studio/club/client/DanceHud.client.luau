--!strict
-- Player dancing (phase 6e, README section 17; brief 18 item 34: every dance lives here, the DANCE disc shows
-- everywhere). A dance button on the right edge opens a panel with every dance on its tabs (Kit.Emotes.DanceTabs:
-- CLUB, HARD and MORE; each tab's dances are the entries of Kit.Emotes.List in its group, as published on
-- ReplicatedStorage.DalbitPlayer.Emotes: List and DanceTabs as JSON, each anim's id resolved, a dance not uploaded yet
-- left out), the shop's dances among them on their style's tab after the tab's own (Catalogue.Style: CLUB or HARD;
-- decision 25, brief 25 answer 4), each listed whether the player owns it or not: one the player may not use
-- (ReplicatedStorage.DalbitPlayer.ProfileState.playable: not owned and not STAFF, or no profile yet) shows dimmed with
-- its lock and price after its name on one row (TUTTING MOON 300) and random mode passes it over; its chip is
-- Unavailable in look but pressable (HudChips), and a tap opens the MOON panel's SHOP at that item
-- (DanceHudDance.choose, ProfileState.openShop); the chips redraw on each
-- State (ProfileState.changed), and a dance the player can no longer use stops. Under the tabs, whatever the tab: a
-- RANDOM chip for random mode, a GLOWSTICKS switch (gear, not a dance: a stick in each hand over whatever dance plays,
-- or none; it asks the server through Kit.Emotes.RemoteSticks and is lit while the server's Player attribute
-- Kit.Emotes.SticksAttribute is true, and is set back to it Kit.Emotes.SticksSettle seconds after a press the server ignored; the sticks stay till toggled off, death or leaving), in a show venue with glowsticks
-- on a THROW chip under them (the glowstick throw: a press sends Kit.Emotes.RemoteSticks the throw verb, the player
-- system's EmoteNames.Sticks.Throw, and the camera's
-- look, and the chip dims for the throw gap, the ThrowGap attribute of ClubThrow's floor folder; display only, the
-- server keeps the real gap) and a speed slider
-- (SliderMin..SliderMax: smooth, or in a show venue notched, below), and under it in a show venue a camera-shake slider (ShakeSliderMin..ShakeSliderMax in ShakeSliderStep steps, starting at the local player's
-- attribute ClubShakeScale or, unset, ShakeSliderDefault) that sets ClubShakeScale (a number; 0 is no shake; ClubShake
-- reads it). Both sliders are the shared HudInputs.slider through one wrapper and look alike (DanceHudSlider). Below them the tab's dances scroll.
-- The speed slider sets the player attribute Kit.Emotes.SpeedAttribute (unset until touched), which a playing dance
-- follows. A dance plays as ReplicatedStorage.DalbitPlayer.DancePlay says: in a show venue a move with a beat at the step
-- the slider picks (0.5x, 1x, 1.5x and, for a double-time move, 2x of its own beats at the playing track's tempo;
-- untouched, the default notch: while hyped a double-time move's HardCycle, else 1x), started on the beat, the slider
-- notched at the steps (Kit.ClubLife.SliderSteps, DanceTempo.scales) and its label showing the step (re-shown as the
-- dance changes and every CheckInterval); elsewhere at its base tempo times the slider's smooth value. Which venue is
-- DanceHudVenue's, checked every CheckInterval seconds from the local character's HumanoidRootPart (VenueHere.at). In any
-- show venue the tempo follows that venue's music and beat (DancePlay) and the shake slider shows. Each venue's
-- Names.InVenue LocalPlayer attribute is true inside it alone: ECLIPSE's is InClubAttribute (Kit.ClubLife.Client).
-- THROW (the server takes throws in any show venue) and the disc's breath (while active with the venue's rig streamed in,
-- with the rig's Swell like the halo's glow: EdgeDisc.level, DanceHudLook) read the venue DanceHudVenue holds.
-- Place: the disc DANCE (EdgeName; an EdgeDisc) at its place among the right-edge discs, from ReplicatedStorage.DalbitPlayer.EdgeSlot
-- as every edge disc is placed (Kit.Display.EdgeButtons, the discs present by Kit.Display.EdgePresence; DANCE is always
-- present), re-placed when the screen, the panel, the head, the body's content or a disc's presence changes; its panel
-- opens to its left, centred on it as far as the screen's margins allow. One edge panel is open at a time
-- (EdgeSlot.panel), and it has no close button: its disc toggles it. The panel is as tall as its content, up to the
-- screen's height inside ScreenMargin; beyond that the tab's dances scroll under the tabs, the toggles and the speed
-- slider, which stay. While the panel shows, its box (the panel frame's Rect) is published through
-- ReplicatedStorage.DalbitPlayer.EdgeBox under Kit.Display.EdgeBoxAttribute and EdgeName, so the tools' hotbar keeps
-- clear of it; on a phone, while open, it covers the rail (Kit.Display.EdgeCoverAttribute, EdgeSlot.cover: the other discs
-- hide and its own stands alone, as every open edge panel's on a phone); DanceHudLook.showPanel, EdgeSlot.panel's apply, shows the frame before EdgeSlot names the panel open.
-- This script is the wiring; the parts are its sibling modules in ReplicatedStorage.DalbitClub, each with its contract:
--   DanceHudNames (every name), DanceHudConfig (the values and instances), DanceHudLayout and DanceHudRules (pure
--   geometry and rules, tested offline by studio/club/tests/dancehud.luau), DanceHudWidgets (the sheet's blocks),
--   DanceHudVenue (the venue the player is in), DanceHudSlider (the sliders: HudInputs.slider, its notches redrawn by
--   HudInputs.setNotches), DanceHudView (the
--   GUI, built from the shared HUD components in ReplicatedStorage.DalbitPlayer, and its placing), DanceHudDance (the dancing, the server's
--   pair calls, the character and the HUD's state) and DanceHudLook (the chips', tabs', switch's and disc's look, and
--   the disc's breath).
--   DanceHudControls is unused.
-- Mirror of studio/club/client/DanceHud.client.luau in the project folder; Rojo maps it to
-- ReplicatedStorage.DalbitClub.DanceHud (a Script, RunContext Client).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ReplicatedStorage.DalbitPlayer's modules, required by path below, are in the place's first snapshot
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudRules = require("./DanceHudRules")
local DanceHudView = require("./DanceHudView")
local ListenerClock = require("../DalbitMix/ListenerClock")
local DanceHudDance = require("./DanceHudDance")
local DanceHudLook = require("./DanceHudLook")
local DanceHudVenue = require("./DanceHudVenue")
local DanceTempo = require("./DanceTempo")
local ThrowNames = require("./ClubThrowNames")
local playerFolder = ReplicatedStorage.DalbitPlayer
local EdgeSlot = require(playerFolder.EdgeSlot)
local EdgeBox = require(playerFolder.EdgeBox)
local HudViewport = require(playerFolder.HudViewport)
local DancePlay = require(playerFolder.DancePlay)
local EmotePages = require(playerFolder.EmotePages)
local ProfileState = require(playerFolder.ProfileState)
-- the player system's names (the Sticks remote's verbs): its type from its fixed location (never run)
type EmoteNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.EmoteNames))
local EmoteNames = require(playerFolder:WaitForChild(N.Inst.EmoteNames)) :: EmoteNamesT

type Slice = DanceHudRules.Slice

local player = Players.LocalPlayer
local c = DanceHudConfig.read()
player:SetAttribute(c.speedAttribute, nil) -- untouched: the slider's default notch (DancePlay)

-- The tabs in order, each with its dances (EmotePages: the List's slices in its group, in the List's order): TABS
-- holds each tab's group (key and name) and slices; SLICES is all of them; PAIR the pair entry, if it is uploaded.
local PAGES = EmotePages.split(
	HttpService:JSONDecode(c.emotes:GetAttribute(N.Emotes.List) :: string),
	HttpService:JSONDecode(c.emotes:GetAttribute(N.Emotes.DanceTabs) :: string)
)
-- a page's slice (decoded JSON, Emotes.server's List in the shape EmoteList documents) as DanceHudRules' Slice: its
-- fields, each as published
local function sliceOf(raw: EmotePages.Slice): Slice
	return {
		name = raw.name,
		group = raw.group,
		key = raw.key,
		emote = raw.emote,
		id = raw.id,
		pair = raw.pair,
		pairId = raw.pairId,
		dance = raw.dance,
		loop = raw.loop,
		item = raw.item,
		price = raw.price,
	}
end
local TABS: { DanceHudRules.Tab } = {}
local SLICES: { Slice } = {}
local sliceByRaw: { [EmotePages.Slice]: Slice } = {}
for _, page in PAGES do
	local slices: { Slice } = {}
	for _, raw in page.slices do
		local slice = sliceOf(raw)
		sliceByRaw[raw] = slice
		table.insert(slices, slice)
	end
	table.insert(TABS, { group = page.group, slices = slices })
	table.move(slices, 1, #slices, #SLICES + 1, SLICES)
end
local rawPair = EmotePages.pair(PAGES)
local PAIR: Slice? = if rawPair ~= nil then sliceByRaw[rawPair] else nil

local eventOn, eventChanged = DancePlay.eventOf(c.life)
local venue = DanceHudVenue.new({
	player = player,
	life = c.life,
	houseEventOn = eventOn,
	houseEventChanged = eventChanged,
})

local function inClub(): boolean
	return venue.id() ~= nil
end

local dance = DancePlay.new({
	tempo = DanceTempo,
	life = c.life,
	lifeHere = venue.life,
	venue = venue.beat,
	hard = venue.hard,
	player = player,
	music = venue.music,
	inClub = inClub,
	clubChanged = venue.changed,
	eventOn = venue.eventOn,
	eventChanged = venue.eventChanged,
	now = function()
		return ListenerClock.now()
	end,
	speedAttribute = c.speedAttribute,
	speedDefault = c.speed.default,
	tempoPrefix = c.tempoPrefix,
	cuePrefix = c.cuePrefix,
	loadWait = c.loadWait,
})

-- the THROW chip's cooldown (display only): the last press, and the gap ClubThrow publishes on its floor folder
local lastThrow: number? = nil
local gapWarned = false
local function throwGap(): number?
	local floor = workspace:FindFirstChild(ThrowNames.Inst.Floor)
	local gap = if floor ~= nil then floor:GetAttribute(ThrowNames.Attr.Gap) else nil
	if type(gap) == "number" then
		return gap
	end
	if not gapWarned then
		gapWarned = true
		warn("DanceHud: no throw gap published (ClubThrow's floor folder is missing): THROW shows no cooldown")
	end
	return nil
end
local function throwReady(): boolean
	return DanceHudRules.throwReady(lastThrow, os.clock(), throwGap())
end

local state = DanceHudDance.newState()
local look: DanceHudLook.Look? = nil
local function refresh()
	if look ~= nil then
		look.refresh()
	end
end

local dancer = DanceHudDance.new({
	config = c,
	state = state,
	dance = dance,
	pair = PAIR,
	pool = DanceHudRules.randomPool(SLICES),
	inClub = inClub,
	refresh = refresh,
})

-- the HUD's lifetime: false once its GUI goes (its connections end, the club check and the cooldown's refresh stop)
local alive = true

-- THROW: the throw verb and the camera's look to the server, then the chip dims for the gap
local function throw()
	if not throwReady() then
		return -- the chip is dimmed: its cooldown is running
	end
	local camera = workspace.CurrentCamera
	if camera == nil then
		warn("DanceHud: no camera to aim the throw with; it is not sent")
		return
	end
	c.remotes.sticks:FireServer(EmoteNames.Sticks.Throw, camera.CFrame.LookVector)
	lastThrow = os.clock()
	refresh()
	local gap = throwGap()
	if gap ~= nil then
		task.delay(gap, function()
			if alive then
				refresh()
			end
		end)
	end
end

-- the disc's press toggles its panel through EdgeSlot.panel, which needs the look, so it is bound in wireInput
local edgeToggle: (() -> ())? = nil

local shakeScale = player:GetAttribute(N.Attr.ClubShakeScale)
local view = DanceHudView.build(c, {
	player = player,
	tabs = TABS,
	slices = SLICES,
	shakeValue = if type(shakeScale) == "number" then shakeScale else c.shake.default,
	onShake = function(v: number)
		player:SetAttribute(N.Attr.ClubShakeScale, v)
	end,
	speedValue = player:GetAttribute(c.speedAttribute) :: number?,
	onSpeed = function(v: number)
		player:SetAttribute(c.speedAttribute, v)
	end,
	-- what the speed slider shows follows the dance playing
	readSpeed = function(v: number?): (number, { number }?)
		local playing = state.playing
		return dance.reading(if playing ~= nil then DanceHudRules.nameOf(playing, state.mirrored) else nil, v)
	end,
	onTab = function(i: number)
		if look ~= nil then
			look.showTab(i)
		end
	end,
	-- the glowsticks switch asks the server; the switch flips at once (HudInputs). refresh sets it back to the
	-- server's attribute on a change, and once more after sticksSettle for a request the server ignored
	onSticks = function(on: boolean)
		c.remotes.sticks:FireServer(on)
		task.delay(c.sticksSettle, refresh)
	end,
	onRandom = function()
		dancer.toggleRandom(#dancer.randomChoices() > 0)
	end,
	onThrow = throw,
	onChoose = dancer.choose,
	onDisc = function()
		if edgeToggle ~= nil then
			edgeToggle()
		else
			warn("DanceHud: the disc was pressed before its panel was wired; the press is dropped")
		end
	end,
})
local connections: { RBXScriptConnection } = {}
local function hold(list: { RBXScriptConnection })
	table.move(list, 1, #list, #connections + 1, connections)
end

local hud = DanceHudLook.new({
	player = player,
	config = c,
	view = view,
	state = state,
	tabs = TABS,
	randomChoices = dancer.randomChoices,
	throwReady = throwReady,
	venue = venue.id,
})
look = hud

-- Input: the disc's panel and the profile's State (the chips, the tabs, the switch and the disc call the view's spec)
local function wireInput()
	table.insert(connections, player:GetAttributeChangedSignal(c.sticksAttribute):Connect(refresh))
	-- the disc toggles its panel, and another disc's panel closes it
	local edge = EdgeSlot.panel(player, c.edgeOpenAttribute, c.edgePresence, c.disc, hud.showPanel)
	hold(edge.connections)
	edgeToggle = edge.toggle
	-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
	hold(EdgeBox.publish(player, view.panel, EdgeBox.name(c.edgeBoxAttribute, c.disc)))
	-- each State: a dance the player can no longer use stops; the chips redraw
	table.insert(
		connections,
		ProfileState.changed:Connect(function()
			local playing = state.playing
			if playing ~= nil and not ProfileState.playable(playing) then
				dancer.stopDance()
			else
				refresh()
			end
		end)
	)
end

-- The server's pair calls (Emotes.server) and the character's hooks
local function wireServer()
	table.insert(connections, c.remotes.start.OnClientEvent:Connect(dancer.onStart))
	table.insert(connections, c.remotes.solo.OnClientEvent:Connect(dancer.onSolo))
	-- the server ended the dance
	table.insert(
		connections,
		c.remotes.stop.OnClientEvent:Connect(function()
			dancer.stopDance(true)
		end)
	)
	table.insert(connections, player.CharacterAdded:Connect(dancer.bind))
	if player.Character ~= nil then
		task.spawn(dancer.bind, player.Character)
	end
end

-- The disc's and the panel's places, re-placed as the screen, the panel or a disc's presence changes
local function wirePresence()
	local function rescale()
		DanceHudView.rescale(view, c, player)
	end
	rescale()
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
	end
	table.insert(connections, view.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
	table.insert(connections, view.panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
	table.insert(connections, view.head:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
	table.insert(connections, view.bodyList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale))
	hold(EdgeSlot.watch(player, c.edgePresence, rescale, c.edgeJumpAttribute, c.edgeCoverAttribute))
	table.insert(connections, player:GetAttributeChangedSignal(c.edgeOpenAttribute):Connect(rescale))
	hold(HudViewport.watch(rescale))
	refresh()
end

wireInput()
wireServer()
hold(hud.watchRig())
wirePresence()

-- in a venue: the tempo follows its music (DancePlay) and the shake slider shows; refresh takes up THROW and the breath
local function clubChanged()
	view.shake.root.Visible = inClub()
	dancer.syncGlass()
	refresh()
end
table.insert(connections, venue.changed:Connect(clubChanged))
clubChanged()

-- the HUD's lifetime: its connections and the club check end with its GUI
table.insert(
	connections,
	view.gui.Destroying:Connect(function()
		alive = false
		EdgeSlot.cover(player, c.edgeCoverAttribute, c.disc, false)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		venue.destroy()
	end)
)

-- the club check, every CheckInterval: the show venue the character is in, and the speed slider re-shown
task.spawn(function()
	while alive do
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild(N.Inst.HumanoidRootPart) else nil
		venue.check(if root ~= nil then (root :: BasePart).Position else nil)
		view.speed.show(player:GetAttribute(c.speedAttribute) :: number?)
		task.wait(c.live(N.Config.CheckInterval))
	end
end)
