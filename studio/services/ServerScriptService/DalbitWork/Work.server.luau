-- The WORK server (phase 6c2; docs/detail-notes/6c/6c2-plan.md, "Slice 2 contract"; 6c-design.md decisions 1-15): the
-- time clocks, clocking in and out, the uniforms, the idle clock-out, the profile's shift events and the host desk's
-- player host. Values: Kit.Work; the rules: ReplicatedStorage.DalbitWork's WorkRules (the shift book) and JobRules;
-- the jobs: Jobs, the uniforms: Uniform, the DJ's decks: Decks (all ServerScriptService.DalbitWork).
--
-- Made at start (each replaced if there): under ReplicatedStorage.<Client.Folder> the Configuration Config (one
-- attribute per Kit.Work.Client value; ChipsAttribute the chips the roster has as JSON [{ id, group, word }] in
-- Kit.Work.Chips' order, RecipesAttribute the recipes as JSON { [item] = { taps, method, ordered } }) and the
-- RemoteEvents Request and State; ServerStorage.<Client.Folder>.<Client.Event>, the BindableEvent the profile hooks
-- (Kit.Profile.Hooks.Shift): (player, "ClockIn", role), (player, "Job", stat or nil), (player, "ClockOut").
-- The time clocks: Workspace.<Clock.Folder>, one brass punch clock per floor at WorkRules.clocks' places (the core's
-- west face south of the main service door, its north face west of the lower one), each Model Clock.Model by its
-- floor with one server ProximityPrompt Clock.PromptName, ActionText Clock.Prompt for everyone; the HUD shows
-- Clock.PromptOnShift on its own copy while the player is on shift (an ActionText is one for all players). A press
-- opens the WORK panel (State.open).
-- Requests (each a repeat inside Client.RequestGap dropped, per verb, for Do and Deck per their second word, and for a
-- Deck's Pad and Crossfade per their value):
--   ("ClockIn", chipId)   an OPEN chip: a names chip asks the house for one of its free entries (StaffBus.clockIn over
--                         WorkRules.free) and is refused when the house has none to give (the chip reads FULL next);
--                         with no house running the first free name is taken. Then WorkRules.clockIn, Uniform.wear,
--                         the Shift ClockIn (the entry's role), Jobs:start, Decks:start for a deck chip, the host
--                         desk's hooks for the host. The panel closes
--   ("ClockOut")          the reverse: the Shift ClockOut first (so a leaving player's SHIFT still reaches the
--                         profile), Jobs:stop, Decks:stop, the host desk's hooks undone, Uniform.remove,
--                         StaffBus.clockOut (the NPC walks back)
--   ("Close", panel)      shuts a panel: "Work" the WORK panel, "Host" the HOST panel, "Mix" the mixer; nil
--                         whichever is up (all three)
--   ("Ready")             the client is listening: its State is sent again whole (one sent before it connected is
--                         lost)
--   ("Do", verb, offerId), ("Match", plateId, ticketId), ("Call", ticketId), ("Mix", taps, method): Jobs:request
--   ("Assign", requestId, grillKey): the player host's pick, HostDesk.assign; a failure's line (NoParties, NoTables)
--   ("Deck", verb, value): Decks:request, for a player on a deck chip
-- Every Kit.Work.Tick: each shift's move (WorkRules.moved on the root) and the idle clock-out (WorkRules.idle: the
-- line Client.Idle), Uniform.refresh, Jobs:step(os.clock()), Decks:step(server time), and each player's State sent
-- when its JSON changed. The soft clock-outs: idle, leaving the server (PlayerRemoving), and the ECLIPSE DJ when the
-- club's event starts (ServerStorage.<Kit.Npc.Event.folder>'s Kit.Npc.Event.event attribute turning true; the chip
-- reads FULL while it is on).
-- The host desk (builder1's ServerScriptService.DalbitNpcs.HostDesk, Kit.Work.Hooks.HostDesk, watched for): while a
-- player host is on shift, HostDesk.setPicker(fn) (fn(id) sends the host's State), HostDesk.isHost true for that
-- player and HostDesk.openHost opening their HOST panel; at clock-out setPicker(nil) (every pending request goes to
-- the NPC host) and both restored. The HOST panel lists pending() with each request's freeTables(size, players) (a booker's room among them), sent again on
-- HostDesk.Changed; a pick that holds counts guestsSeated (the Seat verb).
-- State's JSON, to its own player: { open, chips = [{ id, state }], shift = { chip, since (server time) } or nil,
-- line (a passing line: Idle, NoGuest, an Assign failure, FULL for a refused clock-in) or nil, job = Jobs:view or nil,
-- host = { open, pending = [{ id, party, size, tables = [{ key, number? }] }] } or nil, deck = Decks:view or nil }.
-- Shift times are the server clock (workspace:GetServerTimeNow()), the queue's Life's (os.clock()). A new character
-- (a respawn) has its State sent again whole, as a Ready does.
-- No WORK action can block, eject or touch another player. Destroying this script removes what it made, clocks every
-- player out and undoes the host desk's hooks.
-- Script (RunContext Legacy) at ServerScriptService.DalbitWork.Work. Mirror of
-- studio/services/ServerScriptService/DalbitWork/Work.server.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit"))
local Plan = require(build:WaitForChild("Plan"))
local npcs = ServerScriptService:WaitForChild("DalbitNpcs")
local StaffBus = require(npcs:WaitForChild("StaffBus"))
local FoodBus = require(npcs:WaitForChild("FoodBus"))
local rules = ReplicatedStorage:WaitForChild(Kit.Work.Client.Folder)
local WorkRules = require(rules:WaitForChild("WorkRules"))
local Jobs = require(script.Parent:WaitForChild("Jobs"))
local Uniform = require(script.Parent:WaitForChild("Uniform"))
local Decks = require(script.Parent:WaitForChild("Decks"))

