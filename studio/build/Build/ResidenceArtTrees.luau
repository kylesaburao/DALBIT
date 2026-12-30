--!strict
-- A04 collection. The four isolated bays hold Pacific Northwest specimens.
-- One tapered leader per tree, whorls of pitched sprays and a sparse
-- understory. Only the masonry bed is fixed architecture.
local N = require("./ResidenceNative")
local K, L, P, M = N.Kit, N.Plan, N.P, N.MetresPerStud
local D = K.Detail
local DECOR = table.freeze({ decor = true })
local WEDGE = table.freeze({ className = "WedgePart", decor = true })
local TAU = math.pi * 2
-- draw_plans.py hall() and tree(): root centres, mature spread and trunk.
local U, V, SPREAD, TRUNK = 7.5, 14, 2.1, 0.2
-- The raised root ball stops one house aisle short of the wall.
local BED = L.Hall[5][2] - L.HallWall - V - K.Plan.CLEAR_AISLE * M
local SOIL = L.Core.baseTop
local LIP = D.FINISH_T * M
local REVEAL = D.SEAM_W * M
local GROW = "HoodLight"
local STONE = "RootBowl"
local LEADER = "Leader"
local SPRAY = "Needles"
local FERN = "Fern"
local BARK = "Bough"

type Specimen = { name: string, height: number, tiers: number, rays: number, sweep: number, taper: number }
-- The cedar hangs in broad fans. Fir and spruce turn up at the tips.
-- Hemlock has the tighter crown and softer, pendent lower branches.
local SPECIMENS: { Specimen } = table.freeze({
	{ name = "DouglasFir", height = 8.6, tiers = 10, rays = 6, sweep = 0.12, taper = 0.76 },
	{ name = "WesternRedcedar", height = 7.2, tiers = 9, rays = 7, sweep = -0.25, taper = 0.66 },
	{ name = "MountainHemlock", height = 7.9, tiers = 11, rays = 5, sweep = -0.14, taper = 1.1 },
	{ name = "SitkaSpruce", height = 8.3, tiers = 12, rays = 6, sweep = 0.21, taper = 0.92 },
})

-- A wedge running from its thick shoulder at a branch toward a fine tip.
local function spray(
	m: Model,
	name: string,
	u: number,
	v: number,
	h: number,
	angle: number,
	run: number,
	rise: number,
	width: number
)
	local length = math.sqrt(run * run + rise * rise)
	local x, y = u + math.cos(angle) * run / 2, v + math.sin(angle) * run / 2
	local p = N.boxAt(m, name, x, y, h + rise / 2, width, length, width / 2, math.deg(angle) - 90, P.Foliage, WEDGE)
	p.CFrame *= CFrame.Angles(math.atan2(rise, run), 0, 0)
end

local function whorl(m: Model, u: number, v: number, h: number, tree: Specimen, tier: number)
	local level = (tier - 1) / tree.tiers
	local radius = SPREAD * (1 - level) ^ tree.taper
	local pitch = tree.sweep + level / 2
	for j = 1, tree.rays do
		local angle = (j + tier / math.sqrt(2)) * TAU / tree.rays
		local run = radius * (1 - math.sin(angle + tier) ^ 2 / 5)
		local rise = run * pitch
		local function point(t: number): (number, number, number)
			return u + run * t * math.cos(angle), v + run * t * math.sin(angle), h + rise * t
		end
		local x, y, z = point(D.TREE_TAPER)
		N.tube(m, BARK, u, v, h, x, y, z, run * REVEAL, P.Bark, DECOR)
		local a, b, c = point(1 / 3)
		spray(m, SPRAY, a, b, c, angle, run * 2 / 3, rise * 2 / 3, run / 3)
		for _, hand in { -1, 1 } do
			local turn = angle + hand * math.rad(D.TREE_BRANCH)
			local startU, startV, startH = point(if hand == 1 then 0.4 else 0.47)
			spray(m, SPRAY, startU, startV, startH, turn, run / 2, rise / 3 - run / 9, run / 4)
		end
	end
end

local function basin(m: Model, u: number, v: number)
	local bed = N.model(m, STONE)
	local drain = D.TREE_PLINTH_H * M / 2
	local body = SOIL - LIP
	N.cylinder(bed, "DrainTray", u, v, 0, drain, BED - LIP, P.Fin)
	N.cylinder(bed, "Planter", u, v, drain, body, BED, P.BlackStone)
	N.cylinder(bed, "Coping", u, v, body, SOIL, BED, P.Paving)
	K.structural(bed)
	N.cylinder(m, "Moss", u, v, SOIL, SOIL + REVEAL, BED - LIP * 2, P.Lawn, DECOR)
	-- Bronze weeps above the inset drainage tray, planting just inside the coping.
	local vents = 16
	for i = 1, vents do
		local a = i * TAU / vents
		local r = BED - LIP
		N.boxAt(
			m,
			"Scupper",
			u + r * math.cos(a),
			v + r * math.sin(a),
			drain / 2,
			LIP,
			drain,
			LIP,
			math.deg(a),
			P.Brass,
			DECOR
		)
	end
	local clumps = 5
	for i = 1, clumps do
		local a = i * TAU / clumps
		local x, y = u + BED * math.cos(a) / 2, v + BED * math.sin(a) / 2
		for j = 1, clumps do
			local b = a + j * TAU / clumps
			spray(m, FERN, x, y, SOIL + REVEAL, b, TRUNK * 2, TRUNK * (1 + math.sin(b) / 2), TRUNK / 2)
		end
	end
end

local function build(parent: Instance, su: number, sv: number, index: number)
	local tree = SPECIMENS[index]
	local m, flush = K.chunk(tree.name)
	local u, v = su * U, sv * V
	basin(m, u, v)
	local pitch = (tree.height - SOIL) / tree.tiers
	local low = SOIL
	for i = 1, tree.tiers do
		local high = SOIL + i * pitch
		N.cylinder(m, LEADER, u, v, low, high, TRUNK * (tree.tiers + 1 - i) / tree.tiers, P.Bark, DECOR)
		whorl(m, u, v, high - pitch / 3, tree, i)
		low = high
	end
	-- A ceiling-mounted grow spot covers the crown. Keep its scale and
	-- attenuation on the house preset, clear of the upper wall.
	local lamp = K.Plan.HOOD_R * M
	N.cylinder(m, "Canopy", u, v, L.Ceiling - LIP, L.Ceiling, lamp, P.Fin, DECOR)
	local lens = N.cylinder(m, "GrowLens", u, v, L.Ceiling - 2 * LIP, L.Ceiling - LIP, lamp - LIP, P.Glow, DECOR)
	K.light(lens, GROW)
	flush(parent)
end

return table.freeze({ build = build })
