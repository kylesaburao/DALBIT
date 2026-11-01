--!strict
-- The house life's table jobs (6b3, contract C6; docs/detail-notes/6b/interfaces.md "6b3"): the runtime of
-- FoodBus.postJob and FoodBus.JobDone, the walk to a job's spot, and what a server holds on one. The pure part (the
-- party key, one open job per (kind, key, spot), the payload, the warnings' rate limit) is TableJobs; the route
-- (straight to the table, or a fetch at the pickup first for SwapGrate and ReplaceWater, and what is held when) is
-- Staff's.
--
-- Post (FoodBus.postJob(kind, key, spotId?, opts?) -> id?): the table is found by a seat at it (the spot's Seat, any
-- spot's Seat at that key, else a seat group's seat whose FoodBus.placeOf or keyOf key is key), and its area, floor and
-- ride-along as an order from that seat gets (Food.orderAt). Posted in the area where some server covers it (Food.served),
-- else, for a job that does not fetch, on a ride-along floor whose ride-along area some server covers, in
-- Kit.Food.Kitchen.RideZone with the floor to ride to (as a CHECK); else nil (the food side warns). The job's table is
-- S.visitGroup[party] (LifeStaff.jobGroup finds it there) and its key and spot S.tableJobs[party], both cleared when it
-- is finished, as FoodBus.JobDone fires { kind, key, spot, id }.
-- The walk: to the table as an Order's (LifeStaff.serverWant), its standing points nearest the spot first and facing
-- it (LifeJobs.spotAt: the spot's Pivot); a spot not found walks to the table as a whole, warned (rate-limited).
-- Held things: LifeJobs.holdStep(s) gives a server the prop of what Staff.held says it holds (Kit.Npc.JobProps[kind],
-- Fresh or Used), blocks welded to its grip hand (Kit.Food.Eat.GripPart) in a Model named LifeJobs.NAME.Prop under its
-- body, so it goes with the body; the prop is replaced when what it holds changes and removed when it holds nothing.
--
--   LifeJobs.SPOT                  -- C1's spot names (the owner is the food side's Spots and TableItems; not on this
--                                  -- branch yet): Folder (Workspace.<Kit.Food.Eat.WorkspaceFolder>.Spots), Pivot, Seat
--   LifeJobs.NAME.Prop             -- the held prop's Model name
--   LifeJobs.postJob(kind, key, spotId?, opts?) -> id?  -- FoodBus.postJob
--   LifeJobs.spotAt(job) -> Vector3?  -- a table job's spot position, or nil (no spot, or not a table job)
--   LifeJobs.holdStep(s)           -- a server's held prop, after its machine's update
--   LifeJobs.init(), LifeJobs.teardown() -- FoodBus.postJob filled, and cleared
-- Kit values: Kit.Npc (JobProps, Priority.Party, JobWarnGap), Kit.Food.Eat (WorkspaceFolder, GripPart),
-- Kit.Food.Kitchen.RideZone.
-- Mirror of studio/npc/LifeJobs.luau in the project folder.

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local Food = require(DalbitNpcs.LifeFood) :: any
local TableJobs = require(DalbitNpcs.TableJobs) :: any

local Kit, Service, Staff, FoodBus = D.Kit, D.Service, D.Staff, D.FoodBus
local C = Kit.Npc
local EAT = Kit.Food.Eat

type Staffer = any

local LifeJobs = {}

-- C1's names for the spots the food side publishes (Spots.ATTR, TableItems' folder); read here until its modules land
LifeJobs.SPOT = table.freeze({ Folder = "Spots", Pivot = "Pivot", Seat = "Seat" })
LifeJobs.NAME = table.freeze({ Prop = "JobProp" })
-- Staff.held's phases, by Kit.Npc.JobProps' keys
local PHASE = table.freeze({ Fresh = "Fresh", Used = "Used" })

local function warnDue(reason: string): boolean
	return TableJobs.warnDue(S.jobWarned, reason, os.clock(), C.JobWarnGap)
end

-- the folder of a table's spots, or nil
local function spotsOf(key: string): Instance?
	local root = workspace:FindFirstChild(EAT.WorkspaceFolder)
	local spots = root and root:FindFirstChild(LifeJobs.SPOT.Folder)
	return spots and spots:FindFirstChild(key)
end

local function seatOfSpot(spot: Instance?): Instance?
	local link = spot and spot:FindFirstChild(LifeJobs.SPOT.Seat)
	if link ~= nil and link:IsA("ObjectValue") and link.Value ~= nil and link.Value:IsA("Seat") then
		return link.Value
	end
	return nil
end

-- the seat group's seat whose table key (FoodBus.placeOf's, else keyOf's) is key
local function groupSeat(key: string): Instance?
	for _, g in S.groups do
		local seat = g.seats[1]
		if seat ~= nil then
			local at = if FoodBus.placeOf then (FoodBus.placeOf :: any)(seat) else nil
			if at == nil and FoodBus.keyOf then
				at = (FoodBus.keyOf :: any)(seat)
			end
			if at == key then
				return seat
			end
		end
	end
	return nil
