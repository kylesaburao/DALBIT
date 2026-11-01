--!strict
-- Offline tests for the words and sizes of a diner's place displays (ReplicatedStorage/DalbitFood/PlaceWords.luau;
-- brief 22 items 28, 29 and 38; brief 36 panel 12). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/placewords.luau
-- The formats and sizes are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. It prints one
-- line per test and ends with the totals; it exits with an error when a test fails.
local PlaceWords = require("../PlaceWords")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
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

local P = {
	LabelFormat = "%s/S%d",
	SeatOnlyFormat = "S%d",
	NoteTableFormat = "AT %s S%d",
	SwitchFormat = "AT S%d",
	KeepTableFormat = "KEEP %s S%d",
	KeepFormat = "KEEP S%d",
	AskFormat = "TO S%d?",
	AskTableFormat = "TO %s S%d?",
	JoinFormat = "JOIN %s S%d?",
	JoinSeatFormat = "JOIN S%d?",
	SwitchText = "SW",
	JoinText = "JN",
	AskHeight = 24,
	CardMinWidth = 200,
}
local D = { PanelPadding = 20, RowGap = 8, Unit = 4, ChipPaddingX = 12, SectionGap = 16, ChipHeight = 36 }
-- every character 10 px wide, a question's 12
local function measure(text: string, which: PlaceWords.Text): number
	return #text * (if which == PlaceWords.TEXT.Ask then 12 else 10)
end

test("label: TABLE 12 | SEAT 3, the seat alone with no name, nothing with no seat", function()
	eq(PlaceWords.label(P, "T12", 3), "T12/S3", "named")
	eq(PlaceWords.label(P, "", 3), "S3", "no name")
	eq(PlaceWords.label(P, nil, 3), "S3", "nil name")
	eq(PlaceWords.label(P, "T12", nil), nil, "no seat")
end)

test("note and keep: with and without the table's name", function()
	eq(PlaceWords.note(P, "T12", 3), "AT T12 S3", "note named")
	eq(PlaceWords.note(P, "", 3), "AT S3", "note no name")
	eq(PlaceWords.note(P, "T12", "3"), nil, "a seat that is no number")
	eq(PlaceWords.keep(P, "T12", 3), "KEEP T12 S3", "keep named")
	eq(PlaceWords.keep(P, "", 3), "KEEP S3", "keep no name")
end)

test("seatCard: SWITCH TO SEAT 5? with SWITCH and KEEP SEAT 3", function()
	local c = PlaceWords.seatCard(P, 5, 3)
	eq(c.ask, "TO S5?", "ask")
	eq(c.yes, "SW", "yes")
	eq(c.keep, "KEEP S3", "keep")
	eq(c.join, false, "not a join")
end)

test("offerCard: JOIN where others sit, SWITCH at an empty table, with and without a name", function()
	local j = PlaceWords.offerCard(P, { name = "T14", seat = 2, join = true }, "KEEP T12 S3")
	eq(j.ask, "JOIN T14 S2?", "join ask")
	eq(j.yes, "JN", "join yes")
	eq(j.keep, "KEEP T12 S3", "keep words")
	eq(j.join, true, "a join")
	eq(PlaceWords.offerCard(P, { name = "", seat = 2, join = true }, "K").ask, "JOIN S2?", "join no name")
	local s = PlaceWords.offerCard(P, { name = "T14", seat = 2, join = false }, "K")
	eq(s.ask, "TO T14 S2?", "switch ask")
	eq(s.yes, "SW", "switch yes")
	eq(PlaceWords.offerCard(P, { name = nil, seat = 2, join = false }, "K").ask, "TO S2?", "switch no name")
end)

test("cardSize: the least width, equal halves RowGap apart, the rows' height", function()
	local z = PlaceWords.cardSize({ ask = "A", yes = "Y", keep = "K", join = false }, measure, P, D)
	eq(z.inner, 160, "least width less the padding")
	eq(z.w, 200, "the card")
	eq(z.buttonW, (160 - 8) / 2, "equal halves")
	eq(z.h, 20 + 24 + 16 + 36 + 20, "padding, question, gap, choices, padding")
	eq(z.askH, 24, "question row")
end)

test("cardSize: a long choice widens both halves; a long question widens the card, on the grid", function()
	-- the keep: 11 characters, 110 + 24 = 134 -> 136 on the grid; two and a gap: 280
	local k = PlaceWords.cardSize({ ask = "A", yes = "Y", keep = "KEEP T12 S3", join = false }, measure, P, D)
	eq(k.inner, 280, "two of the wider choice")
	eq(k.buttonW, 136, "each half")
	-- a question of 25 characters: 300 px, on the grid already
	local q = PlaceWords.cardSize({ ask = string.rep("Q", 25), yes = "Y", keep = "K", join = false }, measure, P, D)
	eq(q.inner, 300, "the question")
	eq(q.buttonW, 146, "the halves share it")
	local odd =
		PlaceWords.cardSize({ ask = string.rep("Q", 26) .. "?", yes = "Y", keep = "K", join = false }, measure, P, D)
	eq(odd.inner % D.Unit, 0, "on the grid")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
