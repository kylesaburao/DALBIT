--!strict
-- A thrown glowstick's flight and its time on the floor (docs/detail-notes/b4-features-design.md item 6; brief 61 item
-- 242): the values, each with its reason, and the rules the server's throw (ClubThrow, the players' shared sticks) and
-- each client's NPC throw (ClubNpcSticks, the client-only sticks) both read. The gap and the crowd's draw are the
-- server's alone (ClubThrowConfig, ClubThrowRules). Pure Luau on plain numbers (no Roblox API), so the offline test
-- (studio/club/tests/clubthrow.luau) drives it.
--
--   ClubThrowFlight.Speed, .Arc, .Spin, .HandOffset, .Glow, .FadeTime, .MaxOnFloor, .AnimId, .ReleaseTime -- below
--   ClubThrowFlight.overflow(count, cap) -> number    how many of count sticks on the floor must fade, oldest first,
--                                                     to keep cap
--   ClubThrowFlight.velocity(ax, ay, az, speed, arc) -> (x, y, z)   the stick's launch velocity: speed along the aim
--                                                     (a unit vector) plus arc straight up
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubThrowFlight. Mirror of studio/club/client/ClubThrowFlight.luau in
-- the project folder.
local ClubThrowFlight = {
	-- sticks glowing on the floor at once, kept apiece by the server (the players' sticks) and by each client (the NPCs'
	-- sticks it threw itself); one more and the oldest fades first
	MaxOnFloor = 30,
	Glow = 60, -- seconds a stick glows on the floor before it fades
	FadeTime = 1.5, -- seconds the fade out takes, then the stick is gone
	Speed = 28, -- studs a second along the aim as it leaves the hand: a soft lob a few metres across the pit
	Arc = 14, -- studs a second added straight up, so it arcs over the crowd's heads rather than flying flat
	Spin = 10, -- radians a second the stick tumbles end over end as it flies
	HandOffset = 1.2, -- studs ahead of the hand along the aim where it appears, clear of the thrower's own body
	-- the OverarmThrow animation's id (the user's upload, b1's studio/anim/out/features34); 0 would mean none, and the
	-- stick would leave the hand at once
	AnimId = 76378515140785,
	-- seconds into the throw where its Release marker sits: the stick leaves then if no marker fires first, or if the
	-- animation does not load
	ReleaseTime = 0.45,
}

function ClubThrowFlight.overflow(count: number, cap: number): number
	return math.max(0, count - cap)
end

function ClubThrowFlight.velocity(
	ax: number,
	ay: number,
	az: number,
	speed: number,
	arc: number
): (number, number, number)
	return ax * speed, ay * speed + arc, az * speed
end

return table.freeze(ClubThrowFlight)
