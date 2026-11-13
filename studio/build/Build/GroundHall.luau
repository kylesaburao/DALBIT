--!strict
-- The G elevator hall in GUST's ground hall (brief 66; docs/builders/gust-sky.md "The G elevator hall in GUST's ground
-- hall"; move-plan section 7): the house's own lift hall, built again at the street by the house's core constructor, so
-- it is the same hall as 150's and 151's (the 20 x 32 lobby, six lift doors in two banks of three, the hanji panel with
-- no moon, Kit.LiftHall.MoonFloors, the 12-wide core door) with the lower floor's fittings (Circulation.lobby). Owned by
-- gust-sky (studio/build).
--   GroundHall.RECT                          the hall's plan rect {x0, y0, x1, y1}, walls included: the core's width
--                                            (Plan.CORE) and the lobby's depth with the north core wall behind it, which
--                                            is the lobby's end wall (no service lift, no fire stair at G)
--   GroundHall.keepOut(): { Box }            the plan boxes {x0, y0, z0, x1, y1, z1} (construction space, plate terms)
--                                            the hall holds: its box, from the foot of its walls to their tops, and the
--                                            lobby floor's run-out through each core door's reveal (Kit.GroundHallReveal)
--                                            with its brass line
--   GroundHall.build(parent): Model          builds the hall into a Model named Kit.GroundHallNames.Root under parent
--                                            (Workspace.Dalbit in the place): reserves keepOut first, builds the core
--                                            (Kit.GroundHallNames.Core: Core.floor on RECT, the north wall as the end
--                                            wall, the floor's run-out) and its fittings, and under Kit.ARRIVAL.Gust the
--                                            player spawn (GroundHall.spawn); then checks that every part stands inside
--                                            keepOut (a part outside warns, naming it: a blocking FAIL) and sets the
--                                            Model on Kit.GroundHall (BuildingFrame.setModel). Not inside the Building,
--                                            which stands on its own frame 2,000 up. Its Snapshot rows are taken with
--                                            Kit.GroundHall: Snapshot.rows(model, true, Kit.GroundHall)
--   GroundHall.spawn(parent, zFloor): BasePart   the player SpawnLocation (LobbySpawn, a chunk Spawn) at
--                                            Plan.LOBBY_SPAWN on finished floor zFloor, facing Plan.LOBBY_SPAWN_YAW:
--                                            Build's Systems.Spawn builds it in the 151 lobby under Kit.ARRIVAL.Site
--   GroundHall.outside(model): { BasePart }  the parts of a hall built in construction space that stand outside keepOut
-- The hall's finished floor is plate z 0 on Kit.GroundHall (its y0); the foot of its walls a floor finish under it (the
-- street's pave), their tops the first whole board band (Kit.Detail.BAND) over the lobby's ceiling slab.
-- Types: Box.
-- ModuleScript at ServerStorage.DalbitBuild.Build.GroundHall. Mirror of studio/build/Build/GroundHall.luau in the
-- project folder. Tested offline by studio/build/tests/ground_hall.luau.
local Kit = require("../Kit")
local BuildingFrame = require("../BuildingFrame")
local Core = require("./Core")
local Walls = require("./Walls")
local Circulation = require("./Circulation")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local NAMES = Kit.GroundHallNames

local GroundHall = {}

export type Box = { number }

local MODULE = "GroundHall: "
local BASE_PART, MODEL = "BasePart", "Model"
local SPAWN_CLASS = "SpawnLocation"

-- the hall's finished floor: plate z 0 on Kit.GroundHall, whose y0 is its world height
local Z_FLOOR = 0
local Z_FOOT = Z_FLOOR - D.FINISH_T
-- the walls' tops: the first whole board band over the lobby's ceiling slab
local Z_TOP = Z_FLOOR + D.BAND * math.ceil((Plan.LOBBY_H + D.LOBBY_CEILING_T) / D.BAND)
-- the lobby floor's outer edge past the south wall, through the shell's reveal
local Y_OUT = Plan.CORE[2] - Kit.GroundHallReveal

GroundHall.RECT = table.freeze({ Plan.CORE[1], Plan.CORE[2], Plan.CORE[3], Plan.LOBBY[4] + Plan.CORE_WALL })

function GroundHall.keepOut(): { Box }
	local r, door = GroundHall.RECT, Plan.CORE_DOOR
	return {
		{ r[1], r[2], Z_FOOT, r[3], r[4], Z_TOP },
		{ door[1], Y_OUT, Z_FOOT, door[2], r[2], Z_FLOOR + D.INLAY_STEP },
	}
end

function GroundHall.spawn(parent: Instance, zFloor: number): BasePart
	local m, flush = Kit.chunk("Spawn")
	local s = Plan.LOBBY_SPAWN
	local spawn = Kit.boxAt(
		m,
		"LobbySpawn",
		s[1],
		s[2],
		zFloor - D.FINISH_T / 2,
		D.SPAWN,
		D.SPAWN,
		D.FINISH_T,
		Plan.LOBBY_SPAWN_YAW,
		P.Invisible,
		{ className = SPAWN_CLASS, decor = true }
	)
	spawn.Duration = 0
	flush(parent)
	return spawn
end

-- whether a part's box (its corners, construction space) lies inside one of boxes (plate terms: x, -Z, Y - Kit.Y0)
local EPS = D.COPLANAR_SET -- a corner on a box's face is inside
local function within(part: BasePart, boxes: { Box }): boolean
	local cf, h = part.CFrame, part.Size / 2
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
				local q = { p.X, -p.Z, p.Y - Kit.Y0 }
				for i = 1, 3 do
					lo[i], hi[i] = math.min(lo[i], q[i]), math.max(hi[i], q[i])
				end
			end
		end
	end
	for _, b in boxes do
		if
			lo[1] >= b[1] - EPS
			and lo[2] >= b[2] - EPS
			and lo[3] >= b[3] - EPS
			and hi[1] <= b[4] + EPS
			and hi[2] <= b[5] + EPS
			and hi[3] <= b[6] + EPS
		then
			return true
		end
	end
	return false
end

function GroundHall.outside(model: Instance): { BasePart }
	local boxes = GroundHall.keepOut()
	local out: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA(BASE_PART) and not within(d :: BasePart, boxes) then
			table.insert(out, d :: BasePart)
		end
	end
	return out
end

function GroundHall.build(parent: Instance): Model
	local street = Kit.Lifts.Floors[Kit.Lifts.STREET]
	assert(street ~= nil, MODULE .. "Kit.Lifts.Floors has no street floor (Kit loaded without the context plan)")
	local root = Instance.new(MODEL)
	root.Name = NAMES.Root
	-- the hall's keep-out first (b6's shell and gust-lobby's landing are laid round the same boxes)
	local keep = GroundHall.keepOut()
	local hall = keep[1]
	local core = Core.floor(
		root,
		NAMES.Core,
		Z_FLOOR,
		Z_FOOT,
		Z_TOP,
		Walls.bands(Z_FLOOR, Z_TOP, Z_FOOT, Z_TOP),
		{ south = { Plan.CORE_DOOR } },
		D.LOWER_LOBBY_SEED,
		Kit.Lifts.STREET,
		{ rect = { hall[1], hall[2], hall[4], hall[5] }, endWall = true, runOut = Y_OUT }
	)
	-- the lift lobby's fittings as the lower floor's (the architraves, benches, the console with its jar, the planters,
	-- the directory and the floor plate with the street floor's names)
	local fittings = Instance.new(MODEL)
	fittings.Name = "LobbyFittings"
	Circulation.lobby(
		fittings,
		Kit.LiftHall.Console[Kit.Lifts.STREET],
		{ zF = Z_FLOOR, plate = { street.ko, street.en } }
	)
	fittings.Parent = core
	if Kit.Arrival == Kit.ARRIVAL.Gust then
		GroundHall.spawn(root, Z_FLOOR)
	end
	local stray = GroundHall.outside(root)
	if #stray > 0 then
		local names: { string } = {}
		for _, part in stray do
			table.insert(names, part:GetFullName())
		end
		warn(MODULE .. #stray .. " parts stand outside the hall's keep-out: " .. table.concat(names, ", "))
	end
	BuildingFrame.setModel(Kit.GroundHall, Kit.Y0, root)
	root.Parent = parent
	return root
end

return table.freeze(GroundHall)
