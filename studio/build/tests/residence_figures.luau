--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_figures.luau kit studio/npc/tests/kit.luau
-- Check each drawing against the original depth stack and clear aperture.
local source, globals = ...
local K = require("../../npc/tests/kitload").load(source, globals, require("../Plan"))
local Art = require("../Build/ResidenceArtFiguresPlan")
local Faces = require("../Build/ResidenceArtFaces")
local D, M, mount = K.Detail, K.DataCentre.MetresPerStud, Art.mount
local L = require("../Build/ResidenceLayout").make(K.Plan, M, K.Residence)
local glass, seam, lining = D.GLASS_T * M, D.SEAM_W * M, D.FINISH_T * M
local leaf = seam / 2
local datum = -mount.halfDepth + seam + lining + seam / 2
local front = mount.halfDepth - glass
local conflicts = {}
local count, parts, gap, narrowest = 0, 0, math.huge, leaf

-- Local bounds by depth, then the axes of the two strips. Face sheets
-- use the containing rectangle. Round beads project by their radius.
type Mark = { x: number, y: number, c: number, s: number, u: number, v: number, round: boolean }
local function radius(m: Mark, c: number, s: number): number
	if m.round then
		return m.u
	end
	return math.abs(c * m.c + s * m.s) * m.u + math.abs(c * m.s - s * m.c) * m.v
end

local function separate(a: Mark, b: Mark): boolean
	local x, y = b.x - a.x, b.y - a.y
	if a.round and b.round then
		return x * x + y * y >= (a.u + b.u) ^ 2
	end
	local function clear(c: number, s: number): boolean
		return math.abs(x * c + y * s) >= radius(a, c, s) + radius(b, c, s)
	end
	return clear(1, 0) or clear(0, 1) or clear(a.c, a.s) or clear(-a.s, a.c) or clear(b.c, b.s) or clear(-b.s, b.c)
end

