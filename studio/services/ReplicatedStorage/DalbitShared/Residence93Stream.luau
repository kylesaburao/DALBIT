--!strict
-- Client membership and prompt eligibility. Only the installed home can
-- publish fittings. A personal prop travels with its holder in Workspace.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local Rules = require("./Residence93Rules")
local Kit = require("./Kit")
local Sight = require("./Residence93Sight")
local A, Tag = N.Attr, N.Tag
local PLAYER, REACH = Players.LocalPlayer, Kit.Seats.Distance
type Bind = (scope: Scope.Scope, inst: Instance) -> ()

local function active(inst: Instance): boolean
	local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
	local home = if world ~= nil then world:FindFirstChild(Kit.Residence.Root) else nil
	return home ~= nil and inst:IsDescendantOf(home)
end

-- The only interaction that leaves the residence is the owner's held prop.
-- It is visible to all players, so every viewer has to filter its prompt.
local function held(inst: Instance): boolean
	local part = inst.Parent
	return inst:IsA("ProximityPrompt")
		and part ~= nil
		and part:IsA("BasePart")
		and part.Name == N.Ref.Grip
		and part:IsDescendantOf(workspace)
end

local function stream(owner: Scope.Scope, tag: string, bind: Bind)
	local live: { [Instance]: () -> () } = {}
	local function add(inst: Instance)
		if live[inst] == nil and (active(inst) or (tag == Tag.Choice and held(inst))) then
			local scope = Scope.new()
			live[inst] = function()
				scope:clean()
			end
			bind(scope, inst)
		end
	end
	local function remove(inst: Instance)
		local clean = live[inst]
		if clean ~= nil then
			live[inst] = nil
			clean()
		end
	end
	owner:add(function()
		for inst in live do
			remove(inst)
		end
	end)
	owner:add(CollectionService:GetInstanceRemovedSignal(tag):Connect(remove))
	owner:add(CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
end

-- A streamed grip can arrive ahead of its target. Only controls with
-- local circuits are operable without a loaded target.
local function available(point: Attachment, body: Model, origin: Vector3, delta: Vector3): boolean
	local button = point.Parent
	if button == nil or not active(button) then
		return false
	end
	local kind = button:GetAttribute(A.Kind)
	if type(kind) == "string" and Rules.Kinds.control[kind] ~= nil then
		return Sight.clear(body, origin, delta, button, nil)
	end
	local ref = button:FindFirstChild(N.Ref.Target)
	local target = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	return target ~= nil and active(target) and Sight.clear(body, origin, delta, button, target)
end

local function choice(scope: Scope.Scope, inst: Instance)
	if inst:IsA("ProximityPrompt") then
		local function refresh()
			inst.MaxActivationDistance = if inst:GetAttribute(A.Occupant) == PLAYER.UserId then REACH else 0
		end
		scope:add(inst:GetAttributeChangedSignal(A.Occupant):Connect(refresh))
		refresh()
	end
end

return table.freeze({ bind = stream, available = available, choice = choice })
