--!strict
-- The ride's rumble on each client (a part of LiftClient, over LiftWorld). While the player's car is Riding and their
-- character is alive, unless the car is a moving one (its Kind Config's Moving: its glide is the ride's feel), the camera takes the ride's jolt, rumble and settle (ReplicatedStorage.DalbitLifts.Rumble, from
-- the car's RideT0 and RideDuration): bound to the render step just after the camera's update, laid on its fresh CFrame
-- each frame, and taken back off just before the next update, so the camera's own control and zoom never see it and it
-- never accumulates. Unbound, with the offset taken off, as soon as the ride ends, the player leaves the car (the HUD
-- hides), or the character dies or respawns; never with reduce motion on.
--
--   LiftRide.new(world) -> Ride   ride.step(still): each frame, the rumble bound while the player rides (world.riding)
--       and still is false, else unbound
-- State: whether the rumble is bound, the offset laid on and the camera it is on, and the character's death watch, held
--   in the Ride it was made for and written only here. The character watches are the session's (world.own); the death
--   watch is the character's, let go as it leaves.
-- Types: Ride.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftRide. Mirror of studio/lifts/client/LiftRide.luau in the project
-- folder.
local RunService = game:GetService("RunService")

local N = require("./LiftNames")
local Rumble = require("./Rumble")
local LiftWorld = require("./LiftWorld")

local ATTR, CONFIG = N.Attr, N.Config

local LiftRide = {}

export type Ride = { step: (still: boolean) -> () }
type World = LiftWorld.World

-- the rumble's state: bound (shaking), the offset laid on (applied) and the camera it is on (shaken), the character's
-- death watch (died)
type Shake = { shaking: boolean, applied: CFrame, shaken: Camera?, died: RBXScriptConnection? }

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
local function undo(sh: Shake)
	local shaken = sh.shaken
	if shaken ~= nil and sh.applied ~= CFrame.identity then
		shaken.CFrame *= sh.applied:Inverse()
	end
	sh.applied, sh.shaken = CFrame.identity, nil
end

local function stop(sh: Shake)
	if sh.shaking then
		sh.shaking = false
		RunService:UnbindFromRenderStep(N.Bind.Undo)
		RunService:UnbindFromRenderStep(N.Bind.Shake)
	end
	undo(sh)
end

local function start(w: World, sh: Shake, params: Rumble.Params)
	if sh.shaking then
		return
	end
	sh.shaking = true
	-- before the camera's update: last frame's offset off, so the camera works from its own CFrame
	RunService:BindToRenderStep(N.Bind.Undo, Enum.RenderPriority.Camera.Value - 1, function()
		undo(sh)
	end)
	-- after it: this frame's offset on, at the ride's time on the server clock
	RunService:BindToRenderStep(N.Bind.Shake, Enum.RenderPriority.Camera.Value + 1, function()
		local s = w.riding()
		local camera = workspace.CurrentCamera
		if s == nil or camera == nil then
			stop(sh)
			return
		end
		local t0, d = w.attr(s, ATTR.RideT0), w.attr(s, ATTR.RideDuration)
		if t0 ~= nil and d ~= nil then
			local x, y, roll = Rumble.at(workspace:GetServerTimeNow() - t0, d, params)
			sh.applied, sh.shaken = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll), camera
			camera.CFrame *= sh.applied
		end
	end)
end

-- the death watch let go
local function forgetDeath(sh: Shake)
	local died = sh.died
	if died ~= nil then
		died:Disconnect()
		sh.died = nil
	end
end

-- a death, a departing character or a new one takes the rumble off at once
local function watchCharacters(w: World, sh: Shake)
	local player = w.player
	local function watchCharacter(character: Model)
		stop(sh)
		forgetDeath(sh)
		local humanoid = character:WaitForChild(N.Class.Humanoid) :: Humanoid
		sh.died = humanoid.Died:Connect(function()
			stop(sh)
		end)
	end
	w.own(player.CharacterAdded:Connect(watchCharacter))
	w.own(player.CharacterRemoving:Connect(function()
		forgetDeath(sh)
		stop(sh)
	end))
	if player.Character ~= nil then
		task.spawn(watchCharacter, player.Character)
	end
end

function LiftRide.new(w: World): Ride
	local params = paramsOf(w)
	local moving = w.cfg(CONFIG.Moving)
	local sh: Shake = { shaking = false, applied = CFrame.identity, shaken = nil, died = nil }
	watchCharacters(w, sh)
	return {
		step = function(still: boolean)
			local s = w.riding()
			if s ~= nil and not still and w.attr(s, ATTR.Kind) ~= moving then
				start(w, sh, params)
			else
				stop(sh)
			end
		end,
	}
end

return table.freeze(LiftRide)
