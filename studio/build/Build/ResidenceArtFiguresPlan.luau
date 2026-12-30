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
	p.sheet(
		5,
		{ { 5.84, -0.579, 0.392 }, { 6.09, -0.456, 0.408 }, { 6.32, -0.378, 0.386 }, { 6.658, -0.273, 0.33 } },
		INK
	)
	lock(p, 8, {
		{ 4.598, -0.929, -0.884 },
		{ 4.737, -1.055, -0.854 },
		{ 4.879, -1.091, -0.788 },
		{ 5.044, -1.067, -0.692 },
		{ 5.272, -0.938, -0.536 },
		{ 5.437, -0.781, -0.456 },
		{ 5.614, -0.687, -0.409 },
		{ 5.817, -0.689, -0.337 },
		{ 6.043, -0.657, -0.271 },
		{ 6.214, -0.581, -0.235 },
		{ 6.402, -0.47, -0.212 },
		{ 6.54, -0.422, -0.215 },
		{ 6.714, -0.39, -0.22 },
		{ 6.876, -0.329, -0.164 },
		{ 6.989, -0.238, -0.089 },
		{ 7.063, -0.149, -0.021 },
		{ 7.104, -0.063, 0.028 },
	}, INK)
	lock(p, 18, {
		{ 4.954, -0.812, -0.769 },
		{ 5.15, -0.819, -0.657 },
		{ 5.34, -0.719, -0.48 },
		{ 5.514, -0.548, -0.365 },
		{ 5.653, -0.488, -0.326 },
		{ 5.821, -0.502, -0.313 },
		{ 6.004, -0.507, -0.294 },
		{ 6.194, -0.437, -0.222 },
		{ 6.392, -0.308, -0.221 },
		{ 6.586, -0.294, -0.184 },
		{ 6.749, -0.236, -0.104 },
		{ 6.819, -0.173, -0.03 },
		{ 6.891, -0.069, 0.066 },
		{ 6.992, 0.012, 0.108 },
		{ 7.083, 0.022, 0.076 },
	}, SLATE)
	lock(p, 17, {
		{ 5.185, 0.625, 0.66 },
		{ 5.359, 0.482, 0.689 },
		{ 5.563, 0.357, 0.607 },
		{ 5.799, 0.319, 0.484 },
		{ 5.953, 0.321, 0.46 },
		{ 6.132, 0.325, 0.481 },
		{ 6.298, 0.332, 0.462 },
		{ 6.533, 0.305, 0.398 },
		{ 6.726, 0.267, 0.37 },
		{ 6.845, 0.194, 0.347 },
		{ 6.981, 0.127, 0.3 },
		{ 7.065, 0.117, 0.217 },
		{ 7.105, 0.11, 0.154 },
	}, INK)
	for n = 0, 6 do
		local x, h = -0.443 + 0.037 * n, 6.556 + 0.027 * n
		p.line(24, x, h, x + 0.054, h - 0.078, 0.013, BRASS)
	end
	p.line(25, -0.456, 6.547, -0.201, 6.734, 0.042, BRASS)
	p.line(26, -0.44, 6.56, -0.217, 6.722, 0.02, BLUE)
	for n = -2, 2 do
		p.disc(27, -0.329 + 0.046 * n, 6.641 + 0.034 * n, 0.033 - 0.009 * math.abs(n), PEARL)
	end
end

