--!strict
-- The house life's start (6b3-L, the Life split): the client values and folders, the modules' values, the books, the
-- Building to wait for, the crowd level and the club event, made in that order by LifeSetup.init (Life.server calls it
-- once, first). Everything it makes goes on LifeState; it keeps nothing itself.
--
--   LifeSetup.init()        -- in order: the old folders cleared (ReplicatedStorage.DalbitHouse, Workspace.DalbitHouse,
--                           -- ServerStorage.<Kit.Npc.StatsFolder>); ReplicatedStorage.DalbitHouse (a Configuration with
--                           -- one attribute per Kit.Npc.Client entry and the RemoteEvent HostLine, every staff chat
--                           -- bubble's), Workspace.DalbitHouse (the NPCs' folder) and the stats folder (NpcWalk.publish every StatsTick); S.cfg and
--                           -- S.narrowCfg; the service queue, the kitchen on it (FoodBus.kitchen), the staff book, the
--                           -- staff's speech book (StaffLines.newBook), the arrivals' books and the host's machine; then
--                           -- it waits for Workspace.Dalbit.Building. Then the crowd level:
--                           -- ReplicatedStorage.<Crowd.folder>.<Crowd.name>'s attribute, made with the default when
--                           -- missing (it outlives the house: only servers write it, the staff's verb and
--                           -- event mode too); its factor (Population.crowdScale, an unknown value as the default's) read
--                           -- now and on each change. Then the club event: ServerStorage.<Event.folder>'s attributes, made
--                           -- when missing (Event false), its dancers' count 0; S.eventOn read now and on each change
--   LifeSetup.tracing()     -- whether the waiting trace is on: Kit.Npc.Waiting.Trace true on the stats folder (a Play
--                           -- run's switch, off unless set)
-- Kit values: Kit.Npc (Client, StatsFolder, StatsTick, Waiting.Trace, AgentRadiusUmbra, Crowd, Event), Kit.Food.Kitchen.
-- Mirror of studio/npc/LifeSetup.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any

local Kit, Service, Population, Staff, NpcWalk, Kitchen, FoodBus, StaffBus, StaffLines =
	D.Kit, D.Service, D.Population, D.Staff, D.NpcWalk, D.Kitchen, D.FoodBus, D.StaffBus, D.StaffLines
local C = Kit.Npc

local LifeSetup = {}

local function cleanOld(parent: any, name: string)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

-- the client values, the NPCs' folder and the walking counts
local function folders()
	cleanOld(ReplicatedStorage, N.Inst.DalbitHouse)
	cleanOld(workspace, N.Inst.DalbitHouse)
	cleanOld(ServerStorage, C.StatsFolder)

	S.config = Instance.new("Configuration")
	S.config.Name = N.Inst.DalbitHouse
	for name, value in C.Client do
		S.config:SetAttribute(name, value)
	end
	S.hostLine = Instance.new("RemoteEvent")
	S.hostLine.Name = N.Inst.HostLine
	S.hostLine.Parent = S.config
	S.config.Parent = ReplicatedStorage

	S.house = Instance.new("Folder")
	S.house.Name = N.Inst.DalbitHouse
	S.house.Parent = workspace

	-- every NPC's walking counts (NpcWalk.stats: the house's, ClubLife's and the pedestrians' walks), for the Play run
	S.stats = Instance.new("Folder")
	S.stats.Name = C.StatsFolder
	S.stats.Parent = ServerStorage
	NpcWalk.publish(S.stats, C.StatsTick)
end

-- the modules' values: Kit.Npc's, with the floor raycast ignoring the NPCs (the house's and ClubLife's crowd, set each
-- pass); narrowCfg for walks into or out of a narrow venue. narrowCfg is a shallow clone, so the pass's crowd folder in
-- cfg.FloorExclude is its exclusion too
local function values()
	S.cfg = table.clone(C)
	S.cfg.FloorExclude = { S.house }
	S.narrowCfg = table.clone(S.cfg)
	S.narrowCfg.AgentRadius = C.AgentRadiusUmbra
end

-- the books: the service queue, the food's tickets on the same queue, the NPCs players stand in for, the staff's
-- speech, the arrivals and the host's machine
local function books()
	S.q = Service.new()
	S.kitchen = Kitchen.new(S.q, Kit.Food.Kitchen)
	FoodBus.kitchen = S.kitchen
	S.staffBook = StaffBus.new()
	S.speech = StaffLines.newBook()
	S.pop = Population.new(os.clock())
	S.host = { m = Staff.newHost(os.clock()), npc = nil, greeting = nil }
end

-- the crowd level (see the header)
local function crowd()
	local CROWD = C.Crowd
	local crowdFolder = ReplicatedStorage:FindFirstChild(CROWD.folder)
	if not crowdFolder then
		crowdFolder = Instance.new("Folder")
		crowdFolder.Name = CROWD.folder
		crowdFolder.Parent = ReplicatedStorage
	end
	S.crowdConfig = crowdFolder:FindFirstChild(CROWD.name)
	if not S.crowdConfig then
		S.crowdConfig = Instance.new("Configuration")
		S.crowdConfig.Name = CROWD.name
		S.crowdConfig.Parent = crowdFolder
	end
	if S.crowdConfig:GetAttribute(CROWD.attribute) == nil then
		S.crowdConfig:SetAttribute(CROWD.attribute, CROWD.default)
	end
	S.crowdScale = Population.crowdScale(S.crowdConfig:GetAttribute(CROWD.attribute), C)
	local connection: any = S.crowdConfig:GetAttributeChangedSignal(CROWD.attribute):Connect(function()
		S.crowdScale = Population.crowdScale(S.crowdConfig:GetAttribute(CROWD.attribute), C)
	end)
	table.insert(S.connections, connection)
end

-- the club event (see the header)
local function clubEvent()
	local EVENT = C.Event
	S.clubState = ServerStorage:FindFirstChild(EVENT.folder)
	if not S.clubState then
		S.clubState = Instance.new("Folder")
		S.clubState.Name = EVENT.folder
		S.clubState.Parent = ServerStorage
	end
	if S.clubState:GetAttribute(EVENT.event) == nil then
		S.clubState:SetAttribute(EVENT.event, false)
	end
	S.clubState:SetAttribute(EVENT.count, 0)
	S.eventOn = S.clubState:GetAttribute(EVENT.event) == true
	local connection: any = S.clubState:GetAttributeChangedSignal(EVENT.event):Connect(function()
		S.eventOn = S.clubState:GetAttribute(EVENT.event) == true
	end)
	table.insert(S.connections, connection)
end

function LifeSetup.init()
	folders()
	values()
	books()
	S.dalbit = workspace:WaitForChild(N.Inst.Dalbit)
	S.building = S.dalbit:WaitForChild(N.Inst.Building)
	crowd()
	clubEvent()
end

-- whether the waiting trace is on: Kit.Npc.Waiting.Trace true on the stats folder (a Play run's switch, off unless set)
function LifeSetup.tracing(): boolean
	return S.stats:GetAttribute(C.Waiting.Trace) == true
end

return LifeSetup
