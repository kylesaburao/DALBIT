--!strict
-- The near towers' street lobbies (Shophouse.build calls ShophouseLobbies.lobbies): a glazed lobby pavilion against
-- each tower's lobby face (DistrictPlan.LOBBIES, DETAIL_BUILDINGS.lobby) with its sign, glazing, cheeks, lit ceiling,
-- desk, planters with the house's small tree, bench, directory and door mat.
--
-- Contract:
--   ShophouseLobbies.lobbies(parentAt)   every lobby in its own chunk, flushed into parentAt(x, y)'s model
-- ModuleScript at ServerStorage.DalbitContext.ShophouseLobbies. Mirror of studio/context/ShophouseLobbies.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local Context = require("./Context")
local DP = require("./DistrictPlan")
local Parts = require("./ShophouseParts")
local ShopFronts = require("./ShopFronts")

local Plan = Kit.Plan
local P = Kit.Palette
local D = Kit.Detail
local F = Kit.Finish
local CF = Context.Finish
local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local S = B.sign
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local GT = D.GLASS_T
local MD = D.MULLION_D
local MW = D.MULLION
local FT = D.FINISH_T
local DT = D.DIFFUSER_T
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lit faces' and lights' OnAt: lit at every hour (Kit.dayNight)
local add = Parts.add
local box = Parts.box
local frame = Parts.frame
local frect = Parts.frect
local fbox = Parts.fbox
local fprism = Parts.fprism
local lettering = Parts.lettering
local twoLines = Parts.twoLines

type Finish = Parts.Finish
type Rect = Parts.Rect
type Frame = Parts.Frame
type Name = Parts.Name
type Line = Parts.Line
local glazing = ShopFronts.glazing
-- each lobby's plan point by tower name (DistrictPlan.LOBBIES), its cheek ({ out, slope }) and its names
local LOBBIES: { [string]: { number } } = DP.LOBBIES
local CHEEKS: { [string]: { number } } = DP.LOBBY_CHEEKS
local TOWERS: { [string]: Name } = B.towers

local ShophouseLobbies = {}

