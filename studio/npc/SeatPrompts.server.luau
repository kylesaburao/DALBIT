-- Sit on any seat (phase 5q, brief 18 §1 item 4, README section 14 "HOUSE LIFE"): a ProximityPrompt ("Sit") on every
-- Seat under Kit.Seats.Roots (the Building, the ground district, the Sky Garden), shown only while the seat is free,
-- and on a press the server sits the player there. Values come from Kit.Seats (and Kit.Npc for the bench slide); the
-- rules are SeatPrompt's (pure, tested offline).
--
-- A seat's prompt (Kit.Seats.Name, in the seat; the default ProximityPrompt look) is Enabled while SeatPrompt.shown:
-- no Occupant, not Disabled, free in Claims (the one registry Life's parties and staff and ClubLife's dancers reserve
-- seats in; any owner hides it, an NPC heading for the seat or a party holding its table) and no prompt-sit heading
-- for it. An Occupant change updates it at once; Claims has no signal, so every prompt is checked again every
-- Kit.Seats.Tick seconds, and Enabled is written only when it changes.
--
-- A press: the server checks again that the seat is shown, that the player has a live character within
-- Kit.Seats.Distance + Reach of it and is not mid-slide, then (no yield between the check and the sit) Seat:Sit. A
-- player already seated elsewhere moves: off that seat, onto this one. A bench seat with no near place to stand
-- (SeatGroups.bench: a booth seat closed by the glass) is sat at its bench's open end and slid along to it with the NPCs'
-- NpcWalk.slide, over Kit.Npc.SlideTime, when every seat on the way is empty and unreserved (SeatPrompt.pathFree);
-- otherwise the player is sat on it directly. The seat is held for the slide (heading), so no other prompt takes it;
-- a player who jumps off mid-slide is let go where they are.
--
-- A player seated here is a seated player as any other: Life finds seated players by Seat.Occupant on a player's
-- character (its visits and the evictions of NPC parties at players' tables) and ClubLife skips an occupied seat.
-- Nothing here writes Claims.
--
-- Roots and swaps: each root is looked up by its path every Tick; a new instance there (a rebuild or a swap, as Life
-- detects a new Building) is scanned and watched for Seats added later (a swap moves a big root in in chunks). A seat
-- no longer under its root (a swapped-out Building, moved to ServerStorage as a backup) loses its prompt. The script's
-- Seats attribute counts the seats with prompts. Destroying this script removes every prompt.
-- Mirror of studio/npc/SeatPrompts.server.luau in the project folder.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local DalbitNpcs = script.Parent
local SeatPrompt = require(DalbitNpcs:WaitForChild("SeatPrompt"))
local SeatGroups = require(DalbitNpcs:WaitForChild("SeatGroups"))
local NpcWalk = require(DalbitNpcs:WaitForChild("NpcWalk"))

local S = Kit.Seats

-- the bench slide's values: Kit.Npc's, one table for the whole server (NpcWalk keeps each seat's floor points per cfg)
local cfg = table.clone(Kit.Npc)
cfg.FloorExclude = {}

local alive = true
local roots = {} -- index in S.Roots -> { inst, added (its DescendantAdded connection) }
local prompts = {} -- seat -> { prompt, root (the instance it was found under), conns }
local count = 0
local heading = {} -- seat -> the humanoid a prompt-sit is sliding toward it
local sliding = {} -- humanoid -> true while it slides

-- an instance under root by a dotted path ("Dalbit.Building"), or nil
local function find(root, path)
	local node = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function refresh(seat)
	local entry = prompts[seat]
	if entry then
		local want = SeatPrompt.shown(seat, heading)
		if entry.prompt.Enabled ~= want then
			entry.prompt.Enabled = want
		end
	end
end

local function drop(seat)
	local entry = prompts[seat]
	if not entry then
		return
	end
	prompts[seat] = nil
	count -= 1
	for _, c in entry.conns do
		c:Disconnect()
	end
	entry.prompt:Destroy()
end

-- every body (the NPC folders' and every player's character) the slide's room-to-stand check leaves out
local function bodies()
	local out = {}
	for _, name in S.BodyFolders do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(out, folder)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(out, p.Character)
		end
	end
	return out
end

-- off the seat it sits on now (its weld gone: the seat's Occupant clears)
local function leave(humanoid)
	local seat = humanoid.SeatPart
	local weld = seat and seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	humanoid.Sit = false
end

local function sit(player, seat)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 or sliding[humanoid] or humanoid.SeatPart == seat then
		return
	end
	if not SeatPrompt.shown(seat, heading) or not SeatPrompt.within(root.Position, seat.Position, S.Distance + S.Reach) then
		return
	end
	-- a bench seat is taken from its open end (raycasts and box checks only: nothing below yields before the sit)
	cfg.FloorExclude = bodies()
	local ok, bench = pcall(SeatGroups.bench, seat, cfg, NpcWalk.approaches)
	if not ok then
		warn("SeatPrompts: bench for " .. seat:GetFullName() .. ": " .. tostring(bench))
		bench = nil
	end
	local from = if bench and SeatPrompt.pathFree(bench.path, humanoid, heading) then bench.from else seat
	if humanoid.SeatPart then
		leave(humanoid)
	end
	from:Sit(humanoid)
	if from == seat then
		return
	end
	heading[seat], sliding[humanoid] = humanoid, true
	refresh(seat)
	-- the sit settles a tick later, as an NPC's does (Life's guests)
	task.wait(cfg.Tick)
	if humanoid.SeatPart == from then
		local fine, err = pcall(NpcWalk.slide, { humanoid = humanoid, cfg = cfg }, from, seat)
		if not fine then
			warn("SeatPrompts: slide to " .. seat:GetFullName() .. ": " .. tostring(err))
		end
	end
	heading[seat], sliding[humanoid] = nil, nil
	refresh(seat)
end

local function add(seat, root)
	if prompts[seat] or not SeatPrompt.eligible(seat) then
		return
	end
	-- a prompt left from an earlier run (a backup swapped back in) is replaced, so no old handler stays on it
	local old = seat:FindFirstChild(S.Name)
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = S.Name
	prompt.ActionText = S.ActionText
	prompt.HoldDuration = S.HoldDuration
	prompt.MaxActivationDistance = S.Distance
	prompt.RequiresLineOfSight = S.LineOfSight
	prompt.Enabled = SeatPrompt.shown(seat, heading)
	local conns = {
		prompt.Triggered:Connect(function(player)
			local ok, err = pcall(sit, player, seat)
			if not ok then
				warn("SeatPrompts: " .. seat:GetFullName() .. ": " .. tostring(err))
			end
		end),
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			refresh(seat)
		end),
	}
	prompt.Parent = seat
	prompts[seat] = { prompt = prompt, root = root, conns = conns }
	count += 1
end

-- a root's instance changed: watch the new one (or none) for Seats added later
local function track(i, inst)
	local was = roots[i]
	if was and was.added then
		was.added:Disconnect()
	end
	roots[i] = { inst = inst }
	if inst then
		roots[i].added = inst.DescendantAdded:Connect(function(d)
			if d:IsA("Seat") then
				add(d, inst)
			end
		end)
	end
end

local function isRoot(inst)
	for _, r in roots do
		if r.inst == inst then
			return true
		end
	end
	return false
end

local function pass()
	local changed = {}
	for i, path in S.Roots do
		local inst = find(workspace, path)
		if not roots[i] or roots[i].inst ~= inst then
			track(i, inst)
			if inst then
				table.insert(changed, inst)
			end
		end
	end
	-- seats no longer under a current root lose their prompts first, so a seat a new root took over is given one
	-- again below
	for seat, entry in table.clone(prompts) do
		if not isRoot(entry.root) or not seat:IsDescendantOf(entry.root) then
			drop(seat)
		else
			refresh(seat)
		end
	end
	for _, inst in changed do
		for _, d in inst:GetDescendants() do
			if d:IsA("Seat") then
				add(d, inst)
			end
		end
	end
	if script:GetAttribute("Seats") ~= count then
		script:SetAttribute("Seats", count)
	end
end

script.Destroying:Connect(function()
	alive = false
	for i in roots do
		track(i, nil)
	end
	for seat in table.clone(prompts) do
		drop(seat)
	end
end)

while alive do
	local ok, err = pcall(pass)
	if not ok then
		warn("SeatPrompts: " .. tostring(err))
	end
	task.wait(S.Tick)
end
