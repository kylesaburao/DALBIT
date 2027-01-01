--!strict
-- A single server stroke per moving fitting. Rigid groups pivot together.
-- Folded drapes instead consist of individual pleats on one common motor.
-- Buttons may be on the travelling assembly, including shower pulls.
local TweenService = game:GetService("TweenService")
local Shared = require("./Residence93Shared")
local N, Rules = Shared.Names, Shared.Rules
local S = N.Slide
local STROKE = table.freeze({
	[S.Sheer] = 1.6,
	[S.Blackout] = 1.6,
	[S.Screen] = 1.6,
	[S.ShowerDoor] = 0.55,
	[S.Wardrobe] = 0.65,
	[S.Cabinet] = 0.45,
	[S.Drawer] = 0.45,
} :: { [string]: number })
type Apply = (fraction: number) -> ()
type Pleat = { part: BasePart, rest: CFrame, size: Vector3, at: number }

local function drape(target: Model | BasePart, toward: Vector3): Apply
	local pleats: { Pleat } = {}
	local endAt = -math.huge
	local children: { Instance } = if target:IsA("Model") then target:GetChildren() else { target }
	for _, part in children do
		if part:IsA("BasePart") then
			local along = part.Position:Dot(toward)
			endAt = math.max(endAt, along + part.Size.X / 2)
			table.insert(pleats, { part = part, rest = part.CFrame, size = part.Size, at = along })
		end
	end
	assert(#pleats > 0, "Residence93Motion: missing drape pleats")
	return function(fraction: number)
		for _, pleat in pleats do
			local size = pleat.size
			local shift, width = Rules.fabric(endAt - pleat.at, size.X, fraction)
			pleat.part.Size = Vector3.new(width, size.Y, size.Z)
			pleat.part.CFrame = pleat.rest - toward * shift
		end
	end
end

local function actuator(kind: Shared.Slide, target: Model | BasePart, travel: Vector3): Apply
	if kind == S.Sheer or kind == S.Blackout or kind == S.Screen then
		if math.abs(travel.Y) < travel.Magnitude / 2 then
			return drape(target, travel.Unit)
		end
		if target:IsA("BasePart") then
			local size, rest = target.Size, target.CFrame
			return function(fraction: number)
				local up, height = Rules.roller(size.Y, travel.Y, fraction)
				target.Size = Vector3.new(size.X, height, size.Z)
				target.CFrame = rest + Vector3.yAxis * up
			end
		end
	end
	local closed = target:GetPivot()
	return function(fraction: number)
		target:PivotTo(closed + travel * fraction)
	end
end

local function bind(
	scope: Shared.Lifetime,
	kind: Shared.Slide,
	button: BasePart,
	target: Model | BasePart,
	prompt: ProximityPrompt
): () -> ()
	local localTravel = button:GetAttribute(N.Attr.Travel)
	assert(typeof(localTravel) == "Vector3" and localTravel.Magnitude > 0, "Residence93Motion: invalid travel")
	local travel = button.CFrame:VectorToWorldSpace(localTravel)
	local folded = (kind == S.Sheer or kind == S.Blackout) and math.abs(travel.Y) < travel.Magnitude / 2
	local apply = actuator(kind, target, travel)
	local motor = scope:add(Instance.new("NumberValue"))
	local animation = Shared.Scope.new()
	local deployed = false
	scope:add(function()
		animation:clean()
		apply(0)
	end)
	scope:add(motor.Changed:Connect(apply))
	local function describe()
		prompt.ActionText = if folded == deployed then "OPEN" else "CLOSE"
	end
	describe()
	return function()
		animation:clean()
		deployed = not deployed
		describe()
		local finish = if deployed then 1 else 0
		local tween = animation:add(
			TweenService:Create(
				motor,
				TweenInfo.new(
					STROKE[kind] * math.abs(finish - motor.Value),
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut
				),
				{ Value = finish }
			)
		)
		tween:Play()
	end
end

return table.freeze({ bind = bind })