local function novemberHair(p: Brush)
	p.sheet(
		5,
		{ { 5.81, 0.068, 0.583 }, { 6.057, 0.034, 0.534 }, { 6.273, 0.029, 0.472 }, { 6.523, -0.016, 0.396 } },
		INK
	)
	lock(p, 8, {
		{ 4.92, 1.294, 1.344 },
		{ 5.068, 1.154, 1.409 },
		{ 5.16, 1.002, 1.396 },
		{ 5.272, 0.853, 1.326 },
		{ 5.391, 0.691, 1.195 },
		{ 5.531, 0.503, 1.033 },
		{ 5.662, 0.397, 0.925 },
		{ 5.857, 0.336, 0.854 },
		{ 6.068, 0.304, 0.733 },
		{ 6.266, 0.159, 0.618 },
		{ 6.441, 0.149, 0.523 },
		{ 6.593, 0.148, 0.475 },
		{ 6.743, 0.089, 0.457 },
		{ 6.817, 0.01, 0.426 },
		{ 6.901, -0.116, 0.379 },
		{ 6.978, -0.208, 0.288 },
		{ 7.046, -0.191, 0.192 },
		{ 7.106, -0.096, 0.109 },
		{ 7.129, -0.041, 0.048 },
	}, INK)
	lock(p, 18, {
		{ 5.496, 1.625, 1.683 },
		{ 5.56, 1.491, 1.706 },
		{ 5.647, 1.241, 1.672 },
		{ 5.73, 1.003, 1.568 },
		{ 5.823, 0.799, 1.322 },
		{ 5.882, 0.677, 1.101 },
		{ 5.975, 0.526, 0.862 },
		{ 6.089, 0.423, 0.676 },
		{ 6.279, 0.324, 0.507 },
		{ 6.47, 0.266, 0.402 },
		{ 6.654, 0.203, 0.36 },
		{ 6.777, 0.11, 0.339 },
		{ 6.855, -0.012, 0.258 },
		{ 6.922, -0.129, 0.161 },
		{ 6.993, -0.211, 0.027 },
		{ 7.049, -0.167, -0.091 },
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
	p.sheet(
		5,
		{ { 5.89, -0.476, 0.463 }, { 6.032, -0.423, 0.456 }, { 6.244, -0.372, 0.392 }, { 6.533, -0.322, 0.319 } },
		SLATE
	)
	lock(p, 8, {
		{ 4.322, -0.806, -0.759 },
		{ 4.376, -0.934, -0.782 },
		{ 4.46, -1.044, -0.751 },
		{ 4.571, -1.097, -0.674 },
		{ 4.684, -1.075, -0.603 },
		{ 4.803, -0.969, -0.555 },
		{ 4.919, -0.895, -0.54 },
		{ 5.017, -0.912, -0.558 },
		{ 5.117, -1.013, -0.59 },
		{ 5.218, -1.166, -0.603 },
		{ 5.322, -1.256, -0.568 },
		{ 5.432, -1.275, -0.477 },
		{ 5.519, -1.239, -0.36 },
		{ 5.632, -1.118, -0.286 },
		{ 5.722, -0.935, -0.251 },
		{ 5.839, -0.726, -0.275 },
		{ 5.947, -0.658, -0.322 },
		{ 6.036, -0.664, -0.312 },
		{ 6.175, -0.73, -0.244 },
		{ 6.277, -0.732, -0.218 },
		{ 6.386, -0.687, -0.234 },
		{ 6.48, -0.584, -0.26 },
		{ 6.585, -0.459, -0.23 },
		{ 6.674, -0.423, -0.203 },
		{ 6.792, -0.448, -0.163 },
		{ 6.863, -0.443, -0.134 },
		{ 6.939, -0.413, -0.081 },
		{ 7.021, -0.359, -0.05 },
		{ 7.088, -0.285, -0.032 },
		{ 7.132, -0.197, -0.027 },
		{ 7.15, -0.121, -0.053 },
	}, INK)
	lock(p, 19, {
		{ 4.628, -0.913, -0.879 },
		{ 4.695, -0.934, -0.798 },
		{ 4.761, -0.871, -0.67 },
		{ 4.869, -0.729, -0.562 },
		{ 4.967, -0.682, -0.505 },
		{ 5.067, -0.724, -0.496 },
		{ 5.163, -0.858, -0.562 },
		{ 5.265, -0.981, -0.616 },
		{ 5.347, -1.012, -0.602 },
		{ 5.444, -0.967, -0.509 },
		{ 5.522, -0.838, -0.397 },
		{ 5.619, -0.629, -0.303 },
		{ 5.703, -0.48, -0.253 },
		{ 5.809, -0.446, -0.239 },
		{ 5.933, -0.507, -0.288 },
		{ 6.079, -0.544, -0.308 },
		{ 6.189, -0.512, -0.269 },
		{ 6.303, -0.412, -0.205 },
		{ 6.444, -0.309, -0.189 },
		{ 6.548, -0.286, -0.194 },
		{ 6.64, -0.302, -0.215 },
		{ 6.732, -0.347, -0.181 },
		{ 6.813, -0.362, -0.112 },
		{ 6.914, -0.32, -0.046 },
		{ 7.002, -0.225, -0.011 },
		{ 7.069, -0.129, -0.014 },
	}, SLATE)
	lock(p, 8, {
		{ 4.792, 0.916, 0.962 },
		{ 4.854, 0.812, 1.049 },
		{ 4.938, 0.723, 1.074 },
		{ 5.032, 0.693, 1.025 },
		{ 5.123, 0.724, 0.984 },
		{ 5.23, 0.79, 1.049 },
		{ 5.337, 0.808, 1.16 },
		{ 5.435, 0.743, 1.213 },
		{ 5.554, 0.626, 1.179 },
		{ 5.67, 0.509, 1.058 },
		{ 5.79, 0.345, 0.864 },
		{ 5.892, 0.266, 0.708 },
		{ 5.982, 0.242, 0.614 },
		{ 6.072, 0.266, 0.572 },
		{ 6.16, 0.31, 0.578 },
		{ 6.283, 0.294, 0.624 },
		{ 6.377, 0.252, 0.639 },
		{ 6.472, 0.22, 0.582 },
		{ 6.564, 0.222, 0.482 },
		{ 6.648, 0.241, 0.422 },
		{ 6.75, 0.213, 0.42 },
		{ 6.852, 0.171, 0.437 },
		{ 6.944, 0.125, 0.407 },
		{ 7.024, 0.081, 0.336 },
		{ 7.075, 0.082, 0.251 },
		{ 7.108, 0.103, 0.183 },
	}, INK)
	lock(p, 19, {
		{ 5.148, 0.896, 0.93 },
		{ 5.237, 0.844, 0.986 },
		{ 5.317, 0.805, 1.034 },
		{ 5.413, 0.726, 1.037 },
		{ 5.509, 0.624, 0.95 },
		{ 5.626, 0.522, 0.817 },
		{ 5.701, 0.427, 0.621 },
		{ 5.804, 0.304, 0.484 },
		{ 5.901, 0.239, 0.42 },
		{ 6.005, 0.223, 0.405 },
		{ 6.127, 0.271, 0.456 },
		{ 6.258, 0.332, 0.512 },
		{ 6.344, 0.317, 0.489 },
		{ 6.43, 0.275, 0.416 },
		{ 6.53, 0.213, 0.324 },
		{ 6.646, 0.241, 0.311 },
		{ 6.797, 0.221, 0.352 },
		{ 6.921, 0.153, 0.325 },
		{ 7.005, 0.13, 0.252 },
		{ 7.056, 0.121, 0.156 },
	}, SLATE)
	p.sheet(26, {
		{ 6.754, -0.203, -0.189 },
		{ 6.814, -0.234, -0.135 },
		{ 6.849, -0.257, -0.052 },
		{ 6.87, -0.269, 0.007 },
		{ 6.902, -0.281, 0.072 },
		{ 6.946, -0.282, 0.112 },
		{ 7.014, -0.264, 0.129 },
		{ 7.086, -0.207, 0.101 },
		{ 7.134, -0.141, 0.039 },
		{ 7.155, -0.074, -0.008 },
	}, INK)
	Faces.stroke(p, 27, BRONZE, {
		{ 0.112, 7.065 },
		{ 0.05, 7.089, 0.01 },
		{ -0.044, 7.088, 0.02 },
		{ -0.139, 7.058, 0.033 },
		{ -0.239, 6.991, 0.039 },
		{ -0.316, 6.894, 0.027 },
		{ -0.333, 6.812, 0.012 },
	})
	Faces.stroke(p, 27, SLATE, {
		{ 0.106, 7.026 },
		{ 0.03, 6.982, 0.031 },
		{ -0.076, 6.948, 0.052 },
		{ -0.167, 6.897, 0.048 },
		{ -0.218, 6.833, 0.027 },
		{ -0.228, 6.763, 0.012 },
	})
	Faces.stroke(p, 29, BRONZE, {
		{ 0.103, 6.996 },
		{ 0.056, 6.934, 0.012 },
		{ -0.023, 6.889, 0.016 },
		{ -0.137, 6.846, 0.009 },
		{
			-0.177,
			6.804,
			0.005,
		},
	})
	Faces.stroke(p, 27, BRONZE, {
		{ -0.34, 6.168 },
		{ -0.429, 6.092, 0.011 },
		{ -0.488, 5.99, 0.026 },
		{ -0.494, 5.904, 0.038 },
		{ -0.463, 5.807, 0.023 },
		{ -0.472, 5.723, 0.009 },
	})
	Faces.stroke(p, 27, BRONZE, {
		{ -0.61, 5.561 },
		{ -0.795, 5.502, 0.019 },
		{ -0.91, 5.416, 0.043 },
		{ -0.928, 5.341, 0.052 },
		{ -0.885, 5.256, 0.036 },
		{ -0.772, 5.192, 0.014 },
	})
	Faces.stroke(p, 27, BRONZE, {
		{ 0.205, 6.993 },
		{ 0.278, 6.933, 0.013 },
		{ 0.326, 6.837, 0.032 },
		{ 0.332, 6.748, 0.021 },
		{
			0.318,
			6.669,
			0.008,
		},
	})
	Faces.stroke(p, 27, BRONZE, {
		{ 0.374, 6.481 },
		{ 0.457, 6.391, 0.017 },
		{ 0.489, 6.294, 0.039 },
		{ 0.451, 6.195, 0.028 },
		{
			0.398,
			6.127,
			0.011,
		},
	})
	Faces.stroke(p, 27, BRONZE, {
		{ 0.364, 5.755 },
		{ 0.511, 5.666, 0.016 },
		{ 0.693, 5.594, 0.037 },
		{ 0.822, 5.51, 0.048 },
		{ 0.938, 5.413, 0.032 },
		{ 0.984, 5.328, 0.009 },
	})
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

local function openingScale(p: Brush): Brush
	local jaw, shoulder, gain = 6.244, 6, 0.19
	local function factor(y: number): number
		return 1 + gain * math.clamp((y - shoulder) / (jaw - shoulder), 0, 1)
	end
	local function raise(y: number): number
		return y + gain * math.max(y - jaw, 0)
	end
	return {
		line = function(z, x, h, a, b, w, ink)
			p.line(z, x * factor(h), raise(h), a * factor(b), raise(b), w * factor((h + b) / 2), ink)
		end,
		disc = function(z, x, h, r, ink)
			p.disc(z, x * factor(h), raise(h), r * factor(h), ink)
		end,
		sheet = function(z, profile, ink)
			if z == Faces.neckPlate then
				p.sheet(z, profile, ink)
				return
			end
			local rows: Profile = {}
			for i, row in profile do
				local scale = factor(row[1])
				rows[i] = { raise(row[1]), row[2] * scale, row[3] * scale }
			end
			p.sheet(z, rows, ink)
		end,
	}
end

local function draw(index: number, p: Brush, face: Brush?)
	local head = pose(face or p, DROP[index])
	if index == 4 then
		head = openingScale(head)
	end
	Faces.draw(index, head)
	HAIR[index](head)
	SERIES[index](p)
end

return table.freeze({ titles = TITLES, names = NAMES, mount = MOUNT, draw = draw, depth = depth })
