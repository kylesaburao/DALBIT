--!strict
-- LiftClient's passenger view. On a residence ride the server moves the car and the rider between landing frames.
-- RideCab gives the destination Cab pose. Follow the physical move even if the Riding flag clears first. At that
-- render step carry the current view and focus once, before the normal camera processes input and occlusion.
-- Nothing is restored on exit. Reduced motion keeps this transfer and the moving park lift remains LiftGlide's.
--
-- RideCab false confirms another stationary ride. Only those rides have a jolt, rumble and settle unless reduce
-- motion is on. A missing RideCab never starts rumble, even if Riding arrives first. The offset goes on after
-- the camera's update and comes off before the next so the controls never see it and it never accumulates.
--   LiftRide.new(world) -> Ride   ride.step(still): select the ride effect while aboard
--       ride.destroy(): release the session's render steps, offset and death watch
-- State: the ride owns the pending Cab transfer, rumble and character's death watch. Character changes are
-- watched through world.own.
-- Types: Ride.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftRide. Mirror of studio/lifts/client/LiftRide.luau in the project
-- folder.
local RunService = game:GetService("RunService")

local N = require("./LiftNames")
local Rumble = require("./Rumble")
local LiftWorld = require("./LiftWorld")
local Interior = require("../DalbitSky/Interior")

local ATTR, CONFIG = N.Attr, N.Config

local LiftRide = {}

export type Ride = { step: (still: boolean) -> (), destroy: () -> () }
type World = LiftWorld.World

-- The rumble and its offset, the rider's death watch and the car being followed or awaiting its Cab.
type View = {
	shaking: boolean,
	applied: CFrame,
	shaken: Camera?,
	died: RBXScriptConnection?,
	carrying: Instance?,
	missing: Instance?,
}

-- Rumble's values (Kit.Lifts.Rumble and RideFar), read from Config by name
local function paramsOf(w: World): Rumble.Params
	local cfg = w.cfg
	return {
		JoltTime = cfg(CONFIG.JoltTime),
		JoltCycles = cfg(CONFIG.JoltCycles),
		JoltMove = cfg(CONFIG.JoltMove),
		JoltRoll = cfg(CONFIG.JoltRoll),
		RampIn = cfg(CONFIG.RampIn),
		RampOut = cfg(CONFIG.RampOut),
		RideFar = cfg(CONFIG.RideFar),
		RumbleFreq = cfg(CONFIG.RumbleFreq),
		RumbleMove = cfg(CONFIG.RumbleMove),
		RumbleRoll = cfg(CONFIG.RumbleRoll),
		SettleTime = cfg(CONFIG.SettleTime),
		SettleMove = cfg(CONFIG.SettleMove),
		SettleRoll = cfg(CONFIG.SettleRoll),
	}
end

-- takes the offset back off the camera it was laid on
local function undo(view: View)
	local shaken = view.shaken
	if shaken ~= nil and view.applied ~= CFrame.identity then
		shaken.CFrame *= view.applied:Inverse()
	end
	view.applied, view.shaken = CFrame.identity, nil
end

local function stopShake(view: View)
	if view.shaking then
		view.shaking = false
		RunService:UnbindFromRenderStep(N.Bind.Undo)
		RunService:UnbindFromRenderStep(N.Bind.Shake)
	end
	undo(view)
end

local function release(view: View)
	if view.carrying ~= nil then
		view.carrying = nil
		RunService:UnbindFromRenderStep(N.Bind.Carry)
	end
end

local function stop(view: View)
	release(view)
	stopShake(view)
end

local function inside(frame: CFrame, size: Vector3, point: Vector3): boolean
	return Interior.inside(point, frame.Position, frame.RightVector, frame.UpVector, frame.LookVector, size)
end

