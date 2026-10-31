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

-- A ridge's height (0 to 1) at s (0 to 1 along the whole painting): INK_PEAKS soft peaks, fixed by the seed.
local function ridge(seed, base, amp)
	local rng = Random.new(seed)
	local terms = {}
	for _ = 1, D.INK_PEAKS do
		table.insert(terms, {
			rng:NextNumber(D.INK_PEAK_AMP[1], D.INK_PEAK_AMP[2]),
			rng:NextNumber(D.INK_PEAK_FREQ[1], D.INK_PEAK_FREQ[2]),
			rng:NextNumber(0, 2 * math.pi),
		})
	end
	return function(s)
		local h = 0
		for _, t in terms do
			h += t[1] * math.sin(t[2] * math.pi * s + t[3])
		end
		return base + amp * h / D.INK_PEAKS
	end
end

-- A landscape across [s0, s1] of a painting (s0, s1 the plane's share of its whole width, 0 to 1), the plane's
-- height its whole height: the ranges of INK_RANGES (far peaks in pale wash, a band of mist, the near hills in heavier
-- ink), pines in the darkest on the near slopes, and the moon (달빛) in the empty sky when spec.moon {s, b} falls in
-- this share. spec: seed; tall (a hanging scroll's shape of the ranges, else the screen's). Each range is drawn as the
-- ink painters' vertical texture strokes from its ridge down, every INK_STEP, each shorter toward the mist.
function Ink.landscape(m, plane, paper, s0, s1, spec)
	local paint = Ink.painter(m, plane, paper)
	local W, H = plane.width, plane.height
	local margin = D.INK_MARGIN
	local lo, hi = D.INK_RIDGE_CLAMP[1], D.INK_RIDGE_CLAMP[2]
	local function s2a(s)
		return (s - s0) / (s1 - s0) * W
	end
	if spec.moon and spec.moon.s >= s0 and spec.moon.s <= s1 then
		paint.layer(A.Moon)
		paint.dot(s2a(spec.moon.s), spec.moon.b * H, D.INK_MOON_R)
	end
	local ridges = {}
	for i, r in D.INK_RANGES do
		local shape = if spec.tall then r.tall else r.wide
		local seed = spec.seed + i - 1
		local h = ridge(seed, shape[1], shape[2])
		ridges[i] = h
		paint.layer(r.k)
		local a = margin
		while a <= W - margin do
			local s = s0 + a / W * (s1 - s0)
			local top = math.clamp(h(s), lo, hi) * H
			local swing = math.abs(math.sin(D.INK_FALL_FREQ * s + seed))
			local fall = r.fall * H * (1 - D.INK_FALL_VARY + D.INK_FALL_VARY * swing)
			paint.stroke(a, top, a, math.max(margin, top - fall), D.INK_W)
			a += D.INK_STEP
		end
	end
	-- pines on the near hills: a trunk and tiers of needles, fixed by the seed
	paint.layer(1)
	local rng = Random.new(spec.seed + #D.INK_RANGES)
	local near = ridges[#ridges]
	local tiers = D.INK_PINE_TIERS
	for _ = 1, spec.pines or 2 do
		local s = rng:NextNumber(D.INK_PINE_S[1], D.INK_PINE_S[2])
		if s >= s0 and s <= s1 then
			local a, b = s2a(s), math.clamp(near(s), lo, hi) * H
			local th = D.INK_PINE_H * rng:NextNumber(D.INK_PINE_VARY[1], D.INK_PINE_VARY[2])
			paint.stroke(a, b - D.INK_PINE_H * D.INK_PINE_ROOT, a + D.INK_W, b + th, D.INK_W)
			for t = 1, tiers do
				local z = b + th * t / (tiers + 1)
				local half = D.INK_PINE_SPAN * (1 - t / (tiers + 1)) / 2
				paint.stroke(a - half, z, a + half, z + D.INK_W, D.INK_W)
			end
		end
	end
end

-- ---------------------------------------------------------------- Hangul
-- A syllable's jamo in Unicode's order (a syllable's code is 0xAC00 + (initial * 21 + vowel) * 28 + final).
local INITIALS = { "ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ",
	"ㅍ", "ㅎ" }
local VOWELS = { "ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅘ", "ㅙ", "ㅚ", "ㅛ", "ㅜ", "ㅝ", "ㅞ", "ㅟ", "ㅠ",
	"ㅡ", "ㅢ", "ㅣ" }
local FINALS = { "", "ㄱ", "ㄲ", "ㄳ", "ㄴ", "ㄵ", "ㄶ", "ㄷ", "ㄹ", "ㄺ", "ㄻ", "ㄼ", "ㄽ", "ㄾ", "ㄿ", "ㅀ", "ㅁ", "ㅂ",
	"ㅄ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ" }
local HANGUL_BASE, VOWEL_N, FINAL_N = 0xAC00, #VOWELS, #FINALS

-- doubled consonants and final clusters: two jamo side by side in the jamo's box
local PAIRS = {
	["ㄲ"] = { "ㄱ", "ㄱ" }, ["ㄸ"] = { "ㄷ", "ㄷ" }, ["ㅃ"] = { "ㅂ", "ㅂ" }, ["ㅆ"] = { "ㅅ", "ㅅ" }, ["ㅉ"] = { "ㅈ", "ㅈ" },
	["ㄳ"] = { "ㄱ", "ㅅ" }, ["ㄵ"] = { "ㄴ", "ㅈ" }, ["ㄺ"] = { "ㄹ", "ㄱ" }, ["ㄻ"] = { "ㄹ", "ㅁ" }, ["ㄼ"] = { "ㄹ", "ㅂ" },
	["ㄽ"] = { "ㄹ", "ㅅ" }, ["ㅄ"] = { "ㅂ", "ㅅ" },
}
local PAIR_GAP = 0.08 -- the gap between a pair's halves, a share of the box's width

-- Each jamo's brush strokes in its unit box (a to the right, b up, 0 to 1): { a0, b0, a1, b1 } a straight stroke (the
-- level ones rising a little to the right, as a brush draws them); { ring = { a, b, r } } ㅇ's ring.
local JAMO = {
	["ㄱ"] = { { 0.1, 0.86, 0.85, 0.88 }, { 0.85, 0.88, 0.72, 0.08 } },
	["ㄴ"] = { { 0.15, 0.9, 0.15, 0.15 }, { 0.15, 0.15, 0.9, 0.17 } },
	["ㄷ"] = { { 0.15, 0.86, 0.85, 0.88 }, { 0.15, 0.86, 0.15, 0.14 }, { 0.15, 0.14, 0.9, 0.16 } },
	["ㄹ"] = {
		{ 0.15, 0.88, 0.82, 0.9 }, { 0.82, 0.9, 0.82, 0.52 }, { 0.15, 0.5, 0.82, 0.52 }, { 0.15, 0.5, 0.15, 0.12 },
		{ 0.15, 0.12, 0.9, 0.14 },
	},
	["ㅁ"] = { { 0.15, 0.88, 0.15, 0.12 }, { 0.15, 0.88, 0.85, 0.9 }, { 0.85, 0.9, 0.85, 0.12 }, { 0.15, 0.12, 0.85, 0.12 } },
	["ㅂ"] = { { 0.18, 0.92, 0.18, 0.1 }, { 0.82, 0.92, 0.82, 0.1 }, { 0.18, 0.5, 0.82, 0.52 }, { 0.18, 0.1, 0.82, 0.1 } },
	["ㅅ"] = { { 0.5, 0.9, 0.12, 0.1 }, { 0.45, 0.6, 0.88, 0.1 } },
	["ㅇ"] = { { ring = { 0.5, 0.5, 0.38 } } },
	["ㅈ"] = { { 0.15, 0.88, 0.85, 0.9 }, { 0.5, 0.88, 0.12, 0.1 }, { 0.48, 0.55, 0.88, 0.1 } },
	["ㅊ"] = { { 0.5, 1, 0.5, 0.8 }, { 0.18, 0.72, 0.82, 0.74 }, { 0.5, 0.66, 0.12, 0.04 }, { 0.47, 0.42, 0.88, 0.04 } },
	["ㅏ"] = { { 0.35, 0.98, 0.35, 0.02 }, { 0.35, 0.52, 0.8, 0.54 } },
	["ㅓ"] = { { 0.65, 0.98, 0.65, 0.02 }, { 0.2, 0.52, 0.65, 0.54 } },
	["ㅐ"] = { { 0.25, 0.92, 0.25, 0.08 }, { 0.25, 0.52, 0.6, 0.53 }, { 0.75, 0.98, 0.75, 0.02 } },
	["ㅔ"] = { { 0.55, 0.92, 0.55, 0.08 }, { 0.15, 0.52, 0.55, 0.53 }, { 0.82, 0.98, 0.82, 0.02 } },
	["ㅣ"] = { { 0.5, 0.98, 0.5, 0.02 } },
	["ㅡ"] = { { 0.05, 0.5, 0.95, 0.53 } },
	["ㅗ"] = { { 0.5, 0.88, 0.5, 0.46 }, { 0.05, 0.44, 0.95, 0.46 } },
	["ㅜ"] = { { 0.05, 0.62, 0.95, 0.64 }, { 0.5, 0.62, 0.5, 0.08 } },
}
-- a vowel standing beside the initial (the rest lie under it)
local UPRIGHT = { ["ㅏ"] = true, ["ㅐ"] = true, ["ㅓ"] = true, ["ㅔ"] = true, ["ㅣ"] = true }

-- Where a syllable's jamo sit in its cell (a0, b0, a1, b1, shares of the cell), by the vowel's stance and whether it
-- has a final.
local LAYOUT = {
	upright = { initial = { 0, 0.08, 0.6, 0.92 }, vowel = { 0.55, 0, 1, 1 } },
	uprightFinal = { initial = { 0, 0.5, 0.6, 1 }, vowel = { 0.55, 0.42, 1, 1 }, final = { 0.08, 0, 0.92, 0.38 } },
	under = { initial = { 0.15, 0.42, 0.85, 1 }, vowel = { 0, 0.05, 1, 0.42 } },
	underFinal = { initial = { 0.1, 0.6, 0.9, 1 }, vowel = { 0, 0.38, 1, 0.6 }, final = { 0.15, 0, 0.85, 0.34 } },
}

-- The syllables of a line of Hangul, each { initial, vowel, final? } (jamo); anything else is an error.
function Ink.syllables(text)
	local out = {}
	for _, code in utf8.codes(text) do
		local i = code - HANGUL_BASE
		assert(i >= 0 and i < #INITIALS * VOWEL_N * FINAL_N, "Ink: not a Hangul syllable in " .. text)
		local f = i % FINAL_N
		local v = (i // FINAL_N) % VOWEL_N
		local c = i // (FINAL_N * VOWEL_N)
		table.insert(out, { INITIALS[c + 1], VOWELS[v + 1], if f > 0 then FINALS[f + 1] else nil })
	end
	return out
end

-- Draws jamo j into the box { a0, b0, a1, b1 } (the plane's units) with paint, its strokes w wide.
local function jamo(paint, j, box, w)
	local pair = PAIRS[j]
	if pair then
		local mid = (box[1] + box[3]) / 2
		local gap = (box[3] - box[1]) * PAIR_GAP / 2
		jamo(paint, pair[1], { box[1], box[2], mid - gap, box[4] }, w)
		jamo(paint, pair[2], { mid + gap, box[2], box[3], box[4] }, w)
		return
	end
	local shape = JAMO[j]
	assert(shape, "Ink: no strokes for the jamo " .. j)
	local bw, bh = box[3] - box[1], box[4] - box[2]
	local function pt(a, b)
		return box[1] + a * bw, box[2] + b * bh
	end
	for _, s in shape do
		if s.ring then
			local n = D.INK_RING_CHORDS
			for k = 0, n - 1 do
				local t0, t1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
				local a0, b0 = pt(s.ring[1] + s.ring[3] * math.cos(t0), s.ring[2] + s.ring[3] * math.sin(t0))
				local a1, b1 = pt(s.ring[1] + s.ring[3] * math.cos(t1), s.ring[2] + s.ring[3] * math.sin(t1))
				paint.stroke(a0, b0, a1, b1, w)
			end
		else
			local a0, b0 = pt(s[1], s[2])
			local a1, b1 = pt(s[3], s[4])
			paint.stroke(a0, b0, a1, b1, w)
		end
	end
end

-- Calligraphy down the middle of the plane: spec.text (Hangul), one syllable a cell in a column read top to bottom,
-- each built from its jamo's strokes (JAMO, placed by LAYOUT) in the darkest ink; and a seal (낙관) under them to the
-- left, in the seal's red.
function Ink.calligraphy(m, plane, paper, spec)
	local paint = Ink.painter(m, plane, paper)
	local W, H = plane.width, plane.height
	local syl = Ink.syllables(spec.text)
	local n = #syl
	local pitch = D.INK_CELL_PITCH
	local cell = math.min(W * D.INK_CELL_W, (H - 2 * D.INK_MARGIN - D.INK_SEAL) / (n * pitch))
	local x0 = (W - cell) / 2
	local w = D.INK_HANGUL_W
	paint.layer(1)
	for i, s in syl do
		local yTop = H - D.INK_MARGIN - (i - 1) * cell * pitch
		local lay = LAYOUT[(if UPRIGHT[s[2]] then "upright" else "under") .. (if s[3] then "Final" else "")]
		local function box(r)
			return { x0 + r[1] * cell, yTop - cell + r[2] * cell, x0 + r[3] * cell, yTop - cell + r[4] * cell }
		end
		jamo(paint, s[1], box(lay.initial), w)
		jamo(paint, s[2], box(lay.vowel), w)
		if s[3] then
			jamo(paint, s[3], box(lay.final), w)
		end
	end
	paint.layer(P.Oxblood[2])
	local sq = D.INK_SEAL
	local sh = sq * D.INK_SEAL_H
	local sb = H - D.INK_MARGIN - n * cell * pitch - sh / 2
	-- a stroke's round ends add its width to its length: sq across, sh high
	paint.stroke(x0 - (sq - sh) / 2, sb, x0 + (sq - sh) / 2, sb, sh)
end

return Ink
