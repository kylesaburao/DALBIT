--!strict
-- One server-validated OPEN prompt at the aperture, reachable from either
-- side. Only the closed leaf cores obstruct travel. The server observes
-- occupied passages during a requested cycle and sleeps between requests.
local Collection = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Shared = require("./Residence93Shared")
local Door, Kit, N = Shared.Door, Shared.Kit, Shared.Names

type Passage = {
	model: Model,
	sensor: BasePart,
	cores: { BasePart },
	prompt: ProximityPrompt,
	state: typeof(Door.new()),
}

local function occupied(sensor: BasePart, players: { Player }): boolean
	for _, player in players do
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil then
			local p = sensor.CFrame:PointToObjectSpace(root.Position)
			if Door.occupied(sensor.Size.X, sensor.Size.Y, p.X, p.Y, p.Z) then
				return true
			end
		end
	end
	return false
end

local function solid(p: Passage, closed: boolean)
	for _, core in p.cores do
		core.CanCollide = closed
	end
end

local function advance(p: Passage, now: number, contact: number?)
	local state = p.state
	local previous = state.target
	Door.step(state, now, contact)
	if previous ~= state.target then
		p.model:SetAttribute(Door.Command, Door.command(state))
		p.prompt.Enabled = state.target == 0
	end
end

local function passage(scope: Shared.Lifetime, model: Model, label: string): Passage
	local sensor = assert(model.PrimaryPart, model.Name)
	local cores: { BasePart } = {}
	for _, leaf in model:GetChildren() do
		if leaf:IsA("Model") and leaf:GetAttribute(Door.Travel) ~= nil then
			local core = assert(leaf.PrimaryPart, leaf.Name)
			table.insert(cores, core)
		end
	end
	assert(#cores > 0 and sensor:FindFirstChild(N.Ref.Target) == nil, "invalid private portal " .. model.Name)
	-- Both the existing aim selector and the server sight test exclude
	-- this door's own leaf, while keeping every other wall in the ray.
	local ref = scope:add(Instance.new("ObjectValue"))
	ref.Name, ref.Value, ref.Parent = N.Ref.Target, model, sensor
	local point = scope:add(Instance.new("Attachment"))
	point.Name, point.Parent = N.Tag.Prompt, sensor
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = N.Tag.Prompt, "OPEN", label
	prompt.MaxActivationDistance = Kit.Seats.Distance
	prompt.HoldDuration = Kit.Seats.HoldDuration
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, -Kit.Display.ScreenPrompt)
	prompt:AddTag(N.Tag.Prompt)
	prompt.Parent = point
	return { model = model, sensor = sensor, cores = cores, prompt = prompt, state = Door.new() }
end

local function bind(root: Instance, scope: Shared.Lifetime, check: Shared.Measure)
	local active: { [Passage]: boolean } = {}
	local timer: thread? = nil
	local function scan()
		timer = nil
		local now, players = workspace:GetServerTimeNow(), Players:GetPlayers()
		for p in active do
			advance(p, now, if occupied(p.sensor, players) then 0 else nil)
			if p.state.target == 0 and now >= p.state.finish then
				solid(p, true)
				active[p] = nil
			end
		end
		if next(active) ~= nil then
			timer = task.delay(Door.Scan, scan)
		end
	end
	for _, model in Collection:GetTagged(Door.Tag) do
		local label = Door.Private[model.Name]
		if label == nil or not model:IsA("Model") or not model:IsDescendantOf(root) then
			continue
		end
		local p = passage(scope, model, label)
		local point = p.prompt.Parent :: Attachment
		solid(p, true)
		scope:add(function()
			solid(p, false)
			p.model:SetAttribute(Door.Command, nil)
		end)
		scope:add(p.prompt.Triggered:Connect(function(player)
			if check(player, p.prompt, point, p.model) == nil then
				return
			end
			solid(p, false)
			advance(p, workspace:GetServerTimeNow(), Door.Open + Door.Hold)
			active[p] = true
			if timer == nil then
				timer = task.delay(Door.Scan, scan)
			end
		end))
	end
	scope:add(function()
		if timer ~= nil then
			task.cancel(timer)
		end
		table.clear(active)
	end)
end

return table.freeze({ bind = bind })
