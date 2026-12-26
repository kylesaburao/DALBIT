--!strict
-- The house life's table jobs (6b3, contract C6; docs/detail-notes/6b/interfaces.md "6b3"): the runtime of
-- FoodBus.postJob and FoodBus.JobDone, the walk to a job's spot, and what a server holds on one. The pure part (the
-- party key, one open job per (kind, key, spot), the payload, the warnings' rate limit) is TableJobs; the route
-- (straight to the table, or a fetch at the pickup first for SwapGrate and ReplaceWater, and what is held when) is
-- Staff's.
--
-- Post (FoodBus.postJob(kind, key, spotId?, opts?) -> id?): the table is found by a seat at it (the spot's Seat, any
-- spot's Seat at that key, else a seat group's seat whose FoodBus.placeOf or keyOf key is key), and its area, floor and
-- ride-along as an order from that seat gets (Food.orderAt). A table with no seat (an Open table, C8) is found by its
-- extent (C1: Spots/<key>'s Pivot, Size and Class Open, the food side's): a group with no seats at its centre, its
-- stands the middle of each side of the box Kit.Npc.ServeGap past the edge (TableJobs.standPoints; a point extent
-- gives four points ServeGap round it), each on the floor below (LifeGeo.snap), and the zone and venue of the seat
-- group nearest it on its floor; with neither a seat nor an extent, or no seat group on its floor, it is warned
-- (rate-limited) and not posted. LifeStaff.serverWant walks to the stands as to a seat's approaches.
-- Posted in the area where some server covers it (Food.served),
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
--   LifeJobs.SPOT                  -- C1's spot names, read from their owners: Folder (Kit.Food.Hand.SpotsFolder,
--                                  -- under Workspace.<Kit.Food.Eat.WorkspaceFolder>), Pivot, Seat, Size and Class
--                                  -- (Spots.ATTR)
--   LifeJobs.MODULE.Spots          -- the name of ReplicatedStorage.<Kit.Food.Menu.Folder>.Spots, C1's names
--   LifeJobs.NAME.Prop             -- the held prop's Model name
--   LifeJobs.postJob(kind, key, spotId?, opts?) -> id?  -- FoodBus.postJob: resolve, then postAt firing FoodBus.JobDone;
--                                  -- refuses the house's own kinds (CollectEmpties, LifeTidy's)
--   LifeJobs.resolve(kind, key, spotId?) -> Placing?  -- where the job goes: { group, zone (nil: nobody covers the
--                                  -- table), ride }; nil, warned (rate-limited), for a table with no seat or extent
--   LifeJobs.postAt(kind, key, spotId?, at, priority, onDone) -> id?  -- posts (or keeps) the job there; onDone(done,
--                                  -- taker) as it is finished (taker: the job's Staff id, a server's record); nil when
--                                  -- at.zone is nil
--   LifeJobs.dropJob(kind, key, spotId?)  -- an open job off the queue (its taker turns back), its table forgotten
--   LifeJobs.spotAt(job) -> Vector3?  -- a table job's spot position, or nil (no spot, or not a table job)
--   LifeJobs.holdStep(s, acted)    -- a server's held prop and its trays, after its machine's update (acted: the job it
--                                  -- was acting on before that update; a Carry's that ended sets its trays down)
--   LifeJobs.holdsTrays(s)         -- whether a server's hand holds any tray
--   LifeJobs.trayOps               -- TrayCarry's Ops (S.trayOps from init): FoodBus.trayFor and setDown in a pcall,
--                                  -- a tray's measure, its placing (the whole Model pivoted so its board sits at the
--                                  -- hand's hold or at its rise on the board below), the stack's weld, the rack's
--                                  -- holder (a Model named LifeJobs.NAME.TrayStack), the grip
--   LifeJobs.init(), LifeJobs.teardown() -- FoodBus.postJob and dropJob filled, and cleared; a player's trays started
--                                  -- and stopped with them (LifeHands)
-- Trays (item 42, the visible tray; TrayCarry has the rules): a server carries each Carry's trays (FoodBus.trayFor's)
-- from its pickup to the table and a Lift's from the pass to the service car, the bottom board welded at the grip hand
-- at Kit.Npc.TrayHold by the same weld as a prop's blocks (weldAt), every further tray stacked on the one below on that
-- one weld point (Kit.Npc.TrayStackGap clear of the pieces on the tray below now, measured part by part in its board's
-- frame each time the hand re-stacks; never more than Kit.Npc.TrayRiseMax), held by the one-handed CarryTray animation.
-- Every tray is pivoted whole to where its weld holds it (the bottom board at the hand's Kit.Npc.TrayHold, each one above
-- at its rise) before any weld is made or the trays are parented under the body, so each piece keeps the offset from
-- its board that FoodTray's WeldConstraints gave it where the tray was built.
-- As a Carry's act (TraySetDown) ends, FoodBus.setDown runs once per tray of that ticket, and those emptied trays are
-- destroyed as the server stops acting on that ticket (the same step: TrayCarry's handStep); the trays it still holds
-- are re-stacked.
-- A player's hand (StaffBus.carry, LifeHands) goes through the same Ops: its grip hand and body are LifeHands.holdOf's
-- in place of a server's NPC's.
-- Kit values: Kit.Npc (JobProps, Priority.Party, JobWarnGap, TrayHold, TrayStackGap, TrayRiseMax, ServeGap), Kit.Food.Eat
-- (WorkspaceFolder, GripPart), Kit.Food.Kitchen.RideZone, Kit.Food.Hand.SpotsFolder, Kit.Food.Menu.Folder.
-- Mirror of studio/npc/LifeJobs.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./LifeDeps")
local S = require("./LifeState")
local Food = require("./LifeFood")
local TableJobs = require("./TableJobs")
local TrayCarry = require("./TrayCarry")
local LifeGeo = require("./LifeGeo")
local LifePlaces = require("./LifePlaces")
local LifeHands = require("./LifeHands")
local FoodBus = require("./FoodBus")

local Kit, Service, Staff, Kitchen, HouseRules = D.Kit, D.Service, D.Staff, D.Kitchen, D.HouseRules
local C = Kit.Npc
local EAT = Kit.Food.Eat
local KIND, STATE = Service.KIND, Staff.STATE

type Staffer = any

local LifeJobs = {}

-- where a table job goes (resolve): its table's seat group, the zone it is posted in (nil: nobody covers the table) and
-- the floor its taker rides to first
export type Placing = { group: any, zone: string?, ride: string? }
-- the house's own table jobs (LifeTidy posts them through postAt), refused from FoodBus.postJob
local HOUSE_KINDS: { [string]: boolean } = table.freeze({ [KIND.CollectEmpties] = true })

LifeJobs.MODULE = table.freeze({ Spots = "Spots" })
type SpotsT = typeof(require(ReplicatedStorage.DalbitFood.Spots)) -- a type only, never run
local Spots =
	require(ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder):WaitForChild(LifeJobs.MODULE.Spots)) :: SpotsT
