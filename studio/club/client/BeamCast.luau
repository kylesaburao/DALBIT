--!strict
-- One laser firing step (brief 46 item 10): casting a beam, stopping it at its first hit or its limit, and placing its
-- end, and what a beam's ray never stops on: characters. Every venue's beams fire through here; where a beam aims and
-- when it casts stay the caller's.
--   BeamCast.length(from, dir, max, params, limit?) -> number
--     how far a beam from world point from along world unit direction dir runs: the ray's first hit (its distance from
--     from), else max, or limit(from, dir, max) when that is shorter (at least 0). The ray always runs for max: a limit
--     stands in for what isn't there, and never cuts a beam that would have hit something past it
--   BeamCast.cast(from, dir, max, params, limit?) -> (number, RaycastResult?)
--     length's cast, with the ray's first hit (nil: none, the length then max or the limit's): the renderer's hit test
--     reads what the beam stopped on from the one ray that draws it (brief 51 item 92)
--   BeamCast.place(target, origin, dir, length)
--     the beam's end attachment at origin + dir * length, all in its lens's space (dir a unit direction)
--   BeamCast.fire(target, cf, origin, dir, max, params, limit?) -> number
--     length and place in one, from the lens's CFrame cf and its lens-space origin and dir; returns the length
--   BeamCast.characters(list, folders?)
--     appends to list (an Exclude list) every player's Character and each of the named folders (folders: NPC body
--     folders' names) standing under workspace now; a folder not there yet holds nothing a ray can hit. It reads the
--     moment it is called: the caller lists again when a character or folder arrives
--   export type Limit = (from, dir, max) -> number
--     the longest a beam whose ray hit nothing may run, from the same world values as length (a venue's streaming limit)
-- State: none. No yields: Raycast returns in the frame. Test: studio/club/tests/show/beam_cast.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.BeamCast. Mirror of studio/club/client/BeamCast.luau.
export type Limit = (from: Vector3, dir: Vector3, max: number) -> number

local BeamCast = {}

function BeamCast.characters(list: { Instance }, folders: { string }?)
	for _, player in game:GetService("Players"):GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(list, character)
		end
	end
	if folders == nil then
		return
	end
	for _, name in folders do
		local folder = workspace:FindFirstChild(name)
		if folder ~= nil then
			table.insert(list, folder)
		end
	end
end

function BeamCast.cast(
	from: Vector3,
	dir: Vector3,
	max: number,
	params: RaycastParams,
	limit: Limit?
): (number, RaycastResult?)
	local hit = workspace:Raycast(from, dir * max, params)
	if hit ~= nil then
		return (hit.Position - from).Magnitude, hit
	end
	local length = if limit ~= nil then math.max(0, math.min(max, limit(from, dir, max))) else max
	return length, nil
end

function BeamCast.length(from: Vector3, dir: Vector3, max: number, params: RaycastParams, limit: Limit?): number
	local length = BeamCast.cast(from, dir, max, params, limit)
	return length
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
