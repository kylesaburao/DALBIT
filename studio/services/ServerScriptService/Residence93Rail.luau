--!strict
-- One temporary servo per travelling pull. Every piece, including stock
-- and grips, rides its original weld offset. Only physics moves the root
-- between stops. Anchored fittings carry no idle constraint or frame job.
local RunService = game:GetService("RunService")
local Shared = require("./Residence93Shared")
local TOLERANCE = Shared.Kit.Detail.JOINT_TOL
local PRIORITY = 127
local SETTLE = 0.12 -- allow the stopped assembly to reach observers before anchoring
local RAMP = 0.06 -- seconds to reach the chosen speed under full load
local RESPONSE = 60
local TIMEOUT = 3 -- multiples of the whole stroke before parking a stalled mechanism
local NAME = "ResidenceRunner"

type Member = { part: BasePart, offset: CFrame, solid: boolean }
type Fitting = {
	root: BasePart,
	closed: CFrame,
	travel: Vector3,
	parts: { Member },
	filter: OverlapParams,
}

local function collect(target: Model | BasePart, travel: Vector3): Fitting
	local list: { Instance } = if target:IsA("Model") then target:GetDescendants() else { target }
	local root: BasePart? = nil
	local largest = -1
	for _, piece in list do
		if piece:IsA("BasePart") then
			local size = piece.Size
			local volume = size.X * size.Y * size.Z
			if volume > largest then
				root, largest = piece, volume
			end
		end
	end
	assert(root ~= nil, "Residence93Rail: no moving parts")
	local parts: { Member } = {}
	for _, piece in list do
		if piece:IsA("BasePart") then
			table.insert(
				parts,
				{ part = piece, offset = root.CFrame:ToObjectSpace(piece.CFrame), solid = piece.CanCollide }
			)
		end
	end
	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances = { target }
	filter.RespectCanCollide = true
	return { root = root, closed = root.CFrame, travel = travel, parts = parts, filter = filter }
end

local function occupied(fit: Fitting, pose: CFrame): boolean
	for _, member in fit.parts do
		if member.solid then
			for _, hit in workspace:GetPartBoundsInBox(pose * member.offset, member.part.Size, fit.filter) do
				if not hit.Anchored then
					return true
				end
			end
		end
	end
	return false
end

local function collision(fit: Fitting, enabled: boolean)
	for _, member in fit.parts do
		if member.solid then
			member.part.CanCollide = enabled
		end
	end
end

local function weld(scope: Shared.Lifetime, fit: Fitting)
	local root = fit.root
	local priority, massless = root.RootPriority, root.Massless
	root.RootPriority, root.Massless = PRIORITY, false
	scope:add(function()
		root.RootPriority, root.Massless = priority, massless
	end)
	for _, member in fit.parts do
		if member.part ~= root then
			local joint = scope:add(Instance.new("Weld"))
			joint.Name = NAME
			joint.Part0 = root
			joint.C0 = member.offset
			joint.Part1 = member.part
			joint.Parent = root
			member.part.Anchored = false
		end
	end
end

local function guide(scope: Shared.Lifetime, fit: Fitting, speed: number): PrismaticConstraint?
	local root = fit.root
	local axis = fit.travel.Unit
	local track = scope:add(Instance.new("Part"))
	track.Name = NAME
	track.Anchored, track.Transparency = true, 1
	track.CanCollide, track.CanTouch, track.CanQuery = false, false, false
	track.Size = Vector3.one * Shared.Kit.Detail.SEAM_W
	track.CFrame = CFrame.fromMatrix(fit.closed.Position, axis, Vector3.yAxis)
	track.Parent = root.Parent
	local fixed = Instance.new("Attachment")
	fixed.Parent = track
	local runner = scope:add(Instance.new("Attachment"))
	runner.CFrame = fit.closed:ToObjectSpace(track.CFrame)
	runner.Parent = root
	local servo = Instance.new("PrismaticConstraint")
	servo.Attachment0, servo.Attachment1 = fixed, runner
	servo.ActuatorType = Enum.ActuatorType.Servo
	servo.LowerLimit, servo.UpperLimit = 0, fit.travel.Magnitude
	servo.LimitsEnabled = true
	servo.Speed, servo.LinearResponsiveness = speed, RESPONSE
	servo.Restitution = 0
	servo.Parent = track
	root.Anchored = false
	local canSet, reason = root:CanSetNetworkOwnership()
	if not canSet then
		warn("Residence93Rail: server ownership unavailable", root:GetFullName(), reason)
		return nil
	end
	root:SetNetworkOwner(nil)
	servo.ServoMaxForce = root.AssemblyMass * speed / RAMP
	return servo
