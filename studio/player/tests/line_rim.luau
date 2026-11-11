--!strict
-- Offline tests for THE LINE's guide rims as numbers (studio/player/client/LineRim.luau): a part's world half extents,
-- the box round a dish's parts, where its rim lies, the closing circle over a ring's period and the green annulus read
-- from LineConfig.Rings. Run from the repo root:
--     luau studio/player/tests/line_rim.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LineRim = require("../client/LineRim")
local LineConfig = require("../../services/ReplicatedStorage/DalbitLine/LineConfig")
local LineNames = require("../../services/ReplicatedStorage/DalbitLine/LineNames")

local passed = 0
local failed: { string } = {}
local EPS = 1e-9

local function test(name: string, fn: () -> ...unknown)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < EPS, what .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end

local START = LineRim.Spread.Start

test("halfExtent: level parts keep their half size, a quarter turn swaps the level spans", function()
	local size = { 2, 4, 6 }
	local h = LineRim.halfExtent({ 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, -1 }, size)
	near(h[1], 1, "x")
	near(h[2], 2, "y")
	near(h[3], 3, "z")
	local t = LineRim.halfExtent({ 0, 0, 1 }, { 0, 1, 0 }, { 1, 0, 0 }, size)
	near(t[1], 3, "turned x")
	near(t[3], 1, "turned z")
end)

test("bounds and rim: the box round the parts, its top and its wider level span", function()
	assert(LineRim.bounds({}) == nil, "no parts, no bounds")
	local b = LineRim.bounds({
		{ centre = { 0, 0, 0 }, half = { 1, 1, 1 } },
		{ centre = { 2, 1, 0 }, half = { 1, 1, 1 } },
	})
	assert(b ~= nil, "bounds")
	local r = LineRim.rim(b)
	near(r.x, 1, "centre x")
	near(r.z, 0, "centre z")
	near(r.top, 2, "top")
	near(r.side, 4, "side: the wider span")
end)

test("closing: the canvas's edge at the period's start, the rim at its end, shrinking all the way", function()
	near(LineRim.closing(0, START), 1, "start")
	near(LineRim.closing(1, START), 1 / START, "end")
	near(LineRim.closing(-1, START), 1, "clamped below")
	near(LineRim.closing(2, START), 1 / START, "clamped above")
	local last = math.huge
	for i = 0, 10 do
		local share = LineRim.closing(i / 10, START)
		assert(share < last, "shrinks at " .. i)
		last = share
	end
end)

test("annulus: each ring step's green share lies between the canvas's edge and the rim", function()
	for _, step in { LineNames.Step.Plate, LineNames.Step.Assemble, LineNames.Step.Scoop } do
		local band = LineConfig.Rings[step]
		local outer, inner = LineRim.annulus(band.greenFrom, band.greenTo, START)
		assert(outer > inner, step .. ": outer is wider")
		assert(outer <= 1 and inner >= 1 / START - EPS, step .. ": inside the canvas, outside the rim")
		near(inner, LineRim.closing(band.greenTo, START), step .. ": inner at greenTo")
	end
end)

test("px: whole pixels, rounded", function()
	assert(LineRim.px(0.5, 101) == 51, "rounds half up")
	assert(LineRim.px(0.25, 100) == 25, "exact")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("line_rim: " .. table.concat(failed, ", "))
end