-- ---------------------------------------------------------------- the near towers' street lobbies
-- the house's small tree with foliage (the main hall's head planters' spec), seeded by i, solid up to a body's height
-- over zFloor; finish: its foliage (default the house's)
local function headTree(i: number, zFloor: number, finish: Finish?): { [string]: any }
	return {
		height = D.HEAD_TREE_H,
		trunk = D.HEAD_TREE_TRUNK,
		stems = D.HEAD_TREE_STEMS,
		levels = D.HEAD_TREE_LEVELS,
		lean = D.HEAD_TREE_LEAN,
		kink = D.HEAD_TREE_KINK,
		branch = D.HEAD_TREE_BRANCH,
		branchLen = D.HEAD_TREE_BRANCH_LEN,
		taper = D.HEAD_TREE_TAPER,
		seed = D.HEAD_TREE_SEED + i,
		finish = P.Bark,
		collideBelow = zFloor + Plan.AVATAR_H,
		foliage = { finish = finish or P.Foliage, size = D.HEAD_TREE_FOLIAGE },
	}
end

-- A glazed lobby pavilion against a tower's lobby face (frame f: d = 0 its street front, d = proj the tower face):
-- a stone floor, a roof slab running on as a canopy with a bronze fascia, the tower's name in brass on a dark-stone
-- plate on the canopy, a glazed front with a pair of glass doors slid open, glass sides, a dark-stone back wall on
-- the tower face, a lit ceiling, a concierge desk and two planters. With a cheek (DistrictPlan.LOBBY_CHEEKS: the
-- glass's depth behind the back in the sides' outer plane, and how much nearer it comes per stud inward), the side
-- walls run on back from the back corners to the slanting glass as stone cheeks, the back wall's finish, thickness
-- and height, each ending on the glass in a wedge.
local function pavilion(f: Frame, m: Instance, names: Name, cheek: { number }?)
	local q = B.lobby
	local W, Dd, h, t = f.W, f.D, q.h, q.t
	-- the floor stops at the back wall, which stands on the ground as the cheeks do (their corners meet at one height)
	fbox(f, m, "LobbyFloor", 0, 0, 0, W, Dd - t, FT, P.Stone, true)
	fbox(f, m, "LobbyRoof", 0, -q.canopy, h, W, Dd, h + t, CF.SlabEdge, true)
	fbox(f, m, "LobbyFascia", -MW, -q.canopy - MW, h, W + MW, -q.canopy, h + t, P.Fin, true)
	fbox(f, m, "LobbyFascia", -MW, -q.canopy, h, 0, Dd, h + t, P.Fin, true)
	fbox(f, m, "LobbyFascia", W, -q.canopy, h, W + MW, Dd, h + t, P.Fin, true)
	local p = fbox(
		f,
		m,
		"SignTower",
		W / 2 - q.bay,
		-q.canopy,
		h + t,
		W / 2 + q.bay,
		-q.canopy + S.t,
		h + t + S.upper.h,
		P.BlackStone,
		true
	)
	lettering(p, f.out, twoLines(names), P.Brass[2], D.SIGN_FONT, false)
	glazing(
		f,
		m,
		0,
		W,
		0,
		FT,
		FT + B.stall,
		h,
		W / 2 - q.door / 2,
		W / 2 + q.door / 2,
		FT + Plan.DOOR_H,
		q.bay,
		P.BlackStone,
		true
	)
	local m1 = GT / 2 + MD / 2
	-- the sides: a riser and glass at the front's heights, so the glass meets the front's at one head and sill
	local zs = FT + B.stall
	for _, a in { 0, W - GT } do
		fbox(f, m, "LobbyRiser", a, m1, FT, a + GT, Dd - t, zs, P.BlackStone, true)
		fbox(f, m, "LobbyGlass", a, m1, zs, a + GT, Dd - t, h, P.Glass, true)
	end
	fbox(f, m, "LobbyWall", 0, Dd - t, 0, W, Dd, h, P.BlackStone, true)
	if cheek then
		local out, slope = cheek[1], cheek[2]
		local inner = Dd + out - t * slope -- where the glass meets the cheek's inner face
		for _, e in { { 0, t }, { W, W - t } } do
			fbox(f, m, "LobbyCheek", e[1], Dd, 0, e[2], inner, h, P.BlackStone, true)
			fprism(f, m, "LobbyCheek", { e[1], inner }, { e[2], inner }, { e[1], Dd + out }, 0, h, P.BlackStone, true)
		end
	end
	local glow = fbox(f, m, "LobbyGlow", GT, m1, h - DT, W - GT, Dd - t, h, P.Glow, false, { CastShadow = false })
	Kit.light(glow, "LobbyCeiling")
	Kit.dayNight(glow, ALL_DAY)
	-- the desk against the back wall beside the east planter, off the axis the walkers take to the lobby point, its
	-- brass line toward the doors; planters at the back corners
	local cd = B.props.counter_d
	local pl = B.hall.planter / 2
	local da = W - GT - pl - q.bay
	Fitout.block(
		m,
		"Desk",
		frect(f, da, Dd - t - cd * 2, da + q.bay, Dd - t),
		G + FT,
		G + FT + Plan.COUNTER_Z,
		P.BlackStone,
		{ kick = { [f.front] = true }, brass = f.front }
	)
	-- a planter pair inside the front corners with the house's small tree (Fitout.planter, as the lobbies')
	local X5, m1f = X.pavilion, GT / 2 + MD / 2
	local pv = X5.planter
	for i, a in { GT, W - GT - pv } do
		Fitout.planter(
			m,
			frect(f, a, m1f, a + pv, m1f + pv),
			G + FT,
			{ box = F.PlanterBox, lip = F.PlanterLip, soil = F.PlanterSoil },
			headTree(i, G + FT)
		)
	end
	-- a lounge bench of two seats against the back wall west of the axis, facing the doors
	local bl, bd = X5.bench[1], X5.bench[2]
	Fitout.bench(
		m,
		frect(f, GT + D.KICK_D, Dd - t - bd, GT + D.KICK_D + bl, Dd - t),
		G + FT,
		G + FT + Plan.SEAT_Z,
		Fitout.FACING[f.front],
		P.BlackStone
	)
	-- the directory on the back wall on the axis: brass letters on a dark-stone plate (unlit)
	local dw, dh, dz = X5.directory[1], X5.directory[2], X5.directory[3]
	local plate = fbox(
		f,
		m,
		"Directory",
		W / 2 - dw / 2,
		Dd - t - S.t,
		FT + dz,
		W / 2 + dw / 2,
		Dd - t,
		FT + dz + dh,
		P.BlackStone,
		true
	)
	-- the tower's name over its entries, a line each in equal shares
	local share = (1 - 2 * S.pad) / (#X5.entries + 2)
	local lines: { Line } = { { names[1], share }, { names[2], share } }
	for _, e in X5.entries do
		table.insert(lines, { e, share })
	end
	lettering(plate, f.out, lines, P.Brass[2], D.SIGN_FONT, false)
	-- the door mat in a brass ring inside the doors (the house's entrance mat)
	local ma0, ma1 = W / 2 - q.door / 2, W / 2 + q.door / 2
	local mr = frect(f, ma0, m1f, ma1, m1f + D.ENTRANCE_MAT_D)
	for _, part in Kit.trimRect(m, "MatLine", mr, G, G + FT + D.INLAY_STEP, D.INLAY_LINE, F.ArchTrim) do
		add(part, true)
	end
	local l = D.INLAY_LINE
	box(m, "Mat", mr[1] + l, mr[2] + l, 0, mr[3] - l, mr[4] - l, FT + D.INLAY_STEP, F.Mat)
end

function ShophouseLobbies.lobbies(parentAt: (number, number) -> Instance)
	local q = B.lobby
	local hw = q.w / 2
	local faces: { [string]: string } = q.faces
	for name, pt in LOBBIES do
		local face = faces[name]
		if face then
			local x, y = pt[1], pt[2]
			local r: Rect
			if face == "S" then
				r = { x - hw, y - q.proj, x + hw, y }
			elseif face == "N" then
				r = { x - hw, y, x + hw, y + q.proj }
			elseif face == "W" then
				r = { x - q.proj, y - hw, x, y + hw }
			else
				r = { x, y - hw, x + q.proj, y + hw }
			end
			local m, flush = Kit.chunk("Lobby_" .. name)
			pavilion(frame(r, face), m, TOWERS[name], CHEEKS[name])
			flush(parentAt(x, y))
		end
	end
end

return table.freeze(ShophouseLobbies)
