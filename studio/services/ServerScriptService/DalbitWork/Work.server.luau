--!strict
-- The WORK server (phase 6c2; docs/detail-notes/6c/6c2-plan.md; 6c-design.md decisions 1-15): player shifts. Thin wiring over the
-- modules beside it: the config (ReplicatedStorage.DalbitWork.WorkConfig, built here once from Kit and Plan), the state
-- (WorkState), the remotes (WorkRemotes), the time clocks (WorkClocks), clocking in and out (WorkShifts), the uniforms
-- (Uniform), the jobs (Jobs), the DJ's decks (Decks), the host desk's hooks (WorkHost), each player's State (WorkView) and the
-- requests (WorkRequests). The rules are ReplicatedStorage.DalbitWork's WorkRules, JobRules, DeckRules and WorkArgs.
--
-- Every WorkConfig.Tick: each shift's move and the idle clock-out, the uniforms, the jobs and decks stepped, and each
-- player's State sent when its JSON changed. Shift times are the server clock (workspace:GetServerTimeNow()), the queue's
-- Life's (os.clock()). Destroying this script clocks every player out and removes what it made.
-- The profile's seam: the BindableEvent ServerStorage.<Client.Folder>.<Client.Event> carries (player,
-- WorkNames.ShiftEvent.ClockIn, role), (player, Job, stat or nil) and (player, ClockOut, WorkNames.ClockOutWhy or nil).
-- Hooks found by a nil-safe watch, none needed: the host desk (WorkHost), the food's Tables and Setting (the jobs' tables)
-- and the music's Playlists and the club's player deck (DeckClub: ECLIPSE's seat chip) (the decks). The decks' hooks for
-- another system (the DJ line's mixer) are DeckHooks', both ways: Work attaches the decks and the shift seam (DeckSeats), and
-- the hall claim turns the line chip to JOIN DJ LINE and its deck over to the mixer. TablesideHooks gets the shift question of the food side (a player holds a
-- shift seat) and the NPC side's grill question (a player on shift holds a chip with the Grill verb).
-- Script (RunContext Legacy) at ServerScriptService.DalbitWork.Work. Mirror of
-- studio/services/ServerScriptService/DalbitWork/Work.server.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local MusicState = require(ReplicatedStorage.DalbitSound.MusicState)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)
local FrontRules = require(ReplicatedStorage.DalbitWork.FrontRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)
local DeckClub = require("./DeckClub")
local DeckHooks = require("./DeckHooks")
local DeckSeats = require("./DeckSeats")
local Decks = require("./Decks")
local FrontJobs = require("./FrontJobs")
local JobStations = require("./JobStations")
local Jobs = require("./Jobs")
local TablesideHooks = require("./TablesideHooks")
local Uniform = require("./Uniform")
local WorkAccess = require("./WorkAccess")
local WorkClocks = require("./WorkClocks")
local WorkGear = require("./WorkGear")
local WorkHost = require("./WorkHost")
local WorkPaths = require("./WorkPaths")
local WorkRemotes = require("./WorkRemotes")
local WorkRequests = require("./WorkRequests")
local WorkShifts = require("./WorkShifts")
local WorkState = require("./WorkState")
local WorkTeam = require("./WorkTeam")
local WorkView = require("./WorkView")
local WorkWatch = require("./WorkWatch")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type CatalogueT = typeof(require(ServerStorage.DalbitBuild.Catalogue))
type StaffBusT = typeof(require(ServerScriptService.DalbitNpcs.StaffBus))
type FoodBusT = typeof(require(ServerScriptService.DalbitNpcs.FoodBus))
type ServiceT = typeof(require(ServerScriptService.DalbitNpcs.Service))
type KitchenT = typeof(require(ServerScriptService.DalbitNpcs.Kitchen))
type TableJobsT = typeof(require(ServerScriptService.DalbitNpcs.TableJobs))
type GarmentsT = typeof(require(ServerScriptService.DalbitNpcs.Garments))
type HouseLookDataT = typeof(require(ServerScriptService.DalbitNpcs.HouseLookData))
type MenuDataT = typeof(require(ReplicatedStorage.DalbitFood.MenuData))
type SpotsT = typeof(require(ReplicatedStorage.DalbitFood.Spots))
type ProfilePartsT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileParts))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))

