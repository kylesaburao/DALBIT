--!strict
-- One local controller per streamed lap pool. Roblox's Swimming state
-- retains the normal movement, camera input and animation. Outside Terrain
-- water the engine requests GettingUp, so defer that transition only while
-- immersed. The controller never changes which jumps the player can make.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Scope = require("./Scope")
local Buoyancy = require("./Residence93Buoyancy")
local Rules = require("./Residence93Pool")
local Effects = require("./Residence93PoolEffects")
local S, M = Enum.HumanoidStateType, Rules.Mode
local HUMANOID = "Humanoid"
local PLAYER = Players.LocalPlayer

local function eligible(h: Humanoid, root: BasePart): boolean
	if
		h.Health <= 0
		or h.Sit
		or h.SeatPart ~= nil
		or h.PlatformStand
		or root.Anchored
		or root.AssemblyMass == math.huge
	then
		return false
	end
	local state = h:GetState()
	return h:GetStateEnabled(S.Swimming)
		and (
			state == S.Running
			or state == S.Landed
			or state == S.Freefall
			or state == S.Jumping
			or state == S.Swimming
		)
end

local function enter(scope: Scope.Scope, h: Humanoid, root: BasePart): VectorForce
	local restore = h:GetStateEnabled(S.GettingUp)
	h:SetStateEnabled(S.GettingUp, false)
	scope:add(function()
		h:SetStateEnabled(S.GettingUp, restore)
		if h.Health > 0 and h:GetState() == S.Swimming then
			h:ChangeState(S.Freefall)
		end
	end)
	return Buoyancy.mount(scope, root)
end

-- A jump from the surface must clear the coping. Use the character's
-- configured takeoff speed and keep horizontal movement intact.
local function jump(h: Humanoid, root: BasePart)
	local speed = if h.UseJumpPower then h.JumpPower else math.sqrt(2 * workspace.Gravity * h.JumpHeight)
	local amount = math.max(0, speed - root.AssemblyLinearVelocity.Y)
	root:ApplyImpulse(Vector3.yAxis * (amount * root.AssemblyMass))
end

local function watch(scope: Scope.Scope, pool: Buoyancy.Pool)
	local swim = Scope.new()
	local effects = Effects.watch(scope, pool)
	local mode: Rules.Mode = M.Dry
	local current: Humanoid? = nil
	local part: BasePart? = nil
	local force: VectorForce? = nil
	local function leave()
		swim:clean()
		force, current, part, mode = nil, nil, nil, M.Dry
	end
	scope:add(leave)
	scope:add(PLAYER.CharacterRemoving:Connect(function()
		leave()
		effects.reset()
	end))
	scope:add(RunService.PreSimulation:Connect(function(dt)
		local body = PLAYER.Character
		local h = if body ~= nil then body:FindFirstChildOfClass(HUMANOID) else nil
		local root = if h ~= nil then h.RootPart else nil
		if h == nil or root == nil or not root:IsDescendantOf(workspace) then
			effects.reset()
			if current ~= nil then
				leave()
			end
			return
		end
		if current ~= nil and (current ~= h or part ~= root) then
			leave()
		end
		local depth, onSteps = Buoyancy.sample(pool, root.Position)
		if h.Health <= 0 then
			effects.reset()
		end
		if depth == nil and current == nil then
			effects.step(dt, root, false, nil, h)
			return
		end
		local wet = depth ~= nil and not onSteps and eligible(h, root)
		local jumping = wet and h.Jump and h:GetStateEnabled(S.Jumping)
		local target: Rules.Mode = Rules.transition(mode, wet, jumping, root.AssemblyLinearVelocity.Y > 0)
		effects.step(dt, root, target == M.Swimming, depth, nil)
		if target ~= mode then
			leave()
			if target == M.Swimming then
				force = enter(swim, h, root)
			elseif target == M.Leaving then
				jump(h, root)
			end
			if target ~= M.Dry then
				mode = target
				current, part = h, root
			end
		end
		if depth ~= nil and force ~= nil then
			if h:GetState() ~= S.Swimming then
				h:ChangeState(S.Swimming)
			end
			Buoyancy.apply(pool, force, root, depth, root.Size.Y, dt)
		end
	end))
end

local function bind(scope: Scope.Scope, surface: BasePart)
	Buoyancy.bind(scope, surface, watch)
end

return table.freeze({ bind = bind })
