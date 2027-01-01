--!strict
-- Sit on any seat (phase 5q, brief 18 §1 item 4, README section 14 "HOUSE LIFE"): a ProximityPrompt ("Sit") on every
-- Seat under Kit.Seats.Roots (the Building, the ground district, the Seoul development), shown only
-- while the seat is free on mobile. SeatClient disables activation on walk-only clients.
-- On a press the server sits the player there. Values come from Kit.Seats (Kit.Npc for the bench slide, Kit.Lifts
-- for the call panels' tag); the rules are SeatPrompt's (pure, tested offline).
--
-- A seat's prompt (Kit.Seats.Name; the default ProximityPrompt look; RequiresLineOfSight) sits on an Attachment in the
-- seat (Kit.Seats.PointName), Kit.Seats.PromptHeight above the seat's top, so the line the client checks ends above the
-- seat's own furniture and a seat behind a wall shows no prompt. It is Enabled while SeatPrompt.offered: shown (no
-- Occupant, not Disabled and free in Claims, the one registry Life's parties and staff and ClubLife's dancers reserve
-- seats in; any owner hides it, an NPC heading for the seat or a party holding its table, or a player's bench slide,
-- but a player hold (HostRules.isPlayerHold: a table held for a party, an invitee or a booking, brief 29) leaves it shown)
-- and its point not within Kit.Seats.CallClear of a lift call panel's prompt (SeatPrompt.nearCall): a bench under a lift
-- call panel shows no "Sit", so the call always wins its key. The panels are the instances in the Workspace tagged
-- Kit.Lifts.CallTag, each one's point its ProximityPrompt's Attachment (else the panel itself), taken as tagged and
-- dropped as untagged or removed, so panels built after the seats count too.
-- Nothing is polled: an Occupant or Disabled change, a Claims change (Claims.watch) and the seat leaving the place or
-- its root (AncestryChanged) each update just that seat's prompt, a call panel tagged or untagged updates every seat's,
-- and Enabled is written only when it changes. Every Kit.Seats.Tick seconds the script looks only at the roots
-- themselves, for a swap (below).
--
-- A held VIP booth (VipBooths, brief 61 item 32): its seats are player holds in Claims, so the prompt stays shown, and a
-- press by a player who is neither a VIP holder nor staff is refused (VipBooth.maySit). Eligible players sit
-- directly on the requested seat. Slides never enter a VIP hold or a disabled seat.
--
-- A seated player sees no sit prompt (brief 28, the user: "when seated, sit down prompt for other seats should not
-- appear"): each prompt carries the CollectionService tag Kit.Seats.Name, and ReplicatedStorage.DalbitNpcs the attribute
-- NpcNames.Attr.SitPromptName with that name, which ReplicatedStorage.DalbitNpcs.SeatClient hides by on each client.
--
-- A press: the server ignores a player's press within Kit.Seats.Tick of their last, refuses a player already seated
-- (on any seat: stand up first, as the clients show a seated player no prompt), checks that the seat is offered,
-- that the player has a live character within Kit.Seats.Distance + Reach of it and is not mid-slide, that a ray from
-- the player's HumanoidRootPart to the prompt's point hits nothing but the bodies (every character, BODY_FOLDERS)
-- and the seat's own furniture (SeatPrompt.ignore; collidable parts only), then (no yield
-- between the check and the sit) Seat:Sit. A bench seat with no near place to stand (SeatGroups.bench: a booth seat
-- closed by the glass, or a U booth's inner seat, taken from its seating group's end) is sat at its bench's open end
-- and slid along to it with the NPCs' NpcWalk.slide (NpcSlide: Kit.Npc.SlideTime per seat passed), when every seat on
-- the way is empty and unreserved, a player hold counting as free (SeatPrompt.pathFree with HostRules.isPlayerHold);
-- otherwise the player is sat on it directly. The bench lookup's cfg is SeatPrompt.benchCfg(Kit.Npc) (every field
-- NpcWalk and SeatGroups read on that path, PartyMax among them for a joined bench; studio/npc/tests/kit.luau checks
-- the rest); a seat whose bench lookup throws (geometry it cannot resolve) is warned about once and sat on directly
-- from then on. The slide claims its target seat
-- and every seat on the way in Claims (the humanoid as owner) until it ends, so no other prompt and no NPC takes them;
-- a player who jumps off mid-slide is let go where they are.
--
-- A player seated here is a seated player as any other: Life finds seated players by Seat.Occupant on a player's
-- character (its visits and the evictions of NPC parties at players' tables) and ClubLife skips an occupied seat.
-- Only a slide writes Claims.
--
-- Roots and swaps: each root is looked up by its path every Tick; a new instance there (a rebuild or a swap, as Life
-- detects a new Building) is scanned and watched for Seats added later (a swap moves a big root in in chunks). A seat
-- no longer under its root (a swapped-out Building, moved to ServerStorage as a backup) loses its prompt. The script's
-- Seats attribute counts the seats with prompts. Destroying this script removes every prompt.
-- Mirror of studio/npc/SeatPrompts.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local Seoul = require(ServerStorage.DalbitContext.SeoulNames)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local SeatOffers = require(ReplicatedStorage.DalbitShared.SeatOffers)
local VipSeats = require("./VipSeats")
local SeatPrompt = require("./SeatPrompt")
local TowerSeats = require("./TowerSeats")
local SeatGroups = require("./SeatGroups")
local NpcWalk = require("./NpcWalk")
local Claims = require("./Claims")
local HostRules = require("./HostRules")
local session = Scope.new()
local V = Kit.VipBooths
local COUNT = "Seats"
local S = Kit.Seats

-- the NPCs' shared names (the clients' folder, which Rojo maps, holds them)
local npcShared = ReplicatedStorage.DalbitNpcs
local NpcNames = require(npcShared.NpcNames)
local VipBooth = require(npcShared.VipBooth)

