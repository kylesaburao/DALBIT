--!strict
-- Offline tests for the MOON panel's ALBUM cards and HOLD as data (brief 36 panel 08): the pure module
-- studio/player/client/MoonAlbumFace.luau on MoonRules' album (studio/player/client/MoonRules.luau). The tests use
-- their own words (W, Kit.MoonPanel's shape). Run from the repo root:
--     luau studio/player/tests/moon_album.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MoonAlbumFace = require("../client/MoonAlbumFace")
local MoonRules = require("../client/MoonRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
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
local W = { Missing = "?", Collected = "GOT", DateFormat = "!%Y-%m-%d", SetFormat = "%d/%d", HeldCard = "Card" }
local KIND, HOLD, ROLE, RING = MoonAlbumFace.Kind, MoonAlbumFace.Hold, MoonAlbumFace.Role, MoonAlbumFace.Ring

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

test("names: every name is its own key, and the roles are HudText's", function()
	for _, names in { KIND, HOLD, ROLE, RING } do
		for k, v in names do
			eq(v, k, "name " .. k)
		end
	end
end)

test("face: a missing card is its faint ring round the large Missing glyph, no glass, no marks", function()
	local f = MoonAlbumFace.face(find(album(nil), "suzu"), false, W)
	eq(f.kind, KIND.Missing, "kind")
	eq(f.ring, RING.Disabled, "the faint ring")
	eq(f.glass, false, "no glass")
	eq(f.star, false, "no star")
	eq(f.crescent, false, "no crescent")
	eq(#f.lines, 1, "one line")
	eq(f.lines[1].words, W.Missing, "the glyph")
	eq(f.lines[1].role, ROLE.Disabled, "dim")
	eq(f.lines[1].large, true, "large")
	eq(MoonAlbumFace.face(find(album(nil), "suzu"), true, W).kind, KIND.Missing, "a missing card never flips")
end)

test("face: a collected card face up has the star, its name over its group, the resting ring", function()
	local f = MoonAlbumFace.face(find(album(nil), "ira"), false, W)
	eq(f.kind, KIND.Front, "kind")
	eq(f.ring, RING.Rest, "resting ring")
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
	eq(f.ring, RING.Lit, "the full ring")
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
	eq(MoonAlbumFace.hold(nil), HOLD.Unavailable, "HOLD dimmed with none")
	local picked = MoonAlbumFace.picked(album(nil), "ira")
	eq(picked and picked.id, "ira", "IRA tapped")
	eq(MoonAlbumFace.hold(picked), HOLD.Rest, "HOLD at rest")
	eq(MoonAlbumFace.hold(MoonAlbumFace.picked(album("ira"), "ira")), HOLD.Lit, "HOLD lit while IRA is in hand")
	eq(MoonAlbumFace.hold(MoonAlbumFace.picked(album("seoah"), "ira")), HOLD.Rest, "another card in hand")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
