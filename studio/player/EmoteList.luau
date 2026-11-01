--!strict
-- The emote wheel's slices and the DANCE panel's entries as the clients get them (Kit.Emotes.List resolved): pure Luau
-- on plain tables, so Emotes.server publishes with it and the offline tests (studio/player/tests/dance.luau) drive it.
-- An anim entry's id is looked up in the table passed in (Kit.Npc.Anim, which holds the club's Kit.ClubLife.Anim ids
-- too, one source); an entry whose id is 0 or missing (not uploaded yet) is left out, a pair entry only when both halves
-- are uploaded; a default emote (no anim) always stays. A slice carries group, name and loop, and: emote (a default
-- emote's name); id and key (an anim's id and Kit key); dance (whether its group is one of DanceGroups, the DANCE
-- panel's tabs, and it plays an anim: one that follows ECLIPSE's tempo and is reported to the server); pair and pairId
-- (the partner half's key and id, on the pair entry). A shop slice (EmoteList.shop) carries item and price besides.
-- ModuleScript at ServerScriptService.DalbitPlayer.EmoteList. Mirror of studio/player/EmoteList.luau in the project folder.
local EmoteList = {}

-- a slice as the clients get it (the header lists its fields)
export type Slice = {
	group: string,
	name: string,
	loop: boolean?,
	emote: string?,
	key: string?,
	dance: boolean,
	id: number?,
	pair: string?,
	pairId: number?,
	item: string?,
	price: number?,
}

local function uploaded(id: number?): boolean
	return id ~= nil and id ~= 0
end

function EmoteList.resolve(emotes: any, anim: { [string]: number }): { Slice }
	local groups = {}
	for _, key in string.split(emotes.DanceGroups, ",") do
		groups[key] = true
	end
	local list: { Slice } = {}
	for _, entry in emotes.List do
		local slice: Slice = {
			group = entry.group,
			name = entry.name,
			loop = entry.loop,
			emote = entry.emote,
			key = entry.anim,
			dance = entry.anim ~= nil and groups[entry.group] == true,
		}
		local keep = entry.emote ~= nil
		if entry.anim ~= nil then
			slice.id = anim[entry.anim]
			keep = uploaded(slice.id)
			if keep and entry.pair ~= nil then
				slice.pair = entry.pair
				slice.pairId = anim[entry.pair]
				keep = uploaded(slice.pairId)
			end
		end
		if keep then
			table.insert(list, slice)
		end
	end
	return list
end

-- The shop's played items as slices (decision 25), in the catalogue's order (`catalogue`: Catalogue's List, Anims and
-- Style): an item whose Catalogue.Anims name is in `dances` (Kit.ClubLife.Anim) is a dance, looped and following the
-- tempo (dance true), on its Catalogue.Style tab among the free dances (brief 25 answer 4), which must be one of `tabs`
-- (Kit.Emotes.DanceTabs); one whose name is in `emotes` (Kit.Profile.Emotes) an emote on the group `emotePage`, played
-- once. Each carries item (its catalogue id) and price as well as group, name, loop, key and id; one not uploaded (id 0
-- or missing) is left out, as an item with no animation is.
function EmoteList.shop(
	catalogue: any,
	dances: { [string]: number },
	emotes: { [string]: number },
	tabs: { { key: string } },
	emotePage: string
): { Slice }
	local tabKeys = {}
	for _, tab in tabs do
		tabKeys[tab.key] = true
	end
	local list: { Slice } = {}
	for _, item in catalogue.List do
		local key = catalogue.Anims[item.id]
		local dance = key ~= nil and dances[key] ~= nil
		local id = if key == nil then nil elseif dance then dances[key] else emotes[key]
		local group = emotePage
		if dance then
			group = catalogue.Style[item.id]
			assert(
				group ~= nil and tabKeys[group] == true,
				"EmoteList.shop: " .. item.id .. "'s style is no DANCE tab: " .. tostring(group)
			)
		end
		if uploaded(id) then
			table.insert(list, {
				group = group,
				name = item.name,
				loop = dance,
				key = key,
				id = id,
				dance = dance,
				item = item.id,
				price = item.price,
			})
		end
	end
	return list
end

return EmoteList
