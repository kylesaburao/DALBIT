--!strict
-- House core on its original plate bearing and a separate stair-side shuttle
-- on the upper grid. LiftBanks owns all live leaves, cars and controls.
-- The parent is Building.DataCentre.Lifts, before Build.onFrame.
local N = require("./DataCentreNative")
local Fixture = require("./DataCentreLight").Fixture
local Core = require("./Core")
local Circulation = require("./Circulation")
local Walls = require("./Walls")

local Kit = N.Kit
local L, data, plan, detail = Kit.Lifts, Kit.DataCentre, Kit.Plan, Kit.Detail
local DECOR = table.freeze({ decor = true })
local WING = detail.LIFT_FRAME_W
local RELIEF = detail.SIGN_T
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

-- Collection 23, in metres along the house core's own south face. The
-- machine-level lettering belongs to the architecture, above a blind wall.
local function frontage(parent: Instance, bottom: number)
	local front, flush = Kit.chunk("LiftFront")
	local mid = (plan.CORE[1] + plan.CORE[3]) / 2
	local face, scale = plan.CORE[2], data.MetresPerStud
	local walk = N.Plan.walkwayLevels
	local function panel(
		name: string,
		x: number,
		width: number,
		near: number,
		far: number,
		low: number,
		high: number,
		finish: N.Finish
	)
		Kit.box(
			front,
			name,
			mid + (x - width / 2) / scale,
			face - far / scale,
			bottom + low / scale,
			mid + (x + width / 2) / scale,
			face - near / scale,
			bottom + high / scale,
			finish,
			DECOR
		)
	end
	local pitch, width, outer = 0.231, 0.105, 6.961
	local back, nose, crown = 0.041, 0.219, 9.32
	-- Cut only fins reached by the diagonal bridge. The strip at either
	-- guard includes the full projection of a fin past the face.
	local landing = N.Plan.northLanding
	local left = (N.xyz(landing[#landing][1], landing[#landing][2], 0) - mid) * scale
	local right = (N.xyz(landing[#landing - 1][1], landing[#landing - 1][2], 0) - mid) * scale
	local edge = (N.Plan.landing[3] - N.Plan.landing[1] - walk.net) / 2
	local clearance = nose + edge
	local fin, reveal = "OakFin", "Reveal"
	for _, side in { -1, 1 } do
		local guard = if side < 0 then left else right
		local inner, outerEdge = 1.975, 7.175
		local function backing(a: number, b: number, low: number, high: number)
			panel(reveal, side * (a + b) / 2, b - a, 0, back, low, high, N.P.Charcoal)
		end
		-- Recess each continuous diffuser flush with the backing. The oak
		-- masks its face, leaving the light visible only between ribs.
		local function strip(level: number, low: number, high: number)
			local sill, head = level + 3.4865, level + 3.5335
			local a, b = 2.01, 7.14
			backing(inner, outerEdge, low, sill)
			backing(inner, a, sill, head)
			panel("FinStrip", side * (a + b) / 2, b - a, 0, back, sill, head, N.P.Glow)
			backing(b, outerEdge, sill, head)
			backing(inner, outerEdge, head, high)
		end
		strip(0, 0, walk.lowest)
		strip(walk.top, walk.handrail, crown)
		backing(inner, math.abs(guard) - clearance, walk.top, walk.handrail)
		backing(math.abs(guard) + clearance, outerEdge, walk.top, walk.handrail)
		for i = 0, 21 do
			local x = side * (outer - i * pitch)
			if x * side - width / 2 > math.abs(guard) + clearance then
				panel(fin, x, width, back, nose, 0, crown, N.P.Oak)
			else
				local notch = math.abs(x - guard) < clearance + width / 2
				panel(fin, x, width, back, nose, 0, walk.lowest, N.P.Oak)
				panel(fin, x, width, back, nose, if notch then walk.handrail else walk.top, crown, N.P.Oak)
			end
		end
	end
	local depth, fascia = 0.07, 3.9
	local lightFront, lightHead = 0.15, 3.38
	local trim = scale * RELIEF
	local doorWidth = (plan.CORE_DOOR[2] - plan.CORE_DOOR[1]) * scale
	for _, level in { 0, walk.top } do
		local low, high = level + 3.32, level + 4.906
		panel("LiftFascia", 0, fascia, 0, depth, low, high, N.P.Charcoal)
		panel(Fixture.Cove, 0, fascia, depth, lightFront, level + 3.34, level + lightHead, N.P.Glow)
		-- Hood only above the emitting face. Brass cheeks return onto the
		-- oak backing outside the clear opening of the pocket leaves.
		local cap = level + lightHead
		panel("CoveHood", 0, fascia, depth, nose, cap, cap + back, N.P.Grate)
		panel("CoveEdge", 0, fascia, nose, nose + trim, cap, cap + back, N.P.Brass)
		for _, side in { -1, 1 } do
			local x = side * (doorWidth + WING * scale) / 2
			panel("DoorReturn", x, WING * scale, 0, depth, level, low, N.P.Grate)
			panel("Inlay", x, trim, depth, depth + trim, level, low, N.P.Brass)
			panel("LegendEnd", side * (fascia - trim) / 2, trim, depth, lightFront, cap + back, high, N.P.Stainless)
		end
		Circulation.sign(
			front,
			"LiftLegend",
			"x",
			mid,
			face - depth / scale,
			-1,
			bottom + (level + 4.244) / scale,
			3.2 / scale,
			"G U S T     /     L I F T S",
			0.23 / scale
		)
	end
	-- The machine-floor core is blind. The plate identifies the actual
	-- house landing on the walk, clear of the engineering displays.
	local walkStop = L.Shuttle.floors[L.Shuttle.home]
	local stop = L.Floors[L.Narae]
	local legend = string.format("↑  %s  %s    /    %s  %s  %s", walkStop.ko, walkStop.en, L.Narae, stop.ko, stop.en)
	Circulation.sign(
		front,
		"WalkAccess",
		"x",
		mid,
		face,
		-1,
		bottom + plan.AVATAR_H,
		doorWidth / scale - 2 * WING,
		legend,
		detail.FLOOR_SIGN_LINE
	)
	flush(parent)
end

local function house(parent: Instance)
	local floor = L.Floors[L.Narae]
	local z = floor.level
	local bottom = z - (data.WalkY - data.MachineY)
	local foot = z - detail.FINISH_T
	local top = bottom + N.Plan.heights.trusses[2] / data.MetresPerStud
	plinth(parent, bottom, foot)
	frontage(parent, bottom)
	local core = Core.floor(parent, L.NaraeCore, z, foot, top, wallBands(z, foot, top), {
		south = { plan.CORE_DOOR },
	}, detail.LOWER_LOBBY_SEED, L.Narae)
	Circulation.lobby(core, Kit.LiftHall.Console[L.Narae], { zF = z, plate = { floor.ko, floor.en } })
end

-- A fluted oak head above the landing display. The call plate occupies
-- the wider wing. Keep the brass frame clear of the live held strip.
local function portal(lobby: Instance, z: number, high: number, legend: string)
	local d, display = L.Shuttle.doors, L.Display
	local mid = d.a0 + d.size / 2
	local half = d.door / 2 + L.HeldStrip.w + WING / 2
	local head = z + display.z0 + display.h + display.gap
	local plane = d.face + RELIEF / 2
	local left, right = mid - half, mid + half
	local top = head + WING / 2
	Kit.trimRun(lobby, "ShuttleCasing", {
		{ plane, left, z },
		{ plane, left, top },
		{ plane, right, top },
		{ plane, right, z },
	}, { 1, 0, 0 }, WING, RELIEF, N.P.Brass, DECOR)
	local base = head + WING
	local crown = z + plan.LOBBY_H
	local face = d.face + RELIEF
	local endY = d.a0 + d.size
	Kit.box(lobby, "HeadPanel", d.face, d.a0, base, face, endY, crown, N.P.Oak, DECOR)
	local y = mid - half + WING / 2
	local reveal = y - d.a0
	local slots = math.floor(reveal / WING)
	for _, side in { -1, 1 } do
		for i = 1, slots do
			local center = mid + side * (d.door / 2 + L.HeldStrip.w + reveal * (i - 0.5) / slots)
			Kit.box(
				lobby,
				"HeadRib",
				face,
				center - RELIEF / 2,
				base,
				face + RELIEF,
				center + RELIEF / 2,
				crown,
				N.P.Grate,
				DECOR
			)
		end
	end
	if high > crown then
		Kit.box(lobby, "Transom", d.face, d.a0, crown, face, endY, high, N.P.Grate, DECOR)
	end
	Circulation.sign(
		lobby,
		"ShuttleAccess",
		"y",
		mid,
		face,
		1,
		(base + crown) / 2,
		d.door,
		legend,
		detail.SIGN_LINE,
		{ plate = N.P.Charcoal, color = N.P.Ceramic }
	)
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
		-- Standing seams remain inside the reserved envelope at the stair.
		local pitch = d.depth / 3
		for _, y in { y0, y1 - skin } do
			local start = back
			for i = 1, 2 do
				local seam = back + i * pitch - RELIEF / 2
				Kit.box(lobby, "Side", start, y, z, seam, y + skin, high, metal)
				Kit.box(lobby, "Fold", seam, y, z, seam + RELIEF, y + skin, high, N.P.Grate)
				start = seam + RELIEF
			end
			Kit.box(lobby, "Side", start, y, z, front.c0, y + skin, high, metal)
		end
		Walls.wall(lobby, "Portal", front, z, high, Kit.Finish.LobbyWall, { { a, a + d.door, z, z + d.height } })
		if key == bank.home then
			Kit.box(lobby, "Cap", back - skin, y0, top, d.face, y1, top + skin, metal)
		end
		Kit.structural(lobby)
		portal(lobby, z, high, string.format("%s   /   %s  %s", floor.label, floor.ko, floor.en))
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
