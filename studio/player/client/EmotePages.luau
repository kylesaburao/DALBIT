-- The emote wheel's pages and the DANCE panel's tabs from the published emotes (Kit.Emotes; ReplicatedStorage.DalbitPlayer.
-- Emotes' List, Groups and DanceTabs, EmoteList's slices): pure Luau on plain tables, so EmoteWheel and DanceHud
-- split the list with it and the offline tests (studio/player/tests/wheel.luau, studio/player/tests/dance.luau) drive it.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EmotePages. Mirror of studio/player/client/EmotePages.luau in the
-- project folder.
local EmotePages = {}

export type Page = { group: any, slices: { any } }

-- One page per group of `groups` (Kit.Emotes.Groups, the wheel's, or DanceTabs, the panel's: key and name), in their
-- order: the group, and the slices of `list` in it, in the list's order; a slice of another group is on none of them.
function EmotePages.split(list: { any }, groups: { any }): { Page }
	local pages = {}
	for _, group in groups do
		local slices = {}
		for _, slice in list do
			if slice.group == group.key then
				table.insert(slices, slice)
			end
		end
		table.insert(pages, { group = group, slices = slices })
	end
	return pages
end

-- The pair entry among the pages' slices (the one with a partner half), or nil when none is there.
function EmotePages.pair(pages: { Page }): any?
	for _, page in pages do
		for _, slice in page.slices do
			if slice.pair then
				return slice
			end
		end
	end
	return nil
end

return EmotePages
