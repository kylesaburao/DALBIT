--!strict
-- One owner per installed residence. Only tagged built controls can dispatch
-- actions and no client supplies a target, room, pose, position or value.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Shared = require("./Residence93Shared")
local Motion = require("./Residence93Motion")
local Circuits = require("./Residence93Circuits")
local Seats = require("./Residence93Seats")
local Float = require("./Residence93Float")
local PrivateDoors = require("./Residence93PrivateDoors")
local Kit, N, Rules = Shared.Kit, Shared.Names, Shared.Rules
local A, Tag, S = N.Attr, N.Tag, Kit.Seats
local K = Rules.Kinds
local PROMPT = Tag.Prompt
local SLIDE = table.freeze({
	[N.Slide.Sheer] = "SHEER",
	[N.Slide.Blackout] = "BLACKOUT",
	[N.Slide.Screen] = "SCREEN",
	[N.Slide.Cabinet] = "CABINET",
	[N.Slide.Drawer] = "DRAWER",
	[N.Slide.Wardrobe] = "WARDROBE",
	[N.Slide.ShowerDoor] = "SHOWER DOOR",
} :: { [string]: string })

-- Pairing, posture and a reversing pull have independent short debounces.
-- Sitting or adjusting a light must never consume a subsequent wake press.
local TAP = 0.08
local function guard(root: Instance, scope: Shared.Lifetime): Shared.Measure
	local limit = Shared.Limiter.new(
		{ [PROMPT] = S.Tick, [Tag.Offer] = S.Tick, [Tag.Choice] = TAP, [A.Pair] = TAP, [A.Travel] = TAP },
		Shared.Say.new(warn)
	)
	scope:add(Players.PlayerRemoving:Connect(limit.forget))
	return function(player, p, point, target)
		local body, part = player.Character, point.Parent
		if
			body == nil
			or part == nil
			or not p.Enabled
			or not p:IsDescendantOf(root)
			or not root:IsDescendantOf(workspace)
			or (target ~= nil and not target:IsDescendantOf(root))
		then
			return nil
		end
		local h = body:FindFirstChildOfClass(Shared.Humanoid)
		local origin = body.PrimaryPart
		if origin == nil or h == nil or not h:IsA("Humanoid") then
			return nil
		end
		local delta = point.WorldPosition - origin.Position
		local choice = p:HasTag(Tag.Choice)
		if choice and (not part:IsA("Seat") or part.Occupant ~= h or p:GetAttribute(A.Occupant) ~= player.UserId) then
			return nil
		end
		local key = if choice
			then (if p.KeyboardKeyCode == Enum.KeyCode.G then A.Pair else Tag.Choice)
			elseif p:HasTag(Tag.Offer) then Tag.Offer
			elseif part:GetAttribute(A.Travel) ~= nil then A.Travel
			else PROMPT
		if not limit.allow(player, key, os.clock()) then
			return nil
		end
		-- The engine weld and current seat occupant verify a seated choice. A
		-- neighbouring pillow or armrest must not block the occupant's input.
		local clear = choice or Shared.Sight.clear(body, origin.Position, delta, part, target)
		return if Rules.permitted(delta.Magnitude, p.MaxActivationDistance + S.Reach, h.Health > 0, clear)
			then h
			else nil
	end
end

