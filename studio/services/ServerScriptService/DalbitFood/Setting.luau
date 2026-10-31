-- The live table setting (phase 6b1, decisions 7 and 43; brief 22 A5, builder1; the contract:
-- docs/detail-notes/6b/interfaces.md, "Setting"). While a grill is sat its empty setting's parts are hidden
-- (Transparency 1, CanQuery off; never destroyed), all but the table number's (Kit.Food.Table.KeepVisible), and the
-- live setting is laid (Kit.Food.Setting):
--   a place at each seat as its diner sits: their plate (FoodModels.plate) where the empty setting had its plate
--   nearest that seat, chopsticks and a spoon on a rest on the diner's right lying toward the grill, the place glass
--   (FoodModels.sojuGlass, empty: FoodKind Glass, Fill 0) on the left toward the grill and the dipping dish on the left
--   toward the diner (SettingModels); a place that does not fit so takes its side pieces to the other side;
--   the centre once: the tongs and scissors on their rest, the banchan dishes (FoodModels.banchan: FoodKind Banchan,
--   FoodItem Kit.Food.Setting.BanchanItem, Level full; Banchan at a table, SmallBanchan at a 2-top, TrenchBanchan for
--   every TrenchStools stools at a trench section) and the lettuce basket, each in the free spot nearest the grill.
-- Every seat's place is planned when the table is first sat, so a later diner's place is kept clear; the table's free
-- spots (SettingLayout: a grid on the top, tested with rays) are what is left, nearest the grill first, and
-- Setting.spot hands them to the delivered food. When the sitting ends everything laid goes, the spots free, and every
-- hidden part gets back its exact values. The pieces live in
-- Workspace.<Kit.Food.Eat.WorkspaceFolder>.<Kit.Food.Table.SettingsFolder>.<GrillKey>; a place's plate and glass carry
-- an ObjectValue "Seat".
--
-- A grill's empty setting is registered under its key: by the runtime (the grill tables' TableSetting_<x>_<y> chunks,
-- matched in ServerScriptService.DalbitFood.Food), and by start for every part, or every BasePart of a Model or Folder,
-- carrying the attribute Kit.Grills.SettingOf = "<GrillKey>" (the trench's sections), now and as they come. A part
-- destroyed (a Building swap) is dropped at the next register or seat.
--
--   Setting.start()                 -- registers the attribute-marked settings now and as they appear
--   Setting.register(key, parts)    -- adds parts to the grill's empty setting (hidden at once while it is sat)
--   Setting.seat(key)               -- hides the empty setting, lays the centre and a place at each occupied seat
--                                   -- that has none, and keeps the flair to the diners; called every pass while sat
--   Setting.clear(key)              -- everything laid goes, the spots free, the empty setting comes back
--   Setting.plateOf(key, seat)      -- the diner's plate Model shown (a flair plate when they have one), or nil
--   Setting.spot(key, r)            -- x, y, z, yaw: the plan point (and bearing from the grill) of the free spot
--                                   -- nearest the grill for a delivered item of footprint radius r, taken till clear;
--                                   -- with none free (or the table not sat), the next spot on a ring just past the
--                                   -- grill's rim
--   Setting.preview(key)            -- seat's setting with a place at every seat, sat or not (checks, captures)
--   Setting.report(key)             -- how it fitted: { places = { [seat] = "laid"|"mirrored"|"over" }, missing, parts,
--                                   -- ring }
--   Setting.hide(parts, keep) / Setting.restore(memo) -- the pure bookkeeping (plain stand-ins in the offline tests)
-- A player's tableware flair (6c's, builder5):
--   Setting.equip(player, set?)     -- the player's set { Chopsticks?, Cup?, Plate?, Tongs? } (item ids); nil clears
--                                   -- it; a seated player's place changes at once
--   Setting.flairOf(player)         -- the set, or nil
--   Setting.flairBuilder(slot, fn)  -- fn(itemId) -> Model builds a slot's flair; kept by slot (Setting.builders)
-- A seated player's Chopsticks, Cup and Plate (Kit.Food.Setting.Slots) replace their place's house pieces: the flair
-- Model is pivoted onto the house piece's pivot, anchored and made decor, takes the house piece's FoodKind, FoodItem,
-- Level and Fill and its "Seat" ObjectValue, and the house piece is hidden (never destroyed) with those attributes
-- stashed, so Eat finds only the shown one; a builder that errors or returns no Model leaves the house piece. The
-- table's tongs (TableSlot) are the earliest-seated diner's who has Tongs, the next earliest's when they stand, the
-- house's when none has. Each slot's house size is Kit.Food.Setting.<Slot> (a Vector3).
-- Mirror of studio/services/ServerScriptService/DalbitFood/Setting.luau in the project folder.
local Setting = {}

