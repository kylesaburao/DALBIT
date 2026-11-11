--!strict
-- The hall player DJ panel on each client (brief 61 items 89 to 93 and 114 to 132; docs/detail-notes/61/dj-workflow.md
-- section 1 "The panel"): while the local player owns a deck in the published state (the HallMix Configuration in
-- ReplicatedStorage), it shows MixPanelView, laid out by MixPanelLayout for the screen and the input in use, and driven by
-- MixPanelInput. Thin wiring: it decodes the state when an attribute changes (event driven, one decode per change burst),
-- re-lays the panel out when the screen size or the last input kind changes, draws the state at MixConfig.Wave.StateHz while
-- the panel is open, shows the rating word MixNames.Remote.Rated brings for MixConfig.Rating.ShowSeconds, and sends the DJ's
-- requests through MixNames.Remote.Request. The panel opens when the player takes a deck and the DECKS disc (a right edge
-- disc, and a button in the tab layout) closes and reopens it. It mounts MixWave (the waveforms, overviews, meters and the
-- phase meter) into the slot Frames when that module is present, warning once when it is not.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MixPanel. Mirror of studio/player/client/MixPanel.client.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local HallTrackData = require("../DalbitClub/HallTrackData")
local EdgeDisc = require("./EdgeDisc")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local Kit = require("../DalbitShared/Kit")
local MixConfig = require("../DalbitMix/MixConfig")
local MixEngine = require("./MixEngine")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelInput = require("./MixPanelInput")
local MixPanelInputRules = require("../DalbitMix/MixPanelInputRules")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelView = require("./MixPanelView")
local MixState = require("../DalbitMix/MixState")
local PlayerNames = require("./PlayerNames")
local Scope = require("../DalbitShared/Scope")
local whenChild = require("./LineWhenChild")

local MODULE = "MixPanel"
local MIX_WAVE = "MixWave" -- the sibling module that draws the waveforms and meters
local GUI_NAME = "MixPanel"
local DISC_NAME = "DecksDisc"
local InputKind, Tab = MixPanelNames.InputKind, MixPanelNames.Tab
local Deck, Attr, Remote = MixNames.Deck, MixNames.Attr, MixNames.Remote
local HALF = 0.5

type WaveDeps = {
	getState: () -> MixState.MixState?,
	tracks: MixPanelView.Tracks,
	led: Color3,
	ledDim: number?,
	now: () -> number,
}
type MixWaveModule = { mount: (MixPanelView.Slots, WaveDeps) -> { destroy: () -> () } }

local player = Players.LocalPlayer
local scope = Scope.new()
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if not warned[reason] then
		warned[reason] = true
		warn(`{MODULE}: {reason}`)
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
scope:add(gui)

local state: MixState.MixState? = nil
local stateDirty = false
local rated: { [string]: string } = {}
local flags: { [string]: { loadAgainUntil: number, syncRefusedAt: number, nextDj: boolean } } = {}
local requestRemote: RemoteEvent? = nil
local open = false
local userClosed = false
local tab = Tab.DeckA
local moreOpen = false
local ticking = false
local mountKey = ""
local mount: { destroy: () -> () }? = nil
local holds = MixPanelInputRules.newHold()
local lastResult: MixPanelLayout.Result? = nil

local zone = MixConfig.Audio.HallZone
local trackKeys: { string } = {}
for _, list in { Kit.Sound.Playlists :: { [string]: { string } }, Kit.Sound.Party :: { [string]: { string } } } do
	local keys = list[zone]
	if keys ~= nil then
		for _, key in keys do
			table.insert(trackKeys, key)
		end
	end
end
local titles: { [string]: string } = {}
for _, key in trackKeys do
	local asset = (Kit.Sound.Assets :: { [string]: { name: string } })[key]
	if asset ~= nil then
		titles[key] = asset.name
	end
end

