-- Offline build of the moon jar moon (brief 15 item 33: Build/Moon from MoonPlan) on build_mock_test's Roblox mock. Not
-- runnable alone: the driver studio/gates/tests/moon_test.py appends it to the mock (build_mock_test.luau up to its
-- build) with the sources of studio/build. Run from the repo root:
--   python3 studio/gates/tests/moon_test.py
-- It builds Moon.build for every plan (Kit.Moon.Cells) at the hall's radius (Kit.Detail.MOON_R) and a lift hall's,
-- facing plan south and north, in Neon and in SmoothPlastic, and checks: a MoonBase and a MoonBezel per half and a
-- MoonTile per plan rectangle, nothing else and no light; the tiles cover every cell wholly inside one half once (none
-- twice, none outside the halves); every tile's back on the upper base's face and its face at front; every tile and
-- base in Kit.Moon.Material, its colour a plan tone times the use's Scale under Neon, as it is otherwise; each base at
-- its half's centre and radius (Kit.Moon.Upper, Lower) in its plan tone, the upper from the back to the tiles' backs
-- and the lower COPLANAR_SET inside it at both ends, the upper's Right face toward `facing` and returned; each bezel
-- disc concentric with its base, Kit.Moon.BezelW wider, Kit.Moon.BezelD inside the upper base at both ends (the
-- lower's COPLANAR_SET further), in Kit.Finish.MoonBezel; no two discs on one face plane; the bezel's reach
-- Kit.Moon.reach(radius); the mirror (a north-facing moon is the south-facing one turned about its vertical axis).
-- Then Kit.Joint.audit and Kit.Joint.coplanar, the joints gate's geometry, on the hall's moon: every joint pair two of
-- its tiles (the mosaic joints.luau exempts) and no coplanar overlap. Prints the counts, then "ALL PASS" or the
-- failures; errors on a failure.

local KitM = requireModule(kit.Kit)
local MoonPlan = requireModule(kit.MoonPlan)
local Moon = requireModule(methods.FindFirstChild(build, "Moon"))
local K, D = KitM.Moon, KitM.Detail
local failures = {}
local function check(ok, label)
	print(string.format("  %s  %s", ok and "PASS" or "FAIL", label))
	if not ok then
		table.insert(failures, label)
	end
end

-- plan <- world: Kit.world's axes
local o = KitM.world(0, 0, 0)
local ex, ey, ez = KitM.world(1, 0, 0) - o, KitM.world(0, 1, 0) - o, KitM.world(0, 0, 1) - o
local function toPlan(v)
	local d = v - o
	return V3.Dot(d, ex), V3.Dot(d, ey), V3.Dot(d, ez)
end
local tol = D.JOINT_TOL / 10
local function near(a, b)
	return math.abs(a - b) <= tol
end

-- cell (i, j) of n wholly inside one half (all four corners in its disc), as MoonPlan's generator tiles it
local HALVES = { K.Upper, K.Lower }
local function cellInside(i, j, n)
	for _, h in HALVES do
		local ok = true
		for _, a in { i, i + 1 } do
			for _, b in { j, j + 1 } do
				local u, v = -1 + 2 * a / n - h[1], -1 + 2 * b / n - h[2]
				ok = ok and u * u + v * v <= h[3] * h[3] * (1 - 1e-12)
			end
		end
		if ok then
			return true
		end
	end
	return false
end
local function insideCells(n)
	local count = 0
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			if cellInside(i, j, n) then
				count += 1
			end
		end
	end
	return count
end

-- one moon: returns its tiles as {x0, x1, z0, z1, y0, y1, colour} in plan, the base, and the other parts' count
local function moon(cells, radius, facing, material, scale)
	local saved = K.Material
	K.Material = material
	local use = { Cells = cells, Scale = scale }
	local parent = new("Model")
	local centre = { 40, 20, 30 }
	local front = centre[2] + facing * D.MOON_T
	local ok, base, model = xpcall(Moon.build, debug.traceback, parent, centre, radius, facing, front, use)
	K.Material = saved
	if not ok then
		check(false, "Moon.build ran: " .. tostring(base))
		return nil
	end
	local tiles, bases, bezels, other, lights = {}, {}, {}, 0, 0
	for _, p in methods.GetDescendants(model) do
		if p.Name == "MoonBase" then
			table.insert(bases, p)
		elseif p.Name == "MoonBezel" then
			table.insert(bezels, p)
		elseif p.Name == "MoonTile" then
			local cx, cy, cz = toPlan(p.CFrame.p)
			-- Kit.box: Size X along plan x, Y vertical, Z along plan y
			local hx, hy, hz = p.Size.X / 2, p.Size.Z / 2, p.Size.Y / 2
			table.insert(tiles, { cx - hx, cx + hx, cz - hz, cz + hz, cy - hy, cy + hy, p.Color, p.Material })
		elseif LIGHT[p.ClassName] then
			lights += 1
		elseif BASEPART[p.ClassName] then
			other += 1
		end
	end
	return { tiles = tiles, base = base, bases = bases, bezels = bezels, model = model, other = other, lights = lights,
		centre = centre, front = front, parent = parent }
end

local function rgbOf(c)
	return math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)
