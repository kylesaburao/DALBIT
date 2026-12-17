--!strict
-- The player DJ panel on each client (brief 61 items 89 to 93, 114 to 132 and 140; docs/detail-notes/61/dj-workflow.md
-- section 1 "The panel"), bound to one venue (MixBound: the hall, or HANMADANG while the player is there or holds its line or
-- decks; a change of venue drops the state, the strip, the track list and the waves and binds the new venue's, and the panel's
-- title is the venue's MixVenues panelTitle): while the
-- local player owns a deck in the venue's state (its MixVenues names.state Configuration in ReplicatedStorage, HallMix for the
-- hall), it shows MixPanelView, laid out by MixPanelLayout for the screen and the input in use, and driven by MixPanelInput.
-- Thin wiring: the state it draws, chooses verbs from and hands MixWave is the DJ's merged state, MixEngine.state of the
-- venue's chain (names.audio), with MixEngine.flags; it reads them again on each MixEngine.changed of that chain and repaints
-- at once, so a press shows the moment it is made (brief 61 item 193). It re-lays the panel out when the screen size or the
-- input kind (inputKind) changes (both through HudViewport; the DECKS disc also follows the camera, HudViewport.watchCamera), draws the state at MixConfig.Wave.StateHz while the panel is
-- open, shows the rating word MixNames.Remote.Rated brings for MixConfig.Rating.ShowSeconds, and sends the DJ's requests
-- through MixNames.Remote.Request: every deck verb through MixEngine.press (applied at once, sent stamped) and the continuous
-- values through MixEngine.set and stamp; LEAVE and INVITE B2B as they are. The panel is one of the edge panels (MixPanelEdge over EdgeSlot.panel, one open
-- at a time by Kit.Display.EdgeOpenAttribute, under Kit.Display.EdgeDecks): it opens when the player takes a deck, closing
-- whichever other edge panel is open, and closes when another opens or the player no longer owns a deck; the DECKS disc
-- (a right edge disc, and a button in the tab layout) closes and reopens it, and the panel's own close closes it. The edge disc (Kit.Display.EdgeDecks) stands among the
-- right-edge discs by EdgeSlot, in a GUI of its own under the topbar's inset as theirs are, present while the LocalPlayer
-- attribute Kit.Display.EdgeDecksAttribute is true, which this script sets locally while the player owns a deck and the
-- layout draws no DECKS disc of its own. While the panel shows it publishes the Panel frame's box (EdgeBox, under
-- Kit.Display.EdgeDecks), and the tools' hotbar hides under it; it holds the free mouse meanwhile (HudModal.shared,
-- under the same name), so first person can play it. The panel's pieces are built once, hidden
-- (MixPanelView.build), on the first closed relayout with a real screen, so the first open shows a Panel frame that has
-- its size already. The header's title row is laid out for the title it shows (MixPanelView.rowWidth). The layout
-- keeps the rail clear and the device's safe insets (MixPanelFit, from discGui's area inside the panel's GUI and EdgeSlot.extent); while the panel is open on a
-- phone (MixPanelFit.phone) it covers the rail, so the LocalPlayer attribute Kit.Display.EdgeCoverAttribute names the
-- DECKS disc and every other disc hides until it closes (EdgeSlot.shows; brief 61 item 158). Track titles are MixPanelNames.displayTitle's (no library
-- credit). It mounts MixWave (the waveforms, overviews, meters and the
-- phase meter) into the slot Frames when that module is present, warning once when it is not. LOAD opens the deck's track list and
-- MORE's INVITE B2B the guest picker (MixPanelLists, laid out by MixPanelLayout); the track list is the venue zone's Kit.Sound
-- Playlists and Party keys, timed by the venue's analyses (MixBound.tracks); the played marks are the venue's line strip's
-- (names.line) Played. While
-- the panel is open the hall's chat window is resized to the layout's chat rect (MixPanelChat). The deck name rows' air tags and
-- notices come from MixPanelAir, the load status from MixEngine.loadAttribute. The header's SONG is
-- MixPanelHeader.song of the played count; TURN CAP is MixPanelHeader.cap of the time left to the strip's CapEndsAt (hidden
-- with none). The header's tag is the deck holder's line notice (MixPanelHeader.lineNotice of the Player attribute
-- MixLineNames.Mine.Notice; the DJ LINE disc is hidden on the decks), on the DJ LINE panel's tag look and clock: the server's. A
-- notice arriving while the panel is closed opens it (MixPanelHeader.opensPanel, once per change of the attribute).
-- Access (MixPanelAccess; brief 61 items 153.3 and 157 BC-DJ-18): the panel shows while the player owns a deck, and stays,
-- read-only, once their handover is taken (the LocalPlayer attribute MixLineNames.Mine.State is HandingOver) until the line
-- clocks them out: then the header reads <NAME> HAS THE DECKS and only the way out acts. A deck a back to back partner owns
-- reads DECK B <NAME> with its controls unavailable, its meter live. The view paints and the input obeys the same
-- MixPanelAccess.available. LEAVE THE DECKS? asks first (MixLeaveConfirmView, MixLeaveConfirm's words; BC-DJ-2): while it shows,
-- no panel control acts, a pad's A and D-pad drive its buttons (STAY selected first) and B is STAY; STAY closes the panel too. The
-- DECKS disc, while the panel is open, and the console prompt's LEAVE THE DECKS press (MixLeaveAsk's event; the panel opens first if
-- closed) open it too. The key hint row
-- (MixKeyRow, MixKeyHints' tokens; BC-DJ-19) fills the layout's KeyRow rect: the keyboard row with a mouse, the gamepad row
-- with a pad (padHints).
-- While the player has the panel and it is closed, a prompt at the bound venue's console that only they see opens it again
-- (MixPanelReopenPrompt, its rules MixPanelReopen's; brief 61 item 198): the deck part where the venue has one, else the
-- JOIN point's, which the DJ's stand reaches. It sets MixReopenState, so MixLineHud hides its prompts while the panel is closed
-- (one console prompt per state: OPEN DECKS while the panel is closed, LEAVE THE DECKS while it is open).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MixPanel. Mirror of studio/player/client/MixPanel.client.luau.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local DeckMath = require("../DalbitMix/DeckMath")
local EdgeBox = require("./EdgeBox")
local EdgeDisc = require("./EdgeDisc")
local EdgeIcons = require("./EdgeIcons")
local EdgeSlot = require("./EdgeSlot")
local HudLook = require("./HudLook")
local HudModal = require("./HudModal")
local HudText = require("./HudText")
local HudViewport = require("./HudViewport")
local Kit = require("../DalbitShared/Kit")
local MixConfig = require("../DalbitMix/MixConfig")
local MixBound = require("./MixBound")
local MixEngine = require("./MixEngine")
local MixNames = require("../DalbitMix/MixNames")
local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLineView = require("../DalbitMix/MixLineView")
local MixKeyHints = require("../DalbitMix/MixKeyHints")
local MixKeyRow = require("./MixKeyRow")
local MixLeaveAsk = require("./MixLeaveAsk")
local MixLeaveConfirm = require("../DalbitMix/MixLeaveConfirm")
local MixLeaveConfirmView = require("./MixLeaveConfirmView")
local MixPanelAccess = require("../DalbitMix/MixPanelAccess")
local MixPanelChat = require("./MixPanelChat")
local MixPanelInput = require("./MixPanelInput")
local MixPanelEdge = require("./MixPanelEdge")
local MixPanelFit = require("../DalbitMix/MixPanelFit")
local MixPanelHeader = require("../DalbitMix/MixPanelHeader")
local MixPanelLists = require("./MixPanelLists")
local MixPanelMoveHold = require("./MixPanelMoveHold")
local MixPanelPage = require("./MixPanelPage")
local MixListHeaderRules = require("./MixListHeaderRules")
local MixTrackList = require("../DalbitMix/MixTrackList")
local MixPanelInputRules = require("../DalbitMix/MixPanelInputRules")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelReopenPrompt = require("./MixPanelReopenPrompt")
local MixPanelText = require("./MixPanelText")
local MixPanelView = require("./MixPanelView")
local MixState = require("../DalbitMix/MixState")
local PlayerNames = require("./PlayerNames")
local Scope = require("../DalbitShared/Scope")
local SettingsRules = require("./SettingsRules")
local whenChild = require("./LineWhenChild")

local MODULE = "MixPanel"
local MIX_WAVE = "MixWave" -- the sibling module that draws the waveforms and meters
local GUI_NAME = "MixPanel"
local DISC_GUI_NAME = "MixPanelDisc"
local D = Kit.Display
local DECKS_BOX = EdgeBox.name(D.EdgeBoxAttribute, D.EdgeDecks)
local InputKind, Tab = MixPanelNames.InputKind, MixPanelNames.Tab
local Element, DeckPart = MixPanelNames.Element, MixPanelNames.DeckPart
local Deck, Remote = MixNames.Deck, MixNames.Remote
local HALF = 0.5

type WaveDeps = {
	getState: () -> MixState.MixState?,
	tracks: MixPanelView.Tracks,
	led: Color3,
	ledDim: number?,
	now: () -> number,
}
type WaveMount = { show: (boolean) -> (), destroy: () -> (), levels: () -> { [string]: number } }
type MixWaveModule = { mount: (MixPanelView.Slots, WaveDeps) -> WaveMount }

local player = Players.LocalPlayer
local scope = Scope.new()
local moveHold = MixPanelMoveHold.new(player)
scope:add(moveHold.destroy)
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
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
scope:add(gui)
HudViewport.confine(gui)

local state: MixState.MixState? = nil -- the merged state as last read (MixEngine.state of container)
local container: string? = nil -- the bound venue's chain (MixVenues names.audio), whose merged state MixEngine holds
local rated: { [string]: string } = {}
local requestRemote: RemoteEvent? = nil
local open = false
local tab = Tab.DeckA
local moreOpen = false
local listDeck: string? = nil -- the deck whose LOAD list is open
local pickerOpen = false -- the INVITE B2B guest picker
local selectFirst = false -- the next list render moves the gamepad's selection to its first row
local played: { string } = {} -- the turn's played track keys (the line strip's Played)
local capEndsAt: number? = nil -- the server time the running turn reaches its cap (the line strip's CapEndsAt)
local ticking = false
local mountKey = ""
local mount: WaveMount? = nil
local lastKind: string? = nil -- the input kind the panel was last laid out for
local discShown = false -- the DECKS edge disc shows (its presence attribute is true)

-- the bound venue's tracks (bindTracks): its analyses, its zone's playlist and party keys, their titles and the list's sources
local tracks: MixBound.Tracks = {}
local trackKeys: { string } = {}
local titles: { [string]: string } = {}
local sources: { [string]: MixTrackList.Source } = {}
local function bindTracks(entry: MixBound.Entry)
	tracks, trackKeys, titles, sources = MixBound.tracks(entry), {}, {}, {}
	for _, list in { Kit.Sound.Playlists :: { [string]: { string } }, Kit.Sound.Party :: { [string]: { string } } } do
		local keys = list[entry.zone]
		if keys ~= nil then
			for _, key in keys do
				table.insert(trackKeys, key)
			end
		end
	end
	for _, key in trackKeys do
		local asset = (Kit.Sound.Assets :: { [string]: { name: string } })[key]
		if asset ~= nil then
			titles[key] = MixPanelNames.displayTitle(asset.name)
		end
	end
	for _, key in trackKeys do
		local analysis = tracks[key]
		local title = titles[key]
		if analysis ~= nil and title ~= nil then
			sources[key] = { title = title, beats = analysis.beats, duration = analysis.duration }
		end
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

-- the panel's access mode: Owner, ReadOnly after a taken handover, else Closed (MixPanelAccess.mode)
local function accessMode(): MixPanelAccess.ModeName
	local lineState = player:GetAttribute(MixLineNames.Mine.State)
	return MixPanelAccess.mode(ownsDeck(), if type(lineState) == "string" then lineState else nil)
end

-- the panel shows: a deck owned, or read-only after a taken handover
local function hasPanel(): boolean
	return accessMode() ~= MixPanelAccess.Mode.Closed
end

-- the name of the player who owns a deck, when it is someone else ("" for nobody or the local player)
local function holderOf(id: string): string
	local current = state
	local owner = if current ~= nil then current.decks[id].owner else 0
	if owner == 0 or owner == player.UserId then
		return ""
	end
	local other = Players:GetPlayerByUserId(owner)
	return if other ~= nil then other.DisplayName else ""
end

-- the bound venue's panel title (MixVenues' panelTitle: the hall's MixNames.Words.PanelTitle until a venue binds)
local panelTitle = MixNames.Words.PanelTitle

-- the header's title as shown: <NAME> HAS THE DECKS once a handover is taken (MixPanelAccess.title), else panelTitle
local function headerTitle(): string
	local holder = holderOf(Deck.A)
	if holder == "" then
		holder = holderOf(Deck.B)
	end
	local readOnly = MixPanelAccess.title(accessMode(), holder)
	return if readOnly ~= nil then readOnly else panelTitle
end

local extras: MixPanelView.Extras = {
	tracks = tracks,
	titles = titles,
	title = panelTitle,
	flags = {},
	rated = rated,
	phonesOn = {},
	loads = {},
}

local relayout: () -> ()
-- each deck's TOOLS page and shared size and QUANTIZE; a flip lays the panel out again
local page = MixPanelPage.new(function()
	relayout()
end)
local built = false -- the panel's pieces are made (view.build, on the first closed relayout with a real screen)
local view: MixPanelView.View
local available: (name: string) -> boolean
local refreshAccess: () -> ()
local lastResult: MixPanelLayout.Result?
local function inputKind(): string
	local last = UserInputService:GetLastInputType()
	if HudViewport.touch(last == Enum.UserInputType.Touch) then
		return InputKind.Touch
	end
	if string.find(last.Name, Enum.UserInputType.Gamepad1.Name, 1, true) == 1 then
		return InputKind.Gamepad
	end
	return InputKind.Mouse
end
-- the panel's open state among the edge panels; each change re-lays it out before the attribute names it (EdgeBox)
local edge = MixPanelEdge.new(player, D.EdgeOpenAttribute, D.EdgeDecks, function()
	relayout()
end)
for _, connection in edge.connections do
	scope:add(connection)
end
-- LEAVE THE DECKS? asks first: LEAVE sends the line's Leave, STAY (and B) closes the confirm and the panel (MixLeaveConfirm.closesPanel)
local confirm = MixLeaveConfirmView.new(gui, scope, function(button)
	local remote = requestRemote
	if button.verb ~= nil and remote ~= nil then
		remote:FireServer(MixPanelInputRules.plain(button.verb))
	elseif button.verb ~= nil then
		warnOnce(`{Remote.Request} is not there yet; LEAVE was dropped`)
	end
	refreshAccess()
	if MixLeaveConfirm.closesPanel(button) then
		edge.close()
	end
end)
local function openConfirm()
	local result = lastResult
	if result == nil or not result.open then
		return
	end
	listDeck, pickerOpen = nil, false -- a list's rows send on their own path, so none stays open under the confirm
	confirm.open(result.panel, result.scale, inputKind() == InputKind.Gamepad)
	refreshAccess()
end
local keyRow = MixKeyRow.new(gui, scope)
-- the access the panel follows, one snapshot (the mode, the decks the player owns, the confirm up) taken again on each change
-- of the state, the line's state or the confirm; the view is repainted only when it changes
local access: MixPanelAccess.Access = { mode = MixPanelAccess.Mode.Closed, mine = {} }
local asking = false
local accessKey = ""
-- the panel's own controls the player may use now: none while the confirm asks, else MixPanelAccess.available
available = function(name: string): boolean
	return not asking and MixPanelAccess.available(name, access)
end
-- a deck's playhead and its track's length as of now, for the jump arrows' rule (MixPanelAccess.playhead)
local function playheadOf(id: string): (number, number?)
	local current = state
	if current == nil then
		return 0, nil
	end
	local deck = current.decks[id]
	local analysis = tracks[deck.track]
	local duration = if analysis ~= nil then analysis.duration else nil
	return DeckMath.position(deck, workspace:GetServerTimeNow(), duration), duration
end
refreshAccess = function()
	local mine: { [string]: boolean } = {}
	local current = state
	local empty: { [string]: boolean } = {}
	local tools: { [string]: boolean } = {}
	local key = accessMode() .. tostring(confirm.isOpen())
	for _, id in Deck.Ids do
		mine[id] = current ~= nil and current.decks[id].owner == player.UserId
		empty[id] = current ~= nil and current.decks[id].track == MixNames.Encoding.NoTrack
		key ..= tostring(mine[id]) .. tostring(empty[id]) .. tostring(page.tools()[id] == true)
		tools[id] = page.tools()[id] == true
	end
	if key == accessKey then
		return
	end
	accessKey = key
	access = { mode = accessMode(), mine = mine, empty = empty, tools = tools, playhead = playheadOf }
	asking = confirm.isOpen()
	if access.mode == MixPanelAccess.Mode.ReadOnly then
		listDeck, pickerOpen = nil, false -- a read-only panel's lists close (their rows send on their own path)
	end
	view.setAccess(available)
end
-- the reopen prompt at the console, bound with the venue (MixBound.watch below); a press opens the closed panel
local reopen = MixPanelReopenPrompt.new(function()
	if not edge.isOpen() then
		edge.toggle()
	end
end)
-- the console prompt's press on the decks (MixLineHud, MixLeaveAsk): the panel opens if closed, then asks to leave
scope:add(MixLeaveAsk.event().Event:Connect(function()
	if not edge.isOpen() then
		edge.toggle()
	end
	openConfirm()
end))
-- a line notice arriving while the panel is closed opens it, so the header's tag shows it (brief 86 item 7.8); once per change of
-- the attribute, never per paint
scope:add(player:GetAttributeChangedSignal(MixLineNames.Mine.Notice):Connect(function()
	if MixPanelHeader.opensPanel(player:GetAttribute(MixLineNames.Mine.Notice), hasPanel(), edge.isOpen()) then
		edge.toggle()
	end
end))
-- whether a deck's controls are on screen now (its jog is in the last layout)
local function deckShown(id: string): boolean
	local result = lastResult
	return result ~= nil and result.elements[MixPanelNames.deck(id, DeckPart.Jog)] ~= nil
end
-- the one list close (the X, B): no deck list and no guest picker; it touches no deck state
local function closeList()
	local after = MixListHeaderRules.closed({ deck = listDeck, picker = pickerOpen })
	listDeck = after.deck
	pickerOpen = after.picker
	relayout()
end
local panelHooks: MixPanelInput.PanelHooks = {
	close = function()
		if confirm.isOpen() then
			confirm.back()
			return
		elseif listDeck ~= nil or pickerOpen then
			closeList()
			return
		elseif page.closeShown(deckShown) then
			return -- the TOOLS page closed (and the panel was laid out again): back on the face
		else
			edge.close()
		end
	end,
	toggle = function()
		if edge.isOpen() then
			openConfirm() -- on the decks the open panel's DECKS disc asks to leave (LEAVE, STAY)
		else
			edge.toggle()
		end
	end,
	toggleMore = function()
		moreOpen = not moreOpen
		pickerOpen = pickerOpen and moreOpen
		relayout()
	end,
	toggleList = function(id: string)
		listDeck = if listDeck == id then nil else id
		pickerOpen = false
		selectFirst = listDeck ~= nil
		relayout()
	end,
	listOpen = function(): boolean
		return listDeck ~= nil or pickerOpen or confirm.isOpen()
	end,
	toggleInvite = function()
		pickerOpen = not pickerOpen
		listDeck = nil
		selectFirst = pickerOpen
		relayout()
	end,
	setTab = function(name: string)
		tab = name
		listDeck = nil
		relayout()
	end,
	leave = function()
		openConfirm()
	end,
	isOpen = function(): boolean
		return open
	end,
}

local input: MixPanelInput.Input
-- the request remote, warned once when it isn't there yet
local function remoteFor(what: string): RemoteEvent?
	local remote = requestRemote
	if remote == nil then
		warnOnce(`{Remote.Request} is not there yet; {what} was dropped`)
	end
	return remote
end
-- the merged state now (nil while the venue's chain isn't built): what a press chooses its verb from
local function merged(): MixState.MixState?
	local chain = container
	return if chain ~= nil then MixEngine.state(chain) else nil
end
-- a deck verb: applied at once by the DJ's local layer, then sent with its Seq
local function press(request: MixPanelInputRules.Request)
	local chain, remote = container, remoteFor("a press")
	if chain == nil or remote == nil then
		return
	end
	local stamped = MixEngine.press(chain, request)
	if stamped ~= nil then
		remote:FireServer(stamped)
	end
end

view = MixPanelView.new(gui, scope, function(name: string, frame: GuiObject, entry: MixPanelLayout.Entry)
	input.onFrame(name, frame, entry)
	if name == Element.Panel then
		-- the panel's box while it shows, for the hotbar that hides under it (EdgeBox)
		for _, connection in EdgeBox.publish(player, frame, DECKS_BOX) do
			scope:add(connection)
		end
	end
end)
input = MixPanelInput.new({
	view = view,
	scope = scope,
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
	press = press,
	set = function(request: MixPanelInputRules.Request): boolean
		local chain = container
		return chain ~= nil and MixEngine.set(chain, request) == nil
	end,
	stamp = function(key: string)
		local chain, remote = container, remoteFor("a control's value")
		local stamped = if chain ~= nil and remote ~= nil then MixEngine.stamp(chain, key) else nil
		if remote ~= nil and stamped ~= nil then
			remote:FireServer(stamped)
		end
	end,
	getState = merged,
	setHeadphone = function(id: string, on: boolean, level: number)
		MixEngine.setHeadphone(id, on, level)
	end,
	available = function(name: string): boolean
		return available(name)
	end,
	panel = panelHooks,
	page = page,
})

-- the DECKS edge disc's own GUI, under the topbar's inset as every other edge disc's, so EdgeSlot's column is theirs
local discGui = Instance.new("ScreenGui")
discGui.Name = DISC_GUI_NAME
discGui.ResetOnSpawn = false
discGui.IgnoreGuiInset = false
discGui.Parent = gui.Parent
scope:add(discGui)
HudViewport.confine(discGui)
player:SetAttribute(D.EdgeDecksAttribute, nil)
scope:add(function()
	player:SetAttribute(D.EdgeDecksAttribute, nil)
	player:SetAttribute(DECKS_BOX, nil)
	if player:GetAttribute(D.EdgeCoverAttribute) == D.EdgeDecks then
		player:SetAttribute(D.EdgeCoverAttribute, nil)
	end
	if player:GetAttribute(D.EdgeOpenAttribute) == D.EdgeDecks then
		player:SetAttribute(D.EdgeOpenAttribute, nil)
	end
end)

local disc = EdgeDisc.new(discGui, {
	name = D.EdgeDecks,
	icon = EdgeIcons.Decks,
	label = MixNames.Words.Mixer,
	onActivated = panelHooks.toggle,
})
disc.root.AnchorPoint = Vector2.new(1, HALF)
disc.root.Visible = false

-- Kit.Display's spacing EdgeSlot places the disc by, and the HUD scale's clamp
local SPACING: SettingsRules.Sizes & EdgeSlot.Spacing = table.freeze({
	ReferenceHeight = D.ReferenceHeight,
	MinScale = D.MinScale,
	MaxScale = D.MaxScale,
	ScreenMargin = D.ScreenMargin,
	ButtonSize = D.ButtonSize,
	ButtonGap = D.ButtonGap,
	RowGap = D.RowGap,
	TargetSpacing = D.TargetSpacing,
})

-- what EdgeSlot places the rail by: the HUD scale, the discs present and on touch the jump button's top in discGui's px
local function railInputs(): (number, { [string]: boolean }, number?)
	local s = SettingsRules.scale(HudViewport.height(SPACING.ReferenceHeight), SPACING)
	local jump = EdgeBox.read(player, D.EdgeJumpAttribute, discGui.AbsolutePosition)
	return s, EdgeSlot.shown(player, D.EdgePresence), if jump ~= nil then jump.y else nil
end

-- the device's safe insets, screen px: discGui keeps to them, the panel's GUI spans the screen
local function safeInsets(): MixPanelFit.Safe
	local wp, ws, ap, as = gui.AbsolutePosition, gui.AbsoluteSize, discGui.AbsolutePosition, discGui.AbsoluteSize
	return {
		left = math.max(0, ap.X - wp.X),
		right = math.max(0, wp.X + ws.X - ap.X - as.X),
		bottom = math.max(0, wp.Y + ws.Y - ap.Y - as.Y),
	}
end

-- MixPanelFit's inputs, screen px, and the HUD scale: the device's safe insets and the rail's width from the screen's
-- right edge (EdgeSlot.extent of the discs present, the DECKS disc among them)
local function railFit(): (number, MixPanelFit.Safe, number)
	local s, present, jumpTop = railInputs()
	local _, count = EdgeSlot.index(D.EdgeButtons, D.EdgeDecks, present)
	local safe = safeInsets()
	return safe.right + EdgeSlot.extent(count, HudViewport.area(discGui).Y, s, SPACING, jumpTop, safe.right), safe, s
end

-- the disc's place among the right-edge discs present, at the HUD scale; it only places, never re-lays the panel out
local function placeDisc()
	local s, present, jumpTop = railInputs()
	local guiH, safeRight = HudViewport.area(discGui).Y, safeInsets().right
	local slot = EdgeSlot.place(D.EdgeButtons, D.EdgeDecks, present, guiH, s, SPACING, jumpTop, safeRight)
	-- while another panel covers the rail on a phone the disc hides (EdgeSlot.shows), as every other disc does
	local shows = EdgeSlot.shows(D.EdgeDecks, player:GetAttribute(D.EdgeCoverAttribute))
	disc.root.Visible = discShown and slot ~= nil and shows
	if slot ~= nil then
		disc.root.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.root.Position = UDim2.new(1, -slot.inset, HALF, -slot.rise)
	end
end
-- a disc coming or going or the jump button moving re-places the disc and re-lays the panel out beside the rail
for _, connection in
	EdgeSlot.watch(player, D.EdgePresence, function()
		placeDisc()
		relayout()
	end, D.EdgeJumpAttribute)
do
	scope:add(connection)
end
scope:add(discGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeDisc))
scope:add(player:GetAttributeChangedSignal(D.EdgeCoverAttribute):Connect(placeDisc))

local chat = MixPanelChat.new(scope)
local lists: MixPanelLists.Lists

-- a venue track's own tempo with the deck's tempo and nudge on it
local function deckBpm(deck: MixState.DeckState): number?
	local analysis = tracks[deck.track]
	if analysis == nil then
		return nil
	end
	return MixPanelInputRules.readoutBpm(analysis.beats, deck.tempo, deck.nudge)
end

local function trackSpec(id: string, current: MixState.MixState): MixPanelLists.Spec
	local other = if id == Deck.A then Deck.B else Deck.A
	local otherBpm = deckBpm(current.decks[other])
	local onDecks: { [string]: string } = {}
	for _, deckId in Deck.Ids do
		local track = current.decks[deckId].track
		if track ~= MixNames.Encoding.NoTrack then
			onDecks[track] = deckId
		end
	end
	local items: { MixPanelLists.Item } = {}
	for _, row in MixTrackList.rows(trackKeys, sources, otherBpm, played, onDecks) do
		table.insert(items, { id = row.key, title = row.title, detail = MixTrackList.detail(row) })
	end
	local header, note = MixTrackList.header(id, other, otherBpm)
	return { header = header, note = note, items = items, empty = nil }
end

-- Hall presence is not published to clients, so the picker lists every other player in the server.
local function guestSpec(): MixPanelLists.Spec
	warnOnce("the hall's presence is not published to clients, so the guest picker lists every other player")
	local items: { MixPanelLists.Item } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(items, { id = tostring(other.UserId), title = other.DisplayName, detail = nil })
		end
	end
	return { header = MixNames.Words.InviteB2b, note = "", items = items, empty = MixNames.Words.NoGuests }
end

local function renderLists()
	local result = lastResult
	local current = state
	if result == nil or not open or current == nil then
		return
	end
	local id = listDeck
	local listName = if id ~= nil then MixPanelNames.deck(id, DeckPart.TrackList) else Element.GuestPicker
	if id ~= nil then
		lists.render(listName, view.frames[listName], trackSpec(id, current), result.scale)
	elseif pickerOpen then
		lists.render(listName, view.frames[listName], guestSpec(), result.scale)
	else
		return
	end
	if selectFirst and inputKind() == InputKind.Gamepad then
		local row = lists.firstRow(listName)
		if row ~= nil then
			selectFirst = false
			GuiService.SelectedObject = row
		end
	end
end

lists = MixPanelLists.new(scope, function(name: string, rowId: string)
	local deckId = listDeck
	if name == Element.GuestPicker then
		local guest = tonumber(rowId)
		if guest == nil then
			warnOnce(`a guest row named {rowId} is not a user id; nothing was sent`)
			return
		end
		local remote = remoteFor("an invite")
		if remote ~= nil then
			remote:FireServer(MixPanelInputRules.invite(guest))
		end
		pickerOpen = false
		moreOpen = false
		relayout()
	elseif deckId ~= nil and name == MixPanelNames.deck(deckId, DeckPart.TrackList) then
		press(MixPanelInputRules.load(deckId, rowId, workspace:GetServerTimeNow()))
		-- the list stays for a second pick only where LOAD is still on screen (the full panel), on a deck that is playing, since
		-- LOAD on an audible deck asks for a second load inside the replace window; in the tabs it covers LOAD, so it closes
		local current, shown = state, lastResult
		local stays = current ~= nil
			and current.decks[deckId].playing
			and shown ~= nil
			and shown.mode == MixPanelNames.Mode.Full
		if not stays then
			listDeck = nil
			relayout()
		end
	end
end, closeList)

local function waveSlotsKey(slots: MixPanelView.Slots): string
	local parts: { string } = {}
	for _, id in Deck.Ids do
		local deck = slots.decks[id]
		table.insert(parts, `{deck.lane ~= nil}{deck.overview ~= nil}{deck.tag ~= nil}{deck.count ~= nil}{#deck.cells}`)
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
		getState = merged,
		tracks = tracks,
		led = HudLook.color(HudLook.Name.Led),
		ledDim = Kit.Display.LedDim,
		now = function(): number
			return workspace:GetServerTimeNow()
		end,
	})
