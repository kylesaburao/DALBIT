--!strict
-- Offline test of the wave strip's arrow (DalbitMix/MixStripArrow.luau). Each test names the failure it catches. Run from the
-- repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_arrow.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixStripArrow = require("../MixStripArrow")
local MixStripConfig = require("../MixStripConfig")

local EPS = 1e-9
local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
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

test("the bands tile the base's height, one per base px", function()
	local bands = MixStripArrow.bands(true)
	expect(#bands == MixStripConfig.Chip.ArrowBase, "a band per base px")
	local edge = 0
	for _, band in bands do
		expect(math.abs(band.y - edge) < EPS, "a band starts where the last ended")
		edge = band.y + band.h
	end
	expect(math.abs(edge - 1) < EPS, "the bands end at the box's foot")
end)

test("the bands fill half the box, like a triangle", function()
	for _, left in { true, false } do
		local area = 0
		for _, band in MixStripArrow.bands(left) do
			area += band.w * band.h
		end
		expect(math.abs(area - 0.5) < EPS, `area {area}`)
	end
end)

test("the base is on the right for a left-pointing arrow, on the left for a right-pointing one", function()
	for _, band in MixStripArrow.bands(true) do
		expect(math.abs(band.x + band.w - 1) < EPS, "left-pointing: base on the right edge")
	end
	for _, band in MixStripArrow.bands(false) do
		expect(band.x == 0, "right-pointing: base on the left edge")
	end
end)

test("the widest band is at the middle, the narrowest at the ends", function()
	local bands = MixStripArrow.bands(false)
	local mid = #bands // 2
	expect(bands[mid].w > bands[1].w and bands[mid + 1].w > bands[#bands].w, "wide in the middle")
	expect(math.abs(bands[1].w - bands[#bands].w) < EPS, "symmetric")
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