-- the Workspace folders of the NPCs' bodies (Life's house, ClubLife's crowd, the street's walkers): left out, with
-- every player's character, when the bench slide looks for room to stand by a seat (NpcWalk.clear)
local BODY_FOLDERS = table.freeze({ NpcNames.Inst.DalbitHouse, Kit.ClubLife.CrowdFolder, Kit.Streets.Folder })

-- the bench slide's values: Kit.Npc's, one table for the whole server (NpcWalk keeps each seat's floor points per cfg)
local cfg = SeatPrompt.benchCfg(Kit.Npc)

-- The tag is published for the VIP booth labels.
npcShared:SetAttribute(NpcNames.Attr.SitPromptName, S.Name)

local alive = true
local roots: { [number]: { inst: Instance?, added: RBXScriptConnection? } } = {} -- index in S.Roots -> { inst, added (its DescendantAdded connection) }
local prompts: {
	[Seat]: {
		root: Instance,
		point: Attachment,
		prompt: ProximityPrompt,
		conns: { RBXScriptConnection },
		restore: TowerSeats.Restore?,
	},
} =
	{} -- seat -> { prompt, root (the instance it was found under), conns }
local count = 0
local sliding: { [Humanoid]: boolean } = {} -- humanoid -> true while it slides
local lastPress: { [Player]: number } = {} -- player -> os.clock() of their last press
local noBench = setmetatable({}, { __mode = "k" }) -- seat -> true once its bench lookup threw: sat on directly
local calls: { [BasePart]: Vector3 } = {} -- lift call panel -> its prompt's point
local callPoints: { Vector3 } = {} -- calls' points, as a list (SeatPrompt.offered)

-- an instance under root by a dotted path ("Dalbit.Building"), or nil
local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function offered(seat: Seat, point: Attachment): boolean
	return SeatPrompt.offered(seat, point.WorldPosition, callPoints, S.CallClear, HostRules.isPlayerHold)
end

local function refresh(seat: Seat)
	local entry = prompts[seat]
	if entry then
		SeatOffers.publish(entry.prompt, offered(seat, entry.point))
	end
end

local function drop(seat: Seat)
	local entry = prompts[seat]
	if not entry then
		return
	end
	prompts[seat] = nil
	noBench[seat] = nil
	count -= 1
	for _, c in entry.conns do
		c:Disconnect()
	end
	entry.point:Destroy()
	if entry.restore ~= nil then
		entry.restore()
	end
end

-- the instances a seat's own furniture group stops at: the Workspace and the roots (a Model is climbed no further)
local function boundaries()
	local out: { [Instance]: boolean } = { [workspace] = true }
	for _, r in roots do
		if r.inst then
			out[r.inst] = true
		end
	end
	return out
end

-- every body (the NPC folders' and every player's character) the slide's room-to-stand check leaves out
local function bodies(): { Instance }
	local out = {}
	for _, name in BODY_FOLDERS do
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

local function heldSeat(seat: Seat): boolean
	return seat:GetAttribute(V.HeldAttribute) == true
end

local function vipClaim(owner: any): boolean
	return VipSeats.isClaim(owner, V.HoldKind)
end

local function slideOpen(owner: any): boolean
	return HostRules.isPlayerHold(owner) and not vipClaim(owner)
end

local function sit(player: Player, seat: Seat, prompt: ProximityPrompt)
	local now = os.clock()
	if lastPress[player] and now - lastPress[player] < S.Tick then
		return
	end
	lastPress[player] = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild(Kit.Food.Hand.Root)
	if
		not humanoid
		or not root
		or not root:IsA("BasePart")
		or humanoid.Health <= 0
		or sliding[humanoid]
		or humanoid.SeatPart ~= nil
	then
		return
	end
	local entry = prompts[seat]
	if
		not entry
		or entry.prompt ~= prompt
		or prompt.Parent ~= entry.point
		or entry.point.Parent ~= seat
		or not seat:IsDescendantOf(entry.root)
		or not entry.root:IsDescendantOf(workspace)
		or not offered(seat, entry.point)
	then
		return
	end
	if not SeatPrompt.within(root.Position, seat.Position, S.Distance + S.Reach) then
		return
	end
	-- a clear line from the player to the prompt's point (the client's line of sight, checked again): nothing but the
	-- bodies and the seat's own furniture between, so a seat behind a wall cannot be sat on from the next room
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = SeatPrompt.ignore(seat, bodies(), boundaries())
	params.RespectCanCollide = true
	local point = entry.point.WorldPosition
	if workspace:Raycast(root.Position, point - root.Position, params) then
		return
	end
	-- A VIP claim cannot be transferred to a slide. Place only on the verified target.
	local held, claimed = heldSeat(seat), vipClaim(Claims.owner(seat))
	if held or claimed then
		local vip = player:GetAttribute(V.VipAttribute) == true
		local staff = player:GetAttribute(Kit.Atmosphere.Staff.attribute) == true
		if held and claimed and VipBooth.maySit(held, vip, staff) and seat.Occupant == nil and not seat.Disabled then
			seat:Sit(humanoid)
		end
		return
	end
	-- a bench seat is taken from its open end (raycasts and box checks only: nothing below yields before the sit)
	local bench = nil
	if not noBench[seat] then
		cfg.FloorExclude = bodies()
		local ok, found = pcall(SeatGroups.bench, seat, cfg, NpcWalk.approaches)
		if ok then
			bench = found
		else
			noBench[seat] = true
			warn(
				"SeatPrompts: bench for " .. seat:GetFullName() .. " (sat on directly from now on): " .. tostring(found)
			)
		end
	end
	local from = if bench and SeatPrompt.pathFree(bench.path, humanoid, slideOpen, heldSeat) then bench.from else seat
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
			NpcWalk.slide({ humanoid = humanoid, cfg = cfg }, from, seat, bench.path)
		end
	end)
	if not fine then
		warn("SeatPrompts: slide to " .. seat:GetFullName() .. ": " .. tostring(err))
	end
	sliding[humanoid] = nil
	Claims.releaseAll(humanoid)
