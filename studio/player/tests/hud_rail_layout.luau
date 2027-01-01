--!strict
-- python3 studio/gates/luau_bundle.py studio/player/tests/hud_rail_layout.luau kit studio/npc/tests/kit.luau
-- One snapshot after a late topbar and after every change of membership.
local Kit = require("./kit_arg").load(...)
local Edge = require("../client/EdgeSlot")
local Layout = require("../client/HudRailLayout")
local Regions = require("../client/HudRegions")
local Matrix = require("./screen_matrix")
local Scale = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local D = Kit.Display
local staff, line = Kit.Atmosphere.Panel.EdgeName, Kit.DjLine.EdgeName
local settings = Kit.Settings.Client.EdgeSelf
local photo = Kit.PhotoMode.EdgeSelf
local names = string.split(D.EdgeButtons, ",")
local requests: { [string]: Regions.Claim } = {}
for i, name in names do
	-- Deliberately stale overlapping boxes from unequal initial GUI sizes.
	local at = { x = 0, y = 0, w = i, h = i }
	requests[name] = { region = Regions.Region.Rail, visible = true, priority = 1, size = at, at = at }
end
local function check(device: Matrix.Screen)
	local w, h = device.w, device.h
	local phone = Edge.phone(w, h, D.PhoneShortSide)
	local safe = Matrix.insets(device, D, Kit.MoonPanel.TopbarReference)
	local top = safe.top
	safe.top = 0
	local movement: { [string]: Regions.Rect } = {}
	if device.touch then
		local jump = Edge.jumpRule(w - safe.right, h - safe.bottom, Kit.Player)
		movement.Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size }
	end
	local screen = {
		w = w,
		h = h,
		touch = device.touch,
		phone = phone,
		scale = Scale.scale(h, D),
		safe = safe,
		movement = movement,
	}
	local diameter =
		math.min(math.floor(D.ButtonSize * screen.scale), if phone then D.ScreenCompactDisc else D.ScreenDisc)
	local floor = if movement.Jump ~= nil then movement.Jump.y else h - safe.bottom
	local present = { [D.EdgeDecks] = false, [Kit.Food.Place.EdgeName] = false }
	local function verify()
		local boxes = Layout.solve(screen, requests, D, present, nil)
		local shown = table.clone(present)
		for _, name in names do
			if requests[name] == nil or not requests[name].visible then
				shown[name] = false
			end
		end
		local last: Regions.Rect? = nil
		local upward = true
		for _, name in names do
			local where = device.name .. " " .. name
			local box = boxes[name]
			if shown[name] == false then
				assert(box == nil, name)
			else
				assert(box ~= nil, where)
				assert(box.w == diameter and box.h == diameter and diameter >= D.ScreenTarget, where .. " diameter")
				assert(box.y >= safe.top and box.y + box.h <= floor, where .. " safe bounds")
				local expected = assert(Layout.rail(screen, D.EdgeButtons, name, shown, D))
				assert(box.x == expected.x and box.y == expected.y, where .. " panel alignment")
				if last ~= nil then
					if last.x == box.x then
						local step = if upward then last.y - box.y else box.y - last.y
						assert(step - diameter == D.ScreenGap, where .. " row gap " .. (step - diameter))
					else
						assert(last.y == box.y, where .. " wrap must stay on the same row")
						assert(last.x - box.x - diameter == D.ScreenGap, where .. " column gap")
						upward = not upward
					end
				end
				last = box
			end
		end
		return boxes
	end
	local first = verify()
	safe.top = top
	local settled = verify()
	if not device.touch and settled[settings].x == settled[photo].x then
		for name, box in settled do
			assert(box.y - first[name].y == safe.top / 2, name)
		end
	end
	present[line] = false
	verify()
	present[D.EdgeDecks] = true
	present[Kit.Food.Place.EdgeName] = true
	verify()
	present[D.EdgeDecks] = false
	present[Kit.Food.Place.EdgeName] = false
	present[staff] = false
	verify()
	present[line] = true
	verify()
	requests[line].visible = false
	verify()
	requests[line].visible = true
	local removed = requests[line]
	requests[line] = nil
	verify()
	requests[line] = removed
	present[staff] = true
	local restored = verify()
	assert(restored[line].y == settled[line].y, "restore DJ")
	-- Leaving the music area with a full first column hands DJ's slot to
	-- Dance. The former owner must have no assigned hit box at all.
	present[line] = false
	local seated = verify()
	local dance = Kit.ClubLife.Client.EdgeName
	assert(seated[line] == nil and seated[D.EdgeDecks] == nil, "no dormant hits")
	if restored[settings].x ~= restored[photo].x and restored[line].x == restored[settings].x then
		assert(seated[dance].y == restored[line].y and seated[dance].x == restored[line].x, "Dance replaces DJ")
	end
	present[line] = true
	local active = true
	local function eligible()
		return not active
	end
	assert(Layout.request(true, eligible, 1) == nil, "photo overlay owns screen")
	active = false
	assert(Layout.request(false, eligible, 1) == nil, "disabled GUI")
	assert(Layout.request(true, eligible, 1) ~= nil, "restore previously hidden hit")
	assert(Layout.request(true, nil, 1) ~= nil, "ordinary disc")
	local covered = Layout.solve(screen, requests, D, present, settings)
	assert(covered[settings] and not covered[staff] and not covered[line], "only return disc")
	local blocker = restored[settings]
	requests.blocker = {
		region = Regions.Region.Panel,
		size = blocker,
		at = blocker,
		priority = 2,
		visible = true,
		reservation = true,
		disc = settings,
	}
	local blocked = Layout.solve(screen, requests, D, present, nil)
	local repeatSolve = Layout.solve(screen, requests, D, present, nil)
	for key, box in blocked do
		assert(box.y == repeatSolve[key].y, "stable obstacle")
	end
	requests["blocker"] = nil
	verify()
end
for _, device in Matrix.Screens do
	check(device)
end
-- Studio's reported viewport and a desktop where a half-step lands between pixels.
local studio = { name = "Studio", w = 1251, h = 619, touch = false, phone = false, notch = false }
check(studio)
studio.h = math.ceil((D.ScreenDisc - 1) * D.ReferenceHeight / D.ButtonSize)
check(studio)
print("PASS fixed rail margin, size, membership, topbar, cover and restoration across the screen matrix")
