--!strict
-- Edit survey of the saved installation. Partition whole siblings by
-- identity. Only the listed items move. West bearing, hall, landing, hoist
-- and envelope keep their original ancestors and transforms.
local N = require("./ResidenceNative")
local Art = require("./ResidenceArt")
local Shell = require("./ResidenceShell")
local Ceilings = require("./ResidenceCeilings")
local Lights = require("./ResidenceLights")
local Gallery = require("./ResidenceGallery")
local Print = require("./ResidenceGalleryPlan")
local Rooms = require("./ResidenceRooms")
local Door = require("../ResidenceDoor")
local Snapshot = require("../Snapshot")
local K = N.Kit
local NAME = table.freeze({
	frame = "Frame",
	steps = "Steps",
	art = "Art",
	floor = "Floor",
	shell = "Shell",
	envelope = "Envelope",
	facade = "Facade",
	services = "Services",
	detail = "Detail",
	lighting = "Lighting",
	gallery = "Gallery",
	ceilings = "Ceilings",
	doors = "Doors",
	joinery = "Joinery",
	social = "Social",
	private = "Private",
	group = "Fitout",
	ceiling = "GalleryCeiling",
	hoist = Rooms.byId.H01.id,
	core = K.Residence.Core,
	endPanel = "StoneField",
	slab = "FloorSlab",
	pit = "PitBed",
})
-- Part and structural lock counts in the owner's Edit survey.
local BASELINE: { [string]: { number } } = table.freeze({
	[NAME.frame] = { 310, 310 },
	[NAME.core] = { 454, 417 },
	[NAME.steps] = { 368, 368 },
	[NAME.shell] = { 1396, 1396 },
	[NAME.art] = { 5918, 48 },
	[NAME.private] = { 3134, 127 },
	[NAME.social] = { 2681, 0 },
	[NAME.services] = { 1086, 2 },
	[NAME.detail] = { 11682, 2659 },
	[NAME.doors] = { 2143, 0 },
	[NAME.facade] = { 240, 240 },
	[NAME.joinery] = { 8951, 0 },
})
local JOINERY: { [string]: number } =
	table.freeze({ Promenade = 2358, Perimeter = 1801, Suites = 1705, Entertaining = 2225, Amenities = 862 })

-- Non-overlapping world-space Snapshot rows measured in MOONLIGHT Edit.
-- Counts here include lights. Require exact geometry before staging.
local SAVED: { [string]: { number } } = table.freeze({
	[NAME.frame] = { 310, 973394653 },
	[NAME.core] = { 454, 726575950 },
	[NAME.steps] = { 368, 786931074 },
	[NAME.shell] = { 1396, 396810159 },
	[NAME.private] = { 3173, 189899333 },
	[NAME.social] = { 2745, 952868578 },
	[NAME.services] = { 1138, 62948932 },
	[NAME.doors] = { 2143, 58062174 },
	[NAME.facade] = { 240, 543645097 },
	["Art/Opening"] = { 1303, 263574862 },
	["Art/November"] = { 1011, 80390447 },
	["Art/Concert"] = { 943, 397387211 },
	["Art/MountainHemlock"] = { 279, 387604756 },
	["Art/SitkaSpruce"] = { 348, 730753345 },
	["Art/WesternRedcedar"] = { 309, 122350150 },
	["Art/DouglasFir"] = { 298, 369941053 },
	["Art/Commuter"] = { 848, 894371616 },
	["Art/Promenade"] = { 653, 724647193 },
	["Detail/Floors"] = { 2659, 624761792 },
	["Detail/Walls"] = { 3306, 893188736 },
	["Detail/Ceilings"] = { 1509, 510395648 },
	["Detail/Gallery"] = { 2391, 945120041 },
	["Detail/Courts"] = { 580, 49863483 },
	["Detail/Services"] = { 496, 147601296 },
	["Detail/Lighting"] = { 1072, 333662103 },
	["Joinery/Promenade"] = { 2375, 480284934 },
	["Joinery/Perimeter"] = { 1801, 58194126 },
	["Joinery/Suites"] = { 1705, 738933929 },
	["Joinery/Entertaining"] = { 2225, 763888896 },
	["Joinery/Amenities"] = { 862, 632037832 },
})
local PRINTS: { [string]: boolean } =
	table.freeze({ Dawn = true, Nightfall = true, Equinox = true, Balance = true, Spindle = true, Spool = true })
local EXTERIOR: { [string]: boolean } = table.freeze({ RevealFloor = true, RoofPlate = true })
local CASSETTES: { [string]: number } = table.freeze({
	Housing = 26,
	Silk = 26,
	OakSpine = 8,
	OakSpineCorner = 16,
	Slot = 32,
	SlotCorner = 16,
})
local MATERIAL = table.freeze({ [NAME.pit] = N.P.Concrete, [NAME.slab] = N.P.Concrete, [NAME.endPanel] = N.P.Oak })
local function one(parent: Instance, name: string): Instance
	local found: Instance? = nil
	for _, item in parent:GetChildren() do
		if item.Name == name then
			assert(found == nil, "Residence93: duplicate " .. item:GetFullName())
			found = item
		end
	end
	assert(found ~= nil, "Residence93: missing " .. parent.Name .. "." .. name)
	return found
