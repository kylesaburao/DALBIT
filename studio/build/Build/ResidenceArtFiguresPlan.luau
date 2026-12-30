--!strict
-- Coordinates are metres from the panel centre and
-- the floor line. Each numbered leaf is a separate plane toward the glass.
local TITLES = table.freeze({ "Commuter", "Concert", "November", "Opening" })
local NAMES = table.freeze({ portrait = "Portrait", opal = "Opal", inlay = "Inlay" })
local Faces = require("./ResidenceArtFaces")
-- R031 draw_plans.py hall() fixes the mirrored endpoints and hall_section() the return.
local OUTER_U, INNER_U = 22.4, 18.6
local OUTER_V, INNER_V = 12.6, 8.8
local MOUNT = table.freeze({
	outerU = OUTER_U,
	innerU = INNER_U,
	outerV = OUTER_V,
	innerV = INNER_V,
	halfWidth = math.sqrt((OUTER_U - INNER_U) ^ 2 + (OUTER_V - INNER_V) ^ 2) / 2,
	halfDepth = 0.28,
	handleLayer = 12, -- outermost original metalwork
	haloLayer = 2,
	shoulder = 5.75,
	highCollar = 6.19,
})

export type Profile = Faces.Profile
export type Brush = Faces.Brush

local FOIL = 0.002
local function depth(leaf: number, layer: number): (number, number)
	local start = (MOUNT.handleLayer + 0.5) * leaf
	return start + (layer - MOUNT.haloLayer - 0.5) * FOIL, FOIL
end

local INK, SLATE, BRONZE = "Hood", "BlackStone", "Fin"
local BRASS, PEARL, SKIN = "Brass", "Ceramic", "Stone"
local JADE, RED, BLUE, WOOL = "TealVelvet", "Oxblood", "RoyalVelvet", "CharcoalWool"

local function lock(p: Brush, layer: number, profile: Profile, tone: string)
	p.sheet(layer, profile, tone)
	local function streak(row: { number }): number
		return row[2] + (row[3] - row[2]) * (if tone == INK then 0.29 else 0.61)
	end
	for j = 2, #profile do
		local a, b = profile[j - 1], profile[j]
		local width = math.min(0.027, (a[3] - a[2] + b[3] - b[2]) * 0.046)
		local x, y = streak(a), streak(b)
		local dx, dy = y - x, b[1] - a[1]
		local inset = width * 0.22 / math.sqrt(dx * dx + dy * dy)
		local lo, hi = if j == 2 then -inset else inset, if j == #profile then -inset else inset
		local plane = if tone == INK then 20 else 22
		p.line(
			plane + j % 2,
			x - dx * lo,
			a[1] - dy * lo,
			y + dx * hi,
			b[1] + dy * hi,
			width,
			if tone == INK then BRONZE else "Walnut"
		)
	end
end

