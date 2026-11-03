--!strict
-- Prints every show venue's tracks (VenueLists.keys over live Kit: Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party
-- and VenueNames.Default), one KEY_PREFIX line per key in list order, for
-- docs/detail-notes/show-control/tools/track_analysis.py, which runs it through studio/gates/luau_bundle.py with the
-- sources `kit` and studio/npc/tests/kit.luau (KitShim's). Not a suite: track_analysis.py names its run. Kit is
-- evaluated, not read by regex, so a list built in code (Kit.Sound.Playlists.Hanmadang) reads as the place reads it.
local VenueLists = require("../../client/VenueLists")
local VenueNames = require("../../client/VenueNames")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local KEY_PREFIX = "key " -- track_analysis.py's VENUE_KEY_PREFIX

for _, key in VenueLists.keys(Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default) do
	print(KEY_PREFIX .. key)
end