local W, N = Kit.Work, Kit.Npc
local V = W.Client
local C = W.Clock

local alive = true

-- ---------------------------------------------------------------- folders and remotes
local made = {}
local function fresh(parent: Instance, class: string, name: string): Instance
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local x = Instance.new(class)
	x.Name = name
	table.insert(made, x)
	return x
end

local chips = WorkRules.chips(W, N.Staff)
local chipById = {}
for _, chip in chips do
	chipById[chip.id] = chip
end

local config = fresh(rules, "Configuration", V.Config)
for name, value in V do
	local t = type(value)
	if t == "string" or t == "number" or t == "boolean" then
		config:SetAttribute(name, value)
	end
end
do
	local list = {}
	for _, chip in chips do
		table.insert(list, { id = chip.id, group = chip.group, word = chip.word })
	end
	config:SetAttribute(V.ChipsAttribute, HttpService:JSONEncode(list))
	local recipes = {}
	for item, r in W.Bar.Recipes do
		recipes[item] = { taps = r.taps, method = r.method, ordered = r.ordered == true }
	end
	config:SetAttribute(V.RecipesAttribute, HttpService:JSONEncode(recipes))
end
local request = fresh(rules, "RemoteEvent", V.Request) :: RemoteEvent
local stateEvent = fresh(rules, "RemoteEvent", V.State) :: RemoteEvent
config.Parent = rules
request.Parent = rules
stateEvent.Parent = rules

local serverFolder = ServerStorage:FindFirstChild(V.Folder)
if not serverFolder then
	serverFolder = Instance.new("Folder")
	serverFolder.Name = V.Folder
	serverFolder.Parent = ServerStorage
	table.insert(made, serverFolder)
end
local shiftEvent = fresh(serverFolder, "BindableEvent", V.Event) :: BindableEvent
shiftEvent.Parent = serverFolder

-- ---------------------------------------------------------------- hooks (watched for, none needed)

-- the instance at a dotted path, whenever it appears (again if it or a folder on its path is replaced); never waits
local function watch(path: string, onFound: (Instance) -> ())
	local names = string.split(path, ".")
	local function step(parent: Instance, i: number)
		if i > #names then
			onFound(parent)
			return
		end
		local conn
		local function try(child: Instance)
			if not conn or child.Name ~= names[i] then
				return
			end
			conn:Disconnect()
			conn = nil
			local gone
			gone = child.AncestryChanged:Connect(function()
				if child.Parent ~= parent then
					gone:Disconnect()
					step(parent, i) -- look for its replacement under the same parent
				end
			end)
			step(child, i + 1)
		end
		conn = parent.ChildAdded:Connect(try)
		local found = parent:FindFirstChild(names[i])
		if found then
			try(found)
		end
	end
	step(game:GetService(names[1]), 2)
end

