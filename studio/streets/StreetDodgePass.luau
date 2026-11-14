--!strict
-- The street's pass over the sky cars (brief 69 item 15: pedestrians step aside as a sky car comes low), run by the
-- Streets script every Kit.Streets.Tick: the runtime glue round StreetDodge, which decides. Each pass it takes the
-- street bodies' feet (the walkers' and the leaving guests' with bodies), reads the cars once (the Models in
-- Workspace[Kit.SkyCar.Names.CarFolder], each by its PrimaryPart, the car's Root), measures only those whose Root is in
-- StreetDodge.band (its model's bounding box gives the footprint's radius; its velocity is its Root's travel since the
-- last pass), and sets each body's order (Walker.dodge): the first of StreetDodge's spots with room (NpcWalk.fits), or
-- where it stands when none has room (warned once until its order ends), or nil when no car threatens it. StreetWalk
-- obeys the order. A body walking a piece with no order gets the waypoint round a still car on its way there
-- (Walker.around, StreetDodge.around from its feet to Walker.heading), or nil. A pass that errors is warned and clears
-- every order and waypoint, so no body is held by a stale one. Sky-car
-- (brief 69) maintains this module until the streets have an owner.
--
--   StreetDodgePass.new(st) -> Pass  -- the pass for the Streets script's state st (StreetState)
--     .pass(now)                     -- one pass at server time now (workspace:GetServerTimeNow())
-- State: the object owns the last pass's Root positions by car and the walkers warned for no room, each replaced or
-- cleared as the cars and orders go; nothing else reads them.
-- ModuleScript at ServerScriptService.DalbitStreets.StreetDodgePass. Mirror of studio/streets/StreetDodgePass.luau in
-- the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local StreetDodge = require("./StreetDodge")
local StreetState = require("./StreetState")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type NpcWalkApi = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcBody = require(DalbitNpcs:WaitForChild(N.Module.NpcBody)) :: NpcBodyApi
local NpcWalk = require(DalbitNpcs:WaitForChild(N.Module.NpcWalk)) :: NpcWalkApi

type Walker = StreetState.Walker
export type Pass = { pass: (now: number) -> () }

local DODGE = Kit.Streets.SkyCarDodge
local CAR_FOLDER = Kit.SkyCar.Names.CarFolder

local StreetDodgePass = {}

function StreetDodgePass.new(st: StreetState.State): Pass
	local seen: { [Model]: Vector3 } = {} -- the last pass's Root positions, by car (only cars in the band then)
	local seenAt = 0
	local warned: { [Walker]: boolean } = {}

	-- the cars whose Root is between lo and hi, as StreetDodge's Cars; seen becomes this pass's
	local function readCars(lo: number, hi: number, now: number): { StreetDodge.Car }
		local cars: { StreetDodge.Car } = {}
		local nowSeen: { [Model]: Vector3 } = {}
		local folder = workspace:FindFirstChild(CAR_FOLDER)
		local dt = now - seenAt
		if folder ~= nil then
			for _, m in folder:GetChildren() do
				local root = if m:IsA(N.Class.Model) then (m :: Model).PrimaryPart else nil
				if root ~= nil and root.Position.Y >= lo and root.Position.Y <= hi then
					local model = m :: Model
					local p = root.Position
					local was: Vector3? = seen[model]
					local v = if was ~= nil and dt > 0 then (p - was) / dt else Vector3.zero
					local _, size = model:GetBoundingBox()
					local r = math.sqrt(size.X * size.X + size.Z * size.Z) / 2
					nowSeen[model] = p
					table.insert(cars, { x = p.X, y = p.Y, z = p.Z, vx = v.X, vy = v.Y, vz = v.Z, r = r })
				end
			end
		end
		seen, seenAt = nowSeen, now
		return cars
	end

	-- wk's order from its spots (best first): the first with room, else where it stands (warned once per order)
	local function orderOf(wk: Walker, feetY: number, spots: { StreetDodge.Spot }): Vector3?
		local npc = wk.npc
		if npc == nil then
			return nil
		end
		local rootY = npc.root.Position.Y
		for _, s in spots do
			local p = Vector3.new(s.x, rootY, s.z)
			if NpcWalk.fits(p, feetY, st.cfg) then
				warned[wk] = nil
				return p
			end
		end
		if warned[wk] == nil then
			warned[wk] = true
			warn("Streets: " .. wk.name .. " has no room to step aside from a sky car; it stands where it is")
		end
		return npc.root.Position
	end

	local function run(now: number)
		local bodies: { [Walker]: StreetDodge.Body } = {}
		local function add(list: { Walker })
			for _, wk in list do
				local npc = wk.npc
				if npc ~= nil then
					local p = npc.root.Position
					bodies[wk] = { x = p.X, y = p.Y - NpcBody.rootHeight(npc), z = p.Z }
				else
					wk.dodge, wk.around = nil, nil
				end
			end
		end
		add(st.walkers)
		add(st.guests)
		local lo, hi = StreetDodge.band(bodies, DODGE)
		local cars: { StreetDodge.Car } = {}
		if lo ~= nil and hi ~= nil then
			cars = readCars(lo, hi, now)
		else
			seen, seenAt = {}, now
		end
		local asides = StreetDodge.asides(cars, bodies, DODGE)
		for wk, b in bodies do
			local spots = asides[wk]
			if spots == nil then
				wk.dodge = nil
				warned[wk] = nil
			else
				wk.dodge = orderOf(wk, b.y, spots)
			end
			local heading, npc = wk.heading, wk.npc
			local w = if wk.dodge == nil and heading ~= nil
				then StreetDodge.around(cars, b, { x = heading.X, z = heading.Z }, DODGE)
				else nil
			wk.around = if w ~= nil and npc ~= nil then Vector3.new(w.x, npc.root.Position.Y, w.z) else nil
		end
		for wk in warned do
			if bodies[wk] == nil then
				warned[wk] = nil
			end
		end
	end

	local function pass(now: number)
		local ok, err = pcall(function(): unknown
			run(now)
			return nil
		end)
		if not ok then
			warn("Streets: the sky car pass failed: " .. tostring(err))
			for _, list in { st.walkers, st.guests } do
				for _, wk in list do
					wk.dodge, wk.around = nil, nil
				end
			end
			seen, seenAt = {}, now
		end
	end

	return { pass = pass }
end

return table.freeze(StreetDodgePass)
