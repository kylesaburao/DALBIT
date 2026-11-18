--!strict
-- Dalbit district buildings (phase 5o, step B): the shophouse rows, the back buildings, the edge frontage and
-- the sunken market's shopfronts (DistrictPlan.BUILDINGS), the six enterable shops (DistrictPlan.SHOPS), the near
-- towers' street lobbies (DistrictPlan.LOBBIES) and Dalbit's G lobby hall inside the own tower's podium
-- (DistrictPlan.PLAZAS.lobby_hall). Dimensions come from DistrictPlan.DETAIL_BUILDINGS (district_plan.py's step B
-- block); finishes from Kit.Palette, Kit.Finish and Context.Finish; the G lift lobby from Build.Core.
-- District.build calls Shophouse.build(parentAt, folder): parentAt(x, y) is the block Model that holds plan point
-- (x, y), and every building's chunk Models flush there; the own tower's podium is one Persistent Model in folder.
-- Structure (masses, facades, glass, slabs, awnings, unlit signs, the lobbies' and the hall's shells) is locked
-- (Kit.structural); props, outdoor units, light boxes, glow panels, open door leaves and furniture are not. The light
-- boxes' faces, the glow behind the shopfronts, the lobbies' glow and lights, the hall's ceiling glow and the canopy's
-- strips are tagged lit all day (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
-- This module lists the buildings and builds each into its family's chunks, and wires the rest: the shared pieces
-- and the build state (ShophouseParts, ShophouseState), the shopfronts (ShopFronts), the upper storeys and roofs
-- (ShophouseUpper), the families (ShophouseFamilies), the enterable shops' shells and the market's fronts
-- (ShophouseShells), the lobbies (ShophouseLobbies) and the G hall (ShophouseHall, ShophouseConcourse).
--
-- Contract:
--   Shophouse.build(parentAt, folder) -> (counts, n0)   every family; counts: parts per family; n0: the folder's parts
--                                                        before the lobbies and the hall
--   Shophouse.lobbies(parentAt)                          ShophouseLobbies.lobbies
--   Shophouse.hall(parentAt, folder)                     ShophouseHall.hall
-- Mirror of studio/context/Shophouse.luau in the project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local DP = require("./DistrictPlan")
local Names = require("./DistrictNames")
local ShophouseState = require("./ShophouseState")
local Parts = require("./ShophouseParts")
local ShophouseUpper = require("./ShophouseUpper")
local ShophouseFamilies = require("./ShophouseFamilies")
local ShophouseShells = require("./ShophouseShells")
local ShophouseLobbies = require("./ShophouseLobbies")
local ShophouseHall = require("./ShophouseHall")

type Building = ShophouseUpper.Building
type Shop = ShophouseShells.Shop
-- a family's open chunk: its model and flush, its block and the made count it opened at
type Chunk = { m: Model, flush: (Instance) -> Model, parent: Instance, start: number }

local B = DP.DETAIL_BUILDINGS
local XF = DP.DETAIL_POLISH.front
local state = ShophouseState.state
local pick = Parts.pick
local CAFES = ShophouseFamilies.CAFES
local shophouse, backBuilding, edgeBuilding =
	ShophouseFamilies.shophouse, ShophouseFamilies.backBuilding, ShophouseFamilies.edgeBuilding
local marketFront = ShophouseShells.marketFront
local partsIn = ShophouseShells.partsIn
local frontCovered = ShophouseUpper.frontCovered
local HALL = Names.Hall

local Shophouse = {}

Shophouse.lobbies = ShophouseLobbies.lobbies
Shophouse.hall = ShophouseHall.hall

-- ---------------------------------------------------------------- entry
-- Builds every family into chunk Models flushed into parentAt(x, y)'s Model (the podium into folder); returns the
-- part counts per family.
function Shophouse.build(parentAt: (number, number) -> Instance, folder: Instance): ({ [string]: number }, number)
	ShophouseState.reset()
	local counts: { [string]: number } = {}
	local shops: { [number]: Shop } = {}
	for _, s in DP.SHOPS do
		shops[s.building] = s
	end
	-- chunks per family and block: a new chunk when the block changes or the chunk is full
	local open: { [string]: Chunk } = {}
	local serial: { [string]: number } = {}
	local function chunkFor(family: string, parent: Instance): Model
		local c: Chunk? = open[family]
		if c and (c.parent ~= parent or state.made - c.start >= B.chunk) then
			c.flush(c.parent)
			c = nil
		end
		if not c then
			serial[family] = (serial[family] or 0) + 1
			local m, flush = Kit.chunk(family .. "_" .. serial[family])
			local opened: Chunk = { m = m, flush = flush, parent = parent, start = state.made }
			open[family] = opened
			return opened.m
		end
		return c.m
	end
	local function count(family: string, n: number)
		counts[family] = (counts[family] or 0) + n
	end
	-- buildings, grouped by their block so each chunk fills from one block; each is known by its id (BUILDING_FIELDS'
	-- last: its seed, and the key SHOPS, the cafes and the vista faces name it by)
	local order: { Building } = {}
	for _, row in DP.BUILDINGS do
		local r = { row[1], row[2], row[3], row[4] }
		local id = row[10]
		state.rects[id] = r
		local b: Building = {
			i = id,
			rect = r,
			front = row[5],
			storeys = row[6],
			sign = row[7],
			level = row[8],
			tag = row[9],
			parent = parentAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2),
		}
		table.insert(order, b)
	end
	table.sort(order, function(a: Building, b: Building): boolean
		if a.parent ~= b.parent then
			return a.parent.Name < b.parent.Name
		end
		return a.i < b.i
	end)
	for _, b in order do
		local rng = Random.new(B.seed + b.i)
		local name = pick(rng, B.names)
		if CAFES[b.i] or (b.tag == "market" and not shops[b.i]) then
			name = XF.cafe_names[(b.i - 1) % #XF.cafe_names + 1]
		end
		local before = state.made
		local family: string? = nil
		if b.tag == "back" or (b.tag ~= "edge" and b.tag ~= "market" and not shops[b.i] and frontCovered(b)) then
			if not DP.TRIM_BACK then
				family = "Back"
				backBuilding(chunkFor(family :: string, b.parent), b, rng, b.i)
			end
		elseif b.tag == "edge" then
			if not DP.TRIM_BACK then
				family = "Edge"
				edgeBuilding(chunkFor(family :: string, b.parent), b, rng, name)
			end
		elseif b.tag == "market" then
			if shops[b.i] then
				local m, flush = Kit.chunk("Shop_" .. string.gsub(shops[b.i].kind, " ", ""))
				marketFront(m, b, rng, name, shops[b.i])
				state.made = before
				table.insert(state.pending, { m = m, flush = flush, parent = b.parent })
			else
				family = "Market"
				marketFront(chunkFor(family :: string, b.parent), b, rng, name)
			end
		else
			family = "Shophouses"
			shophouse(chunkFor(family :: string, b.parent), b, rng, name, shops[b.i])
		end
		if family then
			count(family, state.made - before)
		end
	end
	for _, c in open do
		c.flush(c.parent)
	end
	for _, s in state.pending do
		count("Shops", partsIn(s.m))
		s.flush(s.parent)
	end
	-- the lobbies and the hall hold Fitout and Core pieces: count their models
	local n0 = partsIn(folder)
	Shophouse.lobbies(parentAt)
	Shophouse.hall(parentAt, folder)
	local lobbies, hall = 0, 0
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") and (string.find(d.Name, "^Lobby_") ~= nil) then
			lobbies += partsIn(d)
		elseif d:IsA("Model") and (d.Name == HALL.Hall or d.Name == HALL.CoreG or d.Name == HALL.Podium) then
			hall += partsIn(d)
		end
	end
	count("Lobbies", lobbies)
	count("Hall", hall)
	return counts, n0
end

return Shophouse
