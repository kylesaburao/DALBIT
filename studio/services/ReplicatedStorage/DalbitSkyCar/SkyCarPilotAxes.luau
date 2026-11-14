--!strict
-- The pilot's move and turn from what is held (brief 69 items 3, 33, 34; SkyCarPilotInput's pure part): move is forward
-- (+) and back (-), turn the pilot's right (+) and left (-), each -1..1 (SkyCarFlight.Input). Three sources, ranked and
-- never summed, so one device steers at a time: the movement keys when any is held, else the gamepad's left stick past
-- its dead zone, else the touch thumbstick's move (Roblox's own touch controls move the Humanoid relative to the camera,
-- so Humanoid.MoveDirection carries it as a world direction; read on a touch screen only). Pure Luau, no Roblox API;
-- returns tuples, allocating nothing.
--   SkyCarPilotAxes.keys(forward, back, left, right) -> (move, turn)   the held keys; opposite keys cancel
--   SkyCarPilotAxes.stick(x, y, deadzone) -> (move, turn)   a stick's position (+Y forward, +X right): rest while its
--       travel is under deadzone (Kit.SkyCar.Flight.Keys.StickDeadzone), else each axis within -1..1
--   SkyCarPilotAxes.world(dx, dz, lookX, lookZ) -> (move, turn)   a level world direction (MoveDirection's X and Z)
--       against the camera's level look: along the look is forward, along its right turn; rest when the look has no
--       level part
--   SkyCarPilotAxes.pick(km, kt, sm, st, tm, tt) -> (move, turn)   the first source not at rest: keys, stick, touch
-- Test: tests/skycar_pilot_axes.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotAxes. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotAxes.luau.

local SkyCarPilotAxes = {}

local function sign(on: boolean): number
	return if on then 1 else 0
end

function SkyCarPilotAxes.keys(forward: boolean, back: boolean, left: boolean, right: boolean): (number, number)
	return sign(forward) - sign(back), sign(right) - sign(left)
end

function SkyCarPilotAxes.stick(x: number, y: number, deadzone: number): (number, number)
	if math.sqrt(x * x + y * y) < deadzone then
		return 0, 0
	end
	return math.clamp(y, -1, 1), math.clamp(x, -1, 1)
end

function SkyCarPilotAxes.world(dx: number, dz: number, lookX: number, lookZ: number): (number, number)
	local length = math.sqrt(lookX * lookX + lookZ * lookZ)
	if length == 0 then
		return 0, 0
	end
	local lx, lz = lookX / length, lookZ / length
	-- the look's level right is (-lz, lx): Roblox's look -Z has its right +X
	return math.clamp(dx * lx + dz * lz, -1, 1), math.clamp(-dx * lz + dz * lx, -1, 1)
end

function SkyCarPilotAxes.pick(
	keyMove: number,
	keyTurn: number,
	stickMove: number,
	stickTurn: number,
	touchMove: number,
	touchTurn: number
): (number, number)
	if keyMove ~= 0 or keyTurn ~= 0 then
		return keyMove, keyTurn
	elseif stickMove ~= 0 or stickTurn ~= 0 then
		return stickMove, stickTurn
	end
	return touchMove, touchTurn
end

return table.freeze(SkyCarPilotAxes)