end

local ENABLED = "Enabled"
local function showWave()
	local current = mount
	if current ~= nil then
		current.show(open and gui.Enabled)
	end
end
scope:add(gui:GetPropertyChangedSignal(ENABLED):Connect(showWave))

-- the open panel drawn from the merged state now
local function paint()
	state = merged()
	extras.phonesOn = { [Deck.A] = input.phones(Deck.A), [Deck.B] = input.phones(Deck.B) }
	for _, id in Deck.Ids do
		local status = player:GetAttribute(MixEngine.loadAttribute(id))
		extras.loads[id] = if type(status) == "string" then status else nil
	end
	local mode = accessMode()
	extras.title = headerTitle()
	extras.tools = page.tools()
	extras.grid = { [Deck.A] = page.settings(Deck.A), [Deck.B] = page.settings(Deck.B) }
	-- a deck another player owns names them while the panel is the player's own (a back to back partner's)
	local deckWords: { [string]: string } = {}
	extras.deckWords = deckWords
	for _, id in Deck.Ids do
		deckWords[id] = MixPanelAccess.deckWord(id, if mode == MixPanelAccess.Mode.Owner then holderOf(id) else nil)
	end
	local now = workspace:GetServerTimeNow()
	extras.cap = MixPanelHeader.cap(if capEndsAt ~= nil then capEndsAt - now else nil)
	extras.lineNotice = MixPanelHeader.lineNotice(player:GetAttribute(MixLineNames.Mine.Notice), hasPanel())
	view.render(state, now, extras)
	renderLists()
