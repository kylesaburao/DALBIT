--!strict
-- The MOON panel's names: every name the MOON and EVENTS scripts (ServerScriptService.DalbitPlayer.Moon and .Events,
-- ReplicatedStorage.DalbitPlayer.MoonHud and its modules) use to publish or find an instance, so none of them writes one
-- as a literal. A module is required by its own name written out (require("./MoonLook")), so
-- the type checker resolves it; MoonNames.Module lists the modules beside MoonHud only so it can wait for each before it
-- requires them.
-- Pure Luau: no Roblox API, so the offline tests read it (studio/player/tests/moon.luau). Its own names are the
-- panel's GUI and tabs; the rest re-export PlayerNames' (the player system's shared names), under the keys its readers
-- use.
--   MoonNames.Config.<c>   -- the Configurations under ReplicatedStorage.DalbitPlayer the servers publish and MoonHud
--                          -- reads (PlayerNames.Config): Moon (Kit.MoonPanel), Events (Kit.Events)
--   MoonNames.Roblox.<n>   -- Roblox's own child names MoonHud waits for (the player's PlayerGui; PlayerNames.Roblox)
--   MoonNames.Gui.<n>      -- the names the panel gives its own instances: the ScreenGui and its whole-screen probe,
--                          -- each one's Area frame, the panel, its header's frames, its body (its lane, and the
--                          -- cues' frame and phone fade over it), the toast and a
--                          -- section title's words frame (SectionWords, MoonHeadings) (the disc is named by its
--                          -- EdgeButtons name, Kit.MoonPanel.EdgeSelf)
--   MoonNames.Class.<c>    -- the Roblox class names the panel looks up among its instances (UIPadding; the
--                          -- ScrollingFrame, GuiObject and LayerCollector MoonHeadings walks up through)
--   MoonNames.Action.<a>   -- the ContextActionService actions MoonInput binds while the panel is open: MoonTabs (LB
--                          -- and RB), MoonClose (B), MoonView (Y)
--   MoonNames.Tab.<t>      -- the panel's tabs (Kit.Profile.Client.Tabs, whose order Kit.MoonPanel.Tabs carries):
--                          -- MoonHud's renderer for each
--   MoonNames.StatGroup.<g> -- STATS' groups (Kit.Profile.StatGroups' names): Table, Work, Night, the ids its declared
--                          -- compact columns name
--   MoonNames.EventGroup.<g> -- EVENTS' groups: Event, Schedule, Server, the ids its declared compact columns name
--   MoonNames.Module.<m>   -- the modules beside MoonHud it requires (its own and the shared ones), each waited for
--                          -- before any is required (PlayerNames.Module)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonNames. Mirror of studio/player/client/MoonNames.luau in the
-- project folder.
local PlayerNames = require("./PlayerNames")
local MODULE = PlayerNames.Module

local MoonNames = {}

MoonNames.Config = table.freeze({
	Moon = PlayerNames.Config.Moon,
	Events = PlayerNames.Config.Events,
})

MoonNames.Roblox = table.freeze({
	PlayerGui = PlayerNames.Roblox.PlayerGui,
})

MoonNames.Gui = table.freeze({
	DalbitMoon = "DalbitMoon",
	DalbitMoonScreen = "DalbitMoonScreen",
	Area = "Area",
	Panel = "Panel",
	Header = "Header",
	HeaderLeft = "HeaderLeft",
	TabRow = "TabRow",
	TrackRegion = "TrackRegion",
	TrackCap = "TrackCap",
	TrackWindow = "TrackWindow",
	TrackScroll = "TrackScroll",
	HeaderWords = "HeaderWords",
	SavingOff = "SavingOff",
	Body = "Body",
	BodyLane = "BodyLane",
	BodyCues = "BodyCues",
	BodyFade = "BodyFade",
	Toast = "Toast",
	SectionWords = "SectionWords",
})

MoonNames.Class = table.freeze({
	UIPadding = "UIPadding",
	ScrollingFrame = "ScrollingFrame",
	GuiObject = "GuiObject",
	LayerCollector = "LayerCollector",
})

MoonNames.Action = table.freeze({
	MoonTabs = "MoonTabs",
	MoonClose = "MoonClose",
	MoonView = "MoonView",
})

