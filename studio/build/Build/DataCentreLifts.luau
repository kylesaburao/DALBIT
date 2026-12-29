--!strict
-- House core on its original plate bearing and a separate stair-side shuttle
-- on the upper grid. LiftBanks owns all live leaves, cars and controls.
-- The parent is Building.DataCentre.Lifts, before Build.onFrame.
local N = require("./DataCentreNative")
local Core = require("./Core")
local Circulation = require("./Circulation")
local Walls = require("./Walls")

local Kit = N.Kit
local L, data, plan, detail = Kit.Lifts, Kit.DataCentre, Kit.Plan, Kit.Detail
local Lifts = {}

-- Carry the door head joint around every corner. An independent door cut
-- would leave a short strip on the opening face alone.
local function wallBands(floor: number, foot: number, top: number): { { number } }
	local head = floor + plan.DOOR_H
	local bands = Walls.bands(floor, head, foot, head)
	local above = Kit.bands(head, top)
	for _, band in above do
		band[3] = -bands[#bands][3]
		table.insert(bands, band)
	end
	return bands
end

-- The lower core is closed architecture, including its rear service and
-- fire doors. The kitchen bank has no landing here.
local function plinth(parent: Instance, bottom: number, top: number)
	local shell, flush = Kit.chunk("CorePlinth")
	local r, wall = plan.CORE, plan.CORE_WALL
	local rear = { axis = "x", a0 = r[1], a1 = r[3], c0 = r[4] - wall, c1 = r[4] }
	local service, fire = L.Service.Doors.north, plan.FIRE_DOOR_LOWER
	local head = bottom + plan.DOOR_H
	local bands = wallBands(bottom, bottom, top)
	local concrete = Kit.Palette.Concrete
	Walls.wall(shell, "Rear", rear, bottom, top, concrete, {
		{ service[1], service[2], bottom, head },
		{ fire[1], fire[2], bottom, head },
	}, bands)
	Walls.door(
		shell,
		L.Service.DoorName,
		"closed",
		rear,
		service[1],
		service[2],
		bottom,
		Kit.Finish.ServiceDoor,
		{ leaves = 2 }
	)
	Walls.door(shell, "FireDoor", "closed", rear, fire[1], fire[2], bottom, Kit.Finish.FireDoor)
	Walls.wall(
		shell,
		"Front",
		{ axis = "x", a0 = r[1], a1 = r[3], c0 = r[2], c1 = r[2] + wall },
		bottom,
		top,
		concrete,
		{},
		bands
	)
	for _, x in { r[1], r[3] - wall } do
		local side = { axis = "y", a0 = r[2] + wall, a1 = rear.c0, c0 = x, c1 = x + wall }
		Walls.wall(shell, "Return", side, bottom, top, concrete, {}, bands)
	end
	Kit.structural(shell)
	flush(parent)
end

local function house(parent: Instance)
	local floor = L.Floors[L.Narae]
	local z = floor.level
	local bottom = z - (data.WalkY - data.MachineY)
	local foot = z - detail.FINISH_T
	local top = bottom + N.Plan.heights.trusses[2] / data.MetresPerStud
	plinth(parent, bottom, foot)
	local core = Core.floor(parent, L.NaraeCore, z, foot, top, wallBands(z, foot, top), {
		south = { plan.CORE_DOOR },
	}, detail.LOWER_LOBBY_SEED, L.Narae)
	Circulation.lobby(core, Kit.LiftHall.Console[L.Narae], { zF = z, plate = { floor.ko, floor.en } })
end

-- Build in the same unturned site coordinates as the bank. Undo the
-- Building's final placement so only the bank's own bearing remains.
local function shuttle(parent: Instance)
	local bank = L.Shuttle
	local d = bank.doors
	local skin = detail.LEAF_T
	local y0, y1 = d.a0 - skin, d.a0 + d.size + skin
	local back = d.face - d.wall - d.depth
	local front = { axis = "y", a0 = y0, a1 = y1, c0 = d.face - d.wall, c1 = d.face }
	local a = d.a0 + (d.size - d.door) / 2
	local top = bank.floors[bank.home].z + plan.LOBBY_H
	local pivot = bank.frame.pivot
	local place = N.cf(0, 0, 0) * CFrame.new(-Kit.world(pivot.x, pivot.y, data.MachineY - Kit.Y0))
	for key, floor in bank.floors do
		local lobby, flush = Kit.chunk(key)
		local z = floor.z
		local high = if key == bank.home then top else bank.floors[bank.home].z
		local metal = Kit.Palette.Stainless
		Kit.box(lobby, "Back", back - skin, y0, z, back, y1, high, metal)
		for _, y in { y0, y1 - skin } do
			Kit.box(lobby, "Side", back, y, z, front.c0, y + skin, high, metal)
		end
		Walls.wall(lobby, "Portal", front, z, high, Kit.Finish.LobbyWall, { { a, a + d.door, z, z + d.height } })
		if key == bank.home then
			Kit.box(lobby, "Cap", back - skin, y0, top, d.face, y1, top + skin, metal)
		end
		Kit.structural(lobby)
		Walls.door(lobby, L.DoorName, "closed", front, a, a + d.door, z, Kit.Finish.LiftDoorDark, {
			leaves = 2,
			h = d.height,
			seam = L.Seam,
		})
		lobby:PivotTo(place * lobby:GetPivot())
		flush(parent)
	end
end

function Lifts.build(parent: Instance)
	house(parent)
	shuttle(parent)
end

return table.freeze(Lifts)
