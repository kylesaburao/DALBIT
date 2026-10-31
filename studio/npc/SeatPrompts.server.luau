-- Sit on any seat (phase 5q, brief 18 §1 item 4, README section 14 "HOUSE LIFE"): a ProximityPrompt ("Sit") on every
-- Seat under Kit.Seats.Roots (the Building, the ground district, the Sky Garden), shown only while the seat is free,
-- and on a press the server sits the player there. Values come from Kit.Seats (and Kit.Npc for the bench slide); the
-- rules are SeatPrompt's (pure, tested offline).
--
-- A seat's prompt (Kit.Seats.Name; the default ProximityPrompt look; RequiresLineOfSight) sits on an Attachment in the
-- seat (Kit.Seats.PointName), Kit.Seats.PromptHeight above the seat's top, so the line the client checks ends above the
-- seat's own furniture and a seat behind a wall shows no prompt. It is Enabled while SeatPrompt.shown:
-- no Occupant, not Disabled and free in Claims (the one registry Life's parties and staff and ClubLife's dancers reserve
-- seats in; any owner hides it, an NPC heading for the seat or a party holding its table, or a player's bench slide).
-- Nothing is polled: an Occupant or Disabled change, a Claims change (Claims.watch) and the seat leaving the place or
-- its root (AncestryChanged) each update just that seat's prompt, and Enabled is written only when it changes. Every
-- Kit.Seats.Tick seconds the script looks only at the roots themselves, for a swap (below).
--
-- A press: the server ignores a player's press within Kit.Seats.Tick of their last, checks that the seat is shown,
-- that the player has a live character within Kit.Seats.Distance + Reach of it and is not mid-slide, that a ray from
-- the player's HumanoidRootPart to the prompt's point hits nothing but the bodies (every character, Kit.Seats.BodyFolders)
-- and the seat's own furniture (SeatPrompt.ignore; collidable parts only), then (no yield
-- between the check and the sit) Seat:Sit. A player already seated elsewhere moves: off that seat, onto this one. A
-- bench seat with no near place to stand (SeatGroups.bench: a booth seat closed by the glass) is sat at its bench's open
-- end and slid along to it with the NPCs' NpcWalk.slide, over Kit.Npc.SlideTime, when every seat on the way is empty
-- and unreserved (SeatPrompt.pathFree); otherwise the player is sat on it directly. The slide claims its target seat
-- and every seat on the way in Claims (the humanoid as owner) until it ends, so no other prompt and no NPC takes them;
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

local Claims = require(DalbitNpcs:WaitForChild("Claims"))

local S = Kit.Seats

