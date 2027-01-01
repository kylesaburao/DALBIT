--!strict
-- One server authority per fitting. A rigid pull drives a temporary rail.
-- A fabric control changes only the signed start time of the current stroke.
local Shared = require("./Residence93Shared")
local Rail = require("./Residence93Rail")
local N, Rules = Shared.Names, Shared.Rules
local S, A = N.Slide, N.Attr
-- Scoped to one installed residence. The wall controls and the cinema
-- armrests drive the same two motors, in whichever order they arrive.
export type Motors = {
	[Instance]: { kind: Shared.Slide, travel: Vector3, prompts: { ProximityPrompt }, move: () -> () },
}
local STROKE = table.freeze({
	[S.ShowerDoor] = 0.55,
	[S.Wardrobe] = 0.65,
	[S.Cabinet] = 0.45,
	[S.Drawer] = 0.45,
} :: { [string]: number })

-- Fix the stack edge once, while all pleats are present. A viewer can
-- receive any subset of the pleats and still get the same expansion.
local function edge(target: Model | BasePart, toward: Vector3): number
	local endAt = -math.huge
	local parts: { Instance } = if target:IsA("Model") then target:GetChildren() else { target }
	for _, part in parts do
		if part:IsA("BasePart") then
			endAt = math.max(endAt, part.Position:Dot(toward) + part.Size.X / 2)
		end
	end
	assert(endAt > -math.huge, "Residence93Motion: missing pleats")
	return endAt
end

local function bind(
	scope: Shared.Lifetime,
	kind: Shared.Slide,
	button: BasePart,
	target: Model | BasePart,
	prompt: ProximityPrompt,
	motors: Motors
): () -> ()
	local localTravel = button:GetAttribute(A.Travel)
	assert(typeof(localTravel) == "Vector3" and localTravel.Magnitude > 0, "Residence93Motion: invalid travel")
	local travel = button.CFrame:VectorToWorldSpace(localTravel)
	local prior = motors[target]
	if prior ~= nil then
		assert(
			prior.kind == kind and (prior.travel - travel).Magnitude <= Shared.Kit.Detail.JOINT_TOL,
			"Residence93Motion: mismatched controls on " .. target:GetFullName()
		)
		prompt.ActionText = prior.prompts[1].ActionText
		table.insert(prior.prompts, prompt)
		return prior.move
	end
	local duration = STROKE[kind]
	local folded = duration == nil and math.abs(travel.Y) < travel.Magnitude / 2
	local prompts = { prompt }
	local function describe(deployed: boolean)
		local label = if folded == deployed then "OPEN" else "CLOSE"
		for _, key in prompts do
			key.ActionText = label
		end
	end
	describe(false)
	if duration ~= nil then
		return Rail.bind(scope, target, travel, duration, describe)
	end
	local stamp = 0
	target:SetAttribute(A.Travel, travel)
	target:SetAttribute(A.Fixed, if folded then edge(target, travel.Unit) else nil)
	target:SetAttribute(A.Stroke, stamp)
	target:AddTag(N.Tag.Fabric)
	scope:add(function()
		motors[target] = nil
		target:RemoveTag(N.Tag.Fabric)
		target:SetAttribute(A.Stroke, nil)
		target:SetAttribute(A.Fixed, nil)
		target:SetAttribute(A.Travel, nil)
	end)
	local function move()
		stamp = Rules.reverse(stamp, workspace:GetServerTimeNow())
		target:SetAttribute(A.Stroke, stamp)
		describe(stamp > 0)
	end
	motors[target] = { kind = kind, travel = travel, prompts = prompts, move = move }
	return move
end

return table.freeze({ bind = bind })
