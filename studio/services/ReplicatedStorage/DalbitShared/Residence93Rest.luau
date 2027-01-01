--!strict
-- A streamed occupied seat publishes the occupant ID and requested posture.
-- Resolve it on each viewer, after Animator. Never move a character root or
-- break its SeatWeld. The engine's jump and seat exits remain authoritative.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local Pose = require("./Residence93Pose")
local Support = require("./Residence93Support")
local Kit = require("./Kit")
local A = N.Attr
local CLASS = table.freeze({ Tool = "Tool" })
local R6 = table.freeze({
	RootJoint = "Root",
	["Right Hip"] = "RightHip",
	["Left Hip"] = "LeftHip",
	["Right Shoulder"] = "RightShoulder",
	["Left Shoulder"] = "LeftShoulder",
})
local ROOT = R6.RootJoint
type Joint = Motor6D | AnimationConstraint
type Bone = { joint: Joint, base: BasePart, hand: boolean }
type Bones = { [string]: Bone }
local PARTS: { [string]: boolean } = { Root = false, Waist = false, Neck = false }
for _, side in { "Left", "Right" } do
	for _, name in { "Hip", "Knee", "Ankle" } do
		PARTS[side .. name] = false
	end
	for _, name in { "Shoulder", "Elbow", "Wrist" } do
		PARTS[side .. name] = true
	end
end

-- Use both local mounts, including their translations. A root attachment
-- typically lies below the HumanoidRootPart centre on a scaled R15 avatar.
local function read(joint: Joint): (BasePart?, Support.Link?)
	if joint:IsA("Motor6D") then
		local tip = joint.Part1
		if tip ~= nil then
			return joint.Part0, { base = joint.C0, tip = joint.C1, size = tip.Size }
		end
	else
		local constraint = joint :: AnimationConstraint
		local a, b = constraint.Attachment0, constraint.Attachment1
		if a ~= nil and b ~= nil then
			local base, tip = a.Parent, b.Parent
			if base ~= nil and base:IsA("BasePart") and tip ~= nil and tip:IsA("BasePart") then
				return base, { base = a.CFrame, tip = b.CFrame, size = tip.Size }
			end
		end
	end
	return nil, nil
end

local function write(joint: Joint, frame: CFrame)
	if joint:IsA("Motor6D") then
		joint.Transform = frame
	else
		(joint :: AnimationConstraint).Transform = frame
	end
end

-- A streamed seat can arrive before either its partner link or the
-- referenced seat. Rebind just the link and its current occupant signal.
local function watchPartner(scope: Scope.Scope, seat: Seat, update: (Support.Plane?) -> ())
	local pair = Scope.new()
	local function bindPartner()
		pair:clean()
		local ref = seat:FindFirstChild(N.Ref.Partner)
		if ref ~= nil and ref:IsA("ObjectValue") then
			pair:add(ref:GetPropertyChangedSignal("Value"):Connect(bindPartner))
			local other = ref.Value
			if other ~= nil and other:IsA("Seat") then
				local function occupant()
					local offset = seat.CFrame:PointToObjectSpace(other.Position)
					update(if other:GetAttribute(A.Occupant) ~= nil then Support.plane(offset) else nil)
				end
				pair:add(other:GetAttributeChangedSignal(A.Occupant):Connect(occupant))
				occupant()
				return
			end
		end
		update(nil)
	end
	local function link(child: Instance)
		if child.Name == N.Ref.Partner then
			bindPartner()
		end
	end
	scope:add(function()
		pair:clean()
	end)
	scope:add(seat.ChildAdded:Connect(link))
	scope:add(seat.ChildRemoved:Connect(link))
	bindPartner()
end

