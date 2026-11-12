--!strict
-- Offline test of the hall claim across take and release (DalbitMix/MixDecks.luau, brief 61 item 153.2): the hall is the DJ line's
-- (DeckHooks.claimHall: DROP off) only while the players hold it, and the house's own rules return at the release. A fake Env
-- whose Playlists keeps the zone as the real one does (a hand while still handed calls the pending release off). Each test
-- names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_hall_claim.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../../ReplicatedStorage/DalbitMix/MixState")
local MixDecks = require("../MixDecks")

local Attr, Deck = MixNames.Attr, MixNames.Deck

type P = { UserId: number }
-- the zone as Playlists keeps it, and the claims: how many were made and how many of them are still held
type Rig = {
	clock: { now: number },
	attrs: { [string]: MixState.AttrValue },
	zone: { handed: boolean, pendingEnd: number? },
	hands: number,
	releases: { number },
	claims: number,
	held: number,
}

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local DJ: P, NEXT: P = { UserId = 11 }, { UserId = 22 }
local HOUSE_KEY, HOUSE_PLAYED = "t1", 12 -- the house track and the seconds it had played when handed over
local RELEASE_WAIT = 30 -- seconds from now to the end a release waits for

local function newRig(): (MixDecks.Decks<P>, Rig)
	local rig: Rig = {
		clock = { now = 1000 },
		attrs = {},
		zone = { handed = false, pendingEnd = nil },
		hands = 0,
		releases = {},
		claims = 0,
		held = 0,
	}
	local env: MixDecks.Env<P> = {
		now = function()
			return rig.clock.now
		end,
		idOf = function(player: P)
			return player.UserId
		end,
		every = function(_seconds: number, _fn: () -> ())
			return function() end
		end,
		publish = function(changed)
			for key, value in changed do
				rig.attrs[key] = value
			end
		end,
		unpublish = function(keys)
			for _, key in keys do
				rig.attrs[key] = nil
			end
		end,
		connect = function(_handler)
			return function() end
		end,
		tell = function() end,
		track = function(_key: string)
			return nil
		end,
		nextTrack = function()
			return nil
		end,
		playlists = {
			-- as Playlists.hand: a zone still handed calls its pending release off and stays the decks'
			hand = function(at: number): (MixDecks.Handed?, boolean)
				if rig.zone.handed then
					rig.zone.pendingEnd = nil
					return nil, true
				end
				rig.hands += 1
				rig.zone.handed = true
				return { key = HOUSE_KEY, start = at - HOUSE_PLAYED }, true
			end,
			release = function(endsAt: number)
				table.insert(rig.releases, endsAt)
				rig.zone.pendingEnd = endsAt
			end,
		},
		claimHall = function()
			rig.claims += 1
			rig.held += 1
			local live = true
			return function()
				if live then
					live = false
					rig.held -= 1
				end
			end
		end,
		hype = function()
			return true
		end,
		warn = function() end,
		close = function() end,
	}
	local decks = MixDecks.new({
		env = env,
		onRated = function() end,
		onLouder = function() end,
		onFilled = function() end,
		onRequest = function() end,
	})
	return decks, rig
end

-- the pending release reaches its end: the house plays its own music again and the zone is no longer handed
local function releaseLands(rig: Rig)
	local endsAt = rig.zone.pendingEnd
	expect(endsAt ~= nil, "no release is pending")
	rig.clock.now = endsAt :: number
	rig.zone.handed, rig.zone.pendingEnd = false, nil
end

test(
	"a release gives the hall claim back, so DROP and the house's rules return (the hall stayed claimed for good)",
	function()
		local decks, rig = newRig()
		expect(decks:take(DJ) and rig.claims == 1 and rig.held == 1, "the take did not claim the hall")
		decks:fadeToHouse()
		decks:release(rig.clock.now + RELEASE_WAIT)
		expect(#rig.releases == 1, "the release did not reach Playlists.release")
		expect(rig.held == 0, "the hall is still claimed after the release")
	end
)

test(
	"the next take after the release landed hands the hall over and claims it again (a later DJ ran with DROP on)",
	function()
		local decks, rig = newRig()
		decks:take(DJ)
		decks:fadeToHouse()
		decks:release(rig.clock.now + RELEASE_WAIT)
		releaseLands(rig)
		expect(decks:take(NEXT), "the next take was refused")
		expect(
			rig.hands == 2 and rig.claims == 2 and rig.held == 1,
			"the next take did not hand and claim the hall again"
		)
		expect(rig.attrs[Attr.key(Deck.A, Attr.Deck.Owner)] == NEXT.UserId, "the next DJ does not own deck A")
	end
)

test(
	"a take while the release is still pending wins: the release is called off and the hall is claimed again, with no second hand (item 142: the DJ was seated with no decks)",
	function()
		local decks, rig = newRig()
		decks:take(DJ)
		decks:fadeToHouse()
		decks:release(rig.clock.now + MixConfig.Takeback.HandLeadSeconds + RELEASE_WAIT)
		expect(rig.held == 0, "the hall is still claimed after the release")
		expect(decks:take(NEXT), "the take during the pending release was refused")
		expect(rig.zone.pendingEnd == nil, "the pending release was not called off")
		expect(rig.hands == 1, "the take handed the hall over a second time")
		expect(rig.claims == 2 and rig.held == 1, "the take did not claim the hall again")
		expect(
			rig.attrs[Attr.key(Deck.A, Attr.Deck.Owner)] == NEXT.UserId
				and rig.attrs[Attr.key(Deck.B, Attr.Deck.Owner)] == NEXT.UserId,
			"the DJ who took does not own both decks"
		)
	end
)

test("a handover's take while the players hold the hall keeps the one claim (a claim per take)", function()
	local decks, rig = newRig()
	decks:take(DJ)
	decks:take(NEXT)
	expect(rig.claims == 1 and rig.held == 1, "a take while held claimed again")
end)

test("destroy after a release leaves no claim behind and releases nothing twice", function()
	local decks, rig = newRig()
	decks:take(DJ)
	decks:fadeToHouse()
	decks:release(rig.clock.now + RELEASE_WAIT)
	decks:destroy()
	expect(rig.held == 0 and rig.claims == 1, "destroy left a claim or claimed")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_hall_claim: " .. #failed .. " failed")
end