end

local function inventory(root: Instance)
	local seats, lights, parts, locks = 0, 0, 0, 0
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			if not p.Anchored or p.Locked ~= (p:GetAttribute(K.STRUCTURAL) == true) then
				error("Residence93: anchor/lock " .. p:GetFullName())
			end
			parts += 1
			if p.Locked then
				locks += 1
			end
			if p:IsA("Seat") then
				seats += 1
			end
		elseif p:IsA("Light") then
			lights += 1
		end
	end
	return parts, locks, seats, lights
end

local function signature(residence: Instance)
	for path, expected in SAVED do
		local node = residence
		for _, key in string.split(path, "/") do
			node = one(node, key)
		end
		local last = Snapshot.take(node):match("(count %d+ checksum %d+)\n$")
		assert(last == `count {expected[1]} checksum {expected[2]}`, `Residence93: changed {path} ({last})`)
		task.wait()
	end
end

local function target(residence: Instance)
	local home = one(workspace, K.WorldRoots.Dalbit)
	assert(one(home, K.Residence.Root) == residence, "Residence93: wrong apartment")
end

local function total(rows: string): string
	return assert(string.match(rows, "(%(total%) count %d+ checksum %d+)\n$"), "Residence93: snapshot format")
end

local function edit(root: Instance)
	local service = game:GetService("RunService")
	assert(service:IsStudio() and not service:IsRunning(), "Residence93: Edit only")
	target(root)
end

local function storage(root: Instance, backup: Folder)
	edit(root)
	assert(
		backup:IsA("Folder") and backup.Parent == game:GetService("ServerStorage"),
		"Residence93: ServerStorage backup required"
	)
end