-- C1's names for the spots the food side publishes (Spots.ATTR, TableItems' folder)
LifeJobs.SPOT = table.freeze({
	Folder = Kit.Food.Hand.SpotsFolder,
	Pivot = Spots.ATTR.Pivot,
	Seat = Spots.ATTR.Seat,
	Size = Spots.ATTR.Size,
	Class = Spots.ATTR.Class,
})
LifeJobs.NAME = table.freeze({ Prop = "JobProp", TrayStack = "TrayStack" })
-- Staff.held's phases, by Kit.Npc.JobProps' keys
local PHASE = table.freeze({ Fresh = "Fresh", Used = "Used" })

-- a rate-limited warning (TableJobs.warnDue over S.jobWarned, Kit.Npc.JobWarnGap apart per reason)
local function warnOnce(reason: string, message: string)
	if TableJobs.warnDue(S.jobWarned, reason, os.clock(), C.JobWarnGap) then
		warn(message)
	end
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
			local placeOf, keyOf = FoodBus.placeOf, FoodBus.keyOf
			local at = if placeOf ~= nil then placeOf(seat) else nil
			if at == nil and keyOf ~= nil then
				at = keyOf(seat)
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

-- a world point from a TableJobs.Point
local function toVector(p: any): any
	return Vector3.new(p.x, p.y, p.z)
