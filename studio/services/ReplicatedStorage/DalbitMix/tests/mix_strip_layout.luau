--!strict
-- Offline test of the wave strip's geometry and lane state (DalbitMix/MixStripLayout.luau, MixStripConfig.luau,
-- MixStripState.luau). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_layout.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Expectations are the boards' (WaveStrip.dc.html:
-- the 102 and 70 px slots, the Metrics frame's lane and cell widths, which the boards draw inside the panel's 2 px edge).
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixStripConfig = require("../MixStripConfig")
local MixStripLayout = require("../MixStripLayout")
local MixStripState = require("../MixStripState")

local Deck = MixNames.Deck
local Profile = MixStripConfig.Profile
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-9)
end

test("slot: the strip is 102 px on the full panel and 70 px on the tabs, whatever its width", function()
	expect(MixStripLayout.height(Profile.Desktop) == 102, "the desktop slot is not 102 px")
	expect(MixStripLayout.height(Profile.Phone) == 70, "the phone slot is not 70 px")
	local layout = MixStripLayout.build(Profile.Desktop, 1120)
	expect(layout.height == 102, "build's height is not the slot's")
end)

test("columns: tag, lane, gutter in one row; lane A over lane B over the phase row, 3 px apart", function()
	for _, profile in { Profile.Desktop, Profile.Phone } do
		local l = MixStripLayout.build(profile, 730)
		local a, b = l.lane[Deck.A], l.lane[Deck.B]
		expect(a.h == profile.Lane and b.h == profile.Lane, "a lane is not the profile's height")
		expect(b.y - (a.y + a.h) == MixStripConfig.Seam, "the lanes are not one seam apart")
		expect(l.cells.y - (b.y + b.h) == MixStripConfig.Seam, "the phase row is not one seam under lane B")
		expect(l.cells.y + l.cells.h == l.height, "the phase row does not end the slot")
		expect(l.tag[Deck.A].w == profile.Tag and l.tag[Deck.A].h == profile.Tag, "the tag is not a square")
		expect(a.x == profile.Tag + MixStripConfig.Columns.Gap, "the lane does not start after the tag and a gap")
		local gutterX = a.x + a.w + MixStripConfig.Columns.Gap
		expect(l.hint[Deck.A].x == gutterX and l.hint[Deck.B].x == gutterX, "the hints do not share a left edge")
		expect(l.count[Deck.A].x == l.count[Deck.B].x, "the counts do not share a left edge")
		expect(
			l.count[Deck.A].x + l.count[Deck.A].w <= gutterX + MixStripConfig.Columns.Gutter,
			"the count leaves the gutter"
		)
		expect(l.readout.x == gutterX and l.readout.w == MixStripConfig.Columns.Gutter, "the readout is not the gutter")
		expect(l.readout.x + l.readout.w == 730, "the gutter does not end at the strip's right edge")
	end
end)

test(
	"hint and count: the count's box is 28 x 20 and 4 px after the 76 px TO PHRASE box, 108 of the 112 px gutter",
	function()
		local l = MixStripLayout.build(Profile.Desktop, 1120)
		local h, c = l.hint[Deck.A], l.count[Deck.A]
		expect(h.w == 76 and c.w == 28 and c.h == 20, "the hint or count box is not the board's")
		expect(c.x - (h.x + h.w) == 4 and c.x + c.w - h.x == 108, "the count is not 4 px after the hint, 108 px in all")
	end
)

test("meter: 21 cells across the lane less the 24 px A and B zones, 3 px apart, the board's cell widths", function()
	local l = MixStripLayout.build(Profile.Desktop, 1120)
	local laneW = l.lane[Deck.A].w
	expect(near(l.cells.w, laneW - 2 * MixStripConfig.Phase.Zone), "the cells are not the lane between the zones")
	expect(near(l.cell * 21 + 20 * MixStripConfig.Seam, l.cells.w), "21 cells and their gaps do not fill the area")
	-- the Metrics frame: lane 956 inside its 2 px ring (960 outer) and cell 40.6 at 1280 x 720, in a strip 1116 wide inside
	-- the panel's 2 px edge; ours is 1120 wide with no edge, so its lane is 4 px wider
	expect(near(laneW, 960 + 4) and near(l.cell, 40.6, 0.3), "lane " .. laneW .. " cell " .. l.cell)
	local rows = MixStripLayout.build(Profile.Phone, 730)
	expect(
		near(rows.lane[Deck.A].w, 574 + 4) and near(rows.cell, 22.2, 0.8),
		"the phone's lane or cell is not the board's"
	)
end)

test("zones: the A letter at the meter's left end, the B letter at its right, level with the cells", function()
	local l = MixStripLayout.build(Profile.Phone, 730)
	local za, zb = l.zone[Deck.A], l.zone[Deck.B]
	expect(za.x == l.lane[Deck.A].x and za.y == l.cells.y and za.h == l.cells.h, "zone A is not the meter's left end")
	expect(zb.x + zb.w == l.lane[Deck.A].x + l.lane[Deck.A].w, "zone B is not the meter's right end")
	expect(za.x + za.w == l.cells.x and l.cells.x + l.cells.w == zb.x, "the zones and the cells are not one row")
end)

test("lane state: empty, paused and playing lanes wear the board's rings; a loop adds the region", function()
	local Ring = MixStripState.Ring
	local function lane(loaded: boolean, audible: boolean, onAir: boolean, looping: boolean)
		return MixStripState.lane({ loaded = loaded, audible = audible, onAir = onAir, looping = looping })
	end
	expect(lane(false, false, false, false).empty and lane(false, false, false, false).ring == Ring.Empty, "empty lane")
	expect(lane(true, true, true, false).ring == Ring.Air and not lane(true, true, true, false).paused, "on air lane")
	expect(lane(true, true, false, false).ring == Ring.Mix, "a lane in the mix is not at the resting ring")
	expect(lane(true, false, false, false).paused and lane(true, false, false, false).ring == Ring.Mix, "paused lane")
	expect(lane(true, true, true, true).looping, "a looping lane is not looping")
end)

local function grid(): MixBeat.Grid
	local beats: { number } = {}
	for i = 1, 200 do
		beats[i] = (i - 1) * 0.5
	end
	return { beats = beats, firstBeat = 1, phrases = { 1 } }
end

test(
	"count: 32 at the phrase line and down each beat to 1, ringed from 4, '--' without a grid, frozen when not playing",
	function()
		local g = grid()
		local unit = MixConfig.Judge.Phrase.Units[1]
		expect(MixStripState.count(g, g.beats[1], true).text == tostring(unit), "the count is not the unit at the line")
		expect(
			MixStripState.count(g, g.beats[2] + 0.01, true).text == tostring(unit - 1),
			"the count does not step each beat"
		)
		local late = MixStripState.count(g, g.beats[unit] + 0.01, true)
		expect(late.text == "1" and late.ringed, "the last beat is not 1 in a ring")
		local ring = MixStripState.count(g, g.beats[unit - 3] + 0.01, true)
		expect(ring.text == "4" and ring.ringed, "4 beats out is not ringed")
		expect(not MixStripState.count(g, g.beats[unit - 4] + 0.01, true).ringed, "5 beats out is ringed")
		expect(MixStripState.count(nil, 0, true).text == "--", "no grid does not read --")
		expect(
			MixStripState.count(g, 3, false).frozen and not MixStripState.count(g, 3, true).frozen,
			"frozen follows playing"
		)
	end
)

if #failed > 0 then
	error(`{#failed} failed: {table.concat(failed, "; ")}`)
end
print(`{passed} passed`)
