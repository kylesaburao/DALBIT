--!strict
-- HandTap: the phone's tap-only flow (phase 6b3-A, sub-task A3; brief 22 item 43: "Tap an item to pick it up and tap a
-- spot to place it; the hand jumps there"; "tap your own character to eat; the tap area covers the head and upper
-- body"). Pure Luau with no Roblox API, so the offline tests drive it. A phone shows no glow.
--   A tap is one of: on yourself (the tap's ray passes within TapHead of your head or TapBody of your upper torso), on
-- a pickable or a spot (HandTarget's, at the tap's point on the table), or on nothing. The hand jumps to the tapped
-- point (no ease) and the act is HandIntent's for that hit, as a click's would be.
--
--   HandTap.rayGap(ox, oy, oz, dx, dy, dz, px, py, pz) -> number    the ray's closest pass to a point (ahead only; d unit)
--   HandTap.onSelf(ray, head, torso, t) -> boolean                   ray { ox, oy, oz, dx, dy, dz }; points { x, y, z }
--   HandTap.land(state, x, z, under, t)                              the hand jumps over (x, z) at its hover height
-- t is Kit.Food.Hand (TapHead, TapBody; HandAim's for land).
-- ModuleScript at ReplicatedStorage.DalbitFood.HandTap. Mirror of studio/services/ReplicatedStorage/DalbitFood/HandTap.luau.

local HandAim = require(if script then script.Parent.HandAim else "./HandAim")

local HandTap = {}

export type Ray = { ox: number, oy: number, oz: number, dx: number, dy: number, dz: number }
export type Point3 = { x: number, y: number, z: number }
export type Tuning = { TapHead: number, TapBody: number }

function HandTap.rayGap(
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	px: number,
	py: number,
	pz: number
): number
	local vx, vy, vz = px - ox, py - oy, pz - oz
	local along = math.max(0, vx * dx + vy * dy + vz * dz)
	local cx, cy, cz = ox + dx * along - px, oy + dy * along - py, oz + dz * along - pz
	return math.sqrt(cx * cx + cy * cy + cz * cz)
end

function HandTap.onSelf(ray: Ray, head: Point3?, torso: Point3?, t: Tuning): boolean
	if
		head ~= nil
		and HandTap.rayGap(ray.ox, ray.oy, ray.oz, ray.dx, ray.dy, ray.dz, head.x, head.y, head.z) <= t.TapHead
	then
		return true
	end
	return torso ~= nil
		and HandTap.rayGap(ray.ox, ray.oy, ray.oz, ray.dx, ray.dy, ray.dz, torso.x, torso.y, torso.z) <= t.TapBody
end

function HandTap.land(state: HandAim.State, x: number, z: number, under: number, t: HandAim.Tuning)
	HandAim.jump(state, x, HandAim.hoverY(under, 0, t), z)
	state.onTable = true
end

return table.freeze(HandTap)