end

-- the seat group nearest at (flat distance) on at's floor (LifeGeo.floorAt), or nil when none is on it
local function nearestGroup(at: any): any
	local floor = LifeGeo.floorAt(at)
	local best, bestD = nil, math.huge
	for _, g in S.groups do
		if LifeGeo.floorAt(g.centre) == floor then
			local d = LifeGeo.flat(g.centre - at).Magnitude
			if d < bestD then
				best, bestD = g, d
			end
		end
	end
	return best
end

-- an Open table's group from its extent (C1): no seats, its stands round the box on the floor, centred on the floor
-- below its middle, in the zone and venue of the nearest seat group on its floor; nil and why when it has none
local function openGroup(key: string): (any, string?)
	local folder = spotsOf(key)
	if folder == nil or folder:GetAttribute(LifeJobs.SPOT.Class) ~= Spots.CLASS.Open then
		return nil, "neither a seat nor an Open extent"
	end
	local pivot, size = folder:GetAttribute(LifeJobs.SPOT.Pivot), folder:GetAttribute(LifeJobs.SPOT.Size)
	if typeof(pivot) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return nil, "an Open extent with no Pivot or Size"
	end
	local c, right, look = pivot.Position, pivot.RightVector, pivot.LookVector
	local stands: { any } = {}
	for _, p in
		TableJobs.standPoints(
			{ x = c.X, y = c.Y, z = c.Z },
			{ x = right.X, z = right.Z },
			{ x = look.X, z = look.Z },
			size.X / 2,
			size.Z / 2,
			C.ServeGap
		)
	do
		local floorPoint: any = LifeGeo.snap(toVector(p))
		table.insert(stands, floorPoint)
	end
	local centre = toVector({ x = c.X, y = stands[1].Y, z = c.Z })
	local near = nearestGroup(centre)
	if near == nil then
		return nil, "an Open extent with no seat group on its floor to take a service area from"
	end
	return { seats = {}, stands = stands, centre = centre, venue = near.venue, zone = near.zone, key = key }, nil
end

-- the table a job at key goes to: its group, service area, floor and whether its trays ride along, from a seat at it
-- (Food.orderAt) else from its Open extent (openGroup); nil and why when it has neither
local function tableOf(key: string, spotId: string?): (any, string?, string?, any, string?)
	local seat = seatAt(key, spotId)
	if seat ~= nil then
		local placeOf = FoodBus.placeOf
		local specPlace = if placeOf ~= nil then select(2, placeOf(seat)) else nil
		local g, area, floor, rides = Food.orderAt(seat, specPlace)
		return g, area, floor, rides, nil
	end
	local g, why = openGroup(key)
	if g == nil then
		return nil, nil, nil, nil, why
	end
	local _, y = LifeGeo.planOf(g.centre)
	local floor = LifePlaces.foodFloor(g)
	local rides = select(2, Kitchen.ride(Food.FOOD, floor)) and Food.served[Food.FOOD.RideZone]
	return g, HouseRules.area(g.zone, y, C), floor, rides, nil
end

-- where a job of kind at key goes: its table's group, and the zone and ride-along floor it is posted in (as an order
-- there: the table's area where some server covers it, else for a job that does not fetch the ride-along area with the
-- floor to ride to); nil, warned (rate-limited), when the table has neither a seat nor an extent. zone is nil when
-- nobody covers the table
local function resolve(kind: string, key: string, spotId: string?): Placing?
	local g, area, floor, rides, why = tableOf(key, spotId)
	if g == nil then
		warnOnce(
			"NoSeat:" .. key,
			"LifeJobs: table " .. key .. " has " .. tostring(why) .. ", so its " .. kind .. " has no area to go to"
		)
		return nil
	end
	local zone, ride = nil, nil
	if area ~= nil and Food.served[area] then
		zone = area
	elseif rides and not Staff.fetches(kind) then
		zone, ride = Food.FOOD.RideZone, floor
	end
	return { group = g, zone = zone, ride = ride }