local function bind(
	scope: Shared.Lifetime,
	root: Instance,
	circuits: Circuits.Circuits,
	motors: Motion.Motors,
	button: BasePart,
	check: Shared.Measure
)
	local kind = button:GetAttribute(A.Kind)
	assert(type(kind) == "string", "Residence93: button has no action")
	if not Rules.button(kind) then
		return
	end
	local key = button:GetAttribute(A.Room)
	local ref = button:FindFirstChild(N.Ref.Target)
	local target = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	local p = Instance.new("ProximityPrompt")
	p.Name = PROMPT
	p.MaxActivationDistance = S.Distance
	p.HoldDuration = S.HoldDuration
	-- The server checks obstructions, including a grip seen through a shower leaf.
	p.RequiresLineOfSight = false
	p.UIOffset = Vector2.new(0, -Kit.Display.ScreenPrompt)
	local run: (Player) -> ()
	local slide: Shared.Slide? = K.slide[kind]
	local control: Shared.Control? = K.control[kind]
	if slide ~= nil and target ~= nil and (target:IsA("BasePart") or target:IsA("Model")) then
		assert(target:IsDescendantOf(root), "Residence93: detached moving fitting")
		p.ObjectText = SLIDE[slide]
		local move = Motion.bind(scope, slide, button, target :: Model | BasePart, p, motors)
		if slide == N.Slide.Blackout then
			circuits.blackouts[target] = move
		elseif slide == N.Slide.Sheer and type(key) == "string" then
			move = Circuits.sheer(circuits.room(key), target, move)
		end
		run = move
	elseif kind == N.RoomSheers and type(key) == "string" then
		run = Circuits.group(circuits.room(key), p)
	elseif kind == N.Movie and key == N.Room.Primary and target ~= nil and target:IsA("BasePart") then
		run = Circuits.movie(circuits, target, p)
	elseif type(key) == "string" and control ~= nil then
		run = circuits.switch(circuits.room(key), control, button, p)
	elseif type(key) == "string" and target ~= nil and target:IsA("BasePart") then
		local action: Shared.Device | Shared.Deck = K.device[kind] or K.deck[kind]
		assert(action ~= nil, "Residence93: invalid device action")
		run = circuits.output(circuits.room(key), target, action, p)
	else
		error(`Residence93: incomplete {kind} at {button:GetFullName()}`)
	end
	local point = scope:add(Instance.new("Attachment"))
	point.Name = PROMPT
	point.Parent = button
	scope:add(p.Triggered:Connect(function(player)
		if check(player, p, point, target) ~= nil then
			run(player)
		end
	end))
	p:AddTag(PROMPT)
	p.Parent = point
end

local function install(root: Instance, scope: Shared.Lifetime)
	local check = guard(root, scope)
	local circuits = Circuits.new(scope)
	for _, tag in { Tag.Light, Tag.Glow, Tag.Water, Tag.Device } do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsDescendantOf(root) then
				local key = inst:GetAttribute(A.Room)
				assert(type(key) == "string", "Residence93: missing circuit key")
				Circuits.register(circuits, inst, key)
				if tag == Tag.Water and inst:IsA("BasePart") then
					Float.bind(scope, inst)
				end
			end
		end
	end
	for _, seat in CollectionService:GetTagged(Tag.Seat) do
		if seat:IsA("Seat") and seat:IsDescendantOf(root) then
			local kind = seat:GetAttribute(A.Kind)
			assert(type(kind) == "string" and K.pose[kind] ~= nil, "Residence93: missing seat action")
			Seats.bind(scope, seat, K.pose[kind], check)
		end
	end
	for _, seat in Seats.retained(root) do
		Seats.bind(scope, seat, N.Pose.Sit, check)
	end
	local motors: Motion.Motors = {}
	for _, button in CollectionService:GetTagged(Tag.Button) do
		if button:IsA("BasePart") and button:IsDescendantOf(root) then
			bind(scope, root, circuits, motors, button, check)
		end
	end
	PrivateDoors.bind(root, scope, check)
	circuits.start()
end

local session, home = Shared.Scope.new(), Shared.Scope.new()
local world = workspace:WaitForChild(Kit.WorldRoots.Dalbit)
local installed: Instance? = nil
local function refresh()
	local root = world:FindFirstChild(Kit.Residence.Root)
	if root == installed then
		return
	end
	home:clean()
	installed = root
	if root ~= nil then
		install(root, home)
	end
end
session:add(function()
	home:clean()
end)
session:add(world.ChildAdded:Connect(refresh))
session:add(world.ChildRemoved:Connect(refresh))
session:add(script.Destroying:Connect(function()
	session:clean()
end))
refresh()