-- a ModuleScript's table when it has every function in needs, or nil (a module that errors is warned and left out)
local function module(m: Instance, needs: { string })
	if not m:IsA("ModuleScript") then
		return nil
	end
	local ok, t = pcall(require, m)
	if ok and type(t) == "table" then
		for _, fn in needs do
			if type(t[fn]) ~= "function" then
				return nil
			end
		end
		return t
	end
	warn("DalbitWork: " .. m:GetFullName() .. " not used: " .. tostring(t))
	return nil
end

local hooks = {}
local NEEDS = {
	Tables = { "partOf", "anchorOf" },
	Setting = { "numberOf" },
}
for name, needs in NEEDS do
	watch(W.Hooks[name], function(m)
		hooks[name] = module(m, needs)
	end)
end

-- ---------------------------------------------------------------- the book, the views and the pushes
local book = WorkRules.new()
type Seat = { open: boolean, hostOpen: boolean, last: { [string]: number }, sent: string?, line: string?,
	lineAt: number }
local seats: { [Player]: Seat } = {}
local function seatOf(player: Player): Seat
	local s = seats[player]
	if not s then
		s = { open = false, hostOpen = false, last = {}, sent = nil, line = nil, lineAt = 0 }
		seats[player] = s
	end
	return s
end

local function say(player: Player, line: string?)
	local s = seatOf(player)
	s.line, s.lineAt = line, os.clock()
end

local clubFolder: Instance? = nil
local function eventOn(): boolean
	return clubFolder ~= nil and clubFolder:GetAttribute(N.Event.event) == true
end

local jobs, decks -- Jobs and Decks, made once push and done are
local desk = nil -- builder1's HostDesk while found
local hostPlayer: Player? = nil
local deskSaved = nil -- HostDesk.isHost and openHost as they were before the player host's

local function hostView(player: Player)
	if player ~= hostPlayer or not desk then
		return nil
	end
	local pending = {}
	local ok, list = pcall(desk.pending)
	for _, r in if ok and type(list) == "table" then list else {} do
		local okT, keys = pcall(desk.freeTables, r.size, r.players)
		local tables = {}
		for _, key in if okT and type(keys) == "table" then keys else {} do
			table.insert(tables, { key = key, number = jobs:numberOf(key) })
		end
		table.insert(pending, { id = r.id, party = r.party, size = r.size, tables = tables })
	end
	return { open = seatOf(player).hostOpen, pending = pending }
end

local function push(player: Player)
	if not alive or player.Parent ~= Players then
		return
	end
	local s = seatOf(player)
	if s.line and os.clock() - s.lineAt >= V.LineSeconds then
		s.line = nil
	end
	local view = WorkRules.view(book, chips, player, eventOn(), s.open)
	local shift = book.shifts[player]
	view.line = s.line
	view.job = shift and jobs:view(player) or nil
	view.host = hostView(player)
	view.deck = shift and chipById[shift.chip].deck and decks:view(player) or nil
	local ok, json = pcall(HttpService.JSONEncode, HttpService, view)
	if ok and json ~= s.sent then
		s.sent = json
		stateEvent:FireClient(player, json)
	elseif not ok then
		warn("DalbitWork: the State of " .. player.Name .. ": " .. tostring(json))
	end
end

local function pushAll()
	for _, player in Players:GetPlayers() do
		push(player)
	end
end

-- a job done: its stat and MOON through the profile (WorkRules.stat), the idle clock restarted
local function done(player: Player, verb: string)
	local shift = book.shifts[player]
	if shift then
		WorkRules.jobDone(shift, workspace:GetServerTimeNow())
		shiftEvent:Fire(player, "Job", WorkRules.stat(W, verb))
	end
end

jobs = Jobs.new({
	kitchen = function()
		return FoodBus.kitchen
	end,
	StaffBus = StaffBus,
	hook = function(name)
		return hooks[name]
	end,
	held = function()
		local held = {}
		for _, s in book.shifts do
			if s.name then
				held[s.name] = true
			end
		end
		return held
	end,
	done = done,
})
decks = Decks.new({ Kit = Kit, done = done, push = push })

-- ---------------------------------------------------------------- the host desk
local function hostHooks()
	if not (desk and hostPlayer) or deskSaved then
		return
	end
	local host = hostPlayer
	deskSaved = { isHost = desk.isHost, openHost = desk.openHost }
	local saved = deskSaved
	desk.isHost = function(player)
		return player == host or (saved.isHost ~= nil and saved.isHost(player))
	end
	desk.openHost = function(player)
		if player == host then
			seatOf(player).hostOpen = true
			push(player)
		elseif saved.openHost then
			saved.openHost(player)
		end
	end
	pcall(desk.setPicker, function(_id)
		push(host)
	end)
