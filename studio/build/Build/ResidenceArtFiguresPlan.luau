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
		local width = math.min(0.036, (a[3] - a[2] + b[3] - b[2]) * 0.051)
		local plane = if tone == INK then 20 else 22
		p.line(plane + j % 2, streak(a), a[1], streak(b), b[1], width, if tone == INK then BRONZE else "Walnut")
	end
end

local function commuterHair(p: Brush)
	lock(p, 17, {
		{ 4.526, -0.881, -0.82 },
		{ 4.827, -0.947, -0.661 },
		{ 5.313, -0.859, -0.487 },
		{ 5.91, -0.633, -0.261 },
		{ 6.479, -0.526, -0.305 },
		{ 6.86, -0.445, -0.276 },
		{ 7.066, -0.288, -0.161 },
		{ 7.146, -0.173, -0.055 },
	}, INK)
	lock(p, 18, {
		{ 4.936, -0.55, -0.504 },
		{ 5.239, -0.655, -0.492 },
		{ 5.782, -0.585, -0.322 },
		{ 6.221, -0.432, -0.282 },
		{ 6.63, -0.391, -0.302 },
		{ 6.972, -0.316, -0.214 },
	}, SLATE)
	lock(p, 17, {
		{ 5.159, 0.614, 0.686 },
		{ 5.547, 0.437, 0.722 },
		{ 5.996, 0.291, 0.572 },
		{ 6.502, 0.301, 0.505 },
		{ 6.876, 0.283, 0.438 },
		{ 7.035, 0.19, 0.307 },
		{ 7.138, 0.071, 0.205 },
	}, INK)
end

local function concertHair(p: Brush)
	lock(p, 17, {
		{ 4.492, -0.762, -0.688 },
		{ 4.704, -1.037, -0.744 },
		{ 5.063, -1.168, -0.788 },
		{ 5.462, -0.905, -0.46 },
		{ 5.766, -0.786, -0.317 },
		{ 6.164, -0.926, -0.41 },
		{ 6.464, -0.844, -0.213 },
		{ 6.895, -0.502, -0.204 },
		{ 7.109, -0.315, -0.116 },
		{ 7.206, -0.128, -0.044 },
	}, INK)
	lock(p, 18, {
		{ 4.975, -0.914, -0.859 },
		{ 5.278, -0.957, -0.655 },
		{ 5.573, -0.714, -0.394 },
		{ 5.886, -0.744, -0.435 },
		{ 6.193, -0.771, -0.41 },
		{ 6.484, -0.619, -0.251 },
		{ 6.831, -0.354, -0.246 },
		{ 7.022, -0.302, -0.216 },
	}, SLATE)
end

local function novemberHair(p: Brush)
	lock(p, 17, {
		{ 4.864, 1.163, 1.242 },
		{ 5.267, 0.802, 1.279 },
		{ 5.643, 0.591, 1.037 },
		{ 5.981, 0.377, 0.922 },
		{ 6.287, 0.229, 0.812 },
		{ 6.572, 0.261, 0.587 },
		{ 6.858, 0.299, 0.423 },
		{ 7.012, 0.21, 0.317 },
		{ 7.106, 0.066, 0.227 },
	}, INK)
	lock(p, 18, {
		{ 5.407, 1.289, 1.384 },
		{ 5.584, 1.033, 1.337 },
		{ 5.825, 0.609, 1.159 },
		{ 6.096, 0.459, 0.817 },
		{ 6.319, 0.329, 0.738 },
		{ 6.651, 0.32, 0.497 },
		{ 6.899, 0.295, 0.36 },
	}, SLATE)
end

local function openingHair(p: Brush)
	lock(p, 17, {
		{ 4.373, -0.81, -0.759 },
		{ 4.471, -1.114, -0.78 },
		{ 4.812, -1.189, -0.732 },
		{ 5.052, -1.012, -0.641 },
		{ 5.357, -1.218, -0.607 },
		{ 5.681, -0.999, -0.429 },
		{ 5.946, -0.797, -0.319 },
		{ 6.26, -0.885, -0.369 },
		{ 6.578, -0.715, -0.236 },
		{ 6.909, -0.47, -0.262 },
		{ 7.073, -0.289, -0.147 },
		{ 7.142, -0.165, -0.069 },
	}, INK)
	lock(p, 18, {
		{ 4.671, -0.981, -0.916 },
		{ 4.903, -1.023, -0.75 },
		{ 5.147, -0.877, -0.637 },
		{ 5.376, -1.042, -0.733 },
		{ 5.638, -0.827, -0.49 },
		{ 5.973, -0.615, -0.395 },
		{ 6.301, -0.716, -0.408 },
		{ 6.614, -0.545, -0.309 },
		{ 6.901, -0.37, -0.282 },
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
		p.line(13, sign * 0.345, 5.854, sign * 0.059, 5.465, 0.105, BLUE)
	end
	p.line(15, -1.172, 1.749, 1.202, 1.749, 0.039, BRASS)
	p.disc(15, 0.02, 4.589, 0.115, BLUE)
	p.disc(16, 0.02, 4.589, 0.07, PEARL)
	for n = -4, 4 do
		p.disc(15, n * 0.077, 5.604 + n * n * 0.019, 0.032, PEARL)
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
local function draw(index: number, p: Brush)
	Faces.draw(index, p)
	HAIR[index](p)
	SERIES[index](p)
end

return table.freeze({ titles = TITLES, names = NAMES, mount = MOUNT, draw = draw })
