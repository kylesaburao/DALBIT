--!strict
-- The MOON disc, its panel and the points toast (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 21, 22,
-- 26, 28 and 29; brief 25 Answers 1; README section 30), on each client, for every player. This script wires the
-- panel's modules together; each module's header is the contract for its part:
--   MoonPanel     the ScreenGui, the disc, the panel's header (MOON and the big figure or PROFILE UNAVAILABLE, the
--                 warn mark with SAVING OFF while saving is off, the tab track) and body, laid out wide (UIScale p) or
--                 compact (UIScale 1) by MoonLayout for the shown tab's sizing (MoonTabs), the disc at its edge slot
--   MoonGlass     the panel's glass by daylight, while it is open; MoonInput its gamepad keys and touch controls
--   TopStack      the top-centre HUD rows, hidden while the panel is open (the staff's banner hides itself by the
--                 open edge panel's attribute)
--   MoonLook      the drawing kit the panel and its tabs are made of, with the seam to the spec's shared components
--   MoonPane, MoonPreview   the panel's one item pane (SHOP, OWNED and STORE show their picked item in it) and its one
--                 item preview with the live budget, made here and handed to the tabs as draw.pane and draw.preview;
--                 the pane's GET MOON and VIEW PASS show STORE on the tile asked for (MoonStoreTab.focusOn)
--   MoonShopTab, MoonStoreTab, MoonOwnedTab, MoonAlbumTab, MoonStatsTab, MoonEventsTab
--                 the tabs (Kit.MoonPanel.Tabs; MoonNames.Tab), each registered with MoonTabs (the registry any client
--                 module adds a tab through: GOALS is the goals' own) with its sizing: SHOP, STORE and OWNED Full
--                 (SHOP and OWNED Content, from MoonShopTab's fit, while an item is open alone in a phone's room),
--                 ALBUM Pane, STATS and EVENTS (each sized from its model, its fact tab's fit) Content. The panel's track shows the registered tabs in Kit's order and
--                 is made anew when a registration comes
--   MoonStoreRules the STORE tab's rows
--   MoonRing      the disc's look (EdgeDisc lit and motion); MoonToast the points toast; MoonScroll a shop request's scroll; MoonRequests the
--                 requests to the profile server; FlashNotice the flashing-lights notice, shown through the toast
--   MoonHudState  the panel's state, one record this script owns and hands to the others
-- The disc. MOON on the right edge (Kit.MoonPanel.EdgeSelf among Kit.Display.EdgeButtons, between EMOTE and PHOTO),
-- placed among the discs present on every rescale and whenever a disc comes or goes or the touch jump button's box
-- (Kit.Display.EdgeJumpAttribute) changes (EdgeSlot.watch). It is lit while the panel is open (MoonRing).
-- The panel. The disc toggles it (an edge disc's panel has no close key), and it is one of the edge panels of which one
-- is open at a time (EdgeSlot.panel, by Kit.Display.EdgeOpenAttribute). A tap on the tab track, or a gamepad's LB or
-- RB, shows its tab (the profile tabs unavailable until a State arrives; EVENTS always); B steps back in the shown tab
-- (draw.back: a confirm cancelled, GIFT TO closed, a compact item back to its grid) and else closes the panel. The
-- profile tabs are drawn anew from the state on each change (render); EVENTS too, and in place between (its refresh). ALBUM is one
-- MoonAlbumTab for the panel's life, hidden (its
-- living cards still and out of view) whenever the panel closes or another tab shows, destroyed with the HUD's GUI. A
-- tap on a dimmed dance or emote (ProfileState.openShop, from the DANCE panel or the emote wheel) opens the panel on
-- SHOP (Kit.MoonPanel.ShopTab) with that item tapped and scrolled to (MoonScroll); a tap on another item, a tab or the
-- disc drops the request; without a State the panel opens on EVENTS as ever, SHOP chosen for when one arrives. A
-- display's prompt in the world (the boutique's vitrines and table, the 151 lift hall's vitrine: a ProximityPrompt
-- tagged Kit.MoonPanel.ShopPromptTag) opens SHOP the same way, at the item its ShopPromptItemAttribute names. ALBUM,
-- while shown, redraws when the character's held-item attributes change (HOLD); no other tab does (the pane's GIFT TO
-- follows the players itself). While the panel shows it publishes its box (EdgeBox), so the tools' hotbar keeps clear
-- of it, and holds the free mouse (HudModal.shared, under Kit.MoonPanel.EdgeSelf), so first person can click it.
-- The profile. ReplicatedStorage.<Folder> (Kit.Profile.Client) is the profile server's: its Config (the catalogue and
-- the star roster, each JSON, by Kit.MoonPanel's CatalogueAttribute and StarsAttribute), State (the player's view as
-- JSON), Toast (finished words) and Request. State's one listener is ReplicatedStorage.DalbitPlayer.ProfileState, which
-- decodes it (MoonRules.state) for this panel, the DANCE panel and the emote wheel alike; this script reads the view
-- through it and wires Config, Toast and Request itself. None of it is waited on: until State arrives the profile tabs
-- are unavailable and EVENTS is shown, so the disc and its EVENTS tab stand in a place without the server. A Config
-- attribute that doesn't decode is warned once per attribute and reads as empty (SHOP and OWNED show PROFILE
-- UNAVAILABLE, the ALBUM nothing).
-- Sizes are px at ReferenceHeight under the panel's UIScale p while wide (MoonLayout.panelScale), device px while compact.
-- The layout is worked anew on a change of the screen, the discs present, the header's width, the shown tab, or the
-- shown box's size as far as its sizing reads it (MoonPanel.contentChanged), or a draw that changes the shown tab's
-- sizing (render, against the sizing last laid out), and the tab is drawn anew when the mode
-- flips or the compact body moves to the other room (MoonPaneCompact.redraws: a phone turning, a window resized).
-- While the panel is open the toast stands in the topbar strip above it. Each draw hands the tab its mode, p, MoonType
-- and a fresh focus record; a switch by the track or LB/RB then lands the gamepad on its focus.first.
-- Connections: the ones this script makes for its own lifetime are held in `connections`, the camera's and the
-- character's replaced with them, and all of them (the modules' too) end when the HUD's GUI is destroyed (it never
-- resets); a tab's rows' are MoonLook's, ended when the tab is drawn anew.
-- Values: ReplicatedStorage.DalbitPlayer.Moon (Kit.MoonPanel) and .Events (Kit.Events), the client's Kit's ShowCrowd
-- for the venues' own events (MoonVenueEvents: the disc's and the EVENTS tab's one reading); the look:
-- ReplicatedStorage.DalbitDisplay. Names: MoonNames; the sky's (its folder, SkySync, RainLevel): SkyNames.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MoonHud. Mirror of
-- studio/player/client/MoonHud.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the shared PlaceNames' and the sky's RainLevel's types from their static paths; the runtime requires below wait for
-- them by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type RainLevelT = typeof(require(ReplicatedStorage.DalbitSky.RainLevel))