local function commuterHair(p: Brush)
	p.sheet(5, {
		{ 5.803, -0.446, 0.459 },
		{ 6.021, -0.405, 0.412 },
		{ 6.364, -0.369, 0.362 },
		{ 6.716, -0.336, 0.333 },
		{ 6.912, -0.269, 0.271 },
	}, INK)
	lock(p, 17, {
		{ 4.472, -0.529, -0.448 },
		{ 4.548, -0.616, -0.462 },
		{ 4.77, -0.64, -0.414 },
		{ 5.313, -0.608, -0.339 },
		{ 5.91, -0.543, -0.261 },
		{ 6.265, -0.483, -0.25 },
		{ 6.479, -0.452, -0.303 },
		{ 6.649, -0.421, -0.294 },
		{ 6.753, -0.404, -0.229 },
		{ 6.866, -0.371, -Faces.temple },
		{ 6.964, -0.324, -0.191 },
		{ 7.028, -0.263, -0.137 },
		{ 7.083, -0.181, -0.059 },
		{ 7.108, -0.112, -0.041 },
	}, INK)
	lock(p, 18, {
		{ 4.629, -0.455, -0.414 },
		{ 5.239, -0.505, -0.373 },
		{ 5.782, -0.485, -0.322 },
		{ 6.221, -0.432, -0.282 },
		{ 6.462, -0.396, -0.331 },
		{ 6.683, -0.371, -0.291 },
		{ 6.825, -0.319, -0.251 },
		{ 6.918, -0.272, -0.214 },
		{ 6.963, -0.229, -0.204 },
	}, SLATE)
	lock(p, 17, {
		{ 4.611, 0.381, 0.472 },
		{ 4.745, 0.421, 0.555 },
		{ 5.047, 0.363, 0.598 },
		{ 5.547, 0.303, 0.545 },
		{ 5.996, 0.291, 0.483 },
		{ 6.383, 0.269, 0.451 },
		{ 6.521, 0.294, 0.432 },
		{ 6.647, 0.298, 0.415 },
		{ 6.765, 0.237, 0.398 },
		{ 6.902, Faces.temple, 0.349 },
		{ 6.976, 0.165, 0.312 },
		{ 7.056, 0.099, 0.228 },
		{ 7.095, 0.05, 0.142 },
	}, INK)
	for _, side in { -1, 1 } do
		local inner, outer = side * Faces.temple, side * 0.334
		local l, r = math.min(inner, outer), math.max(inner, outer)
		p.sheet(24, { { 6.278, l, r }, { 6.829, l, r } }, SLATE)
		p.line(25, side * 0.297, 6.288, side * 0.297, 6.814, 0.014, INK)
		p.line(25, side * 0.269, 6.319, side * 0.269, 6.666, 0.008, "Walnut")
		p.line(25, side * 0.268, 6.731, side * 0.268, 6.807, 0.019, BRONZE)
	end
end

local function concertHair(p: Brush)
	p.sheet(5, {
		{ 5.811, -0.513, -0.155 },
		{ 6.04, -0.541, -0.102 },
		{ 6.297, -0.536, -0.066 },
		{ 6.575, -0.391, -0.016 },
		{ 6.799, -0.269, 0.047 },
	}, INK)
	lock(p, 17, {
		{ 4.564, -1.074, -1.012 },
		{ 4.632, -1.142, -1.01 },
		{ 4.721, -1.199, -0.992 },
		{ 4.816, -1.237, -0.946 },
		{ 4.938, -1.255, -0.878 },
		{ 5.102, -1.251, -0.785 },
		{ 5.254, -1.208, -0.689 },
		{ 5.411, -1.135, -0.608 },
		{ 5.584, -1.034, -0.508 },
		{ 5.827, -0.856, -0.382 },
		{ 6.164, -0.679, -0.245 },
		{ 6.331, -0.611, -0.178 },
		{ 6.464, -0.558, -0.15 },
		{ 6.639, -0.495, -0.149 },
		{ 6.808, -0.427, -0.192 },
		{ 6.931, -0.379, -0.172 },
		{ 7.021, -0.324, -0.124 },
		{ 7.082, -0.261, -0.071 },
		{ 7.117, -0.186, -0.056 },
		{ 7.139, -0.107, -0.031 },
	}, INK)
	lock(p, 18, {
		{ 4.895, -1.045, -0.992 },
		{ 5.034, -1.084, -0.91 },
		{ 5.18, -1.076, -0.804 },
		{ 5.372, -1.006, -0.685 },
		{ 5.573, -0.896, -0.579 },
		{ 5.886, -0.701, -0.428 },
		{ 6.193, -0.588, -0.296 },
		{ 6.381, -0.53, -0.256 },
		{ 6.535, -0.504, -0.213 },
		{ 6.701, -0.371, -0.189 },
		{ 6.862, -0.304, -0.211 },
		{ 6.965, -0.263, -0.171 },
		{ 7.038, -0.19, -0.127 },
	}, SLATE)
	for n = 0, 5 do
		local x, y = -0.528 + 0.05 * n, 6.543 + 0.031 * n
		p.line(24, x, y, x + 0.044, y - 0.093, 0.017, BRASS)
	end
	p.line(25, -0.555, 6.526, -0.243, 6.718, 0.047, BRASS)
	p.line(26, -0.53, 6.537, -0.267, 6.699, 0.017, BLUE)
	p.disc(27, -0.395, 6.624, 0.039, PEARL)
	for _, side in { -1, 1 } do
		p.disc(27, -0.395 + side * 0.068, 6.624 + side * 0.042, 0.021, PEARL)
		p.disc(27, -0.395 + side * 0.112, 6.624 + side * 0.069, 0.012, PEARL)
	end
