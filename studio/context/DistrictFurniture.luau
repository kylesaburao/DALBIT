--!strict
-- The ground district's street furniture (District.build calls it): StreetKit's pieces where
-- DistrictPlan.GROUND.street puts them, and the sidewalks' paving joints.
--
-- Contract:
--   DistrictFurniture.furniture(sinks, rng)   every piece into its region's (or deck span's) chunks; rng is the
--                                             district's one Random, drawn in build order
-- ModuleScript at ServerStorage.DalbitContext.DistrictFurniture. Mirror of studio/context/DistrictFurniture.luau in
-- the project folder.
local DP = require("./DistrictPlan")
local GroundParts = require("./GroundParts")
local StreetKit = require("./StreetKit")
local Base = require("./DistrictBase")
local DistrictSinks = require("./DistrictSinks")

type Sinks = DistrictSinks.Sinks

local G = DP.GROUND
local GZ = GroundParts.Z
local DZ, PLATE_T = Base.DZ, Base.PLATE_T
local regionAt, spanAt, pavingLine = Base.regionAt, Base.spanAt, Base.pavingLine

local DistrictFurniture = {}

-- The street's pieces (StreetKit) where GROUND.street puts them: the bronze lamps and the seokdeung, the trees in
-- their grates, the boulevard median's maples, the maple troughs on the plaza and the forecourt, benches, bins,
-- bollards, planters and bike racks on the street and the deck, the street life at the shop fronts, and the
-- sidewalks' paving joints (pavingLine, laid as the plaza's). The grates and the joints go into each model's
-- structural Streets chunks, the rest into its furniture chunks (the deck's into its span's).
function DistrictFurniture.furniture(B: Sinks, rng: Random)
	local St = G.street
	local Z, ZD = GZ, GZ + DZ
	local function sink(x: number, y: number): Model
		return B:sink(regionAt(x, y), "Furniture", false)
	end
	local function deckSink(x: number, y: number): Model
		return B:sink(spanAt(x, y), "Furniture", false)
	end
	for _, l in St.poles do
		StreetKit.lamp(sink(l[1], l[2]), l[1], l[2], Z, { l[3], l[4] })
	end
	for _, l in St.lanterns do
		StreetKit.lantern(sink(l[1], l[2]), l[1], l[2], Z)
	end
	-- trees and maples by the tree, so a chunk closes before one would take it past the chunk's size
	for _, t in St.trees do
		StreetKit.grate(B:sink(regionAt(t[1], t[2]), "Streets", true), t[1], t[2], Z)
		StreetKit.tree(B:sink(regionAt(t[1], t[2]), "Furniture", false, true), t[1], t[2], Z, t[3])
	end
	for _, t in St.medians do
		StreetKit.maple(B:sink("Street_BV", "Furniture", false, true), t, Z, PLATE_T)
	end
	for _, t in St.troughs do
		local r = t.rect
		StreetKit.trough(
			B:sink(regionAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2), "Furniture", false, true),
			r,
			Z,
			t.maple
		)
	end
	for _, b in St.benches do
		StreetKit.bench(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] })
	end
	for _, b in St.deck_benches do
		StreetKit.bench(deckSink(b[1], b[2]), b[1], b[2], ZD, { b[3], b[4] })
	end
	for _, b in St.bins do
		StreetKit.bin(sink(b[1], b[2]), b[1], b[2], Z)
	end
	for _, b in St.bollards do
		StreetKit.bollard(sink(b[1], b[2]), b[1], b[2], Z)
	end
	for _, b in St.planters do
		StreetKit.planter(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] }, rng)
	end
	for _, b in St.deck_planters do
		StreetKit.planter(deckSink(b[1], b[2]), b[1], b[2], ZD, { b[3], b[4] }, rng)
	end
	for _, b in St.racks do
		StreetKit.rack(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] })
	end
	for _, b in St.cafe_sets do
		StreetKit.cafe(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] })
	end
	for _, b in St.boards do
		StreetKit.board(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] })
	end
	for _, b in St.crates do
		StreetKit.crates(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] }, rng)
	end
	for _, b in St.pots do
		StreetKit.pot(sink(b[1], b[2]), b[1], b[2], Z, rng)
	end
	for _, b in St.carts do
		StreetKit.cart(sink(b[1], b[2]), b[1], b[2], Z, { b[3], b[4] })
	end
	local joints: { [string]: { Base.Rect } } = St.joints
	for model, rows in joints do
		for _, q in rows do
			pavingLine(B:sink(model, "Streets", true), q, 0)
		end
	end
end

return table.freeze(DistrictFurniture)
