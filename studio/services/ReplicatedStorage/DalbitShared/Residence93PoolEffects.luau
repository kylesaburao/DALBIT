--!strict
-- Local to a streamed lap pool. Only a swimming transition can wet the
-- player's shoes. Prints follow actual deck hits and never take part in
-- movement, interaction or physics. Distances in local space are studs.
local Kit = require("./Kit")
local Scope = require("./Scope")
local Rules = require("./Residence93Pool")
local Buoyancy = require("./Residence93Buoyancy")
local M, P = Kit.DataCentre.MetresPerStud, Kit.Palette
local WET_TIME, DRY_TIME, RING_TIME = 6, 3.4, 0.85
local SEGMENTS = 16
local ANGLE = 2 * math.pi / SEGMENTS
local STRIDE, MARGIN, GAP = 0.52 / M, 0.17, 0.003 / M
local DOWN = Vector3.yAxis * -Kit.Plan.AVATAR_H
local PRINT, WAVE = "WetFootprint", "SwimRipple"
local FLOOR, DECK, DRY = "HonedStone", "PoolDeck", "DryDeck"
local SHAPE = table.freeze({ decor = true, CastShadow = false })
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
type Pool = Buoyancy.Pool
type Mark = { parts: { Part }, age: number, centre: Vector3? }

local function part(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	Kit.finish(p, if name == PRINT then P.BlackStone else P.Ceramic, SHAPE)
	p.CanQuery = false
	return p
end

local function ripple(centre: Vector3): Mark
	local parts: { Part } = {}
	for _ = 1, SEGMENTS do
		table.insert(parts, part(WAVE))
	end
	return { parts = parts, age = 0, centre = centre }
end

-- Keep every segment within the fitted sheet even at a corner.
local function ring(pool: Pool, mark: Mark, centre: Vector3)
	local t = math.min(1, mark.age / RING_TIME)
	local radius = (0.15 + 0.54 * (2 * t - t * t)) / M
	local half = radius * math.tan(ANGLE / 2)
	for i, p in mark.parts do
		local turn = (i - 1) * ANGLE
		local x, z = math.cos(turn), math.sin(turn)
		local a, b = centre.X + x * radius, centre.Z - z * radius
		if math.abs(a) + half <= pool.basin.halfX and math.abs(b) + half <= pool.basin.halfZ then
			p.Size = Vector3.new(GAP * 5, GAP, 2 * half)
			p.CFrame = pool.top * CFrame.new(a, GAP, b) * CFrame.Angles(0, turn, 0)
			p.Transparency = 0.58 + 0.42 * t
			p.Parent = workspace
		else
			p.Parent = nil
		end
	end
end

local function printAt(pool: Pool, root: BasePart, delta: Vector3, side: number): Mark?
	local yaw = math.atan2(-delta.X, -delta.Z)
	local foot = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0) * CFrame.new(side * 0.10 / M, 0, 0)
	local q = pool.top:PointToObjectSpace(foot.Position)
	if not Rules.deck(pool.basin, q.X, q.Z, MARGIN, M) then
		return nil
	end
	local filter = RaycastParams.new()
	filter.FilterDescendantsInstances = { (assert(root.Parent, root.Name)) }
	local hit = workspace:Raycast(foot.Position, DOWN, filter)
	if hit == nil or hit.Instance.Name ~= FLOOR or hit.Normal.Y < 0.99 then
		return nil
	end
	local owner = hit.Instance.Parent
	if owner == nil or (owner.Name ~= DECK and owner.Name ~= DRY) then
		return nil
	end
	local at = CFrame.new(hit.Position) * CFrame.Angles(0, yaw, 0)
	local parts: { Part } = {}
	local function oval(x: number, z: number, width: number, length: number)
		local p = part(PRINT)
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(GAP, width / M, length / M)
		p.CFrame = at * CFrame.new(x / M, GAP, z / M) * UPRIGHT
		p.Transparency = 0.62
		p.Parent = workspace
		table.insert(parts, p)
	end
	oval(0, 0.082, 0.085, 0.089)
	oval(0, -0.028, 0.119, 0.123)
	oval(-side * 0.032, -0.114, 0.035, 0.036)
	oval(side * 0.011, -0.109, 0.030, 0.027)
	oval(side * 0.044, -0.096, 0.022, 0.021)
	return { parts = parts, age = 0 }
end

local function destroy(mark: Mark)
	for _, p in mark.parts do
		p:Destroy()
	end
end

local function watch(scope: Scope.Scope, pool: Pool)
	local marks: { Mark } = {}
	local swimmer: BasePart? = nil
	local left, cooldown, hand = 0, 0, 1
	local remaining = 0
	local swimming, submerged = false, false
	local last: Vector3? = nil
	local function reset()
		for _, mark in marks do
			destroy(mark)
		end
		table.clear(marks)
		swimmer, last, left, cooldown, hand = nil, nil, 0, 0, 1
		swimming, submerged = false, false
	end
	scope:add(reset)
	local function step(dt: number, root: BasePart, wet: boolean, depth: number?, walker: Humanoid?)
		if swimmer ~= nil and swimmer ~= root then
			reset()
		end
		if not wet and swimmer == nil then
			return
		end
		for i = #marks, 1, -1 do
			local mark = marks[i]
			local centre = mark.centre
			mark.age += dt
			if mark.age >= (if centre then RING_TIME else DRY_TIME) then
				destroy(mark)
				table.remove(marks, i)
			elseif centre then
				ring(pool, mark, centre)
			else
				for _, p in mark.parts do
					p.Transparency = 0.62 + 0.38 * mark.age / DRY_TIME
				end
			end
		end
		cooldown = math.max(0, cooldown - dt)
		local surfacing = (submerged and (depth == nil or depth <= root.Size.Y / 2))
			or (swimming and not wet and depth ~= nil)
		if (wet and not swimming or surfacing) and cooldown == 0 then
			local centre = pool.top:PointToObjectSpace(root.Position)
			local wave = ripple(centre)
			ring(pool, wave, centre)
			table.insert(marks, wave)
			cooldown = RING_TIME / 2
		end
		swimming = wet
		submerged = wet and not surfacing and (submerged or (depth ~= nil and depth > root.Size.Y))
		if wet then
			swimmer, last, left, remaining = root, root.Position, WET_TIME, 6
			return
		end
		left = math.max(0, left - dt)
		if left == 0 then
			if #marks == 0 then
				reset()
			end
			return
		end
		if walker == nil or walker.Sit then
			return
		end
		local status = walker:GetState()
		if status ~= Enum.HumanoidStateType.Running and status ~= Enum.HumanoidStateType.Landed then
			return
		end
		local pos = root.Position
		local q = pool.top:PointToObjectSpace(pos)
		local delta = pos - (last or pos)
		local flat = Vector3.new(delta.X, 0, delta.Z)
		if flat.Magnitude >= STRIDE then
			last = pos
			if not Rules.near(pool.basin, q.X, q.Z, M) then
				left = 0
				return
			end
			local mark = printAt(pool, root, flat, hand)
			if mark then
				table.insert(marks, mark)
				hand = -hand
				remaining -= 1
				if remaining == 0 then
					left = 0
				end
			end
		end
	end
	return { reset = reset, step = step }
end
return table.freeze({ watch = watch })