local player = Players.LocalPlayer
local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local MoonNames = require("./MoonNames")
-- every module beside this script that it or its modules require, there before any is required
for _, name in MoonNames.Module do
	folder:WaitForChild(name)
end
local EDGE_BOX = "EdgeBox" -- the module beside this script that publishes the panel's box
folder:WaitForChild(EDGE_BOX)
-- the free mouse's modules beside this script (HudModal), waited for as EdgeBox is
local FREE_MOUSE = table.freeze({ "HudModal", "HudModalRules" })
for _, name in FREE_MOUSE do
	folder:WaitForChild(name)
end
local HudModal = require("./HudModal")
local EdgeBox = require("./EdgeBox")
local EdgeSlot = require("./EdgeSlot")
local FlashNotice = require("./FlashNotice")
local MoonAlbumTab = require("./MoonAlbumTab")
local MoonEventsTab = require("./MoonEventsTab")
local MoonGlass = require("./MoonGlass")
local MoonHudState = require("./MoonHudState")
local MoonInput = require("./MoonInput")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonOwnedTab = require("./MoonOwnedTab")
local MoonPane = require("./MoonPane")
local MoonPaneCompact = require("./MoonPaneCompact")
local MoonPaneRules = require("./MoonPaneRules")
local MoonPanel = require("./MoonPanel")
local MoonPreview = require("./MoonPreview")
local MoonRequests = require("./MoonRequests")
local MoonRing = require("./MoonRing")
local MoonVenueEvents = require("./MoonVenueEvents")
local MoonRules = require("./MoonRules")
local MoonScroll = require("./MoonScroll")
local MoonShopRules = require("./MoonShopRules")
local MoonShopTab = require("./MoonShopTab")
local MoonStatsTab = require("./MoonStatsTab")
local MoonStoreTab = require("./MoonStoreTab")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")
local MoonToast = require("./MoonToast")
local MoonType = require("./MoonType")
local ProfileState = require("./ProfileState")
local SkyNames = require("../DalbitSky/SkyNames")
local TopStack = require("./TopStack")

