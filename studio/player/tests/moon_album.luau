--!strict
-- Offline tests for the MOON panel's ALBUM cards and HOLD as data (brief 36 panel 08): the pure module
-- studio/player/client/MoonAlbumFace.luau on MoonRules' album (studio/player/client/MoonRules.luau). The tests use
-- their own words (W, Kit.MoonPanel's shape). Run from the repo root:
--     luau studio/player/tests/moon_album.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local MoonAlbumFace = require("../client/MoonAlbumFace")
local MoonRules = require("../client/MoonRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tests' own words
local W = {
	Missing = "?",
	Collected = "GOT",
	DateFormat = "!%Y-%m-%d",
	SetFormat = "%d/%d",
	HeldCard = "Card",
	AlbumStars = "STARS",
	Flip = "TURN",
	Hold = "KEEP",
}
local PANEL = { PanelPadding = 20, PaneWidth = 356, ColumnGap = 16 }
local CAP = { WIDE = 2, COMPACT = 1 }
local KIND, ROLE, STATE = MoonAlbumFace.Kind, MoonAlbumFace.Role, HudNames.State

local stars = MoonRules.stars({
	{ id = "seoah", name = "HAN SEOAH" },
	{ id = "ira", name = "IRA", group = "UNBROKEN" },
	{ id = "suzu", name = "SUZU", group = "UNBROKEN" },
})
local view = assert(MoonRules.state({ album = { { star = "seoah", at = 0 }, { star = "ira", at = 86400 } } }))
local function album(held: string?): { MoonRules.AlbumSection }
	return MoonRules.album(stars, view, held, W)
end
local function find(sections: { MoonRules.AlbumSection }, id: string): MoonRules.Card
	for _, s in sections do
		for _, c in s.cards do
			if c.id == id then
				return c
			end
		end
	end
	error("no card " .. id)
end

test("names: every name is its own key", function()
	for _, names in { KIND :: { [string]: string }, ROLE :: { [string]: string } } do
		for k, v in names do
			eq(v, k, "name " .. k)
		end
	end
end)

test("face: a missing card is Unavailable round the large Missing glyph, no glass, no marks", function()
	local f = MoonAlbumFace.face(find(album(nil), "suzu"), false, W)
	eq(f.kind, KIND.Missing, "kind")
	eq(f.state, STATE.Unavailable, "Unavailable")
	eq(f.glass, false, "no glass")
	eq(f.star, false, "no star")
	eq(f.crescent, false, "no crescent")
	eq(#f.lines, 1, "one line")
	eq(f.lines[1].words, W.Missing, "the glyph")
	eq(f.lines[1].role, ROLE.Disabled, "dim")
	eq(f.lines[1].large, true, "large")
	eq(MoonAlbumFace.face(find(album(nil), "suzu"), true, W).kind, KIND.Missing, "a missing card never flips")
end)

test("face: a collected card face up has the star, its name over its group, Rest", function()
	local f = MoonAlbumFace.face(find(album(nil), "ira"), false, W)
	eq(f.kind, KIND.Front, "kind")
	eq(f.state, STATE.Rest, "Rest")
	eq(f.glass, true, "glass")
	eq(f.star, true, "the star mark")
	eq(f.crescent, false, "no crescent")
	eq(#f.lines, 2, "name and group")
	eq(f.lines[1].words, "IRA", "name")
	eq(f.lines[1].role, ROLE.Primary, "name Primary")
	eq(f.lines[2].words, "UNBROKEN", "group")
	eq(f.lines[2].role, ROLE.Secondary, "group Secondary")
	eq(f.lines[2].large, false, "not large")
	eq(#MoonAlbumFace.face(find(album(nil), "seoah"), false, W).lines, 1, "a solo star: its name alone")
end)

test("face: a flipped card shows its back, the full ring and the crescent over COLLECTED and its day", function()
	local f = MoonAlbumFace.face(find(album(nil), "ira"), true, W)
	eq(f.kind, KIND.Back, "kind")
	eq(f.state, STATE.Lit, "Lit: the full ring")
	eq(f.glass, true, "glass")
	eq(f.star, false, "no star on the back")
	eq(f.crescent, true, "the crescent")
	eq(f.lines[1].words, W.Collected, "COLLECTED")
	eq(f.lines[1].role, ROLE.Primary, "COLLECTED Primary")
	eq(f.lines[2].words, "1970-01-02", "its day")
	eq(f.lines[2].role, ROLE.Secondary, "its day Secondary")
end)

test("picked and hold: Unavailable with nothing tapped, Rest when tapped, Lit while in hand", function()
	eq(MoonAlbumFace.picked(album(nil), nil), nil, "nothing tapped")
	eq(MoonAlbumFace.picked(album(nil), "suzu"), nil, "a missing card is never the tapped one")
	eq(MoonAlbumFace.picked(album(nil), "gone"), nil, "a card off the roster")
	eq(MoonAlbumFace.hold(nil), STATE.Unavailable, "HOLD dimmed with none")
	local picked = MoonAlbumFace.picked(album(nil), "ira")
	eq(picked and picked.id, "ira", "IRA tapped")
	eq(MoonAlbumFace.hold(picked), STATE.Rest, "HOLD at rest")
	eq(MoonAlbumFace.hold(MoonAlbumFace.picked(album("ira"), "ira")), STATE.Lit, "HOLD lit while IRA is in hand")
	eq(MoonAlbumFace.hold(MoonAlbumFace.picked(album("seoah"), "ira")), STATE.Rest, "another card in hand")
end)

test(
	"living: a grid card is its front and still, the pane's is its side and live, none when missing or unknown",
	function()
		local ira = find(album(nil), "ira")
		local grid = MoonAlbumFace.gridLiving(ira, true)
		eq(grid and grid.back, false, "a grid card: the front")
		eq(grid and grid.live, false, "a grid card: still until hovered")
		local face = MoonAlbumFace.paneLiving(ira, false, true)
		eq(face and face.back, false, "the pane: the front face up")
		eq(face and face.live, true, "the pane's card moves")
		local back = MoonAlbumFace.paneLiving(ira, true, true)
		eq(back and back.back, true, "flipped: the back")
		eq(back and back.live, true, "the back moves too")
		local suzu = find(album(nil), "suzu")
		eq(MoonAlbumFace.gridLiving(suzu, true), nil, "a missing card: none in the grid")
		eq(MoonAlbumFace.paneLiving(suzu, false, true), nil, "a missing card: none in the pane")
		eq(MoonAlbumFace.gridLiving(ira, false), nil, "a star LivingCard doesn't know: none")
		eq(MoonAlbumFace.paneLiving(ira, false, false), nil, "unknown in the pane: none")
	end
)

test("live budget: the pane's card and the hovered one on a wide panel, the pane alone on a phone", function()
	local wide = MoonAlbumFace.live(CAP.WIDE, true, true)
	eq(wide.pane, true, "wide: the pane moves")
	eq(wide.hover, true, "wide: a hovered card moves with it")
	local compact = MoonAlbumFace.live(CAP.COMPACT, true, true)
	eq(compact.pane, true, "compact: the pane moves")
	eq(compact.hover, false, "compact: no second view moves")
	local alone = MoonAlbumFace.live(CAP.COMPACT, false, true)
	eq(alone.hover, true, "compact with no pane: the hovered card has the budget")
	local none = MoonAlbumFace.live(CAP.WIDE, false, false)
	eq(none.pane or none.hover, false, "nothing asked: nothing moves")
end)

test("role: a group member's role from the star table, nothing for a solo star or an unknown id", function()
	local roles: { [string]: MoonAlbumFace.StarInfo } = { ira = { role = "LEAD VOCAL" }, seoah = {} }
	eq(MoonAlbumFace.role("ira", roles), "LEAD VOCAL", "IRA's role")
	eq(MoonAlbumFace.role("seoah", roles), nil, "a solo star has none")
	eq(MoonAlbumFace.role("gone", roles), nil, "an unknown star")
end)

test("shown: the selected collected card, else the first collected one, else none", function()
	local sections = album(nil)
	eq((MoonAlbumFace.shown(sections, "ira") :: MoonRules.Card).id, "ira", "the selected card")
	eq((MoonAlbumFace.shown(sections, nil) :: MoonRules.Card).id, "seoah", "the first collected card")
	eq((MoonAlbumFace.shown(sections, "suzu") :: MoonRules.Card).id, "seoah", "a missing card isn't shown")
	local empty = MoonRules.album(stars, assert(MoonRules.state({ album = {} })), nil, W)
	eq(MoonAlbumFace.shown(empty, nil), nil, "no card collected")
end)

test("headings: the solo stars under STARS and each group under its name, with their counts", function()
	local headings = MoonAlbumFace.headings(album(nil), W)
	eq(#headings, 2, "two sections")
	eq(headings[1].words, "STARS", "the solo section")
	eq(headings[1].set, "1/1", "one solo star, collected")
	eq(headings[2].words, "UNBROKEN", "the group")
	eq(headings[2].set, "1/2", "IRA of two")
end)

test("lanes: the grid takes what the panel leaves beside the pane", function()
	local lanes = MoonAlbumFace.lanes(1168, PANEL)
	eq(lanes.pane, 356, "the pane's width")
	eq(lanes.grid, 1168 - 2 * 20 - 356 - 16, "the grid's width")
end)

test("pane: the card's words, its group and role, its day, and HOLD lit while in hand", function()
	local ira = find(album(nil), "ira")
	local p = MoonAlbumFace.pane(ira, "LEAD VOCAL", W)
	eq(p.name, "IRA", "name")
	eq(p.tag, "UNBROKEN", "group")
	eq(p.role, "LEAD VOCAL", "role")
	eq(p.collected, "GOT", "COLLECTED")
	eq(p.date, "1970-01-02", "its day")
	eq(p.flip, "TURN", "FLIP")
	eq(p.hold, "KEEP", "HOLD")
	eq(p.holdState, STATE.Rest, "HOLD at rest")
	local solo = MoonAlbumFace.pane(find(album("seoah"), "seoah"), nil, W)
	eq(solo.tag, nil, "a solo star: no group")
	eq(solo.role, nil, "a solo star: no role")
	eq(solo.holdState, STATE.Lit, "HOLD lit while in hand")
end)

test("kept and dropped: the collected known stars stay cached, the rest go", function()
	local kept = MoonAlbumFace.kept(album(nil), { seoah = true, suzu = true })
	eq(kept.seoah, true, "a collected known star is kept")
	eq(kept.ira, nil, "a star LivingCard doesn't know is not")
	eq(kept.suzu, nil, "a missing card is not")
	local dropped = MoonAlbumFace.dropped({ seoah = 1, ira = 2, gone = 3 }, kept)
	eq(#dropped, 2, "two dropped")
	eq(dropped[1], "gone", "a card off the roster")
	eq(dropped[2], "ira", "a card no longer kept")
	eq(#MoonAlbumFace.dropped({}, kept), 0, "nothing cached")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
