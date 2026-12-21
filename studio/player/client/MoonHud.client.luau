--!strict
-- MOON client lifetime. ProfileState owns State, MoonPane owns Result and
-- MoonRequests owns the single request queue. MoonEdge owns panel placement.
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
local MoonPreview = require("./MoonPreview")
local MoonRequests = require("./MoonRequests")
local MoonRing = require("./MoonRing")
local MoonVenueEvents = require("./MoonVenueEvents")
local MoonRules = require("./MoonRules")
local MoonShopTab = require("./MoonShopTab")
local MoonStatsTab = require("./MoonStatsTab")
local MoonStoreTab = require("./MoonStoreTab")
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
local Fusion = require("../Packages/Fusion")
local EdgeDisc = require("./EdgeDisc")
local HudIcons = require("./HudIcons")
local MoonBrowser = require("./MoonBrowser")
local MoonEdge = require("./MoonEdge")
local MoonSheet = require("./MoonSheet")
local TAB = MoonNames.Tab
local REMOTE_EVENT = "RemoteEvent"
local connections: { RBXScriptConnection } = {}
local scope = Fusion.scoped(Fusion)
local look = MoonLook.new(V, D)
local state = MoonHudState.new(V.PanelWidthMax)
local requests = MoonRequests.new(V.RequestGap)
local venueEvents = MoonVenueEvents.new(Kit.ShowCrowd)
local eventsTab = MoonEventsTab.new(E, sync, rainLevel, venueEvents)
local album = MoonAlbumTab.new(look, player)
local stats = MoonStatsTab.new(state)
MoonTabs.register(TAB.Shop, MoonShopTab.render)
MoonTabs.register(TAB.Owned, MoonOwnedTab.render)
MoonTabs.register(TAB.Store, MoonStoreTab.render)
MoonTabs.register(TAB.Stats, stats.render)
MoonTabs.register(TAB.Album, album.render)
MoonTabs.register(TAB.Events, eventsTab.render)
local edge: EdgeSlot.Panel
local gui = scope:New("ScreenGui")({
	Name = MoonNames.Gui.DalbitMoon,
	ScreenInsets = Enum.ScreenInsets.None,
	ResetOnSpawn = false,
	DisplayOrder = V.DisplayOrder,
	Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui),
}) :: ScreenGui
local disc = EdgeDisc.new(gui, {
	name = V.EdgeSelf,
	icon = HudIcons.Name.moon,
	label = V.ButtonText,
	onActivated = function()
		edge.toggle()
	end,
})
local ring = MoonRing.new(disc, state, V, sync, venueEvents)
local toast = MoonToast.new(gui, look, state, V, sync)
local frame: Frame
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
	paint = function(alpha)
		frame.BackgroundTransparency = alpha
	end,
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
local page = scope:Value(MoonSheet.page("MOON", nil, nil))
local browser: MoonBrowser.Browser
local function render()
	browser.refresh()
end
local draw: MoonLook.Draw = {
	look = look,
	state = state,
	V = V,
	D = D,
	send = requests.send,
	render = render,
	mode = state.mode,
	p = 1,
	type = MoonType,
	focus = { first = nil },
}
local preview = MoonPreview.new(gui, look, V)
local pane = MoonPane.new(look, draw, preview)
draw.pane, draw.preview = pane, preview
browser = MoonBrowser.new(draw, pane, preview, eventsTab, TABS, function(nextPage)
	page:set(nextPage)
end)
local stopTabWatch = MoonTabs.changed(render)
local input = MoonInput.new({
	keys = { back = V.TabBackKey, next = V.TabNextKey, view = V.ViewKey },
	view = browser.turn,
	onPad = pane.setPad,
	step = function(by)
		local tabs = Fusion.peek(page).tabs
		if tabs ~= nil then
			tabs.pick((tabs.selected + by - 1) % #tabs.labels + 1)
		end
	end,
})
local function showPanel(on: boolean)
	MoonHudState.setOpen(state, on)
	if on then
		render()
	else
		browser.close()
	end
	input.setOpen(on)
	glass.setOpen(on)
	TopStack.hide(on)
	ring.update()
	if not on then
		task.spawn(flashNotice.check)
	end
end
edge, frame = MoonEdge.mount(scope, {
	player = player,
	gui = gui,
	name = V.EdgeSelf,
	disc = disc.root,
	spacing = V,
	page = page,
	art = browser.art,
	onOpen = showPanel,
	measure = function(screen)
		state.hudScale = screen.scale
		state.topInset = screen.safe.top
		state.phone = screen.phone == true
		local mode: MoonLayout.Mode = MoonLayout.mode(screen.w, screen.h, V, V)
		if mode ~= state.mode then
			state.mode = mode
			draw.mode = mode
			preview.setMode(mode)
		end
	end,
})
table.insert(
	connections,
	player:GetAttributeChangedSignal(MoonStoreTab.InEclipse):Connect(function()
		if state.shown == TAB.Store then
			render()
		end
	end)
)
table.insert(
	connections,
	ProfileState.shopAsked:Connect(function(key: string?)
		browser.shop(key)
		if not state.open then
			edge.open()
		end
	end)
)
table.insert(
	connections,
	MoonTabs.storeAsked:Connect(function(key: string)
		local view = state.view
		if view ~= nil and view.canBuy then
			browser.store(key)
			if not state.open then
				edge.open()
			end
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
script.Destroying:Once(function()
	for _, list in { connections, characterWatch, eventsTab.connections, ring.connections } do
		for _, c in list do
			c:Disconnect()
		end
	end
	edge.close()
	stopTabWatch()
	browser.close()
	album.destroy()
	flashNotice.destroy()
	toast.destroy()
	pane.destroy()
	preview.destroy()
	glass.destroy()
	input.destroy()
	TopStack.hide(false)
	EdgeDisc.destroy(disc)
	Fusion.doCleanup(scope)
end)