local say = SayOnce.new(warn)
local scope = Scope.new()

local build = ServerStorage:WaitForChild(PlaceNames.Build)
local Kit = require(build:WaitForChild(PlaceNames.Kit)) :: KitT
local Plan = require(build:WaitForChild(PlaceNames.Plan)) :: PlanT
local Catalogue = require(build:WaitForChild(PlaceNames.Catalogue)) :: CatalogueT
local npcs = ServerScriptService:WaitForChild(WorkPaths.Npcs)
local StaffBus = require(npcs:WaitForChild(WorkPaths.Npc.StaffBus)) :: StaffBusT
local FoodBus = require(npcs:WaitForChild(WorkPaths.Npc.FoodBus)) :: FoodBusT
local MenuData = require(ReplicatedStorage:WaitForChild(WorkPaths.Food):WaitForChild(WorkPaths.MenuData)) :: MenuDataT
local Spots = require(ReplicatedStorage:WaitForChild(WorkPaths.Food):WaitForChild(WorkPaths.Spots)) :: SpotsT
local ProfileParts =
	require(ReplicatedStorage:WaitForChild(WorkPaths.Profile):WaitForChild(WorkPaths.ProfileParts)) :: ProfilePartsT

local ProfileApi =
	require(ServerScriptService:WaitForChild(WorkPaths.ProfileServer):WaitForChild(WorkPaths.ProfileApi)) :: ProfileApiT

local W = WorkConfig.build(Kit :: WorkConfig.KitView, Plan)
local chips, leftOut = WorkRules.chips(W, Kit.Npc.Staff)
for _, id in leftOut do
	warn("DalbitWork: chip " .. id .. " has no roster entry in Kit.Npc.Staff, so it is left out")
end
local state = WorkState.new(W, chips)
local remotes = WorkRemotes.make(W, chips, scope)
-- the role kits' work Tools (WorkGear): given at each clock-in, taken back at every clock-out and on leaving
local gear = WorkGear.start({
	Kit = Kit,
	Catalogue = Catalogue,
	W = W,
	chipOf = function(player: Player): string?
		local shift = state.book.shifts[player]
		return if shift ~= nil then shift.chip else nil
	end,
	shift = remotes.shift,
	profile = ProfileApi,
	staffBus = StaffBus,
	say = say,
})

-- a job finished: its stat and MOON through the profile's seam, the idle clock restarted
local function done(player: Player, verb: string)
	local shift = state.book.shifts[player]
	if shift ~= nil then
		WorkRules.jobDone(shift, workspace:GetServerTimeNow())
		remotes.shift:Fire(player, WorkNames.ShiftEvent.Job, WorkRules.stat(W, verb))
	end
end

local view: WorkView.View? = nil
local function push(player: Player)
	if view ~= nil then
		view.push(player)
	end
end

-- the hooks: the food's Tables and Setting, found when they appear
local hooks: JobStations.Hooks = { tables = nil, setting = nil }
WorkWatch.at(scope, W.Hooks.Tables, function(m)
	hooks.tables = WorkWatch.module(m, { "partOf", "anchorOf", "all" }, say)
end)
WorkWatch.at(scope, W.Hooks.Setting, function(m)
	hooks.setting = WorkWatch.module(m, { "numberOf" }, say)
end)

local menu: { [string]: string } = {}
for _, item in MenuData.items do
	menu[item.key] = item.class
end

-- the front roles' jobs (FrontJobs): the club's seam, the staff speech and the NPC body found when they appear, the music's
-- sync for the DJ's DROP
local menuItems: { FrontRules.Item } = {}
for _, item in MenuData.items do
	table.insert(menuItems, { key = item.key, class = item.class, places = item.places })
