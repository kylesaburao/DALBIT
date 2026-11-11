--!strict
-- Offline test of what the line's client HUD draws (DalbitMix/MixLineView.luau: stripOf, mineOf, clock, model). Each test names the
-- failure it catches; the words are MixNames.Words and the times come from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_hud.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineNames = require("../MixLineNames")
local MixLineView = require("../MixLineView")
local MixNames = require("../MixNames")

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local RowId, PartKind, PartRole = MixLineView.RowId, MixLineView.PartKind, MixLineView.PartRole
local S, M = MixLineNames.Strip, MixLineNames.Mine
local NOW = 1000

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function getter(values: { [string]: unknown }): (string) -> unknown
	return function(name: string): unknown
		return values[name]
	end
end
local function strip(values: { [string]: unknown }): MixLineView.Strip
	return MixLineView.stripOf(getter(values))
end
local function mine(values: { [string]: unknown }): MixLineView.Mine
	return MixLineView.mineOf(getter(values))
end
local function rowOf(model: MixLineView.Model, id: string): MixLineView.Row?
	for _, row in model.rows do
		if row.id == id then
			return row
		end
	end
	return nil
end
local function words(row: MixLineView.Row?): { string }
	local out: { string } = {}
	if row ~= nil then
		for _, part in row.parts do
			table.insert(out, part.text)
		end
	end
	return out
end
local function same(a: { string }, b: { string }): boolean
	return table.concat(a, "|") == table.concat(b, "|")
end
local function buttonOf(row: MixLineView.Row?, verb: string): MixLineView.Part?
	if row == nil then
		return nil
	end
	for _, part in row.parts do
		if part.verb == verb then
			return part
		end
	end
	return nil
end

local STRANGER = mine({})
local DECKS = strip({ [S.OnDecks] = "ON THE DECKS MINA", [S.Next] = "NEXT JOON +2", [S.CanSkip] = true })

test("attributes of the wrong type are absent, so a stray attribute cannot put a number in a label", function()
	local s = strip({ [S.OnDecks] = 5, [S.CanSkip] = "yes", [S.VoteEndsAt] = "soon" })
	expect(s.onDecks == nil and s.canSkip == false and s.voteEndsAt == nil, "a wrong-typed value was read")
end)

test("a stranger's prompt reads Join, an empty action word None, a known word its action", function()
	expect(STRANGER.action == MixLineNames.Action.Join, "no attribute must be Join")
	expect(mine({ [M.Action] = "" }).action == MixLineNames.Action.None, "empty must be None")
	expect(mine({ [M.Action] = Words.LeaveLine }).action == MixLineNames.Action.Leave, "LEAVE DJ LINE must be Leave")
	expect(mine({ [M.Action] = Words.TakeDecks }).action == MixLineNames.Action.Take, "TAKE THE DECKS must be Take")
end)

test("the clock rounds up and splits minutes, so 0:24 shows for 23.2 s left and the last second reads 0:01", function()
	expect(MixLineView.clock(23.2) == "0:24", "23.2 s must read 0:24")
	expect(MixLineView.clock(0.1) == "0:01", "0.1 s must read 0:01")
	expect(MixLineView.clock(61) == "1:01", "61 s must read 1:01")
	expect(MixLineView.clock(-3) == "0:00", "a past time must read 0:00")
end)

test("the hall strip shows who is on, who is next and SKIP DJ (a danger button that starts a vote)", function()
	local row = rowOf(MixLineView.model(DECKS, STRANGER, NOW, true), RowId.Strip)
	expect(same(words(row), { "ON THE DECKS MINA", "NEXT JOON +2", Words.SkipDj }), "strip words wrong")
	local skip = buttonOf(row, Verb.VoteStart)
	expect(
		skip ~= nil and skip.role == PartRole.Danger and skip.kind == PartKind.Button,
		"SKIP DJ must be a danger button"
	)
end)

test("no SKIP DJ when a vote may not start, and none for the DJ or guest who would be voted on", function()
	local closed = strip({ [S.OnDecks] = "ON THE DECKS MINA", [S.CanSkip] = false })
	expect(
		buttonOf(rowOf(MixLineView.model(closed, STRANGER, NOW, true), RowId.Strip), Verb.VoteStart) == nil,
		"SKIP DJ shown while closed"
	)
	local players: { string } = { LineState.OnDecks, LineState.Guest }
	for _, state in players do
		local row = rowOf(MixLineView.model(DECKS, mine({ [M.State] = state }), NOW, true), RowId.Strip)
		expect(buttonOf(row, Verb.VoteStart) == nil, state .. " must not see SKIP DJ")
	end
end)

test("the strip is only for listeners in the hall and only while a player DJs", function()
	expect(rowOf(MixLineView.model(DECKS, STRANGER, NOW, false), RowId.Strip) == nil, "strip shown outside the hall")
	expect(rowOf(MixLineView.model(strip({}), STRANGER, NOW, true), RowId.Strip) == nil, "strip shown with nobody on")
end)