local config = folder:WaitForChild(PlayerNames.Config.Moon)
local events = folder:WaitForChild(PlayerNames.Config.Events)
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local display = ReplicatedStorage:WaitForChild(P.Display)
local skyFolder = ReplicatedStorage:WaitForChild(SkyNames.Folder)
local sync = ReplicatedStorage:WaitForChild(SkyNames.Inst.SkySync)
local rainLevel = require(skyFolder:WaitForChild(SkyNames.Module.RainLevel)) :: RainLevelT

-- a Configuration's attributes read by name, as a table (V.Buy is the Buy attribute)
local function attributes(inst: Instance): any
	return setmetatable({}, {
		__index = function(_, name: string)
			return inst:GetAttribute(name)
		end,
	})
end
-- Kit.MoonPanel (MoonRules' words and sizes, the spacing EdgeSlot and MoonLayout read), Kit.Events (the EVENTS tab's
-- words and formats, EventsRules') and Kit.Display (the look), each read by name
local V = attributes(config)
local E = attributes(events)
local D = attributes(display)

local TABS: { string } = string.split(V.Tabs, ",") -- Kit's order; MoonTabs says which are registered
local ALWAYS: string = V.EventsTab
local TAB = MoonNames.Tab
-- the properties and classes this script watches and checks
local PROPS = table.freeze({
	AbsoluteSize = "AbsoluteSize",
	Visible = "Visible",
	AbsoluteContentSize = "AbsoluteContentSize",
	ViewportSize = "ViewportSize",
	CurrentCamera = "CurrentCamera",
})
local REMOTE_EVENT = "RemoteEvent"

-- the script's own connections, for its lifetime
local connections: { RBXScriptConnection } = {}

-- ---------------------------------------------------------------- the parts
-- the tabs drawn from the state alone register before the panel is made; ALBUM and EVENTS, which keep instances and
-- sources of their own, register below
local SIZING = MoonLayout.Sizing
local PLACE = MoonShopRules.Place
local look = MoonLook.new(V, D)
local render: () -> () -- the header and the shown tab drawn anew (below)
local placeAll: () -> () -- the panel laid out anew (below)
local draw: MoonLook.Draw -- what each tab draws with (below)
local laid: MoonLayout.Sizing? = nil -- the shown tab's sizing the panel was last laid out for (placeAll)
-- SHOP is Full, or sized to its pane while an item is open alone in a phone's room (MoonShopTab.sizingNow)
MoonTabs.register(TAB.Shop, MoonShopTab.render, {
	sizing = SIZING.Full,
	now = function(): MoonLayout.Sizing?
		return MoonShopTab.sizingNow(draw, PLACE.Shop)
	end,
	fit = function(room: MoonTabFit.Room): MoonTabFit.Fit?
		return MoonShopTab.fit(draw, PLACE.Shop, room)
	end,
})
MoonTabs.register(TAB.Store, MoonStoreTab.render, { sizing = SIZING.Full })
local state = MoonHudState.new(V.PanelWidthMax)
local stats = MoonStatsTab.new(state)
MoonTabs.register(TAB.Stats, stats.render, { sizing = SIZING.Content, fit = stats.fit })
-- OWNED is Full, or sized to its content while there is nothing yet (States N), or to its pane as SHOP's
MoonTabs.register(TAB.Owned, MoonOwnedTab.render, {
	sizing = SIZING.Full,
	now = function(): MoonLayout.Sizing?
		local nothing: MoonLayout.Sizing? = MoonOwnedTab.sizingNow(state)
		if nothing ~= nil then
			return nothing
		end
		return MoonShopTab.sizingNow(draw, PLACE.Owned)
	end,
	fit = function(room: MoonTabFit.Room): MoonTabFit.Fit?
		return MoonShopTab.fit(draw, PLACE.Owned, room)
	end,
})
local input: MoonInput.Input
local edge: EdgeSlot.Panel
local panel: MoonPanel.Panel
-- a tab the track or LB/RB chose: it is shown from the top, laid out for its sizing, and the gamepad lands on its focus
local function showTab(name: string, fromPad: boolean)
	if not MoonHudState.chooseTab(state, name, ALWAYS) then
		render() -- the track shows the tab shown again
		return
	end
	panel.body.CanvasPosition = Vector2.zero
	render()
	placeAll()
	local focus = draw.focus
	input.focus(if focus ~= nil then focus.first else nil, fromPad)
end
panel = MoonPanel.new(V, D, look, TABS, MoonTabs.names(TABS), function(name: string)
	showTab(name, false)
end)
local requests = MoonRequests.new(V.RequestGap)
local venueEvents = MoonVenueEvents.new(Kit.ShowCrowd)
local eventsTab = MoonEventsTab.new(E, sync, rainLevel, venueEvents)
local album = MoonAlbumTab.new(look, player)
MoonTabs.register(TAB.Album, album.render, { sizing = SIZING.Pane })
MoonTabs.register(TAB.Events, eventsTab.render, { sizing = SIZING.Content, fit = eventsTab.fit })
local ring = MoonRing.new(panel.disc, state, V, sync, venueEvents)
local scroll = MoonScroll.new(state, panel.body, panel.tabBoxes, V.ScrollSettleFrames)
local toast = MoonToast.new(panel.gui, look, state, V, sync)
local playerGui = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
panel.probe.Parent = playerGui
panel.gui.Parent = playerGui
-- the glass by daylight while open (Kit.Atmosphere.Sun, Kit.Display's glass and outdoor areas, a sky car's seat as an
-- outdoor seat, the profile's area tick)
local glass = MoonGlass.new({
	sun = Kit.Atmosphere.Sun,
	glass = {
		day = Kit.Display.GlassTransparencyDay,
		night = Kit.Display.GlassTransparencyNight,
		marginHours = Kit.Display.GlassDayMarginHours,
	},
	outdoorAreas = string.split(Kit.Display.GlassDayAreas, ","),
	outdoorSeatTags = { Kit.SkyCar.Names.SeatTag },
	tick = Kit.Profile.AreaTick,
	paint = panel.paintGlass,
})
local flashNotice = FlashNotice.new({
	player = player,
	folder = folder,
	notice = Kit.Settings.FlashNotice,
	remote = Kit.Settings.Client.Remote,
	prefix = Kit.Settings.Client.Prefix,
	reduceMotion = Kit.House.ReduceMotion,
	show = toast.notice,
	fits = toast.fits,
})

-- ---------------------------------------------------------------- the shown tab
local REDUCE_MOTION: string = Kit.House.ReduceMotion -- the player's attribute: true holds the panel's motion still

-- the header and the shown tab drawn anew from the state (EVENTS, which stands without the profile, from its sources)
function render()
	panel.drawHeader(state, ALWAYS)
	local shown = state.shown
	eventsTab.setShown(state.open and shown == ALWAYS)
	if not state.open or shown ~= TAB.Album then
		album.hide()
	end
	if not state.open or shown == nil then
		return
	end
	local renderer = MoonTabs.get(shown)
	draw.mode, draw.p, draw.focus, draw.back = state.mode, state.p, { first = nil }, nil
	if shown == ALWAYS then
		if renderer ~= nil then
			renderer(panel.tabBoxes[shown], draw)
		end
		return
	end
	local b = panel.tabBoxes[shown]
	look.clear(b)
	state.scrollRow = nil
	if state.view ~= nil and renderer ~= nil then
		renderer(b, draw)
	end
	if state.scrollRow ~= nil then
		scroll.settle()
	end
	-- a draw that changed the tab's sizing (an item opened alone, or closed: MoonShopTab.sizingNow) lays it out anew
	if laid ~= nil and MoonTabs.sizing(shown) ~= laid then
		placeAll()
	end
end
draw = {
	look = look,
	state = state,
	V = V,
	D = D,
	send = requests.send,
	render = render,
	mode = state.mode,
	p = state.p,
	type = MoonType,
	focus = { first = nil },
}
-- the panel's one item preview and item pane (MoonPane.of(draw) is this pane for every tab that draws with draw)
local preview = MoonPreview.new(panel.gui, look, V)
preview.setMode(state.mode)
local pane = MoonPane.new(look, draw, preview)
draw.pane, draw.preview = pane, preview

-- the panel's track follows the registrations: once now (what ALBUM and EVENTS added), then on each later one
panel.setTabs(MoonTabs.names(TABS))
local stopTabWatch = MoonTabs.changed(function()
	panel.setTabs(MoonTabs.names(TABS))
	render()
end)

-- ---------------------------------------------------------------- the layout
-- the shown tab's sizing (EVENTS' before any tab is shown)
local function sizing(): MoonLayout.Sizing
	return MoonTabs.sizing(if state.shown ~= nil then state.shown else ALWAYS)
end
function placeAll()
	local mode = state.mode
	local before: MoonPaneCompact.Laid = { compact = mode == MoonLayout.Mode.Compact, roomH = state.roomH }
	local still = not state.open or player:GetAttribute(REDUCE_MOTION) == true
	local now: MoonLayout.Sizing = sizing()
	laid = now
	if panel.layout(player, state, now, still) then
		toast.place()
	end
	if state.mode ~= mode then
		preview.setMode(state.mode) -- the live budget for the mode
	end
	local after: MoonPaneCompact.Laid = { compact = state.mode == MoonLayout.Mode.Compact, roomH = state.roomH }
	if MoonPaneCompact.redraws(before, after, V, D) then
		render() -- the tab drawn for the other mode or compact room, the figure at its size
	end
end
for _, c in EdgeSlot.watch(player, D.EdgePresence, placeAll, D.EdgeJumpAttribute, D.EdgeCoverAttribute) do
	table.insert(connections, c)
end
-- a watched instance's size, or its showing (SAVING OFF's slot coming or going), calls for a new layout
for _, gui in panel.watched do
	table.insert(connections, gui:GetPropertyChangedSignal(PROPS.AbsoluteSize):Connect(placeAll))
	table.insert(connections, gui:GetPropertyChangedSignal(PROPS.Visible):Connect(placeAll))
