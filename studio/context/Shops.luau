--!strict
-- Dalbit district shops (phase 5o, step E; 6c1): the seven enterable shop interiors (DistrictPlan.SHOPS, the user's
-- round 2 Q8 and 6c-design decision 27): a convenience store, a tea shop in the sunken market, a noodle bar, a flower
-- shop, a bookshop and a phone repair, each about 300 parts, and the MOONLIGHT boutique in the sunken market by the G
-- hall door. Shophouse.shop builds each shop's shell and shopfront and calls
-- Shops.build(parent, shop, inner) for its interior. Dimensions come from DistrictPlan.DETAIL_SHOPS
-- (district_plan.py's step E block); seat heights from Plan; finishes from Kit.Palette, Kit.Finish and
-- Context.Finish; furniture, shelving, the ladder, the screen, cushions, downlights and props from DalbitBuild's
-- Furniture, Fitout and Props, read-only. The interior shell (the floor finish, the wall linings, the skirting and
-- the ceiling) is locked (Kit.structural); fittings, goods, furniture and lights are not. The lights and the glow
-- strips are tagged lit all day (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
-- This module wires the rest: the shared values and the frame (ShopsValues, ShopsFrame), the lettering (ShopsSign), the
-- pieces the shops share (ShopsFixtures), each kind's interior (ShopsConvenience, ShopsNoodle, ShopsTea, ShopsFlower,
-- ShopsBooks, ShopsPhone and the boutique's ShopsBoutique with its cases in ShopsVitrine) and the finish on every shop
-- (ShopsPolish).
--
-- Contract:
--   Shops.build(parent, shop, inner) -> parent   builds shop's interior into parent in the volume inner, in the frame of
--                                                shop.rect and shop.front: inner = {a0, a1 (the side walls' inside
--                                                faces), d0 (the shopfront mullions' inside face), d1 (the back wall's
--                                                inside face), z0 (the floor's structural top), z1 (the ceiling plane),
--                                                door = {da0, da1} (the clear opening along a), zd (the door head)}, as
--                                                Shophouse.shop gives it. The door's opening and its parked leaves stay
--                                                clear an aisle deep.
--   Shops.fascia(parent, shop, a0, a1, z0, z1, name) -> face   a shop's lit fascia sign
--   Shops.signLayout, Shops.signText                            ShopsSign's
-- Mirror of studio/context/Shops.luau in the project folder.
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local DP = require(script.Parent.DistrictPlan)
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Signs = require(script.Parent.ShopsSign)
local Fixtures = require(script.Parent.ShopsFixtures)
local Convenience = require(script.Parent.ShopsConvenience)
local Noodle = require(script.Parent.ShopsNoodle)
local Tea = require(script.Parent.ShopsTea)
local Flower = require(script.Parent.ShopsFlower)
local Books = require(script.Parent.ShopsBooks)
local Phone = require(script.Parent.ShopsPhone)
local Boutique = require(script.Parent.ShopsBoutique)
local Polish = require(script.Parent.ShopsPolish)
local P = Kit.Palette

type Spec = Frames.Spec
type Inner = Frames.Inner

local Q, SIGN, FT, DT, MW, GLOW, ALL_DAY, fin =
	Values.Q, Values.SIGN, Values.FT, Values.DT, Values.MW, Values.GLOW, Values.ALL_DAY, Values.fin
local frame, walls, face, box = Frames.frame, Frames.walls, Frames.face, Frames.box

local Shops = {}

Shops.signLayout = Signs.signLayout
Shops.signText = Signs.signText

-- ---------------------------------------------------------------- fascia
-- A shop's lit fascia sign (its kind's `fascia` in DETAIL_SHOPS; Shophouse's marketFront builds it on the boutique's
-- unit): a bronze light box on the shopfront's plane (d = 0 in the shop's frame) from a0 to a1 along it and z0 to z1
-- above the street, standing SIGN.box_d out toward the street, its Glow face a MULLION in from the box's edges and
-- lettered Korean over English in the house's dark (Shops.signText at the fascia's pps, self-lit); unlocked, as it
-- lights. Returns the face.
function Shops.fascia(parent: Instance, s: Spec, a0: number, a1: number, z0: number, z1: number, name: { string })
	local c = { m = parent, pt = frame(s.rect, s.front), front = s.front }
	box(c, "SignBox", a0, -SIGN.box_d, z0, a1, 0, z1, P.Fin)
	local lit = box(c, "SignLight", a0 + MW, -SIGN.box_d - DT, z0 + MW, a1 - MW, -SIGN.box_d, z1 - MW, P.Glow, GLOW)
	Signs.signText(
		lit,
		face(c, "-d"),
		{ { name[1], SIGN.kr }, { name[2], SIGN.en } },
		P.Hood[2],
		Kit.Profile.Display.Sign.FasciaPps,
		true
	)
	Kit.dayNight(lit, ALL_DAY)
	return lit
end

-- each kind's interior, built by its module
local BUILD = {
	["convenience store"] = Convenience.build,
	["noodle bar"] = Noodle.build,
	["tea shop"] = Tea.build,
	["flower shop"] = Flower.build,
	["bookshop"] = Books.build,
	["phone repair"] = Phone.build,
	boutique = Boutique.build,
}

-- ---------------------------------------------------------------- entry
-- Builds shop s's interior (a DistrictPlan.SHOPS record) into parent in the volume inner, in the frame of s.rect and
-- s.front: inner = {a0, a1 (the side walls' inside faces), d0 (the shopfront mullions' inside face), d1 (the back
-- wall's inside face), z0 (the floor's structural top), z1 (the ceiling plane), door = {da0, da1} (the clear
-- opening along a), zd (the door head)}, as Shophouse.shop gives it. The door's opening and its parked leaves stay
-- clear an aisle deep.
function Shops.build(parent: Instance, s: Spec, inner: Inner)
	local S = Q.kinds[s.kind]
	assert(S, "Shops: no interior for " .. tostring(s.kind))
	local c = {
		m = parent,
		pt = frame(s.rect, s.front),
		front = s.front,
		I = inner,
		walls = walls(inner),
		S = S,
		zf = inner.z0 + FT,
		zc = inner.z1 - FT,
		rng = Random.new(Q.seed + s.building),
		stool = { seat = fin(S.stool[1]), post = fin(S.stool[2]) },
		-- the keeper's counter in its wall frame (district_plan.py places it with the keeper's spot behind it)
		counter = DP.KEEPERS[s.kind].counter,
	}
	Fixtures.shell(c)
	BUILD[s.kind](c)
	Polish.polish(c, s.kind)
	return parent
end

return Shops
