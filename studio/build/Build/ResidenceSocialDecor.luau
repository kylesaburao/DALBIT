--!strict
-- Soft goods and loose objects shared by the residence sitting groups.
-- Footprint centres, supports and offsets use upper GUST metres.
local Form = require("./Residence93Form")
local N = require("./ResidenceNative")
local Furniture = require("./ResidenceFurniture")
local floor = require("./ResidenceFloorsPlan").top
local P, D, S = N.P, N.Kit.Detail, N.MetresPerStud
local DECOR = table.freeze({ decor = true })
local BOTH = table.freeze({ -1, 1 })
local RUG_TOP = floor + 0.012
local function collection(fitted: boolean)
	local F = if fitted then Furniture.fitted else Furniture
	local Decor = { rugTop = RUG_TOP }

	-- Flat, butted bands. Each long edge runs through both corners, each short
	-- edge terminates at the inside of the long edges. No stacked cloth faces.
	function Decor.rug(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		cloth: N.Finish,
		edge: N.Finish
	): Model
		local m = N.model(parent, "BoundRug")
		if fitted then
			local w, d = width, depth
			local r = math.min(0.38, width / 3, depth / 3)
			for i, inset in { 0.095, 0.065, 0.028 } do
				Form.rim(m, "BoundEdge", u, v, w, d, floor, RUG_TOP, yaw, r, inset, if i == 2 then cloth else edge)
				w, d, r = w - inset * 2, d - inset * 2, r - inset
			end
			Form.rounded(m, "WovenField", u, v, w, d, floor, RUG_TOP, yaw, r, cloth, DECOR)
			return m
		end
		local function band(w: number, d: number, inset: number, finish: N.Finish)
			for _, side in BOTH do
				local a, b = F.offset(u, v, yaw, 0, side * (d - inset) / 2)
				F.surface(m, a, b, yaw, w, inset, floor, RUG_TOP, finish)
				a, b = F.offset(u, v, yaw, side * (w - inset) / 2, 0)
				F.surface(m, a, b, yaw, inset, d - 2 * inset, floor, RUG_TOP, finish)
			end
		end
		local hem, stripe, binding = 0.095, 0.065, 0.028
		band(width, depth, hem, edge)
		local w, d = width - 2 * hem, depth - 2 * hem
		band(w, d, stripe, cloth)
		w, d = w - 2 * stripe, d - 2 * stripe
		band(w, d, binding, edge)
		F.surface(m, u, v, yaw, w - 2 * binding, d - 2 * binding, floor, RUG_TOP, cloth)
		return m
	end

	-- The pressed back of each cushion meets the bolster. A woven throw
	-- follows one arm and folds down the outside, keeping the Seat exposed.
	function Decor.dress(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		places: number,
		finish: N.Finish
	)
		local m = N.model(parent, "SoftGoods")
		local arm = F.sofaArm(width, places)
		local back = D.SOFA_BACK_T * S - depth / 2
		local seat = N.Kit.Plan.SEAT_Z * S
		local top = D.SOFA_ARM_H * S
		local seam = D.SEAM_W * S
		local accent = if finish == P.OatmealLinen then P.TealVelvet else P.OatmealLinen
		local function fold(
			name: string,
			x: number,
			y: number,
			w: number,
			d: number,
			bottom: number,
			high: number,
			cloth: N.Finish
		)
			local a, b = F.offset(u, v, yaw, x, y)
			if fitted then
				local h = high - bottom
				local yz = w < d
				local front = N.cf(a, b, (bottom + high) / 2, yaw + (if yz then 90 else 0))
					* CFrame.Angles(math.pi / 2, 0, 0)
				local across = if yz then d else w
				Form.place(
					m,
					name,
					front,
					across,
					h,
					if yz then w else d,
					math.min(0.087, across * 0.49, h * 0.49),
					cloth,
					DECOR
				)
				return
			end
			N.boxAt(m, name, a, b, (bottom + high) / 2, w, d, high - bottom, yaw, cloth, DECOR)
		end
		for _, side in BOTH do
			local x = side * (width / 2 - arm - 0.26)
			local high = seat + 0.48 + side * seam
			fold("Pillow", x, back + 0.052, 0.46, 0.104, seat, high, accent)
			fold("Welt", x, back + 0.11, 0.47, 0.012, seat, high + 0.005, P.CognacLeather)
			fold("PillowFace", x, back + 0.15, 0.44, 0.068, seat + 0.01, high - 0.01, accent)
			fold(
				"Button",
				x,
				back + 0.19,
				seam,
				0.012,
				(high + seat - seam) / 2,
				(high + seat + seam) / 2,
				P.CognacLeather
			)
		end
		local drop = top - 0.34
		local x = width / 2
		local d = math.min(0.55, depth / 2)
		fold("Throw", x - arm / 2, 0, arm, d, top, top + seam, accent)
		fold("Return", x + seam / 2, 0, seam, d, drop + seam * 2, top + seam, accent)
		fold(
			"Selvedge",
			x + seam / 2,
			0,
			seam,
			d,
			drop + seam,
			drop + seam * 2,
			if fitted then P.CharcoalWool else P.Oxblood
		)
		fold("Hem", x + seam / 2, 0, seam, d, drop, drop + seam, accent)
		if fitted then
			for i = -4, 4 do
				local a, b = F.offset(u, v, yaw, x + seam / 2, i * d / 10)
				local c, e = F.offset(u, v, yaw, x + seam, i * d / 10 + seam * 0.38)
				N.tube(m, "Tassel", a, b, drop, c, e, drop - 0.048, seam / 3, accent, DECOR)
			end
		end
	end

	function Decor.sofa(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		places: number,
		finish: N.Finish
	): Model
		local m = F.sofa(parent, u, v, yaw, width, depth, places, finish)
		Decor.dress(m, u, v, yaw, width, depth, places, finish)
		return m
	end

	function Decor.book(parent: Instance, u: number, v: number, yaw: number, bottom: number, cover: N.Finish): number
		local m = N.model(parent, "Monograph")
		local board = 0.008
		local top = bottom + 0.046
		if fitted then
			for _, z in { bottom, top - board } do
				Form.rounded(m, "ClothCover", u, v, 0.24, 0.32, z, z + board, yaw, 0.012, cover, DECOR)
			end
			Form.rounded(m, "Vellum", u, v, 0.224, 0.306, bottom + board, top - board, yaw, 0.007, P.Ceramic, DECOR)
			local a, b = F.offset(u, v, yaw, -0.114, -0.15)
			local c, e = F.offset(u, v, yaw, -0.114, 0.15)
			N.tube(m, "Spine", a, b, bottom + 0.023, c, e, bottom + 0.023, 0.016, cover, DECOR)
			a, b = F.offset(u, v, yaw, 0.029, -0.161)
			Form.rounded(
				m,
				"Ribbon",
				a,
				b,
				0.021,
				0.033,
				bottom + 0.018,
				bottom + 0.022,
				yaw,
				0.005,
				P.CognacLeather,
				DECOR
			)
			return top
		end
		F.surface(m, u, v, yaw, 0.24, 0.32, bottom, bottom + board, cover)
		F.surface(m, u, v, yaw, 0.224, 0.306, bottom + board, top - board, P.Ceramic)
		F.surface(m, u, v, yaw, 0.24, 0.32, top - board, top, cover)
		local a, b = F.offset(u, v, yaw, -0.116, 0)
		F.surface(m, a, b, yaw, board, 0.32, bottom + board, top - board, cover)
		return top
	end

	function Decor.tumbler(parent: Instance, u: number, v: number, bottom: number)
		local m = N.model(parent, "Tumbler")
		N.cylinder(m, "Base", u, v, bottom, bottom + 0.02, 0.05, P.SmokedBronze, DECOR)
		if fitted then
			Form.bowl(m, "Crystal", u, v, 0.1, 0.1, bottom + 0.02, bottom + 0.118, 0, 0.05, 0.006, P.Glass)
			Form.rim(m, "Lip", u, v, 0.1, 0.1, bottom + 0.118, bottom + 0.126, 0, 0.05, 0.006, P.Brass)
			return
		end
		N.cylinder(m, "Crystal", u, v, bottom + 0.02, bottom + 0.118, 0.05, P.Glass, DECOR)
		N.cylinder(m, "Lip", u, v, bottom + 0.118, bottom + 0.126, 0.05, P.Brass, DECOR)
	end
	return table.freeze(Decor)
end

-- R031 constructors preserve their original installation. The current fit-out
-- uses the same dimensions and seating contract with sculpted stock.
local original = collection(false)
return table.freeze({
	rug = original.rug,
	dress = original.dress,
	sofa = original.sofa,
	book = original.book,
	tumbler = original.tumbler,
	rugTop = original.rugTop,
	fitted = collection(true),
})
