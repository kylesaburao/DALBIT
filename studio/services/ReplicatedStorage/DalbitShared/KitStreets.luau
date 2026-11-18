--!strict
-- The ground pedestrians (phase 5o, b4's; studio/streets; brief 15 §1d): values only. Their routes, crossings, levels,
-- signal schedule, walking speed and count are DistrictPlan's (studio/context/district_plan.py), read as they are; their
-- bodies and walking use Kit.Npc's values (6a's NpcBody and NpcWalk).
-- Kit sets Kit.Streets to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitStreets)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitStreets (studio/build/KitStreets.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitStreets. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau in the project folder.

return function()
	-- Kit.Streets's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Streets = {
		Folder = "DalbitStreets", -- the Workspace folder of their bodies
		WalkPhase = "P", -- the signal phase they cross in: the plan's all-walk scramble (DistrictPlan's header)
		CrossLevel = "street", -- the level their crossings are on (a DistrictPlan.LEVELS key)
		Tick = 0.5, -- seconds between moves of the walkers without bodies, and between curb checks
		StreamTick = 1, -- seconds between the checks of which walkers have bodies
		StreamRadius = 1024, -- studs: the client's streaming radius. It mirrors Workspace.StreamingTargetRadius, which
		-- scripts can't read (MOONLIGHT's, read from Properties), and must change with it
		InMargin = 32, -- studs past StreamRadius where a walker gains its body: no client streams it there
		-- yet, so it appears as the district streams in
		OutMargin = 96, -- studs further where it loses its body: a player pacing at the edge does not churn
		-- bodies
		SegmentStep = 48, -- studs per path piece along a leg: short paths re-plan cheaply round the market stalls
		-- and deck columns between waypoints (b1's advice: path between them); a piece is
		-- walked straight only on a direct leg where no path is found (StreetRoute.direct)
		Reach = 2, -- a crossing's curb reached within this: about a body's width (every other piece's end
		-- is walked through, handed on within Kit.Npc.WaypointLookahead)
		SpawnProbe = 8, -- studs above a walker's plan point the floor raycast starts, to find the paving's top
		-- a shopkeeper at its counter: mostly standing (Idle: no action over the idle), now and then working on a tablet
		-- (the till, an order); a pick every gap seconds, as the house's door staff do (Kit.Npc.Work.Watch)
		KeeperWork = { anims = { "Tablet" }, weights = { Idle = 3, Tablet = 1 }, gap = { 6, 15 } },
		GuestMax = 12, -- the house's leaving guests on the street at once (StreetGuests): two or three parties;
		-- a party with no room is removed in its shut car, so a player waiting at the street
		-- lifts never gathers a crowd
		MannersOff = "MannersOff_street", -- the attribute on ServerStorage.<Kit.Npc.StatsFolder> that, true, has every
		-- street walk walk as before brief 24 (NpcWalk.walkTo's legacy), read at each piece: off
		-- unless a Play run sets it, for an A/B of the manners on the street
	}
	return Kit.Streets
end