end

local function unhook()
	if desk and deskSaved then
		desk.isHost, desk.openHost = deskSaved.isHost, deskSaved.openHost
		pcall(desk.setPicker, nil)
	end
	deskSaved = nil
end

watch(W.Hooks.HostDesk, function(m)
	local t = module(m, { "setPicker", "pending", "freeTables", "assign" })
	if not t or t == desk then
		return
	end
	unhook()
	desk = t
	if typeof(t.Changed) == "Instance" and t.Changed:IsA("BindableEvent") then
		t.Changed.Event:Connect(function()
			if hostPlayer and desk == t then
				push(hostPlayer)
			end
		end)
	end
	hostHooks()
end)

-- ---------------------------------------------------------------- clocking in and out
local function rootAt(player: Player): { number }
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then { root.Position.X, root.Position.Y, root.Position.Z } else { 0, 0, 0 }
end

local function clockIn(player: Player, chipId: any)
	local chip = chipById[chipId]
	if not chip or book.shifts[player] or WorkRules.state(book, chip, eventOn()) ~= "Open" then
		return
	end
	local name = nil
	if chip.names then
		local free = WorkRules.free(book, chip)
		if StaffBus.clockIn then
			local ok, got = pcall(StaffBus.clockIn, player, free)
			name = ok and got or nil
			if not name then
				say(player, W.Full) -- the house has none of the chip's staff to give
				return
			end
		else
			for _, n in chip.names do
				if free[n] then
					name = n
					break
				end
			end
		end
	end
	local shift = WorkRules.clockIn(book, player, chip, name, workspace:GetServerTimeNow(), rootAt(player))
	if not shift then
		if name and StaffBus.clockOut then
			pcall(StaffBus.clockOut, player)
		end
		return
	end
	local entry = name and WorkRules.entry(N.Staff, name)
	Uniform.wear(player, chip.uniform)
	shiftEvent:Fire(player, "ClockIn", if entry then entry.role else shift.role)
	jobs:start(player, chip, entry)
	if chip.deck then
		decks:start(player, chip)
	end
	if table.find(chip.jobs, "Seat") then
		hostPlayer = player
		hostHooks()
	end
	seatOf(player).open = false
	pushAll()
end

local function clockOut(player: Player, line: string?)
	local shift = WorkRules.clockOut(book, player)
	if not shift then
		return
	end
	shiftEvent:Fire(player, "ClockOut")
	jobs:stop(player)
	if chipById[shift.chip].deck then
		decks:stop(player)
	end
	if hostPlayer == player then
		unhook()
		hostPlayer = nil
		seatOf(player).hostOpen = false
	end
	Uniform.remove(player)
	if shift.name and StaffBus.clockOut then
		pcall(StaffBus.clockOut, player)
	end
	say(player, line)
	pushAll()
end

-- the club's event: the ECLIPSE DJ (a chip FULL while it is on) clocked out softly as it starts
local function onEvent()
	if eventOn() then
		for player, shift in table.clone(book.shifts) do
			if chipById[shift.chip].events == false then
				clockOut(player, V.Idle)
			end
		end
	end
	pushAll()
end
watch("ServerStorage." .. N.Event.folder, function(folder)
	clubFolder = folder
	folder:GetAttributeChangedSignal(N.Event.event):Connect(function()
		if clubFolder == folder then
			onEvent()
		end
	end)
	onEvent()
end)

