-- Offline tests for photo mode's extras (brief 61 item 33): the pure rules
-- studio/player/client/PhotoExtrasRules.luau (which looks and frames, the pass gate, chip states, a tap on the lit
-- chip, the price, a filter's effect values, the frames' rectangles, the stamp's corner) at Kit.PhotoMode's values as
-- published, the top plate's height with the extras' rows, and the names PhotoExtras reads. Plan.luau and Kit.luau are
-- passed in as source text and loaded in a shim environment (as photo.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/photo_extras.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PhotoExtrasRules = require("../client/PhotoExtrasRules")
local PhotoRules = require("../client/PhotoRules")
local PhotoNames = require("../client/PhotoNames")
local HudNames = require("../client/HudNames")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = getfenv() })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local M = Kit.PhotoMode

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local ASPECT = 2 -- a wide screen: any aspect that is not 1, so a share of the height and of the width differ

local function orders(entries)
	local out = {}
	for id, e in entries do
		out[id] = e.Order
	end
	return out
end

-- Catches a row that lost a chip or a look that is not in the spec's six.
test("the FILTER row has the six looks in the spec's order, each with words and a distinct look", function()
	local ids = PhotoExtrasRules.ordered(orders(M.Filters))
	local words = {}
	for _, id in ids do
		table.insert(words, M.Filters[id].Chip)
	end
	truthy(
		table.concat(words, "|") == "FILM|NOIR|NEON NIGHT|WARM HANJI|CITY CYAN|SOFT GLOW",
		"looks: " .. table.concat(words, "|")
	)
end)