local function checkBaseline(residence: Instance)
	assert(residence.Name == K.Residence.Root and residence:IsA("Folder"), "Residence93: wrong target")
	local seen = 0
	local seats, lights = 0, 0
	for name, expected in BASELINE do
		local group = one(residence, name)
		local parts, locked, s, l = inventory(group)
		assert(
			group:IsA("Folder") and parts == expected[1] and locked == expected[2],
			`Residence93: unexpected {name} ({parts} parts, {locked} locked)`
		)
		lights += l
		seats += s
		seen += 1
	end
	assert(
		#residence:GetChildren() == seen and lights == 577 and seats == 222,
		"Residence93: changed groups, lights or seats"
	)
	local joinery = one(residence, NAME.joinery)
	for name, count in JOINERY do
		assert(inventory(one(joinery, name)) == count, "Residence93: changed joinery " .. name)
	end
	local portals = one(residence, NAME.doors):GetChildren()
	local leaves = 0
	for _, portal in portals do
		assert(portal:IsA("Model") and portal.PrimaryPart ~= nil and portal:HasTag(Door.Tag), portal.Name)
		for _, child in portal:GetChildren() do
			if child:IsA("Model") then
				assert(child.PrimaryPart ~= nil and child:GetAttribute(Door.Travel) ~= nil, child.Name)
				leaves += 1
			end
		end
	end
	assert(#portals == 75 and leaves == 184, "Residence93: changed doors")
end

-- Identity comes from the footprint and height in the residence frame.
-- The submerged support and the top two courses have the same footprint.
local function west(floor: Instance, origin: CFrame): { [string]: BasePart? }
	local r = N.Plan.WestInfill
	local tol = K.Detail.JOINT_TOL * N.MetresPerStud
	local result: { [string]: BasePart? } = {}
	local bearing = N.Plan.SlabBottom + (N.Plan.Arrival - N.Plan.Ring.bottom)
	local finish = K.Detail.FINISH_T * N.MetresPerStud
	local heights = {
		[NAME.pit] = { N.Plan.SlabBottom, bearing },
		[NAME.slab] = { bearing, -finish },
		[NAME.endPanel] = {
			-finish,
			0,
		},
	}
	for _, part in floor:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local pos = origin:PointToObjectSpace(part.Position) * N.MetresPerStud
		if math.abs(pos.X - (r.u0 + r.u1) / 2) > tol or math.abs(-pos.Z - (r.v0 + r.v1) / 2) > tol then
			continue
		end
		local h = assert(heights[part.Name], "Residence93: unexpected west part")
		local size = Vector3.new(r.u1 - r.u0, h[2] - h[1], r.v1 - r.v0)
		local finishStock = MATERIAL[part.Name]
		assert(
			result[part.Name] == nil
				and part.CanCollide
				and part.Locked
				and part.Anchored
				and (part.Size * N.MetresPerStud - size).Magnitude <= tol
				and math.abs(pos.Y - (h[1] + h[2]) / 2) <= tol
				and (part.CFrame.RightVector - origin.RightVector).Magnitude * size.X <= tol
				and (part.CFrame.UpVector - origin.UpVector).Magnitude * size.Y <= tol
				and part.Material == finishStock[1]
				and part.Color == finishStock[2],
			"Residence93: altered west " .. part.Name
		)
		result[part.Name] = part
	end
	for key in heights do
		assert(result[key] ~= nil, "Residence93: missing west " .. key)
	end
	return result
end

export type Survey = { floor: Instance, envelope: Instance, removed: { Instance } }
local function inspect(residence: Instance, origin: CFrame): Survey
	checkBaseline(residence)
	local removed: { Instance } = {}
	local function remove(node: Instance)
		table.insert(removed, node)
	end
	local function keep(parent: Instance, allowed: { [string]: boolean })
		for name in allowed do
			one(parent, name)
		end
		for _, item in parent:GetChildren() do
			if not allowed[item.Name] then
				remove(item)
			end
		end
	end
	local frame = one(residence, NAME.frame)
	one(frame, "GrandHall")
	one(frame, "Columns")
	local floor = one(frame, NAME.floor)
	local infill = west(floor, origin)
	for _, part in floor:GetChildren() do
		if part ~= infill[part.Name] then
			remove(part)
		end
	end
	local shell = one(residence, NAME.shell)
	local envelope = one(shell, NAME.envelope)
	one(shell, Shell.frames)
	remove(one(shell, Shell.partitions))
	remove(one(shell, Shell.chamber))
	assert(#shell:GetChildren() == 4, "Residence93: changed shell")
	local fixed: { [string]: boolean } = {}
	for _, item in envelope:GetChildren() do
		if EXTERIOR[item.Name] then
			fixed[item.Name] = true
		else
			assert(
				item.Name == NAME.ceiling or Rooms.byId[item.Name] ~= nil,
				"Residence93: unknown envelope member " .. item.Name
			)
			remove(item)
		end
	end
	for name in EXTERIOR do
		assert(fixed[name], "Residence93: missing " .. name)
	end
	local promenade = one(one(residence, NAME.art), Art.promenade)
	local count: { [string]: number } = {}
	for _, item in promenade:GetChildren() do
		if CASSETTES[item.Name] then
			assert(item:IsA("BasePart"), item.Name)
			remove(item)
			count[item.Name] = (count[item.Name] or 0) + 1
		end
	end
	for name, n in CASSETTES do
		assert(count[name] == n, "Residence93: changed cassette " .. name)
	end
	for _, key in { NAME.private, NAME.social, NAME.joinery, NAME.doors } do
		remove(one(residence, key))
	end
	local detail = one(residence, NAME.detail)
	local receive = { [NAME.hoist] = true }
	keep(one(residence, NAME.services), receive)
	keep(detail, { [NAME.lighting] = true, [NAME.services] = true, [NAME.ceilings] = true, [NAME.gallery] = true })
	keep(one(detail, NAME.services), receive)
	keep(one(detail, NAME.ceilings), { [Ceilings.coffers] = true })
	keep(one(detail, NAME.lighting), Lights.retained)
	local gallery = one(detail, NAME.gallery)
	local edition = one(gallery, Gallery.edition)
	for _, bay in Print.bays do
		local portrait, inlay = one(gallery, bay.name), one(edition, bay.name)
		if not PRINTS[bay.name] then
			remove(portrait)
			remove(inlay)
		end
	end
	assert(#removed == 381, "Residence93: unexpected number of changed members")
	return { floor = floor, envelope = envelope, removed = removed }
end

-- Project the final total without creating a second apartment. Include
-- individual parts that sit directly under retained frame models.
local function forecast(
	root: Instance,
	stage: Instance,
	old: { removed: { Instance } }
): (string, { [Instance]: Instance })
	local omitted: { [Instance]: boolean } = {}
	for _, node in old.removed do
		omitted[node] = true
	end
	local kept: { [Instance]: Instance } = {}
	local lines = Snapshot.lines(stage)
	task.wait()
	local function visit(parent: Instance)
		for _, item in parent:GetChildren() do
			if omitted[item] then
				continue
			end
			kept[item] = parent
			local line = Snapshot.line(item)
			if line then
				table.insert(lines, line)
			end
			visit(item)
		end
	end
	visit(root)
	table.sort(lines)
	task.wait()
	local sum = Snapshot.sum(table.concat(lines, "\n") .. "\n")
	return `(total) count {#lines} checksum {sum}`, kept
end

return table.freeze({
	one = one,
	total = total,
	edit = edit,
	storage = storage,
	forecast = forecast,
	target = target,
	signature = signature,
	inspect = inspect,
	west = west,
	names = NAME,
	inventory = inventory,
	prints = PRINTS,
})