-- ---------------------------------------------------------------- the time clocks
local clockFolder = fresh(workspace, "Folder", C.Folder)
local ORIGIN = Kit.world(0, 0, 0)
for _, spot in WorkRules.clocks(Plan, W, Kit.Lifts.Floors, Kit.Lifts.MAIN, Kit.Lifts.LOWER) do
	local at = Kit.world(spot.at[1], spot.at[2], spot.at[3])
	local face = (Kit.world(spot.face[1], spot.face[2], 0) - ORIGIN).Unit
	local frame = CFrame.lookAt(at, at + face)
	local model = Instance.new("Model")
	model.Name = string.format(C.Model, spot.floor)
	local function part(name: string, size: Vector3, cf: CFrame, finish, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Material, p.Color = finish[1], finish[2]
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.Parent = model
		return p
	end
	local body = part("Body", Vector3.new(C.Width, C.Height, C.Depth), frame, C.Finish)
	local dial = C.Face * C.Width
	-- a Cylinder's axis is its X, turned to face the way the clock does
	part("Dial", Vector3.new(C.DialDepth, dial, dial), frame * CFrame.new(0, C.Lift * C.Height, -(C.Depth +
		C.DialDepth) / 2) * CFrame.Angles(0, math.pi / 2, 0), C.DialFinish, Enum.PartType.Cylinder)
	model.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = C.PromptName
	prompt.ActionText = C.Prompt
	prompt.ObjectText = V.Title
	prompt.MaxActivationDistance = C.PromptReach
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	prompt.Triggered:Connect(function(player)
		seatOf(player).open = true
		push(player)
	end)
	model.Parent = clockFolder
end
clockFolder.Parent = workspace

-- ---------------------------------------------------------------- requests
request.OnServerEvent:Connect(function(player, verb, a, b)
	if type(verb) ~= "string" then
		return
	end
	local s = seatOf(player)
	-- a Do per its verb; a Deck per its verb, and a pad or a crossfade per its value (FILTER then ECHO, a drag's last)
	local key = if verb == "Do" or verb == "Deck" then verb .. ":" .. tostring(a) else verb
	if verb == "Deck" and (a == "Pad" or a == "Crossfade") then
		key ..= ":" .. tostring(b)
	end
	if not WorkRules.gap(s.last, key, os.clock(), V.RequestGap) then
		return
	end
	local shift = book.shifts[player]
	if verb == "ClockIn" then
		clockIn(player, a)
	elseif verb == "ClockOut" then
		clockOut(player, nil)
	elseif verb == "Close" then
		if a == nil or a == "Work" then
			s.open = false
		end
		if a == nil or a == "Host" then
			s.hostOpen = false
		end
		if (a == nil or a == "Mix") and shift then
			jobs:request(player, "Close")
		end
	elseif verb == "Ready" then
		s.sent = nil -- the client is listening now: its State goes again whole
	elseif verb == "Do" or verb == "Match" or verb == "Call" or verb == "Mix" then
		if shift then
			jobs:request(player, verb, a, b)
		end
	elseif verb == "Assign" then
		if player == hostPlayer and desk and type(a) == "number" and type(b) == "string" then
			local ok, held, why = pcall(desk.assign, a, b)
			if ok and held then
				done(player, "Seat")
			else
				say(player, if ok and why == "NoRequest" then V.NoParties else V.NoTables)
			end
		end
	elseif verb == "Deck" then
		if shift and chipById[shift.chip].deck and type(a) == "string" then
			local ok, err = pcall(decks.request, decks, player, a, b)
			if not ok then
				warn("DalbitWork: the decks: " .. tostring(err))
			end
		end
	end
	push(player)
end)

-- ---------------------------------------------------------------- leaving, and the shift pass
local function listen(player: Player)
	player.CharacterAdded:Connect(function()
		seatOf(player).sent = nil
	end)
end
Players.PlayerAdded:Connect(listen)
for _, player in Players:GetPlayers() do
	listen(player)
end

Players.PlayerRemoving:Connect(function(player)
	clockOut(player, nil)
	seats[player] = nil
end)

task.spawn(function()
	while alive do
		local now = workspace:GetServerTimeNow()
		for player, shift in table.clone(book.shifts) do
			if player.Parent ~= Players then
				clockOut(player, nil)
				continue
			end
			if player.Character then
				WorkRules.moved(shift, rootAt(player), now, W)
			end
			if WorkRules.idle(shift, now, W) then
				clockOut(player, V.Idle)
			else
				Uniform.refresh(player)
			end
		end
		local ok, err = pcall(jobs.step, jobs, os.clock())
		if not ok then
			warn("DalbitWork: the jobs: " .. tostring(err))
		end
		ok, err = pcall(decks.step, decks, now)
		if not ok then
			warn("DalbitWork: the decks: " .. tostring(err))
		end
		pushAll()
		task.wait(W.Tick)
	end
end)

script.Destroying:Connect(function()
	alive = false
	for player in table.clone(book.shifts) do
		clockOut(player, nil)
	end
	unhook()
	for _, x in made do
		x:Destroy()
	end
end)
