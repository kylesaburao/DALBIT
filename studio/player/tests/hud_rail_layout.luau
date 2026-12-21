--!strict
-- python3 studio/gates/luau_bundle.py studio/player/tests/hud_rail_layout.luau kit studio/npc/tests/kit.luau
-- One snapshot after a late topbar and after every change of membership.
local Kit = require("./kit_arg").load(...)
local Edge = require("../client/EdgeSlot")
local Layout = require("../client/HudRailLayout")
local Regions = require("../client/HudRegions")
local Scale = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local D = Kit.Display
local staff, line = Kit.Atmosphere.Panel.EdgeName, Kit.DjLine.EdgeName
local settings = Kit.Settings.Client.EdgeSelf
local names = string.split(D.EdgeButtons, ",")
local requests: { [string]: Regions.Claim } = {}
for i, name in names do
	-- Deliberately stale overlapping boxes from unequal initial GUI sizes.
	local at = { x = 0, y = 0, w = i, h = i }
	requests[name] = { region = Regions.Region.Rail, visible = true, priority = 1, size = at, at = at }
end
local function check(w: number, h: number, phone: boolean)
	local safe = { top = 0, bottom = 0, left = 0, right = 0 }
	local movement: { [string]: Regions.Rect } = {}
	if phone then
		local jump = Edge.jumpRule(w, h, Kit.Player)
		movement.Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size }
	end
	local screen =
		{ w = w, h = h, touch = phone, phone = phone, scale = Scale.scale(h, D), safe = safe, movement = movement }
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
		for _, name in names do
			local box = boxes[name]
			if shown[name] == false then
				assert(box == nil, name)
			else
				assert(box ~= nil, name)
				local expected = assert(Layout.rail(screen, D.EdgeButtons, name, shown, D))
				assert(
					box.x == expected.x and box.y == expected.y and box.h == math.floor(D.ButtonSize * screen.scale),
					name
				)
				if last and last.x == box.x then
					local pitch = math.abs(last.y - box.y)
					assert(pitch >= box.h and pitch <= math.ceil((D.ButtonSize + D.ButtonGap) * screen.scale), name)
				end
				last = box
			end
		end
		return boxes
	end
	local first = verify()
	safe.top = 56 -- observed Studio topbar
	local settled = verify()
	if not phone then
		for name, box in settled do
			assert(box.y - first[name].y == safe.top / 2, name)
		end
	end
	present[line] = false
	verify()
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
	-- Leaving the music area on a phone hands DJ's previous slot to
	-- Dance. The former owner must have no assigned hit box at all.
	present[line] = false
	local seated = verify()
	local dance = Kit.ClubLife.Client.EdgeName
	assert(seated[line] == nil and seated[D.EdgeDecks] == nil, "no dormant hits")
	if phone then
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
check(1251, 619, false)
check(844, 390, true)
print("PASS rail membership, late topbar, unequal stale boxes, cover and restoration")
