--!strict
-- Offline tests for CueMaps (studio/club/client/CueMaps.luau), each ECLIPSE track's published cue map, on the live Kit
-- and Show/TrackData: every track on Kit.Sound.Playlists.Eclipse and Kit.Sound.Party.Eclipse publishes its hand map
-- (Kit.ClubLife.Cues) with no warning; with a track's hand map taken out (nil, or "") of a copy of the hand maps, its
-- map is ClubCues.encode of TrackCues.fromAnalysis over its TrackData with Kit.ClubLife.Show.Cues, and parses to drops
-- with at least one peak; with no TrackData either it is "" with one warning naming the key; an analysis that gives no
-- cues is "" with one warning giving the reason. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/cuemaps.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local CueMaps = require("../client/CueMaps")
local ClubCues = require("../client/ClubCues")
local TrackCues = require("../client/Show/TrackCues")
local TrackData = require("../client/Show/TrackData")
local ShowTypes = require("../client/Show/ShowTypes")
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)

type TrackAnalysis = ShowTypes.TrackAnalysis

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v: unknown, what: string)
	if not v then
		error(what, 2)
	end
end

local C = Kit.ClubLife
local LISTS: { { string } } = { Kit.Sound.Playlists.Eclipse, Kit.Sound.Party.Eclipse }
local PARAMS = CueMaps.params(C.Show.Cues)

-- every key on ECLIPSE's lists, each once, sorted
local function listedKeys(): { string }
	local keys, seen = {}, {}
	for _, list in LISTS do
		for _, key in list do
			if seen[key] == nil then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	table.sort(keys)
	return keys
end

-- a copy of the hand maps
local function handCopy(): { [string]: string }
	local hand: { [string]: string } = table.clone(C.Cues)
	return hand
end

-- the first listed key with TrackData
local function loggedKey(): string
	for _, key in listedKeys() do
		if TrackData[key] ~= nil then
			return key
		end
	end
	error("no listed ECLIPSE track has TrackData")
end

-- the analysis's cues encoded, as the test computes them itself
local function encodedAnalysis(analysis: TrackAnalysis): string
	local made = TrackCues.fromAnalysis(analysis, PARAMS)
	local cues: { ClubCues.Cue } = {}
	for i, c in made do
		cues[i] = { t = c.t, kind = c.kind, peak = c.peak }
	end
	return (ClubCues.encode(cues))
end

test("params: Kit.ClubLife.Show.Cues by TrackCues' names", function()
	local k = C.Show.Cues
	truthy(PARAMS.peakMargin == k.PeakMargin and PARAMS.peakMax == k.PeakMax, "peak values")
	truthy(PARAMS.burstRise == k.BurstRise and PARAMS.burstWindow == k.BurstWindow, "burst values")
	truthy(PARAMS.burstGap == k.BurstGap, "burst gap")
end)

test("every listed ECLIPSE track publishes its hand map, with no warning", function()
	local keys = listedKeys()
	local maps, lines = CueMaps.resolve(LISTS, C.Cues, TrackData, PARAMS)
	local count = 0
	for _, key in keys do
		local own = C.Cues[key]
		truthy(own ~= nil and own ~= "", key .. ": no hand map")
		truthy(maps[key] == own, key .. ": published map is not its hand map")
		count += 1
	end
	for key in maps do
		truthy(table.find(keys, key) ~= nil, key .. ": published but on neither list")
	end
	truthy(#lines == 0, "warnings: " .. table.concat(lines, "; "))
	print(string.format("      %d listed tracks, %d with a hand map", #keys, count))
end)

test(
	"a track without a hand map (nil or empty) publishes its encoded analysis cues: drops, at least one peak",
	function()
		local key = loggedKey()
		local want = encodedAnalysis(TrackData[key])
		for _, removed in { "nil", "empty" } do
			local hand = handCopy()
			if removed == "empty" then
				hand[key] = ""
			else
				hand[key] = nil
			end
			local maps, lines = CueMaps.resolve(LISTS, hand, TrackData, PARAMS)
			truthy(maps[key] == want, key .. " (" .. removed .. "): published " .. tostring(maps[key]))
			local cues, bad = ClubCues.parse(maps[key])
			truthy(#bad == 0, key .. ": unreadable " .. table.concat(bad, "|"))
			local drops, peaks = 0, 0
			for _, c in cues do
				drops += if c.kind == ClubCues.KIND.drop then 1 else 0
				peaks += if c.peak then 1 else 0
			end
			truthy(drops > 0 and peaks >= 1, key .. ": " .. drops .. " drops, " .. peaks .. " peaks")
			for _, line in lines do
				truthy(string.find(line, key, 1, true) ~= nil, "a warning for another track: " .. line)
			end
			for other, map in maps do
				truthy(other == key or map == C.Cues[other], other .. ": not its hand map")
			end
		end
	end
)

test('a track with neither a hand map nor TrackData publishes "" with one warning naming it', function()
	local key = loggedKey()
	local hand = handCopy()
	hand[key] = nil
	local tracks: { [string]: TrackAnalysis } = {}
	for k, a in TrackData do
		if k ~= key then
			tracks[k] = a
		end
	end
	local maps, lines = CueMaps.resolve(LISTS, hand, tracks, PARAMS)
	truthy(maps[key] == "", key .. ": published " .. tostring(maps[key]))
	truthy(#lines == 1 and string.find(lines[1], key, 1, true) ~= nil, "warnings: " .. table.concat(lines, "; "))
end)

test('an analysis that gives no cues publishes "" with one warning giving the reason', function()
	local key = loggedKey()
	local hand = handCopy()
	hand[key] = nil
	local bad = table.clone(PARAMS)
	bad.burstWindow = 0
	local maps, lines = CueMaps.resolve(LISTS, hand, TrackData, bad)
	truthy(maps[key] == "", key .. ": published " .. tostring(maps[key]))
	truthy(#lines == 1 and string.find(lines[1], key, 1, true) ~= nil, "warnings: " .. table.concat(lines, "; "))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