local function checkScale(index: number, plates: { [number]: Art.Profile })
	Faces.draw(index, {
		line = function() end,
		disc = function() end,
		sheet = function(z, original)
			local plate = plates[z]
			if plate == nil then
				return
			end
			local scale = if z == Faces.neckPlate then 1 else 1.19
			assert(#plate == #original, "plate rows")
			for j, row in original do
				for edge = 2, 3 do
					assert(math.abs(plate[j][edge] - scale * row[edge]) < 1e-6, "plate width")
				end
				if z == Faces.facePlate then
					local rise = row[1] - original[1][1]
					assert(math.abs(plate[j][1] - plate[1][1] - scale * rise) < 1e-6, "plate height")
				end
			end
		end,
	})
end

for i, title in Art.titles do
	local before, locks = parts, 0
	local layers: { [number]: { Mark } } = {}
	local function check(z: number, m: Mark, ink: string)
		assert(K.Palette[ink] ~= nil, ink)
		assert(m.u > 0 and m.v > 0 and z % 1 == 0, title .. " invalid relief")
		assert(math.abs(m.x) + radius(m, 1, 0) < mount.halfWidth - glass, title .. " jamb")
		local dy = radius(m, 0, 1)
		local depth, thickness = Art.depth(leaf, z)
		assert(depth - thickness / 2 >= (mount.handleLayer + 0.5) * leaf, title .. " garment")
		narrowest = math.min(narrowest, thickness, 2 * m.u, 2 * m.v)
		assert(m.y - dy > L.Core.baseTop and m.y + dy < L.ArtTop - glass, title .. " aperture")
		local clearance = front - (datum + depth + thickness / 2)
		assert(clearance > 0, title .. " glass")
		gap = math.min(gap, clearance)
		local row: { Mark } = layers[z] or {}
		for _, other in row do
			if not separate(m, other) then
				table.insert(conflicts, `{title} layer {z} at ({m.x}, {m.y}) and ({other.x}, {other.y})`)
			end
		end
		table.insert(row, m)
		layers[z] = row
		count += 1
		parts += 1
	end
	local brush: Art.Brush = {
		line = function(z, x, y, a, b, w, ink)
			local dx, dy = a - x, b - y
			local d = math.sqrt(dx * dx + dy * dy)
			check(
				z,
				{ x = (a + x) / 2, y = (b + y) / 2, c = dx / d, s = dy / d, u = d / 2, v = w / 2, round = false },
				ink
			)
		end,
		disc = function(z, x, y, r, ink)
			check(z, { x = x, y = y, c = 1, s = 0, u = r, v = r, round = true }, ink)
		end,
		sheet = function(z, profile, ink)
			local l, r = math.huge, -math.huge
			local pieces = 0
			for j, point in profile do
				l, r = math.min(l, point[2]), math.max(r, point[3])
				if j > 1 then
					local prev = profile[j - 1]
					local span = math.min(prev[3], point[3]) - math.max(prev[2], point[2])
					assert(prev[1] < point[1] and span >= 0, `{title} cut at layer {z}, height {point[1]}`)
					for _, width in { span, math.abs(prev[2] - point[2]), math.abs(prev[3] - point[3]) } do
						if width > 0 then
							narrowest = math.min(narrowest, width, point[1] - prev[1])
							pieces += 1
						end
					end
				end
			end
			local a, b = profile[1][1], profile[#profile][1]
			if a < mount.shoulder and b > mount.highCollar then
				locks += 1
			end
			parts += pieces - 1
			check(
				z,
				{ x = (l + r) / 2, y = (a + b) / 2, c = 1, s = 0, u = (r - l) / 2, v = (b - a) / 2, round = false },
				ink
			)
		end,
	}
	local neckBottom, neckTop, chin, collar = math.huge, -math.huge, math.huge, -math.huge
	local figure, clothes = table.clone(brush), table.clone(brush)
	local brow, left, right = math.huge, math.huge, math.huge
	local ends: { [number]: number } = {}
	local plates: { [number]: Art.Profile } = {}
	figure.sheet = function(z, profile, ink)
		if z == Faces.neckPlate then
			plates[z] = profile
			neckBottom, neckTop = profile[1][1], profile[#profile][1]
		elseif z == Faces.facePlate then
			plates[z] = profile
			chin = profile[1][1]
			local edge = profile[#profile]
			brow, left, right = edge[1], edge[2], edge[3]
		elseif i == 1 and z > Faces.facePlate and #profile == 2 then
			local a, b = profile[1], profile[2]
			if a[1] <= chin and b[1] >= brow and a[2] == b[2] and a[3] == b[3] then
				ends[a[2]] = a[1]
				ends[a[3]] = a[1]
			end
		end
		brush.sheet(z, profile, ink)
	end
	clothes.sheet = function(z, profile, ink)
		for _, row in profile do
			if row[2] <= 0 and row[3] >= 0 then
				collar = math.max(collar, row[1])
			end
		end
		brush.sheet(z, profile, ink)
	end
	clothes.line = function(z, x, y, a, b, w, ink)
		if x * a < 0 then
			collar = math.max(collar, y + (b - y) * x / (x - a))
		end
		brush.line(z, x, y, a, b, w, ink)
	end
	Art.draw(i, clothes, figure)
	if i == 1 then
		assert(ends[left] ~= nil and ends[left] == ends[right], title .. " side plates")
	elseif i == 4 then
		checkScale(i, plates)
	end
	assert(neckBottom < collar and collar < chin and chin < neckTop, title .. " disconnected profile")
	assert(locks >= 2, title .. " missing layers over shoulder")
	print(title, parts - before, "parts")
end
assert(#conflicts == 0, table.concat(conflicts, "\n"))
print(
	string.format(
		"PASS %d portraits, %d cuts, %d parts, %.4f m to glass, min %.4f studs",
		#Art.titles,
		count,
		parts,
		gap,
		narrowest / M
	)
)
