--!strict
-- The street's shared state for one run of the Streets script (phase 5o; brief 15 §1): the script owns the record
-- StreetState.new returns, and its siblings (StreetWalk, StreetKeepers, StreetGuestWalk) read and write it through the
-- fields below. Making it sets the street up, in this order: the old Workspace.<Kit.Streets.Folder> is destroyed and a
-- new one made; the house's body and walk values (Kit.Npc) at the plan's walking pace; the routes (StreetRoute.build)
-- and their walkers, spread evenly round each route, WALK.per_route a route; the hall's way out (StreetRoute.exit) and
-- the release point where the street floor's lift hall stands off the site (StreetRoute.hallRelease); the shopkeepers
-- (DistrictPlan.KEEPERS in StreetLooks.SHOPKEEPERS' looks); the walkers' looks; the night's clubbers; the sky's clock;
-- the rain (StreetUmbrellas) and the street life's posts (StreetPerformers), appended to the keepers.
--
-- Looks are the street pool (StreetLooks): the k-th walker wears the k-th look, round again past the pool, none of them
-- the house's. A few walkers (Kit.ClubLife.ClubberStreetShare of them, by index) are the night's experienced
-- clubbers: they wear ClubberLookData's looks and take bodies only between dusk and dawn (SkyClock's night on SkySync).
--
--   StreetState.new() -> State   -- the street set up, alive
--   StreetState.walkOpts(manners, quiet?) -- a street walk's NpcWalk.walkTo opts (below)
-- A State's fields:
--   alive        -- true until the script is destroyed; the one field rebound, so every reader reads st.alive at call time
--   plan         -- the slice of DistrictPlan the street reads (District)
--   folder       -- Workspace.<Kit.Streets.Folder>, where every body stands
--   cfg          -- Kit.Npc's values at the plan's walking pace, with FloorExclude the folder and WalkFail Kit.Npc's
--                -- WalkFailSite
--   routes, walkers -- the routes and the pedestrians on them (Walker)
--   guests       -- the house's leaving guests on the street: walker records with a body from the start
--   keepers      -- the shopkeepers and the street life's posts (Keeper)
--   exitDoor, exitRoute -- the hall's way out (plan point) and the route nearest it
--   release, releaseAt -- the leaving guests' release point (StreetRoute's Release, and its world point), or nil
--   umbrellas, performers -- the rain's and the street life's objects
--   worldOf(p)   -- a plan { x, y, z } as a world point
--   pointOf(wk)  -- a walker's world point on its route
--   nightLeft()  -- the seconds left of the sky's night now (SkyClock.read's untilDawn); nil by day or with no sky
--                -- running (warned once when SkySync is there but holds no clock)
-- State: the record and every table in it are the Streets script's, made fresh each run; the sky's clock and its
-- warnings are private to nightLeft.
-- ModuleScript at ServerScriptService.DalbitStreets.StreetState. Mirror of studio/streets/StreetState.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local StreetSignal = require("./StreetSignal")
local StreetRoute = require("./StreetRoute")
local StreetLooks = require("./StreetLooks")
local StreetGuests = require("./StreetGuests")
local StreetRain = require("./StreetRain")
local StreetLifeConfig = require("./StreetLifeConfig")
local StreetUmbrellas = require("./StreetUmbrellas")
local StreetPerformers = require("./StreetPerformers")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths (DistrictPlan is
-- read through the slice below)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type ClubbersApi = typeof(require(ServerScriptService.DalbitNpcs.Clubbers))
type ClubberLookDataApi = typeof(require(ServerScriptService.DalbitClub.ClubberLookData))
type ClubLooksApi = typeof(require(ServerScriptService.DalbitClub.ClubLooks))
type SkyNamesApi = typeof(require(ReplicatedStorage.DalbitSky.SkyNames))
type SkyClockApi = typeof(require(ReplicatedStorage.DalbitSky.SkyClock))
local DalbitBuild = ServerStorage:WaitForChild(N.Module.Build)
local Kit = require(DalbitBuild:WaitForChild(N.Module.Kit)) :: KitApi
local BuildingFrame = require(DalbitBuild:WaitForChild(N.Module.BuildingFrame)) :: BuildingFrameApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local Clubbers = require(DalbitNpcs:WaitForChild(N.Module.Clubbers)) :: ClubbersApi