end

local function novemberHair(p: Brush)
	p.sheet(5, {
		{ 5.821, 0.111, 0.576 },
		{ 6.035, 0.04, 0.557 },
		{ 6.36, 0.011, 0.402 },
		{ 6.662, -0.003, 0.345 },
		{ 6.814, 0.046, 0.272 },
	}, INK)
	lock(p, 17, {
		{ 5.011, 1.439, 1.502 },
		{ 5.088, 1.382, 1.545 },
		{ 5.187, 1.265, 1.561 },
		{ 5.291, 1.129, 1.545 },
		{ 5.45, 0.889, 1.433 },
		{ 5.643, 0.583, 1.247 },
		{ 5.788, 0.413, 1.155 },
		{ 5.981, 0.29, 1.061 },
		{ 6.142, 0.239, 0.963 },
		{ 6.287, 0.223, 0.843 },
		{ 6.376, 0.241, 0.752 },
		{ 6.476, 0.273, 0.655 },
		{ 6.64, 0.261, 0.51 },
		{ 6.779, 0.214, 0.415 },
		{ 6.883, 0.163, 0.379 },
		{ 6.957, 0.126, 0.331 },
		{ 7.034, 0.088, 0.257 },
		{ 7.074, 0.077, 0.186 },
		{ 7.093, 0.062, 0.115 },
	}, INK)
	lock(p, 18, {
		{ 5.515, 1.662, 1.727 },
		{ 5.61, 1.585, 1.742 },
		{ 5.706, 1.419, 1.693 },
		{ 5.783, 1.274, 1.611 },
		{ 5.849, 1.097, 1.46 },
		{ 5.935, 0.837, 1.188 },
		{ 6.014, 0.671, 1.043 },
		{ 6.096, 0.552, 0.935 },
		{ 6.319, 0.329, 0.738 },
		{ 6.51, 0.315, 0.543 },
		{ 6.651, 0.281, 0.443 },
		{ 6.781, 0.241, 0.361 },
		{ 6.889, 0.195, 0.286 },
		{ 6.978, 0.164, 0.231 },
	}, SLATE)
	p.line(24, 0.298, 6.407, 0.54, 6.658, 0.013, BRASS)
	p.disc(25, 0.54, 6.658, 0.022, RED)
	p.sheet(25, { { 6.437, 0.521, 0.524 }, { 6.484, 0.419, 0.529 }, { 6.548, 0.394, 0.429 } }, JADE)
	p.sheet(26, { { 6.513, 0.377, 0.422 }, { 6.613, 0.35, 0.441 }, { 6.675, 0.384, 0.41 } }, PEARL)
	p.sheet(27, { { 6.518, 0.369, 0.407 }, { 6.575, 0.29, 0.399 }, { 6.637, 0.292, 0.323 } }, SKIN)
	p.sheet(27, { { 6.519, 0.417, 0.447 }, { 6.565, 0.412, 0.511 }, { 6.63, 0.47, 0.503 } }, SKIN)
	p.sheet(28, { { 6.484, 0.388, 0.433 }, { 6.534, 0.304, 0.51 }, { 6.557, 0.312, 0.495 } }, PEARL)
	p.sheet(29, { { 6.501, 0.404, 0.42 }, { 6.546, 0.363, 0.457 }, { 6.579, 0.403, 0.42 } }, "OatmealLinen")
	p.disc(30, 0.411, 6.55, 0.022, BRASS)