end

local function tick()
	if not open then
		ticking = false
		return
	end
	paint()
	task.delay(1 / MixConfig.Wave.StateHz, tick)
end

relayout = function()
	local size = HudViewport.area(gui)
	open = hasPanel() and edge.isOpen() and size.X > 0 and size.Y > 0
	moveHold.set(open)
	HudModal.shared().hold(D.EdgeDecks, open)
	if not open then
		listDeck, pickerOpen, moreOpen = nil, false, false
		page.reset()
		confirm.close()
		refreshAccess()
	end
	local kind = inputKind()
	lastKind = kind
	local display = MixPanelView.display()
	local rail, safe, hud = railFit()
	local words = HudText.upper(headerTitle())
	local layoutInput: MixPanelLayout.Input = {
		viewport = { w = math.max(size.X, 1), h = math.max(size.Y, 1) },
		kind = kind,
		display = display,
		open = open,
		tab = tab,
		moreOpen = moreOpen,
		listDeck = listDeck,
		pickerOpen = pickerOpen,
		tools = page.tools(),
		rail = rail,
		safe = safe,
		topbar = HudViewport.topbar(),
		hud = hud,
		padHints = true, -- MixKeyRow draws the gamepad's row too
		-- the header's title row grows to the title shown (the layout's Title tone, a Value)
		title = { words = words, width = MixPanelView.rowWidth(MixPanelNames.Tone.Value, words) },
		measure = MixPanelText.rowWidth, -- every word laid out at its measured width, so labels show whole
	}
	local result = MixPanelLayout.compute(layoutInput)
	if not open and not built and size.X > 0 and size.Y > 0 then
		-- the panel's pieces made once, hidden, before any take, so the first open shows a Panel frame that already has
		-- its size (EdgeBox reads it as the frame shows); the closed layout below then hides them
		built = true
		layoutInput.open = true
		view.build(MixPanelLayout.compute(layoutInput))
	end
	-- on a phone the open panel covers the rail, which keeps only the DECKS disc (the panel's own, in its header)
	-- it clears only its own cover: another panel's (the DJ LINE panel's on a phone) stays
	local cover = if open and MixPanelFit.phone(size.X, display, rail, hud) then D.EdgeDecks else nil
	local current = player:GetAttribute(D.EdgeCoverAttribute)
	if cover ~= nil and current ~= cover then
		player:SetAttribute(D.EdgeCoverAttribute, cover)
	elseif cover == nil and current == D.EdgeDecks then
		player:SetAttribute(D.EdgeCoverAttribute, nil)
	end
	lastResult = result
	local picked = GuiService.SelectedObject
	if listDeck == nil and not pickerOpen and picked ~= nil and picked:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil -- a closed list's row is not left selected
	end
	view.layout(result)
	refreshAccess() -- TOOLS reads the pages now open
	input.setLayout(result)
	input.setOpen(open)
	local keys = result.elements[Element.KeyRow]
	local tokens = if kind == InputKind.Gamepad then MixKeyHints.gamepad() else MixKeyHints.keyboard()
	keyRow.show(if open and keys ~= nil then keys.rect else nil, tokens, 1) -- the key row is laid out in screen px
	if confirm.isOpen() then
		openConfirm() -- placed again over the panel where it now stands
	end
	local chatEntry = result.elements[Element.Chat]
	chat.place(if open and chatEntry ~= nil then chatEntry.rect else nil, size)
	local tabsDisc = result.elements[Element.DecksDisc] ~= nil
	EdgeDisc.lit(disc, open)
	if open then
		renderLists()
		mountWave()
		if not ticking then
			ticking = true
			tick()
		end
	end
	showWave()
	-- last, as the presence attribute's change re-places every edge disc
	local shown = hasPanel() and not tabsDisc
	if shown ~= discShown then
		discShown = shown
		placeDisc()
		player:SetAttribute(D.EdgeDecksAttribute, if shown then true else nil)
	end
	reopen.show(hasPanel(), open)