MoonNames.Tab = table.freeze({
	Shop = "Shop",
	Store = "Store",
	Owned = "Owned",
	Album = "Album",
	Stats = "Stats",
	Goals = "Goals",
	Events = "Events",
	Wraps = "Wraps",
	Vip = "Vip",
})

MoonNames.StatGroup = table.freeze({ Table = "Table", Work = "Work", Night = "Night" })

MoonNames.EventGroup = table.freeze({ Event = "Event", Schedule = "Schedule", Server = "Server" })

MoonNames.Module = table.freeze({
	EdgeSlot = MODULE.EdgeSlot,
	EventsRules = MODULE.EventsRules,
	HudText = MODULE.HudText,
	HudNames = MODULE.HudNames,
	HudLook = MODULE.HudLook,
	HudLayout = MODULE.HudLayout,
	HudIconShapes = MODULE.HudIconShapes,
	HudIcons = MODULE.HudIcons,
	HudChips = MODULE.HudChips,
	HudLines = MODULE.HudLines,
	HudTracks = MODULE.HudTracks,
	EdgeDisc = MODULE.EdgeDisc,
	EdgeDiscRules = MODULE.EdgeDiscRules,
	MoonRules = MODULE.MoonRules,
	ProfileState = MODULE.ProfileState,
	SettingsRules = MODULE.SettingsRules,
	MoonHudState = MODULE.MoonHudState,
	MoonLook = MODULE.MoonLook,
	MoonPanel = MODULE.MoonPanel,
	MoonShopTab = MODULE.MoonShopTab,
	MoonOwnedTab = MODULE.MoonOwnedTab,
	MoonTabs = MODULE.MoonTabs,
	MoonStoreRules = MODULE.MoonStoreRules,
	MoonStoreTab = MODULE.MoonStoreTab,
	MoonAlbumTab = MODULE.MoonAlbumTab,
	MoonAlbumFace = MODULE.MoonAlbumFace,
	MoonAlbumParts = MODULE.MoonAlbumParts,
	MoonStatsTab = MODULE.MoonStatsTab,
	MoonEventsTab = MODULE.MoonEventsTab,
	FlashNotice = MODULE.FlashNotice,
	FlashNoticeRules = MODULE.FlashNoticeRules,
	MoonToast = MODULE.MoonToast,
	MoonToastRules = MODULE.MoonToastRules,
	MoonRequests = MODULE.MoonRequests,
	MoonRing = MODULE.MoonRing,
	MoonVenueEvents = MODULE.MoonVenueEvents,
	MoonScroll = MODULE.MoonScroll,
	MoonLayout = MODULE.MoonLayout,
	MoonType = MODULE.MoonType,
	MoonParts = MODULE.MoonParts,
	MoonCard = MODULE.MoonCard,
	MoonScroller = MODULE.MoonScroller,
	GlassDaylight = MODULE.GlassDaylight,
	MoonGlass = MODULE.MoonGlass,
	MoonInput = MODULE.MoonInput,
	TopStackRules = MODULE.TopStackRules,
	TopStack = MODULE.TopStack,
	MoonPaneRules = MODULE.MoonPaneRules,
	MoonItemPaneView = MODULE.MoonItemPaneView,
	MoonItemPaneRules = MODULE.MoonItemPaneRules,
	MoonItemPane = MODULE.MoonItemPane,
	MoonPaneExtras = MODULE.MoonPaneExtras,
	MoonPaneCompact = MODULE.MoonPaneCompact,
	MoonPaneChrome = MODULE.MoonPaneChrome,
	MoonFade = MODULE.MoonFade,
	MoonPane = MODULE.MoonPane,
	MoonShopRules = MODULE.MoonShopRules,
	MoonContentRules = MODULE.MoonContentRules,
	MoonFactTab = MODULE.MoonFactTab,
	MoonAlbumPane = MODULE.MoonAlbumPane,
	MoonPreviewRules = MODULE.MoonPreviewRules,
	MoonPreview = MODULE.MoonPreview,
	MoonScrollRules = MODULE.MoonScrollRules,
	MoonHeadings = MODULE.MoonHeadings,
})

return table.freeze(MoonNames)