end

local function openingHair(p: Brush)
	p.sheet(5, {
		{ 5.915, -0.55, -0.16 },
		{ 6.124, -0.522, -0.081 },
		{ 6.34, -0.482, -0.028 },
		{ 6.544, -0.357, 0.019 },
		{ 6.827, -0.257, 0.036 },
	}, INK)
	lock(p, 17, {
		{ 4.373, -0.81, -0.759 },
		{ 4.413, -0.976, -0.793 },
		{ 4.497, -1.114, -0.817 },
		{ 4.593, -1.19, -0.831 },
		{ 4.688, -1.212, -0.809 },
		{ 4.812, -1.179, -0.736 },
		{ 4.954, -1.082, -0.663 },
		{ 5.043, -1.049, -0.64 },
		{ 5.122, -1.066, -0.659 },
		{ 5.254, -1.156, -0.662 },
		{ 5.357, -1.211, -0.61 },
		{ 5.445, -1.221, -0.559 },
		{ 5.524, -1.193, -0.507 },
		{ 5.681, -1.053, -0.401 },
		{ 5.842, -0.873, -0.37 },
		{ 5.976, -0.818, -0.332 },
		{ 6.105, -0.861, -0.321 },
		{ 6.232, -0.894, -0.35 },
		{ 6.395, -0.841, -0.286 },
		{ 6.517, -0.697, -0.271 },
		{ 6.594, -0.582, -0.276 },
		{ 6.679, -0.536, -0.26 },
		{ 6.775, -0.539, -0.183 },
		{ 6.882, -0.492, -0.144 },
		{ 6.954, -0.408, -0.102 },
		{ 7.022, -0.293, -0.093 },
		{ 7.079, -0.221, -0.059 },
		{ 7.114, -0.143, -0.032 },
	}, INK)
	lock(p, 18, {
		{ 4.671, -0.981, -0.916 },
		{ 4.752, -1.035, -0.864 },
		{ 4.843, -1.039, -0.785 },
		{ 4.932, -1.002, -0.732 },
		{ 5.065, -0.906, -0.684 },
		{ 5.147, -0.894, -0.692 },
		{ 5.219, -0.927, -0.737 },
		{ 5.314, -1.01, -0.789 },
		{ 5.415, -1.039, -0.764 },
		{ 5.524, -0.981, -0.631 },
		{ 5.638, -0.827, -0.49 },
		{ 5.785, -0.677, -0.404 },
		{ 5.891, -0.62, -0.388 },
		{ 5.973, -0.615, -0.395 },
		{ 6.147, -0.697, -0.417 },
		{ 6.234, -0.722, -0.428 },
		{ 6.301, -0.716, -0.408 },
		{ 6.477, -0.629, -0.334 },
		{ 6.656, -0.464, -0.285 },
		{ 6.786, -0.347, -0.204 },
		{ 6.923, -0.263, -0.166 },
		{ 6.995, -0.191, -0.149 },
	}, SLATE)
end
local HAIR = table.freeze({ commuterHair, concertHair, novemberHair, openingHair })

local function hand(p: Brush, x: number, h: number, tilt: number)
	local c, s = math.cos(tilt), math.sin(tilt)
	local function trace(z: number, u: number, v: number, a: number, b: number, w: number, ink: string)
		p.line(z, x + c * u - s * v, h + s * u + c * v, x + c * a - s * b, h + s * a + c * b, w, ink)
	end
	trace(17, 0, 0.165, 0, -0.081, 0.181, BRASS)
	trace(18, -0.124, 0.154, 0.124, 0.154, 0.068, PEARL)
	for finger = 0, 3 do
		local u = -0.078 + finger * 0.052
		trace(19, u, -0.018, u + 0.022, -0.228 + math.abs(finger - 2) * 0.029, 0.043, SKIN)
	end
	trace(20, 0.069, 0.042, 0.15, -0.094, 0.063, SKIN)
