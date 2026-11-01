--!strict
-- Oak raft and soffit constructors: the floating oak-slat raft with its hidden light
-- carriers, and the portal's oak-slat soffit with its recessed light lines.
-- Plan rects are {x0, y0, x1, y1}; slats run north-south. Rafts and soffits are structure,
-- locked (Kit.structural); their light carriers are not.
-- Mirror of studio/build/Build/Raft.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Surfaces = require(script.Parent.Surfaces)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Raft = {}

type Rect = Surfaces.Rect

local SLAT_W = Plan.SLAT_PITCH / 2

-- Slat centres origin + i * SLAT_PITCH whose whole slat lies within lo..hi.
local function slatCentres(origin: number, lo: number, hi: number): { number }
	local out = {}
	local i = math.ceil((lo + SLAT_W / 2 - origin) / Plan.SLAT_PITCH)
	local c = origin + i * Plan.SLAT_PITCH
	while c + SLAT_W / 2 <= hi do
		table.insert(out, c)
		c += Plan.SLAT_PITCH
	end
	return out
end

local function inner(r: Rect): Rect
	local f = D.FASCIA_T
	return { r[1] + f, r[2] + f, r[3] - f, r[4] - f }
end

-- rect grown by d on every side.
local function grow(r: Rect, d: number): Rect
	return { r[1] - d, r[2] - d, r[3] + d, r[4] + d }
end

-- The raft's openings for its cut-outs: each cut-out grown by FASCIA_T (its fascia), which
-- must lie inside the raft's inner rect i; `name` labels the assertion.
local function openings(name: string, i: Rect, cutouts: { Rect }): { Rect }
	local out = {}
	for _, h in cutouts do
		local e = grow(h, D.FASCIA_T)
		assert(
			e[1] >= i[1] and e[2] >= i[2] and e[3] <= i[3] and e[4] <= i[4],
			name .. ": a cut-out and its fascia must lie inside the raft's inner rect"
		)
		table.insert(out, e)
	end
	return out
end

-- Fascia ring between hole and hole grown by FASCIA_T, from zLow to zHigh, its inner face
-- set back `back` from the hole.
local function holeFascia(m: Instance, h: Rect, zLow: number, zHigh: number, back: number)
	local e, b = grow(h, D.FASCIA_T), grow(h, back)
	Kit.box(m, "CutoutFascia_S", e[1], e[2], zLow, e[3], b[2], zHigh, P.Oak)
	Kit.box(m, "CutoutFascia_N", e[1], b[4], zLow, e[3], e[4], zHigh, P.Oak)
	Kit.box(m, "CutoutFascia_W", e[1], b[2], zLow, b[1], b[4], zHigh, P.Oak)
	Kit.box(m, "CutoutFascia_E", b[3], b[2], zLow, e[3], b[4], zHigh, P.Oak)
end

