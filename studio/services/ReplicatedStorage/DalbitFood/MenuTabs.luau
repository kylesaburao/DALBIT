--!strict
-- The MENU panel's category tab track (brief 36 panel 09; MenuPanel draws it through MenuParts' tab track): pure Luau on
-- plain values, so the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau) drives it.
-- The track lists, in Kit.Food.Menu.Categories' order, every tab with something to list for this table's place and this
-- player (MenuData.tabShown). A gated tab (MenuData.tabs) is off the track until its player attribute is true (the
-- user, brief 36 look round: AFTER DARK appears only once UMBRA is found, so the six others stand in two rows of three;
-- once found it is an ordinary tab where it has something to list). The chosen category stays
-- chosen while it is a tab of the track, else the first one is.
--
--   MenuTabs.track(items, categories, place, attribute, chosen) -> Track   the track for a table's place and a player
--   MenuTabs.choose(track, index) -> string?   the category a tap on the track's `index`th tab chooses: nil for no tab
--   MenuTabs.rows(track, columns) -> number    the track's rows at `columns` tabs a row (one at least)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuTabs. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuTabs.luau in the project folder.
local MenuData = require("./MenuData")

local MenuTabs = {}

-- labels: the tabs in order; chosen: the chosen category (as given when the track has no tab); selected: its index in
-- labels, nil when it is not there
export type Track = { labels: { string }, chosen: string, selected: number? }

function MenuTabs.track(
	items: { MenuData.Item },
	categories: { string },
	place: string?,
	attribute: MenuData.Attribute?,
	chosen: string
): Track
	local labels: { string } = {}
	for _, name in categories do
		if MenuData.tabShown(items, name, place, attribute) then
			table.insert(labels, name)
		end
	end
	local keep = table.find(labels, chosen) ~= nil
	local now = if keep then chosen elseif labels[1] ~= nil then labels[1] else chosen
	return { labels = labels, chosen = now, selected = table.find(labels, now) }
end

function MenuTabs.choose(track: Track, index: number): string?
	return track.labels[index]
end

function MenuTabs.rows(track: Track, columns: number): number
	return math.max(1, math.ceil(#track.labels / columns))
end

return table.freeze(MenuTabs)