end

-- posts (or keeps) the table job at the place resolve gave; onDone(done, taker) runs as it is finished, after its
-- table and spot are forgotten. The job's id, or nil when nobody covers the table (at.zone nil)
local function postAt(
	kind: string,
	key: string,
	spotId: string?,
	at: Placing,
	priority: number,
	onDone: (TableJobs.Done, any?) -> ()
): number?
	local party = TableJobs.party(kind, key, spotId)
	local job = TableJobs.post(S.q, {
		kind = kind,
		key = key,
		spot = spotId,
		zone = at.zone,
		now = os.clock(),
		priority = priority,
		ride = at.ride,
		onDone = function(done: TableJobs.Done, taker: any?)
			S.visitGroup[party] = nil
			S.tableJobs[party] = nil
			onDone(done, taker)
		end,
	})
	if job == nil then
		return nil
	end
	S.visitGroup[party] = at.group
	S.tableJobs[party] = { key = key, spot = spotId }
	return job.id
end

-- an open table job taken off the queue (its taker, if any, turns back) and its table and spot forgotten
local function dropJob(kind: string, key: string, spotId: string?)
	local party = TableJobs.party(kind, key, spotId)
	Service.drop(S.q, party)
	S.visitGroup[party] = nil
	S.tableJobs[party] = nil
end

-- FoodBus.JobDone fired for a food server's job as it is finished
-- (a GrillFor an NPC server finished first has its visit: FoodBus.visit, before the job is reported done)
local function fireDone(done: TableJobs.Done, taker: any?)
	local visit = FoodBus.visit
	if done.kind == KIND.GrillFor and visit ~= nil and taker ~= nil and table.find(S.servers, taker) ~= nil then
		visit(done.key)
	end
	FoodBus.JobDone:Fire(done)
end

local function postJob(kind: string, key: string, spotId: string?, opts: { priority: number? }?): number?
	if
		type(kind) ~= "string"
		or not Service.TABLE_KINDS[kind]
		or HOUSE_KINDS[kind]
		or type(key) ~= "string"
		or (spotId ~= nil and type(spotId) ~= "string")
	then
		warn("LifeJobs: postJob refused a job not the food's to post: " .. tostring(kind) .. " at " .. tostring(key))
		return nil
	end
	local at = resolve(kind, key, spotId)
	if at == nil then
		return nil
	end
	local priority = if opts ~= nil and opts.priority ~= nil then opts.priority else C.Priority.Party
	return postAt(kind, key, spotId, at, priority, fireDone)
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
		warnOnce(
			"NoSpot:" .. at.key .. TableJobs.SEP .. at.spot,
			"LifeJobs: no spot " .. at.spot .. " at table " .. at.key .. ": its " .. job.kind .. " walks to the table"
		)
		return nil
	end
	return pivot.Position
end

-- the npc's grip hand (Kit.Food.Eat.GripPart), or nil
local function gripOf(npc: any): any
	local hand = npc.model:FindFirstChild(EAT.GripPart)
	return if hand ~= nil and hand:IsA("BasePart") then hand else nil
end

-- a hand's owner's grip hand and the body its trays go under: a player's (LifeHands.holdOf), else a server's NPC's
local function holdOf(who: any): (any, any)
	if LifeHands.isPlayer(who) then
		return LifeHands.holdOf(who)
	end
	return gripOf(who.npc), who.npc.model
end

-- an offset ({ x, y, z } studs) as a CFrame
local function offset(at: { number }): CFrame
	return CFrame.new(at[1], at[2], at[3])
end