end

local function park(fit: Fitting, motion: Shared.Lifetime, stop: CFrame?)
	local root = fit.root
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	root.Anchored = true
	-- The welded root is corrected only within joint tolerance, never across
	-- a gap or through an occupant on an interruption or a timeout.
	if stop ~= nil then
		root.CFrame = stop
	end
	for _, member in fit.parts do
		member.part.Anchored = true
	end
	motion:clean()
end

local function bind(
	scope: Shared.Lifetime,
	target: Model | BasePart,
	travel: Vector3,
	duration: number,
	describe: (boolean) -> ()
): () -> ()
	local fitting: Fitting? = nil
	local motion = Shared.Scope.new()
	local drive: PrismaticConstraint? = nil
	local waiting = Shared.Scope.new()
	local opened = false
	local returning = false
	local started, settled = 0, 0
	local function command(servo: PrismaticConstraint)
		servo.TargetPosition = if opened then travel.Magnitude else 0
		started, settled = os.clock(), 0
		describe(opened)
	end
	local function finish(fit: Fitting, pose: CFrame?, pending: CFrame?)
		drive = nil
		park(fit, motion, pose)
		if pending == nil and not occupied(fit, fit.root.CFrame) then
			collision(fit, true)
			return
		end
		-- Both ends may be occupied. Park without contact, then restore the
		-- original hull only once the last body clears it.
		local check = os.clock()
		waiting:add(RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if now >= check then
				check = now + SETTLE
				if not occupied(fit, fit.root.CFrame) and (pending == nil or not occupied(fit, pending)) then
					if pending ~= nil then
						weld(motion, fit)
						park(fit, motion, pending)
					end
					collision(fit, true)
					waiting:clean()
				end
			end
		end))
	end
	local function watch(fit: Fitting, servo: PrismaticConstraint)
		motion:add(RunService.PostSimulation:Connect(function()
			local root = fit.root
			local goal = if opened then fit.closed + travel else fit.closed
			local now = os.clock()
			if not root:IsDescendantOf(workspace) then
				drive = nil
				park(fit, motion, nil)
				collision(fit, true)
			elseif not servo:IsDescendantOf(workspace) then
				finish(fit, nil, nil)
			elseif (root.Position - goal.Position).Magnitude <= TOLERANCE then
				if occupied(fit, goal) then
					if returning then
						finish(fit, nil, goal)
					else
						returning = true
						opened = not opened
						command(servo)
					end
				elseif settled == 0 then
					settled = now
				elseif now - settled >= SETTLE then
					finish(fit, goal, nil)
				end
			elseif now - started > duration * TIMEOUT then
				finish(fit, nil, nil)
				warn("Residence93Rail: stopped stalled fitting", root:GetFullName())
			else
				settled = 0
			end
		end))
	end
	scope:add(function()
		local fit = fitting
		waiting:clean()
		if fit ~= nil then
			if drive ~= nil then
				park(fit, motion, nil)
				drive = nil
			end
			collision(fit, true)
		end
	end)
	return function()
		local fit = fitting or collect(target, travel)
		fitting = fit
		waiting:clean()
		returning = false
		local servo = drive
		if servo == nil then
			collision(fit, false)
			weld(motion, fit)
			servo = guide(motion, fit, travel.Magnitude / duration)
			if servo == nil then
				finish(fit, nil, nil)
				return
			end
			drive = servo
			watch(fit, servo)
		end
		opened = not opened
		assert(servo ~= nil, "Residence93Rail: missing active guide")
		command(servo)
	end
end

return table.freeze({ bind = bind })