export type Look = StreetLooks.Look
export type Lane = StreetRoute.Lane
export type Npc = StreetGuests.Guest
-- a shop's keeper in DistrictPlan.KEEPERS: its spot, the point it faces (plan x, y) and its floor height
export type KeeperSpot = { at: { number }, faces: { number }, z: number }
-- the slice of DistrictPlan the street reads beside StreetRoute's
export type District = StreetRoute.Plan & {
	SIGNALS: StreetSignal.Signals,
	WALK: { speed: number, per_route: number },
	KEEPERS: { [string]: KeeperSpot },
	GROUND: { D: { bollard: { r: number } } },
}
-- a pedestrian or a handed-over guest: its walker (StreetRoute's), its look and body, and its stream state
export type Walker = {
	name: string,
	w: StreetRoute.Walker,
	gen: number,
	look: Look?,
	build: ((Look) -> Model)?, -- a clubber's (ClubLooks.build), else StreetLooks.build
	night: boolean?, -- a night clubber: a body only at night
	npc: Npc?,
	spawning: boolean?,
	failed: boolean?,
	wanted: boolean?,
	lane: Lane?,
	carries: boolean?, -- a pedestrian's umbrella in rain (StreetRain.carries); nil for a handed-over guest
	out: { Vector3 }?, -- a handed-over guest's step out of its lift car (StreetGuests.stepOut), until walked
	-- a low sky car's order to step aside (StreetDodge): the point to stand at, set every Tick by StreetDodgePass while
	-- a car threatens the body and nil once none does; StreetWalk obeys it
	dodge: Vector3?,
	-- the end of the piece the body is walking (StreetWalk sets it for each piece's walk, nil between), and the
	-- waypoint round a still sky car on its way there (StreetDodge.around, set every Tick by StreetDodgePass, nil when
	-- none); StreetWalk walks through the waypoint
	heading: Vector3?,
	around: Vector3?,
}
-- a shopkeeper (or a street-life post, with its own work and the rule for when it may gain a body): its look, spot and
-- facing point (plan { x, y, z }) and its stream state
export type Keeper = {
	name: string,
	look: Look,
	at: { number },
	faces: { number },
	gen: number,
	npc: Npc?,
	spawning: boolean?,
	failed: boolean?,
	wanted: boolean?,
	work: ((Npc, () -> boolean) -> ())?,
	shown: (() -> boolean)?,
}
-- a lane's holder at a crossing: the walker, its body's generation and the lane it took
export type Holder = { wk: Walker, gen: number, lane: Lane }
-- a street walk's NpcWalk.walkTo opts (StreetState.walkOpts)
export type WalkOpts = { legacy: boolean?, manners: boolean?, quiet: boolean? }
export type State = {
	alive: boolean,
	plan: District,
	folder: Folder,
	cfg: { [string]: any },
	routes: { StreetRoute.Route },
	walkers: { Walker },
	guests: { Walker },
	keepers: { Keeper },
	exitDoor: { number },
	exitRoute: number,
	release: StreetRoute.Release?,
	releaseAt: Vector3?,
	umbrellas: StreetUmbrellas.Umbrellas,
	performers: StreetPerformers.Performers,
	worldOf: ({ number }) -> Vector3,
	pointOf: (Walker) -> Vector3,
	nightLeft: () -> number?,
}

local DistrictPlan =
	require(ServerStorage:WaitForChild(N.Module.Context):WaitForChild(N.Module.DistrictPlan)) :: District

local S = Kit.Streets
local SPEED = DistrictPlan.WALK.speed

local StreetState = {}

-- a street walk's NpcWalk.walkTo opts: with manners or without (manners), or as before brief 24 (legacy) while the
-- A/B knob Kit.Streets.MannersOff is true on the NPCs' stats folder (ServerStorage.<Kit.Npc.StatsFolder>, Life's),
-- read at each walk; quiet (walkTo's opts.quiet) for a caller that tries again and warns the failure line once itself
function StreetState.walkOpts(manners: boolean, quiet: boolean?): WalkOpts
	local stats = ServerStorage:FindFirstChild(Kit.Npc.StatsFolder)
	if stats ~= nil and stats:GetAttribute(S.MannersOff) == true then
		return { legacy = true, quiet = quiet }
	end
	return { manners = manners, quiet = quiet }
end

local function worldOf(p: { number }): Vector3
	local x, y, z = StreetRoute.world(DistrictPlan, p)
	return Vector3.new(x, y, z)
end

-- the shopkeepers: one for each of DistrictPlan.KEEPERS with a look in StreetLooks.SHOPKEEPERS (warned for one without)
local function shopkeepers(): { Keeper }
	local keepers: { Keeper } = {}
	for kind, k in DistrictPlan.KEEPERS do
		local look = StreetLooks.SHOPKEEPERS[kind]
		if look ~= nil then
			table.insert(keepers, {
				name = look.name,
				look = look,
				at = { k.at[1], k.at[2], k.z },
				faces = { k.faces[1], k.faces[2], k.z },
				gen = 0,
			})
		else
			warn("Streets: no shopkeeper look for " .. kind)
		end
	end
	return keepers
end

-- the k-th walker wears the k-th look, round again past the pool: walkers are listed route by route, so every look is
-- worn once before any twice and a look worn again is on a later route, never twice on one (while a route has no more
-- walkers than there are looks, which is warned)
local function dress(walkers: { Walker })
	local looks = StreetLooks.PEDESTRIANS
	if #looks < DistrictPlan.WALK.per_route then
		warn(
			string.format(
				"Streets: %d looks for %d walkers a route; a route has twins",
				#looks,
				DistrictPlan.WALK.per_route
			)
		)
	end
	for k, wk in walkers do
		wk.look = looks[(k - 1) % #looks + 1]
		wk.carries = StreetRain.carries(k, StreetLifeConfig.Rain.Share)
	end
end

-- the night's clubbers (brief 18 item 25): the walkers Clubbers.isClubber picks at Kit.ClubLife.ClubberStreetShare
-- (an even spread over the routes) wear ClubberLookData's looks (ServerScriptService.DalbitClub, built by
-- ClubLooks.build), round again past the pool, and take bodies only at night (the sky's night: SkyClock's on the shared
-- clock, ReplicatedStorage.SkySync); none where the looks are absent
local function nightClubbers(walkers: { Walker })
	local clubberLooks: { Look }, clubberBuild: ((Look) -> Model)? = {}, nil
	local club = ServerScriptService:FindFirstChild(N.Module.Club)
	local clubberData = if club ~= nil then club:FindFirstChild(N.Module.ClubberLookData) else nil
	local clubLooks = if club ~= nil then club:FindFirstChild(N.Module.ClubLooks) else nil
	if
		clubberData ~= nil
		and clubLooks ~= nil
		and clubberData:IsA(N.Class.ModuleScript)
		and clubLooks:IsA(N.Class.ModuleScript)
	then
		local ok, data = pcall(require, clubberData)
		local okBuild, built = pcall(require, clubLooks)
		if ok and okBuild then
			for k, look in (data :: ClubberLookDataApi).LOOKS do
				clubberLooks[k] = StreetLooks.wear(look)
			end
			clubberBuild = (built :: ClubLooksApi).build
		else
			warn(
				"Streets: no night clubbers, the club's looks failed to load: " .. tostring(if ok then built else data)
			)
		end
	end
	if #clubberLooks > 0 then
		local n = 0
		for k, wk in walkers do
			if Clubbers.isClubber(k, Kit.ClubLife.ClubberStreetShare) then
				n += 1
				wk.night, wk.look, wk.build = true, clubberLooks[(n - 1) % #clubberLooks + 1], clubberBuild
			end
		end
	end
end

-- the sky's night for one run: nightLeft over the sky's clock (ReplicatedStorage.DalbitSky.SkyClock, with the sky's
-- names from its SkyNames), found on first use; nil where it is absent, and then it is never night
local function skyNight(): () -> number?
	type Sky = { names: SkyNamesApi, clock: SkyClockApi }
	local sky: Sky?, skyLooked = nil, false
	local function skyClock(): Sky?
		if skyLooked then
			return sky
		end
		local skyFolder = ReplicatedStorage:FindFirstChild(N.Module.Sky)
		local namesModule = if skyFolder ~= nil then skyFolder:FindFirstChild(N.Module.SkyNames) else nil
		if skyFolder == nil or namesModule == nil or not namesModule:IsA(N.Class.ModuleScript) then
			return nil
		end
		local okNames, names = pcall(require, namesModule)
		if not okNames then
			skyLooked = true
			warn("Streets: the sky's names failed to load, so it is never night: " .. tostring(names))
			return nil
		end
		local clockModule = skyFolder:FindFirstChild((names :: SkyNamesApi).Module.SkyClock)
		if clockModule == nil or not clockModule:IsA(N.Class.ModuleScript) then
			return nil
		end
		skyLooked = true
		local okClock, clock = pcall(require, clockModule)
		if okClock then
			sky = { names = names :: SkyNamesApi, clock = clock :: SkyClockApi }
		else
			warn("Streets: the sky's clock failed to load, so it is never night: " .. tostring(clock))
		end
		return sky
	end
	-- the seconds left of the sky's night now (SkyClock.read's untilDawn); nil by day or with no sky running (warned once
	-- when SkySync is there but holds no clock, SkyClock.read's nil)
	local unreadWarned = false
	local function nightLeft(): number?
		local s = skyClock()
		local sync = if s ~= nil then ReplicatedStorage:FindFirstChild(s.names.Inst.SkySync) else nil
		if s == nil or sync == nil then
			return nil
		end
		local clock = s.clock.read(sync:GetAttributes(), Kit.Atmosphere, workspace:GetServerTimeNow())
		if clock == nil then
			if not unreadWarned then
				unreadWarned = true
				warn("Streets: SkySync holds no clock yet (SkyClock.read is nil), so it is not night until it does")
			end
			return nil
		end
		return clock.untilDawn
	end
	return nightLeft
end

function StreetState.new(): State
	local old = workspace:FindFirstChild(S.Folder)
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = S.Folder
	folder.Parent = workspace

	-- the house's body and walk values, at the plan's walking pace (its crossings are timed at it)
	local cfg: { [string]: any } = table.clone(Kit.Npc)
	cfg.WalkSpeed = SPEED
	cfg.FloorExclude = { folder }
	cfg.WalkFail = Kit.Npc.WalkFailSite -- the streets are on the site: a walk-failure line's points in the site's plan terms

	local routes = StreetRoute.build(DistrictPlan, S)
	local walkers: { Walker } = {}
	for i, r in routes do
		for _, w in StreetRoute.spread(r, DistrictPlan.WALK.per_route, i) do
			table.insert(walkers, { name = N.Prefix.Pedestrian .. #walkers + 1, w = w, gen = 0 })
		end
	end
	local exitDoor, exitRoute = StreetRoute.exit(DistrictPlan, S)
	-- the leaving guests' release point when the street floor's lift hall stands off the site (its world point), else nil
	local release =
		StreetRoute.hallRelease(Kit.Lifts.Floors[Kit.Lifts.STREET], Kit.FRAME.Site, Kit.Frames, S.HallRelease)
	local releaseAt = if release ~= nil
		then BuildingFrame.toWorld(release.frame, release.x, release.y, release.z)
		else nil
	local keepers = shopkeepers()
	local guests: { Walker } = {} -- the house's leaving guests on the street: walker records with a body from the start
	dress(walkers)
	nightClubbers(walkers)
	local nightLeft = skyNight()

	local umbrellas = StreetUmbrellas.new()
	local performers = StreetPerformers.new({ worldOf = worldOf, nightLeft = nightLeft })
	for _, post in performers.posts do
		table.insert(keepers, {
			name = post.name,
			look = post.look,
			at = post.at,
			faces = post.faces,
			gen = 0,
			work = post.work,
			shown = post.shown,
		})
	end

	local function pointOf(wk: Walker): Vector3
		return worldOf(StreetRoute.at(routes[wk.w.route], wk.w))
	end

	return {
		alive = true,
		plan = DistrictPlan,
		folder = folder,
		cfg = cfg,
		routes = routes,
		walkers = walkers,
		guests = guests,
		keepers = keepers,
		exitDoor = exitDoor,
		exitRoute = exitRoute,
		release = release,
		releaseAt = releaseAt,
		umbrellas = umbrellas,
		performers = performers,
		worldOf = worldOf,
		pointOf = pointOf,
		nightLeft = nightLeft,
	}
end

return table.freeze(StreetState)
