--!strict
-- Dalbit's own tower: the plate's footprint continues above the deck top and below the deck bottom with the junction's
-- facade values (Plan), and repeats the sky junction once above and once below, ContextPlan.OWN.junction_gap away.
-- All of it is structure, locked (Kit.structural). It is built from the shaft segment, the junction floor and the
-- crown, which Context hands in (a sibling can't require Context).
--
-- Contract:
--   ContextOwnTower.new(segment, junction, crown) -> OwnTower   segment: ContextShaft's segment; junction:
--                                                               ContextJunction's junction; crown: ContextCrown's crown
--   OwnTower.ownTower(folder) -> Model   the tower into folder as one Persistent model, in chunks Above,
--     JunctionAbove, JunctionMid (MOONLIGHT's old slot, brief 81), Top, Crown, Below, JunctionBelow and Base, the base
--     within the players' reach (DistrictPlan.REACH) colliding
-- ModuleScript at ServerStorage.DalbitContext.ContextOwnTower. Mirror of studio/context/ContextOwnTower.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local DP = require("./DistrictPlan")
local Crowns = require("./ContextCrown")
local Geom = require("./ContextGeom")
local Junctions = require("./ContextJunction")
local Shafts = require("./ContextShaft")
local Types = require("./ContextTypes")

type Pt = Types.Pt
type SegmentTier = Types.SegmentTier

export type OwnTower = { ownTower: (folder: Instance) -> Model }

local Plan = Kit.Plan
local KD = Kit.Detail
local FLOOR, persistent, reach = Geom.FLOOR, Geom.persistent, Geom.reach

local ContextOwnTower = {}

function ContextOwnTower.new(
	segment: typeof(({} :: Shafts.Shaft).segment),
	junction: typeof(({} :: Junctions.Junction).junction),
	crown: typeof(({} :: Crowns.Crown).crown)
): OwnTower
	-- Dalbit's own tower: the plate's footprint continues above the deck top and below the deck
	-- bottom with the junction's facade values (Plan), and repeats the sky junction once above
	-- and once below, CP.OWN.junction_gap away. All of it is structure, locked (Kit.structural).
	local function ownTower(folder: Instance): Model
		local O = CP.OWN
		local T: SegmentTier = {
			fin_step = Plan.FIN_STEP,
			fin_d = Plan.FIN_DEPTH,
			fin_w = KD.FIN_T,
			fin2_step = 0,
			fin2_d = 0,
			fin2_w = 0,
			glass_in = Plan.GLASS_IN,
			slab_out = O.slab_out,
			spandrel = O.spandrel,
			lit = O.lit,
			people = O.people,
		}
		local rng = Random.new(O.seed)
		local model = persistent("OwnTower")
		model.Parent = folder
		local h = Plan.PLATE / 2
		local c = { h, h }
		local jh = Plan.Z_DECK_TOP - Plan.Z_DECK_BOT
		local dk = Plan.Z_DECK_TOP - Plan.Z_SOFFIT
		local cols: { Pt } = {}
		for _, p in Plan.COLS do
			table.insert(cols, { p[1], p[2], Plan.COL_R })
		end
		local upJ = Plan.Z_DECK_TOP + O.junction_gap
		local downJ = Plan.Z_DECK_BOT - O.junction_gap - jh
		local function seg(name: string, z0: number, z1: number)
			local m, flush = Kit.chunk(name)
			local dm, dflush = Kit.chunk(name .. "_Detail")
			segment(m, { c = c, hx = h, hy = h, z0 = z0, z1 = z1, T = T, rng = rng, dm = dm })
			flush(model)
			dflush(model)
		end
		local function junctionFloor(name: string, z0: number, jrng: Random)
			local m, flush = Kit.chunk(name)
			junction(m, {
				c = c,
				hx = h,
				hy = h,
				z0 = z0,
				z1 = z0 + jh,
				deck = dk,
				out = 0,
				cols = cols,
				room_in = 2 * Plan.COLS[1][1],
				trees = O.trees,
				green = true,
				rng = jrng,
			})
			flush(model)
		end
		seg("Above", Plan.Z_DECK_TOP, upJ)
		-- floor 181, a closed sky storey seen from outside only (no reach: nothing brings players onto it), its trees drawn
		-- from a Random of its own on the own tower's seed, so the shared stream every other piece draws from is unchanged
		junctionFloor("JunctionAbove", upJ, Random.new(O.seed))
		-- MOONLIGHT's old slot since the move into GUST (brief 66), a closed sky storey seen from outside only like floor
		-- 181 (no reach, nothing collides, no lift stop); its trees draw from its own seed (brief 81), so it differs from 181
		junctionFloor("JunctionMid", Plan.Z_DECK_BOT, Random.new(Kit.OwnTower.MidSeed))
		seg("Top", upJ + jh, O.top - O.crown_h)
		local m, flush = Kit.chunk("Crown")
		crown(m, c, h, h, O.top - O.crown_h, O.crown_h, O.mast, true)
		flush(model)
		seg("Below", downJ + jh, Plan.Z_DECK_BOT)
		junctionFloor("JunctionBelow", downJ, rng)
		-- the Base starts on the podium round the G lobby hall, which the district's Shophouse builds (Persistent)
		seg("Base", CP.GROUND_Z + O.lobby_floors * FLOOR, downJ)
		-- the base within the players' reach collides (below the podium's top today, so none of the Base)
		reach(model, CP.GROUND_Z + DP.REACH)
		return Kit.structural(model)
	end

	return { ownTower = ownTower }
end

return ContextOwnTower
