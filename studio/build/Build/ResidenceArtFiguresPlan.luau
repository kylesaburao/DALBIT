--!strict
-- Coordinates are metres from the panel centre and
-- the floor line. Each numbered leaf is a separate plane toward the glass.
local TITLES = table.freeze({ "Commuter", "Concert", "November", "Opening" })
local NAMES = table.freeze({ portrait = "Portrait", opal = "Opal", inlay = "Inlay" })
local BUN = table.freeze({ 7.02, 6.62, 6.79, 7.1 })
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
})

export type Profile = { { number } }
export type Brush = {
	sheet: (number, Profile, string) -> (),
	disc: (number, number, number, number, string) -> (),
	line: (number, number, number, number, number, number, string) -> (),
}

local INK, SLATE, BRONZE = "Hood", "BlackStone", "Fin"
local BRASS, PEARL, SKIN = "Brass", "Ceramic", "Stone"
local JADE, RED, BLUE, WOOL = "TealVelvet", "Oxblood", "RoyalVelvet", "CharcoalWool"
local CLOTH = table.freeze({ JADE, BLUE, RED, JADE })
local LOOK = table.freeze({ 0.012, 0.025, -0.008, 0.005 })
local SMILE = table.freeze({ 0.004, 0.024, -0.012, 0.035 })

local function face(p: Brush, i: number)
	p.sheet(13, { { 5.99, -0.16, 0.105 }, { 6.25, -0.1, 0.08 }, { 6.51, -0.12, 0.125 } }, BRONZE)
	p.line(14, 0.065, 6.02, 0.033, 6.28, 0.038, BRASS)
	p.sheet(15, {
		{ 6.295, 0.1, 0.227 },
		{ 6.37, 0.012, 0.255 },
		{ 6.48, -0.05, 0.293 },
		{ 6.535, -0.05, 0.37 },
		{ 6.72, 0.018, 0.275 },
		{ 6.89, 0.13, 0.24 },
	}, BRASS)
	p.sheet(16, {
		{ 6.322, 0.129, 0.214 },
		{ 6.43, 0.072, 0.24 },
		{ 6.55, 0.064, 0.28 },
		{ 6.61, 0.093, 0.26 },
		{ 6.822, 0.17, 0.235 },
	}, SKIN)
	p.disc(16, -0.049, 6.585, 0.075, SKIN)
	p.disc(17, -0.058, 6.593, 0.043, BRONZE)
	p.disc(18, -0.07, 6.54, 0.039, PEARL)
	p.line(17, 0.289, 6.529, 0.323, 6.519, 0.019, BRONZE)
	local gaze, smile = LOOK[i], SMILE[i]
	p.line(17, 0.066, 6.764, 0.176, 6.798 + gaze, 0.027, INK)
	p.line(18, 0.17, 6.798 + gaze, 0.251, 6.774, 0.034, INK)
	p.line(17, 0.122, 6.663, 0.253, 6.665 + gaze, 0.062, PEARL)
	p.disc(18, 0.218, 6.664 + gaze, 0.034, INK)
	p.line(19, 0.083, 6.711, 0.176, 6.698 + gaze, 0.024, INK)
	p.line(20, 0.17, 6.7 + gaze, 0.263, 6.681 + gaze, 0.023, INK)
	p.disc(21, 0.229, 6.671 + gaze, 0.01, PEARL)
	p.line(17, 0.154, 6.411 + smile, 0.277, 6.43, 0.035, RED)
	p.line(18, 0.194, 6.405, 0.257, 6.403, 0.019, BRONZE)
	p.line(19, 0.19, 6.419 + smile / 2, 0.269, 6.42, 0.015, INK)
end

local function hair(p: Brush, i: number)
	local h, ribbon = BUN[i], CLOTH[i]
	p.disc(13, -0.365, h, 0.173, BRONZE)
	p.disc(14, -0.342, h + 0.02, 0.154, INK)
	p.disc(15, -0.38, h, 0.094, SLATE)
	p.line(19, -0.62, h + 0.145, -0.165, h - 0.095, 0.027, BRASS)
	p.disc(20, -0.59, h + 0.13, 0.069, ribbon)
	p.disc(21, -0.59, h + 0.13, 0.028, PEARL)
	for n = 0, 2 do
		local y = 7.093 - n * 0.076
		p.line(16, -0.31, y - 0.137, -0.073, y, 0.034, SLATE)
		p.line(17, -0.078, y, 0.145, y - 0.057, 0.021, BRONZE)
	end
	p.line(19, 0.125, 6.927, -0.077, 6.76, 0.065, INK)
	p.line(20, -0.064, 6.778, 0.019, 6.566, 0.033, INK)
	p.line(19, -0.072, 6.505, -0.111, 6.266, 0.018, BRASS)
	p.disc(20, -0.109, 6.284, 0.046, ribbon)
	p.disc(21, -0.103, 6.292, 0.019, PEARL)
end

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
		local x = -1.95 + n * 0.142
		p.line(13, x, 1.21, x, 5.126, 0.048, JADE)
		p.line(14, x, 5.11, x + 0.83, 6.24, 0.048, JADE)
	end
	for _, y in { 1.85, 3.36, 4.81 } do
		p.disc(15, -1.808, y, 0.115, BRASS)
		p.disc(16, -1.808, y, 0.063, PEARL)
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
			local top = 3.08 + rank * 0.736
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
	hand(p, 0.055, 4.543, 1.543)
	hand(p, 0.852, 3.638, 0.303)
	for n = 0, 2 do
		p.line(22, -0.485 + n * 0.071, 6.649, -0.534 + n * 0.071, 6.881, 0.028, PEARL)
	end
	p.line(23, -0.584, 6.858, -0.327, 6.858, 0.083, BLUE)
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
	p.line(15, -0.272, 6.511, -0.727, 6.324, 0.053, INK)
	p.line(16, -0.715, 6.321, -0.967, 6.433, 0.032, INK)
	p.line(18, -0.39, 6.372, -0.793, 6.249, 0.028, BRONZE)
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
	camellia(p, -0.496, 7.175, 0.092)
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
	p.line(17, -0.819, 5.457, -0.587, 5.621, 0.048, BRASS)
end

local SERIES = table.freeze({ commuter, concert, november, opening })
local function draw(index: number, p: Brush)
	face(p, index)
	hair(p, index)
	SERIES[index](p)
end

return table.freeze({ titles = TITLES, names = NAMES, mount = MOUNT, bun = BUN, draw = draw })
