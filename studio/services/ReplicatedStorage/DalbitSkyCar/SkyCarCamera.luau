--!strict
-- The camera in the sky car's frame (brief 68 items 54 and 57; docs/detail-notes/68/runtime.md "The camera"), on each
-- client. While the local rider sits in a car, two render steps sit around the house camera's own: before it
-- (Enum.RenderPriority.Camera - Kit.SkyCar.CameraUndo) the rotation laid on at the last frame is taken back off about
-- the point it was laid on about, so the house camera sees its own upright camera and works in the car's frame (the
-- player's orbit, zoom and first-person look stay relative to the car); after it (Camera + Kit.SkyCar.CameraApply) this
-- frame's rotation is laid on about the camera's focus. The two steps are outside the tipsy sway's, the lift rumble's
-- and ECLIPSE's shake's, so every offset nests and undoes exactly.
-- The rotation is the car's turn since the rider sat (SkyCarCameraMath.relative), so nothing jumps at the sit: in full,
-- with the car's bank (item 54); under REDUCE MOTION (the LocalPlayer attribute Kit.House.ReduceMotion, followed as it
-- changes) its heading alone (SkyCarCameraMath.level), so the horizon stays level and the camera still turns and moves
-- with the car (item 57). The steps write nothing while the camera is Scriptable (photo mode holds it, and puts back the
-- camera it found, rotation included, which the next undo takes off).
-- On leaving the seat the last rotation comes off once and its heading is laid back on (SkyCarCameraMath.level), so the
-- horizon levels and the view keeps facing where it faced; the house camera then holds the camera alone.
-- The car's pose is SkyCarMotion's, set in its render step before these. Nothing is allocated per frame but CFrame
-- values.
--   SkyCarCamera.new(cfg, player) -> CarCamera   follows player's REDUCE MOTION (cfg: Kit.SkyCar)
--   SkyCarCamera.ride(camera, cframe)          the rider sat; cframe: the car's Root pose now. Binds the two steps
--   SkyCarCamera.car(camera, cframe)           the car's Root pose this frame (SkyCarMotion's), read by the apply step
--   SkyCarCamera.leave(camera)                 the rider left the seat: the last rotation off, its heading kept, the
--                                              steps unbound
--   SkyCarCamera.destroy(camera)               leave, and its REDUCE MOTION watch ended
-- Types: CarCamera.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarCamera. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarCamera.luau.
local RunService = game:GetService("RunService")

local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarCameraMath = require("./SkyCarCameraMath")
local SkyCarNames = require("./SkyCarNames")

type Mat = SkyCarCameraMath.Mat

export type CarCamera = {
	undoAt: number,
	applyAt: number,
	reduce: boolean,
	riding: boolean,
	-- the car's pose this frame, and the rotations as SkyCarCameraMath's records, made once
	cframe: CFrame,
	sit: Mat,
	now: Mat,
	relative: Mat,
	applied: Mat,
	kept: Mat,
	-- the rotation laid on at the last frame and the point it turned about; identity while none is on
	on: CFrame,
	pivot: Vector3,
	-- ends its connections: a closure over its Scope, so no Scope type crosses a module's API
	clean: () -> (),
}

local BIND = SkyCarNames.Bind
local SCRIPTABLE = Enum.CameraType.Scriptable

local SkyCarCamera = {}

-- a CFrame's rotation into a Mat (CFrame:GetComponents' order after the position)
local function read(cf: CFrame, out: Mat)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	out[1], out[2], out[3], out[4], out[5], out[6], out[7], out[8], out[9] = r00, r01, r02, r10, r11, r12, r20, r21, r22
end

local function rotation(m: Mat): CFrame
	return CFrame.new(0, 0, 0, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9])
end

-- the camera turned by r about the point p
local function turn(camera: Camera, r: CFrame, p: Vector3)
	camera.CFrame = CFrame.new(p) * r * CFrame.new(-p) * camera.CFrame
end

local function undo(state: CarCamera)
	local camera = workspace.CurrentCamera
	if camera == nil or camera.CameraType == SCRIPTABLE or state.on == CFrame.identity then
		return
	end
	turn(camera, state.on:Inverse(), state.pivot)
	state.on = CFrame.identity
end

local function apply(state: CarCamera)
	local camera = workspace.CurrentCamera
	if camera == nil or camera.CameraType == SCRIPTABLE or state.on ~= CFrame.identity then
		return
	end
	read(state.cframe, state.now)
	SkyCarCameraMath.relative(state.now, state.sit, state.relative)
	if state.reduce then
		SkyCarCameraMath.level(state.relative, state.applied)
	else
		SkyCarCameraMath.set(state.applied, state.relative)
	end
	local r = rotation(state.applied)
	local p = camera.Focus.Position
	turn(camera, r, p)
	state.on, state.pivot = r, p
end

function SkyCarCamera.new(cfg: typeof(Kit.SkyCar), player: Player): CarCamera
	local scope = Scope.new()
	local state: CarCamera = {
		undoAt = Enum.RenderPriority.Camera.Value - cfg.CameraUndo,
		applyAt = Enum.RenderPriority.Camera.Value + cfg.CameraApply,
		reduce = false,
		riding = false,
		cframe = CFrame.identity,
		sit = SkyCarCameraMath.new(),
		now = SkyCarCameraMath.new(),
		relative = SkyCarCameraMath.new(),
		applied = SkyCarCameraMath.new(),
		kept = SkyCarCameraMath.new(),
		on = CFrame.identity,
		pivot = Vector3.zero,
		clean = function()
			scope:clean()
		end,
	}
	local name: string = Kit.House.ReduceMotion
	local function follow()
		state.reduce = player:GetAttribute(name) == true
	end
	scope:add(player:GetAttributeChangedSignal(name):Connect(follow))
	follow()
	return state
end

function SkyCarCamera.ride(state: CarCamera, cframe: CFrame)
	state.cframe = cframe
	read(cframe, state.sit)
	if state.riding then
		return
	end
	state.riding = true
	RunService:BindToRenderStep(BIND.CameraUndo, state.undoAt, function()
		undo(state)
	end)
	RunService:BindToRenderStep(BIND.CameraApply, state.applyAt, function()
		apply(state)
	end)
end

function SkyCarCamera.car(state: CarCamera, cframe: CFrame)
	state.cframe = cframe
end

function SkyCarCamera.leave(state: CarCamera)
	if not state.riding then
		return
	end
	state.riding = false
	RunService:UnbindFromRenderStep(BIND.CameraUndo)
	RunService:UnbindFromRenderStep(BIND.CameraApply)
	local camera = workspace.CurrentCamera
	if camera == nil or camera.CameraType == SCRIPTABLE or state.on == CFrame.identity then
		state.on = CFrame.identity
		return
	end
	-- the last rotation off, then its heading back on about the same point
	SkyCarCameraMath.level(state.applied, state.kept)
	turn(camera, rotation(state.kept) * state.on:Inverse(), state.pivot)
	state.on = CFrame.identity
end

function SkyCarCamera.destroy(state: CarCamera)
	SkyCarCamera.leave(state)
	state.clean()
end

return table.freeze(SkyCarCamera)
