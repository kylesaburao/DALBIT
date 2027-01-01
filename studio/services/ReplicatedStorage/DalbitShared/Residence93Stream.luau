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

-- Use one local seat state for both vacant-seat offers and occupied
-- choices. Never show an adjacent seat during a rest or touch-seat entry.
local function seating(owner: Scope.Scope)
	local offers: { [ProximityPrompt]: boolean } = {}
	local choices: { [ProximityPrompt]: Seat } = {}
	local avatar = Scope.new()
	local current: Humanoid? = nil
	local function refresh()
		local human = current
		local seated = if human ~= nil then human.SeatPart else nil
		local standing = human ~= nil and human.Health > 0 and not human.Sit and seated == nil
		for p in offers do
			p.MaxActivationDistance = if standing then REACH else 0
		end
		for p, seat in choices do
			p.MaxActivationDistance = if seated == seat and p:GetAttribute(A.Occupant) == PLAYER.UserId
				then REACH
				else 0
		end
	end
	local function clear()
		avatar:clean()
		current = nil
		refresh()
	end
	local function attach(body: Model)
		clear()
		local function add(child: Instance)
			if child:IsA("Humanoid") and current ~= child then
				current = child
				avatar:add(child:GetPropertyChangedSignal("SeatPart"):Connect(refresh))
				avatar:add(child:GetPropertyChangedSignal("Sit"):Connect(refresh))
				avatar:add(child.Died:Connect(refresh))
				refresh()
			end
		end
		avatar:add(body.ChildAdded:Connect(add))
		avatar:add(body.ChildRemoved:Connect(function(child)
			if current == child then
				current = nil
				refresh()
			end
		end))
		for _, child in body:GetChildren() do
			add(child)
		end
	end
	owner:add(clear)
	owner:add(PLAYER.CharacterAdded:Connect(attach))
	owner:add(PLAYER.CharacterRemoving:Connect(clear))
	if PLAYER.Character ~= nil then
		attach(PLAYER.Character)
	end
	stream(owner, Tag.Offer, function(scope, inst)
		if inst:IsA("ProximityPrompt") then
			offers[inst] = true
			scope:add(function()
				offers[inst] = nil
			end)
			local h = current
			inst.MaxActivationDistance = if h ~= nil
					and h.Health > 0
					and h.SeatPart == nil
					and not h.Sit
				then REACH
				else 0
		end
	end)
	stream(owner, Tag.Choice, function(scope, inst)
		if not inst:IsA("ProximityPrompt") then
			return
		end
		local point = inst.Parent
		local seat = if point ~= nil and point:IsA("Attachment") then point.Parent else nil
		if seat ~= nil and seat:IsA("Seat") then
			choices[inst] = seat
			scope:add(function()
				choices[inst] = nil
			end)
			scope:add(inst:GetAttributeChangedSignal(A.Occupant):Connect(refresh))
			refresh()
		else
			choice(scope, inst)
		end
	end)
end

return table.freeze({ bind = stream, available = available, choice = choice, seating = seating })