local function ownsDeck(): boolean
	local current = state
	if current == nil then
		return false
	end
	for _, id in Deck.Ids do
		if current.decks[id].owner == player.UserId then
			return true
		end
	end
	return false
end

local function readFlags(config: Instance)
	for _, id in Deck.Ids do
		local until_ = config:GetAttribute(Attr.key(id, Attr.Flag.LoadAgainUntil))
		local refused = config:GetAttribute(Attr.key(id, Attr.Flag.SyncRefusedAt))
		local nextDj = config:GetAttribute(Attr.key(id, Attr.Flag.NextDj))
		flags[id] = {
			loadAgainUntil = if type(until_) == "number" then until_ else 0,
			syncRefusedAt = if type(refused) == "number" then refused else 0,
			nextDj = nextDj == true,
		}
	end
end

local extras: MixPanelView.Extras = {
	tracks = HallTrackData,
	titles = titles,
	title = nil,
	flags = flags,
	rated = rated,
	phonesOn = {},
	held = function(name: string, published: number, now: number): number
		return MixPanelInputRules.read(holds, name, now, published)
	end,
}

local relayout: () -> ()
local panelHooks: MixPanelInput.PanelHooks = {
	close = function()
		userClosed = true
		relayout()
	end,
	toggle = function()
		userClosed = not userClosed
		relayout()
	end,
	toggleMore = function()
		moreOpen = not moreOpen
		relayout()
	end,
	setTab = function(name: string)
		tab = name
		relayout()
	end,
	leave = function()
		local remote = requestRemote
		if remote ~= nil then
			remote:FireServer(MixPanelInputRules.plain(MixNames.Verb.Leave))
		end
	end,
	isOpen = function(): boolean
		return open
	end,
}

local view: MixPanelView.View
local input: MixPanelInput.Input
local function send(request: MixPanelInputRules.Request)
	local remote = requestRemote
	if remote == nil then
		warnOnce(`{Remote.Request} is not there yet; a request was dropped`)
		return
	end
	remote:FireServer(request)
end

view = MixPanelView.new(gui, scope, function(name: string, frame: GuiObject, entry: MixPanelLayout.Entry)
	input.onFrame(name, frame, entry)
end)
input = MixPanelInput.new({
	view = view,
	holds = holds,
	scope = scope,
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
	send = send,
	getState = function(): MixState.MixState?
		return state
	end,
	trackKeys = trackKeys,
	setHeadphone = function(id: string, on: boolean, level: number)
		MixEngine.setHeadphone(id, on, level)
	end,
	panel = panelHooks,
})

local disc = EdgeDisc.new(gui, {
	name = DISC_NAME,
	icon = HudIcons.Name.note,
	label = MixNames.Words.Mixer,
	onActivated = panelHooks.toggle,
})
disc.root.AnchorPoint = Vector2.new(1, HALF)
disc.root.Position = UDim2.new(1, -HudLook.number(HudLook.Name.ScreenMargin), HALF, 0)
disc.root.Visible = false