end
-- a shown box's rows changing its size, as far as its sizing reads it
for _, box in panel.tabBoxes do
	table.insert(
		connections,
		box:GetPropertyChangedSignal(PROPS.AbsoluteSize):Connect(function()
			if state.open and panel.contentChanged(state, sizing()) then
				placeAll()
			end
		end)
	)
end
local cameraWatch: RBXScriptConnection? = nil -- the current camera's viewport, replaced with the camera
local function watchCamera()
	if cameraWatch ~= nil then
		cameraWatch:Disconnect()
		cameraWatch = nil
	end
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		cameraWatch = camera:GetPropertyChangedSignal(PROPS.ViewportSize):Connect(placeAll)
	end
	placeAll()
end
table.insert(connections, workspace:GetPropertyChangedSignal(PROPS.CurrentCamera):Connect(watchCamera))
watchCamera()

-- ---------------------------------------------------------------- open and close
-- LB and RB step through the tabs the track allows, in its order; B closes; Y toggles the pane's views; on a gamepad
-- the tab track shows its LB and RB caps and the preview its RS and Y hint
input = MoonInput.new({
	keys = { back = V.TabBackKey, next = V.TabNextKey, close = V.CloseKey, view = V.ViewKey },
	view = pane.toggleView,
	onPad = function(on: boolean)
		panel.setPad(on)
		pane.setPad(on)
	end,
	step = function(by: number)
		local t = MoonRules.track(state.chosen, MoonTabs.names(TABS), state.view ~= nil, ALWAYS, V)
		local at = if t.selected ~= nil then t.selected else 1
		for k = 1, #t.names - 1 do
			local i = (at - 1 + by * k) % #t.names + 1
			if t.enabled[i] then
				showTab(t.names[i], true)
				return
			end
		end
	end,
	close = function()
		local back = draw.back
		if back ~= nil and back() then
			return -- the shown tab stepped back
		end
		edge.close() -- the panel's edge, made below before any key can reach this
	end,
})
-- GET MOON and VIEW PASS in the pane: STORE on the tile asked for, laid out for its sizing, the gamepad on its focus
pane.setStore(function(at: MoonPaneRules.Store)
	MoonStoreTab.focusOn(draw, at)
	placeAll()
	local focus = draw.focus
	input.focus(if focus ~= nil then focus.first else nil, false)
end)
-- shows or hides the panel and lights the disc (EdgeSlot.panel calls it on each change of its state); while it is open
-- its glass follows the daylight, its keys are bound and the top-centre rows hide
local function showPanel(on: boolean)
	MoonHudState.setOpen(state, on)
	panel.frame.Visible = on
	HudModal.shared().hold(V.EdgeSelf, on)
	render()
	placeAll()
	glass.setOpen(on)
	input.setOpen(on)
	TopStack.hide(on)
	ring.update()
	if not on then
		task.spawn(flashNotice.check) -- a notice held for the panel
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
edge = EdgeSlot.panel(player, D.EdgeOpenAttribute, D.EdgePresence, V.EdgeSelf, showPanel)
table.insert(connections, panel.disc.root.Activated:Connect(edge.toggle))
-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
for _, c in EdgeBox.publish(player, panel.frame, EdgeBox.name(D.EdgeBoxAttribute, V.EdgeSelf)) do
	table.insert(connections, c)