-- Catches a frame dropped or reordered, and two frames sharing a place.
test("the FRAME row has the four frames, each a name PhotoExtrasRules draws", function()
	local ids = PhotoExtrasRules.ordered(orders(M.Frames))
	truthy(#ids == 4, "four frames")
	for _, id in ids do
		truthy(PhotoNames.Frame[id] == id, id .. " is a PhotoNames.Frame")
		truthy(M.Frames[id].Chip == string.upper(M.Frames[id].Chip), id .. " text is upper case")
		local parts = PhotoExtrasRules.frameParts(id, M, ASPECT)
		truthy(#parts > 0, id .. " draws rectangles")
	end
	truthy(M.Frames.Photocard.Order < M.Frames.Filmstrip.Order, "PHOTOCARD first")
end)

-- Catches an unstable order when two entries share one.
test("ordered breaks a tie by id", function()
	local ids = PhotoExtrasRules.ordered({ b = 1, a = 1, c = 0 })
	truthy(table.concat(ids, ",") == "c,a,b", "c, then a and b by id")
end)

-- Catches a gate that opens on a truthy non-boolean, or that locks staff out.
test("the pass or the staff attribute (exactly true) holds the extras", function()
	truthy(PhotoExtrasRules.holds(true, nil), "the pass")
	truthy(PhotoExtrasRules.holds(nil, true), "staff")
	truthy(not PhotoExtrasRules.holds(nil, nil), "neither")
	truthy(not PhotoExtrasRules.holds(false, false), "both false")
	truthy(not PhotoExtrasRules.holds(1, "yes"), "a non-boolean is no pass")
end)

-- Catches a locked chip that lights, and a held chip that does not show which look is in use.
test("a chip is Unavailable without the pass, else Lit only for the one in use", function()
	local S = HudNames.State
	truthy(PhotoExtrasRules.chipState(false, true) == S.Unavailable, "locked, even when chosen")
	truthy(PhotoExtrasRules.chipState(false, false) == S.Unavailable, "locked")
	truthy(PhotoExtrasRules.chipState(true, true) == S.Lit, "in use")
	truthy(PhotoExtrasRules.chipState(true, false) == S.Rest, "at rest")
end)

-- Catches a tap on the lit look that keeps it on (the spec's "none").
test("a tap on the lit one turns it off, a tap on another switches", function()
	truthy(PhotoExtrasRules.pick(nil, "Noir") == "Noir", "from none")
	truthy(PhotoExtrasRules.pick("Noir", "Noir") == nil, "the lit one off")
	truthy(PhotoExtrasRules.pick("Noir", "Film") == "Film", "another look")
end)

-- Catches a price shown when the store has none, and a wrong format.
test("the price shows only when the store has one", function()
	truthy(PhotoExtrasRules.priceText(M.PriceFormat, nil) == nil, "no price")
	truthy(PhotoExtrasRules.priceText(M.PriceFormat, "149") == nil, "a string is no price")
	truthy(PhotoExtrasRules.priceText(M.PriceFormat, 149) == "R$ 149", "R$ 149")
end)

-- Catches a look with no change, a missing neutral tint, and a bloom made from part of its values.
test("a filter's effect: its own values, a neutral tint when it has none, bloom only when complete", function()
	local neutral = { R = 1, G = 1, B = 1 }
	for id, look in M.Filters do
		local fx = PhotoExtrasRules.effects(look, neutral)
		truthy(
			fx.correction.Saturation ~= 0 or fx.correction.Contrast ~= 0 or fx.correction.Brightness ~= 0,
			id .. " changes the picture"
		)
		truthy(fx.correction.TintColor ~= nil, id .. " has a tint")
		truthy((fx.bloom ~= nil) == (look.BloomIntensity ~= nil), id .. " bloom follows its values")
	end
	truthy(PhotoExtrasRules.effects(M.Filters.Noir, neutral).correction.Saturation == -1, "NOIR is monochrome")
	local bare = PhotoExtrasRules.effects({ Order = 1 }, neutral)
	truthy(bare.correction.TintColor == neutral and bare.correction.Contrast == 0, "omitted values are no change")
	truthy(PhotoExtrasRules.effects({ Order = 1, BloomIntensity = 1 }, neutral).bloom == nil, "part of a bloom is none")
	truthy(M.Filters.NeonNight.BloomIntensity ~= nil and M.Filters.SoftGlow.BloomIntensity ~= nil, "two looks glow")
end)

-- Catches frames that are not the same thickness on every side (shares of the height turned into the width wrongly)
-- and a rectangle that leaves the screen.
test("a frame's border is as thick on every side and stays on the screen", function()
	local F = PhotoNames.Frame
	for _, id in { F.Instant, F.BlackBorder } do
		local parts = PhotoExtrasRules.frameParts(id, M, ASPECT)
		truthy(#parts == 4, id .. " is four sides")
		local left = parts[3]
		local top = parts[1]
		near(left.w * ASPECT, top.h, id .. " side as thick as the top (same px)")
	end
	for _, id in { F.Photocard, F.Filmstrip, F.Instant, F.BlackBorder } do
		for i, p in PhotoExtrasRules.frameParts(id, M, ASPECT) do
			truthy(p.x >= -1e-9 and p.y >= -1e-9, id .. " part " .. i .. " starts on screen")
			truthy(p.x + p.w <= 1 + 1e-9 and p.y + p.h <= 1 + 1e-9, id .. " part " .. i .. " ends on screen")
		end
	end
	local instant = PhotoExtrasRules.frameParts(F.Instant, M, ASPECT)
	truthy(instant[2].h > instant[1].h, "an instant print's bottom is the deeper border")
	local strip = PhotoExtrasRules.frameParts(F.Filmstrip, M, ASPECT)
	truthy(#strip == 2 + 2 * M.FrameHoles, "two strips and a hole each side of every frame")
end)

-- Catches the stamp landing on a border (unreadable on an instant print's paper) or off the corner.
test("the stamp stays inside each frame's border", function()
	local F = PhotoNames.Frame
	local x, y = PhotoExtrasRules.cornerInset(nil, M, ASPECT)
	truthy(x == 0 and y == 0, "no frame: the corner itself")
	x, y = PhotoExtrasRules.cornerInset(F.Instant, M, ASPECT)
	near(y, M.FrameInstantBottom, "INSTANT: above the deep border")
	near(x * ASPECT, M.FrameInstantSide, "INSTANT: inside the side border")
	x, y = PhotoExtrasRules.cornerInset(F.Filmstrip, M, ASPECT)
	truthy(x == 0 and y == M.FrameStrip, "FILMSTRIP: above the strip")
end)

-- Catches the extras' rows left out of the plate's height, which would clip them or leave a gap.
test("the top plate grows by one controls row and a gap for each extras row", function()
	local D = Kit.Display
	local sizes = {
		pad = M.SectionGap,
		controls = M.KeyHeight,
		gap = M.SectionGap,
		rule = D.Hairline,
		lineGap = M.RowGap,
		keyCap = M.KeyCapSize,
		label = M.LabelHeight,
		extraRows = 0,
	}
	local lines = PhotoRules.hints(M.KeysHint, {
		line = M.HintLine,
		unit = M.HintUnit,
		open = M.KeyOpen,
		close = M.KeyClose,
	})
	local base, bare = PhotoRules.topHeight(lines, sizes), PhotoRules.topHeight(nil, sizes)
	sizes.extraRows = 2
	near(PhotoRules.topHeight(lines, sizes), base + 2 * (M.KeyHeight + M.SectionGap), "with the hint")
	near(PhotoRules.topHeight(nil, sizes), bare + 2 * (M.KeyHeight + M.SectionGap), "without the hint (touch)")
end)

-- Catches a name the client reads that Kit does not publish, or two names for one thing.
test("the names PhotoExtras reads are published: Attr keys in Kit, Look fields in each filter", function()
	for name in PhotoNames.Attr do
		truthy(M[name] ~= nil, "Kit.PhotoMode has no " .. name)
	end
	truthy(M.PassAttribute == "Pass_PhotoExtras", "the pass attribute the store sets")
	truthy(M.StaffAttribute == Kit.Atmosphere.Staff.attribute, "staff count as holders")
	for id, look in M.Filters do
		truthy(look.Chip ~= nil and look.Order ~= nil, id .. " has text and order")
		for field in look do
			truthy(PhotoNames.Look[field] == field, id .. "." .. field .. " is a PhotoNames.Look field")
		end
	end
	for id, entry in M.Frames do
		for field in entry do
			truthy(PhotoNames.Look[field] == field, id .. "." .. field .. " is a PhotoNames.Look field")
		end
	end
end)

-- Catches a middle dot, or a lower-case chip, in the extras' text.
test("the extras' words are upper case with no middle dot", function()
	local words = { M.PassText, M.FilterText, M.FrameText, M.StampText }
	for _, e in M.Filters do
		table.insert(words, e.Chip)
	end
	for _, e in M.Frames do
		table.insert(words, e.Chip)
	end
	for _, w in words do
		truthy(w == string.upper(w), w .. " is upper case")
		truthy(not string.find(w, "\u{00B7}", 1, true), w .. " has a middle dot")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
