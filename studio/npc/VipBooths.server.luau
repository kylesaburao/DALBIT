--!strict
-- The ECLIPSE VIP booths' hold (brief 61 item 32; rules in ReplicatedStorage.DalbitNpcs.VipBooth, values in
-- Kit.VipBooths). A booth with nobody seated in it is held while at least one VIP holder (a Player whose
-- Kit.VipBooths.VipAttribute is true) is in ECLIPSE (Kit.clubPlate: a plate box, the player's root taken into the
-- plate through the building frame, Kit.Building). While a booth is held:
--   - a server contact plate replaces automatic seating until release. Only VIPs and staff may step onto a held seat;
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
local VipSeats = require("./VipSeats")
local Scope = require(ReplicatedStorage.DalbitShared.Scope)

local npcShared = ReplicatedStorage.DalbitNpcs
local VipBooth = require(npcShared.VipBooth)
local PartyNames = require(npcShared.PartyNames)

local V = Kit.VipBooths
local STAFF = Kit.Atmosphere.Staff.attribute
local WARN = "VipBooths: "

type Booth = VipSeats.Booth<Instance, Seat, Instance>
local session = Scope.new()
local registry: VipSeats.Registry<Instance, Seat, Instance> = VipSeats.new()
local booths, boothOf = registry.booths, registry.boothOf
local vipInClub = false
local contacts: { [Seat]: Scope.Scope? } = {}
local exited: { [Player]: number } = {}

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

local function isVip(player: Player): boolean
	return player:GetAttribute(V.VipAttribute) == true
end

local function active(booth: Booth, seat: Seat): boolean
	return VipSeats.contact(registry, booth, seat)
		and seat:GetAttribute(V.HeldAttribute) == true
		and not seat.CanTouch
		and not seat.Disabled
		and seat.Occupant == nil
		and seat:IsDescendantOf(workspace)
end

local function step(seat: Seat, hit: BasePart)
	local character = hit.Parent
	if not character or not character:IsA("Model") then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	if not player or not VipBooth.maySit(true, isVip(player), player:GetAttribute(STAFF) == true) then
		return
	end
	local humanoid = character:FindFirstChildOfClass(PartyNames.Class.Humanoid) :: Humanoid?
	if not humanoid or humanoid.Health <= 0 or humanoid.Sit or humanoid.SeatPart or humanoid.Jump then
		return
	end
	local last = exited[player]
	if last ~= nil and os.clock() - last < 2 * Kit.Seats.Tick then
		return
	end
	local root = humanoid.RootPart
	local limb = humanoid:GetLimb(hit)
	if not root or (limb ~= Enum.Limb.LeftLeg and limb ~= Enum.Limb.RightLeg) then
		return
	end
	-- The contacting leg and the player's centre must both be over this
	-- cushion. A jump out, a hand on the edge or a distant hit cannot sit.
	local pos = seat.CFrame:PointToObjectSpace(root.Position)
	local half = seat.Size / 2
	if
		math.abs(pos.X) <= half.X
		and math.abs(pos.Z) <= half.Z
		and pos.Y >= half.Y
		and pos.Y <= half.Y + Kit.Plan.AVATAR_H
		and humanoid:GetState() ~= Enum.HumanoidStateType.Jumping
		and (humanoid.FloorMaterial ~= Enum.Material.Air or root.AssemblyLinearVelocity.Y <= 0)
	then
		seat:Sit(humanoid)
	end
end

local function contact(booth: Booth, seat: Seat)
	local previous = contacts[seat]
	if not active(booth, seat) then
		if previous ~= nil then
			contacts[seat] = nil
			previous:clean()
		end
		return
	end
	if previous ~= nil then
		return
	end
	local own = Scope.new()
	contacts[seat] = own
	local plate = own:add(Instance.new("Part"))
	plate.Name = "VipSeatContact"
	plate.Anchored = true
	plate.CanCollide = false
	plate.CanQuery = false
	plate.Transparency = 1
	plate.CastShadow = false
	plate.Size = Vector3.new(seat.Size.X, 2 * Kit.Detail.SEAM_W, seat.Size.Z)
	plate.CFrame = seat.CFrame * CFrame.new(0, seat.Size.Y / 2, 0)
	own:add(plate.Touched:Connect(function(hit: BasePart)
		if plate.Parent == seat and active(booth, seat) then
			step(seat, hit)
		end
	end))
	plate.Parent = seat
end

local function apply(booth: Booth, seat: Seat, held: boolean)
	local touch = VipSeats.apply(booth, seat, held, seat.CanTouch)
	if touch ~= seat.CanTouch then
		seat.CanTouch = touch
	end
	local mark = if held then true else nil
	if seat:GetAttribute(V.HeldAttribute) ~= mark then
		seat:SetAttribute(V.HeldAttribute, mark)
	end
	contact(booth, seat)
end

local function evaluate(booth: Booth)
	booth.queued = false
	if not VipSeats.current(registry, booth) then
		return
	end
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
	for seat in booth.seats do
		apply(booth, seat, held)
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
	apply(booth, seat, false)
	VipSeats.forget(registry, seat)
	if VipSeats.current(registry, booth) then
		queue(booth)
	end
end

local function register(seat: Seat, prompt: Instance)
	local chunk = chunkOf(seat)
	if chunk == nil or not seat:IsDescendantOf(workspace) or registry.seatOf[prompt] == seat then
		return
	end
	forget(seat)
	local own = Scope.new()
	local booth = VipSeats.register(registry, chunk, seat, prompt, V.HoldKind, function()
		own:clean()
	end)
	local previous = seat.Occupant
	own:add(seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local model = previous and previous.Parent
		if model and model:IsA("Model") and previous ~= seat.Occupant then
			local player = Players:GetPlayerFromCharacter(model)
			if player and player.Parent == Players then
				exited[player] = os.clock()
			end
		end
		previous = seat.Occupant
		queue(booth)
	end))
	own:add(seat:GetPropertyChangedSignal("Disabled"):Connect(function()
		queue(booth)
	end))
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
		register(seat, prompt)
	end
end))
session:add(CollectionService:GetInstanceRemovedSignal(Kit.Seats.Name):Connect(function(prompt: Instance)
	local seat: Seat? = registry.seatOf[prompt]
	if seat ~= nil then
		forget(seat)
	end
end))
for _, prompt in CollectionService:GetTagged(Kit.Seats.Name) do
	local seat = seatOfPrompt(prompt)
	if seat ~= nil then
		register(seat, prompt)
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
session:add(Players.PlayerRemoving:Connect(function(player)
	exited[player] = nil
	task.defer(rescan)
end))
for _, player in Players:GetPlayers() do
	watchPlayer(player)
end

local alive = true
session:add(script.Destroying:Connect(function()
	alive = false
	session:clean()
	for seat in table.clone(boothOf) do
		forget(seat)
	end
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
