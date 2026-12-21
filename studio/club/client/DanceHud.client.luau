--!strict
-- DANCE sheet. DanceHudDance owns playback, the server owns gear and pairing.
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
local ListenerClock = require("../DalbitMix/ListenerClock")
local DanceHudDance = require("./DanceHudDance")
local DanceHudLook = require("./DanceHudLook")
local DanceHudVenue = require("./DanceHudVenue")
local DanceTempo = require("./DanceTempo")
local ThrowNames = require("./ClubThrowNames")
local playerFolder = ReplicatedStorage.DalbitPlayer
local EdgeSlot = require(playerFolder.EdgeSlot)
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
local Fusion = require("../Packages/Fusion")
local Model = require("./DanceHudSheet")
local Grid = require("../DalbitPlayer/EmoteSheet")
local Edge = require("../DalbitPlayer/MoonEdge")
local Sheet = require("../DalbitPlayer/MoonSheet")
local EdgeDisc = require("../DalbitPlayer/EdgeDisc")
local Icons = require("../DalbitPlayer/EdgeIcons")
local scope = Fusion.scoped(Fusion)
local refreshView: (() -> ())? = nil
local function refresh()
	if refreshView ~= nil then
		refreshView()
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

local connections: { RBXScriptConnection } = {}
local function hold(list: { RBXScriptConnection })
	table.move(list, 1, #list, #connections + 1, connections)
end

local gui = scope:New("ScreenGui")({
	Name = N.Inst.Gui,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = c.displayOrder,
	ResetOnSpawn = false,
	Parent = player:WaitForChild(N.Inst.PlayerGui),
}) :: ScreenGui
local edge: EdgeSlot.Panel
local disc = EdgeDisc.new(gui, {
	name = c.disc,
	icon = Icons.Dance,
	label = N.Word.Dance,
	accent = c.accent,
	onActivated = function()
		edge.toggle()
	end,
})
local opened = false
local function sticks(): boolean
	return player:GetAttribute(c.sticksAttribute) == true
end
local function active(): boolean
	return DanceHudRules.isActive(opened, state.playing ~= nil, sticks())
end
local breath = DanceHudLook.new({ config = c, view = { gui = gui, disc = disc }, venue = venue.id }, active)
local page = scope:Value(Sheet.page(N.Word.Dance, nil, nil))
local function speedMeter(): Model.Meter
	local playing = state.playing
	local shown, steps = dance.reading(
		if playing ~= nil then DanceHudRules.nameOf(playing, state.mirrored) else nil,
		player:GetAttribute(c.speedAttribute) :: number?
	)
	local function value(v: number): number
		return if steps ~= nil then steps[math.round(v)] else v
	end
	return {
		label = N.Word.Speed,
		value = if steps ~= nil then table.find(steps, shown) or 1 else shown,
		min = if steps ~= nil then 1 else c.speed.min,
		max = if steps ~= nil then #steps else c.speed.max,
		step = if steps ~= nil then 1 else 10 ^ -c.decimals,
		format = function(v)
			return DanceHudRules.timesText(value(v), c.decimals, N.Word.Times)
		end,
		onChange = function(v)
			player:SetAttribute(c.speedAttribute, value(v))
		end,
	}
end
local function shakeMeter(): Model.Meter
	local shown = player:GetAttribute(N.Attr.ClubShakeScale)
	return {
		label = N.Word.Shake,
		value = if type(shown) == "number" then shown else c.shake.default,
		min = c.shake.min,
		max = c.shake.max,
		step = c.shake.step,
		format = function(v)
			return DanceHudRules.percentText(v, N.Word.Percent)
		end,
		onChange = function(v)
			player:SetAttribute(N.Attr.ClubShakeScale, v)
		end,
	}
end
local speed = scope:Value(speedMeter())
local shake = scope:Value(shakeMeter())
local function readSpeed()
	speed:set(speedMeter())
end
table.insert(connections, player:GetAttributeChangedSignal(c.speedAttribute):Connect(readSpeed))
table.insert(
	connections,
	player:GetAttributeChangedSignal(N.Attr.ClubShakeScale):Connect(function()
		shake:set(shakeMeter())
	end)
)
refreshView = function()
	if not alive then
		return
	end
	EdgeDisc.lit(disc, active())
	breath.update()
	if not opened then
		return
	end
	readSpeed()
	local model = Model.model({
		tabs = TABS,
		columns = c.columns,
		selected = state.tabIndex,
		playing = state.playing,
		sticks = sticks(),
		venue = inClub(),
		playable = ProfileState.playable,
		price = function(slice)
			return slice.price
		end,
		onChoose = dancer.choose,
		onTab = function(i)
			state.tabIndex = i
			refresh()
		end,
		onSticks = function(on)
			c.remotes.sticks:FireServer(on)
			task.delay(c.sticksSettle, refresh)
		end,
		onRandom = function()
			dancer.toggleRandom(#dancer.randomChoices() > 0)
		end,
		onThrow = throw,
		lastThrow = lastThrow,
		now = os.clock(),
		throwGap = if inClub() and sticks() then throwGap() else nil,
		randomReady = #dancer.randomChoices() > 0,
		randomOn = state.randomOn,
		speed = Fusion.peek(speed),
		shake = Fusion.peek(shake),
	})
	page:set(Grid.page(model))
end
edge = Edge.mount(scope, {
	accent = c.accent:Lerp(c.ledColor, Model.Tint.Accent),
	ringColor = c.accent:Lerp(c.ledColor, Model.Tint.Ring),
	player = player,
	gui = gui,
	disc = disc.root,
	name = c.disc,
	page = page,
	art = function() end,
	meters = { [N.Word.Speed] = speed, [N.Word.Shake] = shake },
	spacing = {
		ScreenMargin = c.margin,
		ButtonGap = c.buttonGap,
		ButtonSize = c.buttonSize,
		TargetSpacing = c.targetSpacing,
		RowGap = c.rowGap,
	},
	onOpen = function(show)
		opened = show
		if show then
			state.tabIndex = DanceHudRules.tabOf(TABS, state.playing) or state.tabIndex
		end
		refresh()
	end,
})
local function wireInput()
	table.insert(connections, player:GetAttributeChangedSignal(c.sticksAttribute):Connect(refresh))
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

wireInput()
wireServer()
hold(breath.watchRig())
-- in a venue: the tempo follows its music (DancePlay) and the shake slider shows; refresh takes up THROW and the breath
local function clubChanged()
	dancer.syncGlass()
	refresh()
end
table.insert(connections, venue.changed:Connect(clubChanged))
clubChanged()

script.Destroying:Once(function()
	alive = false
	refreshView = nil
	edge.close()
	for _, connection in connections do
		connection:Disconnect()
	end
	venue.destroy()
	EdgeDisc.destroy(disc)
	Fusion.doCleanup(scope)
end)
-- the club check, every CheckInterval: the show venue the character is in, and the speed slider re-shown
task.spawn(function()
	while alive do
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild(N.Inst.HumanoidRootPart) else nil
		venue.check(if root ~= nil then (root :: BasePart).Position else nil)
		if opened then
			readSpeed()
		end
		task.wait(c.live(N.Config.CheckInterval))
	end
end)