end

local function commuter(p: Brush)
	p.sheet(
		4,
		{ { 5.742, -0.724, 0.672 }, { 5.894, -0.653, 0.588 }, { 6.009, -0.305, 0.275 }, { 6.063, -0.157, 0.142 } },
		INK
	)
	p.sheet(
		10,
		{ { 5.751, -0.207, 0.175 }, { 5.903, -0.252, 0.216 }, { 5.997, -0.215, 0.193 }, { 6.021, -0.176, 0.164 } },
		SKIN
	)
	for _, side in { -1, 1 } do
		p.line(11, side * 0.218, 5.976, side * 0.031, 5.814, 0.083, JADE)
	end
	p.disc(12, 0, 5.82, 0.04, BRASS)
	for n = 0, 2 do
		local x = -2.358 + n * 0.142
		p.line(13, x, 1.21, x, 5.126, 0.048, JADE)
		p.line(14, x, 5.11, x + 0.83, 6.24, 0.048, JADE)
	end
	for _, y in { 1.85, 3.36, 4.81 } do
		p.disc(15, -2.216, y, 0.115, BRASS)
		p.disc(16, -2.216, y, 0.063, PEARL)
	end
	p.line(13, 1.48, 5.88, 1.48, 7.43, 0.087, BRONZE)
	p.disc(14, 1.48, 5.68, 0.265, INK)
	p.disc(15, 1.48, 5.68, 0.198, BRASS)
	p.disc(16, 1.48, 5.68, 0.145, PEARL)
	for _, sign in { -1, 1 } do
		p.line(15, sign * 0.35, 5.861, sign * 0.073, 4.786, 0.132, WOOL)
		p.line(16, sign * 0.327, 5.892, sign * 0.046, 4.78, 0.024, BRASS)
		for n = 0, 2 do
			p.line(13, sign * (0.204 + n * 0.122), 1.16, sign * (0.114 + n * 0.119), 3.79, 0.02, BRONZE)
		end
		p.line(14, -0.979 + sign * 0.303, 2.526, -0.979 + sign * 0.285, 3.154, 0.034, BRASS)
	end
	p.line(15, -1.36, 3.052, -0.61, 3.052, 0.158, JADE)
	p.line(16, -1.089, 3.018, -0.89, 3.018, 0.089, BRASS)
	p.line(15, 0.647, 4.356, 1.031, 4.392, 0.099, JADE)
	p.disc(16, 0.8, 4.37, 0.075, BRASS)
	p.line(16, 1.021, 4.198, 1.323, 4.315, 0.179, JADE)
	p.line(17, 1.069, 4.267, 1.326, 4.364, 0.028, PEARL)
	hand(p, -0.841, 3.425, -0.2)
	hand(p, 0.943, 4.239, 0.972)
	for _, y in { 4.034, 4.298, 4.562 } do
		p.disc(15, -0.062, y, 0.041, BRASS)
	end
end