-- Raft over rect with its underside at z: fascia, slats with a brass cap SLAT_CAP long at
-- each end (G2), glow diffuser, top panel and one hanger near each corner up to zHang: a rod
-- with a turnbuckle TURNBUCKLE_RISE over the raft's top and a lock nut at each of its ends (G2). cutouts (optional): plan rects inside the
-- raft's inner rect, each with FASCIA_T to spare, left open (e.g. around a column). Each
-- has a fascia around it like the outer one, its lowest BRASS_LINE set back RECESS with a
-- brass line centred on the set-back face (the deck edge's recessed line); slats, glow
-- diffuser and top panel stop at its fascia. A hanger that would land in a cut-out moves
-- along plan x toward the raft's middle to HANGER_INSET past it.
function Raft.raft(folder: Instance, name: string, rect: Rect, z: number, zHang: number, cutoutsOpt: { Rect }?)
	local m, flush = Kit.chunk(name)
	local cutouts: { Rect } = if cutoutsOpt ~= nil then cutoutsOpt else {}
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	local f, top = D.FASCIA_T, z + Plan.RAFT_T
	local i = inner(rect)
	local holes = openings(name, i, cutouts)
	Kit.box(m, "Fascia_S", x0, y0, z, x1, y0 + f, top, P.Oak)
	Kit.box(m, "Fascia_N", x0, y1 - f, z, x1, y1, top, P.Oak)
	Kit.box(m, "Fascia_W", x0, i[2], z, x0 + f, i[4], top, P.Oak)
	Kit.box(m, "Fascia_E", x1 - f, i[2], z, x1, i[4], top, P.Oak)
	local cap = D.SLAT_CAP
	local zs = z + D.RAFT_SLAT_D
	for n, c in slatCentres(x0, i[1], i[3]) do
		for _, s in Surfaces.minus({ c - SLAT_W / 2, i[2], c + SLAT_W / 2, i[4] }, holes) do
			-- a piece too short for its two caps stays plain oak
			local c0 = if s[4] - s[2] > 2 * cap then cap else 0
			Kit.box(m, "Slat" .. n, s[1], s[2] + c0, z, s[3], s[4] - c0, zs, P.Oak, { decor = true })
			if c0 > 0 then
				Kit.box(m, "SlatCap", s[1], s[2], z, s[3], s[2] + cap, zs, P.Brass, { decor = true })
				Kit.box(m, "SlatCap", s[1], s[4] - cap, z, s[3], s[4], zs, P.Brass, { decor = true })
			end
		end
	end
	for _, r in Surfaces.minus(i, holes) do
		Kit.box(m, "GlowDiffuser", r[1], r[2], zs, r[3], r[4], zs + D.DIFFUSER_T, P.Glow, { decor = true })
		Kit.box(m, "TopPanel", r[1], r[2], top - D.TOP_PANEL_T, r[3], r[4], top, P.Oak)
	end
	local zLine = z + D.BRASS_LINE
	for _, h in cutouts do
		holeFascia(m, h, zLine, top, 0)
		holeFascia(m, h, z, zLine, D.RECESS)
		local l = grow(h, D.RECESS + D.BRASS_LINE_D / 2)
		local b = grow(h, D.RECESS - D.BRASS_LINE_D / 2)
		-- the brass line's underside COPLANAR_SET up from the raft's, so it doesn't share the fascia's
		local zb = z + D.COPLANAR_SET
		Kit.box(m, "CutoutBrass_S", l[1], l[2], zb, l[3], b[2], zLine, P.Brass, { decor = true })
		Kit.box(m, "CutoutBrass_N", l[1], b[4], zb, l[3], l[4], zLine, P.Brass, { decor = true })
		Kit.box(m, "CutoutBrass_W", l[1], b[2], zb, b[1], b[4], zLine, P.Brass, { decor = true })
		Kit.box(m, "CutoutBrass_E", b[3], b[2], zb, l[3], b[4], zLine, P.Brass, { decor = true })
	end
	local hi, hh = D.HANGER_INSET, D.HANGER / 2
	local mid = (x0 + x1) / 2
	for _, c in { { x0 + hi, y0 + hi }, { x1 - hi, y0 + hi }, { x0 + hi, y1 - hi }, { x1 - hi, y1 - hi } } do
		local hx, hy = c[1], c[2]
		for _ in cutouts do
			for _, h in cutouts do
				if hx + hh > h[1] and hx - hh < h[3] and hy + hh > h[2] and hy - hh < h[4] then
					hx = if hx < mid then h[3] + hi else h[1] - hi
				end
			end
		end
		Kit.cylinder(m, "Hanger", hx, hy, top, zHang, hh, P.Grate, { decor = true })
		local zt = top + D.TURNBUCKLE_RISE
		local tl, nh, nut = D.TURNBUCKLE_L / 2, D.TURNBUCKLE_NUT_H, D.TURNBUCKLE_NUT / 2
		Kit.cylinder(m, "Turnbuckle", hx, hy, zt - tl, zt + tl, D.TURNBUCKLE_R, P.Brass, { decor = true })
		for _, zn in { zt - tl - nh, zt + tl } do
			Kit.box(m, "TurnbuckleNut", hx - nut, hy - nut, zn, hx + nut, hy + nut, zn + nh, P.Grate, { decor = true })
		end
	end
	return Kit.structural(flush(folder))
end

-- The raft's hidden light: a downlight carrier under the glow diffuser, carrierT thick over
-- the raft's inner rect less the openings for its cut-outs (as Raft.raft takes them; one
-- carrier per remaining piece).
function Raft.raftLights(folder: Instance, name: string, rect: Rect, z: number, carrierT: number, cutouts: { Rect }?)
	local m, flush = Kit.chunk(name)
	local i = inner(rect)
	local dz = z + D.RAFT_SLAT_D
	for _, r in Surfaces.minus(i, openings(name, i, if cutouts ~= nil then cutouts else {})) do
		local down =
			Kit.box(m, "RaftDownlight", r[1], r[2], dz - carrierT, r[3], r[4], dz, P.Invisible, { decor = true })
		Kit.light(down, "RaftDown")
	end
	return flush(folder)
end

-- Oak-slat soffit hanging SLAT_DEPTH under zSoffit over rect, slats between its x edges.
function Raft.soffit(folder: Instance, name: string, rect: Rect, zSoffit: number)
	local m, flush = Kit.chunk(name)
	for _, c in slatCentres(rect[1], rect[1], rect[3]) do
		Kit.box(
			m,
			"Slat",
			c - SLAT_W / 2,
			rect[2],
			zSoffit - Plan.SLAT_DEPTH,
			c + SLAT_W / 2,
			rect[4],
			zSoffit,
			P.Oak,
			{ decor = true }
		)
	end
	return Kit.structural(flush(folder))
end

-- Soffit light lines: on every second paving joint from rect's west edge, moved half a
-- slat pitch into the gap between slats. Each line is a glow strip against the soffit
-- and a carrierT-thick carrier at the slats' underside lighting downward.
function Raft.soffitLights(folder: Instance, name: string, rect: Rect, zSoffit: number, carrierT: number)
	local m, flush = Kit.chunk(name)
	local w = D.GLOW_W / 2
	local zLow = zSoffit - Plan.SLAT_DEPTH
	local x = rect[1] + Plan.PAVING + Plan.SLAT_PITCH / 2
	while x < rect[3] do
		Kit.box(
			m,
			"Glow_" .. x,
			x - w,
			rect[2],
			zSoffit - D.DIFFUSER_T,
			x + w,
			rect[4],
			zSoffit,
			P.Glow,
			{ decor = true }
		)
		local carrier = Kit.box(
			m,
			"LightCarrier_" .. x,
			x - w,
			rect[2],
			zLow,
			x + w,
			rect[4],
			zLow + carrierT,
			P.Invisible,
			{ decor = true }
		)
		Kit.light(carrier, "Soffit")
		x += 2 * Plan.PAVING
	end
	return flush(folder)
end

return Raft
