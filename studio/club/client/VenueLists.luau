--!strict
-- Every show venue's tracks as one ordered key list (brief 42, docs/ops/adding-music.md): the keys the song
-- registration logs and analyses, and the offline gates check. Pure Luau, no Roblox API; Kit's tables are passed in.
--   VenueLists.keys(venues, playlists, party, default) -> { string }
-- venues is Kit.ShowVenues, playlists Kit.Sound.Playlists, party Kit.Sound.Party and default the venue listed first
-- (VenueNames.Default, ECLIPSE). The default venue comes first and then the others by id; each venue gives its club
-- set (playlists[Lists.Club]) and then its hard set (party[Lists.Hard], when it names one), in list order. A key
-- already listed is not listed again, so a venue that repeats another's tracks adds only its own.
-- Users: docs/detail-notes/eclipse-cues/tools/log_relay.server.luau (the logger's default keys),
-- docs/detail-notes/show-control/tools/track_analysis.py (through studio/club/tests/show/venuekeys.luau),
-- studio/club/tests/show/trackdata.luau and studio/club/tests/cues.luau.
-- Test: studio/club/tests/show/venuelists.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueLists. Mirror of studio/club/client/VenueLists.luau.

export type Lists = { Club: string, Hard: string? }
export type Venue = { Id: string, Lists: Lists }
export type KeyLists = { [string]: { string } }

local MODULE = "VenueLists"

local VenueLists = {}

-- the venue ids, the default first and then the rest in id order
local function venueOrder(venues: { [string]: Venue }, default: string): { string }
	assert(venues[default] ~= nil, MODULE .. ": no venue " .. default .. " (the default)")
	local rest: { string } = {}
	for id in venues do
		if id ~= default then
			table.insert(rest, id)
		end
	end
	table.sort(rest)
	table.insert(rest, 1, default)
	return rest
end

function VenueLists.keys(venues: { [string]: Venue }, playlists: KeyLists, party: KeyLists, default: string): { string }
	local keys: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(list: { string }?, what: string)
		assert(list ~= nil, MODULE .. ": no list " .. what)
		for _, key in list do
			if seen[key] == nil then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	for _, id in venueOrder(venues, default) do
		local lists = venues[id].Lists
		add(playlists[lists.Club], id .. ".Lists.Club " .. lists.Club)
		local hard = lists.Hard
		if hard ~= nil then
			add(party[hard], id .. ".Lists.Hard " .. hard)
		end
	end
	return keys
end

return table.freeze(VenueLists)
