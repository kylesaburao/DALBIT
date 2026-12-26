--!strict
-- Food validates first bites and shows only committed membership. Stand-ins control Profile's
-- discovery response and section independently. wrap_recovery drives the persistence path.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local ProfileApi = require("../../DalbitProfile/ProfileApi")
local EatMoments = require("../EatMoments")
local FoodProfile = require("../FoodProfile")
local FoodWraps = require("../FoodWraps")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local WrapRules = require("../../../ReplicatedStorage/DalbitFood/WrapRules")

local CLASSICS = Kit.Food.Wraps.Classics
local SECTION, SAUCE = EatDepthNames.SECTION, EatDepthNames.SAUCE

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

local PLAYER: any = { UserId = 1 }

local function harness()
	local view: FoodProfile.Read = { authoritative = true, sessionOnly = false }
	local state = { available = true, novel = true }
	local saved: { [string]: boolean } = {}
	local submitted, said = {} :: { string }, {} :: { string }
	local sent, badges = {} :: { { string } }, {} :: { Player }
	local wraps = FoodWraps.new({
		classics = CLASSICS,
		read = function(): FoodProfile.Read?
			return if state.available then view else nil
		end,
		section = function()
			assert(FoodProfile.canReadSections(view), "no speculative read")
			return { [SECTION.Found] = saved }
		end,
		discoverWrap = function(player: any, id: string): boolean
			eq(player, PLAYER, "diner")
			table.insert(submitted, id)
			if view.sessionOnly then
				saved[id] = true
			end
			return state.novel
		end,
		badge = function(player: Player)
			table.insert(badges, player)
		end,
		send = function(_player: any, ids: { string })
			table.insert(sent, ids)
		end,
		say = function(why: string)
			table.insert(said, why)
		end,
	})
	return {
		wraps = wraps,
		state = state,
		saved = saved,
		view = view,
		submitted = submitted,
		badges = badges,
		sent = sent,
		said = said,
	}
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

test("only Profile knows whether a matched classic is new, and publication waits for commit", function()
	local h = harness()
	local id = CLASSICS[1].id
	eq(h.wraps.discover(PLAYER, biteOf(id)), true, "new reaction")
	eq(h.submitted[1], id, "matched classic")
	h.state.novel = false
	eq(h.wraps.discover(PLAYER, biteOf(id)), false, "pending duplicate")
	eq(#h.sent, 0, "no premature send")
	h.saved[id] = true
	h.wraps.refresh(PLAYER)
	eq(h.sent[1][1], id, "committed")
	eq(h.wraps.discover(PLAYER, biteOf(id)), false, "known")
	eq(#h.sent, 1, "no duplicate send")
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
	eq(#h.submitted, 0, "no discovery submitted")
end)

test("no profile means no submission, reaction or empty book", function()
	local h = harness()
	h.state.available = false
	eq(h.wraps.discover(PLAYER, biteOf(CLASSICS[1].id)), false)
	eq(#h.submitted, 0)
	eq(#h.said, 1, "warned")
	eq(h.wraps.found(PLAYER), nil)
	h.wraps.send(PLAYER)
	eq(#h.sent, 0)
end)

for _, saveFirst in { false, true } do
	test(
		"uncertain PERFECT bite survives " .. (if saveFirst then "save-first" else "load-first") .. " without replay",
		function()
			local h = harness()
			local scope = Scope.new()
			EatMomentsWorld.watchProfile(scope, ProfileApi, h.wraps)
			local a, b, c = CLASSICS[1].id, CLASSICS[2].id, CLASSICS[3].id
			h.view.authoritative = false
			h.state.novel = false
			local grants, reactions = 0, {} :: { string }
			local react = table.clone(Kit.Food.Eat.React)
			react.Word = Kit.Food.Eat.Word.Text
			local moments = EatMoments.new({
				react = react,
				perfectPoints = Kit.Profile.Earn.Perfect,
				playerOf = function()
					return PLAYER
				end,
				notePerfect = function()
					return "meal:1"
				end,
				grant = function()
					grants += 1
					return true
				end,
				newWrap = h.wraps.discover,
				fire = function(_char: any, moment: EatDepthNames.Moment)
					table.insert(reactions, moment.kind)
				end,
			})
			local bite = biteOf(c)
			bite.perfect = true
			moments.onAct({}, Hand.ACT.Eat, Hand.ITEM.Wrap, bite)
			eq(h.submitted[1], c, "outage discovery reaches Profile")
			eq(reactions[1], EatDepthNames.MOMENT.Perfect, "no unverified NEW WRAP")
			h.wraps.send(PLAYER)
			eq(h.wraps.found(PLAYER), nil, "no provisional book")
			eq(#h.sent + #h.badges, 0, "no speculative effects")
			h.saved[b], h.saved[a] = true, true
			h.view.authoritative = true
			if saveFirst then
				h.saved[c] = true
				ProfileApi.refreshed:Fire(PLAYER)
			end
			ProfileApi.loaded:Fire(PLAYER)
			eq(#h.sent, 1, "one initial book")
			eq(#h.sent[1], if saveFirst then 3 else 2, "only committed ids")
			h.saved[c] = true
			ProfileApi.refreshed:Fire(PLAYER)
			ProfileApi.refreshed:Fire(PLAYER)
			eq(#h.sent, if saveFirst then 1 else 2, "only changed book")
			local book = h.sent[#h.sent]
			eq(book[1], a)
			eq(book[2], b)
			eq(book[3], c)
			eq(#reactions, 1, "no replayed bite")
			eq(grants, 1, "no replayed PERFECT")
			eq(#h.submitted, 1, "no repeat bite")
			scope:clean()
		end
	)
end

test("deliberate session-only profiles show discoveries immediately", function()
	local h = harness()
	h.view.authoritative, h.view.sessionOnly = false, true
	local id = CLASSICS[1].id
	eq(h.wraps.discover(PLAYER, biteOf(id)), true)
	eq(h.sent[1][1], id)
	h.state.novel = false
	eq(h.wraps.discover(PLAYER, biteOf(id)), false)
	eq(#h.sent, 1)
end)

test("complete books reconcile on load and transition once per player, even across respawns", function()
	local h = harness()
	local scope = Scope.new()
	EatMomentsWorld.watchProfile(scope, ProfileApi, h.wraps)
	for i = 2, #CLASSICS do
		h.saved[CLASSICS[i].id] = true
	end
	ProfileApi.loaded:Fire(PLAYER)
	local last = CLASSICS[1].id
	eq(h.wraps.discover(PLAYER, biteOf(last)), true)
	eq(#h.badges, 0, "pending last classic")
	h.saved[last] = true
	ProfileApi.refreshed:Fire(PLAYER)
	eq(h.badges[1], PLAYER, "transition")
	ProfileApi.refreshed:Fire(PLAYER)
	eq(#h.sent, 2, "no unchanged refresh")
	h.wraps.send(PLAYER)
	eq(#h.sent, 3, "respawn resends book")
	eq(#h.badges, 1, "no duplicate badge")
	local replacement: any = { UserId = PLAYER.UserId }
	ProfileApi.loaded:Fire(replacement)
	eq(h.badges[2], replacement, "reconcile loaded book independently")
	ProfileApi.closed:Fire(PLAYER)
	ProfileApi.refreshed:Fire(replacement)
	eq(#h.badges, 2, "old close cannot affect replacement")
	scope:clean()
	ProfileApi.loaded:Fire(PLAYER)
	eq(#h.sent, 4, "no publication after stop")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