local function inputKind(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return InputKind.Touch
	end
	if string.find(last.Name, Enum.UserInputType.Gamepad1.Name, 1, true) == 1 then
		return InputKind.Gamepad
	end
	return InputKind.Mouse
end

local function waveSlotsKey(slots: MixPanelView.Slots): string
	local parts: { string } = {}
	for _, id in Deck.Ids do
		local deck = slots.decks[id]
		table.insert(parts, `{deck.waveform ~= nil}{deck.overview ~= nil}{#deck.cells}`)
	end
	table.insert(parts, tostring(slots.phaseMeter ~= nil))
	return table.concat(parts, ",")
end

local function mountWave()
	local slots = view.slots(Kit.Display.LedDim)
	local key = waveSlotsKey(slots)
	if key == mountKey then
		return
	end
	mountKey = key
	local current = mount
	if current ~= nil then
		current.destroy()
		mount = nil
	end
	local module = script.Parent and script.Parent:FindFirstChild(MIX_WAVE)
	if module == nil then
		warnOnce(`{MIX_WAVE} is not present; the waveforms and meters stay empty`)
		return
	end
	local wave = require(module) :: MixWaveModule
	mount = wave.mount(slots, {
		getState = function(): MixState.MixState?
			return state
		end,
		tracks = HallTrackData,
		led = HudLook.color(HudLook.Name.Led),
		ledDim = Kit.Display.LedDim,
		now = function(): number
			return workspace:GetServerTimeNow()
		end,
	})
end

local function tick()
	if not open then
		ticking = false
		return
	end
	extras.phonesOn = { [Deck.A] = input.phones(Deck.A), [Deck.B] = input.phones(Deck.B) }
	view.render(state, workspace:GetServerTimeNow(), extras)
	task.delay(1 / MixConfig.Wave.StateHz, tick)
end

relayout = function()
	local size = gui.AbsoluteSize
	open = ownsDeck() and not userClosed and size.X > 0 and size.Y > 0
	local result = MixPanelLayout.compute({
		viewport = { w = math.max(size.X, 1), h = math.max(size.Y, 1) },
		kind = inputKind(),
		display = MixPanelView.display(),
		open = open,
		tab = tab,
		moreOpen = moreOpen,
	})
	lastResult = result
	view.layout(result)
	input.setLayout(result)
	input.setOpen(open)
	local owns = ownsDeck()
	local tabsDisc = result.elements[MixPanelNames.Element.DecksDisc] ~= nil
	disc.root.Visible = owns and not tabsDisc
	EdgeDisc.lit(disc, open)
	if open then
		mountWave()
		if not ticking then
			ticking = true
			tick()
		end
	end
end

local function decode(config: Instance)
	stateDirty = false
	local decoded, reason = MixState.decode(config:GetAttributes())
	if decoded == nil then
		warnOnce(`the state could not be read: {reason}`)
		return
	end
	local wasOwner = ownsDeck()
	state = decoded
	readFlags(config)
	if ownsDeck() and not wasOwner then
		userClosed = false
	end
	local owns = ownsDeck()
	if owns ~= wasOwner or (owns and not userClosed) ~= open then
		relayout()
	end
end

whenChild(ReplicatedStorage, MixNames.State.Name, scope, function(config: Instance)
	decode(config)
	scope:add(config.AttributeChanged:Connect(function()
		if not stateDirty then
			stateDirty = true
			task.defer(decode, config)
		end
	end))
end)

whenChild(ReplicatedStorage, Remote.Parent, scope, function(folder: Instance)
	whenChild(folder, Remote.Request, scope, function(remote: Instance)
		if remote:IsA("RemoteEvent") then
			requestRemote = remote
		else
			warnOnce(`{Remote.Request} is a {remote.ClassName}, not a RemoteEvent`)
		end
	end)
	whenChild(folder, Remote.Rated, scope, function(remote: Instance)
		if not remote:IsA("RemoteEvent") then
			warnOnce(`{Remote.Rated} is a {remote.ClassName}, not a RemoteEvent`)
			return
		end
		scope:add(remote.OnClientEvent:Connect(function(deck: unknown, rating: unknown)
			if type(deck) ~= "string" or type(rating) ~= "string" or (deck ~= Deck.A and deck ~= Deck.B) then
				warnOnce(`a malformed {Remote.Rated} event was dropped`)
				return
			end
			rated[deck] = rating
			task.delay(MixConfig.Rating.ShowSeconds, function()
				if rated[deck] == rating then
					rated[deck] = nil
				end
			end)
		end))
	end)
end)

scope:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
scope:add(UserInputService.LastInputTypeChanged:Connect(function()
	local result = lastResult
	if result ~= nil and open then
		relayout()
	end
end))
scope:add(function()
	local current = mount
	if current ~= nil then
		current.destroy()
	end
end)
relayout()