end
local front = FrontJobs.new({
	Kit = Kit,
	Plan = Plan,
	W = W,
	say = say,
	scope = scope,
	roster = Kit.Npc.Staff,
	items = menuItems,
	held = function()
		local held: { [string]: boolean } = {}
		for _, s in state.book.shifts do
			held[s.name] = true
		end
		return held
	end,
	done = done,
	music = function(zone: string): (string?, number?)
		local source = MusicState.find(zone)
		local music = if source ~= nil then MusicState.read(source) else nil
		return if music ~= nil then music.key else nil, if music ~= nil then music.start else nil
	end,
	handed = DeckHooks.hallClaimed,
})
WorkWatch.at(scope, W.Hooks.ClubFront, function(m)
	local club = WorkWatch.module(m, {}, say)
	if club ~= nil then
		front.attach(club)
	end
end)
WorkWatch.at(scope, W.Hooks.StaffSpeech, function(m)
	front.hooks.speech = WorkWatch.module(m, { "say" }, say)
end)
WorkWatch.at(scope, W.Hooks.NpcBody, function(m)
	front.hooks.body = WorkWatch.module(m, { "loadTrack" }, say)
end)
-- the seams of the other owners' modules the security and the VIP host reach: the visits' fans, the host desk's VIP requests,
-- the champagne tower's runner and the seat claims
WorkWatch.at(scope, W.Hooks.Celeb, function(m)
	front.hooks.celeb = WorkWatch.module(m, { "fans", "holdBack" }, say)
end)
WorkWatch.at(scope, W.Hooks.HostDesk, function(m)
	front.hooks.desk = WorkWatch.module(m, { "vipBound", "seatVip" }, say)
end)
WorkWatch.at(scope, W.Hooks.Tower, function(m)
	front.hooks.tower = WorkWatch.module(m, { "attached" }, say)
end)
WorkWatch.at(scope, W.Hooks.Claims, function(m)
	front.hooks.claims = WorkWatch.module(m, { "owner" }, say)
end)
WorkWatch.at(scope, "ReplicatedStorage." .. SoundNames.Inst.SoundSync, front.bindSync)

-- the TEAM bonus: each finish of an order's job noted (Jobs), each tray delivered settled (FoodBus.Delivered)
local team = WorkTeam.new({
	api = ProfileApi,
	cfg = Kit.Profile.Team,
	kitchenKey = Kit.Food.Models.GiftCard.KitchenKey,
	server = if game.JobId ~= "" then game.JobId else tostring(os.time()),
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
	say = say,
})
scope:add(FoodBus.Delivered.Event:Connect(team.delivered))
scope:add(Players.PlayerRemoving:Connect(function(player: Player)
	team.left(player.UserId)
end))