test("a voter sees SKIP DJ? YES NO and the clock; after voting the tally replaces the buttons", function()
	local vote =
		strip({ [S.OnDecks] = "ON THE DECKS MINA", [S.VoteText] = "YES 1 OF 3 NEEDED", [S.VoteEndsAt] = NOW + 23.2 })
	local before = rowOf(MixLineView.model(vote, mine({ [M.CanVote] = true }), NOW, true), RowId.Strip)
	expect(
		same(words(before), { Words.SkipDj .. "?", Words.Yes, Words.No, "0:24" }),
		"voter row wrong: " .. table.concat(words(before), "|")
	)
	local yes, no = buttonOf(before, Verb.VoteYes), buttonOf(before, Verb.VoteNo)
	expect(yes ~= nil and yes.role == PartRole.Danger, "YES must be danger")
	expect(no ~= nil and no.role == PartRole.Secondary, "NO must be secondary")
	local after = rowOf(MixLineView.model(vote, mine({ [M.CanVote] = false }), NOW, true), RowId.Strip)
	expect(
		same(words(after), { "YES 1 OF 3 NEEDED", "0:24" }) and buttonOf(after, Verb.VoteYes) == nil,
		"a spent voter must see the tally only"
	)
end)

test("a result shows for its window and then the strip returns to who is on", function()
	local result =
		strip({ [S.OnDecks] = "ON THE DECKS MINA", [S.Result] = Words.DjSkipped, [S.ResultEndsAt] = NOW + 3 })
	expect(
		same(words(rowOf(MixLineView.model(result, STRANGER, NOW, true), RowId.Strip)), { Words.DjSkipped }),
		"result not shown"
	)
	local late = MixLineView.model(result, STRANGER, NOW + 3, true)
	expect(same(words(rowOf(late, RowId.Strip)), { "ON THE DECKS MINA" }), "an ended result must go")
end)

test("a waiting player sees YOU ARE 3RD and LEAVE DJ LINE sending LeaveLine", function()
	local row = rowOf(
		MixLineView.model(strip({}), mine({ [M.State] = LineState.Waiting, [M.Place] = "YOU ARE 3RD" }), NOW, true),
		RowId.Line
	)
	expect(same(words(row), { "YOU ARE 3RD", Words.LeaveLine }), "waiting row wrong")
	local leave = buttonOf(row, Verb.LeaveLine)
	expect(leave ~= nil and leave.role == PartRole.Danger, "LEAVE DJ LINE must be danger")
end)

test("a called-up player sees the call and a TakeDecks button with the 45 s window counting down", function()
	local calledEnds = NOW + MixConfig.Line.CallUpSeconds
	local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = calledEnds })
	local row = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Line)
	expect(same(words(row), { Words.CalledUp, MixLineView.clock(MixConfig.Line.CallUpSeconds) }), "call-up row wrong")
	local take = buttonOf(row, Verb.TakeDecks)
	expect(take ~= nil and take.role == PartRole.Primary, "TAKE THE DECKS must be the primary button")
end)

test("a B2B invite shows B2B WITH NAME, ACCEPT, DECLINE and the clock, and goes when it expires", function()
	local m = mine({ [M.Invite] = "MINA", [M.InviteEndsAt] = NOW + MixConfig.B2b.InviteSeconds })
	local row = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Invite)
	expect(
		same(
			words(row),
			{ "B2B WITH MINA", Words.Accept, Words.Decline, MixLineView.clock(MixConfig.B2b.InviteSeconds) }
		),
		"invite row wrong"
	)
	expect(
		buttonOf(row, Verb.Accept) ~= nil and buttonOf(row, Verb.Decline) ~= nil,
		"ACCEPT and DECLINE must send their verbs"
	)
	expect(
		rowOf(MixLineView.model(strip({}), m, NOW + MixConfig.B2b.InviteSeconds, true), RowId.Invite) == nil,
		"an expired invite stayed"
	)
end)

test("a refusal's words show as a row of their own", function()
	local row = rowOf(MixLineView.model(strip({}), mine({ [M.Notice] = Words.Unlock }), NOW, true), RowId.Notice)
	expect(same(words(row), { Words.Unlock }), "notice row wrong")
end)

test(
	"a finished set shows its word with REJOIN LINE sending JoinLine, only while the player is out of the line, and goes at its end",
	function()
		local ends = NOW + MixConfig.Line.CallUpSeconds
		local m = mine({ [M.SetWord] = Words.GoodSet, [M.SetWordEndsAt] = ends })
		local row = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Set)
		expect(same(words(row), { Words.GoodSet, Words.RejoinLine, MixLineView.clock(ends - NOW) }), "set row wrong")
		local rejoin = buttonOf(row, Verb.JoinLine)
		expect(rejoin ~= nil and rejoin.role == PartRole.Primary, "REJOIN LINE must be the primary button")
		local back = mine({ [M.SetWord] = Words.SetDone, [M.SetWordEndsAt] = ends, [M.State] = LineState.Waiting })
		expect(
			buttonOf(rowOf(MixLineView.model(strip({}), back, NOW, true), RowId.Set), Verb.JoinLine) == nil,
			"REJOIN offered to a player already in line"
		)
		expect(rowOf(MixLineView.model(strip({}), m, ends, true), RowId.Set) == nil, "an ended set word stayed")
	end
)

