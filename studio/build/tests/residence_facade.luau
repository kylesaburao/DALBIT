--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_facade.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/ResidenceShellSkin.luau studio/build/Build/ResidenceShell.luau
-- Read the actual shell schedule and joint planner without constructing any parts.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, skinSrc, shellSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Rooms = require("../Build/ResidenceRooms")
local Plan = require("../Build/ResidenceFacadePlan")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	ResidenceRooms = Rooms,
	ResidenceShellPlan = require("../Build/ResidenceShellPlan"),
}
modules.ResidenceShellSkin = Mock.load(skinSrc, "ResidenceShellSkin", modules)
local shell = Mock.load(shellSrc, "ResidenceShell", modules)
local views = shell.views()
local scale = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local bounds = Kit.Residence
local courses = Plan.make(views, bounds, shell.jamb, Kit.Detail.BRASS_LINE_D * scale)
local glass = Rooms.innerGlass
local pane = 2 * (Rooms.glass[3][1] - glass[3][1])
local function checkCorner(p: { centre: { number }, y: { number }, z: { number }, size: { number } })
	-- Each upright mitre has a triangular footprint, right angle at -Y,+Z.
	for _, sign in { { -1, -1 }, { -1, 1 }, { 1, 1 } } do
		local function vertex(k: number): number
			return math.abs(p.centre[k] + (sign[1] * p.y[k] * p.size[2] + sign[2] * p.z[k] * p.size[3]) / 2) * scale
		end
		local u, v = vertex(1), vertex(2)
		local diagonal = (u + v - glass[4][1] - glass[4][2]) / math.sqrt(2)
		local out = math.max(u - glass[3][1], v - glass[5][2], diagonal)
		assert(out >= -tol and out < pane - tol, "mitre outside glazing pocket")
	end
end

local records = {}
local corners = 0
type Rect = { lo: number, hi: number, sill: number, head: number }
local faces: { { Rect } } = {}
for i in glass do
	faces[i] = {}
end
for _, window in views do
	table.insert(faces[window.face], window)
end

-- Work in unturned upper-grid studs. The planner's mitres stop the
-- straight blocks precisely at the tangent ends on the back of the skin.
for _, course in courses do
	local path = {}
	for _, point in course.path do
		table.insert(path, { point[1] / scale, point[2] / scale })
	end
	local section = { across = course.depth / scale, z0 = course.bottom / scale, z1 = course.top / scale }
	local pieces = Kit.Joint.plan(path, section, { closed = course.closed })
	for _, p in pieces do
		table.insert(records, {
			path = course.name .. tostring(#records + 1),
			shape = p.shape,
			pos = p.centre,
			axes = { p.x, p.y, p.z },
			size = p.size,
			key = course.name,
			structural = true,
		})
		if p.role == "corner" then
			assert(p.shape == "Wedge", "unmitred turn")
			checkCorner(p)
			corners += 1
			continue
		end
		local face = math.round(math.atan2(p.x[2], p.x[1]) * #glass / (2 * math.pi)) % #glass + 1
		local a, b = glass[face], glass[face % #glass + 1]
		local u = p.centre[1] * scale - (a[1] + b[1]) / 2
		local v = p.centre[2] * scale - (a[2] + b[2]) / 2
		local x, y = p.x[1], p.x[2]
		assert(math.abs(x * (b[2] - a[2]) - y * (b[1] - a[1])) <= tol, "skewed panel")
		local station, out = u * x + v * y, u * y - v * x
		local half, thick = p.size[1] * scale / 2, p.size[3] * scale / 2
		assert(math.abs(out - thick) <= tol and out + thick < pane - tol, "panel outside glazing pocket")
		table.insert(faces[face], {
			lo = station - half,
			hi = station + half,
			sill = course.bottom,
			head = course.top,
		})
	end
end
assert(corners > 0 and #Kit.Joint.audit(records).offenders == 0, "unresolved facade joint")
assert(#Kit.Joint.coplanar(records).overlaps == 0, "coplanar cladding")

-- The opaque pieces and the reserved apertures must tile every elevation
-- exactly once. Sweep each interval between actual changes of section.
for face, panels in faces do
	local a, b = glass[face], glass[face % #glass + 1]
	local half = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 2
	local levels = { bounds.ShellBottom, bounds.ShellTop }
	for _, panel in panels do
		assert(panel.sill >= bounds.ShellBottom and panel.head <= bounds.ShellTop, "outside residence tier")
		for _, y in { panel.sill, panel.head } do
			if table.find(levels, y) == nil then
				table.insert(levels, y)
			end
		end
	end
	table.sort(levels)
	table.sort(panels, function(left, right)
		return left.lo < right.lo
	end)
	for i = 2, #levels do
		local y = (levels[i - 1] + levels[i]) / 2
		local cursor = -half
		for _, panel in panels do
			if panel.sill < y and y < panel.head then
				assert(math.abs(panel.lo - cursor) <= tol, `gap or blocked view at {face}, {cursor}, {y}`)
				cursor = panel.hi
			end
		end
		assert(math.abs(half - cursor) <= tol, `open edge on {face} at {y}`)
	end
end
print("PASS residence_facade", #records, "pieces", corners, "wedges", #glass, "faces", #views, "clear openings")
