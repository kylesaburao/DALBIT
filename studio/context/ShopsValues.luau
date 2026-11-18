--!strict
-- The values every Shops module reads, in one place (Shops and its siblings ShopsFrame, ShopsSign, ShopsFixtures, the
-- shops, ShopsVitrine, ShopsBoutique and ShopsPolish): the district's shop tables (DistrictPlan.DETAIL_SHOPS, 5g's
-- polish of the shops, the lettering values), the street's world height, the detail dimensions the shops share, the
-- finish lookup by name and the goods' finishes. Nothing here builds a part.
--
-- Contract:
--   Values.Q, X, SIGN                DistrictPlan.DETAIL_SHOPS, DETAIL_POLISH.shop, DETAIL_BUILDINGS.sign
--   Values.G                         the street's world height; every z in a shop is above it
--   Values.FT, DT, GT, MW, MD, ST    finish, diffuser, glass, mullion, mullion depth and wall shelf thicknesses (Kit.Detail)
--   Values.DECOR, GLOW               the part options of a prop and of a lit strip (no shadow)
--   Values.ALL_DAY                   the lights' and glow strips' OnAt: lit at every hour
--   Values.fin(name), fins(names)    a finish by name: a Kit palette entry, a Kit finish, a Context finish or one of the
--                                    boutique's (Kit.Profile.Display.Finish); asserts on an unknown name
--   Values.GOODS, DOWNLIGHT          the goods' finishes, a downlight's ring and glow
--   Values.pick(rng, list)           a random entry of list
--   Values.spread(u0, u1, n)         the centres of n equal cells between u0 and u1 (Props.spread)
--   Values.DISPLAY, SPARE, FW        Kit.Profile.Display, its Spare names and the boutique cases' brass frame member
-- ModuleScript at ServerStorage.DalbitContext.ShopsValues. Mirror of studio/context/ShopsValues.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Props = require(DalbitBuild.Build.Props) :: DalbitBuild.Props
local Context = require(script.Parent.Context)
local DP = require(script.Parent.DistrictPlan)
local P, D, F, CF = Kit.Palette, Kit.Detail, Kit.Finish, Context.Finish

local Q = DP.DETAIL_SHOPS
local X = DP.DETAIL_POLISH.shop -- 5g's polish of the shops (district_plan.py's step 5g SHOPS block)
local SIGN = DP.DETAIL_BUILDINGS.sign -- the district's lettering values (pixels per stud, line shares, margin)
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local FT, DT, GT, MW, MD = D.FINISH_T, D.DIFFUSER_T, D.GLASS_T, D.MULLION, D.MULLION_D
local ST = D.WALL_SHELF_T
local DECOR = { decor = true, CastShadow = false }
local GLOW = { decor = true, CastShadow = false }
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lights' and glow strips' OnAt: lit at every hour

-- finishes by name: a Kit palette entry, a Kit finish, a Context finish or one the boutique composes
-- (Kit.Profile.Display.Finish)
local DF = Kit.Profile.Display.Finish
local function fin(name: string)
	local f = P[name] or F[name] or CF[name] or DF[name]
	assert(f, "Shops: no finish " .. tostring(name))
	return f
end
local function fins(names: { string })
	local out = {}
	for _, n in names do
		table.insert(out, fin(n))
	end
	return out
end
local GOODS = fins(Q.goods)
local DOWNLIGHT = { ring = P.Hood, glow = P.Glow }

local function pick(rng: Random, list: { any })
	return list[rng:NextInteger(1, #list)]
end

-- Centres of n equal cells spanning u0..u1 (Props.spread)
local spread = Props.spread
local DISPLAY = Kit.Profile.Display
local SPARE = DISPLAY.Spare
local FW = D.FRAME_W -- the cases' brass frame members: a picture frame's, fine round the glass

return table.freeze({
	Q = Q,
	X = X,
	SIGN = SIGN,
	G = G,
	FT = FT,
	DT = DT,
	GT = GT,
	MW = MW,
	MD = MD,
	ST = ST,
	DECOR = DECOR,
	GLOW = GLOW,
	ALL_DAY = ALL_DAY,
	GOODS = GOODS,
	DOWNLIGHT = DOWNLIGHT,
	fin = fin,
	fins = fins,
	pick = pick,
	spread = spread,
	DISPLAY = DISPLAY,
	SPARE = SPARE,
	FW = FW,
})
