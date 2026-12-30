--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_relief.luau kit
-- Check installed fields, deck joints and plant outlets before CSG.
local kitSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local apron = Mock.kit(kitSrc).DataCentre.LocalApron
local Tables = require("../Build/DataCentreKitTables")
local Deck = require("../Build/DataCentreDeckLayout")
local K = require("../Build/DataCentreKitRelief")
local L = require("../Build/DataCentreLayout")
local Network = require("../Build/DataCentreNetworkLayout")
local EPS = 1e-8

local function check(view: string, site: Tables.Site, u: number, v: number): { K.Panel }
	local w, d = site.fieldWidth, site.fieldDepth
	local panels = K.panels(view, w, d, u, v, apron)
	for i, panel in panels do
		local function inside(b: K.Block)
			local a = math.rad(b.yaw)
			local c, s = math.abs(math.cos(a)), math.abs(math.sin(a))
			assert(2 * math.abs(b.x) + c * b.w + s * b.d <= w + EPS, view .. " width")
			assert(2 * math.abs(b.y) + s * b.w + c * b.d <= d + EPS, view .. " depth")
			assert(math.min(b.w, b.d, b.h) > 0 and b.z >= b.h / 2, view .. " stock")
		end
		for _, group in { panel.rows, panel.landmarks, panel.traces, panel.border } do
			assert(#group > 0, "missing group in " .. view)
			for _, block in group do
				inside(block)
			end
		end
		assert((panel.pin ~= nil) == (i == 1), "single location marker")
		if panel.pin ~= nil then
			inside(panel.pin)
		end
	end
	return panels
end

local ops = Tables.Command
local command = check(K.View.Command, ops, ops.u, ops.v)
assert(#command == 3 and #command[1].rows == #L.rows, "whole-site schedule")
assert(command[2].border[1].x < 0 and command[3].border[1].x > 0, "inset order")
local rack = command[1].rows[1]
local scale = rack.w / (L.rows[1][3] - L.rows[1][1])
assert(math.abs(rack.d - scale * (L.rows[1][4] - L.rows[1][2])) < EPS, "site aspect")
local locator = assert(command[1].pin, "missing command pin")
assert(math.abs(locator.x - scale * ops.u) < EPS and math.abs(locator.y - scale * ops.v) < EPS, "gallery locator")

local function covers(b: K.Block, u: number, v: number): boolean
	local a = math.rad(b.yaw)
	local x, y = u * scale - b.x, v * scale - b.y
	return math.abs(x * math.cos(a) + y * math.sin(a)) <= b.w / 2 + EPS
		and math.abs(y * math.cos(a) - x * math.sin(a)) <= b.d / 2 + EPS
end
local function lit(u: number, v: number): boolean
	for _, b in command[1].traces do
		if covers(b, u, v) then
			return true
		end
	end
	return false
end
local function continuous(r: Deck.Rect)
	local u, v = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	assert(
		lit(u, v) and lit(r[1], v) and lit(r[3], v) and lit(u, r[2]) and lit(u, r[4]),
		"unlit deck " .. table.concat(r, ",")
	)
end
for _, r in L.walkwayDecks do
	continuous(r)
end
continuous(apron)
continuous(L.bridges[2])
continuous(L.landing)
continuous(L.stairs)
local n = L.northLanding
local left, right = n[#n], n[#n - 1]
local core = command[1].landmarks[1]
for _, block in command[1].landmarks do
	if covers(block, 0, 0) then
		core = block
	end
end
assert(math.abs(math.tan(math.rad(core.yaw)) - (right[2] - left[2]) / (right[1] - left[1])) < EPS, "lobby sill angle")
for _, pt in { left, right, L.northRoute[1] } do
	assert(lit(pt[1], pt[2]) and covers(core, pt[1], pt[2]), "lobby sill misses core")
end
assert(core.h > command[1].traces[1].z + command[1].traces[1].h / 2, "diagonal not masked")
assert(lit((n[5][1] + n[6][1]) / 2, L.room[4]) and lit(0, L.room[4]), "north connection")
assert(not lit((n[2][1] + n[5][1]) / 2, L.room[4]), "hanger notch")

local outlets = 0
for _, outlet in Network.build().landings do
	if outlet.row ~= 0 or (outlet.id ~= Network.Service.Supply and outlet.id ~= Network.Service.B) then
		continue
	end
	outlets += 1
	local west = outlet.id == Network.Service.Supply
	local view = if west then K.View.West else K.View.East
	local site = if west then Tables.West else Tables.East
	local field = check(view, site, site.u, site.v)[1]
	local actual = assert(field.pin, "installed locator")
	local bounds = Deck.bounds(L.perimeter)
	local origin = (if west then bounds[1] else bounds[3]) / 2
	local ratio = field.rows[1].d / (L.rows[1][4] - L.rows[1][2])
	assert(
		math.abs(actual.x + site.v * ratio) < EPS and math.abs(actual.y - (site.u - origin) * ratio) < EPS,
		view .. " locator"
	)
	local p = check(view, site, outlet.at.u, outlet.at.v)[1]
	local pin = assert(p.pin, "missing sector pin")
	local hit = false
	for _, trace in p.traces do
		if math.abs(trace.x - pin.x) <= trace.d / 2 and math.abs(trace.y - pin.y) <= trace.w / 2 then
			hit = true
		end
	end
	assert(hit and math.sign(pin.x) == -math.sign(outlet.at.v), view .. " feed")
	local count = 0
	for _, row in L.rows do
		if (west and row[1] < 0) or (not west and row[3] > 0) then
			count += 1
		end
	end
	assert(#p.rows == count, view .. " local field")
end
assert(outlets == 2, "both service sources")
print("PASS data centre relief")
