--!strict
-- The PlayKit's seat-response check (brief 70 item 2; docs/ops/gates.md "Seat-response test in Play mode"): for each
-- grill table case, record the assembly (the hood or the terrace vent), sit the test player at a Seat, record, stand up,
-- move to the aisle, record, and judge the three records (PlayKitSeatRules). The run is detached and each wait is a
-- task.wait loop, so no call waits; read() returns the progress and the verdicts. Server data model, Play only. In the
-- Server data model, with a run open (PlayKit.open):
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSeat).run()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSeat).read()
--   PlayKitSeat.run(cases?, opts?) -> string   starts the run and returns at once: JSON { status = "started", cases,
--                                  missing } (the cases begun and the default kinds the place has no table for), or
--                                  { status = "busy" } while an earlier run still goes. cases is a list of
--                                  { name, model, seat?, aisle? }: the grill table's Model, its Seat (default: the
--                                  first Seat in the model) and the aisle point (default: where the test player stood
--                                  when the run started). With no cases the defaults are one table per kind
--                                  (NAMES.Kind): a terrace vent, an indoor hood with no light, an indoor hood with its
--                                  HoodLight and a table whose Seat is a banquette bench (a Seat directly in the table's
--                                  model, not in a chair's), the first of each found under Workspace's Dalbit root. A
--                                  table the place has no instance of is listed in `missing`, never passed
--   PlayKitSeat.read(opts?) -> string          JSON { status, done, total, pass, errors, missing, cases }: pass is
--                                  true when every case passed, none is missing and the server logged no error since
--                                  the run began (noise dropped, PlayKitLog); each case { name, status, pass, message?,
--                                  checks = { { name, pass, value, want } } } (PlayKitSeatRules' checks)
-- Side effects, undone by PlayKit.close(): the test player's root CFrame (it is moved to each seat and the aisle) and the
-- run's state, a Folder in the run folder. One run at a time. The wait after sit and after standing is
-- PlayKitSeatRules.settle(Kit.Detail.TWEEN_TIME); the vent's expected rise and the hood's drop are Kit.Detail.VENT_RISE
-- and HOOD_DROP, the warm colour Kit.LightColorSeated.
-- Test: the decision is tests/playkit_seat_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitSeat. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitLog = require("./PlayKitLog")
local PlayKitNames = require("./PlayKitNames")
local PlayKitRun = require("./PlayKitRun")
local PlayKitSeatRules = require("./PlayKitSeatRules")
local PlayKitUndo = require("./PlayKitUndo")

export type Case = { name: string, model: Instance, seat: Seat?, aisle: Vector3? }
export type Options = { maxChars: number? }

local NAMES = table.freeze({
	Folder = "SeatRun",
	CasePrefix = "Case",
	Attr = table.freeze({
		Status = "Status",
		Total = "Total",
		Done = "Done",
		StartedAt = "StartedAt",
		Missing = "Missing",
		MissingSeparator = ",",
		Name = "Name",
		Message = "Message",
		Pass = "Pass",
		Value = "Value",
		Want = "Want",
	}),
	Status = table.freeze({ Pending = "pending", Running = "running", Done = "done", Failed = "failed" }),
	-- the default cases' names: one table of each kind
	Kind = table.freeze({
		Vent = "terraceVent",
		Hood = "hood",
		HoodLight = "hoodLight",
		Banquette = "banquette",
	}),
	-- Roblox's own names: the seat's weld and the character's head, and the root part's property the undo restores
	Part = table.freeze({ Weld = "SeatWeld", Head = "Head" }),
	Field = table.freeze({ CFrame = "CFrame" }),
	Class = table.freeze({ Humanoid = "Humanoid" }),
})

-- the waits, in seconds, for a state the engine reaches in a few frames (a sit taking, a character freed)
local STATE_TIMEOUT = 3

local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local BuildNames = require(ReplicatedStorage.DalbitShared.BuildNames)
local Kit = require(ReplicatedStorage.DalbitShared.Kit)

local Attr = NAMES.Attr
local Status = NAMES.Status
local G = BuildNames.GrillTables

local PlayKitSeat = {}
PlayKitSeat.NAMES = NAMES

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

local function waitFor(done: () -> boolean, timeout: number): boolean
	local from = os.clock()
	while not done() and os.clock() - from < timeout do
		task.wait()
	end
	return done()
end

-- the test player's character, humanoid and root part, or an error naming what is missing
local function body(): (Model, Humanoid, BasePart)
	local player = Players:GetPlayers()[1]
	local character = if player ~= nil then player.Character else nil
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(NAMES.Class.Humanoid) else nil
	local root = if character ~= nil then character:FindFirstChild(PlayKitNames.Part.Root) else nil
	if player == nil or character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") then
		error("PlayKitSeat: no test player with a character, a humanoid and a root part yet", 3)
	end
	return character, humanoid, root
end

-- frees the character from any seat, so a pivot places it where it says
local function free(humanoid: Humanoid)
	local seatPart = humanoid.SeatPart
	humanoid.Sit = false
	if seatPart ~= nil then
		local weld = seatPart:FindFirstChild(NAMES.Part.Weld)
		if weld ~= nil then
			weld:Destroy()
		end
	end
	waitFor(function()
		return humanoid.SeatPart == nil
	end, STATE_TIMEOUT)
end

local function halfHeight(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	return (math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z) / 2
end

local function stretches(part: BasePart): boolean
	return part.Name == G.Rod or string.sub(part.Name, 1, #G.PostPrefix) == G.PostPrefix
end

local function colourOf(colour: Color3): { number }
	return { colour.R, colour.G, colour.B }
end

local function snapshot(assembly: Instance, light: Light?): PlayKitSeatRules.Snapshot
	local parts: { PlayKitSeatRules.PartRec } = {}
	for _, d in assembly:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, { name = d.Name, y = d.Position.Y, halfY = halfHeight(d), stretch = stretches(d) })
		end
	end
	return { parts = parts, light = if light ~= nil then colourOf(light.Color) else nil }
end

local function seatOf(model: Instance, direct: boolean): Seat?
	for _, d in model:GetDescendants() do
		if d:IsA("Seat") and (not direct or d.Parent == model) then
			return d
		end
	end
	return nil
end

local function lightOf(model: Instance): Light?
	local hood = model:FindFirstChild(G.Hood)
	local bodyPart = if hood ~= nil then hood:FindFirstChild(G.HoodBody) else nil
	local light = if bodyPart ~= nil then bodyPart:FindFirstChild(G.HoodLight) else nil
	if light ~= nil and light:IsA("Light") then
		return light
	end
	return nil
end

-- the default cases: the first table of each kind under the place's root, and the kinds with none
local function defaultCases(): ({ Case }, { string })
	local root = Workspace:FindFirstChild(PlaceNames.Root) or Workspace
	local found: { [string]: Case } = {}
	local function offer(kind: string, model: Instance, seat: Seat?)
		if found[kind] == nil and seat ~= nil then
			found[kind] = { name = kind, model = model, seat = seat }
		end
	end
	for _, d in root:GetDescendants() do
		local isTable = d:IsA("Model") and d:GetAttribute(G.SizzleAt) ~= nil
		local hasHood, hasVent = d:FindFirstChild(G.Hood) ~= nil, d:FindFirstChild(G.Vent) ~= nil
		if isTable and (hasHood or hasVent) then
			local any = seatOf(d, false)
			if hasVent then
				offer(NAMES.Kind.Vent, d, any)
			elseif lightOf(d) ~= nil then
				offer(NAMES.Kind.HoodLight, d, any)
			else
				offer(NAMES.Kind.Hood, d, any)
			end
			offer(NAMES.Kind.Banquette, d, seatOf(d, true))
		end
	end
	local cases, missing = {}, {}
	for _, kind in { NAMES.Kind.Vent, NAMES.Kind.Hood, NAMES.Kind.HoodLight, NAMES.Kind.Banquette } do
		local case = found[kind]
		if case ~= nil then
			table.insert(cases, case)
		else
			table.insert(missing, kind)
		end
	end
	return cases, missing
end

local function writeVerdict(folder: Instance, verdict: PlayKitSeatRules.Verdict)
	folder:SetAttribute(Attr.Pass, verdict.pass)
	for _, c in verdict.checks do
		local row = Instance.new("Folder")
		row.Name = c.name
		row:SetAttribute(Attr.Pass, c.pass)
		row:SetAttribute(Attr.Value, c.value)
		row:SetAttribute(Attr.Want, c.want)
		row.Parent = folder
	end
end

-- one case: the three records, with the player seated between the first two and in the aisle for the third
local function runCase(case: Case, folder: Instance, aisle: CFrame)
	local hood, vent = case.model:FindFirstChild(G.Hood), case.model:FindFirstChild(G.Vent)
	local assembly = if hood ~= nil then hood else vent
	local seat = if case.seat ~= nil then case.seat else seatOf(case.model, false)
	if assembly == nil or seat == nil then
		error("the table has no " .. G.Hood .. " or " .. G.Vent .. " and a Seat")
	end
	local light = lightOf(case.model)
	local settle = PlayKitSeatRules.settle(Kit.Detail.TWEEN_TIME)
	local character, humanoid, root = body()
	local wasSeated = humanoid.SeatPart ~= nil
	free(humanoid)
	if wasSeated then
		task.wait(settle) -- the table the player left is still easing back
	end
	local rest = snapshot(assembly, light)
	local lift = seat.Size.Y / 2 + humanoid.HipHeight + root.Size.Y / 2
	character:PivotTo(seat.CFrame * CFrame.new(0, lift, 0))
	seat:Sit(humanoid)
	if not waitFor(function()
		return seat.Occupant == humanoid
	end, STATE_TIMEOUT) then
		error("the test player did not sit at " .. seat:GetFullName())
	end
	task.wait(settle)
	local seated = snapshot(assembly, light)
	local head = character:FindFirstChild(NAMES.Part.Head)
	local headBottom = if head ~= nil and head:IsA("BasePart") then head.Position.Y - halfHeight(head) else nil
	free(humanoid)
	character:PivotTo(aisle)
	task.wait(settle)
	local back = snapshot(assembly, light)
	local judged: PlayKitSeatRules.Params = {
		shift = if hood ~= nil then -Kit.Detail.HOOD_DROP else Kit.Detail.VENT_RISE,
		hood = hood ~= nil,
		headBottom = headBottom,
		light = if rest.light ~= nil then { seated = colourOf(Kit.LightColorSeated), rest = rest.light } else nil,
	}
	writeVerdict(folder, PlayKitSeatRules.judge(judged, rest, seated, back))
end

local function runAll(state: Folder, cases: { Case }, start: CFrame)
	for i, case in cases do
		if state.Parent == nil then
			return -- the run was closed
		end
		local folder = assert(state:FindFirstChild(NAMES.CasePrefix .. i), "the case folder was made with the run")
		folder:SetAttribute(Attr.Status, Status.Running)
		local aisle = if case.aisle ~= nil then CFrame.new(case.aisle) else start
		local ok, err = pcall(function()
			runCase(case, folder, aisle)
		end)
		if ok then
			folder:SetAttribute(Attr.Status, Status.Done)
		else
			folder:SetAttribute(Attr.Status, Status.Failed)
			folder:SetAttribute(Attr.Pass, false)
			folder:SetAttribute(Attr.Message, tostring(err))
		end
		state:SetAttribute(Attr.Done, i)
	end
	-- the player ends where the run found it, standing, whatever the last case did
	pcall(function()
		local character, humanoid = body()
		free(humanoid)
		character:PivotTo(start)
	end)
	state:SetAttribute(Attr.Status, Status.Done)
end

function PlayKitSeat.run(cases: { Case }?, opts: Options?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	if run == nil then
		error("PlayKitSeat.run: no run is open; call PlayKit.open() first", 2)
	end
	local earlier = run:FindFirstChild(NAMES.Folder)
	if earlier ~= nil and earlier:GetAttribute(Attr.Status) == Status.Running then
		return reply({ status = "busy" }, opts)
	end
	local _, _, root = body()
	local list, missing = nil, {}
	if cases ~= nil then
		list = cases
	else
		list, missing = defaultCases()
	end
	PlayKitUndo.record(PlayKitNames.UndoKind.Property, { target = root, field = NAMES.Field.CFrame })
	if earlier ~= nil then
		earlier:Destroy()
	end
	local state = Instance.new("Folder")
	state.Name = NAMES.Folder
	state:SetAttribute(Attr.Status, Status.Running)
	state:SetAttribute(Attr.Total, #list)
	state:SetAttribute(Attr.Done, 0)
	state:SetAttribute(Attr.StartedAt, PlayKitLog.now())
	state:SetAttribute(Attr.Missing, table.concat(missing, Attr.MissingSeparator))
	for i, case in list do
		local folder = Instance.new("Folder")
		folder.Name = NAMES.CasePrefix .. i
		folder:SetAttribute(Attr.Name, case.name)
		folder:SetAttribute(Attr.Status, Status.Pending)
		folder.Parent = state
	end
	state.Parent = run
	local start = root.CFrame
	task.spawn(runAll, state, list, start)
	return reply({ status = Status.Running, cases = #list, missing = missing }, opts)
end

local function readCase(folder: Instance): { [string]: any }
	local checks = {}
	for _, row in folder:GetChildren() do
		table.insert(checks, {
			name = row.Name,
			pass = row:GetAttribute(Attr.Pass),
			value = row:GetAttribute(Attr.Value),
			want = row:GetAttribute(Attr.Want),
		})
	end
	return {
		name = folder:GetAttribute(Attr.Name),
		status = folder:GetAttribute(Attr.Status),
		pass = folder:GetAttribute(Attr.Pass) == true,
		message = folder:GetAttribute(Attr.Message),
		checks = checks,
	}
end

function PlayKitSeat.read(opts: Options?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	local state = if run ~= nil then run:FindFirstChild(NAMES.Folder) else nil
	if state == nil then
		return reply({ status = "none" }, opts)
	end
	local cases, allPass = {}, true
	for i = 1, state:GetAttribute(Attr.Total) :: number do
		local folder = state:FindFirstChild(NAMES.CasePrefix .. i)
		if folder ~= nil then
			local read = readCase(folder)
			allPass = allPass and read.pass
			table.insert(cases, read)
		end
	end
	local missing = string.split(state:GetAttribute(Attr.Missing) :: string, Attr.MissingSeparator)
	if missing[1] == "" then
		missing = {}
	end
	local errors = PlayKitLog.read(state:GetAttribute(Attr.StartedAt) :: number).errors
	local done = state:GetAttribute(Attr.Status) == Status.Done
	return reply({
		status = state:GetAttribute(Attr.Status),
		done = state:GetAttribute(Attr.Done),
		total = state:GetAttribute(Attr.Total),
		pass = done and allPass and #missing == 0 and #errors == 0,
		errors = errors,
		missing = missing,
		cases = cases,
	}, opts)
end

return table.freeze(PlayKitSeat)
