--!strict
-- The MENU panel's category tab track (brief 36 panel 09; MenuPanel draws it through MenuParts' tab track): pure Luau on
-- plain values, so the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau) drives it.
-- The track lists, in Kit.Food.Menu.Categories' order, every tab with something to list for this table's place and this
-- player (MenuData.tabShown), and every gated tab (MenuData.tabs) whose player attribute is not yet true as a ghost: at
-- the spec's 20% with the crescent, not selectable, so the seventh category reads as one still to find (AFTER DARK
-- before UMBRA FOUND). Once its attribute is true a gated tab is an ordinary tab where it has something to list. The
-- chosen category stays chosen while it is a selectable tab of the track, else the first selectable one is.
--
--   MenuTabs.track(items, categories, place, attribute, chosen) -> Track   the track for a table's place and a player
--   MenuTabs.choose(track, index) -> string?   the category a tap on the track's `index`th tab chooses: nil for a ghost
--                                    or no tab
--   MenuTabs.rows(track, columns) -> number    the track's rows at `columns` tabs a row (one at least)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuTabs. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuTabs.luau in the project folder.
local MenuData = require("./MenuData")

local MenuTabs = {}

-- labels: the tabs in order; ghost: the ghost tabs by label; chosen: the chosen category (as given when the track has
-- no selectable tab); selected: its index in labels, nil when it is not there
export type Track = { labels: { string }, ghost: { [string]: boolean }, chosen: string, selected: number? }

-- whether `category` is a gated tab whose attribute is not true for this player
local function locked(category: string, attribute: MenuData.Attribute?): boolean
	local tab = MenuData.tabs[category]
	return tab ~= nil and not MenuData.unlocked(tab, attribute)
end

function MenuTabs.track(
	items: { MenuData.Item },
	categories: { string },
	place: string?,
	attribute: MenuData.Attribute?,
	chosen: string
): Track
	local labels: { string }, ghost: { [string]: boolean } = {}, {}
	local first: string? = nil
	for _, name in categories do
		if locked(name, attribute) then
			table.insert(labels, name)
			ghost[name] = true
		elseif MenuData.tabShown(items, name, place, attribute) then
			table.insert(labels, name)
			if first == nil then
				first = name
			end
		end
	end
	local keep = table.find(labels, chosen) ~= nil and ghost[chosen] ~= true
	local now = if keep then chosen elseif first ~= nil then first else chosen
	return { labels = labels, ghost = ghost, chosen = now, selected = table.find(labels, now) }
end

function MenuTabs.choose(track: Track, index: number): string?
	local label = track.labels[index]
	if label == nil or track.ghost[label] == true then
		return nil
	end
	return label
end

function MenuTabs.rows(track: Track, columns: number): number
	return math.max(1, math.ceil(#track.labels / columns))
end

return table.freeze(MenuTabs)
