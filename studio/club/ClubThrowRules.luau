--!strict
-- The glowstick throw's rules (ClubThrow), pure Luau on plain numbers (no Roblox API), so the offline test
-- (studio/club/tests/clubthrow.luau) drives them. Every value comes in from the caller (ClubThrowConfig's).
--
--   ClubThrowRules.ready(last, now, gap) -> boolean       a thrower may throw now: never thrown (last nil), or gap
--                                                         seconds or more since its last throw
--   ClubThrowRules.overflow(count, cap) -> number         how many of count sticks on the floor must fade, oldest
--                                                         first, to keep cap
--   ClubThrowRules.velocity(ax, ay, az, speed, arc) -> (x, y, z)   the stick's launch velocity: speed along the aim
--                                                         (a unit vector) plus arc straight up
--   ClubThrowRules.npcCount(available, min, max, draw) -> number   how many of the available stick holders throw on a
--                                                         peak drop: draw(min, max) (an integer draw), never more
--                                                         than are available
--   ClubThrowRules.aimToward(fx, fz, tx, tz, angle, lift) -> (x, y, z)   an NPC's aim: the flat line from (fx, fz)
--                                                         to (tx, tz) turned by angle radians, rising lift per stud
--                                                         ahead, as a unit vector; straight ahead along +x when the two
--                                                         points coincide
-- ModuleScript at ServerScriptService.DalbitClub.ClubThrowRules. Mirror of studio/club/ClubThrowRules.luau in the
-- project folder.
local ClubThrowRules = {}

local SAME_POINT = 1e-6 -- studs: closer than this the line to the target has no direction

function ClubThrowRules.ready(last: number?, now: number, gap: number): boolean
	return last == nil or now - last >= gap
end

function ClubThrowRules.overflow(count: number, cap: number): number
	return math.max(0, count - cap)
end

function ClubThrowRules.velocity(
	ax: number,
	ay: number,
	az: number,
	speed: number,
	arc: number
): (number, number, number)
	return ax * speed, ay * speed + arc, az * speed
end

function ClubThrowRules.npcCount(available: number, min: number, max: number, draw: (number, number) -> number): number
	if available <= 0 then
		return 0
	end
	return math.min(available, draw(min, max))
end

function ClubThrowRules.aimToward(
	fx: number,
	fz: number,
	tx: number,
	tz: number,
	angle: number,
	lift: number
): (number, number, number)
	local dx, dz = tx - fx, tz - fz
	local flat = math.sqrt(dx * dx + dz * dz)
	if flat < SAME_POINT then
		dx, dz = 1, 0
	else
		dx, dz = dx / flat, dz / flat
	end
	local c, s = math.cos(angle), math.sin(angle)
	local rx, rz = dx * c - dz * s, dx * s + dz * c
	local length = math.sqrt(1 + lift * lift)
	return rx / length, lift / length, rz / length
end

return table.freeze(ClubThrowRules)