-- the bench slide's values: Kit.Npc's, one table for the whole server (NpcWalk keeps each seat's floor points per cfg)
local cfg = table.clone(Kit.Npc)
cfg.FloorExclude = {}

local alive = true
local roots = {} -- index in S.Roots -> { inst, added (its DescendantAdded connection) }
local prompts = {} -- seat -> { prompt, root (the instance it was found under), conns }
local count = 0
local sliding = {} -- humanoid -> true while it slides
local lastPress = {} -- player -> os.clock() of their last press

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
		local want = SeatPrompt.shown(seat)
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
	entry.point:Destroy()
end

-- the instances a seat's own furniture group stops at: the Workspace and the roots (a Model is climbed no further)
local function boundaries()
	local out = { [workspace] = true }
	for _, r in roots do
		if r.inst then
			out[r.inst] = true
		end
	end
	return out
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
	local now = os.clock()
	if lastPress[player] and now - lastPress[player] < S.Tick then
		return
	end
	lastPress[player] = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 or sliding[humanoid] or humanoid.SeatPart == seat then
		return
	end
	if not SeatPrompt.shown(seat) or not SeatPrompt.within(root.Position, seat.Position, S.Distance + S.Reach) then
		return
	end
	-- a clear line from the player to the prompt's point (the client's line of sight, checked again): nothing but the
	-- bodies and the seat's own furniture between, so a seat behind a wall cannot be sat on from the next room
	local entry = prompts[seat]
	if not entry then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = SeatPrompt.ignore(seat, bodies(), boundaries())
	params.RespectCanCollide = true
	local point = entry.point.WorldPosition
	if workspace:Raycast(root.Position, point - root.Position, params) then
		return
	end
	-- a bench seat is taken from its open end (raycasts and box checks only: nothing below yields before the sit)
	cfg.FloorExclude = bodies()
	local ok, bench = pcall(SeatGroups.bench, seat, cfg, NpcWalk.approaches)
	if not ok then
		warn("SeatPrompts: bench for " .. seat:GetFullName() .. ": " .. tostring(bench))
		bench = nil
	end
	local from = if bench and SeatPrompt.pathFree(bench.path, humanoid) then bench.from else seat
	if humanoid.SeatPart then
		leave(humanoid)
	end
	from:Sit(humanoid)
	if from == seat then
		return
	end
	-- the slide holds its seats in Claims (the check above and these claims have no yield between them)
	for _, s in bench.path do
		Claims.claim(s, humanoid)
	end
	sliding[humanoid] = true
	local fine, err = pcall(function()
		-- the sit settles a tick later, as an NPC's does (Life's guests)
		task.wait(cfg.Tick)
		if humanoid.SeatPart == from then
			NpcWalk.slide({ humanoid = humanoid, cfg = cfg }, from, seat)
		end
	end)
	if not fine then
		warn("SeatPrompts: slide to " .. seat:GetFullName() .. ": " .. tostring(err))
	end
	sliding[humanoid] = nil
	Claims.releaseAll(humanoid)
end

local function add(seat, root)
	if prompts[seat] or not SeatPrompt.eligible(seat) then
		return
	end
	-- a prompt left from an earlier run (a backup swapped back in) is replaced, so no old handler stays on it
	for _, name in { S.Name, S.PointName } do
		local old = seat:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	-- the prompt's point, above the seat's top (the prompt's line of sight runs to its parent's position)
	local point = Instance.new("Attachment")
	point.Name = S.PointName
	point.Position = Vector3.new(0, seat.Size.Y / 2 + S.PromptHeight, 0)
	point.Parent = seat
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = S.Name
	prompt.ActionText = S.ActionText
	prompt.HoldDuration = S.HoldDuration
	prompt.MaxActivationDistance = S.Distance
	prompt.RequiresLineOfSight = S.LineOfSight
	prompt.Enabled = SeatPrompt.shown(seat)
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
		seat:GetPropertyChangedSignal("Disabled"):Connect(function()
			refresh(seat)
		end),
		-- out of the place (refresh: Parent is nil) or out of its root (no prompt)
		seat.AncestryChanged:Connect(function()
			local entry = prompts[seat]
			if entry and not seat:IsDescendantOf(entry.root) then
				drop(seat)
			else
				refresh(seat)
			end
		end),
	}
	prompt.Parent = point
	prompts[seat] = { prompt = prompt, point = point, root = root, conns = conns }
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

-- a reservation changed: just that seat's prompt (a Claims key that is no seat with a prompt is not ours)
Claims.watch(function(key)
	if prompts[key] then
		local ok, err = pcall(refresh, key)
		if not ok then
			warn("SeatPrompts: " .. tostring(err))
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastPress[player] = nil
end)

-- the roots' swaps alone: a root (a rebuild, a swap, a backup swapped back in) that is a new instance is scanned
local function pass()
	local changed, swapped = {}, false
	for i, path in S.Roots do
		local inst = find(workspace, path)
		if not roots[i] or roots[i].inst ~= inst then
			track(i, inst)
			swapped = true
			if inst then
				table.insert(changed, inst)
			end
		end
	end
	-- seats under a root no longer current lose their prompts first, so a seat a new root took over is given one
	-- again below
	if swapped then
		for seat, entry in table.clone(prompts) do
			if not isRoot(entry.root) then
				drop(seat)
			end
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