end

-- a seat at the table with key: the spot's own, any of its spots', else a seat group's
local function seatAt(key: string, spotId: string?): Instance?
	local folder = spotsOf(key)
	local seat = seatOfSpot(if folder and spotId then folder:FindFirstChild(spotId) else nil)
	if seat == nil and folder ~= nil then
		for _, spot in folder:GetChildren() do
			seat = seatOfSpot(spot)
			if seat ~= nil then
				break
			end
		end
	end
	return seat or groupSeat(key)
end

local function postJob(kind: string, key: string, spotId: string?, opts: { priority: number? }?): number?
	if
		type(kind) ~= "string"
		or not Service.TABLE_KINDS[kind]
		or type(key) ~= "string"
		or (spotId ~= nil and type(spotId) ~= "string")
	then
		warn("LifeJobs: postJob refused a job that is not a table job: " .. tostring(kind) .. " at " .. tostring(key))
		return nil
	end
	local seat = seatAt(key, spotId)
	if seat == nil then
		if warnDue("NoSeat:" .. key) then
			warn("LifeJobs: no seat found for table " .. key .. ", so its " .. kind .. " has no area to go to")
		end
		return nil
	end
	local specPlace = if FoodBus.placeOf then select(2, (FoodBus.placeOf :: any)(seat)) else nil
	local g, area, floor, rides = Food.orderAt(seat, specPlace)
	local zone, ride = nil, nil
	if area ~= nil and Food.served[area] then
		zone = area
	elseif rides and not Staff.fetches(kind) then
		zone, ride = Food.FOOD.RideZone, floor
	end
	local party = TableJobs.party(kind, key, spotId)
	local job = TableJobs.post(S.q, {
		kind = kind,
		key = key,
		spot = spotId,
		zone = zone,
		now = os.clock(),
		priority = if opts ~= nil and opts.priority ~= nil then opts.priority else C.Priority.Party,
		ride = ride,
		onDone = function(done: any)
			S.visitGroup[party] = nil
			S.tableJobs[party] = nil
			FoodBus.JobDone:Fire(done)
		end,
	})
	if job == nil then
		return nil
	end
	S.visitGroup[party] = g
	S.tableJobs[party] = { key = key, spot = spotId }
	return job.id
end

function LifeJobs.spotAt(job: any): Vector3?
	local at = job and type(job.party) == "string" and S.tableJobs[job.party]
	if not at or at.spot == nil then
		return nil
	end
	local folder = spotsOf(at.key)
	local spot = folder and folder:FindFirstChild(at.spot)
	local pivot = spot and spot:GetAttribute(LifeJobs.SPOT.Pivot)
	if typeof(pivot) ~= "CFrame" then
		if warnDue("NoSpot:" .. at.key .. TableJobs.SEP .. at.spot) then
			warn(
				"LifeJobs: no spot "
					.. at.spot
					.. " at table "
					.. at.key
					.. ": its "
					.. job.kind
					.. " walks to the table"
			)
		end
		return nil
	end
	return (pivot :: CFrame).Position
end

-- the prop's blocks, welded to the hand (massless, no collision, query or touch), in a Model under the body
local function buildProp(npc: any, pieces: { any }): Model?
	local hand = npc.model:FindFirstChild(EAT.GripPart)
	if hand == nil or not hand:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = LifeJobs.NAME.Prop
	for _, piece in pieces do
		local at = CFrame.new(piece.at[1], piece.at[2], piece.at[3])
		local p = Instance.new("Part")
		p.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
		p.Material = piece.look[1]
		p.Color = piece.look[2]
		p.Transparency = piece.look.Transparency or 0
		p.Reflectance = piece.look.Reflectance or 0
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = hand.CFrame * at
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = p
		weld.C0 = at
		weld.Parent = p
		p.Parent = model
	end
	model.Parent = npc.model
	return model
end

function LifeJobs.holdStep(s: Staffer)
	local kind, used = Staff.held(s.m)
	local pieces = nil
	if kind ~= nil then
		local props = C.JobProps[kind]
		pieces = props and props[if used then PHASE.Used else PHASE.Fresh]
	end
	if pieces == s.propPieces then
		return
	end
	if s.prop ~= nil then
		s.prop:Destroy()
	end
	s.prop, s.propPieces = nil, pieces
	if pieces ~= nil then
		s.prop = buildProp(s.npc, pieces)
		if s.prop == nil and warnDue("NoHand:" .. tostring(s.name)) then
			warn("LifeJobs: " .. tostring(s.name) .. " has no " .. EAT.GripPart .. " to hold its " .. kind .. " in")
		end
	end
end

function LifeJobs.init()
	FoodBus.postJob = postJob
end

function LifeJobs.teardown()
	FoodBus.postJob = nil
end

LifeJobs.postJob = postJob

return LifeJobs
