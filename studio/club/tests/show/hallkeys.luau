--!strict
-- Prints the hall's Dj zone tracks (Kit.Sound.Playlists.Dj then Kit.Sound.Party.Dj, each key once), one KEY_PREFIX
-- line per key in list order, for docs/detail-notes/show-control/tools/track_analysis.py, which runs it through
-- studio/gates/luau_bundle.py with the sources `kit` and studio/npc/tests/kit.luau (KitShim's), as it runs venuekeys.luau
-- for the show venues. Not a suite: track_analysis.py names its run. Kit is evaluated, not read by regex.
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local KEY_PREFIX = "key " -- track_analysis.py's VENUE_KEY_PREFIX
local ZONE = "Dj" -- the hall's sound zone: its key in Kit.Sound.Playlists and Kit.Sound.Party

local seen: { [string]: boolean } = {}
for _, list in { Kit.Sound.Playlists[ZONE], Kit.Sound.Party[ZONE] } do
	for _, key in list do
		if not seen[key] then
			seen[key] = true
			print(KEY_PREFIX .. key)
		end
	end
end
