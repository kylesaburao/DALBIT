-- Ink paintings from parts (brief 21: HWA lower's hanging scrolls and its art screen), in the language of the Sky
-- Garden's ceiling (Kit.SkyArt: the ink K laid over the paper at the ink steps' coverages, the moon's gold), painted
-- as thin strokes on a flat face.
-- A plane is {origin, u, n, width, height}: origin the face's lower-left corner seen from the front (world), u the
-- world unit to the right along the face, n the world unit out of it; a stroke's (a, b) is a along u from 0 to width
-- and b up from 0 to height. Each layer of a painting lies INK_T further out than the one under it, so strokes of
-- different inks never share a plane; strokes in one layer share one ink.
-- Mirror of studio/build/Build/Ink.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local P, D, A = Kit.Palette, Kit.Detail, Kit.SkyArt

local Ink = {}

local UP = Vector3.yAxis
local INK_BASE = P.Hood -- the strokes' material: matte, its colour each stroke's ink

-- The ink at step k (Kit.SkyArt Ink1..Ink6, darkest first) over the paper colour `paper`.
function Ink.colour(paper, k)
	local t, K = A["Ink" .. k], A.K
	return Color3.new(paper.R + (K.R - paper.R) * t, paper.G + (K.G - paper.G) * t, paper.B + (K.B - paper.B) * t)
end

-- A painter on `plane` into model m, its strokes over the paper colour `paper`. layer(k) starts a new layer at ink
-- step k (or an explicit Color3); stroke(a0, b0, a1, b1, w) lays a straight stroke w wide in it; dot(a, b, r) a round
-- dot of radius r.
function Ink.painter(m, plane, paper)
	local depth, colour = 0, nil
	local self = {}
	function self.layer(k)
		depth += 1
		colour = if type(k) == "number" then Ink.colour(paper, k) else k
	end
	local function at(a, b, off)
		return plane.origin + plane.u * a + UP * b + plane.n * off
	end
	function self.stroke(a0, b0, a1, b1, w)
		local p0, p1 = at(a0, b0, 0), at(a1, b1, 0)
		local d = p1 - p0
		local len = d.Magnitude
		if len < D.INK_MIN then
			return nil
		end
		local x = d.Unit
		local off = (depth - 1 / 2) * D.INK_T
		local p = Instance.new("Part")
		p.Name = "InkStroke"
		p.Size = Vector3.new(len + w, w, D.INK_T)
		p.CFrame = CFrame.fromMatrix((p0 + p1) / 2 + plane.n * off, x, plane.n:Cross(x), plane.n)
		Kit.finish(p, INK_BASE, { decor = true, color = colour, CastShadow = false })
		p.Parent = m
		return p
	end
	function self.dot(a, b, r)
		local p = Instance.new("Part")
		p.Name = "InkDot"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(D.INK_T, 2 * r, 2 * r)
		local c = at(a, b, (depth - 1 / 2) * D.INK_T)
		p.CFrame = CFrame.fromMatrix(c, plane.n, UP, plane.n:Cross(UP))
		Kit.finish(p, INK_BASE, { decor = true, color = colour, CastShadow = false })
		p.Parent = m
		return p
	end
	return self
end

-- A ridge's height (0 to 1) at s (0 to 1 along the whole painting): a few soft peaks, fixed by the seed.
local function ridge(seed, base, amp, peaks)
	local rng = Random.new(seed)
	local terms = {}
	for _ = 1, peaks do
		table.insert(terms, { rng:NextNumber(0.6, 1), rng:NextNumber(1.5, 4.5), rng:NextNumber(0, 2 * math.pi) })
	end
	return function(s)
		local h = 0
		for _, t in terms do
			h += t[1] * math.sin(t[2] * math.pi * s + t[3])
		end
		return base + amp * h / peaks
	end
end

-- A landscape across [s0, s1] of a painting (s0, s1 the plane's share of its whole width, 0 to 1), the plane's
-- height its whole height: far peaks in pale wash, a band of mist, the near hills in heavier ink, pines in the
-- darkest on the near slopes, and the moon (달빛) in the empty sky when spec.moon {s, b} falls in this share.
-- spec: seed; tall (a hanging scroll: one high peak, the hills low). Each range is drawn as the ink painters'
-- vertical texture strokes from its ridge down, every INK_STEP, each shorter toward the mist.
function Ink.landscape(m, plane, paper, s0, s1, spec)
	local paint = Ink.painter(m, plane, paper)
	local W, H = plane.width, plane.height
	local tall = spec.tall
	local ranges = {
		{ k = 6, base = tall and 0.72 or 0.66, amp = tall and 0.22 or 0.12, fall = 0.28, seed = spec.seed },
		{ k = 4, base = tall and 0.42 or 0.44, amp = tall and 0.12 or 0.1, fall = 0.2, seed = spec.seed + 1 },
		{ k = 2, base = tall and 0.2 or 0.24, amp = 0.08, fall = 0.14, seed = spec.seed + 2 },
	}
	local margin = D.INK_MARGIN
	local function s2a(s)
		return (s - s0) / (s1 - s0) * W
	end
	if spec.moon and spec.moon.s >= s0 and spec.moon.s <= s1 then
		paint.layer(A.Moon)
		paint.dot(s2a(spec.moon.s), spec.moon.b * H, D.INK_MOON_R)
	end
	for _, r in ranges do
		paint.layer(r.k)
		local h = ridge(r.seed, r.base, r.amp, 3)
		local a = margin
		while a <= W - margin do
			local s = s0 + a / W * (s1 - s0)
			local top = math.clamp(h(s), 0.05, 0.95) * H
			local fall = r.fall * H * (0.6 + 0.4 * math.abs(math.sin(37 * s + r.seed)))
			paint.stroke(a, top, a, math.max(margin, top - fall), D.INK_W)
			a += D.INK_STEP
		end
	end
	-- pines on the near hills: a trunk and tiers of needles, fixed by the seed
	paint.layer(1)
	local rng = Random.new(spec.seed + 3)
	local near = ridge(spec.seed + 2, ranges[3].base, ranges[3].amp, 3)
	for _ = 1, spec.pines or 2 do
		local s = rng:NextNumber(0.1, 0.9)
		if s >= s0 and s <= s1 then
			local a, b = s2a(s), near(s) * H
			local th = D.INK_PINE_H * rng:NextNumber(0.8, 1.2)
			paint.stroke(a, b - D.INK_PINE_H / 4, a + D.INK_W, b + th, D.INK_W)
			for t = 1, D.INK_PINE_TIERS do
				local z = b + th * t / (D.INK_PINE_TIERS + 1)
				local half = D.INK_PINE_SPAN * (1 - t / (D.INK_PINE_TIERS + 1)) / 2
				paint.stroke(a - half, z, a + half, z + D.INK_W, D.INK_W)
			end
		end
	end
end

-- Calligraphy down the middle of the plane: chars characters in one column, each five to eight brush strokes
-- (mostly level and upright, some falling left and right, a dot) on a 3 by 3 grid fixed by the seed, in the darkest ink; and a seal (낙관)
-- under them to the left, in the seal's red.
function Ink.calligraphy(m, plane, paper, spec)
	local paint = Ink.painter(m, plane, paper)
	local W, H = plane.width, plane.height
	local n = spec.chars
	local cell = math.min(W * 0.55, (H - 2 * D.INK_MARGIN) / (n + 1))
	local x0 = (W - cell) / 2
	local rng = Random.new(spec.seed)
	paint.layer(1)
	local g = cell / 2
	local w = D.INK_W * 1.4
	for i = 1, n do
		local yTop = H - D.INK_MARGIN - (i - 1) * cell * 1.15
		local cx, cy = x0 + g, yTop - g
		-- a character's strokes: mostly level and upright ones (as hanja and hangul are built), a few falling ones
		-- and a dot, each on the 3 by 3 grid; a level one short or long, an upright one through a third or the whole
		local strokes = rng:NextInteger(5, 8)
		for _ = 1, strokes do
			local r = rng:NextNumber()
			local u, v = rng:NextInteger(-1, 1) * g / 2, rng:NextInteger(-1, 1) * g / 2
			if r < 0.4 then
				local half = g * (rng:NextNumber() < 0.5 and 0.45 or 0.85)
				paint.stroke(cx + u / 2 - half, cy + v, cx + u / 2 + half, cy + v + g * 0.04, w)
			elseif r < 0.7 then
				local top, bottom = cy + g * 0.85, cy - g * 0.85
				if rng:NextNumber() < 0.5 then
					top, bottom = cy + v + g * 0.4, cy + v - g * 0.4
				end
				paint.stroke(cx + u, top, cx + u, bottom, w)
			elseif r < 0.8 then
				paint.stroke(cx + u, cy + g * 0.4, cx + u - g * 0.55, cy - g * 0.75, w)
			elseif r < 0.9 then
				paint.stroke(cx + u, cy + g * 0.1, cx + u + g * 0.6, cy - g * 0.75, w)
			else
				paint.stroke(cx + u, cy + v + g * 0.12, cx + u + g * 0.12, cy + v - g * 0.08, w * 1.3)
			end
		end
	end
	paint.layer(P.Oxblood[2])
	local sq = D.INK_SEAL
	local sb = H - D.INK_MARGIN - n * cell * 1.15 - sq
	paint.stroke(x0 - sq / 5, sb, x0 + sq / 5, sb, sq * 0.6) -- sq across (its length and its round ends), 0.6 sq high
end

return Ink
