--!strict
-- The glowstick throw's server values (ClubThrow, ClubCrowdThrow; docs/detail-notes/b4-features-design.md item 6), each
-- with its reason: a player's gap and the crowd's draw. A thrown stick's flight and floor values are
-- ClubThrowFlight's (ReplicatedStorage.DalbitClub), which every client reads too. Pure data: the offline test
-- (studio/club/tests/clubthrow.luau) reads it.
-- ModuleScript at ServerScriptService.DalbitClub.ClubThrowConfig. Mirror of studio/club/ClubThrowConfig.luau in the
-- project folder.
return table.freeze({
	Gap = 3, -- seconds between one player's throws (the design: one throw every 3 s)
	NpcThrows = { min = 2, max = 4 }, -- a venue's dancers holding sticks who throw one on a peak drop
	NpcSpread = math.rad(25), -- radians either side of the line to the floor's centre an NPC's throw may stray
	NpcLift = 0.35, -- an NPC's aim rises this much per stud ahead (a camera look vector does the same for a player)
	WarnGap = 30, -- seconds between two warnings for the same reason
})
