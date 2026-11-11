--!strict
-- The MOON panel's tab registry: the one place a tab's drawing is registered, so any client module can add a tab to the
-- panel (GOALS is registered by the goals' own client). MoonHud draws the registered tabs in Kit.Profile.Client.Tabs'
-- order; a name in Tabs with no registration shows no tab.
--   MoonTabs.register(name, render)    registers tab `name` (a MoonNames.Tab word): render(body, draw) draws the tab box
--                                      `body` (already cleared) from draw (MoonLook.Draw). A second registration of the
--                                      same name replaces the first, with a warning
--   MoonTabs.get(name) -> Render?      the tab's render; nil when none is registered
--   MoonTabs.names(order) -> { string }   the names in `order` that are registered, in that order
--   MoonTabs.changed(fn) -> disconnect    fn() after each registration; call the returned function to stop
-- State: the registry is this module's own (one table of renders and the changed listeners), shared by every script that
-- requires it on this client; nothing else writes them.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonTabs. Mirror of studio/player/client/MoonTabs.luau in the project
-- folder.
local MoonLook = require("./MoonLook")

local WARN = "MoonTabs: "

local MoonTabs = {}

export type Render = (body: Frame, draw: MoonLook.Draw) -> ()

local renders: { [string]: Render } = {}
local listeners: { [number]: () -> () } = {}
local nextListener = 0

function MoonTabs.register(name: string, render: Render)
	if renders[name] ~= nil then
		warn(WARN .. "the tab " .. name .. " is registered twice; the later one replaces the earlier")
	end
	renders[name] = render
	for _, fn in table.clone(listeners) do
		fn()
	end
end

function MoonTabs.get(name: string): Render?
	return renders[name]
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