-- part1 held in part0's frame at at ({ x, y, z } studs): a Weld under part1, the one way LifeJobs fixes a held thing (a
-- prop's block at the hand, a tray's board at the hand or on the board below). part1 is put there first (placeBoard for
-- a tray), so the weld moves nothing as it goes live
local function weldAt(part0: any, part1: any, at: { number }): any
	local weld = Instance.new("Weld")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.C0 = offset(at)
	weld.Parent = part1
	return weld
end

-- the whole tray Model pivoted so its board (PrimaryPart) sits at target: every piece moves with it and keeps its
-- offset from the board (its WeldConstraints were made where it was built); nothing moved with no board
local function placeBoard(tray: any, target: CFrame)
	local board = tray.PrimaryPart
	if board == nil then
		return
	end
	tray:PivotTo(target * board.CFrame:ToObjectSpace(tray:GetPivot()))
end

local function newModel(name: string): any
	local model = Instance.new("Model")
	model.Name = name
	return model
end

-- the prop's blocks, welded to the hand (massless, no collision, query or touch), in a Model under the body
local function buildProp(npc: any, pieces: { any }): Model?
	local hand = gripOf(npc)
	if hand == nil then
		return nil
	end
	local model = newModel(LifeJobs.NAME.Prop)
	for _, piece in pieces do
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
		p.CFrame = hand.CFrame * offset(piece.at)
		weldAt(hand, p, piece.at)
		p.Parent = model
	end
	model.Parent = npc.model
	return model
end

-- a part's top over board's centre, along board's up: its centre's height and its box's reach on that axis
local function topOver(board: BasePart, part: BasePart): number
	local rel = board.CFrame:ToObjectSpace(part.CFrame)
	local half = part.Size / 2
	local reach = math.abs(rel.RightVector.Y) * half.X
		+ math.abs(rel.UpVector.Y) * half.Y
		+ math.abs(rel.LookVector.Y) * half.Z
	return rel.Position.Y + reach
end

-- a tray as TrayCarry.Measure: its board's half thickness and the top of every other part under it now (the pieces
-- still on it; a set-down takes a piece's models off the tray), each in the board's own frame; nil with no board
local function measureTray(tray: any): TrayCarry.Measure?
	local board = tray.PrimaryPart
	if board == nil then
		return nil
	end
	local tops = {}
	for _, part in tray:GetDescendants() do
		if part ~= board and part:IsA("BasePart") then
			table.insert(tops, topOver(board, part))
		end
	end
	return { half = board.Size.Y / 2, tops = tops }
end

-- the trays' acts for TrayCarry (its Ops): FoodBus.trayFor and setDown in a pcall, a tray's measure and the stack's and
-- the grip's welds by weldAt
local trayOps: TrayCarry.Ops = {
	fill = function(ticket: any): any
		local fn = FoodBus.trayFor
		if fn == nil then
			return nil
		end
		local ok, got = pcall(fn, ticket)
		if not ok then
			warnOnce(TrayCarry.WHY.NoFood, "LifeJobs: FoodBus.trayFor failed: " .. tostring(got))
			return nil
		end
		return got
	end,
	setDown = function(ticket: any, tray: any): (boolean, Player?)
		local fn = FoodBus.setDown
		if fn == nil then
			warnOnce(TrayCarry.WARN.NotLaid, "LifeJobs: FoodBus.setDown is not filled: the tray keeps its pieces")
			return false, nil
		end
		local ok, laid, diner = pcall(fn, ticket, tray)
		if not ok then
			warnOnce(TrayCarry.WARN.NotLaid, "LifeJobs: FoodBus.setDown failed: " .. tostring(laid))
			return false, nil
		end
		return laid == true, diner
	end,
	measure = measureTray,
	placeHeld = function(who: any, tray: any)
		local hand = holdOf(who)
		if hand ~= nil then
			placeBoard(tray, hand.CFrame * offset(C.TrayHold))
		end
	end,
	placeOn = function(lower: any, upper: any, rise: number)
		local below = lower.PrimaryPart
		if below ~= nil then
			placeBoard(upper, below.CFrame * offset({ 0, rise, 0 }))
		end
	end,
	weld = function(lower: any, upper: any, rise: number): any
		return weldAt(lower.PrimaryPart, upper.PrimaryPart, { 0, rise, 0 })
	end,
	gap = C.TrayStackGap,
	riseMax = C.TrayRiseMax,
	unweld = function(welds: { any })
		for _, weld in welds do
			weld:Destroy()
		end
	end,
	bundle = function(trays: { any }): any
		local holder = newModel(LifeJobs.NAME.TrayStack)
		for _, tray in trays do
			tray.Parent = holder
		end
		holder.PrimaryPart = trays[1].PrimaryPart
		return holder
	end,
	unbundle = function(holder: any, trays: { any })
		for _, tray in trays do
			tray.Parent = nil
		end
		holder:Destroy()
	end,
	grip = function(who: any, trays: { any }): any
		local hand, body = holdOf(who)
		local board = trays[1].PrimaryPart
		if hand == nil or body == nil or board == nil then
			return nil
		end
		local weld = weldAt(hand, board, C.TrayHold)
		for _, tray in trays do
			tray.Parent = body
		end
		return weld
	end,
	loose = function(trays: { any })
		for _, tray in trays do
			tray.Parent = nil
		end
	end,
	destroy = function(tray: any)
		tray:Destroy()
	end,
	warn = warnOnce,
}
LifeJobs.trayOps = trayOps