end
-- a tap on a dimmed dance or emote (ProfileState.openShop): SHOP with that item tapped and scrolled to, opened through
-- this disc's EdgeSlot.panel (an open DANCE panel or wheel closes)
table.insert(
	connections,
	ProfileState.shopAsked:Connect(function(item: string?)
		MoonHudState.askShop(state, item, V.ShopTab)
		panel.body.CanvasPosition = Vector2.zero
		if state.open then
			render()
		else
			edge.open()
		end
	end)
)
-- a request another module makes of the profile server (ProfileState.send: photo mode's PHOTO EXTRAS pass) goes through
-- this panel's one queue and remote
table.insert(connections, ProfileState.requested:Connect(requests.send))
-- a display's prompt in the world (the boutique's and the 151 lift hall's vitrine, tagged ShopPromptTag): SHOP at the
-- item its attribute ShopPromptItemAttribute names (the server sets it), or at the top without one
table.insert(
	connections,
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if CollectionService:HasTag(prompt, V.ShopPromptTag) then
			local item = prompt:GetAttribute(V.ShopPromptItemAttribute)
			ProfileState.openShop(if type(item) == "string" then item else nil)
		end
	end)
)

-- HOLD with the card in hand: the character's held-item attributes, on each character, redraw ALBUM while it shows
local function heldChanged()
	if state.open and state.shown == TAB.Album then
		render()
	end