end

local NEON, PLASTIC = Enum.Material.Neon, Enum.Material.SmoothPlastic
local hallR, liftR = KitM.Detail.MOON_R, 2.145 -- a lift hall's radius: about Kit.LiftHall.moon's on its panel
for _, cells in K.Cells do
	local plan = MoonPlan.PLANS[cells]
	check(plan ~= nil, string.format("MoonPlan has the %d-cell plan", cells))
	if not plan then
		continue
	end
	local want = insideCells(cells)
	for _, case in { { hallR, -1, NEON, K.Hall.Scale }, { liftR, 1, NEON, K.LiftHall.Scale }, { hallR, 1, PLASTIC, 1 } } do
		local radius, facing, material, scale = case[1], case[2], case[3], case[4]
		local m = moon(cells, radius, facing, material, material == NEON and scale or 0.3)
		if not m then
			continue
		end
		local label = string.format("%d cells, r %g, facing %+d, %s", cells, radius, facing, material.Name)
		local c = m.centre
		local yBase = m.front - facing * K.TileT
		local step = 2 * radius / cells
		local cover, twice, outside, backBad, faceBad, colBad, matBad = {}, 0, 0, 0, 0, 0, 0
		local covered = 0
		-- a tone's colour as built: times the scale under Neon only
		local s = material == NEON and scale or 1
		local byColour = {}
		for k, t in MoonPlan.TONES do
			byColour[string.format("%d,%d,%d", math.round(t[1] * s), math.round(t[2] * s), math.round(t[3] * s))] = k
		end
		for _, t in m.tiles do
			-- the plan's cell indices: across from the viewer's left (plan x against facing), up from the bottom
			local a0 = math.round((facing < 0 and t[1] - c[1] or c[1] - t[2]) / step + cells / 2)
			local a1 = math.round((facing < 0 and t[2] - c[1] or c[1] - t[1]) / step + cells / 2)
			local b0, b1 = math.round((t[3] - c[3]) / step + cells / 2), math.round((t[4] - c[3]) / step + cells / 2)
			for i = a0, a1 - 1 do
				for j = b0, b1 - 1 do
					local key = i .. "," .. j
					if not cellInside(i, j, cells) then
						outside += 1
					end
					if cover[key] then
						twice += 1
					else
						covered += 1
					end
					cover[key] = true
				end
			end
			local back, face = facing < 0 and t[6] or t[5], facing < 0 and t[5] or t[6]
			if not near(back, yBase) then
				backBad += 1
			end
			local tone = byColour[string.format("%d,%d,%d", rgbOf(t[7]))]
			if not tone then
				colBad += 1
			elseif not near(face, m.front) then
				faceBad += 1
			end
			if t[8] ~= material then
				matBad += 1
			end
		end
		check(#m.tiles == #plan.RECTS and m.other == 0 and m.lights == 0,
			string.format("%s: %d tiles = the plan's %d rectangles, %d bases, %d bezels, nothing else (%d), no light "
				.. "(%d)", label, #m.tiles, #plan.RECTS, #m.bases, #m.bezels, m.other, m.lights))
		check(covered == want and twice == 0 and outside == 0,
			string.format("%s: the tiles cover the %d cells wholly inside a half (%d), none twice (%d), none outside "
				.. "the halves (%d)", label, want, covered, twice, outside))
		check(backBad == 0 and faceBad == 0, string.format("%s: every tile's back on the upper base's face (%d off) and "
			.. "its face at front (%d off)", label, backBad, faceBad))
		check(colBad == 0 and matBad == 0, string.format("%s: every tile in a plan tone times %g (%d not) and in "
			.. "Kit.Moon's material (%d not)", label, s, colBad, matBad))
		-- the bases: each at its half's centre and radius in its plan tone, the upper from the back to the tiles'
		-- backs and returned, the lower COPLANAR_SET inside it at both ends; their Right faces (local +X) toward facing
		local baseBad = #m.bases == #HALVES and m.bases[1] == m.base and 0 or 1
		for h, b in m.bases do
			local half, set = HALVES[h], (h - 1) * D.COPLANAR_SET
			local bx, by, bz = toPlan(b.CFrame.p)
			local rx, ry, rz = toPlan(KitM.world(0, 0, 0) + b.CFrame.XVector)
			local tone = MoonPlan.TONES[plan.BASES[h]]
			local br, bg, bb = rgbOf(b.Color)
			if not (b.Shape == Enum.PartType.Cylinder and near(b.Size.Y, 2 * half[3] * radius)
				and near(b.Size.X, math.abs(yBase - c[2]) - 2 * set) and near(by, (yBase + c[2]) / 2)
				and near(bx, c[1] - facing * half[1] * radius) and near(bz, c[3] + half[2] * radius) and near(rx, 0)
				and near(ry, facing) and near(rz, 0) and b.Material == material and br == math.round(tone[1] * s)
				and bg == math.round(tone[2] * s) and bb == math.round(tone[3] * s)) then
				baseBad += 1
			end
		end
		check(baseBad == 0, string.format("%s: the bases at their halves, the upper from the back to the tiles' backs "
			.. "and the lower inset, Right faces toward facing, in their tones (%d off)", label, baseBad))
		-- the bezel: a disc per half, concentric with its base and BezelW wider, in Kit.Finish.MoonBezel; the upper's
		-- face BezelD behind the upper base's face and its back BezelD in front of the back, the lower's COPLANAR_SET
		-- further in at both ends: four distinct face planes front and back
		local bezelBad, reach = #m.bezels == #HALVES and 0 or 1, 0
		local F = KitM.Finish.MoonBezel
		for h, b in m.bezels do
			local half, inset = HALVES[h], K.BezelD + (h - 1) * D.COPLANAR_SET
			local bx, by, bz = toPlan(b.CFrame.p)
			local rx, ry, rz = toPlan(KitM.world(0, 0, 0) + b.CFrame.XVector)
			local r = half[3] * radius + K.BezelW
			reach = math.max(reach, math.sqrt((bx - c[1]) ^ 2 + (bz - c[3]) ^ 2) + b.Size.Y / 2)
			if not (b.Shape == Enum.PartType.Cylinder and near(b.Size.Y, 2 * r)
				and near(b.Size.X, math.abs(yBase - c[2]) - 2 * inset) and near(by, (yBase + c[2]) / 2)
				and near(bx, c[1] - facing * half[1] * radius) and near(bz, c[3] + half[2] * radius) and near(rx, 0)
				and near(ry, facing) and near(rz, 0) and b.Material == F[1] and b.Color == F[2]
				and b.CanCollide == false) then
				bezelBad += 1
			end
		end
		check(bezelBad == 0, string.format("%s: the bezel, a disc per half BezelW past its base, its faces behind the "
			.. "bases' and its backs in front of theirs, in Kit.Finish.MoonBezel (%d off)", label, bezelBad))
		-- the face planes along the moon's axis, front and back: every disc and the tiles' backs on its own
		local planes, clash = {}, 0
		for _, list in { m.bases, m.bezels } do
			for _, b in list do
				local _, by = toPlan(b.CFrame.p)
				for _, y in { by - b.Size.X / 2, by + b.Size.X / 2 } do
					local key = string.format("%.4f", y)
					if planes[key] then
						clash += 1
					end
					planes[key] = true
				end
			end
		end
		check(clash == 0 and not planes[string.format("%.4f", m.front)],
			string.format("%s: no two discs share a face plane, nor any the tiles' face (%d)", label, clash))
		check(near(reach, KitM.Moon.reach(radius)), string.format("%s: the bezel reaches Kit.Moon.reach(r) %.4f (%.4f)",
			label, KitM.Moon.reach(radius), reach))
		check(m.model.Name == "MoonDisc" and m.model.Parent == m.parent, label .. ": the MoonDisc model in the parent")
	end
	-- the mirror: the north-facing moon is the south-facing one turned about the disc's vertical axis
	local south, north = moon(cells, hallR, -1, NEON, K.Hall.Scale), moon(cells, hallR, 1, NEON, K.Hall.Scale)
	if south and north then
		local set, miss = {}, 0
		for _, t in south.tiles do
			set[string.format("%.4f,%.4f,%.4f", 2 * south.centre[1] - t[2], t[3], t[4])] = true
		end
		for _, t in north.tiles do
			if not set[string.format("%.4f,%.4f,%.4f", t[1], t[3], t[4])] then
				miss += 1
			end
		end
		check(miss == 0, string.format("%d cells: facing north mirrors facing south about the disc's centre (%d off)",
			cells, miss))
	end
end

-- the joints gate's geometry on the hall's moon (Kit.Moon.Hall): no joint offender among the tiles (Neon: in its
-- scope) and no coplanar overlap
local m = moon(K.Hall.Cells, hallR, -1, K.Material, K.Hall.Scale)
local records = {}
for _, p in methods.GetDescendants(m.model) do
	if BASEPART[p.ClassName] then
		local cf = p.CFrame
		local function vec(v)
			return { v.X, v.Y, v.Z }
		end
		local material = string.match(p.Material.Name, "([^%.]+)$")
		table.insert(records, {
			path = "Moon." .. p.Name .. "_" .. (#records + 1),
			shape = p.Name == "MoonTile" and "Block" or "Cylinder",
			pos = vec(cf.p),
			axes = { vec(cf.XVector), vec(cf.YVector), vec(cf.ZVector) },
			size = vec(p.Size),
			key = material .. " " .. string.format("%d,%d,%d", rgbOf(p.Color)),
			material = material,
		})
	end
end
local res = KitM.Joint.audit(records, { up = { 0, 1, 0 }, skip = function(r)
	return not KitM.Joint.member(r)
end })
local cp = KitM.Joint.coplanar(records)
print(string.format("joints on the hall's moon: %d parts, %d members, %d families, %d offenders; %d coplanar overlaps",
	res.records, res.members, res.families, #res.offenders, #cp.overlaps))
-- the gate pairs tiles of one tone that meet as a mosaic's cells do (a row's run ending where the next row's starts, a
-- run beside a stack) as joints out of line: a picture's cells, not runs, which joints.luau's EXEMPT leaves out of
-- the pairing; the cover check above already finds any gap between them. Every pair must be two tiles
local open = 0
for _, f in res.offenders do
	if not (string.find(f.a, "MoonTile") and string.find(f.b, "MoonTile")) then
		open += 1
	end
end
check(open == 0, string.format("every joint pair on the hall's moon is two of its tiles, the mosaic the gate exempts "
	.. "(%d of %d not)", open, #res.offenders))
check(#cp.overlaps == 0, string.format("no coplanar overlap on the hall's moon (%d)", #cp.overlaps))

for _, cells in K.Cells do
	print(string.format("parts a moon at %d cells: %d tiles + %d bases + %d bezel discs = %d", cells,
		#MoonPlan.PLANS[cells].RECTS, #HALVES, #HALVES, #MoonPlan.PLANS[cells].RECTS + 2 * #HALVES))
end
if #failures > 0 then
	error("moon_test: " .. #failures .. " failure(s)")
end
print("ALL PASS")