local function concert(p: Brush)
	p.sheet(
		4,
		{ { 5.622, -0.682, 0.657 }, { 5.826, -0.612, 0.586 }, { 5.984, -0.39, 0.323 }, { 6.064, -0.166, 0.155 } },
		INK
	)
	p.sheet(
		10,
		{ { 5.594, -0.159, 0.156 }, { 5.773, -0.392, 0.351 }, { 5.916, -0.306, 0.267 }, { 6.007, -0.194, 0.174 } },
		BLUE
	)
	for _, sign in { -1, 1 } do
		for rank = 0, 4 do
			local x = sign * (1.415 + rank * 0.192)
			local top = 1.66 + rank * 0.143
			p.line(13, x, 1.375, x, top, 0.152, BLUE)
			p.line(14, x - 0.036, 1.375, x - 0.036, top, 0.031, BRASS)
			p.line(15, x, top - 0.143, x, top - 0.08, 0.15, PEARL)
		end
		for fold = 0, 3 do
			local x = sign * (0.141 + fold * 0.262)
			p.line(13, x, 1.736, x * 0.35, 4.372, 0.062, BLUE)
			p.line(14, x + 0.04, 1.736, x * 0.35 + 0.04, 4.372, 0.02, BRASS)
		end
		p.line(13, sign * 0.345, 5.844, sign * 0.059, 5.465, 0.105, BLUE)
	end
	p.line(15, -1.172, 1.749, 1.202, 1.749, 0.039, BRASS)
	p.disc(15, 0.02, 4.589, 0.115, BLUE)
	p.disc(16, 0.02, 4.589, 0.07, PEARL)
	for n = -4, 4 do
		p.disc(15, n * 0.058, 5.783 + n * n * 0.01, 0.024, PEARL)
	end
	p.line(14, -0.18, 4.48, 0.231, 4.72, 0.179, BLUE)
	p.line(15, 0.146, 4.636, 1.332, 5.582, 0.036, BRASS)
	p.line(17, 0.49, 4.903, 1.332, 5.582, 0.022, PEARL)
	hand(p, 0.165, 4.56, 1.543)
	hand(p, 0.852, 3.638, 0.303)
end

local function leaf(p: Brush, x: number, h: number, turn: number, scale: number)
	local c, s = math.cos(turn) * scale, math.sin(turn) * scale
	for n = -1, 1 do
		local a = turn + n * 0.562
		p.line(14 + n, x, h, x + math.sin(a) * scale, h + math.cos(a) * scale, 0.423 * scale, BRASS)
	end
	p.line(16, x - s * 0.537, h - c * 0.537, x + s * 0.876, h + c * 0.876, 0.092 * scale, BRONZE)
end

local function november(p: Brush)
	leaf(p, -1.895, 5.94, -1.54, 0.36)
	leaf(p, -1.489, 4.86, -1.125, 0.268)
	leaf(p, -1.782, 3.428, -2.417, 0.333)
	leaf(p, -1.682, 1.592, 1.156, 0.25)
	leaf(p, 1.352, 2.341, 0.732, 0.321)
	leaf(p, 2.012, 3.873, -0.463, 0.27)
	leaf(p, 1.458, 5.182, 1.993, 0.35)
	leaf(p, 1.908, 6.11, 0.826, 0.334)
	p.line(17, -0.142, 6.05, -1.207, 5.681, 0.272, RED)
	p.line(18, -1.162, 5.681, -1.939, 5.906, 0.228, RED)
	p.line(19, -1.16, 5.645, -1.952, 5.875, 0.027, BRASS)
	for n = 0, 4 do
		local y = 5.793 + n * 0.051
		p.line(20, -1.92, y, -2.093 - n * 0.013, y + 0.058, 0.027, RED)
	end
	p.line(19, -0.33, 6.058, 0.325, 5.981, 0.206, RED)
	p.line(20, 0.264, 6.049, 0.157, 5.271, 0.221, RED)
	p.line(21, 0.306, 5.971, 0.212, 5.293, 0.029, BRASS)
	for n = 0, 4 do
		p.line(13, -1.13 + n * 0.398, 2.075, -0.385 + n * 0.203, 4.313, 0.057, BRONZE)
		p.line(14, -0.942 + n * 0.114, 3.679 + n * 0.392, -0.759 + n * 0.113, 3.91 + n * 0.393, 0.035, WOOL)
	end
	p.line(15, -1.247, 2.157, 0.676, 2.157, 0.053, RED)
	p.line(15, 0.233, 4.485, 0.47, 4.485, 0.143, BRASS)
	p.line(16, 0.266, 4.485, 0.437, 4.485, 0.081, INK)
	hand(p, -1.005, 3.347, -0.347)
	hand(p, 0.609, 3.771, 0.318)