end
local characterWatch: { RBXScriptConnection } = {} -- the current character's, replaced with it
local function watchCharacter(character: Model)
	for _, c in characterWatch do
		c:Disconnect()
	end
	table.clear(characterWatch)
	for _, name in { V.HeldKindAttribute, V.HeldItemAttribute } do
		table.insert(characterWatch, character:GetAttributeChangedSignal(name):Connect(heldChanged))
	end
	heldChanged()
end
table.insert(connections, player.CharacterAdded:Connect(watchCharacter))
if player.Character ~= nil then
	watchCharacter(player.Character)
end

-- ---------------------------------------------------------------- the profile server (never waited on)
-- the view, after each State (ProfileState's, the one listener); and once now, for a State that came before this script
local function onState()
	local v = ProfileState.view()
	if v == nil then
		return -- no State yet: the profile tabs stay Disabled until one comes
	end
	state.view = v
	if v.welcome then
		ring.welcome()
	end
	render()
end

-- a Config attribute's JSON decoded; nil (warned once per attribute) when it isn't JSON text
local undecoded: { [string]: boolean } = {}
local function decode(attribute: string, json: any): any
	local ok, raw = false, nil
	if type(json) == "string" then
		ok, raw = pcall(HttpService.JSONDecode, HttpService, json)
	end
	if not ok and not undecoded[attribute] then
		undecoded[attribute] = true
		warn("MoonHud: the profile Config's " .. attribute .. " isn't JSON text; it reads as empty")
	end
	return if ok then raw else nil
end

local function readConfig(c: Instance)
	local json = c:GetAttribute(V.CatalogueAttribute)
	if json ~= state.catalogueJson then
		state.catalogueJson = json
		state.catalogue = MoonRules.catalogue(decode(V.CatalogueAttribute, json))
	end
	state.stars = MoonRules.stars(decode(V.StarsAttribute, c:GetAttribute(V.StarsAttribute)))
	render()
end

local function attachChild(c: Instance)
	if c.Name == V.Config then
		readConfig(c)
		table.insert(
			connections,
			c.AttributeChanged:Connect(function()
				readConfig(c)
			end)
		)
	elseif c.Name == V.Toast and c:IsA(REMOTE_EVENT) then
		table.insert(connections, (c :: RemoteEvent).OnClientEvent:Connect(toast.show))
	elseif c.Name == V.Request and c:IsA(REMOTE_EVENT) then
		requests.setRemote(c :: RemoteEvent)
	end
end

local attached = false
local function attach(f: Instance)
	if attached then
		return
	end
	attached = true
	table.insert(connections, f.ChildAdded:Connect(attachChild))
	for _, c in f:GetChildren() do
		attachChild(c)
	end
end
local profileFolder = ReplicatedStorage:FindFirstChild(V.Folder)
if profileFolder ~= nil then
	attach(profileFolder)
end
table.insert(
	connections,
	ReplicatedStorage.ChildAdded:Connect(function(c: Instance)
		if c.Name == V.Folder then
			attach(c)
		end
	end)
)
table.insert(connections, ProfileState.changed:Connect(onState))
onState()
render()

-- every connection ends with the HUD's GUI (it never resets, so that is the script's lifetime)
panel.gui.Destroying:Once(function()
	for _, list in { connections, characterWatch, eventsTab.connections, ring.connections, edge.connections } do
		for _, c in list do
			c:Disconnect()
		end
	end
	if cameraWatch ~= nil then
		cameraWatch:Disconnect()
	end
	stopTabWatch()
	eventsTab.setShown(false)
	album.destroy()
	flashNotice.destroy()
	pane.destroy()
	preview.destroy()
	glass.destroy()
	input.destroy()
	TopStack.hide(false)
	HudModal.shared().hold(V.EdgeSelf, false)
	EdgeSlot.cover(player, D.EdgeCoverAttribute, V.EdgeSelf, false) -- the rail back, should the HUD go while open
	panel.probe:Destroy()
end)
