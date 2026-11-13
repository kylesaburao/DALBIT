-- Offline build of the lifts (studio/lifts/LiftBuild.luau) on build_mock_test's mock of the Roblox API, with the real Kit
-- and Plan: the six passenger cars, the service car (brief 22 B1) and every landing for the floors 150 and 151 (the
-- mock has no context, so no G or 181), then checks on the service car, the displays and the call panels (their LED
-- windows over the buttons, clear of the service doors' heads and staff plates in the built Building), and runs
-- studio/gates/joints.luau (joints and coplanar faces) on Workspace.DalbitLifts, which the Building's gate never sees; and G's
-- landing under Kit.ARRIVAL.Gust, standing in the G hall on Kit.GroundHall.
-- Run from the repo root:
--     python3 studio/lifts/tests/liftbuild.py
-- The driver bundles build_mock_test's sources with this chunk; its arguments are the mock's context table and a chunk
-- returning { Lifts, LiftGeometry, Dispatch, LiftBuild, LiftParts, ServiceBuild, LiftGui, LiftNames, joints } sources. Prints one line per check, the part counts and the gate's report, and
-- errors when a check or the gate fails.
local ctx, SRC = ...
local env, methods, requireModule, kit = ctx.env, ctx.methods, ctx.requireModule, ctx.kit
local srcs = assert(loadstring(SRC))()
local game = env.game
-- the mock's Enum has no FromName: LiftParts looks its font weights and prompt keys up by name, as Roblox's
-- Enum.FontWeight:FromName and Enum.KeyCode:FromName
local function fromName(enum, name)
	return enum[name]
end
rawset(env.Enum.FontWeight, "FromName", fromName)
rawset(env.Enum.KeyCode, "FromName", fromName)
local Kit = requireModule(kit.Kit)

-- ReplicatedStorage.DalbitLifts.LiftGui and LiftNames as Rojo puts them in the place (studio/lifts/client): LiftBuild
-- requires both
local rsLifts = env.Instance.new("Folder")
rsLifts.Name = Kit.Lifts.Folder
rsLifts.Parent = methods.GetService(game, "ReplicatedStorage")
local liftGui = env.Instance.new("ModuleScript")
liftGui.Name = "LiftGui"
rawset(liftGui, "__source", srcs.LiftGui)
liftGui.Parent = rsLifts
local liftNames = env.Instance.new("ModuleScript")
liftNames.Name = "LiftNames"
rawset(liftNames, "__source", srcs.LiftNames)
liftNames.Parent = rsLifts

-- the services LiftBuild reads: CollectionService's AddTag as tags on the mock's instances
local CollectionService = { AddTag = function(_, inst, tag)
	inst.__tags[tag] = true
end }
local services = { GetService = function(_, name)
	if name == "CollectionService" then
		return CollectionService
	end
	return methods.GetService(game, name)
end }
-- each module of studio/lifts once, as Roblox requires it; a sibling by its string path ("./LiftGeometry"), any other
-- module (ReplicatedStorage.DalbitLifts', Kit) as the mock's
local loaded = {}
local load
local function req(m)
	if type(m) == "string" then
		return load(assert(string.match(m, "^%./(%w+)$"), "liftbuild: an unknown require path " .. m))
	end
	return requireModule(m)
end
function load(name: string)
	if loaded[name] == nil then
		local f = assert(loadstring(assert(srcs[name], "liftbuild: no source for " .. name), name))
		-- no script: Lifts returns its pure part
		setfenv(f, setmetatable({ script = nil, game = services, require = req }, { __index = env }))
		loaded[name] = f()
	end
	return loaded[name]
end
local Lifts = load("Lifts")
local LiftBuild = load("LiftBuild")
local Plan, L, D = Kit.Plan, Kit.Lifts, Kit.Detail
local S = L.Service

local passed, failed = 0, {}
local function check(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- the build, as Lifts.start makes it for these floors
local live = { L.LOWER, L.MAIN }
local doors = Lifts.doors(Plan)
local shafts = {}
for i, door in doors do
	shafts[i] = Lifts.shaft(Plan, door, L)
end
local banks = Lifts.banks(Plan, L, live)
local spec = banks[#banks]
assert(spec.service, "liftbuild: no service bank for 150 and 151")
local serviceDoors, serviceShaft = Lifts.serviceDoors(Plan, L), Lifts.serviceShaft(Plan, L)
local built = LiftBuild.build(env.workspace, live, doors, shafts,
	{ floors = spec.floors, doors = serviceDoors, shaft = serviceShaft })
local folder = built.folder
local car = built.service.car

-- a part's plan box { x0, y0, z0, x1, y1, z1 } (its world axis-aligned bounds)
local function bounds(p): { number }
	local c, s, r = p.CFrame.Position, p.Size, p.CFrame
	local function ext(k: string): number
		return math.abs(r.RightVector[k]) * s.X / 2 + math.abs(r.UpVector[k]) * s.Y / 2
			+ math.abs(r.LookVector[k]) * s.Z / 2
	end
	local ex, ey, ez = ext("X"), ext("Y"), ext("Z")
	return { c.X - ex, -(c.Z + ez), c.Y - ey, c.X + ex, -(c.Z - ez), c.Y + ey }
end
local EPS = 1e-6
local function inside(b: { number }, r: { number }, z0: number, z1: number): boolean
	return b[1] >= r[1] - EPS and b[2] >= r[2] - EPS and b[4] <= r[3] + EPS and b[5] <= r[4] + EPS
		and b[3] >= z0 - EPS and b[6] <= z1 + EPS
end
local function parts(model): { any }
	local out = {}
	for _, p in methods.GetDescendants(model) do
		if ctx.BASEPART[p.ClassName] then
			table.insert(out, p)
		end
	end
	return out
end

local z = L.Floors[L.MAIN].z
local zBase, zRoof = z - L.CarFloorT, z + L.CarH + L.CarCeilingT
local carParts = parts(car.model)
local FITTINGS = { Rack = true, Blanket = true, Lamp = true, Bumper = true, CarPanel = true, Button = true }
local function fitting(name: string): boolean
	for prefix in FITTINGS do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

check("the service car stands in SVC_LIFT less the gap, from its floor slab to its roof", function()
	for _, p in carParts do
		assert(inside(bounds(p), serviceShaft.outer, zBase, zRoof), p.Name .. " outside the car's box")
	end
end)

check("its fittings (rack, blankets, lamp, bumper, panel) stand in the cab, inside its walls", function()
	for _, p in carParts do
		if fitting(p.Name) then
			assert(inside(bounds(p), serviceShaft.inner, z - S.Rib.h, zRoof), p.Name .. " outside the cab")
		end
	end
end)

check("a gate per door wall, each with its stiffeners: tagged, rising DoorH + COPLANAR_SET, at its own floors only", function()
	local up = S.DoorH + D.COPLANAR_SET
	local seen = {}
	for _, p in carParts do
		if p.Name == "CarDoor" or p.Name == "GateRib" then
			assert(p.__tags[L.LeafTag], p.Name .. " not tagged " .. L.LeafTag)
			assert(p:GetAttribute("LiftCar") == S.CarName, p.Name .. ": LiftCar")
			assert(p:GetAttribute("LiftFloor") == nil, p.Name .. ": a car's part carries no LiftFloor")
			local slide = p:GetAttribute("LiftSlide")
			assert(math.abs(slide.X) < EPS and math.abs(slide.Z) < EPS and math.abs(slide.Y - up) < EPS,
				p.Name .. " does not rise DoorH + COPLANAR_SET")
			local b = bounds(p)
			local serves = p:GetAttribute("LiftServes")
			-- the north wall's (y over the cab's inner face) meets 150's landing, the west wall's 151's
			local wall = if b[2] >= serviceShaft.inner[4] - EPS then "north" elseif b[4] <= serviceShaft.inner[1] + EPS
				then "west" else "?"
			assert(serves == (if wall == "north" then L.LOWER elseif wall == "west" then L.MAIN else nil),
				p.Name .. " in the " .. wall .. " wall serves " .. tostring(serves))
			seen[serves .. p.Name] = (seen[serves .. p.Name] or 0) + 1
		end
	end
	for _, key in live do
		assert(seen[key .. "CarDoor"] == 1, "one gate onto " .. key)
		assert(seen[key .. "GateRib"] == S.GateRib.n, S.GateRib.n .. " stiffeners onto " .. key)
	end
	assert(#car.doorways == 2, "a doorway per door wall")
	for _, way in car.doorways do
		assert(#way.leaves == 1 and way.leaves[1].Name == "CarDoor", "a doorway's colliding leaf is its gate")
	end
end)

check("the rack's slots: Service.RackSlots places on the shelves' tops", function()
	assert(#car.slots == S.RackSlots, #car.slots .. " slots")
	for _, slot in car.slots do
		assert(slot.part.Name == "RackShelf" and slot.at.Parent == slot.part, "a slot on its shelf")
		local top = slot.part.CFrame.Position.Y + slot.part.Size.Y / 2
		local p = slot.part.CFrame * CFrame.new(slot.at.Position)
		assert(math.abs(p.Position.Y - top) < EPS, "a slot on its shelf's top face")
	end
end)

check("the car panel: a button per floor of the bank, and open and close", function()
	local n = 0
	for _ in car.buttons.floors do
		n += 1
	end
	assert(n == #spec.floors, n .. " floor buttons")
	assert(car.buttons.open and car.buttons.close, "the door buttons")
end)

check("with the Sky Garden live the service bank stops at 150, 151 and 181; 181's door is the west face's, as 151's", function()
	local garden = Lifts.banks(Plan, L, { L.LOWER, L.MAIN, L.GARDEN })
	local sv = garden[#garden]
	assert(sv.service and table.concat(sv.floors, ",") == table.concat({ L.LOWER, L.MAIN, L.GARDEN }, ","),
		"the service bank's floors: " .. table.concat(sv.floors, ","))
	local d181, d151 = serviceDoors[L.GARDEN], serviceDoors[L.MAIN]
	assert(d181 and d181.core == "west" and d181.a0 == d151.a0 and d181.a1 == d151.a1 and d181.face == d151.face,
		"181's service door is not 151's west span")
	local faces = {}
	for face in serviceShaft.fronts do
		table.insert(faces, face)
	end
	table.sort(faces)
	assert(table.concat(faces, ",") == "north,west", "the car's door walls: " .. table.concat(faces, ","))
end)

-- the keys of t
local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

check("the service landings: a call panel beside each door, one button (up on 150, down on 151), on the wall's face", function()
	for _, key in live do
		local door, landing = serviceDoors[key], S.Landings[key]
		local panel = built.service.landings[key].panel
		assert(count(panel.buttons) == 1, key .. ": one way")
		assert(panel.buttons[if key == L.LOWER then 1 else -1], key .. ": its way")
		assert(panel.part.__tags[L.CallTag], key .. ": tagged " .. L.CallTag)
		local b = bounds(panel.part)
		local u0, u1 = if door.axis == "x" then b[1] else b[2], if door.axis == "x" then b[4] else b[5]
		local v0, v1 = if door.axis == "x" then b[2] else b[1], if door.axis == "x" then b[5] else b[4]
		local face = door.face + door.inward * landing.clad
		local back = if door.inward > 0 then u0 else u1
		assert(math.abs(back - face) < EPS, key .. ": its back on the wall's face")
		if landing.side > 0 then
			assert(v0 >= door.a1 + landing.trim + S.CallGap - EPS, key .. ": clear of the door's trim")
		else
			assert(v1 <= door.a0 - landing.trim - S.CallGap + EPS, key .. ": clear of the door's trim")
		end
	end
end)

-- every call panel: { panel (callPanel's), bank, floor, z (the floor's level), ways (its ways, top first) }
local panels = {}
for _, key in live do
	for b, bank in L.Banks do
		local ways = {}
		for _, way in { 1, -1 } do
			if built.landings[key].panels[b].buttons[way] then
				table.insert(ways, way)
			end
		end
		table.insert(panels, { panel = built.landings[key].panels[b], bank = bank, floor = key, z = L.Floors[key].z,
			ways = ways, service = false })
	end
	table.insert(panels, { panel = built.service.landings[key].panel, bank = S.Bank, floor = key, z = L.Floors[key].z,
		ways = { if key == L.LOWER then 1 else -1 }, service = true })
end
local function find(o, name: string)
	return methods.FindFirstChild(o, name, true)
end

check("the call panels: tagged, banked, a prompt per way with its own keys, the old single prompt kept", function()
	for _, c in panels do
		local p, where = c.panel, c.bank .. " " .. c.floor
		assert(p.part.__tags[L.CallTag], where .. ": tagged " .. L.CallTag)
		assert(p.led.__tags[L.CallLedTag], where .. ": its LED tagged " .. L.CallLedTag)
		for _, part in { p.part, p.led } do
			assert(part:GetAttribute("LiftBank") == c.bank and part:GetAttribute("LiftFloor") == c.floor,
				where .. ": LiftBank and LiftFloor on " .. part.Name)
		end
		assert(count(p.buttons) == #c.ways and count(p.prompts) == #c.ways, where .. ": a button and a prompt a way")
		local keys = {}
		for _, way in c.ways do
			local prompt = p.prompts[way]
			assert(prompt.ObjectText == L.WayWords[way] and prompt.ActionText == L.PromptText, where .. ": its way's words")
			assert(prompt.ObjectText == string.upper(prompt.ObjectText), where .. ": its way's word in capitals")
			assert(prompt.MaxActivationDistance == L.CallDistance, where .. ": its reach")
			local k = tostring(prompt.KeyboardKeyCode)
			assert(not keys[k], where .. ": a key of its own")
			keys[k] = true
			assert(prompt.Parent.Name == "Prompt_" .. L.Ways[way], where .. ": its attachment")
		end
	end
end)

check("the call panels: the LED window over the buttons inside the faceplate, a row per way, its arrow hidden", function()
	local e = 1e-6
	for _, c in panels do
		local p, where = c.panel, c.bank .. " " .. c.floor
		local plate, led = bounds(p.part), bounds(p.led)
		assert(led[3] >= plate[3] - e and led[6] <= plate[6] + e, where .. ": the LED within the faceplate's height")
		for _, button in p.buttons do
			local ring = bounds(button.ring)
			assert(ring[6] + L.CallPanel.led.gap <= led[3] + e, where .. ": the LED led.gap over a button")
			assert(ring[3] >= plate[3] - e, where .. ": a button within the faceplate")
		end
		-- the buttons stay at hand height: centred on CallPanel.z
		local zs = 0
		for _, button in p.buttons do
			local ring = bounds(button.ring)
			zs += (ring[3] + ring[6]) / 2
		end
		assert(math.abs(zs / #c.ways - (c.z + L.CallPanel.z)) < e, where .. ": the buttons centred at CallPanel.z")
		local gui = methods.FindFirstChildOfClass(p.led, "SurfaceGui")
		for _, way in c.ways do
			local row = methods.FindFirstChild(gui, L.Ways[way])
			assert(row and row:GetAttribute("Hall") == L.hallName(c.bank, c.floor, way), where .. ": its row's Hall")
			local arrow = methods.FindFirstChild(row, "Arrow")
			assert(arrow and arrow.Visible == false and #methods.GetChildren(arrow) > 0, where .. ": its arrow, hidden")
			local number = methods.FindFirstChild(row, "Number")
			assert(number.Text == "", where .. ": no number yet")
			-- one row: the number sized, after the arrow
			assert(number.TextScaled == false and number.TextSize > 0, where .. ": its number sized")
			assert(number.TextWrapped == false, where .. ": its number not wrapped")
			-- the places LiftClient centres the line by: for every car number and for none
			local texts = { "" }
			for _, n in L.Numbers do
				table.insert(texts, n)
			end
			for _, text in texts do
				local arrowAt, numberAt = requireModule(liftGui).ledAt(text)
				assert(row:GetAttribute(arrowAt) and row:GetAttribute(numberAt), where .. ": its places for '" .. text .. "'")
			end
			assert(number.Position[1] > arrow.Position[1] + arrow.Size[1], where .. ": its number after the arrow")
		end
		-- the lines down the window in order, the up line over the down
		if #c.ways > 1 then
			local first = methods.FindFirstChild(gui, L.Ways[c.ways[1]])
			local second = methods.FindFirstChild(gui, L.Ways[c.ways[2]])
			assert(first.Position[2] + first.Size[2] < second.Position[2], where .. ": the lines apart, in order")
		end
		-- every panel one outline: as tall as the others on its kind of wall
		c.height = plate[6] - plate[3]
	end
	for _, c in panels do
		assert(math.abs(c.height - panels[1].height) < e, "every call panel as tall")
	end
	print(string.format("      a call panel: %.3f tall from %.3f over its floor", panels[1].height,
		bounds(panels[1].panel.part)[3] - panels[1].z))
end)

check("the call panels: clear of the service doors' heads, the staff plates and the landing displays", function()
	-- the staff plates the Building puts by the service doors (StaffSign), as built on the mock
	local plates = {}
	for _, d in methods.GetDescendants(ctx.root) do
		if d.Name == "StaffSign" then
			if ctx.BASEPART[d.ClassName] then
				table.insert(plates, d)
			end
			for _, q in methods.GetDescendants(d) do
				if ctx.BASEPART[q.ClassName] then
					table.insert(plates, q)
				end
			end
		end
	end
	assert(#plates > 0, "the staff plates found in the Building")
	local function apart(a, b): boolean
		return a[4] <= b[1] or b[4] <= a[1] or a[5] <= b[2] or b[5] <= a[2] or a[6] <= b[3] or b[6] <= a[3]
	end
	for _, c in panels do
		local where = c.bank .. " " .. c.floor
		local landing = methods.FindFirstChild(folder, if c.service then S.CarName .. "Landing_" .. c.floor
			else "Landing_" .. c.floor)
		local top = -math.huge
		for _, part in parts(landing) do
			if string.sub(part.Name, 1, 4) == "Call" then
				local b = bounds(part)
				top = math.max(top, b[6])
				for _, plate in plates do
					assert(apart(b, bounds(plate)), where .. ": " .. part.Name .. " meets a staff plate")
				end
			end
		end
		local head = c.z + (if c.service then S.DoorH else L.Display.z0)
		assert(top < head, string.format("%s: the panel's top %.3f under %.3f", where, top - c.z, head - c.z))
	end
end)

check("the displays: one row: the car's number and unit, the rule, the arrow each way, the floor's figure, unit and names", function()
	local n = 0
	for _, screen in methods.GetDescendants(folder) do
		if screen.__tags and screen.__tags[L.DisplayTag] then
			n += 1
			local car = screen:GetAttribute("LiftCar")
			local gui = methods.FindFirstChildOfClass(screen, "SurfaceGui")
			assert(methods.FindFirstChild(gui, "Car").Text == L.Numbers[car], car .. ": its number")
			assert(methods.FindFirstChild(gui, "CarUnit").Text == L.Display.CarUnit, car .. ": 호기")
			assert(methods.FindFirstChild(gui, "Rule"), car .. ": the rule")
			assert(methods.FindFirstChild(gui, "Number").Text == L.MAIN, car .. ": the floor's figure")
			assert(methods.FindFirstChild(gui, "Unit").Text == L.Display.FloorUnit, car .. ": its unit")
			assert(screen:GetAttribute("FloorUnit") == L.Display.FloorUnit, car .. ": FloorUnit")
			local box = methods.FindFirstChild(gui, "ArrowBox")
			for dir, way in L.Ways do
				local arrow = methods.FindFirstChild(box, way)
				assert(arrow and arrow:GetAttribute("Dir") == dir and arrow.Visible == false, car .. ": its " .. way)
				assert(#methods.GetChildren(arrow) > 0, car .. ": its " .. way .. " drawn")
			end
			-- one row (brief 26 item 9): every text sized, not scaled, bottom-aligned on one baseline (its box's foot the
			-- face's descent of its size under it), left to right with the arrow's box and the rule between, the car's
			-- number the largest
			local dp = L.Display
			local H = (dp.h - 2 * (L.Bezel + dp.inset)) * dp.pps -- the screen's px
			local baseline, left = nil, -math.huge
			for _, name in { "Car", "CarUnit", "Rule", "ArrowBox", "Number", "Unit", "Name" } do
				local o = methods.FindFirstChild(gui, name)
				assert(o.Position[1] >= left - 1e-9, car .. ": " .. name .. " after the one before it")
				left = o.Position[1] + o.Size[1]
				if o.ClassName == "TextLabel" then
					assert(o.TextScaled == false and o.TextSize > 0, car .. ": " .. name .. " sized")
					-- one line: a label that wraps hides what TextBounds' rounded-up px pushes past its box
					assert(o.TextWrapped == false, car .. ": " .. name .. " not wrapped")
					assert(o.TextYAlignment == env.Enum.TextYAlignment.Bottom, car .. ": " .. name .. " bottom-aligned")
					local b = (o.Position[2] + o.Size[2]) * H - dp.descent * o.TextSize
					baseline = baseline or b
					assert(math.abs(b - baseline) < 1e-6, car .. ": " .. name .. " on the row's baseline")
					assert(o.TextSize <= methods.FindFirstChild(gui, "Car").TextSize, car .. ": " .. name .. " no larger")
				end
			end
			local f = L.Floors[L.MAIN]
			assert(methods.FindFirstChild(gui, "Name").Text == f.ko .. " " .. f.en, car .. ": the floor's names, one text")
			local floor = screen:GetAttribute("LiftFloor")
			if floor then
				local halls = screen:GetAttribute("Halls")
				assert(type(halls) == "string" and #halls > 0, car .. " at " .. floor .. ": its Halls")
				for _, name in string.split(halls, ",") do
					assert(string.find(name, "_" .. floor .. "_", 1, true), car .. " at " .. floor .. ": " .. name)
				end
			end
		end
	end
	assert(n == 6 * (1 + #live), n .. " displays: one in each car and one over each landing door")
end)

check("the directory boards: the world-display spacing in Unit, no text meeting an edge, the lit bar or another text",
	function()
	local dr, U = L.Directory, Kit.Display.Unit
	for _, name in { "margin", "pad", "titleGap", "space", "rowGap", "HereBar" } do
		assert(dr[name] > 0 and dr[name] % U == 0, "Directory." .. name .. ": a whole number of Kit.Display.Unit")
	end
	-- a inside b (b's own frame) less d all round
	local function inside(a, b, d: number, what: string)
		assert(a.x >= b.x + d - 1e-6 and a.y >= b.y + d - 1e-6 and a.x + a.w <= b.x + b.w - d + 1e-6
			and a.y + a.h <= b.y + b.h - d + 1e-6 and a.w > 0 and a.h > 0, what)
	end
	local function shift(a, o)
		return { x = o.x + a.x, y = o.y + a.y, w = a.w, h = a.h }
	end
	local floorsAll = {}
	for key in L.Floors do
		table.insert(floorsAll, key)
	end
	for _, floor in live do
		local screen = built.landings[floor].directory
		local b = bounds(screen)
		local along = math.max(b[4] - b[1], b[5] - b[2]) -- the screen's width along the wall
		local W, H = along * dr.pps, (b[6] - b[3]) * dr.pps
		-- the board as built (the live floors) and as every floor of Kit.Lifts.Floors would make it
		for _, list in { live, floorsAll } do
			local venues = {}
			for k = #list, 1, -1 do
				table.insert(venues, Kit.Venues.line(list[k]) ~= nil)
			end
			local lay = LiftBuild.directoryLayout(W, venues)
			if list == live then
				assert(math.abs(lay.H - H) < 1e-3, floor .. ": the screen's height is the layout's")
			end
			local frameBox = { x = 0, y = 0, w = W, h = lay.H }
			inside(lay.title, frameBox, dr.margin + dr.pad, floor .. ": the title inside the margin and its pad")
			local below = lay.title.y + lay.title.h + dr.pad + dr.titleGap
			for i, r in lay.rows do
				inside(r.row, frameBox, dr.margin, floor .. ": row " .. i .. " inside the margin")
				assert(r.row.y >= below - 1e-6, floor .. ": row " .. i .. " under the one before it (titleGap after the title)")
				below = r.row.y + r.row.h
				local rowBox = { x = 0, y = 0, w = r.row.w, h = r.row.h }
				for _, piece in { "key", "name", "venues" } do
					if r[piece] then
						inside(r[piece], rowBox, dr.pad, floor .. ": row " .. i .. "'s " .. piece .. " inside its pad")
					end
				end
				assert(r.bar.x + r.bar.w < r.key.x, floor .. ": row " .. i .. "'s key clear of the lit bar")
				assert(r.name.x >= r.key.x + r.key.w + dr.space - 1e-6, floor .. ": the key space clear of the names")
				if r.venues then
					assert(r.venues.y >= r.name.y + r.name.h + dr.rowGap - 1e-6, floor .. ": the venues rowGap under the name")
				end
				-- the row's texts in the screen stay inside the board's own frame
				inside(shift(r.key, r.row), frameBox, dr.margin + dr.pad, floor .. ": row " .. i .. "'s key on the screen")
			end
		end
		-- the labels as built: each text one line, scaled into its box
		local gui = methods.FindFirstChildOfClass(screen, "SurfaceGui")
		local n = 0
		for _, t in methods.GetDescendants(gui) do
			if t.ClassName == "TextLabel" then
				n += 1
				assert(t.TextScaled == true and t.TextWrapped ~= true, floor .. ": " .. t.Name .. " one line, scaled")
			end
		end
		local lines = 1 -- the title
		for _, key in live do
			lines += if Kit.Venues.line(key) then 3 else 2
		end
		assert(n == lines, string.format("%s: %d labels, expected %d", floor, n, lines))
	end
end)

check("LiftBuild.light: the ring's finish, the marks full Led lit and dimmed at rest by colour or transparency", function()
	local p = panels[1].panel
	local _, button = next(p.buttons)
	local function same(a, b): boolean
		return a:ToHex() == b:ToHex()
	end
	LiftBuild.light(button, true)
	assert(same(button.ring.Color, Kit.Finish.LiftButtonLit[2]), "lit ring")
	for _, mark in button.marks do
		assert(same(mark.BackgroundColor3, Kit.Display.Led) and mark.BackgroundTransparency == 0, "a lit arrow frame: Led")
	end
	LiftBuild.light(button, false)
	local dim = button.cap.Color:Lerp(Kit.Display.Led, 1 - Kit.Display.LedDim)
	for _, mark in button.marks do
		assert(same(mark.BackgroundColor3, dim) and not same(dim, Kit.Display.Led) and mark.BackgroundTransparency == 0,
			"an arrow frame at rest: dimmed by colour")
	end
	local floorButton = select(2, next(car.buttons.floors))
	LiftBuild.light(floorButton, false)
	assert(floorButton.marks[1].TextTransparency == Kit.Display.LedDim, "a key at rest: dimmed by transparency")
end)

local total = #parts(folder)
local service = #carParts
local landings = 0
for _, key in live do
	landings += #parts(methods.FindFirstChild(folder, S.CarName .. "Landing_" .. key))
end
print(string.format("Lifts: %d parts; the service car %d, its landings %d", total, service, landings))

-- G's landing under Kit.ARRIVAL.Gust (this check only: the mock has no context plan, so no G of its own; the floor as
-- Kit gives it under Gust, on Kit.GroundHall at its plate z 0): built into a folder of its own and set on the G hall's
-- frame, every part stands in the G hall, over the lobby's floor and under its ceiling, in the frame's plate terms. A
-- Model's PivotTo moves every part under it (as in Roblox), this check only
check("under Gust G's landing stands in the G hall on Kit.GroundHall, at the hall's floor", function()
	local BuildingFrame = requireModule(kit.BuildingFrame)
	local getPivot, pivotTo = methods.GetPivot, methods.PivotTo
	methods.PivotTo = function(o, c)
		if o.ClassName == "Model" then
			local delta = c * getPivot(o):Inverse()
			for _, d in methods.GetDescendants(o) do
				if ctx.BASEPART[d.ClassName] then
					d.CFrame = delta * d.CFrame
				end
			end
		end
		pivotTo(o, c)
	end
	L.Floors[L.STREET] = {
		z = Kit.GroundHall.y0,
		ko = L.STREET,
		en = L.STREET,
		n = L.GroundN,
		frame = Kit.FRAME.GroundHall,
		level = 0,
	}
	local own = env.Instance.new("Folder")
	local ok, err = pcall(LiftBuild.landing, own, L.STREET, doors, { L.STREET, L.LOWER, L.MAIN })
	L.Floors[L.STREET] = nil
	methods.PivotTo = pivotTo
	assert(ok, tostring(err))
	local landing = parts(methods.FindFirstChild(own, "Landing_" .. L.STREET))
	assert(#landing > 0, "Landing_G has no parts")
	local x0, x1 = Plan.CORE[1], Plan.CORE[3]
	local y0, y1 = Plan.LOBBY[2], Plan.LOBBY[4]
	for _, part in landing do
		local cf, h = part.CFrame, part.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = cf * env.Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
					local px, py, pz = BuildingFrame.toPlate(Kit.GroundHall, w)
					assert(
						px >= x0 - EPS and px <= x1 + EPS and py >= y0 - EPS and py <= y1 + EPS,
						part.Name .. " stands off the hall: plate " .. px .. ", " .. py
					)
					assert(pz >= -EPS and pz <= Plan.LOBBY_H + EPS, part.Name .. " stands off the floor: plate z " .. pz)
				end
			end
		end
	end
end)

-- the joints and coplanar gate on the whole lifts folder: shut, then with the service car's gates raised (open, as
-- the clients pose them: LiftSlide on their shut place)
local function gateRun(pose: string)
	local gate = assert(loadstring(srcs.joints, "joints"))
	setfenv(gate, setmetatable({ require = requireModule, _G = { gateRoots = { folder } } }, { __index = env }))
	local report = gate()
	print(report)
	check("joints gate on Workspace.DalbitLifts, " .. pose, function()
		assert(string.find(report, "PASS", 1, true) and not string.find(report, "FAIL", 1, true), "the gate failed")
	end)
end
gateRun("the doors shut")
for _, p in carParts do
	local slide = p:GetAttribute("LiftSlide")
	if slide then
		p.CFrame = p.CFrame + slide
	end
end
gateRun("the service car's gates raised")

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("liftbuild checks failed: " .. table.concat(failed, "; "))
end