local function rig(scope: Scope.Scope, seat: Seat, body: Model)
	local animation = Scope.new()
	local seatKind = seat:GetAttribute(A.Kind)
	local pad = Pose.pad(seatKind, seat:GetAttribute(A.LongPad))
	local bones: Bones = {}
	local links: Support.Links = {}
	local displayed: Support.Frames = {}
	local live: Support.Frames = {}
	local from: Support.Frames = {}
	local goal: Support.Frames = {}
	local posture: Pose.Targets? = nil
	local plane: Support.Plane? = nil
	local overlap = 0
	local weight, initial = 0, 0
	local started, duration = 0, 0
	local dirty, changed = true, true
	local previous: CFrame? = nil

	local function index()
		table.clear(bones)
		table.clear(links)
		dirty = false
		for _, inst in body:GetDescendants() do
			if inst:IsA("Motor6D") or inst:IsA("AnimationConstraint") then
				local key = R6[inst.Name] or inst.Name
				if PARTS[key] ~= nil then
					local joint = inst :: Joint
					local base, link = read(joint)
					if base ~= nil and link ~= nil then
						links[key] = link
						bones[key] = { joint = joint, base = base, hand = PARTS[key] }
					else
						dirty = true
					end
				end
			end
		end
	end

	-- Before Animator samples, give it its own last inputs. The displayed
	-- transforms stay cached separately throughout a reversal. Rendering only
	-- sees the final PreSimulation output, including on the way back to sitting.
	local function restore()
		for name, frame in live do
			local bone = bones[name]
			if bone ~= nil and bone.joint.Parent ~= nil then
				write(bone.joint, frame)
			end
		end
	end

	local function step()
		if dirty then
			index()
		end
		local root = bones[ROOT]
		local kind = seat:GetAttribute(A.Pose)
		if root == nil or type(kind) ~= "string" then
			return
		end
		local relative = seat.CFrame:ToObjectSpace(root.base.CFrame)
		local last = previous
		previous = relative
		-- Wait for a stable seat weld before starting the first turn. Continue
		-- to measure every sample in case avatar scaling adjusts the root.
		if last == nil or (started == 0 and (relative.Position - last.Position).Magnitude > Kit.Detail.JOINT_TOL) then
			return
		end
		for name, bone in bones do
			live[name] = bone.joint.Transform
		end
		local top = seat.Size.Y / 2
		local now = os.clock()
		if changed then
			changed = false
			local lean = if plane ~= nil then seat:GetAttribute(A.Lean) else nil
			local thickness = links.Root.size.Z
			posture = Pose.targets(kind, if type(lean) == "number" then lean else 0, thickness, pad, seatKind)
			started = now
			initial = weight
			local short = pad == nil and posture ~= nil and not posture.flat and weight == 1
			duration = Kit.Emotes.FadeTime * (if short then 1 else 3)
			-- Enter a long pad with supported legs even when its first action
			-- is Lie. All subsequent changes start at the last rendered frame.
			if pad ~= nil and next(displayed) == nil then
				local seated = assert(Pose.targets(N.Pose.Sit, 0, thickness, pad, seatKind))
				Support.target(links, relative, top, seated, live, from)
			else
				from = table.clone(displayed)
			end
			for name, frame in live do
				if not from[name] then
					from[name] = frame
				end
			end
			-- A second occupant may arrive halfway through this turn. Ease
			-- from the visible spacing instead of snapping the first avatar.
			overlap = if plane ~= nil and next(displayed) ~= nil
				then Support.overlap(links, relative, from, plane)
				else 0
		end
		local alpha = Pose.blend(now - started, duration)
		local request = posture
		weight = initial + ((if request ~= nil then 1 else 0) - initial) * alpha
		local target = if request == nil then live else Support.target(links, relative, top, request, live, goal, plane)
		Support.blend(links, relative, top, from, target, alpha, weight, pad, displayed)
		local held = body:FindFirstChildOfClass(CLASS.Tool) ~= nil or body:FindFirstChild(N.Ref.Grip) ~= nil
		if held then
			for name, bone in bones do
				if bone.hand then
					displayed[name] = live[name]
				end
			end
		end
		if plane ~= nil and request ~= nil then
			Support.separate(links, relative, displayed, plane, overlap * (1 - alpha))
		end
		for name, bone in bones do
			if not (bone.hand and held) and displayed[name] then
				write(bone.joint, displayed[name])
			end
		end
		if alpha >= 1 and request == nil then
			animation:clean()
			table.clear(displayed)
			table.clear(live)
			started = 0
			previous = nil
		end
	end

	local function request()
		changed = true
		if animation:size() == 0 then
			local lean = seat:GetAttribute(A.Lean)
			local kind = seat:GetAttribute(A.Pose)
			if kind == N.Pose.WC or (pad == nil and kind == N.Pose.Sit and (lean == nil or lean == 0)) then
				return
			end
			dirty = true
			animation:add(RunService.PreAnimation:Connect(restore))
			animation:add(RunService.PreSimulation:Connect(step))
		end
	end
	local function invalidate(inst: Instance)
		if inst:IsA("Motor6D") or inst:IsA("AnimationConstraint") or inst:IsA("Attachment") then
			dirty = true
		end
	end
	scope:add(function()
		animation:clean()
		restore()
	end)
	scope:add(body.DescendantAdded:Connect(invalidate))
	scope:add(body.DescendantRemoving:Connect(invalidate))
	scope:add(seat:GetAttributeChangedSignal(A.Pose):Connect(request))
	scope:add(seat:GetAttributeChangedSignal(A.Lean):Connect(request))
	if seat:GetAttribute(A.Side) ~= nil then
		watchPartner(scope, seat, function(limit)
			plane = limit
			request()
		end)
	else
		request()
	end
end

local function bind(scope: Scope.Scope, seat: Seat)
	local owner = Scope.new()
	scope:add(function()
		owner:clean()
	end)
	local function refresh()
		owner:clean()
		local id = seat:GetAttribute(A.Occupant)
		local player = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		if player == nil then
			return
		end
		local avatar = Scope.new()
		owner:add(function()
			avatar:clean()
		end)
		local function attach(body: Model)
			avatar:clean()
			rig(avatar, seat, body)
		end
		owner:add(player.CharacterAdded:Connect(attach))
		owner:add(player.CharacterRemoving:Connect(function()
			avatar:clean()
		end))
		if player.Character ~= nil then
			attach(player.Character)
		end
	end
	scope:add(seat:GetAttributeChangedSignal(A.Occupant):Connect(refresh))
	refresh()
end
return table.freeze({ bind = bind })
