-- The emote wheel's slices and the DANCE panel's entries as the clients get them (Kit.Emotes.List resolved): pure Luau
-- on plain tables, so Emotes.server publishes with it and the offline tests (studio/player/tests/dance.luau) drive it.
-- An anim entry's id is looked up in the table passed in (Kit.Npc.Anim, which holds the club's Kit.ClubLife.Anim ids
-- too, one source); an entry whose id is 0 or missing (not uploaded yet) is left out, a pair entry only when both halves
-- are uploaded; a default emote (no anim) always stays. A slice carries group, name and loop, and: emote (a default
-- emote's name); id and key (an anim's id and Kit key); dance (whether its group is one of DanceGroups, the DANCE
-- panel's tabs, and it plays an anim: one that follows ECLIPSE's tempo and is reported to the server); pair and pairId
-- (the partner half's key and id, on the pair entry).
-- ModuleScript at ServerScriptService.DalbitPlayer.EmoteList. Mirror of studio/player/EmoteList.luau in the project folder.
local EmoteList = {}

local function uploaded(id: any): boolean
	return id ~= nil and id ~= 0
end

function EmoteList.resolve(emotes: any, anim: { [string]: number }): { any }
	local groups = {}
	for _, key in string.split(emotes.DanceGroups, ",") do
		groups[key] = true
	end
	local list = {}
	for _, entry in emotes.List do
		local slice = {
			group = entry.group,
			name = entry.name,
			loop = entry.loop,
			emote = entry.emote,
			key = entry.anim,
			dance = entry.anim ~= nil and groups[entry.group] == true,
		}
		local keep = entry.emote ~= nil
		if entry.anim then
			slice.id = anim[entry.anim]
			keep = uploaded(slice.id)
			if keep and entry.pair then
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

return EmoteList
