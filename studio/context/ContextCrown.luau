--!strict
-- The crown on a context tower's shaft and the mast it carries: a set-in core, an open frame of posts and ring beams
-- with cross braces, and a mast with brass rings and a small glow at its tip. Built with Context.Finish, which
-- Context hands in (ContextCrown.new(F); a sibling can't require Context).
--
-- Contract:
--   ContextCrown.new(F: Finishes) -> Crown
--   Crown.mast(m, c, z0, zt, h)   a mast at plan c from z0, rising `h` above zt
--   Crown.crown(m, c, hx, hy, zb, h, mastH, braces)
--     a crown on a shaft that stops at zb: each corner has one post (the face's own, at its start) and each face a
--     middle post; the beams run between the posts' faces; a mast of height mastH when it is above 0; cross braces
--     when `braces`
-- ModuleScript at ServerStorage.DalbitContext.ContextCrown. Mirror of studio/context/ContextCrown.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Geom = require("./ContextGeom")
local Types = require("./ContextTypes")

type Finishes = Types.Finishes
type Pt = Types.Pt

export type Crown = {
	mast: (m: Instance, c: Pt, z0: number, zt: number, h: number) -> (),
	crown: (
		m: Instance,
		c: Pt,
		hx: number,
		hy: number,
		zb: number,
		h: number,
		mastH: number,
		braces: boolean
	) -> (),
}

local P = Kit.Palette
local OPT, DT = Geom.OPT, Geom.DT
local slab, faces, onFace = Geom.slab, Geom.faces, Geom.onFace

local ContextCrown = {}

function ContextCrown.new(F: Finishes): Crown
	-- Mast at plan c from z0, rising `h` above zt: brass rings and a small glow at its tip.
	local function mast(m: Instance, c: Pt, z0: number, zt: number, h: number)
		local Ma = DT.mast
		Kit.cylinder(m, "Mast", c[1], c[2], z0, zt + h, Ma.r, P.Fin, OPT)
		for _, k in Ma.rings do
			local zr = zt + h * k
			Kit.cylinder(m, "MastRing", c[1], c[2], zr, zr + Ma.ring_h, Ma.ring_r, P.Brass, OPT)
		end
		Kit.boxAt(m, "MastGlow", c[1], c[2], zt + h + Ma.glow / 2, Ma.glow, Ma.glow, Ma.glow, 0, P.Glow, OPT)
	end

	-- Crown on a shaft that stops at zb: a set-in core, an open frame of posts and ring beams with
	-- cross braces, a mast with brass rings and a small glow at its tip. Each corner has one post (the
	-- face's own, at its start) and each face a middle post; the beams run between the posts' faces.
	local function crown(
		m: Instance,
		c: Pt,
		hx: number,
		hy: number,
		zb: number,
		h: number,
		mastH: number,
		braces: boolean
	)
		local zt = zb + h
		local Cr = DT.crown
		slab(m, "CrownCore", c, hx * Cr.core, hy * Cr.core, zb, zb + h * Cr.mid, F.TowerGlass)
		local levels = { zb, zb + h * Cr.mid, zt - Cr.beam }
		for _, f in faces(c, hx, hy) do
			for _, a in { -f.h + Cr.post, 0 } do
				onFace(m, "CrownPost", f, a - Cr.post, a + Cr.post, -Cr.post_d, 0, zb, zt, P.Fin)
			end
			-- the corner posts take a face's start (its own) and its end (the next face's, post_d deep along it)
			for _, zl in levels do
				onFace(m, "CrownBeam", f, -f.h + 2 * Cr.post, -Cr.post, -Cr.beam_d, 0, zl, zl + Cr.beam, P.Fin)
				onFace(m, "CrownBeam", f, Cr.post, f.h - Cr.post_d, -Cr.beam_d, 0, zl, zl + Cr.beam, P.Fin)
			end
			if braces then
				for _, half in { -1, 1 } do
					local a0, a1 = half < 0 and -f.h or 0, half < 0 and 0 or f.h
					local p0 =
						{ f.o[1] + f.u[1] * a0 - f.n[1] * Cr.brace_in, f.o[2] + f.u[2] * a0 - f.n[2] * Cr.brace_in }
					local p1 =
						{ f.o[1] + f.u[1] * a1 - f.n[1] * Cr.brace_in, f.o[2] + f.u[2] * a1 - f.n[2] * Cr.brace_in }
					Kit.segment(m, "CrownBrace", p0[1], p0[2], levels[2], p1[1], p1[2], levels[3], Cr.brace, P.Fin, OPT)
					Kit.segment(m, "CrownBrace", p1[1], p1[2], levels[2], p0[1], p0[2], levels[3], Cr.brace, P.Fin, OPT)
				end
			end
		end
		if mastH > 0 then
			mast(m, c, zb + h * Cr.mid, zt, mastH)
		end
	end

	return { mast = mast, crown = crown }
end

return ContextCrown
