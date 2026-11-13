--!strict
-- A show venue's stage made (VenueStage's contract: the venue, its geometry, its crowd folder and its dancing): the venue
-- (ClubLifeVenue.new), its geometry from the entry's plan module in ServerStorage.DalbitContext (VenueRun.geometry, or
-- VenueGeometry.fromPlan when the entry names Gates), Workspace.<the venue's crowd name> made fresh, and its one
-- controller (VenueDance.start).
--
--   VenueStageSetup.stageOf(owner, entry, warner) -> Stage?: the venue's Stage, its config unpublished and no runner
--       started; nil (warned) when the venue or its geometry can't be made
-- No module state.
local ServerStorage = game:GetService("ServerStorage")

local ClubThrow = require("./ClubThrow")
local D = require("./ClubLifeDeps")
local Music = require("./ClubLifeMusic")
local N = require("./ClubLifeNames")
local Parts = require("./VenueStageParts")
local Spots = require("./ClubLifeSpots")
local Venue = require("./ClubLifeVenue")
local VenueDance = require("./VenueDance")
local VenueGeometry = require("./VenueGeometry")
local VenueRun = require("./VenueRun")
local VenueSignals = require("./VenueSignals")

local Kit = D.Kit
local C = Kit.ClubLife
local REASON = Parts.REASON

type Entry = Parts.Entry
type Stage = Parts.Stage
type Warner = Parts.Warner

local VenueStageSetup = {}

-- the venue's crowd geometry and its plan module's root; nil (warned) when absent
local function geometryOf(entry: Entry, warner: Warner): (VenueRun.Geometry?, unknown)
	local g = entry.Geometry
	if g == nil then
		warner(REASON.NoGeometryEntry, entry.Id)
		return nil, nil
	end
	local context = ServerStorage:FindFirstChild(N.Module.DalbitContext)
	local module = if context ~= nil then context:FindFirstChild(g.Plan) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		warner(REASON.NoPlan, g.Plan)
		return nil, nil
	end
	local ok, root = pcall(require, module :: ModuleScript)
	if not ok then
		warner(REASON.NoPlan, g.Plan .. ": " .. tostring(root))
		return nil, nil
	end
	local raw = VenueRun.find(root, g.Path)
	if g.Gates ~= nil then
		local adapted, whyPlan = VenueGeometry.fromPlan(raw, VenueRun.find(root, g.Gates))
		if adapted == nil then
			warner(REASON.NoGeometry, tostring(whyPlan))
			return nil, nil
		end
		raw = adapted
	end
	local base = if g.Base ~= nil then VenueRun.find(root, g.Base) else nil
	local geometry, why = VenueRun.geometry(raw, if type(base) == "number" then base else 0)
	if geometry == nil then
		warner(REASON.NoGeometry, tostring(why))
	end
	return geometry, root
end

-- the venue's stage, its crowd folder and its dancing made; nil (warned) when the venue or its geometry can't be made
function VenueStageSetup.stageOf(owner: Script, entry: Entry, warner: Warner): Stage?
	local venue, why = Venue.new({
		entry = entry,
		sound = Kit.Sound,
		defaultVenue = D.VenueNames.Default,
		defaultConfig = D.ClubNames.Inst.ClubLife,
		seatZone = {},
		claimKey = D.ClubSpots.claimKey,
		kinds = D.ClubSpots.KIND,
	})
	if venue == nil then
		warner(REASON.NoVenue, tostring(why))
		return nil
	end
	local geometry, plan = geometryOf(entry, warner)
	if geometry == nil then
		return nil
	end
	local old = workspace:FindFirstChild(venue.names.crowd)
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new(N.Class.Folder) :: Folder
	folder.Name = venue.names.crowd
	folder.Parent = workspace
	local cfg = table.clone(C)
	cfg.FloorExclude = { folder }
	cfg.CrowdFolders = { folder } -- the bodies a failed walk's line counts (NpcSense.bodies)
	cfg.WalkFail = Kit.Npc.WalkFailSite -- the stadium is on the site: its walk-failure line's points in Kit.world's terms
	local function alive(): boolean
		return owner.Parent ~= nil
	end
	local connections: { RBXScriptConnection } = {}
	return {
		venue = venue,
		entry = entry,
		geometry = geometry,
		config = nil,
		plan = plan,
		folder = folder,
		cfg = cfg,
		warn = warner,
		speech = { found = nil, failed = false },
		warned = {},
		hypeAction = if entry.Djs ~= nil then entry.Djs.HypeAction else nil,
		alive = alive,
		tick = VenueSignals.clock(alive, C.Tick),
		djs = nil,
		held = false,
		dance = VenueDance.start({
			D = D,
			Music = Music,
			Signals = VenueSignals,
			loadDances = Spots.loadDances,
			storage = ServerStorage,
			owner = owner,
			venue = venue,
			dalbit = workspace:WaitForChild(N.Inst.Dalbit),
			warn = warner,
			connections = connections,
			spots = Spots,
			faces = Parts.world(geometry.Floor.Centre),
			throwFrom = ClubThrow.throwFrom,
		}),
		connections = connections,
		stops = {},
	}
end

return table.freeze(VenueStageSetup)
