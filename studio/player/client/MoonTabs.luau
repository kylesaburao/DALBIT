--!strict
-- The MOON panel's tab registry: the one place a tab's drawing is registered, so any client module can add a tab to the
-- panel (GOALS is registered by the goals' own client). MoonHud draws the registered tabs in Kit.Profile.Client.Tabs'
-- order; a name in Tabs with no registration shows no tab.
--   MoonTabs.register(name, render, opts?)   registers tab `name` (a MoonNames.Tab word): render(body, draw) draws the
--                                      tab box `body` (already cleared) from draw (MoonLook.Draw). A second
--                                      registration of the same name replaces the first, with a warning. opts.sizing
--                                      (MoonLayout.Sizing, default Content) is how the tab sizes the wide panel:
--                                        Full     the panel's widest and its full height (SHOP, OWNED, STORE); the box
--                                                 is the body's height (MoonHudState's bodyH), fixed, so its lanes
--                                                 fill it and the body never scrolls; its lanes MoonHudState's lanes
--                                                 (MoonLayout.columns)
--                                        Pane     the panel's widest, as tall as the box's rows (ALBUM)
--                                        Content  as wide as the box's widest row (never under HeaderMinWidth or the
--                                                 header's own width) and as tall as its rows (STATS, GOALS, EVENTS):
--                                                 the box grows from that floor across and down (AutomaticSize XY), so
--                                                 its rows give it their widths in px; a row at a share of its width
--                                                 takes the floor's
--                                      opts.fit (Content tabs): fit(room) gives the tab's content size for the body's
--                                      room (MoonTabFit.Room: the mode and the width and height inside the padding and
--                                      chrome) from the tab's own pure model (MoonTabFit), and the panel takes its size
--                                      from that, never from measuring the drawn box; nil while the tab has no model
--                                      yet (the box is measured then)
--                                      The panel sizes itself to the shown tab (MoonLayout.tabSize) and holds its top
--                                      edge and header still. Compact panels take the whole compact frame whatever the
--                                      sizing. Before drawing, draw carries the panel's mode (MoonLayout.Mode), p (its
--                                      scale), type (MoonType) and focus: a tab sets focus.first to the GuiObject the
--                                      gamepad lands on after a tab switch
--   MoonTabs.get(name) -> Render?      the tab's render; nil when none is registered
--   MoonTabs.sizing(name) -> Sizing    the tab's sizing now (Content when unregistered or registered without one;
--                                      opts.now() when it gives one: MoonLayout.sizingNow)
--   MoonTabs.fit(name) -> Fit?          the tab's fit, nil when it registered none
--   MoonTabs.names(order) -> { string }   the names in `order` that are registered, in that order
--   MoonTabs.changed(fn) -> disconnect    fn() after each registration; call the returned function to stop
--   MoonTabs.onResult(fn) -> disconnect    scoped observer for the validated profile answers
--   MoonTabs.publishResult(answer)         MoonPane alone publishes these
-- State: the registry is this module's own (one table of renders, one of sizings, one of fits and the changed
-- listeners), shared
-- by every script that
-- requires it on this client; nothing else writes them.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonTabs. Mirror of studio/player/client/MoonTabs.luau in the project
-- folder.
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonTabFit = require("./MoonTabFit")
local MoonTabResults = require("./MoonTabResults")
local Sheet = require("./MoonSheet")

local WARN = "MoonTabs: "

local MoonTabs = {}
local storeRequest = Instance.new("BindableEvent")
MoonTabs.storeAsked = storeRequest.Event
function MoonTabs.openStore(key: string)
	storeRequest:Fire(key)
end
local results = MoonTabResults.new()
MoonTabs.onResult = results.subscribe
MoonTabs.publishResult = results.publish

export type Render = (body: Frame, draw: MoonLook.Draw) -> ()
export type Fit = (room: MoonTabFit.Room) -> MoonTabFit.Fit?
export type Page = (back: () -> (), invalidate: () -> ()) -> Sheet.Page
export type Goal = () -> (string?, number?, string?)
local mission: Goal? = nil
function MoonTabs.mission(): (string?, number?, string?)
	if mission ~= nil then
		return mission()
	end
	return nil, nil, nil
end
export type Options = {
	mission: Goal?,
	page: Page?,
	updates: RBXScriptSignal?,
	reset: (() -> ())?,
	sizing: MoonLayout.Sizing?,
	now: (() -> MoonLayout.Sizing?)?,
	fit: Fit?,
}

local renders: { [string]: Render } = {}
local pages: { [string]: Page? } = {}
local updates: { [string]: RBXScriptSignal? } = {}
local resets: { [string]: (() -> ())? } = {}
local sizings: { [string]: MoonLayout.Sizing } = {}
local nows: { [string]: (() -> MoonLayout.Sizing?)? } = {}
local fits: { [string]: Fit? } = {}
local listeners: { [number]: () -> () } = {}
local nextListener = 0

function MoonTabs.register(name: string, render: Render, opts: Options?)
	if renders[name] ~= nil then
		warn(WARN .. "the tab " .. name .. " is registered twice; the later one replaces the earlier")
	end
	renders[name] = render
	if opts ~= nil and opts.mission ~= nil then
		mission = opts.mission
	end
	pages[name] = if opts ~= nil then opts.page else nil
	updates[name] = if opts ~= nil then opts.updates else nil
	resets[name] = if opts ~= nil then opts.reset else nil
	local sizing: MoonLayout.Sizing = MoonLayout.Sizing.Content
	if opts ~= nil and opts.sizing ~= nil then
		sizing = opts.sizing
	end
	sizings[name] = sizing
	nows[name] = if opts ~= nil then opts.now else nil
	fits[name] = if opts ~= nil then opts.fit else nil
	for _, fn in table.clone(listeners) do
		fn()
	end
end

function MoonTabs.updates(name: string): RBXScriptSignal?
	return updates[name]
end
function MoonTabs.reset(name: string)
	local fn = resets[name]
	if fn ~= nil then
		fn()
	end
end
function MoonTabs.page(name: string): Page?
	return pages[name]
end
function MoonTabs.get(name: string): Render?
	return renders[name]
end

function MoonTabs.sizing(name: string): MoonLayout.Sizing
	local sizing: MoonLayout.Sizing? = sizings[name]
	if sizing == nil then
		return MoonLayout.Sizing.Content
	end
	return MoonLayout.sizingNow(sizing, nows[name])
end

function MoonTabs.fit(name: string): Fit?
	return fits[name]
end

function MoonTabs.names(order: { string }): { string }
	local out: { string } = {}
	for _, name in order do
		if renders[name] ~= nil then
			table.insert(out, name)
		end
	end
	return out
end

function MoonTabs.changed(fn: () -> ()): () -> ()
	nextListener += 1
	local id = nextListener
	listeners[id] = fn
	return function()
		listeners[id] = nil
	end
end

return table.freeze(MoonTabs)