end

-- the merged state and flags read again (MixEngine.changed of the bound chain): the panel opens on a take, closes when the
-- player no longer holds a deck (past a taken handover), and repaints at once while open
local function pull()
	local chain = container
	local had = hasPanel()
	state = merged()
	local flags = if chain ~= nil then MixEngine.flags(chain) else nil
	extras.flags = if flags ~= nil then flags else {}
	local has = hasPanel()
	edge.owned(has) -- taking a deck opens the panel and losing it (past a taken handover) closes it, each re-laying it out
	refreshAccess()
	if has ~= had or edge.isOpen() ~= open then
		relayout()
	elseif open then
		paint()
	end
end

-- the line's state for the player: a taken handover keeps the panel, read-only, until the line clocks them out
scope:add(player:GetAttributeChangedSignal(MixLineNames.Mine.State):Connect(function()
	pull()
	edge.owned(hasPanel())
	refreshAccess()
	relayout()
end))

-- the bound venue (MixBound): its tracks, its state and its line strip, each dropped on a change of venue
MixBound.watch(scope, function(entry: MixBound.Entry, bound: Scope.Scope)
	bindTracks(entry)
	extras.tracks, extras.titles = tracks, titles
	panelTitle = entry.panelTitle
	extras.title = panelTitle
	container = entry.names.audio
	played, capEndsAt, extras.song = {}, nil, nil
	reopen.bind(entry, bound)
	-- MixWave mounts again over the venue's analyses
	mountKey = ""
	local waves = mount
	if waves ~= nil then
		waves.destroy()
		mount = nil
	end
	bound:add(MixEngine.changed:Connect(function(chain: string)
		if chain == entry.names.audio and container == chain then
			pull()
		end
	end))
	whenChild(ReplicatedStorage, entry.names.line, bound, function(config: Instance)
		local function read()
			local strip = MixLineView.stripOf(function(name: string): unknown
				return config:GetAttribute(name)
			end)
			played = MixLineView.playedKeys(strip.played)
			extras.song = MixPanelHeader.song(#played)
			capEndsAt = strip.capEndsAt
		end
		read()
		bound:add(config.AttributeChanged:Connect(read))
	end)
	edge.owned(hasPanel())
	refreshAccess()
	relayout()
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
for _, connection in
	HudViewport.watch(function()
		placeDisc()
		relayout()
	end)
do
	scope:add(connection)
end
for _, connection in
	HudViewport.watchCamera(function()
		placeDisc()
		relayout()
	end)
do
	scope:add(connection)
end
-- the topbar's band bounds the tabs panel's top (MixPanelFit.tabsHeight)
scope:add(HudViewport.watchTopbar(relayout))
-- mouse, keyboard and every other input share one kind, so only a change of kind re-lays the panel out
scope:add(UserInputService.LastInputTypeChanged:Connect(function()
	if open and inputKind() ~= lastKind then
		relayout()
	end
end))
scope:add(function()
	local current = mount
	if current ~= nil then
		current.destroy()
	end
	HudModal.shared().hold(D.EdgeDecks, false)
end)
relayout()
