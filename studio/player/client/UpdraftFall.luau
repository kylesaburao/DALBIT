--!strict
-- The updraft's falls (brief 66 answer 21.34, the user: "Catch falls only"; README section 32): pure Luau on plain
-- values, shared by the server (ServerScriptService.DalbitPlayer.Updraft), the client
-- (ReplicatedStorage.DalbitPlayer.Updraft), UpdraftRules (whose zoneOf and pastGuard read a body's fall on a court) and
-- the offline tests (studio/player/tests/updraft_court.luau).
-- A body's fall (Fall): whether it is airborne now, and the level its feet last stood at, in each edge owner's plan
-- terms (Owner key -> a plan z): where its current fall began, or where it stands. A body is airborne in the Humanoid
-- states AIRBORNE names (Jumping and Freefall: it has left whatever held it up); in any other it stands on something
-- (a floor, a seat, a ladder), and each step it is fed records its feet there. So a jump's level is the floor it
-- left, never its peak, and a body that has never stood since its record began has no level.
-- A court (UpdraftRules.Court) takes a body only in a fall that began at or above its level (its fz, midway between
-- the steps' top tier and the house's lowest floor; UpdraftFall.takes), and the server counts a body on a court whose
-- feet last stood at or above it as seen there (UpdraftFall.from).
-- The caller keeps one record per body and refills it, so a frame allocates nothing.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftFall. Mirror of studio/player/client/UpdraftFall.luau in the
-- project folder.
local UpdraftFall = {}

export type Fall = { airborne: boolean, from: { [string]: number } }

-- the Humanoid states (Enum.HumanoidStateType's item names) a body is airborne in
local AIRBORNE: { [string]: boolean } = table.freeze({ Jumping = true, Freefall = true })

-- whether a Humanoid in the state named `state` (its HumanoidStateType's Name) is airborne
function UpdraftFall.isAirborne(state: string): boolean
	return AIRBORNE[state] == true
end

-- a body's record before any step: not airborne, no level
function UpdraftFall.new(): Fall
	return { airborne = false, from = {} }
end

-- forgets a record's level (a new body): as UpdraftFall.new's
function UpdraftFall.reset(f: Fall)
	f.airborne = false
	table.clear(f.from)
end

-- One step of body record f: airborne or standing, its root at `at` (its place in each owner's terms, Owner key ->
-- { x, y, z }) standing rootUp over its feet. Standing, the feet's level in each owner's terms is recorded.
function UpdraftFall.step(f: Fall, airborne: boolean, at: { [string]: { number } }, rootUp: number)
	f.airborne = airborne
	if airborne then
		return
	end
	for owner, p in at do
		f.from[owner] = p[3] - rootUp
	end
end

-- Whether the body's feet last stood at or above plan z `level` in `owner`'s terms, airborne or not (f nil: no body
-- record, never).
function UpdraftFall.from(f: Fall?, owner: string, level: number): boolean
	if f == nil then
		return false
	end
	local z = f.from[owner]
	return z ~= nil and z >= level
end

-- Whether the body is airborne in a fall that began at or above plan z `level` in `owner`'s terms (f nil: never).
function UpdraftFall.takes(f: Fall?, owner: string, level: number): boolean
	return f ~= nil and f.airborne and UpdraftFall.from(f, owner, level)
end

return table.freeze(UpdraftFall)
