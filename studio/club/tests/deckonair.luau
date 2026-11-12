--!strict
-- Offline tests of a venue's player DJ deck on air (the pure module studio/club/DeckOnAir.luau): which DalbitMix venue entry a
-- venue's hold follows (by its show, or by its zone for ECLIPSE, whose entry has no show and is enabled), and the deck
-- read off the decks' state with its speed, each reason warned. The entries are DalbitMix's MixVenues.build over the real Kit;
-- the decks' state functions are fakes. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/deckonair.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local DeckOnAir = require("../DeckOnAir")
local MixVenues = require("../../services/ReplicatedStorage/DalbitMix/MixVenues")
local MixVenueNames = require("../../services/ReplicatedStorage/DalbitMix/MixVenueNames")
local VenueNames = require("../client/VenueNames")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function view(entry: MixVenues.Entry): (string, string?)
	local show = entry.show
	return entry.zone, if show ~= nil then show.id else nil
end

local ALL = MixVenues.build(Kit :: MixVenues.KitView)
local ENABLED = MixVenues.enabled(ALL)
local Id = MixVenueNames.Id
local stadium = Kit.ShowVenues.hanmadang

test("HANMADANG's entry by its show, and by its zone", function()
	local byShow = DeckOnAir.indexOf(ENABLED, view, stadium.Id, "")
	eq(byShow ~= nil and ENABLED[byShow].id, Id.Hanmadang, "by show")
	local byZone = DeckOnAir.indexOf(ENABLED, view, nil, stadium.Zone)
	eq(byZone ~= nil and ENABLED[byZone].id, Id.Hanmadang, "by zone")
end)

test("ECLIPSE's entry by its zone (it has no show), among the enabled entries", function()
	-- catches ECLIPSE's hold finding no entry, so the club never steps Hina aside for the line's player
	local club = Kit.ClubLife.SoundZone
	local at = DeckOnAir.indexOf(ALL, view, Kit.ShowVenues[VenueNames.Default].Id, club)
	eq(at ~= nil and ALL[at].id, Id.Eclipse, "built directly, by zone")
	local on = DeckOnAir.indexOf(ENABLED, view, nil, club)
	eq(on ~= nil and ENABLED[on].id, Id.Eclipse, "among the enabled entries, by zone")
end)

test("no entry for a zone and show no venue has", function()
	eq(DeckOnAir.indexOf(ALL, view, "nowhere", "nowhere"), nil, "none")
end)

-- fakes for the decks' state: litAt names the deck lit by the attributes, fromState gives a playing record at speed
local NAMES = { ShowDeck = "ShowDeckName", ShowAt = "ShowAtName" }
local SPEED = 1.08
local function deps(reason: string?): (DeckOnAir.Deps, { [string]: unknown })
	local seen: { [string]: unknown } = {}
	return {
		names = NAMES,
		litAt = function(showDeck: unknown, showAt: unknown, now: number): string?
			seen.showDeck, seen.showAt, seen.litNow = showDeck, showAt, now
			return if type(showDeck) == "string" then showDeck else nil
		end,
		fromState = function(attributes: { [string]: unknown }, deckId: string, now: number, lengthOf)
			seen.deck, seen.now, seen.length = deckId, now, lengthOf("Track")
			if reason ~= nil then
				return nil, reason
			end
			return {
				key = "Track",
				pos = 12,
				now = now,
				paused = false,
				length = 200,
				start = now - 12 / SPEED,
				nextStart = nil,
				speed = SPEED,
			},
				nil
		end,
		lengthOf = function(_key: string): number?
			return 200
		end,
	},
		seen
end
local function warns(): (DeckOnAir.Warn, { string })
	local said: { string } = {}
	return function(reason: string, detail: string?)
		table.insert(said, reason .. "|" .. tostring(detail))
	end, said
end

test("the lit deck's playing, its speed with it, read at now over the names given", function()
	local d, seen = deps(nil)
	local warn, said = warns()
	local p = DeckOnAir.read({ ShowDeckName = "B", ShowAtName = 5 }, 100, d, warn, "State")
	eq(p ~= nil and p.key, "Track", "the deck's track")
	eq(p ~= nil and p.speed, SPEED, "its speed")
	eq(seen.showDeck, "B", "litAt read ShowDeck")
	eq(seen.showAt, 5, "litAt read ShowAt")
	eq(seen.deck, "B", "fromState read the lit deck")
	eq(seen.now, 100, "at now")
	eq(seen.length, 200, "lengths from lengthOf")
	eq(#said, 0, "nothing warned")
end)

test("no deck lit: nil, nothing warned", function()
	local d = deps(nil)
	local warn, said = warns()
	eq(DeckOnAir.read({}, 100, d, warn, "State"), nil, "nil")
	eq(#said, 0, "nothing warned")
end)

test("no state: nil, NoState warned with its label; fromState's reason warned", function()
	local d = deps("no length")
	local warn, said = warns()
	eq(DeckOnAir.read(nil, 100, d, warn, "State"), nil, "no state")
	eq(said[1], DeckOnAir.REASON.NoState .. "|State", "NoState")
	eq(DeckOnAir.read({ ShowDeckName = "A" }, 100, d, warn, "State"), nil, "a reason")
	eq(said[2], "no length|State", "the reason")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