test("a stranger with nothing to say gets no rows", function()
	expect(#MixLineView.model(strip({}), STRANGER, NOW, true).rows == 0, "rows drawn for nothing")
end)

test("refreshAt is the next clock second, so the HUD redraws once a second and not per frame", function()
	local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = NOW + 10.4 })
	local at = MixLineView.model(strip({}), m, NOW, true).refreshAt
	expect(
		at ~= nil and math.abs(at - (NOW + 0.4)) < 1e-6,
		"next change must be the 9.4 to 9 boundary at +0.4 s, got " .. tostring(at)
	)
	expect(MixLineView.model(DECKS, STRANGER, NOW, true).refreshAt == nil, "a strip with no clock has no timed change")
	local result = strip({ [S.OnDecks] = "X", [S.Result] = Words.VoteFailed, [S.ResultEndsAt] = NOW + 3 })
	expect(MixLineView.model(result, STRANGER, NOW, true).refreshAt == NOW + 3, "a result must refresh at its end")
end)

test("every word the HUD draws is upper case and free of the middle dot", function()
	local vote =
		strip({ [S.OnDecks] = "ON THE DECKS MINA", [S.VoteText] = "YES 1 OF 3 NEEDED", [S.VoteEndsAt] = NOW + 20 })
	local m = mine({
		[M.CanVote] = true,
		[M.State] = LineState.Waiting,
		[M.Place] = "YOU ARE 3RD",
		[M.Invite] = "MINA",
		[M.InviteEndsAt] = NOW + 9,
	})
	for _, row in MixLineView.model(vote, m, NOW, true).rows do
		for _, part in row.parts do
			expect(part.text == string.upper(part.text), part.text .. " is not upper case")
			expect(string.find(part.text, "\u{00B7}", 1, true) == nil, part.text .. " has a middle dot")
		end
	end
end)

-- the index of each row in the model, by id
local function places(model: MixLineView.Model): { [string]: number }
	local out: { [string]: number } = {}
	for i, row in model.rows do
		out[row.id] = i
	end
	return out
end

test(
	"the strip row keeps its place, drawn empty, while the stack shows any card, so a skip or the decks emptying moves no card",
	function()
		local ends = NOW + MixConfig.Line.CallUpSeconds
		local m = mine({
			[M.State] = LineState.Waiting,
			[M.Place] = "YOU ARE 3RD",
			[M.SetWord] = Words.SetDone,
			[M.SetWordEndsAt] = ends,
		})
		local before = places(MixLineView.model(DECKS, m, NOW, true))
		local skipped = strip({ [S.Result] = Words.DjSkipped, [S.ResultEndsAt] = NOW + 3 })
		local cases: { [string]: MixLineView.Model } = {
			["a skip result"] = MixLineView.model(skipped, m, NOW, true),
			["the skip result's end with nobody on"] = MixLineView.model(skipped, m, NOW + 3, true),
			["the decks emptying"] = MixLineView.model(strip({}), m, NOW, true),
		}
		for what, model in cases do
			local after = places(model)
			for _, id in { RowId.Strip, RowId.Line, RowId.Set } do
				expect(after[id] == before[id], id .. " moved on " .. what)
			end
		end
		local empty = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Strip)
		expect(
			empty ~= nil and #empty.parts == 1 and empty.parts[1].kind == PartKind.Spacer and empty.parts[1].text == "",
			"the reserved strip must be one Spacer part, so it keeps a row's height with no words"
		)
	end
)

test("the kept strip draws nothing (no fill, no stroke) and stands as tall as a filled strip", function()
	local sizes: MixLineView.Sizes = { ChipHeight = 10, RowGap = 3 } -- the tests' own sizes, not Kit's: only the comparison matters
	local m = mine({ [M.State] = LineState.Waiting, [M.Place] = "YOU ARE 3RD" })
	local kept = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Strip)
	local filled = rowOf(MixLineView.model(DECKS, m, NOW, true), RowId.Strip)
	expect(kept ~= nil and filled ~= nil, "both strips drawn")
	local keptLook = MixLineView.rowLook(kept :: MixLineView.Row, sizes)
	local filledLook = MixLineView.rowLook(filled :: MixLineView.Row, sizes)
	expect(
		not keptLook.plate and keptLook.transparency == 1,
		"the kept strip must have no fill (BackgroundTransparency 1)"
	)
	expect(not keptLook.stroke, "the kept strip must have no stroke")
	expect(keptLook.height == filledLook.height, "the kept strip must be as tall as a filled strip")
	expect(
		filledLook.plate and filledLook.stroke and filledLook.transparency == nil,
		"a filled strip keeps its glass plate"
	)
	for _, part in (kept :: MixLineView.Row).parts do
		expect(part.text == "", "the kept strip must draw no words")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
