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

local function setReach(prompt: ProximityPrompt, shown: boolean)
	local distance = if shown then REACH else 0
	if prompt.MaxActivationDistance ~= distance then
		prompt.MaxActivationDistance = distance
	end
end

local function watchOwner(scope: Scope.Scope, prompt: ProximityPrompt, update: (boolean) -> ())
	local function refresh()
		update(prompt:GetAttribute(A.Occupant) == PLAYER.UserId)
	end
	scope:add(prompt:GetAttributeChangedSignal(A.Occupant):Connect(refresh))
	refresh()
end

local function choice(scope: Scope.Scope, inst: Instance)
	if inst:IsA("ProximityPrompt") then
		watchOwner(scope, inst, function(mine)
			setReach(inst, mine)
		end)
	end
end

local function watchAvatar(owner: Scope.Scope, update: (Humanoid?) -> ())
	local avatar, signals = Scope.new(), Scope.new()
	local current: Humanoid? = nil
	local function refresh()
		update(current)
	end
	local function detach()
		signals:clean()
		current = nil
		refresh()
	end
	local function clear()
		avatar:clean()
		detach()
	end
	local function attach(body: Model)
		clear()
		local function add(child: Instance)
			if child:IsA("Humanoid") and current ~= child then
				signals:clean()
				current = child
				signals:add(child:GetPropertyChangedSignal("SeatPart"):Connect(refresh))
				signals:add(child:GetPropertyChangedSignal("Sit"):Connect(refresh))
				signals:add(child.Died:Connect(refresh))
				refresh()
			end
		end
		avatar:add(body.ChildAdded:Connect(add))
		avatar:add(body.ChildRemoved:Connect(function(child)
			if current == child then
				detach()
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
end

-- Sit can arrive before SeatPart during touch seating. Either suppresses
-- all vacant-seat offers. Only locally owned choices follow seat changes.
local function seating(owner: Scope.Scope)
	local offers: { [ProximityPrompt]: boolean } = {}
	local choices: { [ProximityPrompt]: Seat } = {}
	local standing = false
	local seated: BasePart? = nil
	watchAvatar(owner, function(current)
		local human = if current ~= nil and current.Health > 0 then current else nil
		local seat = if human ~= nil then human.SeatPart else nil
		local canSit = human ~= nil and not human.Sit and seat == nil
		if standing ~= canSit then
			standing = canSit
			for p in offers do
				setReach(p, standing)
			end
		end
		if seated ~= seat then
			seated = seat
			for p, target in choices do
				setReach(p, seated == target)
			end
		end
	end)
	stream(owner, Tag.Offer, function(scope, inst)
		if inst:IsA("ProximityPrompt") then
			offers[inst] = true
			scope:add(function()
				offers[inst] = nil
			end)
			setReach(inst, standing)
		end
	end)
	stream(owner, Tag.Choice, function(scope, inst)
		if not inst:IsA("ProximityPrompt") then
			return
		end
		local point = inst.Parent
		local seat = if point ~= nil and point:IsA("Attachment") then point.Parent else nil
		if seat ~= nil and seat:IsA("Seat") then
			scope:add(function()
				choices[inst] = nil
			end)
			watchOwner(scope, inst, function(mine)
				if mine then
					choices[inst] = seat
				else
					choices[inst] = nil
				end
				setReach(inst, mine and seated == seat)
			end)
		else
			choice(scope, inst)
		end
	end)
end

return table.freeze({ bind = stream, available = available, choice = choice, seating = seating })
