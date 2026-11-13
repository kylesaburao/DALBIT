--!strict
-- A walk's plan past the cfg's path agent (NpcWalk.walkTo's plan): which agent radii a walk plans at and which path it
-- keeps. Pure: the planning itself is the caller's (compute), so the offline tests drive it. NpcWalk re-exports the
-- names (its header lists them). It knows no place or Kit: values come from cfg (NpcWalk's cfg).
--
--   NpcPlan.Plan                     -- how a plan was found past the cfg's radius: Widened, Narrowed; each value is
--                                    -- also the count it adds to (WalkStats.stats: widened, narrowPlans)
--   NpcPlan.retryRadius(cfg)         -- the narrow agent's radius a walk plans again at when the cfg's finds no path:
--                                    -- cfg.AgentRadiusUmbra (Kit.Npc's, UMBRA's 3-wide aisles) when under
--                                    -- cfg.AgentRadius, else nil (a cfg already that narrow, or without it)
--   NpcPlan.plan(radius, widen, narrow, compute, isPocket) -- the plan (below): its points, path and how (a Plan
--                                    -- value, nil at radius), or nil when no plan finds a path
-- Mirror of studio/npc/NpcPlan.luau in the project folder. Tested offline by studio/npc/tests/npcplan.luau.

local NpcPlan = {}

local PLAN = table.freeze({ Widened = "widened", Narrowed = "narrowPlans" })
NpcPlan.Plan = PLAN

function NpcPlan.retryRadius(cfg: { [string]: any }): number?
	local r: number? = cfg.AgentRadiusUmbra
	if r ~= nil and r < cfg.AgentRadius then
		return r
	end
	return nil
end

-- compute(r) plans at agent radius r and gives the path's points and the path, or nil; isPocket(points) is whether
-- they pass a pocket narrower than a body. At radius (the cfg's) first: a path through a pocket is planned again at
-- widen (nil: not, a walk without manners) and that one kept when it finds a path (Widened), else the first; no path
-- is planned again at narrow (nil: not) and kept when that finds one (Narrowed)
function NpcPlan.plan<W, P>(
	radius: number,
	widen: number?,
	narrow: number?,
	compute: (number) -> ({ W }?, P?),
	isPocket: ({ W }) -> boolean
): ({ W }?, P?, string?)
	local points, path = compute(radius)
	if points ~= nil then
		if widen ~= nil and isPocket(points) then
			local wide, widePath = compute(widen)
			if wide ~= nil then
				return wide, widePath, PLAN.Widened
			end
		end
		return points, path, nil
	end
	if narrow ~= nil then
		local slim, slimPath = compute(narrow)
		if slim ~= nil then
			return slim, slimPath, PLAN.Narrowed
		end
	end
	return nil, nil, nil
end

return table.freeze(NpcPlan)