-- what a server carries now for TrayCarry.handStep: a Carry's tickets from its pickup to the table and while it sets
-- them down, a Lift's from the pass to the service car and while it loads
local function trayStepOf(m: any): any
	local state, job = m.state, m.job
	local lift = job ~= nil and job.kind == KIND.Lift and (state == STATE.ToLift or state == STATE.Acting)
	local carry = state == STATE.ToTable or (state == STATE.Acting and job ~= nil and job.kind == KIND.Carry)
	local jobs = if lift then { job } elseif carry then m.carry else {}
	local tickets = {}
	for _, j in jobs do
		local t = if j.ticket ~= nil then Kitchen.get(S.kitchen, j.ticket) else nil
		if t ~= nil then
			table.insert(tickets, t)
		end
	end
	return { tickets = tickets, lift = lift, atPost = state == STATE.AtPost }
end

-- a server's trays: set down as its Carry's act ends (acted, the job it was acting on before its machine's update),
-- then the hand's step
local function trayStep(s: Staffer, acted: any?)
	if s.trayHand == nil then
		s.trayHand = TrayCarry.newHand()
	end
	if acted ~= nil and acted.kind == KIND.Carry and acted.done and acted.ticket ~= nil then
		TrayCarry.setDown(s.trayHand, acted.ticket, trayOps)
	end
	TrayCarry.handStep(s.trayHand, s, trayStepOf(s.m), S.trays, trayOps)
end

function LifeJobs.holdsTrays(s: Staffer): boolean
	return TrayCarry.holds(s.trayHand)
end

function LifeJobs.holdStep(s: Staffer, acted: any?)
	trayStep(s, acted)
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
		if s.prop == nil then
			warnOnce(
				"NoHand:" .. tostring(s.name),
				"LifeJobs: " .. tostring(s.name) .. " has no " .. EAT.GripPart .. " to hold its " .. kind .. " in"
			)
		end
	end
end

function LifeJobs.init()
	FoodBus.postJob = postJob
	FoodBus.dropJob = dropJob
	S.trayOps = trayOps
	LifeHands.init()
end

-- FoodBus.postJob cleared, every player's hand released, and every tray still in the book destroyed
function LifeJobs.teardown()
	FoodBus.postJob = nil
	FoodBus.dropJob = nil
	LifeHands.teardown()
	TrayCarry.clear(S.trays, trayOps)
end

LifeJobs.postJob = postJob
LifeJobs.resolve = resolve
LifeJobs.postAt = postAt
LifeJobs.dropJob = dropJob

return LifeJobs