local TableJobs = require(npcs:WaitForChild(WorkPaths.Npc.TableJobs)) :: TableJobsT
local jobs = Jobs.new({
	Kit = Kit,
	Plan = Plan,
	W = W,
	hooks = hooks,
	say = say,
	kitchen = function()
		return FoodBus.kitchen
	end,
	StaffBus = StaffBus,
	Service = require(npcs:WaitForChild(WorkPaths.Npc.Service)) :: ServiceT,
	KitchenModule = require(npcs:WaitForChild(WorkPaths.Npc.Kitchen)) :: KitchenT,
	-- a GrillFor's party: the food side posts it at the table's Grill spot (FoodTableside, FoodGrillFor)
	tableParty = function(kind: string, key: string): string
		return TableJobs.party(kind, key, Spots.KIND.Grill)
	end,
	menu = menu,
	held = function()
		local held: { [string]: boolean } = {}
		for _, s in state.book.shifts do
			held[s.name] = true
		end
		return held
	end,
	done = done,
	front = front,
	team = team,
	heldTool = WorkGear.held,
})
-- the shared props (WorkProps, the props task's module beside this script): started with the jobs they read once found
WorkWatch.at(scope, "ServerScriptService.DalbitWork.WorkProps", function(m)
	local props = WorkWatch.module(m, { "start" }, say)
	if props ~= nil then
		props.start({ Kit = Kit, Plan = Plan, W = W, jobs = jobs, say = say, scope = scope })
	end
end)
-- clocking a player out is WorkShifts' (made below, once the decks it takes exist)
local clockOut: ((player: Player, line: string?) -> ())? = nil
local decks = Decks.new({
	W = W,
	Kit = Kit,
	done = done,
	push = push,
	say = say,
	scope = scope,
	club = DeckClub.new({ W = W, scope = scope, say = say }),
	closed = state.book.closed,
	out = function(player: Player, line: string?)
		if clockOut ~= nil then
			clockOut(player, line)
		end
	end,
	played = DeckHooks.played,
	padFired = DeckHooks.padFired,
	stopped = DeckHooks.stopped,
	handed = DeckHooks.hallClaimed,
})
scope:add(DeckHooks.attach(decks))
-- the food side asks whether a player holds a shift seat (a staff player at a table has no meal)
scope:add(TablesideHooks.attachOnShift(function(player: Player): boolean
	return state.book.shifts[player] ~= nil
end))
-- the NPC side asks whether a player on shift may grill for guests (it leaves a young GrillFor to them while one is)
scope:add(TablesideHooks.attachGrillStaff(function(): boolean
	for _, shift in state.book.shifts do
		local chip = state.chipById[shift.chip]
		if chip ~= nil and table.find(chip.jobs, WorkNames.Verb.Grill) ~= nil then
			return true
		end
	end
	return false
end))
local host = WorkHost.new({ W = W, state = state, numberOf = jobs.numberOf, push = push, say = say, scope = scope })
local uniform = Uniform.new({
	W = W,
	Kit = Kit,
	Catalogue = Catalogue,
	Garments = require(npcs:WaitForChild(WorkPaths.Npc.Garments)) :: GarmentsT,
	HouseLookData = require(npcs:WaitForChild(WorkPaths.Npc.HouseLookData)) :: HouseLookDataT,
	ProfileParts = ProfileParts,
	say = say,
})
local access = WorkAccess.new({ api = ProfileApi, kit = Kit :: WorkAccess.Kit, say = say })
local views = WorkView.new({
	state = state,
	jobs = jobs,
	decks = decks,
	host = host,
	access = access,
	event = remotes.state,
	say = say,
})
view = views
local shifts = WorkShifts.new({
	state = state,
	roster = Kit.Npc.Staff,
	staffBus = StaffBus,
	jobs = jobs,
	decks = decks,
	uniform = uniform,
	host = host,
	access = access,
	view = views,
	event = remotes.shift,
	say = say,
	line = DeckHooks.line,
	handed = DeckHooks.hallClaimed,
})
clockOut = shifts.clockOut
-- the DJ line's shift seam (DeckSeats): seat, unseat, a JOB, on a DJ shift, the role lock
scope:add(DeckHooks.attachWork(DeckSeats.new({
	book = state.book,
	chipById = state.chipById,
	seat = shifts.seat,
	clockOut = shifts.clockOut,
	renew = shifts.renew,
	mayRole = access.mayRole,
	done = done,
	say = say,
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
})))
WorkRequests.new({
	state = state,
	request = remotes.request,
	shifts = shifts,
	jobs = jobs,
	decks = decks,
	host = host,
	view = views,
	done = done,
	say = say,
	scope = scope,
})
WorkClocks.build({
	W = W,
	Kit = Kit,
	Plan = Plan,
	scope = scope,
	onPress = function(player: Player)
		WorkState.seatOf(state, player).open = true
		push(player)
	end,
})

-- one step of the shift pass in pcall, so a throw never ends the loop: warned once per distinct error, by name
local function guarded(name: string, fn: (...any) -> (), ...: any)
	local ok: boolean, err: unknown = pcall(fn, ...)
	if not ok then
		local text = tostring(err)
		say(name .. ":" .. text, "DalbitWork: the " .. name .. " step: " .. text)
	end
end

-- the line chip reads Line while the DJ line holds the hall (DeckHooks.claimHall)
local function lineHeld()
	WorkRules.lineHeld(state.book, state.chips, DeckHooks.hallClaimed())
end

-- the shift pass: idle clock-outs, the uniforms, the jobs' holds and cover, the decks, the line chip, each State
task.spawn(function()
	while state.alive do
		guarded("shifts", shifts.pass)
		guarded("line", lineHeld)
		guarded("jobs", jobs.step, os.clock())
		guarded("decks", decks.step)
		guarded("views", views.pushAll)
		task.wait(W.Tick)
	end
end)

script.Destroying:Connect(function()
	state.alive = false
	front.destroy()
	shifts.destroy()
	gear.destroy()
	host.release()
	uniform.destroy()
	decks.destroy()
	scope:clean()
end)
