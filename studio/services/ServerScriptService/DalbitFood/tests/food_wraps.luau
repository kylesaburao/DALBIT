--!strict
-- Offline tests for the wrap book's keeper (ServerScriptService/DalbitFood/FoodWraps.luau) over stand-in deps and the
-- real classics: the first bite of a wrap that makes a classic new to the player saves it, pays NEW WRAP once, counts it,
-- and sends the book in book order; a classic already found, a free wrap, a later bite, a wrong sauce, a player with no
-- loaded profile and a save that did not land pay nothing; the last classic awards the badge once. Values come from the
-- real Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local Catalogue = require("../../../../build/Catalogue")
local FoodProfile = require("../FoodProfile")
local FoodWraps = require("../FoodWraps")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local WrapRules = require("../../../ReplicatedStorage/DalbitFood/WrapRules")

local R = ProfileRules.new(Kit.Profile, Catalogue, Kit.Celeb.Stars)
local CLASSICS = Kit.Food.Wraps.Classics
local SECTION, STAT, SAUCE = EatDepthNames.SECTION, EatDepthNames.STAT, EatDepthNames.SAUCE

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the profile's side of the stand-ins: the book it holds, whether it is loaded and whether a save lands
type State = {
	session: typeof(ProfileRules.session("", nil, false)),
	available: boolean,
	sessionOnly: boolean,
	saves: boolean,
}
type Harness = {
	wraps: FoodWraps.FoodWraps,
	state: State,
	grants: { { any } },
	bumps: { { any } },
	badges: { number },
	sent: { { string } },
	said: { string },
}

local EatMomentsWorld = require("../EatMomentsWorld")
local Scope = require("../../../ReplicatedStorage/DalbitFood/Scope")

test("wrap book character watchers follow joins, replacement, leave and stop", function()
	local live = 0
	local function signal(): any
		local s: any = {}
		function s:Connect(fn: any)
			live += 1
			self.fire = fn
			return {
				Disconnect = function()
					live -= 1
					s.fire = nil
				end,
			}
		end
		return s
	end
	local original = { CharacterAdded = signal() }
	local players = {
		PlayerAdded = signal(),
		PlayerRemoving = signal(),
		GetPlayers = function()
			return { original }
		end,
	}
	local scope = Scope.new()
	local sends = 0
	EatMomentsWorld.watchBooks(players, scope, function()
		sends += 1
	end)
	eq(sends, 1, "existing player")
	players.PlayerRemoving.fire(original)
	local baseline = scope:size()
	for _ = 1, 10 do
		local player = { CharacterAdded = signal() }
		players.PlayerAdded.fire(player)
		players.PlayerAdded.fire(player)
		eq(live, 3, "one character, two server listeners")
		player.CharacterAdded.fire()
		players.PlayerRemoving.fire(player)
		eq(live, 2, "left")
		eq(scope:size(), baseline, "no retained handles")
	end
	eq(sends, 11, "one per spawn")
	players.PlayerAdded.fire(original)
	scope:clean()
	eq(live, 0, "stop")
end)

local PLAYER = { UserId = 1 }

local function profileWith(saved: { [string]: boolean })
	local stored = ProfileRules.fresh()
	stored.sections[SECTION.Wraps] = { [SECTION.Found] = saved }
	return stored
end