-- A client's physics and model updates can land in either order. Complete only the missing half of the server's
-- rigid move, at the first frame one of the two has arrived. Never apply it twice or move an unrelated body.
local function carry(w: World, view: View, s: Instance, humanoid: Humanoid, target: CFrame)
	if view.carrying == s then
		return
	end
	local model = LiftWorld.carModel(w, s)
	local cab = if model ~= nil then model.PrimaryPart else nil
	if model == nil or cab == nil then
		if view.missing ~= s then
			view.missing = s
			warn("LiftRide: waiting for the Cab of " .. s.Name)
		end
		return
	end
	view.missing = nil
	local character = w.player.Character
	local root = humanoid.RootPart
	local from = cab.CFrame
	if character == nil or root == nil or inside(target, cab.Size, from.Position) then
		return
	end
	view.carrying = s
	RunService:BindToRenderStep(N.Bind.Carry, Enum.RenderPriority.Camera.Value - 1, function()
		if w.aboard() ~= s or w.player.Character ~= character or humanoid.Health <= 0 or humanoid.RootPart ~= root then
			release(view)
			return
		end
		local to = cab.CFrame
		if to == from and math.abs(target.Position.Y - root.Position.Y) > cab.Size.Y / 2 then
			return
		end
		local arrived = inside(target, cab.Size, root.Position)
		if to == from and not arrived then
			return
		end
		release(view)
		if to == from then
			to = target
			model:PivotTo(to * from:ToObjectSpace(model:GetPivot()))
		elseif not inside(target, cab.Size, to.Position) then
			warn("LiftRide: " .. s.Name .. " moved off its route")
			return
		elseif not arrived and inside(from, cab.Size, root.Position) then
			character:PivotTo(to * from:ToObjectSpace(character:GetPivot()))
		end
		local camera = workspace.CurrentCamera
		if camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable and camera.CameraSubject == humanoid then
			camera.CFrame = to * from:ToObjectSpace(camera.CFrame)
			camera.Focus = to * from:ToObjectSpace(camera.Focus)
		end
	end)
end

local function start(w: World, view: View, params: Rumble.Params)
	if view.shaking then
		return
	end
	view.shaking = true
	-- before the camera's update: last frame's offset off, so the camera works from its own CFrame
	RunService:BindToRenderStep(N.Bind.Undo, Enum.RenderPriority.Camera.Value - 1, function()
		undo(view)
	end)
	-- after it: this frame's offset on, at the ride's time on the server clock
	RunService:BindToRenderStep(N.Bind.Shake, Enum.RenderPriority.Camera.Value + 1, function()
		local s = w.riding()
		local camera = workspace.CurrentCamera
		if s == nil or camera == nil or w.attr(s, ATTR.RideCab) ~= false then
			stop(view)
			return
		end
		local t0, d = w.attr(s, ATTR.RideT0), w.attr(s, ATTR.RideDuration)
		if t0 ~= nil and d ~= nil then
			local x, y, roll = Rumble.at(workspace:GetServerTimeNow() - t0, d, params)
			view.applied, view.shaken = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll), camera
			camera.CFrame *= view.applied
		end
	end)
end

-- the death watch let go
local function forgetDeath(view: View)
	local died = view.died
	if died ~= nil then
		died:Disconnect()
		view.died = nil
	end
end

function LiftRide.new(w: World): Ride
	local params = paramsOf(w)
	local view: View =
		{ shaking = false, applied = CFrame.identity, shaken = nil, died = nil, carrying = nil, missing = nil }
	local function reset()
		stop(view)
		forgetDeath(view)
	end
	w.own(w.player.CharacterAdded:Connect(reset))
	w.own(w.player.CharacterRemoving:Connect(reset))
	return {
		step = function(still: boolean)
			local s, humanoid = w.riding()
			if humanoid ~= nil and view.died == nil then
				view.died = humanoid.Died:Connect(reset)
			end
			if view.carrying ~= nil and w.aboard() ~= view.carrying then
				release(view)
			end
			local target = if s ~= nil then w.attr(s, ATTR.RideCab) else nil
			if target == false and not still and view.carrying == nil then
				start(w, view, params)
			elseif s ~= nil and target ~= nil and target ~= false and humanoid ~= nil then
				stopShake(view)
				carry(w, view, s, humanoid, target)
			else
				stopShake(view)
			end
		end,
		destroy = reset,
	}
end

return table.freeze(LiftRide)
