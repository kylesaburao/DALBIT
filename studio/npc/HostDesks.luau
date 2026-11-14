--!strict
-- The host desks (brief 29; brief 68 (a); README section 14 "HOUSE LIFE", "Host desk"; HostDesk's header): each desk's
-- point, the Attachment where players gather, and the DESK prompt on it. HostDesk is its runtime and its one writer;
-- values come from Kit.Party (Desks names the keys).
-- The desks: the main desk (key Desks.Main) is the reservation tablet, its point on the tablet (made again when a new
-- Building brings a new tablet), else over the desk's top at Plan.HOST_DESK's middle; every other desk is an Attachment
-- tagged Desks.Tag in the Workspace (a site) whose attribute Desks.KeyAttribute is a string key (the sky car's bay:
-- Desks.SkyCar), its point a sibling at the site's place, moved with it and gone with it. A site with no key, the main
-- desk's key, a tagged instance that is no Attachment, or a site whose key a site first by full name has is skipped,
-- warned once per site naming it (HostRules.deskSites). Each point is named DeskPoint and tagged DeskTag for the
-- clients (PartyHud's TABLE FOR N), with its DESK prompt (DeskPrompt).
--   HostDesks.refresh(onPress)          -- every desk's point made, moved or dropped as the desks stand; a press of a
--                                       -- desk's prompt within PromptDistance + PromptReach of its point runs
--                                       -- onPress(player)
--   HostDesks.list() -> { Desk }        -- each desk with a point: the main desk first, then the others by key
--   HostDesks.point(desk?) -> Attachment? -- a desk's point (nil: the main desk's), nil before it is made
--   HostDesks.known(key) -> boolean     -- whether key names a desk (HostRules.knownDesk: Kit's or one there now)
--   HostDesks.at(player) -> string?     -- the desk the player stands at: within DeskReach, flat, of its point, on its
--                                       -- floor (HostRules.deskAt; the nearest when two are), else nil
--   HostDesks.inReach(player) -> boolean -- the player is within PromptDistance + PromptReach of some desk's point (a
--                                       -- BOOK, taken at any desk)
-- Types: Desk { key, point }.
-- State: the desks' points and the sites they stand at, written by refresh alone.
-- ModuleScript at ServerScriptService.DalbitNpcs.HostDesks. Mirror of studio/npc/HostDesks.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local Plan = require(ServerStorage.DalbitBuild.Plan)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local PlaceNames = require(ServerStorage.DalbitBuild.PlaceNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local HostRules = require("./HostRules")
local LifeNames = require("./LifeNames")

local P = Kit.Party
local D = P.Desks

export type Desk = { key: string, point: Attachment }

local HostDesks = {}

local points: { [string]: Attachment } = {} -- desk key -> its point
local siteOf: { [string]: Attachment } = {} -- a site's desk key -> the site its point stands at
local say = SayOnce.new(warn)

-- why a site is skipped (HostRules.SiteSkip), said once per site and reason with the site's full name
local SKIP: { [string]: string } = table.freeze({
	[HostRules.SiteSkip.NotAttachment] = "HostDesks: the desk site %s is skipped: it is not an Attachment",
	[HostRules.SiteSkip.NoKey] = "HostDesks: the desk site %s is skipped: its key is not a string",
	[HostRules.SiteSkip.MainKey] = "HostDesks: the desk site %s is skipped: it has the main desk's key",
	[HostRules.SiteSkip.Twice] = "HostDesks: the desk site %s is skipped: %s, first by name, has its key",
})

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character ~= nil then character:FindFirstChild(LifeNames.Inst.HumanoidRootPart) :: BasePart? else nil
end

local function deskTablet(): BasePart?
	local dalbit = workspace:FindFirstChild(PlaceNames.Root)
	local building = if dalbit ~= nil then dalbit:FindFirstChild(PlaceNames.Building) else nil
	local chunk = if building ~= nil then building:FindFirstChild(P.DeskChunk, true) else nil
	local tablet = if chunk ~= nil then chunk:FindFirstChild(P.DeskTablet) else nil
	return if tablet ~= nil and tablet:IsA("BasePart") then tablet else nil
end

local function within(root: BasePart, at: Attachment): boolean
	return (root.Position - at.WorldPosition).Magnitude <= P.PromptDistance + P.PromptReach
end

function HostDesks.inReach(player: Player): boolean
	local root = rootOf(player)
	if root == nil then
		return false
	end
	for _, at in points do
		if within(root, at) then
			return true
		end
	end
	return false
end

local function deskPrompt(at: Attachment, onPress: (Player) -> ())
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = P.DeskPrompt
	prompt.ActionText = P.DeskAction
	prompt.HoldDuration = Kit.Seats.HoldDuration
	prompt.MaxActivationDistance = P.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	-- destroyed with the prompt, which goes with its point
	prompt.Triggered:Connect(function(player: Player)
		local root = rootOf(player)
		if root ~= nil and within(root, at) then
			onPress(player)
		end
	end)
	prompt.Parent = at
end

-- a new point for a desk, its last one destroyed: parented, then placed (a WorldPosition needs the parent), tagged,
-- with its prompt
local function newPoint(key: string, parent: Instance, place: (Attachment) -> (), onPress: (Player) -> ()): Attachment
	local old: Attachment? = points[key]
	if old ~= nil then
		old:Destroy()
	end
	local at = Instance.new("Attachment")
	at.Name = P.DeskPoint
	at.Parent = parent
	place(at)
	at:AddTag(P.DeskTag)
	deskPrompt(at, onPress)
	points[key] = at
	return at
end

-- the main desk's point: on the reservation tablet, else over the desk's top at Plan.HOST_DESK's middle
local function refreshMain(onPress: (Player) -> ())
	local tablet = deskTablet()
	local want: Instance = if tablet ~= nil then tablet else workspace.Terrain
	local point: Attachment? = points[D.Main]
	if point ~= nil and point.Parent == want then
		return
	end
	newPoint(D.Main, want, function(at: Attachment)
		if tablet == nil then
			local d = Plan.HOST_DESK
			at.WorldPosition =
				BuildingFrame.toWorld(Kit.Building, (d[1] + d[3]) / 2, (d[2] + d[4]) / 2, Plan.Z_MAIN + Plan.COUNTER_Z)
		end
	end, onPress)
end

-- the sites in the Workspace by key (HostRules.deskSites: the same one every pass); the rest skipped and warned
local function sitesNow(): { [string]: Attachment }
	local found: { Instance } = {}
	local sites: { HostRules.DeskSite } = {}
	for _, site in CollectionService:GetTagged(D.Tag) do
		if site:IsDescendantOf(workspace) then
			table.insert(found, site)
			table.insert(sites, {
				name = site:GetFullName(),
				attachment = site:IsA("Attachment"),
				key = site:GetAttribute(D.KeyAttribute),
			})
		end
	end
	local chosen, skipped = HostRules.deskSites(sites, P)
	for _, skip in skipped do
		local other = if skip.other ~= nil then skip.other else ""
		say(skip.reason .. skip.name .. other, string.format(SKIP[skip.reason], skip.name, other))
	end
	local out: { [string]: Attachment } = {}
	for key, i in chosen do
		local site = found[i]
		if site:IsA("Attachment") then
			out[key] = site
		end
	end
	return out
end

-- each site's point at the site's place, beside it; a site gone takes its point
local function refreshSites(onPress: (Player) -> ())
	local sites = sitesNow()
	for key, site in sites do
		local point: Attachment? = points[key]
		local was: Attachment? = siteOf[key]
		if point == nil or was ~= site or point.Parent ~= site.Parent then
			siteOf[key] = site
			newPoint(key, site.Parent :: Instance, function(at: Attachment)
				at.CFrame = site.CFrame
			end, onPress)
		elseif point.CFrame ~= site.CFrame then
			point.CFrame = site.CFrame
		end
	end
	for key, point in points do
		local site: Attachment? = sites[key]
		if key ~= D.Main and site == nil then
			point:Destroy()
			points[key], siteOf[key] = nil, nil
		end
	end
end

function HostDesks.refresh(onPress: (Player) -> ())
	refreshMain(onPress)
	refreshSites(onPress)
end

function HostDesks.list(): { Desk }
	local out: { Desk } = {}
	for key, point in points do
		if point.Parent ~= nil then
			table.insert(out, { key = key, point = point })
		end
	end
	table.sort(out, function(a: Desk, b: Desk): boolean
		if (a.key == D.Main) ~= (b.key == D.Main) then
			return a.key == D.Main
		end
		return a.key < b.key
	end)
	return out
end

function HostDesks.known(key: string): boolean
	return HostRules.knownDesk(key, P, points)
end

function HostDesks.point(desk: string?): Attachment?
	return points[HostRules.deskKey(desk, P)]
end

function HostDesks.at(player: Player): string?
	local root = rootOf(player)
	if root == nil then
		return nil
	end
	local spots: { HostRules.DeskSpot } = {}
	for _, desk in HostDesks.list() do
		local w = desk.point.WorldPosition
		table.insert(spots, { key = desk.key, x = w.X, y = w.Y, z = w.Z })
	end
	local p = root.Position
	return HostRules.deskAt(spots, p.X, p.Y, p.Z, P)
end

return HostDesks