local function harness(saved: { [string]: boolean }?): Harness
	local state: State = {
		session = ProfileRules.session("diner", profileWith(saved or {}), true),
		available = true,
		sessionOnly = false,
		saves = true,
	}
	local grants: { { any } }, bumps: { { any } }, badges: { number } = {}, {}, {}
	local sent: { { string } }, said: { string } = {}, {}
	local wraps = FoodWraps.new({
		classics = CLASSICS,
		points = Kit.Profile.Earn.Wrap,
		word = Kit.Profile.ToastWords.Wrap,
		read = function(_player: any): FoodProfile.Read?
			return if state.available
				then { authoritative = state.session.ledger.loaded, sessionOnly = state.sessionOnly }
				else nil
		end,
		section = function(_player: any): { [string]: any }?
			return ProfileRules.section(state.session, SECTION.Wraps, R)
		end,
		setSection = function(_player: any, data: { [string]: any }): boolean
			if not state.saves then
				return false
			end
			return (ProfileRules.setSection(state.session, SECTION.Wraps, data, R))
		end,
		grant = function(player: any, id: string, points: number, word: string): boolean
			table.insert(grants, { player, id, points, word })
			return true
		end,
		bump = function(player: any, stat: string, delta: number): boolean
			table.insert(bumps, { player, stat, delta })
			return true
		end,
		badge = function(_player: any)
			table.insert(badges, #sent)
		end,
		send = function(_player: any, found: { string })
			table.insert(sent, found)
		end,
		say = function(why: string)
			table.insert(said, why)
		end,
	})
	return { wraps = wraps, state = state, grants = grants, bumps = bumps, badges = badges, sent = sent, said = said }
end

local function classicOf(id: string): any
	for _, c in CLASSICS do
		if c.id == id then
			return c
		end
	end
	error("no classic " .. id)
end

-- the first bite of the wrap that makes classic `id`: its contents and sauce
local function biteOf(id: string): any
	local c = classicOf(id)
	local tokens: WrapRules.Contents = {}
	for _, t in c.meats do
		table.insert(tokens, t)
	end
	for _, t in c.extras do
		table.insert(tokens, t)
	end
	return {
		kind = Hand.ITEM.Wrap,
		first = true,
		contents = WrapRules.encode(tokens),
		sauce = if c.sauce == EatDepthNames.NONE then nil else c.sauce,
	}
end

test("a new classic is saved, paid once, counted and sent", function()
	-- catches a discovery that is not saved, paid, counted toward SSAM MASTER or shown in the book
	local h = harness()
	local id = CLASSICS[1].id
	eq(h.wraps.discover(PLAYER, biteOf(id)), true, "new")
	eq(ProfileRules.section(h.state.session, SECTION.Wraps, R)[SECTION.Found][id], true, "saved")
	eq(#h.grants, 1, "one grant")
	eq(h.grants[1][2], EatDepthNames.GRANT.Wrap .. id, "its id")
	eq(h.grants[1][3], Kit.Profile.Earn.Wrap, "points")
	eq(h.grants[1][4], Kit.Profile.ToastWords.Wrap, "word")
	eq(h.bumps[1][2], STAT.WrapsFound, "counter")
	eq(h.bumps[1][3], 1, "by one")
	eq(#h.sent, 1, "book sent")
	eq(h.sent[1][1], id, "the book holds it")
end)

test("the same classic again pays nothing", function()
	-- catches a repeat that pays NEW WRAP, or counts toward SSAM MASTER, a second time
	local h = harness()
	local id = CLASSICS[1].id
	h.wraps.discover(PLAYER, biteOf(id))
	eq(h.wraps.discover(PLAYER, biteOf(id)), false, "found already")
	eq(#h.grants, 1, "still one grant")
	eq(#h.bumps, 1, "still one count")
end)

test("a classic found in an earlier session pays nothing", function()
	-- catches a book that is forgotten across sessions (the grant memory keeps only recent ids)
	local id = CLASSICS[2].id
	local h = harness({ [id] = true })
	eq(h.wraps.discover(PLAYER, biteOf(id)), false, "saved already")
	eq(#h.grants, 0, "no grant")
end)

test("later bites, a free wrap, a wrong sauce and a bite of another kind are not discoveries", function()
	-- catches a discovery from anything but the first bite of the wrap that really matches
	local h = harness()
	local id = CLASSICS[1].id
	local later = biteOf(id)
	later.first = false
	eq(h.wraps.discover(PLAYER, later), false, "later bite")
	local wrong = biteOf(id)
	wrong.sauce = if wrong.sauce == SAUCE.Gireum then SAUCE.Ssamjang else SAUCE.Gireum
	eq(h.wraps.discover(PLAYER, wrong), false, "wrong sauce")
	local free =
		{ kind = Hand.ITEM.Wrap, first = true, contents = WrapRules.encode({ EatDepthNames.INGREDIENT.Garlic }) }
	eq(h.wraps.discover(PLAYER, free), false, "free wrap")
	local piece = biteOf(id)
	piece.kind = Hand.ITEM.Piece
	eq(h.wraps.discover(PLAYER, piece), false, "a piece")
	eq(h.wraps.discover(PLAYER, { kind = Hand.ITEM.Wrap, first = true }), false, "no contents")
	eq(#h.grants, 0, "no grants")
	eq(next(h.state.session.ledger.entries), nil, "nothing saved")
end)

test("with no loaded profile nothing is saved or paid, and it is said", function()
	-- catches a discovery lost silently, or paid with no book to remember it
	local h = harness()
	h.state.available = false
	eq(h.wraps.discover(PLAYER, biteOf(CLASSICS[1].id)), false, "refused")
	eq(#h.grants, 0, "no grant")
	eq(#h.said, 1, "said")
	eq(h.wraps.found(PLAYER), nil, "no book")
end)

for _, saveFirst in { false, true } do
	test(
		"failed load skips known and new classics until " .. (if saveFirst then "another save" else "retry"),
		function()
			local a, b, c = CLASSICS[1].id, CLASSICS[2].id, CLASSICS[3].id
			local stored = profileWith({ [a] = true, [b] = true })
			local h = harness()
			local session = ProfileRules.session("returning", nil, false)
			h.state.session = session
			eq(h.wraps.discover(PLAYER, biteOf(a)), false, "unknown history for A")
			eq(h.wraps.discover(PLAYER, biteOf(c)), false, "unknown history for C")
			h.wraps.send(PLAYER)
			eq(h.wraps.found(PLAYER), nil, "no provisional book")
			eq(#session.ledger.entries, 0, "no replacement")
			eq(#h.sent + #h.grants + #h.bumps + #h.badges, 0, "no effects")
			if saveFirst then
				assert(ProfileRules.count(session, STAT.WrapsFound, 1, 0, R))
				local merged, _, refused = ProfileRules.merge(stored, session.ledger, R)
				ProfileRules.saved(session, merged, #session.ledger.entries, refused)
				stored = merged
			else
				ProfileRules.loaded(session, stored)
			end
			h.wraps.send(PLAYER)
			eq(#h.sent[1], 2, "no replay")
			eq(h.sent[1][1], a, "A retained")
			eq(h.sent[1][2], b, "B retained")
			eq(h.wraps.discover(PLAYER, biteOf(a)), false, "A known without grant history")
			eq(h.wraps.discover(PLAYER, biteOf(c)), true, "new C")
			eq(h.wraps.discover(PLAYER, biteOf(c)), false, "C known")
			local book = ProfileRules.merge(stored, session.ledger, R).sections[SECTION.Wraps][SECTION.Found]
			eq(book[a], true, "A saved")
			eq(book[b], true, "B saved")
			eq(book[c], true, "C saved")
			eq(#h.sent, 2, "one update")
			eq(#h.grants, 1, "one grant")
			eq(h.grants[1][2], EatDepthNames.GRANT.Wrap .. c, "only C")
			eq(#h.bumps, 1, "one count")
		end
	)
end

test("session-only profiles can discover without a backing store", function()
	local h = harness()
	h.state.session = ProfileRules.session("offline", nil, false)
	h.state.sessionOnly = true
	local id = CLASSICS[1].id
	eq(h.wraps.discover(PLAYER, biteOf(id)), true, "new")
	eq(h.wraps.discover(PLAYER, biteOf(id)), false, "known")
	eq(h.sent[1][1], id, "sent")
	eq(#h.grants, 1, "one grant")
	eq(#h.bumps, 1, "one count")
end)

test("a save that did not land pays nothing", function()
	-- catches MOON paid for a classic the book would find new again
	local h = harness()
	h.state.saves = false
	eq(h.wraps.discover(PLAYER, biteOf(CLASSICS[1].id)), false, "refused")
	eq(#h.grants, 0, "no grant")
	eq(#h.bumps, 0, "no count")
	eq(#h.said, 1, "said")
end)

test("the book is sent in book order whichever order the classics were found", function()
	-- catches a book the WRAPS tab would show in discovery order
	local h = harness({ [CLASSICS[5].id] = true })
	h.wraps.discover(PLAYER, biteOf(CLASSICS[2].id))
	eq(h.sent[1][1], CLASSICS[2].id, "first")
	eq(h.sent[1][2], CLASSICS[5].id, "second")
	table.clear(h.sent)
	h.wraps.send(PLAYER)
	eq(#h.sent[1], 2, "send repeats the book")
end)

test("the last classic awards the badge once, and not before", function()
	-- catches a badge at 19, none at 20, or one on every later bite
	local saved: { [string]: boolean } = {}
	for i = 2, #CLASSICS do
		saved[CLASSICS[i].id] = true
	end
	local h = harness(saved)
	eq(#h.badges, 0, "none yet")
	eq(h.wraps.discover(PLAYER, biteOf(CLASSICS[1].id)), true, "the last")
	eq(#h.badges, 1, "awarded")
	h.wraps.discover(PLAYER, biteOf(CLASSICS[1].id))
	eq(#h.badges, 1, "once")
	local fewer = harness({ [CLASSICS[2].id] = true })
	fewer.wraps.discover(PLAYER, biteOf(CLASSICS[1].id))
	eq(#fewer.badges, 0, "not at two")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
