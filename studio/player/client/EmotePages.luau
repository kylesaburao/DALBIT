--!strict
-- The emote wheel's pages and the DANCE panel's tabs from the published emotes (Kit.Emotes; ReplicatedStorage.DalbitPlayer.
-- Emotes' List, Groups and DanceTabs, EmoteList's slices): pure Luau on plain tables, so EmoteWheel and DanceHud
-- split the list with it and the offline tests (studio/player/tests/wheel.luau, studio/player/tests/dance.luau) drive it.
-- EmotePages.wheelName(slice, shortNames) is the name a wheel chip shows; EmotePages.step(index, count, by) the page
-- the hub and the page keys turn to.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EmotePages. Mirror of studio/player/client/EmotePages.luau in the
-- project folder.
local EmotePages = {}

-- a group of Kit.Emotes.Groups or DanceTabs, and a slice as EmoteList publishes it (the fields read here)
export type Group = { key: string, name: string }
export type Slice = { group: string, pair: string?, [string]: any }
export type Page = { group: Group, slices: { Slice } }

-- One page per group of `groups` (Kit.Emotes.Groups, the wheel's, or DanceTabs, the panel's: key and name), in their
-- order: the group, and the slices of `list` in it, in the list's order; a slice of another group is on none of them.
function EmotePages.split(list: { Slice }, groups: { Group }): { Page }
	local pages: { Page } = {}
	for _, group in groups do
		local slices: { Slice } = {}
		for _, slice in list do
			if slice.group == group.key then
				table.insert(slices, slice)
			end
		end
		table.insert(pages, { group = group, slices = slices })
	end
	return pages
end

-- A slice's name on a wheel chip: its own short name (a pose's, SeatPoses.Short), else `shortNames`' entry for its
-- anim key or default emote (Kit.Emotes.ShortNames: a MOON emote's, whose full name the shop keeps), else its name.
function EmotePages.wheelName(slice: Slice, shortNames: { [string]: string }): string
	local own = slice.short
	if type(own) == "string" then
		return own
	end
	local key = if slice.key ~= nil then slice.key else slice.emote
	local short = if type(key) == "string" then shortNames[key] else nil
	local name: string = slice.name
	return if short ~= nil then short else name
end

-- The pair entry among the pages' slices (the one with a partner half), or nil when none is there.
function EmotePages.pair(pages: { Page }): Slice?
	for _, page in pages do
		for _, slice in page.slices do
			if slice.pair ~= nil then
				return slice
			end
		end
	end
	return nil
end

-- The page `by` pages from page `index` of `count` (1 the next, -1 the one before), wrapping round both ends; page 1 of
-- none or one stays 1.
function EmotePages.step(index: number, count: number, by: number): number
	if count < 1 then
		return 1
	end
	return (index - 1 + by) % count + 1
end

return EmotePages
