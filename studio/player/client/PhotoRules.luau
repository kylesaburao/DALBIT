--!strict
-- Photo mode's arithmetic and bookkeeping (phase 5q; studio/player/client/PhotoCamera.client.luau): pure Luau on plain
-- numbers and duck-typed tables, so the client runs it on Instances and the offline tests
-- (studio/player/tests/photo.luau) drive it on stand-ins. Angles are radians. Exports the type Look (disc's looks).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoRules. Mirror of studio/player/client/PhotoRules.luau in the
-- project folder.
local PhotoRules = {}

-- point (x, y, z) kept inside the sphere of radius r round (cx, cy, cz): unchanged inside it, else moved straight back
-- onto its surface
function PhotoRules.clamp(x: number, y: number, z: number, cx: number, cy: number, cz: number, r: number)
	local dx, dy, dz = x - cx, y - cy, z - cz
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	if d <= r then
		return x, y, z
	end
	local k = r / d
	return cx + dx * k, cy + dy * k, cz + dz * k
end

-- the flight's direction from a level move (x, z: the Humanoid's MoveDirection, a world direction) and the vertical
-- input v (1 up, -1 down, 0 none), at most unit length, so a diagonal flies no faster than a straight line
function PhotoRules.fly(x: number, z: number, v: number): (number, number, number)
	local d = math.sqrt(x * x + v * v + z * z)
	if d > 1 then
		return x / d, v / d, z / d
	end
	return x, v, z
end

-- value moved by `by`, kept in min..max
function PhotoRules.step(value: number, by: number, min: number, max: number): number
	return math.clamp(value + by, min, max)
end

-- the look turned by a drag of (dx, dy) at rate k per unit (right turns right, down looks down), the pitch kept within
-- pitchMax of level
function PhotoRules.look(
	yaw: number,
	pitch: number,
	dx: number,
	dy: number,
	k: number,
	pitchMax: number
): (number, number)
	return yaw - dx * k, math.clamp(pitch - dy * k, -pitchMax, pitchMax)
end

-- the PHOTO disc's look and whether it responds: in a lift car (inCar) the `off` look (its word's text role and its
-- ring's ring role) and no press; else the `rest` look and a press. Returns the text role, the ring role and whether
-- it responds.
export type Look = { role: string, ring: string }
function PhotoRules.disc(inCar: boolean, rest: Look, off: Look): (string, string, boolean)
	local l = if inCar then off else rest
	return l.role, l.ring, not inCar
end

-- whether a press that moved `moved` px in all and lasted `held` seconds is a tap
function PhotoRules.isTap(moved: number, held: number, slop: number, maxTime: number): boolean
	return moved < slop and held <= maxTime
end

-- the named fields of obj, copied
function PhotoRules.save(obj, fields: { string }): { [string]: any }
	local saved = {}
	for _, f in fields do
		saved[f] = obj[f]
	end
	return saved
end

-- the saved fields written back onto obj in `fields`' order; a field saved as nil (or dropped from saved) is left
-- as it is
function PhotoRules.restore(obj, saved: { [string]: any }, fields: { string })
	for _, f in fields do
		if saved[f] ~= nil then
			obj[f] = saved[f]
		end
	end
end

-- every gui in guis that skip(gui) passes over and is Enabled turned off and added to held (gui -> true), so release
-- turns back on exactly those. skip comes first, so a child with no Enabled (a Folder, a script) is never read. Run
-- again while hidden, it takes a gui its owner turned back on too.
function PhotoRules.hold(held: { [any]: boolean }, guis: { any }, skip: (any) -> boolean)
	for _, gui in guis do
		if not skip(gui) and gui.Enabled then
			held[gui] = true
			gui.Enabled = false
		end
	end
end

-- every held gui turned back on; held emptied
function PhotoRules.release(held: { [any]: boolean })
	for gui in held do
		gui.Enabled = true
	end
	table.clear(held)
end

-- the core UI's state by type (get(t) for each of types), then all of it off (set(all, false)); coreBack puts each
-- type back as it was
function PhotoRules.coreOff(
	types: { any },
	get: (any) -> boolean,
	set: (any, boolean) -> (),
	all: any
): { [any]: boolean }
	local was = {}
	for _, t in types do
		was[t] = get(t)
	end
	set(all, false)
	return was
end

function PhotoRules.coreBack(was: { [any]: boolean }, set: (any, boolean) -> ())
	for t, on in was do
		set(t, on)
	end
end

return PhotoRules
