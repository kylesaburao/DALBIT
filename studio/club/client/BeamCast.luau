--!strict
-- One laser firing step (brief 46 item 10): casting a beam, stopping it at its first hit or its limit, and placing its
-- end. Every venue's beams fire through here; where a beam aims and when it casts stay the caller's.
--   BeamCast.length(from, dir, max, params, limit?) -> number
--     how far a beam from world point from along world unit direction dir runs: the ray's first hit (its distance from
--     from), else its cap: max, or limit(from, dir, max) when that is shorter. A cap of 0 or less is 0, with no ray cast
--   BeamCast.place(target, origin, dir, length)
--     the beam's end attachment at origin + dir * length, all in its lens's space (dir a unit direction)
--   BeamCast.fire(target, cf, origin, dir, max, params, limit?) -> number
--     length and place in one, from the lens's CFrame cf and its lens-space origin and dir; returns the length
--   export type Limit = (from, dir, max) -> number
--     the longest a beam may run, from the same world values as length (a venue's clearance rule)
-- State: none. No yields: Raycast returns in the frame. Test: studio/club/tests/show/beam_cast.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.BeamCast. Mirror of studio/club/client/BeamCast.luau.
export type Limit = (from: Vector3, dir: Vector3, max: number) -> number

local BeamCast = {}

function BeamCast.length(from: Vector3, dir: Vector3, max: number, params: RaycastParams, limit: Limit?): number
	local cap = if limit ~= nil then math.min(max, limit(from, dir, max)) else max
	if cap <= 0 then
		return 0
	end
	local hit = workspace:Raycast(from, dir * cap, params)
	return if hit ~= nil then (hit.Position - from).Magnitude else cap
end

function BeamCast.place(target: Attachment, origin: Vector3, dir: Vector3, length: number)
	target.Position = origin + dir * length
end

function BeamCast.fire(
	target: Attachment,
	cf: CFrame,
	origin: Vector3,
	dir: Vector3,
	max: number,
	params: RaycastParams,
	limit: Limit?
): number
	local length = BeamCast.length(cf * origin, cf:VectorToWorldSpace(dir), max, params, limit)
	BeamCast.place(target, origin, dir, length)
	return length
end

return table.freeze(BeamCast)
