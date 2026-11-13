--!strict
-- The ECLIPSE VIP booths' hold (brief 61 item 32; rules in ReplicatedStorage.DalbitNpcs.VipBooth, values in
-- Kit.VipBooths). A booth with nobody seated in it is held while at least one VIP holder (a Player whose
-- Kit.VipBooths.VipAttribute is true) is in ECLIPSE (Kit.clubPlate: a plate box, the player's root taken into the
-- plate through the building frame, Kit.Building). While a booth is held:
--   - its seats are claimed in Claims with one player hold (HostRules.hold), so NPC parties skip the booth (SeatGroups
--     counts a player hold as taken but not an NPC party's) while SeatPrompts still shows the Sit prompt;
--   - each of its Seats carries the attribute Kit.VipBooths.HeldAttribute (true), which SeatPrompts checks on a press
--     (a player who is neither a VIP holder nor staff is refused) and VipBoothClient reads to label the prompt Reserved.
-- Whoever is already seated stays: a booth with anyone seated, or a seat held by anyone else (an NPC party, a booking),
-- is not held, and the hold releases the moment someone sits or claims. With no VIP holder in the club nothing is held.
-- The booths are the chunk Models named Kit.VipBooths.ChunkPrefix .. x; their Seats are found by their sit prompts
-- (the CollectionService tag Kit.Seats.Name, made by SeatPrompts), so a rebuilt or swapped Building is picked up.
-- Re-evaluated on events: a seat's Occupant or Disabled, a Claims change on a booth seat, a prompt added or removed, a
-- player's VIP attribute, a player leaving; and, for who is in ECLIPSE, on each Kit.Seats.Tick (positions have no event).
-- It also publishes, on ReplicatedStorage.DalbitNpcs, the attribute names and Reserved text the client reads
-- (VipBooth.Names). Destroying this script frees every seat it holds.
-- Mirror of studio/npc/VipBooths.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local DalbitNpcs = script.Parent
local Claims = require(DalbitNpcs.Claims)
local HostRules = require(DalbitNpcs.HostRules)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)

local npcShared = ReplicatedStorage.DalbitNpcs
local VipBooth = require(npcShared.VipBooth)

local V = Kit.VipBooths
local STAFF = Kit.Atmosphere.Staff.attribute
local WARN = "VipBooths: "

type Booth = { seats: { [Seat]: boolean }, owner: { [string]: any }, held: boolean, queued: boolean }

local session = Scope.new()
local booths: { [Instance]: Booth } = {}
local boothOf: { [Seat]: Booth } = {}
local watches: { [Seat]: Scope.Scope } = {} -- a registered seat's property watches
local vipInClub = false

-- a world point in the plate's terms (plan x, y, z), as the club's plate box is
local function toPlate(v: Vector3): VipBooth.Point
	local x, y, z = BuildingFrame.toPlate(Kit.Building, v)
	return { X = x, Y = y, Z = z }
end
local boxMin, boxMax = Kit.clubPlate()

-- the booth chunk a seat is in (the nearest ancestor named with the prefix), or nil
local function chunkOf(seat: Instance): Instance?
	local node = seat.Parent
	while node ~= nil and node ~= workspace do
		if string.sub(node.Name, 1, #V.ChunkPrefix) == V.ChunkPrefix then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function evaluate(booth: Booth)
	booth.queued = false
	local views: { VipBooth.Seat } = {}
	for seat in booth.seats do
		local owner = Claims.owner(seat)
		table.insert(views, {
			occupied = seat.Occupant ~= nil,
			disabled = seat.Disabled,
			owner = owner,
			ours = owner == booth.owner,
		})
	end
	local held = VipBooth.held(views, vipInClub)
	booth.held = held
	for seat in booth.seats do
		if held then
			Claims.claim(seat, booth.owner)
		else
			Claims.release(seat, booth.owner)
		end
		local mark = if held then true else nil
		if seat:GetAttribute(V.HeldAttribute) ~= mark then
			seat:SetAttribute(V.HeldAttribute, mark)
		end
	end
end

-- one evaluation per booth per frame, however many events arrive
local function queue(booth: Booth)
	if booth.queued then
		return
	end
	booth.queued = true
	task.defer(function()
		local ok, err = pcall(function()
			evaluate(booth)
		end)
		if not ok then
			booth.queued = false
			warn(WARN .. "booth hold: " .. tostring(err))
		end
	end)
end

local function queueAll()
	for _, booth in booths do
		queue(booth)
	end
end

local function forget(seat: Seat)
	local booth = boothOf[seat]
	if booth == nil then
		return
	end
	boothOf[seat] = nil
	local own = watches[seat]
	booth.seats[seat] = nil
	watches[seat] = nil
	if own then
		own:clean()
	end
	Claims.release(seat, booth.owner)
	if seat:GetAttribute(V.HeldAttribute) ~= nil then
		seat:SetAttribute(V.HeldAttribute, nil)
	end
	queue(booth)
end

local function register(seat: Seat)
	local chunk = chunkOf(seat)
	if chunk == nil or boothOf[seat] ~= nil then
		return
	end
	local booth = booths[chunk]
	if booth == nil then
		booth = { seats = {}, owner = HostRules.hold(V.HoldKind, nil), held = false, queued = false }
		booths[chunk] = booth
	end
	local own = Scope.new()
	own:add(seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		queue(booth)
	end))
	own:add(seat:GetPropertyChangedSignal("Disabled"):Connect(function()
		queue(booth)
	end))
	booth.seats[seat] = true
	watches[seat] = own
	boothOf[seat] = booth
	queue(booth)
