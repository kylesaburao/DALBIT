--!strict
-- The fleet's steer-round on the server (brief 69 item 17; the pure rules are SkyCarSteer's): each flying fleet car
-- looks ahead along its planned flight every Kit.SkyCar.SteerRound.LookEvery seconds for a piloted car (a Model beside
-- it in the car folder with SkyCarNames.Attr.Piloted set) and publishes the ease SkyCarSteer decides as the car's Steer
-- and SteerAt (Steer first). SkyCarFleet poses its flying cars through frame, so the server's car, where its welded
-- riders sit, is where every client draws it (SkyCarMotion adds the same offset). The eases are kept per car in this
-- object (weak keys: a removed car's go with it); a new flight (a new Start) drops the last flight's and clears both
-- attributes.
--   SkyCarSteering.new(cfg) -> Steering           cfg: Kit.SkyCar
--   steering.frame(car, plan, since, t) -> CFrame   the car's pose at since into its flight (SkyCarPath.pose) raised by
--                                                   its offset at the server clock t; looks ahead when due
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarSteering. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarSteering.luau.
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarSteer = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarSteer")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarCar = require("./SkyCarCar")

type Car = SkyCarCar.Car
type Config = SkyCarTypes.Config
type Ease = SkyCarSteer.Ease

export type Steering = {
	frame: (car: Car, plan: SkyCarPath.Plan, since: number, t: number) -> CFrame,
}

-- one car's eases this flight and when it next looks ahead
type Record = { start: number, cur: Ease?, prev: Ease?, due: number }

local ATTR, CLASS = SkyCarNames.Attr, SkyCarNames.Class
-- the records' keys are weak, so a car the fleet lets go of takes its record with it
local WEAK = table.freeze({ __mode = "k" })

local SkyCarSteering = {}

function SkyCarSteering.new(cfg: Config): Steering
	local s = cfg.SteerRound
	local count = math.floor(s.LookAhead / s.LookStep) + 1
	local records: { [Model]: Record } = {}
	setmetatable(records, WEAK)
	local samples: { SkyCarSteer.Sample } = {}
	for k = 1, count do
		samples[k] = { x = 0, y = 0, z = 0, height = 0 }
	end
	local others: { SkyCarSteer.Other } = {}

	-- the piloted cars in model's folder, into others (reused; rebuilt each look ahead)
	local function gather(model: Model)
		table.clear(others)
		local folder = model.Parent
		if folder == nil then
			return
		end
		for _, inst in folder:GetChildren() do
			if inst == model or not inst:IsA(CLASS.Model) or inst:GetAttribute(ATTR.Piloted) == nil then
				continue
			end
			local root = (inst :: Model).PrimaryPart
			if root ~= nil then
				local p, v = root.Position, root.AssemblyLinearVelocity
				table.insert(others, { x = p.X, y = p.Y, z = p.Z, vx = v.X, vy = v.Y, vz = v.Z })
			end
		end
	end

	local function wanted(car: Car, plan: SkyCarPath.Plan, since: number, held: number): number
		if not SkyCarSteer.allowed(since, SkyCarPath.duration(plan), cfg) then
			return 0
		end
		gather(car.model)
		if #others == 0 then
			return 0
		end
		for k = 1, count do
			local pose, motion = SkyCarPath.pose(plan, since + (k - 1) * s.LookStep)
			local sample = samples[k]
			sample.x, sample.y, sample.z, sample.height = pose.pos.x, pose.pos.y, pose.pos.z, motion.height
		end
		return SkyCarSteer.target(samples, count, others, held, cfg)
	end

	local function look(car: Car, rec: Record, plan: SkyCarPath.Plan, since: number, t: number)
		rec.due = t + s.LookEvery
		local cur = rec.cur
		local held = if cur ~= nil then cur.to else 0
		local ease = SkyCarSteer.next(cur, rec.prev, rec.start, t, wanted(car, plan, since, held), cfg)
		if ease == nil then
			return
		end
		rec.prev, rec.cur = cur, ease
		car.model:SetAttribute(ATTR.Steer, Vector3.new(ease.from, ease.rate, ease.to))
		car.model:SetAttribute(ATTR.SteerAt, ease.at)
	end

	local function frame(car: Car, plan: SkyCarPath.Plan, since: number, t: number): CFrame
		local model = car.model
		local rec = records[model]
		if rec == nil or rec.start ~= car.start then
			rec = { start = car.start, cur = nil, prev = nil, due = t }
			records[model] = rec
			model:SetAttribute(ATTR.Steer, nil)
			model:SetAttribute(ATTR.SteerAt, nil)
		end
		if t >= rec.due then
			look(car, rec, plan, since, t)
		end
		local offset = SkyCarSteer.offset(rec.cur, rec.prev, rec.start, t, cfg)
		return SkyCarCar.frame((SkyCarPath.pose(plan, since))) + Vector3.yAxis * offset
	end

	return { frame = frame }
end

return table.freeze(SkyCarSteering)
