--!strict
-- The glowstick throw's values (ClubThrow; docs/detail-notes/b4-features-design.md item 6), each with its reason. Pure
-- data: the offline test (studio/club/tests/clubthrow.luau) reads it.
-- ModuleScript at ServerScriptService.DalbitClub.ClubThrowConfig. Mirror of studio/club/ClubThrowConfig.luau in the
-- project folder.
return table.freeze({
	Gap = 3, -- seconds between one player's throws (the design: one throw every 3 s)
	MaxOnFloor = 30, -- sticks on the club floor at once; one more and the oldest fades first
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
	NpcThrows = { min = 2, max = 4 }, -- a venue's dancers holding sticks who throw one on a peak drop
	NpcSpread = math.rad(25), -- radians either side of the line to the floor's centre an NPC's throw may stray
	NpcLift = 0.35, -- an NPC's aim rises this much per stud ahead (a camera look vector does the same for a player)
	WarnGap = 30, -- seconds between two warnings for the same reason
})