type Memo = { { part: any, Transparency: number, CanQuery: boolean } }
type Flair = { id: any, model: any, memo: Memo, attrs: { [string]: any } }
type Place = { house: { [string]: any }, flair: { [string]: Flair? } }
type Occupant = { char: any, player: any?, at: number }
type State = {
	parts: { any },
	memo: Memo?,
	layout: any?,
	top: number?, -- the table top's world Y
	plans: { [any]: any }, -- seat -> its place's planned pieces
	places: { [any]: Place },
	occupants: { [any]: Occupant },
	centre: { [string]: any }?,
	missing: { string }?, -- the centre pieces with no room (Setting.report)
	tongs: Flair?,
	ring: number, -- spots handed out on the fallback ring
}

local states: { [string]: State } = {}
local flair: { [any]: any } = {}
local sitOrder = 0 -- counts sittings, so the earliest-seated diner has the lowest
Setting.builders = {} :: { [string]: any }

local function stateOf(key: string): State
	local s = states[key]
	if not s then
		s = { parts = {}, plans = {}, places = {}, occupants = {}, ring = 0 }
		states[key] = s
	end
	return s
end

-- hides every part not named in keep, remembering its exact values; returns the memo
function Setting.hide(parts: { any }, keep: { [string]: boolean }): Memo
	local memo = {}
	for _, p in parts do
		if not keep[p.Name] then
			table.insert(memo, { part = p, Transparency = p.Transparency, CanQuery = p.CanQuery })
			p.Transparency = 1
			p.CanQuery = false
		end
	end
	return memo
end

-- puts back what hide changed, exactly
function Setting.restore(memo: Memo)
	for _, m in memo do
		m.part.Transparency = m.Transparency
		m.part.CanQuery = m.CanQuery
	end
end

-- ---------------------------------------------------------------- the game's modules (required on first use, so the
-- offline tests load this module without a game)
local mods
local function M()
	if not mods then
		local ServerStorage = game:GetService("ServerStorage")
		local here = script.Parent
		mods = {
			Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit")),
			Tables = require(here:WaitForChild("Tables")),
			FoodModels = require(here:WaitForChild("FoodModels")),
			SettingModels = require(here:WaitForChild("SettingModels")),
			SettingLayout = require(here:WaitForChild("SettingLayout")),
			Players = game:GetService("Players"),
			CollectionService = game:GetService("CollectionService"),
		}
	end
	return mods
end

local function alive(p): boolean
	return p.Parent ~= nil
end

local function prune(s: State)
	for i = #s.parts, 1, -1 do
		if not alive(s.parts[i]) then
			table.remove(s.parts, i)
		end
	end
end

function Setting.register(key: string, parts: { any })
	local s = stateOf(key)
	prune(s)
	local added = {}
	for _, p in parts do
		if not table.find(s.parts, p) then
			table.insert(s.parts, p)
			table.insert(added, p)
		end
	end
	if s.memo then
		for _, m in Setting.hide(added, M().Kit.Food.Table.KeepVisible) do
			table.insert(s.memo, m)
		end
	end