end

local function add(seat: Seat, root: Instance)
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
	local restore = TowerSeats.expose(root, seat, Seoul, Kit.Detail.COPLANAR_SET)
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
	SeatOffers.publish(prompt, offered(seat, point))
	prompt:AddTag(S.Name)
	local conns = {
		prompt.Triggered:Connect(function(player)
			local ok, err = pcall(function()
				sit(player, seat, prompt)
			end)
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
	prompts[seat] = { prompt = prompt, point = point, root = root, conns = conns, restore = restore }
	count += 1
end

-- a root's instance changed: watch the new one (or none) for Seats added later
local function track(i: number, inst: Instance?)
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

local function isRoot(inst: Instance)
	for _, r in roots do
		if r.inst == inst then
			return true
		end
	end
	return false
end

-- a reservation changed: just that seat's prompt (a Claims key that is no seat with a prompt is not ours)
session:add(Claims.watch(function(key)
	if prompts[key] then
		local ok, err = pcall(function()
			refresh(key)
		end)
		if not ok then
			warn("SeatPrompts: " .. tostring(err))
		end
	end
end))

-- a lift call panel's prompt point: its ProximityPrompt's Attachment (as LiftBuild makes it), else the panel
local function callPoint(panel: BasePart): Vector3
	local prompt = panel:FindFirstChildWhichIsA("ProximityPrompt", true)
	local holder = prompt and prompt.Parent
	if holder and holder:IsA("Attachment") then
		return holder.WorldPosition
	end
	return panel.Position
end

-- the panels changed: the list again, and every seat's prompt
local function setCall(panel: BasePart, point: Vector3?)
	if calls[panel] == point then
		return
	end
	if point == nil then
		calls[panel] = nil
	else
		calls[panel] = point
	end
	callPoints = {}
	for _, p in calls do
		table.insert(callPoints, p)
	end
	for seat in prompts do
		refresh(seat)
	end
end

local function callAdded(panel: Instance)
	if alive and panel:IsA("BasePart") and panel:IsDescendantOf(workspace) then
		local ok, err = pcall(function()
			setCall(panel, callPoint(panel))
		end)
		if not ok then
			warn("SeatPrompts: call panel " .. panel:GetFullName() .. ": " .. tostring(err))
		end
	end
end

session:add(CollectionService:GetInstanceAddedSignal(Kit.Lifts.CallTag):Connect(callAdded))
session:add(CollectionService:GetInstanceRemovedSignal(Kit.Lifts.CallTag):Connect(function(panel: Instance)
	if alive and panel:IsA("BasePart") and calls[panel] then
		local ok, err = pcall(function()
			setCall(panel, nil)
		end)
		if not ok then
			warn("SeatPrompts: " .. tostring(err))
		end
	end
end))
for _, panel in CollectionService:GetTagged(Kit.Lifts.CallTag) do
	callAdded(panel)
end

session:add(Players.PlayerRemoving:Connect(function(player: Player)
	lastPress[player] = nil
end))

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
	if script:GetAttribute(COUNT) ~= count then
		script:SetAttribute(COUNT, count)
	end
end

session:add(script.Destroying:Connect(function()
	session:clean()
	alive = false
	for i in roots do
		track(i, nil)
	end
	for seat in table.clone(prompts) do
		drop(seat)
	end
end))

while alive do
	local ok, err = pcall(function()
		pass()
	end)
	if not ok then
		warn("SeatPrompts: " .. tostring(err))
	end
	task.wait(S.Tick)
end
