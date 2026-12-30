--!strict
-- luau studio/build/tests/data_centre_relief.luau
-- Exercise the drawings before CSG with representative deck sizes and
-- source locations. Test the ground orientation against the real outlets.
local K = require("../Build/DataCentreKitRelief")
local L = require("../Build/DataCentreLayout")
local Network = require("../Build/DataCentreNetworkLayout")
local EPS = 1e-8

local function check(view: string, w: number, d: number, u: number, v: number): { K.Panel }
	local panels = K.panels(view, w, d, u, v)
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

local command = check(K.View.Command, 2.2, 0.55, L.gallery_origin[1], L.gallery_origin[2])
assert(#command == 3 and #command[1].rows == #L.rows, "whole-site schedule")
assert(command[2].border[1].x < 0 and command[3].border[1].x > 0, "inset order")
local rack = command[1].rows[1]
local scale = rack.w / (L.rows[1][3] - L.rows[1][1])
assert(math.abs(rack.d - scale * (L.rows[1][4] - L.rows[1][2])) < EPS, "site aspect")
assert(math.abs(assert(command[1].pin, "missing command pin").y - scale * L.gallery_origin[2]) < EPS, "gallery locator")

local outlets = 0
for _, outlet in Network.build().landings do
	if outlet.row ~= 0 or (outlet.id ~= Network.Service.Supply and outlet.id ~= Network.Service.B) then
		continue
	end
	outlets += 1
	local west = outlet.id == Network.Service.Supply
	local view = if west then K.View.West else K.View.East
	local p = check(view, 2, 1.1, outlet.at.u, outlet.at.v)[1]
	local pin = assert(p.pin, "missing sector pin")
	local hit = false
	for _, trace in p.traces do
		if math.abs(trace.x - pin.x) <= trace.d / 2 and math.abs(trace.y - pin.y) <= trace.w / 2 then
			hit = true
		end
	end
	assert(hit and math.sign(pin.x) == -math.sign(outlet.at.v), view .. " feed")
	local n = 0
	for _, row in L.rows do
		if (west and row[1] < 0) or (not west and row[3] > 0) then
			n += 1
		end
	end
	assert(#p.rows == n, view .. " local field")
end
assert(outlets == 2, "both service sources")
print("PASS data centre relief")