end

-- a sit prompt's seat: the prompt sits on an Attachment in the Seat
local function seatOfPrompt(prompt: Instance): Seat?
	local seat = if prompt.Parent ~= nil then prompt.Parent.Parent else nil
	if seat ~= nil and seat:IsA("Seat") then
		return seat
	end
	return nil
end

local function isVip(player: Player): boolean
	return player:GetAttribute(V.VipAttribute) == true
end

-- whether some VIP holder stands in ECLIPSE now
local function scan(): boolean
	local people: { VipBooth.Person } = {}
	for _, player in Players:GetPlayers() do
		local root = if player.Character ~= nil then player.Character:FindFirstChild(Kit.Food.Hand.Root) else nil
		local inClub = root ~= nil
			and root:IsA("BasePart")
			and VipBooth.inBox(toPlate((root :: BasePart).Position), boxMin, boxMax)
		table.insert(people, { vip = isVip(player), inClub = inClub })
	end
	return VipBooth.vipInClub(people)
end

local function rescan()
	local now = scan()
	if now ~= vipInClub then
		vipInClub = now
		queueAll()
	end
end

-- the names and text the client reads
npcShared:SetAttribute(VipBooth.Names.VipHeldName, V.HeldAttribute)
npcShared:SetAttribute(VipBooth.Names.VipPassName, V.VipAttribute)
npcShared:SetAttribute(VipBooth.Names.StaffPassName, STAFF)
npcShared:SetAttribute(VipBooth.Names.ReservedText, V.Reserved)

session:add(CollectionService:GetInstanceAddedSignal(Kit.Seats.Name):Connect(function(prompt: Instance)
	local seat = seatOfPrompt(prompt)
	if seat ~= nil then
		register(seat)
	end
end))
session:add(CollectionService:GetInstanceRemovedSignal(Kit.Seats.Name):Connect(function(prompt: Instance)
	local seat = seatOfPrompt(prompt)
	if seat ~= nil then
		forget(seat)
	end
end))
for _, prompt in CollectionService:GetTagged(Kit.Seats.Name) do
	local seat = seatOfPrompt(prompt)
	if seat ~= nil then
		register(seat)
	end
end

session:add(Claims.watch(function(key)
	local booth = boothOf[key]
	if booth ~= nil then
		queue(booth)
	end
end))

local function watchPlayer(player: Player)
	session:add(player:GetAttributeChangedSignal(V.VipAttribute):Connect(rescan))
	rescan()
end
session:add(Players.PlayerAdded:Connect(watchPlayer))
session:add(Players.PlayerRemoving:Connect(function()
	task.defer(rescan)
end))
for _, player in Players:GetPlayers() do
	watchPlayer(player)
end

local alive = true
session:add(script.Destroying:Connect(function()
	alive = false
	vipInClub = false
	for _, booth in booths do
		evaluate(booth)
	end
	for seat in table.clone(boothOf) do
		forget(seat)
	end
	session:clean()
end))

while alive do
	local ok, err = pcall(function()
		rescan()
	end)
	if not ok then
		warn(WARN .. "scan: " .. tostring(err))
	end
	task.wait(Kit.Seats.Tick)
end
