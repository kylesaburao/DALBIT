--!strict
-- A sky bridge between two skyline towers side by side along plan x: deck, roof, glass sides, a truss on each side
-- (chords, posts, diagonals) in the caller's truss finish, brass lines and a lit ceiling. No finish of its own.
--
-- Contract:
--   ContextBridge.bridge(m, a, b, z, ra, rb, truss)
--     a bridge at z between towers a and b (ContextPlan.TOWERS entries), reaching ra and rb from their centres (their
--     facades, or the edges of the junction decks it lands on)
-- ModuleScript at ServerStorage.DalbitContext.ContextBridge. Mirror of studio/context/ContextBridge.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local Geom = require("./ContextGeom")
local Types = require("./ContextTypes")

type Finish = Types.Finish
type TowerPlan = Types.TowerPlan

local P = Kit.Palette
local OPT, DT = Geom.OPT, Geom.DT

local ContextBridge = {}

-- Sky bridge at z between two towers side by side along plan x, reaching ra and rb from their
-- centres (their facades, or the edges of the junction decks it lands on): deck, roof, glass
-- sides, a truss on each side (chords, posts,
-- diagonals) in the `truss` finish, brass lines, a lit ceiling.
function ContextBridge.bridge(m: Instance, a: TowerPlan, b: TowerPlan, z: number, ra: number, rb: number, truss: Finish)
	local B, X = CP.BRIDGE, DT.bridge
	local w = math.min(a.s[2], b.s[2]) * X.w
	local x0 = math.min(a.c[1], b.c[1]) + (a.c[1] < b.c[1] and ra or rb)
	local x1 = math.max(a.c[1], b.c[1]) - (a.c[1] < b.c[1] and rb or ra)
	local y = (a.c[2] + b.c[2]) / 2
	local zt = z + B.deck + B.h
	Kit.box(m, "BridgeDeck", x0, y - w / 2, z, x1, y + w / 2, z + B.deck, P.Concrete, OPT)
	Kit.box(m, "BridgeRoof", x0, y - w / 2, zt, x1, y + w / 2, zt + B.roof, P.Concrete, OPT)
	Kit.box(
		m,
		"BridgeCeiling",
		x0,
		y - w / 2 + X.ceiling_in,
		zt - X.ceiling_h,
		x1,
		y + w / 2 - X.ceiling_in,
		zt,
		P.Glow,
		OPT
	)
	for _, side in { -1, 1 } do
		local ys = y + side * (w / 2 - X.glass_in)
		Kit.box(m, "BridgeGlass", x0, ys - X.glass, z + B.deck, x1, ys + X.glass, zt, P.Glass, OPT)
		local yt = y + side * (w / 2 + X.truss_out)
		Kit.box(m, "BridgeChord", x0, yt - X.chord, z + B.deck - X.chord_h, x1, yt + X.chord, z + B.deck, truss, OPT)
		Kit.box(m, "BridgeChord", x0, yt - X.chord, zt, x1, yt + X.chord, zt + X.chord_h, truss, OPT)
		local brass = X.chord + DT.brass.proud
		Kit.box(
			m,
			"BridgeBrass",
			x0,
			yt - brass,
			z + B.deck / 2 - DT.brass.half,
			x1,
			yt + brass,
			z + B.deck / 2 + DT.brass.half,
			P.Brass,
			OPT
		)
		local n = math.max(1, math.floor((x1 - x0) / B.bay + 0.5))
		local bay = (x1 - x0) / n
		for i = 0, n do
			local x = x0 + i * bay
			Kit.box(m, "BridgePost", x - X.post, yt - X.post, z + B.deck, x + X.post, yt + X.post, zt, truss, OPT)
			if i < n then
				local up = i % 2 == 0
				Kit.segment(
					m,
					"BridgeDiagonal",
					x,
					yt,
					up and z + B.deck or zt,
					x + bay,
					yt,
					up and zt or z + B.deck,
					X.diagonal,
					truss,
					OPT
				)
			end
		end
	end
end

return ContextBridge