end

local function child(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Instance
end

local function settingsFolder(key: string): Instance
	local food = M().Kit.Food
	return child(child(child(workspace, food.Eat.WorkspaceFolder), food.Table.SettingsFolder), key)
end

-- ---------------------------------------------------------------- the layout
-- a world direction's plan bearing (degrees), as Kit.yaw takes it
local function bearing(v: Vector3): number
	return math.deg(math.atan2(-v.Z, v.X))
end

-- the hidden setting's plate nearest the seat, or nil
local function platePart(s: State, seat: BasePart): BasePart?
	local plateName = M().Kit.Food.Table.SettingPlate
	local best, bestD = nil, math.huge
	for _, p in s.parts do
		if p.Name == plateName and alive(p) then
			local d = (p.Position - seat.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

-- rays that skip the laid food, the diners and the NPCs (the hidden empty setting is not queryable)
local function rayParams(): RaycastParams
	local m = M()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	local food = workspace:FindFirstChild(m.Kit.Food.Eat.WorkspaceFolder)
	if food then
		table.insert(skip, food)
	end
	for _, p in m.Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, npc in m.CollectionService:GetTagged(m.Kit.Npc.Tag) do
		table.insert(skip, npc)
	end
	params.FilterDescendantsInstances = skip
	return params
end

-- the table top's world Y: the empty setting's plates' feet (a Kit.cylinder's local X is its height); without them,
-- the highest level face rays find within Lift and Drop of the grill's cooking plane where each seat's plate would
-- stand (a plate's width past the grill's rim toward the seat); else the cooking plane
local function topOf(s: State, key: string, plane: CFrame, panR: number): number
	local m = M()
	local plateName = m.Kit.Food.Table.SettingPlate
	local y = nil
	for _, p in s.parts do
		if p.Name == plateName and alive(p) then
			local foot = p.Position.Y - p.Size.X / 2
			y = if y then math.min(y, foot) else foot
		end
	end
	if y then
		return y
	end
	local cfg = m.Kit.Food.Setting
	local params = rayParams()
	local c = plane.Position
	local d = panR + cfg.RimT + cfg.Gap + m.FoodModels.footprint("Plate")
	for _, seat in m.Tables.seatsOf(key) do
		local toward = Vector3.new(seat.Position.X - c.X, 0, seat.Position.Z - c.Z)
		if toward.Magnitude > 0 then
			local at = c + toward.Unit * d
			local hit = workspace:Raycast(Vector3.new(at.X, c.Y + cfg.Lift, at.Z),
				Vector3.new(0, -(cfg.Lift + cfg.Drop), 0), params)
			if hit and hit.Normal.Y > cfg.Level then
				y = if y then math.max(y, hit.Position.Y) else hit.Position.Y
			end
		end
	end
	return y or c.Y
end

-- onTop for the layout: rays down from cfg.Lift above the top at the circle's centre and cfg.Rays points round its
-- rim must each meet an up-facing face within TopTolerance of the top (rayParams' skips; the table number is
-- queryable and fails it)
local function onTopFor(top: number, cfg): (number, number, number) -> boolean
	local params = rayParams()
	local down = Vector3.new(0, -(cfg.Lift + cfg.Drop), 0)
	local function meets(x: number, z: number): boolean
		local hit = workspace:Raycast(Vector3.new(x, top + cfg.Lift, z), down, params)
		return hit ~= nil and math.abs(hit.Position.Y - top) <= cfg.TopTolerance and hit.Normal.Y > cfg.Level
	end
	return function(x: number, z: number, r: number): boolean
		if not meets(x, z) then
			return false
		end
		for k = 0, cfg.Rays - 1 do
			local a = 2 * math.pi * k / cfg.Rays
			if not meets(x + r * math.cos(a), z + r * math.sin(a)) then
				return false
			end
		end
		return true
	end
end

local ORDER = { "Plate", "Utensils", "Cup", "Dish" }
-- how a place was fitted (Setting.report): as laid out, mirrored, or over whatever was there
local FIT = { "laid", "mirrored" }

-- a place's pieces round plate centre p (world, on the top) for a diner facing f, with right `right` (unit, level):
-- each { at (the model's point), circles { {x, z, r} } }; side 1 lays the utensils on the diner's right, -1 mirrors
local function placePieces(p: Vector3, f: Vector3, right: Vector3, side: number)
	local m = M()
	local cfg = m.Kit.Food.Setting
	local plateR = m.FoodModels.footprint("Plate")
	local cupR = m.FoodModels.footprint("SojuGlass")
	local uL, uW = m.SettingModels.half("Utensils")
	local dL, dW = m.SettingModels.half("Dish")
	local gap = cfg.Gap
	local function at(a: number, b: number): Vector3
		return p + right * a + f * b
	end
	local pieces = {}
	pieces.Plate = { at = p, circles = { { p.X, p.Z, plateR } } }
	-- the utensils: a capsule along f, a row of circles of its half width
	local ua = side * (plateR + gap + uW)
	local uc = {}
	local n = math.max(1, math.ceil((uL - uW) / uW))
	for i = 0, n do
		local q = at(ua, -uL + uW + 2 * (uL - uW) * i / n)
		table.insert(uc, { q.X, q.Z, uW })
	end
	pieces.Utensils = { at = at(ua, 0), circles = uc }
	local fore = cfg.Fore * plateR
	local g = at(-side * (plateR + gap + cupR), fore)
	pieces.Cup = { at = g, circles = { { g.X, g.Z, cupR } } }
	-- the dish lies along f, toward the diner
	local dc = at(-side * (plateR + gap + dW), -fore)
	local dish = {}
	for _, e in { -1, 1 } do
		local q = dc + f * (e * (dL - dW))
		table.insert(dish, { q.X, q.Z, dW })
	end
	pieces.Dish = { at = dc, circles = dish }
	return pieces
end

-- every circle of a place's pieces (but the plate's, with butPlate)
local function circlesOf(pieces, butPlate: boolean?): { { number } }
	local all = {}
	for _, name in ORDER do
		if not (butPlate and name == "Plate") then
			for _, c in pieces[name].circles do
				table.insert(all, c)
			end
		end
	end
	return all
end

-- plans every seat's place on the layout: as laid out, else mirrored, else as laid out over whatever is there
local function planPlaces(s: State, key: string, centre: Vector3)
	local m = M()
	local cfg = m.Kit.Food.Setting
	for _, seat in m.Tables.seatsOf(key) do
		local plate = platePart(s, seat)
		local seatAt = Vector3.new(seat.Position.X, s.top, seat.Position.Z)
		local p
		if plate then
			p = Vector3.new(plate.Position.X, s.top, plate.Position.Z)
		else
			-- no empty-setting plate to stand in for: between the seat and the grill, past the grill's rim
			local toward = seatAt - centre
			local _, panR = m.Tables.plane(key)
			local d = panR + cfg.RimT + cfg.Gap + m.FoodModels.footprint("Plate")
			p = centre + (if toward.Magnitude > 0 then toward.Unit else Vector3.xAxis) * d
		end
		local f = p - seatAt
		if f.Magnitude < cfg.Gap then
			f = centre - seatAt
		end
		f = Vector3.new(f.X, 0, f.Z).Unit
		local right = f:Cross(Vector3.yAxis)
		local chosen = nil
		-- the plate keeps the empty setting's spot (it may overhang the top's border strip), tested for clearance only
		local plateR = m.FoodModels.footprint("Plate")
		for i, side in { 1, -1 } do
			local pieces = placePieces(p, f, right, side)
			if s.layout:clear(p.X, p.Z, plateR) and s.layout:fitsAll(circlesOf(pieces, true)) then
				chosen = pieces
				chosen.fit = FIT[i]
				break
			end
		end
		if not chosen then
			chosen = placePieces(p, f, right, 1)
			chosen.fit = "over"
		end
		s.layout:takeAll(circlesOf(chosen))
		chosen.f = f
		s.plans[seat] = chosen
	end
end

-- builds the table's layout (once a sitting, after the empty setting is hidden)
local function layoutOf(s: State, key: string)
	if s.layout then
		return s.layout
	end
	local m = M()
	local plane, panR = m.Tables.plane(key)
	if not plane then
		return nil
	end
	local cfg = m.Kit.Food.Setting
	s.top = topOf(s, key, plane, panR)
	local centre = Vector3.new(plane.Position.X, s.top, plane.Position.Z)
	local reach = 0
	for _, seat in m.Tables.seatsOf(key) do
		reach = math.max(reach, (Vector3.new(seat.Position.X, s.top, seat.Position.Z) - centre).Magnitude)
	end
	s.layout = m.SettingLayout.new(cfg, centre.X, centre.Z, panR, reach, onTopFor(s.top :: number, cfg))
	planPlaces(s, key, centre)
	return s.layout
end

-- a world point on the top as the plan's (x, y, z)
local function planOf(s: State, v: Vector3): (number, number, number)
	return v.X, -v.Z, (s.top :: number) - M().Kit.Y0
end

-- ---------------------------------------------------------------- laying
local function tagFood(model: Model, kind: string, item: string?, level: string?, fill: number?)
	local E = M().Kit.Food.Eat
	model:SetAttribute(E.KindAttribute, kind)
	if item then
		model:SetAttribute(E.ItemAttribute, item)
	end
	if level then
		model:SetAttribute(E.LevelAttribute, level)
	end
	if fill then
		model:SetAttribute(E.FillAttribute, fill)
	end
end

-- lays the centre: the tool rest, the banchan, the lettuce basket, each nearest the grill; a piece with no room is
-- left out (warned)
local function layCentre(s: State, key: string, layout)
	local m = M()
	local cfg = m.Kit.Food.Setting
	local folder = settingsFolder(key)
	local grill = layout:taken()[1]
	local centre = Vector3.new(grill[1], s.top, grill[2])
	local laid = {}
	local missing = {}
	local function spotFor(r: number, name: string): (number?, number?, number?, number?)
		local x, z = layout:nearest(r)
		if not x then
			table.insert(missing, name)
			return nil
		end
		local v = Vector3.new(x, s.top, z)
		local px, py, pz = planOf(s, v)
		return px, py, pz, bearing(v - centre)
	end
	-- the tool rest lies across the line from the grill (its length tangent to the grill): a row of circles its half
	-- width across, along it
	local tl, tw = m.SettingModels.half("Tools")
	local tx, tz = layout:nearestShape(function(px: number, pz: number)
		local out = {}
		local d = Vector3.new(px, 0, pz) - Vector3.new(centre.X, 0, centre.Z)
		if d.Magnitude < tw then
			return { { px, pz, tl } } -- at the centre: no tangent (the grill's clearance rules it out)
		end
		local t = d.Unit:Cross(Vector3.yAxis)
		local n = math.max(1, math.ceil((tl - tw) / tw))
		for i = 0, n do
			local q = Vector3.new(px, 0, pz) + t * (-(tl - tw) + 2 * (tl - tw) * i / n)
			table.insert(out, { q.X, q.Z, tw })
		end
		return out
	end)
	if tx then
		local v = Vector3.new(tx, s.top, tz)
		local x, y, z = planOf(s, v)
		local built = m.SettingModels.tools(folder, x, y, z, bearing(v - centre) + 90)
		laid.ToolRest = built.model
		laid.Tongs = built.tongs
	else
		table.insert(missing, "ToolRest")
	end
	local x, y, z, yaw
	local seats = #m.Tables.seatsOf(key)
	local n = cfg.Banchan
	if m.Tables.size(key) == m.Kit.Grills.Communal.Size then
		n = math.ceil(seats * cfg.TrenchBanchan / cfg.TrenchStools)
	elseif seats <= cfg.SmallSeats then
		n = cfg.SmallBanchan
	end
	local foods = m.Kit.Finish.Banchan
	local rng = Random.new(#key)
	for i = 1, n do
		x, y, z, yaw = spotFor(m.FoodModels.footprint("Banchan"), "Banchan")
		if x then
			local built = m.FoodModels.banchan(folder, x, y, z, yaw, foods[(i - 1) % #foods + 1],
				{ seed = rng:NextInteger(1, 1e6) })
			tagFood(built.model, "Banchan", cfg.BanchanItem, m.Kit.Food.Models.Levels[1])
		end
	end
	x, y, z, yaw = spotFor((m.SettingModels.half("Basket")), "LettuceBasket")
	if x then
		laid.Basket = m.SettingModels.basket(folder, x, y, z, yaw, rng:NextInteger(1, 1e6)).model
	end
	if #missing > 0 then
		warn("Setting: no room at " .. key .. " for " .. table.concat(missing, ", "))
	end
	s.centre = laid
	s.missing = missing
end

-- an ObjectValue "Seat" on a place's model naming its seat
local function seatRef(model: Instance, seat: any)
	local ref = Instance.new("ObjectValue")
	ref.Name = "Seat"
	ref.Value = seat
	ref.Parent = model
end

-- lays the seat's place from its plan
local function layPlace(s: State, key: string, seat: BasePart)
	local m = M()
	local plan = s.plans[seat]
	if not plan then
		return
	end
	local folder = settingsFolder(key)
	local house = {}
	local yawF = bearing(plan.f)
	local x, y, z = planOf(s, plan.Plate.at)
	local plate = m.FoodModels.plate(folder, x, y, z, 0).model
	plate.Name = "Plate_" .. seat.Name
	seatRef(plate, seat)
	house.Plate = plate
	x, y, z = planOf(s, plan.Utensils.at)
	local u = m.SettingModels.utensils(folder, x, y, z, yawF)
	u.model.Name = "Utensils_" .. seat.Name
	house.Chopsticks = u.chopsticks
	x, y, z = planOf(s, plan.Cup.at)
	-- the glass keeps FoodModels' name: Eat counts a glass's sips by it (Kit.Food.Eat.Sips)
	local glass = m.FoodModels.sojuGlass(folder, x, y, z, yawF, { fill = 0 }).model
	seatRef(glass, seat)
	tagFood(glass, "Glass", nil, nil, 0)
	house.Cup = glass
	x, y, z = planOf(s, plan.Dish.at)
	-- its wells along the diner's line, the ssamjang nearer the diner
	m.SettingModels.dish(folder, x, y, z, yawF + 180, #seat.Name).model.Name = "Dish_" .. seat.Name
	s.places[seat] = { house = house, flair = {} }
end

-- ---------------------------------------------------------------- flair
local STASH = { "KindAttribute", "ItemAttribute", "LevelAttribute", "FillAttribute" } -- Kit.Food.Eat's names

local function baseParts(model: Instance): { BasePart }
	local out = {}
	if model:IsA("BasePart") then
		table.insert(out, model)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local function unwear(f: Flair?, house: any)
	if not f then
		return
	end
	if f.model.Parent then
		f.model:Destroy()
	end
	Setting.restore(f.memo)
	if house then
		for name, v in f.attrs do
			house:SetAttribute(name, v)
		end
	end
end

-- builds item id's flair for slot over the house piece; nil when there is no builder, the builder fails or it returns
-- no Model
local function wear(slot: string, id: any, house: any): Flair?
	local build = Setting.builders[slot]
	if not build or not (house and house.Parent) then
		return nil
	end
	local ok, model = pcall(build, id)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		if not ok then
			warn("Setting: the " .. slot .. " flair " .. tostring(id) .. ": " .. tostring(model))
		end
		return nil
	end
	for _, p in baseParts(model) do
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = false
	end
	model:PivotTo(house:GetPivot())
	local E = M().Kit.Food.Eat
	local attrs = {}
	for _, a in STASH do
		local name = E[a]
		local v = house:GetAttribute(name)
		if v ~= nil then
			attrs[name] = v
			model:SetAttribute(name, v)
			house:SetAttribute(name, nil)
		end
	end
	local seatRef = house:FindFirstChild("Seat")
	if seatRef and seatRef:IsA("ObjectValue") then
		seatRef:Clone().Parent = model
	end
	model.Parent = house.Parent
	return { id = id, model = model, memo = Setting.hide(baseParts(house), {}), attrs = attrs }
end

-- the seat's place wears its diner's flair (none for an empty seat or an NPC)
local function dress(s: State, seat: any)
	local place = s.places[seat]
	if not place then
		return
	end
	local occ = s.occupants[seat]
	local set = occ and occ.player and flair[occ.player]
	for _, slot in M().Kit.Food.Setting.Slots do
		local want = set and set[slot]
		local cur = place.flair[slot]
		if not (cur and cur.id == want) then
			unwear(cur, place.house[slot])
			place.flair[slot] = if want ~= nil then wear(slot, want, place.house[slot]) else nil
		end
	end
end

-- the table's tongs: the earliest-seated diner's with Tongs, else the house's
local function dressTongs(s: State)
	local house = s.centre and s.centre.Tongs
	if not house then
		return
	end
	local slot = M().Kit.Food.Setting.TableSlot
	local best, bestAt = nil, math.huge
	for _, occ in s.occupants do
		local set = occ.player and flair[occ.player]
		if set and set[slot] ~= nil and occ.at < bestAt then
			best, bestAt = set[slot], occ.at
		end
	end
	local cur = s.tongs
	if cur and cur.id == best then
		return
	end
	unwear(cur, house)
	s.tongs = if best ~= nil then wear(slot, best, house) else nil
end

-- ---------------------------------------------------------------- the sitting
function Setting.seat(key: string)
	local s = stateOf(key)
	local m = M()
	prune(s)
	if not s.memo then
		s.memo = Setting.hide(s.parts, m.Kit.Food.Table.KeepVisible)
	end
	local layout = layoutOf(s, key)
	if not layout then
		return
	end
	if not s.centre then
		layCentre(s, key, layout)
	end
	local changed = false
	for _, seat in m.Tables.seatsOf(key) do
		local h = seat.Occupant
		local char = h and h.Parent
		local occ = s.occupants[seat]
		if char ~= (occ and occ.char) then
			changed = true
			if char then
				sitOrder += 1
				s.occupants[seat] = { char = char, player = m.Players:GetPlayerFromCharacter(char), at = sitOrder }
				if not s.places[seat] then
					layPlace(s, key, seat)
				end
			else
				s.occupants[seat] = nil
			end
			dress(s, seat)
		end
	end
	if changed then
		dressTongs(s)
	end
end

-- A fully set table for checks and captures: the sitting's setting with a place laid at every seat, sat or not.
function Setting.preview(key: string)
	Setting.seat(key)
	local s = states[key]
	if s and s.layout then
		for _, seat in M().Tables.seatsOf(key) do
			if not s.places[seat] then
				layPlace(s, key, seat)
			end
		end
	end
end

-- How the table's setting fitted (after seat or preview): { places = { ["<seat's parent>.<seat>"] = "laid"|"mirrored"|
-- "over" }, missing = { centre pieces with no room }, parts = the BaseParts laid, ring = the spots handed out on the
-- fallback ring (no free spot left) }.
function Setting.report(key: string)
	local s = states[key]
	local out = { places = {}, missing = {}, parts = 0, ring = 0 }
	if not s then
		return out
	end
	out.ring = s.ring
	for seat, plan in s.plans do
		out.places[seat.Parent.Name .. "." .. seat.Name] = plan.fit
	end
	out.missing = s.missing or {}
	local food = workspace:FindFirstChild(M().Kit.Food.Eat.WorkspaceFolder)
	local settings = food and food:FindFirstChild(M().Kit.Food.Table.SettingsFolder)
	local mine = settings and settings:FindFirstChild(key)
	if mine then
		for _, d in mine:GetDescendants() do
			if d:IsA("BasePart") then
				out.parts += 1
			end
		end
	end
	return out
end

function Setting.clear(key: string)
	local s = states[key]
	if not s then
		return
	end
	local food = workspace:FindFirstChild(M().Kit.Food.Eat.WorkspaceFolder)
	local settings = food and food:FindFirstChild(M().Kit.Food.Table.SettingsFolder)
	local mine = settings and settings:FindFirstChild(key)
	if mine then
		mine:ClearAllChildren()
	end
	s.layout, s.top, s.centre, s.missing, s.tongs, s.ring = nil, nil, nil, nil, nil, 0
	table.clear(s.plans)
	table.clear(s.places)
	table.clear(s.occupants)
	if s.memo then
		Setting.restore(s.memo)
		s.memo = nil
	end
end

function Setting.spot(key: string, r: number): (number, number, number, number)
	local s = stateOf(key)
	local m = M()
	local cfg = m.Kit.Food.Setting
	-- a table not sat has its empty setting shown: no layout is made over it
	local layout = if s.memo then layoutOf(s, key) else nil
	local plane, panR = m.Tables.plane(key)
	local top = s.top or (plane :: CFrame).Position.Y
	local centre = Vector3.new(plane.Position.X, top, plane.Position.Z)
	local v
	if layout then
		local x, z = layout:nearest(r)
		if x then
			v = Vector3.new(x, top, z)
		end
	end
	if not v then
		-- no free spot: round a ring just past the grill's rim from plan east, an item's width apart
		local ringR = panR + cfg.RimT + cfg.Gap + r
		local a = s.ring * 2 * (r + cfg.Gap) / ringR
		s.ring += 1
		v = centre + Vector3.new(math.cos(a), 0, -math.sin(a)) * ringR
	end
	return v.X, -v.Z, top - m.Kit.Y0, bearing(v - centre)
end

function Setting.plateOf(key: string, seat: any): Model?
	local s = states[key]
	local place = s and s.places[seat]
	if not place then
		return nil
	end
	local shown = place.flair.Plate
	local mdl = if shown then shown.model else place.house.Plate
	return if mdl and mdl.Parent then mdl else nil
end

-- every BasePart a marked instance stands for
local function partsOf(d: Instance): { BasePart }
	if d:IsA("BasePart") then
		return { d }
	end
	local out = {}
	if d:IsA("Model") or d:IsA("Folder") then
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(out, p)
			end
		end
	end
	return out
end

local started = false
function Setting.start()
	if started then
		return
	end
	started = true
	local attr = M().Kit.Grills.SettingOf
	local function look(d: Instance)
		local key = d:GetAttribute(attr)
		if type(key) == "string" then
			Setting.register(key, partsOf(d))
		end
	end
	for _, d in workspace:GetDescendants() do
		look(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		-- a Model's parts are added after it: its key is read once it is filled
		if d:GetAttribute(attr) ~= nil then
			task.defer(look, d)
		end
	end)
end

-- ---------------------------------------------------------------- flair (6c)
function Setting.equip(player: any, set: any?)
	flair[player] = set
	for _, s in states do
		local mine = false
		for seat, occ in s.occupants do
			if occ.player == player then
				dress(s, seat)
				mine = true
			end
		end
		if mine then
			dressTongs(s)
		end
	end
end

function Setting.flairOf(player: any): any?
	return flair[player]
end

function Setting.flairBuilder(slot: string, fn: any)
	Setting.builders[slot] = fn
end

return Setting