end

local function camellia(p: Brush, x: number, h: number, r: number)
	for n = 0, 4 do
		local theta = n * math.pi * 2 / 5
		p.disc(17, x + math.sin(theta) * r, h + math.cos(theta) * r, r * 0.579, RED)
	end
	p.disc(18, x, h, r * 0.828, BRASS)
	p.disc(22, x, h, r * 0.389, PEARL)
end

local function opening(p: Brush)
	p.sheet(4, {
		{ 5.696, -0.859, 0.732 },
		{ 5.826, -0.936, 0.793 },
		{ 5.966, -0.611, 0.553 },
		{ 6.04, -0.315, 0.286 },
		{ 6.073, -0.155, 0.156 },
	}, INK)
	p.sheet(
		10,
		{ { 5.769, -0.223, 0.134 }, { 5.89, -0.278, 0.218 }, { 5.973, -0.231, 0.186 }, { 6.012, -0.174, 0.161 } },
		JADE
	)
	p.line(11, 0.159, 5.989, -0.123, 5.883, 0.023, BRASS)
	camellia(p, 0.447, 5.595, 0.092)
	p.line(14, -0.091, 5.928, 0.234, 4.781, 0.237, JADE)
	p.line(15, -0.129, 5.968, 0.207, 4.812, 0.033, BRASS)
	p.line(13, 0.552, 5.772, 0.288, 4.782, 0.045, BRASS)
	for n = 0, 3 do
		p.line(13, -0.426, 2.136 + n * 0.125, 0.57, 2.136 + n * 0.125, 0.032, JADE)
		p.line(14, -0.348 + n * 0.245, 2.018, -0.397 + n * 0.258, 4.06, 0.046, WOOL)
	end
	p.line(15, 0.287, 4.325, 0.758, 4.053, 0.055, BRASS)
	p.line(16, 0.739, 4.052, 1.242, 4.328, 0.055, BRASS)
	p.disc(17, 0.757, 4.082, 0.082, JADE)
	p.disc(18, 0.757, 4.082, 0.033, PEARL)
	hand(p, 1.01, 4.223, -0.498)
	hand(p, -0.734, 3.669, -0.617)
	for n = -1, 1 do
		local x, h = -1.707 + n * 0.413, 4.374 - math.abs(n) * 0.289
		p.line(14 + n, -0.456, 3.207, x, h, 0.051, JADE)
		camellia(p, x, h, 0.159)
	end
	p.line(16, -1.228, 3.593, -0.977, 3.858, 0.065, BRASS)
	p.disc(16, 0.122, 5.567, 0.064, JADE)
	p.line(14, -0.819, 5.457, -0.587, 5.621, 0.048, BRASS)
end

local SERIES = table.freeze({ commuter, concert, november, opening })
local DROP = table.freeze({ 0.115, 0.15, 0.078, 0.09 })
local function pose(p: Brush, drop: number): Brush
	local function height(h: number): number
		return h - drop * math.clamp((h - 5.8) / 0.42, 0, 1)
	end
	return {
		line = function(z, x, h, a, b, w, ink)
			p.line(z, x, height(h), a, height(b), w, ink)
		end,
		disc = function(z, x, h, r, ink)
			p.disc(z, x, height(h), r, ink)
		end,
		sheet = function(z, profile, ink)
			local rows: Profile = {}
			for i, row in profile do
				rows[i] = { height(row[1]), row[2], row[3] }
			end
			p.sheet(z, rows, ink)
		end,
	}
end
local function draw(index: number, p: Brush, face: Brush?)
	local head = pose(face or p, DROP[index])
	Faces.draw(index, head)
	HAIR[index](head)
	SERIES[index](p)
end

return table.freeze({ titles = TITLES, names = NAMES, mount = MOUNT, draw = draw, depth = depth })
