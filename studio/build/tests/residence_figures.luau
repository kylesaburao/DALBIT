--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_figures.luau kit studio/npc/tests/kit.luau
-- Check each drawing against the original depth stack and clear aperture.
local source, globals = ...
local K = require("../../npc/tests/kitload").load(source, globals, require("../Plan"))
local Art = require("../Build/ResidenceArtFiguresPlan")
local D, M, mount = K.Detail, K.DataCentre.MetresPerStud, Art.mount
local L = require("../Build/ResidenceLayout").make(K.Plan, M, K.Residence)
local glass, seam, lining = D.GLASS_T * M, D.SEAM_W * M, D.FINISH_T * M
local leaf = seam / 2
local datum = -mount.halfDepth + seam + lining + seam / 2
local front = mount.halfDepth - glass
local count, gap = 0, math.huge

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

for i, title in Art.titles do
	local layers: { [number]: { Mark } } = {}
	local function check(z: number, m: Mark, ink: string)
		assert(K.Palette[ink] ~= nil, ink)
		assert(m.u > 0 and m.v > 0 and z > mount.handleLayer, title .. " invalid relief")
		assert(math.abs(m.x) + radius(m, 1, 0) < mount.halfWidth - glass, title .. " jamb")
		local dy = radius(m, 0, 1)
		assert(m.y - dy > L.Core.baseTop and m.y + dy < L.ArtTop - glass, title .. " aperture")
		local clearance = front - (datum + (z + 0.5) * leaf)
		assert(clearance > 0, title .. " glass")
		gap = math.min(gap, clearance)
		local row: { Mark } = layers[z] or {}
		for _, other in row do
			assert(separate(m, other), `{title} layer {z} at ({m.x}, {m.y}) and ({other.x}, {other.y})`)
		end
		table.insert(row, m)
		layers[z] = row
		count += 1
	end
	Art.draw(i, {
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
			for j, point in profile do
				l, r = math.min(l, point[2]), math.max(r, point[3])
				if j > 1 then
					local prev = profile[j - 1]
					assert(
						prev[1] < point[1] and math.max(prev[2], point[2]) < math.min(prev[3], point[3]),
						title .. " cut"
					)
				end
			end
			local a, b = profile[1][1], profile[#profile][1]
			check(
				z,
				{ x = (l + r) / 2, y = (a + b) / 2, c = 1, s = 0, u = (r - l) / 2, v = (b - a) / 2, round = false },
				ink
			)
		end,
	})
	assert(next(layers) ~= nil, title .. " missing relief")
end
print(string.format("PASS %d portraits, %d cuts, %.4f m to glass", #Art.titles, count, gap))
