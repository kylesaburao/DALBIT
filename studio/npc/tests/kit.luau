-- Offline cross-reference tests for the 6a data in the real Kit (studio/build/Kit.luau, with the Plan it requires):
-- Kit.Npc's itineraries, venues, animations, staff, garments, zones and walla against each other, against Kit.Lifts,
-- Kit.ClubLife and Kit.Sound.Walla, and against HouseLookData and Garments; SeatPrompts' bench cfg against the fields
-- NpcWalk and SeatGroups read, and Kit.Seats.CallClear against Kit.Lifts; so drift between concurrently edited Kit
-- blocks is caught. Run from the repo root:
--
--     python3 studio/gates/luau_bundle.py studio/npc/tests/kit.luau kit studio/npc/tests/kit.luau
--
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
--
-- Kit offline. Kit touches Roblox at load (Enum, Color3, Vector3, CFrame and `script`), and the Luau command line
-- cannot give a required module globals: every module runs on a thread whose globals chain straight to the
-- interpreter's frozen base table, so nothing a test sets (assignments, getfenv(...).X = ..., _G) reaches it. So the
-- tests take Kit's source as text (luau_bundle.py's `kit`, the chunk studio/gates/kit_source.py writes) and
-- studio/npc/tests/kitload.luau loads it with loadstring, with the stub block below in front (between the BEGIN and
-- END STUBS markers of THIS file, the stubs' one source, which is why this file passes itself in too). Each run loads
-- the CURRENT Kit and Plan in memory; nothing is written to disk.
--
-- The stub block makes Enum an inexhaustible table (any index or call gives another), Color3 and Vector3 plain
-- tables of their arguments, and `script.Parent.Plan` the string "./Plan", for which kitload's `require` gives Kit the
-- Plan passed in. The values below are the tests' own where they are numbers (the roster's 23, the posts Life
-- knows), so a Kit tune does not move them unless the roster itself changes.

-- BEGIN STUBS
local function anything()
	local t = {}
	setmetatable(t, {
		__index = function()
			return anything()
		end,
		__call = function()
			return anything()
		end,
	})
	return t
end
Enum = anything()
CFrame = anything()
Instance = anything()
task = anything()
Color3 = {
	fromRGB = function(r, g, b)
		return { R = r / 255, G = g / 255, B = b / 255 }
	end,
	new = function(r, g, b)
		return { R = r, G = g, B = b }
	end,
}
Vector3 = {
	new = function(x, y, z)
		return { X = x, Y = y, Z = z }
	end,
}
script = { Parent = { Plan = "./Plan" } }
-- END STUBS

local HouseLookData = require("../HouseLookData")
local LifeNames = require("../LifeNames")
local ClubLookData = require("../../club/ClubLookData")
local ClubberLookData = require("../../club/ClubberLookData")
local Clubbers = require("../Clubbers")
local ClubSpots = require("../ClubSpots")
local Garments = require("../Garments")
local SeatPrompt = require("../SeatPrompt")
local StaffLines = require("../StaffLines")
local DjGearTimes = require("../../club/client/DjGearTimes")
local Tipsy = require("../../player/client/Tipsy")
local SprintRules = require("../../player/client/SprintRules")
local NpcBody = require("../NpcBody")
local NpcNames = require("../client/NpcNames")

local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and this file's (see the header)")
local KitLoad = require("./kitload")
local PlanModule = require("../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, PlanModule)

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local N, L, CL = Kit.Npc, Kit.Lifts, Kit.ClubLife

-- the posts LifePlaces.luau resolves (its POSTS table) and the pickups (its PICKUPS), by hand; the park's staff site
-- (Kit.Npc.ParkSite) is its post and pickup both, from the park's page (LifeGeo.SITES); the sky car bays' post key
-- (Kit.Npc.SkyCar.Post) is post and pickup both, each bay's from its post Attachments (LifeSkyCar)
local LIFE_POSTS = {
	HostDesk = true, KitchenLine = true, Pass = true, GlassBar = true, UmbraBar = true, ServiceBar = true,
	HallDj = true, CoatCheck = true, Podium = true, VipStand = true, Station = true, ServiceLift = true, Cart = true,
	[N.ParkSite] = true, [N.SkyCar.Post] = true,
}
local LIFE_PICKUPS = { Pass = true, ServiceLift = true, Cart = true, [N.ParkSite] = true, [N.SkyCar.Post] = true }
-- the roster's size (the user's round 2, brief 14 §5 item 8, brief 22 item 12, the terrace cart's bartender, brief 23
-- item 2, the park's tea attendant, brief 67, and the sky car bay's host and bartender, brief 68)
local ROSTER = 27
-- the 6a restaurant animations
local RESTAURANT_ANIMS = { "Eat", "Drink", "Chat", "Laugh", "Toast", "Grill", "Bow", "Cook", "Pour", "CarryTray", "Tablet" }
-- Garments' kinds -> the Kit.Npc.Garments colour entries each reads (Garments.luau: cfg.<entry>), by hand; Cloth is
-- every cloth piece's material
local GARMENT_ENTRIES = {
	Apron = { "Cloth", "Apron" },
	ChefFront = { "Cloth", "ChefWhite", "ChefButton" },
	Waistcoat = { "Cloth", "Waistcoat", "WaistcoatButton" },
	Harness = { "Harness", "HarnessRing", "HarnessFit" },
	Chain = { "Chain", "ChainFit" },
	Earpiece = { "Earpiece", "EarpieceCoil", "EarpieceFit" },
	Hood = { "Cloth", "Hood", "HoodString", "HoodAglet", "HoodFit" },
	Headphones = { "Cloth", "Headphones", "HeadphoneCushion", "HeadphoneRing", "HeadphonesFit" },
	TeamJacket = { "Cloth", "TeamJacket", "TeamStripe", "TeamZip", "TeamJacketFit" },
	HexMask = { "HexMask", "HexEdge", "HexMaskFit" },
	Tablet = { "Tablet", "TabletScreen", "TabletFit" },
	GarmentBag = { "Cloth", "GarmentBag", "GarmentHook", "GarmentBagFit" },
	Camera = { "Camera", "CameraLens", "CameraGlass", "CameraFlash", "CameraFit" },
	Lightstick = { "Lightstick", "LightstickHandle", "LightstickCap", "LightstickFit" },
	ShortApron = { "Cloth", "Apron", "ShortApronFit" },
	Towel = { "Cloth", "Towel", "TowelFit" },
	Headband = { "Cloth", "Headband", "HeadbandFit" },
	LightLineCap = { "LightLine", "LightLineFit" },
	LightLineSeam = { "LightLine", "LightLineFit" },
	LightLineShoulder = { "LightLine", "LightLineFit" },
	LightLineCuff = { "LightLine", "LightLineFit" },
	LightLineShoulderSlim = { "LightLine", "LightLineFit" },
	LightLineCuffSlim = { "LightLine", "LightLineFit" },
}
-- a work animation with no id is standing still (Kit.Npc.Work's comment)
local STILL = { Idle = true }

local function split(s: string): { string }
	local out = {}
	for part in string.gmatch(s, "[^>]+") do
		table.insert(out, part)
	end
	return out
end

local function sortedKeys(t): { any }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return keys
end

-- ---------------------------------------------------------------- itineraries and venues
test("every itinerary is venues of Kit.Npc.Venues, and every venue arrives at a floor of Kit.Lifts.Floors", function()
	truthy(count(N.Itineraries) > 0, "no itineraries")
	for _, key in sortedKeys(N.Itineraries) do
		local weight = N.Itineraries[key]
		truthy(type(weight) == "number" and weight > 0, "itinerary " .. key .. " has no positive weight")
		local venues = split(key)
		truthy(#venues > 0, "itinerary '" .. key .. "' is empty")
		for _, v in venues do
			truthy(N.Venues[v] ~= nil, "itinerary '" .. key .. "' names venue '" .. v .. "' which is not in Kit.Npc.Venues")
		end
	end
	for _, name in sortedKeys(N.Venues) do
		local arrive = N.Venues[name].arrive
		truthy(arrive ~= nil, "venue " .. name .. " has no arrive")
		truthy(L.Floors[arrive] ~= nil, "venue " .. name .. " arrives at '" .. tostring(arrive) .. "', not a key of Kit.Lifts.Floors")
	end
end)

test("every venue is visited by some itinerary", function()
	local used = {}
	for key in N.Itineraries do
		for _, v in split(key) do
			used[v] = true
		end
	end
	for _, name in sortedKeys(N.Venues) do
		truthy(used[name], "venue " .. name .. " is in no itinerary")
	end
end)

-- ---------------------------------------------------------------- animations
test("every animation named by Activities and Work, and the 11 restaurant names, has a non-zero id in Kit.Npc.Anim", function()
	local function hasId(name: string, where: string)
		local id = N.Anim[name]
		truthy(type(id) == "number" and id ~= 0, where .. " uses animation '" .. name .. "' with no non-zero id in Kit.Npc.Anim")
	end
	for _, venue in sortedKeys(N.Activities) do
		truthy(N.Venues[venue] ~= nil, "Activities." .. venue .. " is not a venue")
		for _, state in sortedKeys(N.Activities[venue]) do
			for name in N.Activities[venue][state] do
				hasId(name, "Activities." .. venue .. "." .. state)
			end
		end
	end
	for _, key in sortedKeys(N.Work) do
		for name in N.Work[key].anims do
			if not STILL[name] then
				hasId(name, "Work." .. key)
			end
		end
	end
	for _, name in RESTAURANT_ANIMS do
		hasId(name, "the restaurant set")
	end
	for name in N.Once do
		hasId(name, "Once")
	end
end)

test("Kit.Npc.Anim's club entries equal Kit.ClubLife.Anim's", function()
	truthy(count(CL.Anim) > 0, "Kit.ClubLife.Anim is empty")
	for _, name in sortedKeys(CL.Anim) do
		eq(N.Anim[name], CL.Anim[name], "Kit.Npc.Anim." .. name)
	end
end)

test("a Work gap and a Dj loop are consistent", function()
	for _, key in sortedKeys(N.Work) do
		local gap = N.Work[key].gap
		truthy(type(gap) == "number" or (type(gap) == "table" and #gap == 2 and gap[1] <= gap[2]), "Work." .. key .. " gap is neither a number nor { min, max }")
	end
	eq(N.Work.Dj.gap, CL.DjLoopTime, "Work.Dj.gap")
end)

-- ---------------------------------------------------------------- staff
test("Kit.Npc.Staff: 27 entries, unique names", function()
	eq(#N.Staff, ROSTER, "roster size")
	local seen = {}
	for _, e in N.Staff do
		truthy(type(e.name) == "string" and e.name ~= "", "a staff entry has no name")
		truthy(not seen[e.name], "duplicate staff name " .. tostring(e.name))
		seen[e.name] = true
	end
end)

test("every server has zones that are Kit.Npc.Zones keys, Kit.Npc.Areas sub-areas or menu places, and a pickup Life knows", function()
	local subAreas = {}
	for _, area in N.Areas do
		subAreas[area.south] = true
		subAreas[area.north] = true
	end
	-- a seat in no seat group is its own table in its place's area (Life's Food.orderAt)
	for _, place in string.split(Kit.Food.Menu.Places, ",") do
		subAreas[place] = true
	end
	local servers = 0
	for _, e in N.Staff do
		if e.role == "Server" then
			servers += 1
			truthy(type(e.zones) == "table" and #e.zones > 0, e.name .. " has no zones")
			for _, z in e.zones do
				truthy(N.Zones[z] ~= nil or subAreas[z],
					e.name .. " serves '" .. z .. "', neither a Kit.Npc.Zones key, an Areas sub-area nor a menu place")
			end
			truthy(e.pickup ~= nil, e.name .. " has no pickup")
			truthy(LIFE_PICKUPS[e.pickup], e.name .. " has pickup '" .. tostring(e.pickup) .. "' which Life does not know")
		end
	end
	truthy(servers > 0, "no servers in the roster")
end)

test("every tablet place group's CHECK has a Server: its zone's area where its seats are a seat group's, else its place", function()
	local servers = {}
	for _, e in N.Staff do
		if e.role == "Server" then
			for _, z in e.zones or {} do
				servers[z] = true
			end
		end
	end
	-- the area Life's FoodBus.bill judges a seat by (Food.orderAt): a seat group's zone (Kit.Npc.Zones), else the place
	local function areaOf(zone: string?, place: string): string
		if zone and N.Zones[zone] ~= nil then
			eq(N.Areas[zone], nil, zone .. ": a tablet place's zone split in two areas")
			return zone
		end
		return place
	end
	local checks = { { key = Kit.Cart.Key, area = Kit.Cart.Place } } -- the cart's stools: in no seat group
	for _, g in Kit.Cart.Serves do
		table.insert(checks, { key = g.key, area = areaOf(g.zone, Kit.Cart.Place) })
	end
	for _, bar in Kit.Bars.Places do
		for _, g in bar.groups do
			for _, z in g.zones do
				table.insert(checks, { key = g.key, area = areaOf(Kit.Bars.System .. "." .. z, bar.place) })
			end
		end
	end
	for _, c in checks do
		truthy(servers[c.area], c.key .. ": no Server covers its CHECK's area " .. c.area)
	end
end)

test("every Area's sub-areas split a Zones key, and each sub-area is served by some server", function()
	local served = {}
	for _, e in N.Staff do
		for _, z in e.zones or {} do
			served[z] = true
		end
	end
	for key, area in N.Areas do
		truthy(N.Zones[key] ~= nil, "Areas." .. key .. " is not a Kit.Npc.Zones key")
		truthy(served[area.south], "no server covers " .. tostring(area.south))
		truthy(served[area.north], "no server covers " .. tostring(area.north))
	end
end)

test("every zone of a venue with orders is served by some server (as itself or as its sub-areas)", function()
	local served = {}
	for _, e in N.Staff do
		for _, z in e.zones or {} do
			served[z] = true
		end
	end
	for _, zone in sortedKeys(N.Zones) do
		local area = N.Areas[zone]
		-- a venue with no orders (ECLIPSE) has no servers
		if not N.Venues[N.Zones[zone]].order then
			continue
		end
		local ok = served[zone] or (area ~= nil and served[area.south] and served[area.north])
		truthy(ok, "no server covers zone " .. zone)
	end
end)

test("every staff look key is in HouseLookData.STAFF with a look (worn again past the last: HouseRules.staffLooks)", function()
	local uses = {}
	for _, e in N.Staff do
		truthy(e.look ~= nil, e.name .. " has no look")
		uses[e.look] = (uses[e.look] or 0) + 1
	end
	for _, key in sortedKeys(uses) do
		local looks = HouseLookData.STAFF[key]
		truthy(looks ~= nil, "look key '" .. key .. "' is not in HouseLookData.STAFF")
		truthy(#looks > 0, string.format("look key '%s' has no looks", key))
	end
end)

-- the shared posts' sides, as LifePlaces.luau's POSTS lays them (by hand): the length along which its staff spread
local SHARED_POSTS = {
	Station = function(P)
		return P.KITCHEN_PASS[3] - P.KITCHEN_PASS[1]
	end,
	ServiceLift = function(P)
		return P.FIRE_DOOR_LOWER[1] - N.AisleGap - P.SVC_DOOR_LOWER[2]
	end,
	GlassBar = function(P)
		return P.BAR_COUNTER[3] - P.BAR_COUNTER[1]
	end,
	ServiceBar = function(P)
		return P.SERVICE_BAR[4] - P.SERVICE_BAR[2]
	end,
	KitchenLine = function(P)
		return P.KITCHEN_WEST[4] - P.KITCHEN_WEST[2]
	end,
}

test("staff sharing a post stand at least a standing body's room apart (HouseRules.slot)", function()
	local Plan = PlanModule
	local counts = {}
	for _, e in N.Staff do
		counts[e.post] = (counts[e.post] or 0) + 1
	end
	for _, post in sortedKeys(SHARED_POSTS) do
		local n = counts[post] or 0
		if n > 1 then
			local gap = SHARED_POSTS[post](Plan) / (n + 1)
			truthy(gap >= N.StandRoom, string.format("%s: %d staff %.2f apart, under StandRoom %s", post, n, gap,
				tostring(N.StandRoom)))
		end
	end
end)

test("every posted worker's work key is in Kit.Npc.Work, and every post is one Life knows", function()
	for _, e in N.Staff do
		truthy(e.post ~= nil, e.name .. " has no post")
		truthy(LIFE_POSTS[e.post], e.name .. " has post '" .. tostring(e.post) .. "' which Life does not know")
		if e.work ~= nil then
			truthy(N.Work[e.work] ~= nil, e.name .. " has work '" .. tostring(e.work) .. "' which is not in Kit.Npc.Work")
		elseif e.role ~= "Server" and e.role ~= "Host" then
			error(e.name .. " (" .. tostring(e.role) .. ") is posted staff with no work")
		end
	end
	for _, key in sortedKeys(N.Work) do
		local used = false
		for _, e in N.Staff do
			if e.work == key then
				used = true
			end
		end
		truthy(used, "Work." .. key .. " is used by no staff entry")
	end
end)

test("every Work errand is in Kit.Npc.Errands: a pickup Life knows, a carry animation with an id, targets", function()
	for _, key in sortedKeys(N.Work) do
		local name = N.Work[key].errand
		if name ~= nil then
			local e = N.Errands[name]
			truthy(e ~= nil, "Work." .. key .. " has errand '" .. tostring(name) .. "' which is not in Kit.Npc.Errands")
			truthy(type(e.on) == "boolean", name .. ": on is not a flag")
			truthy(e.chance > 0 and e.chance <= 1, name .. ": chance out of (0, 1]")
			truthy(LIFE_PICKUPS[e.pickup], name .. ": pickup '" .. tostring(e.pickup) .. "' which Life does not know")
			truthy(type(N.Anim[e.carry]) == "number" and N.Anim[e.carry] ~= 0, name .. ": carry '" .. tostring(e.carry)
				.. "' has no animation id")
			truthy(type(e.stay) == "number" and e.stay > 0, name .. ": stay is not a positive number")
			truthy(#e.targets > 0, name .. ": no targets")
			for _, t in e.targets do
				truthy(type(t.zone) == "string" and (t.holder == nil or type(t.holder) == "string"),
					name .. ": a target needs a zone and at most a holder pattern")
			end
		end
	end
end)

test("the cart's stools are left to players (Kit.Npc.Unseated names its chunk)", function()
	local found = false
	for _, p in N.Unseated do
		found = found or string.match(Kit.Cart.Model, p) ~= nil
	end
	truthy(found, "no Kit.Npc.Unseated pattern matches Kit.Cart.Model")
end)

test("the cart's bartender covers the cart's bar lane from the cart's pickup; its stand-in errand is off", function()
	local B, n = Kit.Food.Kitchen.Bar, 0
	for _, e in N.Staff do
		if e.post == "Cart" then
			n += 1
			eq(e.role, B.Role, e.name .. ": role")
			eq(e.pickup, "Cart", e.name .. ": pickup")
			truthy(e.zones and #e.zones == 1 and e.zones[1] == B.Prefix .. Kit.Cart.Place,
				e.name .. ": zones are not { " .. B.Prefix .. Kit.Cart.Place .. " }")
		end
	end
	eq(n, 1, "staff posted at the cart")
	truthy(table.find(string.split(Kit.Food.Menu.BarPlaces, ","), Kit.Cart.Place) ~= nil,
		"the cart's place has no bar (Kit.Food.Menu.BarPlaces)")
	eq(N.Errands.CartDrinks.on, false, "CartDrinks is on")
end)

-- catches the attendant missing its lane (the pavilion's orders falling back to the kitchen) or the CHECK and tidying
-- at the pavilion going to nobody
test("the park's tea attendant covers the jeongja's bar lane and the jeongja from the park's site; its jobs are a bartender's", function()
	local B, G, n = Kit.Food.Kitchen.Bar, Kit.SkyGarden, 0
	for _, e in N.Staff do
		if e.post == N.ParkSite then
			n += 1
			eq(e.role, B.Role, e.name .. ": role")
			eq(e.pickup, N.ParkSite, e.name .. ": pickup")
			truthy(e.zones and #e.zones == 2 and e.zones[1] == B.Prefix .. G.Place and e.zones[2] == G.Place,
				e.name .. ": zones are not { " .. B.Prefix .. G.Place .. ", " .. G.Place .. " }")
			-- after it come only the sky car bays' staff (each with a bay), so every earlier look is kept
			for i = (table.find(N.Staff, e) :: number) + 1, #N.Staff do
				truthy(N.Staff[i].bay ~= nil, N.Staff[i].name .. " follows " .. e.name .. " but has no bay")
			end
			for _, other in N.Staff do
				if other.post == "Cart" then
					eq(e.look, other.look, e.name .. ": the cart bartender's look")
				end
			end
		end
	end
	eq(n, 1, "staff posted at the park's site")
	eq(L.Floors[N.ParkSite], nil, "the park's site key is a lift floor's")
	truthy(B.Places[G.Place] and B.All[G.Place], "the jeongja's bar does not make everything on its menu")
	for _, kind in { "Plate", "Carry", "Bill", "CollectEmpties", "WipeSpill", "ClearOpenTable" } do
		truthy(N.JobRoles[kind][B.Role], B.Role .. " may not take " .. kind)
	end
end)

-- catches the bay bar's lane missing from the bar places, no roster entry covering it, or a bartender of another bay
-- given its zones
test("the sky car bay bar's lane is a bar place and the bartender of its bay alone covers it, from the bay's post", function()
	local B, S, n = Kit.Food.Kitchen.Bar, Kit.SkyCar.Bar, 0
	truthy(table.find(string.split(Kit.Food.Menu.BarPlaces, ","), S.Place) ~= nil, "the bay bar's place has no bar")
	truthy(B.Places[S.Place] and not B.All[S.Place], "the bay bar makes the drinks only")
	for _, e in N.Staff do
		local covers = false
		for _, zone in e.zones or {} do
			covers = covers or zone == B.Prefix .. S.Place or zone == S.Place
		end
		if e.bay == S.Bay and e.role == B.Role then
			n += 1
			truthy(e.zones and #e.zones == 2 and e.zones[1] == B.Prefix .. S.Place and e.zones[2] == S.Place,
				e.name .. ": zones are not { " .. B.Prefix .. S.Place .. ", " .. S.Place .. " }")
			eq(e.post, N.SkyCar.Post, e.name .. ": post")
			eq(e.pickup, N.SkyCar.Post, e.name .. ": pickup")
		else
			truthy(not covers, e.name .. ": covers the bay bar but is not its bay's bartender")
		end
	end
	eq(n, 1, "roster entries covering the bay bar's lane")
end)

-- catches the bays' build writing a host role on the stand's post that LifeSkyCar doesn't post there
test("the sky car bay host's role is LifeNames' host role and the bay's host entry's", function()
	eq(N.SkyCar.HostRole, LifeNames.Role.Host, "Kit.Npc.SkyCar.HostRole")
	local n = 0
	for _, e in N.Staff do
		if e.post == N.SkyCar.Post and e.role == N.SkyCar.HostRole then
			n += 1
		end
	end
	eq(n, 1, "roster entries at the bay post in the host role")
end)

test("the lower bars' bartenders (two glass, one UMBRA, two ECLIPSE) cover their bar's lane from its pickup", function()
	local B = Kit.Food.Kitchen.Bar
	local want = { GlassBar = 2, UmbraBar = 1, ServiceBar = 2 }
	local keys = {}
	for _, bar in Kit.Bars.Places do
		local n = 0
		for _, e in N.Staff do
			if e.post == bar.post then
				n += 1
				eq(e.role, B.Role, e.name .. ": role")
				eq(e.pickup, bar.post, e.name .. ": pickup")
				truthy(e.zones and #e.zones == 1 and e.zones[1] == B.Prefix .. bar.place,
					e.name .. ": zones are not { " .. B.Prefix .. bar.place .. " }")
			end
		end
		eq(n, want[bar.post], bar.post .. "'s bartenders")
		truthy(type(bar.pickup) == "table" and #bar.pickup == 2, bar.place .. ": a pickup point from Plan")
		for _, g in bar.groups do
			truthy(not keys[g.key] and g.key ~= Kit.Cart.Key, g.key .. ": a key used twice")
			keys[g.key] = true
		end
	end
end)

test("every tablet place group's title fits the MENU's title row (Kit.Food.Menu.WhereNameMax), in capitals", function()
	local groups = { { key = Kit.Cart.Key, name = Kit.Cart.Name } }
	for _, g in Kit.Cart.Serves do
		table.insert(groups, g)
	end
	for _, bar in Kit.Bars.Places do
		for _, g in bar.groups do
			table.insert(groups, g)
		end
	end
	for _, g in groups do
		truthy(type(g.name) == "string" and #g.name > 0 and #g.name <= Kit.Food.Menu.WhereNameMax,
			g.key .. ": its title's length")
		eq(g.name, string.upper(g.name), g.key .. ": its title in capitals")
	end
end)

-- ---------------------------------------------------------------- garments
test("every garment in HouseLookData's looks is a Garments kind with its colour entries in Kit.Npc.Garments", function()
	local seen = {}
	local function scan(looks, where: string)
		for i, look in looks do
			for _, kind in look.garments do
				seen[kind] = true
				truthy(Garments.KINDS[kind], where .. "[" .. i .. "] wears garment '" .. tostring(kind) .. "', not in Garments.KINDS")
			end
		end
	end
	scan(HouseLookData.CUSTOMERS, "CUSTOMERS")
	for _, key in sortedKeys(HouseLookData.STAFF) do
		scan(HouseLookData.STAFF[key], "STAFF." .. key)
	end
	for kind in Garments.KINDS do
		seen[kind] = true
	end
	for _, kind in sortedKeys(seen) do
		local entries = GARMENT_ENTRIES[kind]
		truthy(entries ~= nil, "garment kind '" .. kind .. "' has no entry list in this test; add the cfg entries Garments.luau reads for it")
		for _, entry in entries do
			truthy(N.Garments[entry] ~= nil, "garment '" .. kind .. "' needs Kit.Npc.Garments." .. entry)
		end
	end
end)

test("the look pools cover their wearers at the Normal crowd: no twins among the customers, the pit or the VIP floor", function()
	local pit = 0
	for _, look in ClubLookData.LOOKS do
		if look.role == ClubLookData.DANCER then
			pit += 1
		end
	end
	truthy(#HouseLookData.CUSTOMERS >= N.Cap, `{#HouseLookData.CUSTOMERS} customer looks for Kit.Npc.Cap {N.Cap}`)
	truthy(pit >= CL.Dancers, `{pit} pit looks for Kit.ClubLife.Dancers {CL.Dancers}`)
	truthy(#ClubLookData.EVENT_LOOKS >= CL.VipDancers, `{#ClubLookData.EVENT_LOOKS} event looks for VipDancers {CL.VipDancers}`)
end)

test("Kit.Npc.Garments.ChainFit has every fraction Garments.chain reads, the point under the collar", function()
	local fit = N.Garments.ChainFit
	for _, key in { "Link", "Thick", "Standoff", "NeckX", "Collar", "Point", "Pendant" } do
		truthy(type(fit[key]) == "number" and fit[key] > 0, "Kit.Npc.Garments.ChainFit." .. key)
	end
	truthy(fit.Collar <= 1 and fit.Point < fit.Collar, "ChainFit: the V's point under the collar, inside the part")
	truthy(fit.Links >= 1 and fit.Links == math.floor(fit.Links), "ChainFit.Links: a whole number of links")
end)

test("the clubber looks cover their share of the pit: no twins among Kit.ClubLife.ClubberShare of Dancers", function()
	truthy(type(CL.ClubberShare) == "number" and CL.ClubberShare > 0 and CL.ClubberShare < 1,
		`Kit.ClubLife.ClubberShare {CL.ClubberShare}: a share of the crowd`)
	local wearers = Clubbers.count(CL.Dancers, CL.ClubberShare)
	truthy(#ClubberLookData.LOOKS >= wearers, `{#ClubberLookData.LOOKS} clubber looks for {wearers} clubbers`)
end)

-- how many of a list of clubber looks are women's
local function women(looks): number
	local n = 0
	for _, l in looks do
		n += if l.gender == ClubberLookData.FEMALE then 1 else 0
	end
	return n
end

test("the clubber looks split between ClubLife's dancers and Life's guests: none in both, each covered, 2:1 kept", function()
	local k = CL.ClubberDancerLooks
	local slots = Clubbers.count(CL.Dancers, CL.ClubberShare)
	eq(k, slots, "Kit.ClubLife.ClubberDancerLooks: one look per clubber dancer slot")
	eq(N.ClubberDancerLooks, k, "Kit.Npc.ClubberDancerLooks, the Life script's copy")
	local looks = ClubberLookData.LOOKS
	local dancers, guests = Clubbers.partition(looks, k)
	eq(#dancers, slots, "the dancers' looks: one for each clubber dancer, none worn twice")
	eq(#dancers + #guests, #looks, "every look in one part")
	local inDancers = {}
	for _, l in dancers do
		inDancers[l] = true
	end
	for _, l in guests do
		truthy(not inDancers[l], `{l.name} is in both parts`)
	end
	-- a whole clubber party of the largest size wears no twins
	local largest = 0
	for size in N.PartySizes do
		largest = math.max(largest, size)
	end
	truthy(#guests >= largest, `{#guests} guest looks for a party of {largest}`)
	-- the pool's women's share kept in both parts, within one look; each part with women and men
	local share = women(looks) / #looks
	for name, part in { dancers = dancers, guests = guests } do
		local w = women(part)
		truthy(math.abs(w - share * #part) <= 1, `{name}: {w} women of {#part}, for a share of {share}`)
		truthy(w > 0 and w < #part, `{name}: both women and men`)
	end
end)

test("clubbers skip dinner: a route on which UMBRA's clubber chance applies takes in only UMBRA and the club", function()
	local umbra = N.ClubberUmbra
	local some = false
	for key in N.Itineraries do
		local route = string.split(key, ">")
		if Clubbers.umbraClubber(route, 0, umbra) then
			some = true
			for _, venue in route do
				truthy(venue == umbra.venue or N.Venues[venue].club,
					`{key}: a clubber look at {venue}, which is neither {umbra.venue} nor a club`)
			end
		end
	end
	truthy(some, "no itinerary on which UMBRA's clubbers can come")
end)

test("UMBRA's clubber chance keeps the designed count: on the routes that start there, as on every route through it", function()
	local umbra = N.ClubberUmbra
	local takesIn, startsAt = 0, 0
	for key, weight in N.Itineraries do
		local route = string.split(key, ">")
		if table.find(route, umbra.venue) then
			takesIn += weight
		end
		if Clubbers.umbraClubber(route, 0, umbra) then
			startsAt += weight
		end
	end
	truthy(startsAt > 0, "no itinerary on which UMBRA's clubbers can come")
	truthy(math.abs(umbra.chance * startsAt - umbra.design * takesIn) < 1e-9,
		`chance {umbra.chance} on weight {startsAt}: expected {umbra.design} on weight {takesIn}`)
	truthy(umbra.chance >= umbra.design and umbra.chance <= 1, `chance {umbra.chance}: from design {umbra.design}, at most 1`)
end)

test("every garment in ClubLookData's and ClubberLookData's looks is a Garments kind", function()
	for _, pool in { ClubLookData.LOOKS, ClubLookData.EVENT_LOOKS, ClubberLookData.LOOKS } do
		for _, look in pool do
			for _, kind in look.garments do
				truthy(Garments.KINDS[kind], look.name .. " wears garment '" .. tostring(kind) .. "', not in Garments.KINDS")
			end
		end
	end
end)

-- ---------------------------------------------------------------- zones and walla
test("Kit.Npc.Zones' venues are Hwa, Umbra or Eclipse, and are Kit.Npc.Venues", function()
	for _, zone in sortedKeys(N.Zones) do
		local v = N.Zones[zone]
		truthy(v == "Hwa" or v == "Umbra" or v == "Eclipse", "zone " .. zone .. " has venue '" .. tostring(v) .. "'")
		truthy(N.Venues[v] ~= nil, "zone " .. zone .. " has venue '" .. tostring(v) .. "' which is not in Kit.Npc.Venues")
	end
end)

test("Kit.Npc.Walla zones are Dining, Hwa, Umbra; their seat zones are Kit.Npc.Zones keys", function()
	local want = { Dining = true, Hwa = true, Umbra = true }
	for _, name in sortedKeys(N.Walla) do
		truthy(want[name], "Kit.Npc.Walla zone '" .. name .. "' is not Dining, Hwa or Umbra")
		for _, z in N.Walla[name] do
			truthy(N.Zones[z] ~= nil, "Kit.Npc.Walla." .. name .. " lists seat zone '" .. z .. "' which is not in Kit.Npc.Zones")
		end
	end
	for name in want do
		truthy(N.Walla[name] ~= nil, "Kit.Npc.Walla lacks " .. name)
	end
end)

test("Kit.Npc.Walla zones match Kit.Sound.Walla's, and the attribute is the same", function()
	truthy(Kit.Sound ~= nil and Kit.Sound.Walla ~= nil, "Kit.Sound.Walla does not exist")
	local sw = Kit.Sound.Walla
	for name in N.Walla do
		local asset = sw.zones[name]
		truthy(asset ~= nil, "Kit.Sound.Walla.zones lacks '" .. name .. "'")
		truthy(Kit.Sound.Assets[asset] ~= nil, "Kit.Sound.Walla.zones." .. name .. " = '" .. tostring(asset) .. "' is not in Kit.Sound.Assets")
		local sz = Kit.Sound.Zones[name]
		truthy(sz ~= nil, "Kit.Sound.Zones lacks '" .. name .. "'")
		truthy(table.find(sz.sounds, asset) ~= nil, "Kit.Sound.Zones." .. name .. " does not play " .. tostring(asset))
	end
	for name in sw.zones do
		truthy(N.Walla[name] ~= nil, "Kit.Sound.Walla.zones." .. name .. " has no Kit.Npc.Walla zone")
	end
	eq(N.WallaAttribute, sw.attribute, "Kit.Npc.WallaAttribute vs Kit.Sound.Walla.attribute")
end)

-- ---------------------------------------------------------------- shared values
test("the body, walking, seating and dancing values in Kit.Npc equal Kit.ClubLife's", function()
	local shared = {
		"NpcScale", "Default", "NpcHeft", "FaceResponsiveness", "Fade", "AgentRadius", "AgentHeight", "CrowdFolder", "VipLookAttribute", "WalkSpeed", "MovingSpeed",
		"WalkStride", "RunStride", "StrideHipHeight", "RunSpeed", "Tick", "WaypointReach", "WaypointSpacing", "WaypointLookahead", "ProgressMin", "BlockedTime", "StuckTime", "TargetTries",
		"AvoidRadius", "AvoidCone", "AvoidStep", "ApproachGap", "SitReach", "StandTime", "StandRoom", "StandStep", "StandRings", "StandDirs", "SlideTime", "SlidingAttribute", "FloorProbe",
		"SeatChoice",
		"StartMin", "SpotInset", "SpotSpacing", "SpotReach", "FaceJitter", "MoveChange", "DanceSpeed",
		"WalkBackReach", "DriftTimeout", "SettleTime", "Event", "EventDancers", "EventGap", "EventItinerary",
		"VipEventDancers",
	}
	for _, name in shared do
		truthy(CL[name] ~= nil, "Kit.ClubLife." .. name .. " is missing")
		eq(N[name], CL[name], "Kit.Npc." .. name)
	end
end)

test("the house's club guests dance Kit.ClubLife.Dances in order but the crowd's own (ClubOnly)", function()
	local expected = {}
	for _, name in CL.Dances do
		if not table.find(CL.ClubOnly, name) then
			table.insert(expected, name)
		end
	end
	eq(table.concat(N.Dances, ","), table.concat(expected, ","), "Kit.Npc.Dances")
	for _, name in { CL.PairMove, CL.PairPartner } do
		truthy(not table.find(N.Dances, name), "Kit.Npc.Dances holds the crowd's own " .. name)
	end
	truthy(table.find(N.Dances, "Liquid"), "Kit.Npc.Dances leaves out Liquid, which needs no ClubDance")
end)

test("every NpcWalk caller's cfg starts from a Kit table with the path agent's height, Plan.AVATAR_H", function()
	local Plan = PlanModule
	eq(type(N.AgentHeight), "number", "Kit.Npc.AgentHeight is a number (SeatPrompts, Life and Streets clone it)")
	eq(N.AgentHeight, Plan.AVATAR_H, "Kit.Npc.AgentHeight")
	eq(CL.AgentHeight, Plan.AVATAR_H, "Kit.ClubLife.AgentHeight (ClubLife clones it)")
	truthy(N.AgentHeight > N.StandStep, "AgentHeight over StandStep (NpcWalk.clear's box height)")
end)

test("SeatPrompts' bench cfg (SeatPrompt.benchCfg(Kit.Npc)) carries every field its bench path reads", function()
	local cfg = SeatPrompt.benchCfg(N)
	-- the cfg fields read on the press's bench path, by function: NpcWalk.approaches (AgentRadius, ApproachGap,
	-- StandDirs, StandRings, StandRoom), NpcWalk.floorBy (FloorProbe), its sees (AgentHeight), NpcWalk.clear
	-- (AgentHeight, StandStep, StandRoom), NpcWalk.slide (SlideTime, Tick), SeatGroups.bench and its near (ApproachGap,
	-- SitReach, StandRoom) and a curved bench's opening (SeatGroups.mouth: ApproachGap, StandRoom), and SeatPrompts'
	-- own wait before the slide (Tick); FloorExclude below
	for _, name in {
		"AgentRadius", "AgentHeight", "ApproachGap", "FloorProbe", "StandDirs", "StandRings", "StandRoom", "StandStep",
		"SitReach", "SlideTime", "Tick",
	} do
		eq(type(cfg[name]), "number", "the bench cfg's " .. name)
	end
	-- NpcWalk.slide marks the body with SlidingAttribute (the food's Setting claims no seat for a sliding diner)
	eq(type(cfg.SlidingAttribute), "string", "the bench cfg's SlidingAttribute")
	eq(type(cfg.FloorExclude), "table", "the bench cfg's FloorExclude (NpcWalk's raycasts and box checks)")
	eq(N.FloorExclude, nil, "benchCfg leaves Kit.Npc without a FloorExclude")
end)

test("NpcDrive's tolerances (Kit.ClubLife.Drive) are every body cfg's, and the casts see past every body folder", function()
	eq(N.Drive, CL.Drive, "Kit.Npc.Drive is Kit.ClubLife.Drive")
	for _, name in { "Rate", "Speed", "Move", "Refresh" } do
		truthy(type(CL.Drive[name]) == "number" and CL.Drive[name] > 0, "Drive." .. name .. " is a positive number")
	end
	-- an unchanged MoveTo is refreshed, not sent every update: Refresh spans several Ticks
	truthy(CL.Drive.Refresh > CL.Tick, "Drive.Refresh over Tick")
	eq(N.BodyFolders, Kit.Seats.BodyFolders, "Kit.Npc.BodyFolders")
	eq(CL.BodyFolders, Kit.Seats.BodyFolders, "Kit.ClubLife.BodyFolders")
end)

test("a seat in reach of a lift call prompt gets no sit prompt: Kit.Seats.CallClear is the call prompt's reach", function()
	local SE = Kit.Seats
	eq(type(L.CallDistance), "number", "Kit.Lifts.CallDistance")
	eq(SE.CallClear, L.CallDistance, "Kit.Seats.CallClear")
	-- the G lift hall's Lobby_bench1 under its call panel (b1's Play report): a stud off along the wall
	local panel = { X = 58.1, Y = 0, Z = -128.25 }
	eq(SeatPrompt.nearCall({ X = 59, Y = 0, Z = -128.25 }, { panel }, SE.CallClear), true, "the bench under the panel")
	eq(SeatPrompt.nearCall({ X = 58.1 + SE.CallClear + 1, Y = 0, Z = -128.25 }, { panel }, SE.CallClear), false,
		"a seat past the reach")
	-- the G and 181 halls' benches on the second pier (main f98af99): 11.6 from the nearest call prompt, still seats
	eq(SeatPrompt.nearCall({ X = 58.1 + 11.6, Y = 0, Z = -128.25 }, { panel }, SE.CallClear), false,
		"a second-pier bench keeps its prompt")
end)

test("the crowd levels: Normal is the Cap as tuned, the default is a level, Low under it and Busy over it", function()
	eq(N.CrowdScale.Normal, 1, "Kit.Npc.CrowdScale.Normal")
	truthy(N.CrowdScale[N.Crowd.default] ~= nil, "Kit.Npc.Crowd.default is a CrowdScale level")
	truthy(N.CrowdScale.Low > 0 and N.CrowdScale.Low < 1, "Low between 0 and 1")
	truthy(N.CrowdScale.Busy > 1, "Busy over 1")
	for _, key in { "folder", "name", "attribute", "default" } do
		truthy(type(N.Crowd[key]) == "string", "Kit.Npc.Crowd." .. key .. " is a name")
	end
end)

test("the club event: its parties go to club venues, its dancers and gap are set", function()
	for _, venue in string.split(CL.EventItinerary, ">") do
		truthy(N.Venues[venue] and N.Venues[venue].club, "EventItinerary venue " .. venue .. " is a club venue")
	end
	truthy(CL.EventDancers >= 1, "EventDancers at least one")
	truthy(CL.EventGap[1] > 0 and CL.EventGap[1] <= CL.EventGap[2], "EventGap a range")
	for _, key in { "folder", "event", "count" } do
		truthy(type(CL.Event[key]) == "string", "Kit.ClubLife.Event." .. key .. " is a name")
	end
end)

test("the VIP floor: the dance inlay on the VIP ledge, a tile for every VIP dancer, the preferred spots first", function()
	local Plan = PlanModule
	local f, v = CL.VipFloor, Plan.VIP_LEDGE
	eq(f, Plan.CLUB_VIP_DANCE, "VipFloor is Plan.CLUB_VIP_DANCE")
	truthy(f[1] > v[1] and f[3] < v[3] and f[2] > v[2] and f[4] < v[4], "VipFloor inside VIP_LEDGE")
	local spots = ClubSpots.vipSpots(Plan, function(x, y, z)
		return { x, y, z }
	end)
	eq(#spots, #Plan.CLUB_VIP_DANCE_SPOTS, "a spot per inlay tile")
	for i, p in spots do
		truthy(p[1] > f[1] and p[1] < f[3] and p[2] > f[2] and p[2] < f[4], "spot " .. i .. " on VipFloor")
	end
	-- every VIP dancer live at once (the always-on and the event's) has a tile
	truthy(CL.VipDancers + CL.VipEventDancers <= #spots,
		"VipDancers + VipEventDancers (" .. CL.VipDancers + CL.VipEventDancers .. ") within the " .. #spots .. " spots")
	truthy(#CL.VipPreferred >= CL.VipDancers, "a preferred spot for each always-on VIP dancer")
	local seen = {}
	for _, i in CL.VipPreferred do
		truthy(spots[i] ~= nil and not seen[i], "VipPreferred " .. i .. " a distinct spot")
		seen[i] = true
	end
	-- no spot within a dancer's room (half a SpotSpacing) of a VIP seat's approach (ApproachGap past its edge): the
	-- inlay keeps that clear of the booths' open fronts and the rail stools
	local room = CL.ApproachGap + CL.SpotSpacing / 2
	for i, p in spots do
		truthy(p[2] - (Plan.VIP_BOOTH_Y + Plan.BOOTH) > room, "spot " .. i .. " clear of the booths' approaches")
		truthy(Plan.VIP_RAIL_STOOL_Y - Plan.STOOL_HALF - p[2] > room, "spot " .. i .. " clear of the stools' approaches")
	end
end)

test("the NPCs walk at their walking paces: each under RunSpeed, and the walk and run both have ids", function()
	truthy(CL.Default.Walk ~= nil and CL.Default.Run ~= nil, "Kit.ClubLife.Default has a Walk and a Run")
	truthy(CL.MovingSpeed < CL.RunSpeed, "MovingSpeed under RunSpeed")
	-- at height scale 1, the strictest for a rig no shorter than the reference
	for _, name in { "WalkSpeed", "DriftSpeed" } do
		truthy(CL[name] < CL.RunSpeed, "Kit.ClubLife." .. name .. " under RunSpeed")
	end
end)

test("party spacing is the lifts' spot spacing", function()
	eq(N.PartyGap, L.SpotGap, "PartyGap")
	eq(N.PartyRow, L.SpotRow, "PartyRow")
end)

-- ---------------------------------------------------------------- timings
test("Kit.Npc.ArriveLimit == LiftWait + ArriveEntryWait + SettleHold + StarHold + WalkPatience; JobCooldown > 0; ThinFloor <= Cap", function()
	assert(N.ArriveEntryWait > 0, "ArriveEntryWait")
	eq(N.StarHold, N.StuckTime + N.RegroupWait, "StarHold")
	eq(N.ArriveLimit, N.LiftWait + N.ArriveEntryWait + L.SettleHold + N.StarHold + N.WalkPatience, "ArriveLimit")
	-- the lift stage covers every wait the lift stage makes: the build, a summon per car, the ready wait, entry, settle
	eq(N.ArriveLiftLimit, N.ArriveBuildWait + (N.ArriveCars + 1) * N.LiftWait + N.ArriveEntryWait + L.SettleHold, "ArriveLiftLimit")
	truthy(N.ArriveLiftLimit > N.LiftWait * 2 + N.ArriveEntryWait + L.SettleHold, "the lift stage outlasts a single car's waits")
	eq(N.ArriveWalkLimit, N.StarHold + N.WalkPatience, "ArriveWalkLimit")
	truthy(N.JobCooldown > 0, "JobCooldown is " .. tostring(N.JobCooldown))
	truthy(N.ThinFloor <= N.Cap, string.format("ThinFloor %s exceeds Cap %s", tostring(N.ThinFloor), tostring(N.Cap)))
end)

test("a lift's door stays open past a party's walk to or from it", function()
	truthy(L.OpenHold > N.WalkPatience, string.format("Lifts.OpenHold %s <= WalkPatience %s", tostring(L.OpenHold), tostring(N.WalkPatience)))
end)

test("a boarding party holds a lift's doors briefly: under OpenHold and a party's patience on one call", function()
	truthy(L.BoardHold > 0 and L.BoardHold < L.OpenHold and L.BoardHold < N.LiftWait, string.format(
		"BoardHold %s, OpenHold %s, LiftWait %s", tostring(L.BoardHold), tostring(L.OpenHold), tostring(N.LiftWait)))
	truthy(N.BoardPatience == nil, "Kit.Npc still has BoardPatience (BoardHold replaces it)")
	truthy(L.BoardPitch > 0 and L.BoardPitch < L.SpotGap, "BoardPitch is a finer grid than the spots'")
	eq(L.HeldAttribute, "DoorHeld", "the cars' held attribute (the door frames' amber strip reads it)")
end)

test("a landed party holds a lift's doors briefly: under OpenHold and a party's patience on one call", function()
	truthy(L.ExitHold > 0 and L.ExitHold < L.OpenHold and L.ExitHold < N.LiftWait, string.format(
		"ExitHold %s, OpenHold %s, LiftWait %s", tostring(L.ExitHold), tostring(L.OpenHold), tostring(N.LiftWait)))
end)

test("a walker re-plans before it is stuck; no walk timeout is left", function()
	truthy(CL.StuckTime > CL.BlockedTime, string.format("StuckTime %s <= BlockedTime %s", tostring(CL.StuckTime), tostring(CL.BlockedTime)))
	truthy(CL.WalkTimeout == nil and CL.Replans == nil, "Kit.ClubLife still has WalkTimeout or Replans")
	truthy(N.WalkTimeout == nil and N.Replans == nil, "Kit.Npc still has WalkTimeout or Replans")
end)

test("a steered target's room refuses the gaps between the hall's vase plinths; its way is checked under their tops", function()
	local M = N.Manners
	local P = Kit.Plan
	local plinths = P.VASE_PLINTHS
	for i = 2, #plinths do
		local gap = plinths[i][1] - plinths[i - 1][3]
		truthy(M.Room > gap, string.format("Room %s fits the gap %s between plinths %d and %d", M.Room, gap, i - 1, i))
	end
	local lowest = math.huge
	for _, h in Kit.Detail.VASE_PLINTH_H do
		lowest = math.min(lowest, h)
	end
	truthy(M.Low < lowest, string.format("Low %s over the lowest plinth top %s", M.Low, lowest))
	truthy(M.Low > P.STAIR_RISER / 2, "Low under half a riser: a stair's nosings would block it")
	truthy(M.Room > 2 * M.Body, "Room no wider than a body")
end)

test("a walker turns for the next waypoint a tick's walk before it would reach it, inside a waypoint's gap", function()
	local least = CL.WaypointReach + CL.WalkSpeed * CL.Tick
	truthy(CL.WaypointLookahead > least, string.format("WaypointLookahead %s <= WaypointReach + a Tick's walk %s",
		tostring(CL.WaypointLookahead), tostring(least)))
	truthy(CL.WaypointLookahead <= CL.WaypointSpacing, string.format("WaypointLookahead %s > WaypointSpacing %s",
		tostring(CL.WaypointLookahead), tostring(CL.WaypointSpacing)))
end)

-- ---------------------------------------------------------------- sit on any seat (5q)
test("Kit.Seats: the Building is a root; the prompt reaches past a seat's edge; the slide's body folders are named", function()
	local S = Kit.Seats
	truthy(S ~= nil, "no Kit.Seats")
	truthy(table.find(S.Roots, "Dalbit.Building") ~= nil, "Kit.Seats.Roots has no Dalbit.Building")
	truthy(S.Distance > N.ApproachGap + N.SitReach, string.format("Distance %s within ApproachGap + SitReach",
		tostring(S.Distance)))
	truthy(S.Reach >= 0 and S.Tick > 0 and S.HoldDuration >= 0, "Reach, Tick or HoldDuration out of range")
	truthy(type(S.ActionText) == "string" and not string.find(S.ActionText, "\u{00B7}"), "ActionText")
	truthy(table.find(S.BodyFolders, Kit.Streets.Folder) ~= nil, "BodyFolders lacks the street's folder")
	eq(S.LineOfSight, true, "the prompt needs a clear line (a seat through a wall is not shown)")
	truthy(type(S.PointName) == "string" and S.PointName ~= S.Name, "the prompt's point has its own name")
	eq(S.PromptHeight, Kit.Plan.AVATAR_H / 4, "PromptHeight is a seated chest, from AVATAR_H")
end)

-- ---------------------------------------------------------------- the emote wheel (5q)
-- the work animations and the seated guests' (Kit.Emotes.List's comment): never a player's emote
local NOT_EMOTES = { Cook = true, Pour = true, CarryTray = true, Tablet = true, Grill = true, Eat = true, Drink = true, Chat = true }
-- Roblox's default emotes: the names of the Animate script's default emote StringValues
local DEFAULT_EMOTES = { wave = true, point = true, dance = true, dance2 = true, dance3 = true, cheer = true, laugh = true }

test("every emote is a Kit.Npc.Anim key or a default emote, never a work animation", function()
	for i, e in Kit.Emotes.List do
		local what = string.format("List[%d] %s", i, tostring(e.name))
		truthy((e.anim == nil) ~= (e.emote == nil), what .. " names one of anim and emote")
		if e.anim then
			truthy(N.Anim[e.anim] ~= nil, what .. ": anim " .. e.anim .. " is not in Kit.Npc.Anim")
			truthy(not NOT_EMOTES[e.anim], what .. ": " .. e.anim .. " is a work or seated animation")
			eq(e.loop, N.Once[e.anim] == nil, what .. " loop against Kit.Npc.Once")
		else
			truthy(DEFAULT_EMOTES[e.emote], what .. ": " .. e.emote .. " is not a default emote")
		end
		truthy(type(e.loop) == "boolean", what .. " has no loop")
		if e.emote then
			-- the default dances run until stopped; the gestures play once (the Animate script's own emote table)
			eq(e.loop, string.find(e.emote, "^dance") ~= nil, what .. " loop")
		end
		truthy(type(e.name) == "string" and e.name ~= "", what .. " lacks its name")
		truthy(e.gear == nil, what .. " is a gear chip: the glowsticks are the DANCE panel's toggle")
	end
end)

test("the wheel's pages and the DANCE tabs are unique and apart, each used, no page over MaxSlices", function()
	local E = Kit.Emotes
	local sizes, seen = {}, {}
	for _, list in { E.Groups, E.DanceTabs } do
		for _, g in list do
			truthy(not seen[g.key], "group " .. g.key .. " twice")
			seen[g.key] = true
			sizes[g.key] = 0
		end
	end
	for _, e in E.List do
		truthy(sizes[e.group] ~= nil, "List entry " .. e.name .. " is in the unknown group " .. tostring(e.group))
		sizes[e.group] += 1
	end
	for key, n in sizes do
		truthy(n >= 1, "group " .. key .. " is empty")
	end
	for _, g in E.Groups do
		truthy(sizes[g.key] <= E.MaxSlices, string.format("page %s holds %d (MaxSlices %d)", g.key, sizes[g.key], E.MaxSlices))
	end
end)

test("no emote is listed twice, by animation or default name (the pair entry is its own)", function()
	local seen = {}
	for _, e in Kit.Emotes.List do
		local key = (e.anim or e.emote) .. (if e.pair then "+" .. e.pair else "")
		truthy(not seen[key], key .. " is listed twice")
		seen[key] = true
	end
end)

test("the wheel keeps only non-dance emotes, its names short; the tabs CLUB, HARD and MORE hold every dance once", function()
	local E = Kit.Emotes
	local groups = {}
	for _, e in E.List do
		groups[e.group] = groups[e.group] or {}
		table.insert(groups[e.group], e)
	end
	local function keys(group)
		local names = {}
		for _, e in groups[group] or {} do
			table.insert(names, (e.anim or e.emote) .. (if e.pair then "+" .. e.pair else ""))
		end
		return table.concat(names, ",")
	end
	local tabs = {}
	for _, t in E.DanceTabs do
		table.insert(tabs, t.key)
	end
	eq(table.concat(tabs, ","), "Club,Hard,More", "the tabs")
	eq(E.DanceGroups, "Club,Hard,More", "DanceGroups is the tabs")
	eq(keys("Club"), "Jacking,CuttingShapes,BerlinSway,Liquid", "the CLUB tab")
	eq(keys("Hard"), "Hakken,Jumpstyle,Jumpstyle+JumpstyleMirror,RunningMan,TStep,Stomp", "the HARD tab, the pair on it")
	eq(keys("More"), "Bounce,TwoStep,ArmSway,FistPump,Shuffle,Jump,Spin,HandsUpWave,dance,dance2,dance3",
		"the MORE tab: the original dances and the default ones")
	-- every dance once as a solo entry on a tab; the partner half never an entry
	local count = {}
	for _, t in E.DanceTabs do
		for _, e in groups[t.key] do
			if not e.pair then
				local key = e.anim or e.emote
				count[key] = (count[key] or 0) + 1
			end
		end
	end
	for _, name in CL.Dances do
		eq(count[name], 1, name .. " on the tabs")
	end
	for _, name in string.split(E.DanceEmotes, ",") do
		eq(count[name], 1, name .. " on the tabs")
	end
	local dances = #CL.Dances + #string.split(E.DanceEmotes, ",")
	local total = 0
	for _ in count do
		total += 1
	end
	eq(total, dances, "the tabs' solo entries are the dances")
	for _, e in E.List do
		truthy(e.anim ~= CL.PairPartner, CL.PairPartner .. " is listed")
	end
	-- the wheel: gestures only, no dance
	for _, g in E.Groups do
		for _, e in groups[g.key] or {} do
			truthy(not (e.anim and table.find(CL.Dances, e.anim)), e.name .. " is a dance on the wheel")
			truthy(not (e.emote and table.find(string.split(E.DanceEmotes, ","), e.emote)), e.name .. " is a dance on the wheel")
			-- the tests' own: the longest chip label the wheel carries ("Gestures"' names)
			truthy(#e.name <= 10, e.name .. " is long for a chip")
		end
	end
	eq(keys("Gestures"), "Toast,Bow,wave,point,cheer,laugh", "the wheel's one page")
end)

test("exactly one pair entry, on the HARD tab, whose partner half is its own anim key and never listed alone", function()
	local pairs_ = 0
	for _, e in Kit.Emotes.List do
		if e.pair then
			pairs_ += 1
			eq(e.group, "Hard", "pair group")
			truthy(e.anim and e.loop, "the pair dances a looped anim")
			truthy(N.Anim[e.pair] ~= nil, "partner half " .. e.pair .. " is not in Kit.Npc.Anim")
			for _, other in Kit.Emotes.List do
				truthy(other.anim ~= e.pair, e.pair .. " is listed alone")
			end
		end
	end
	eq(pairs_, 1, "pair entries")
end)

test("the glowsticks toggle's remote and attribute are their own", function()
	local E = Kit.Emotes
	truthy(type(E.RemoteSticks) == "string" and #E.RemoteSticks > 0, "Kit.Emotes.RemoteSticks")
	truthy(type(E.SticksAttribute) == "string" and #E.SticksAttribute > 0, "Kit.Emotes.SticksAttribute")
	local remotes = { E.RemotePlaying, E.RemoteStart, E.RemoteSolo, E.RemoteStop }
	truthy(not table.find(remotes, E.RemoteSticks), "RemoteSticks shares another remote's name")
	truthy(E.SticksAttribute ~= E.SpeedAttribute, "SticksAttribute is the speed slider's")
end)

test("the pair's numbers are real and consistent; no name has a middle dot", function()
	local E = Kit.Emotes
	truthy(E.PairRange > 0 and E.PairSlack >= 0 and E.PairGap > 0, "the pair's distances")
	truthy(E.PairGap < E.PairRange, "the joiner is set inside the prompt's range")
	eq(E.SpeedDefault, CL.Client.SliderDefault, "SpeedDefault is the slider's")
	truthy(E.PairActionText == string.upper(E.PairActionText) and E.PairObjectText == string.upper(E.PairObjectText), "prompt text upper case")
	local names = { E.PairActionText, E.PairObjectText }
	for _, list in { E.List, E.Groups, E.DanceTabs } do
		for _, e in list do
			table.insert(names, e.name)
		end
	end
	truthy(not string.find(table.concat(names), "\194\183", 1, true), "no middle dot")
end)

test("the tempo attributes are ClubLife's; the in-ECLIPSE attribute is its own, the DANCE disc always present", function()
	local E = Kit.Emotes
	for _, key in Kit.Sound.Playlists.Eclipse do
		truthy(CL.Client[E.CueMapPrefix .. key] ~= nil, "no cue map attribute for " .. key)
		if CL.Tempo and CL.Tempo[key] then
			eq(CL.Client[E.TempoPrefix .. key], CL.Tempo[key], key .. "'s tempo attribute")
		end
	end
	truthy(type(CL.Client.InClubAttribute) == "string" and CL.Client.InClubAttribute ~= "", "InClubAttribute")
	truthy(not string.find(Kit.Display.EdgePresence, CL.Client.EdgeName .. "=", 1, true), "DANCE comes and goes")
end)

test("the wheel's ring holds its chips: hub, ring and chip shares fit the disc, chips clear each other", function()
	local E = Kit.Emotes
	truthy(E.HubShare / 2 < E.RingShare - E.ChipShare / 2, "the hub touches the chips")
	truthy(E.RingShare + E.ChipShare / 2 <= 0.5, "the chips pass the disc's edge")
	local chord = 2 * E.RingShare * math.sin(math.pi / E.MaxSlices)
	truthy(E.ChipShare < chord, string.format("ChipShare %s >= the chord %s at MaxSlices", tostring(E.ChipShare), tostring(chord)))
	truthy(E.LabelShare <= 1, "the label line overfills a chip")
	truthy(E.LabelShare + E.HubPageGap + E.HubPageShare <= 1, "the hub's lines overfill it")
end)

test("the emote wheel's stop states and priority are real names, and its button shares the dance disc's spacing", function()
	local E = Kit.Emotes
	truthy(E.StopSpeed > 0, "StopSpeed")
	truthy(string.find(E.StopStates, "Jumping", 1, true) and string.find(E.StopStates, "Seated", 1, true), "StopStates")
	eq(E.Priority, "Action", "Priority")
	truthy(table.find(string.split(Kit.Display.EdgeButtons, ","), E.EdgeSelf),
		"Kit.Display.EdgeButtons has no " .. E.EdgeSelf)
	eq(E.ButtonSize, CL.Client.ButtonSize, "ButtonSize")
	eq(E.ButtonGap, CL.Client.ButtonGap, "ButtonGap")
	eq(E.ScreenMargin, CL.Client.ScreenMargin, "ScreenMargin")
end)

test("the B2B booth: Hina and a B2B look per other DJ, its moves loaded, every body clear of the booth", function()
	local B = Kit.ClubLife.B2B
	eq(#ClubLookData.B2B_LOOKS, B.Djs - 1, "B2B looks")
	for _, l in ClubLookData.B2B_LOOKS do
		eq(l.role, ClubLookData.DJ, l.name .. "'s role")
	end
	truthy(Kit.ClubLife.Anim[B.DropMove] ~= 0, "the drop move has an id")
	for side, gap in B.Clearance do
		truthy(gap >= 0, "overlaps the booth's " .. side)
	end
	eq(#B.Wait, B.Djs - 1, "a waiting spot per DJ beside the primary")
	for _, w in B.Wait do
		truthy(math.abs(math.abs(w[2] - B.Deck[2]) - B.BodySpan) < 1e-9, "waiting shoulder to shoulder with the primary")
	end
	truthy(B.Wait[B.EntrySide] ~= nil, "the entry side is a waiting spot's side")
	truthy(B.HandoverPhrases >= 1 and B.PhraseBeats > 0, "the phrase and the handover count")
	truthy(B.TempoRange[2] == 2 * B.TempoRange[1], "the tempo range is one octave")
	truthy(B.NominalBpm >= B.TempoRange[1] and B.NominalBpm < B.TempoRange[2], "the nominal tempo is in the range")
	for _, name in B.LoungeMoves do
		truthy((Kit.Npc.Anim[name] or 0) ~= 0, "lounge move " .. name .. " has an id in Kit.Npc.Anim")
	end
	-- the DJ gear set (DjGearTimes' names): each uploaded but Kit.ClubLife.Gear.OffGear's (skipped while 0), its id
	-- no other animation's
	local owner = {}
	for _, anims in { Kit.ClubLife.Anim, Kit.Npc.Anim } do
		for name, id in anims do
			if id ~= 0 and owner[id] ~= name then
				truthy(owner[id] == nil, name .. " shares its id with " .. tostring(owner[id]))
				owner[id] = name
			end
		end
	end
	for name in DjGearTimes do
		truthy(Kit.ClubLife.Anim[name] ~= nil, "gear animation " .. name .. " has a Kit.ClubLife.Anim key")
		truthy(Kit.ClubLife.Anim[name] ~= 0 or table.find(Kit.ClubLife.Gear.OffGear, name) ~= nil,
			"gear animation " .. name .. " has an id in Kit.ClubLife.Anim")
	end
	truthy(B.EarlyChance > 0 and B.EarlyChance < 1, "the early chance")
	truthy(B.EarlyWindow[1] > 0 and B.EarlyWindow[1] < B.EarlyWindow[2], "the early window")
end)

test("the tablet places' seat prompts, titles and tops; the cart's bar makes everything (brief 23 answer 11)", function()
	local T, V, Bar = Kit.Food.Table, Kit.Food.Menu, Kit.Food.Kitchen.Bar
	truthy(T.SeatPromptTag ~= Kit.Seats.Name and T.SeatPromptTag ~= T.TabletPlaceTag, "the seat MENU prompt's own tag")
	truthy(T.TabletPlaceTitleAttribute ~= T.TabletPlaceAttribute and T.TabletPlaceTabletAttribute ~= T.TabletPlaceKeyAttribute,
		"the Attachment's attributes are distinct")
	local plan = PlanModule
	truthy(T.SeatTop.Min > plan.FOOTREST_Z and T.SeatTop.Min < plan.LOUNGE_TABLE_H,
		"the hall lounge's low table is a top, a foot rail is none")
	truthy(T.SeatTop.Step > 0 and T.SeatTop.Tol > 0 and T.SeatTop.Clear > T.SeatTop.Tol, "the top search's numbers")
	for _, top in { plan.COUNTER_Z, plan.TABLE_TOP_Z + plan.TABLE_TOP_T, plan.LOUNGE_TABLE_H, plan.SOBAN_Z } do
		truthy(T.SeatTop.Over >= top + T.SeatTop.Clear, "the casts start Clear over every top a diner eats at")
	end
	truthy(Bar.All.Cart == true and Bar.Places.Cart == true, "the cart makes everything at its bar")
	for place in Bar.All do
		truthy(Bar.Places[place], place .. " is a bar place")
	end
	for _, place in string.split(V.Places, ",") do
		truthy(type(V.PlaceNames[place]) == "string" and #V.PlaceNames[place] <= V.WhereNameMax, place .. "'s words")
	end
end)

-- ---------------------------------------------------------------- the host desk (brief 29)
test("Kit.Party: five private rooms (the north four and the soban room), the glow a Kit.Light fixture, the plate's names", function()
	local P = Kit.Party
	local Plan = PlanModule
	eq(#P.Rooms, #Plan.NORTH_ROOMS + 1, "the north rooms and the soban room")
	local ids = {}
	for _, room in P.Rooms do
		truthy(not ids[room.id], "room id " .. room.id .. " is unique")
		ids[room.id] = true
		truthy(room.rect[1] < room.rect[3] and room.rect[2] < room.rect[4], room.id .. "'s rect is a rect")
		truthy(string.match(room.screens, "^%a+Room%d+_Screens$") ~= nil, room.id .. " names a Build screens chunk")
		eq(math.abs(room.out[1]) + math.abs(room.out[2]), 1, room.id .. "'s corridor is one plan axis away")
		truthy(not string.find(room.name, "\u{00B7}"), room.id .. "'s name has no middle dot")
	end
	eq(P.Rooms[#P.Rooms].screens, "WestRoom" .. (Plan.WEST_PLATFORM_ROOM + 1) .. "_Screens", "the soban room is west room 2")
	local light = Kit.Light[P.GlowLight]
	truthy(light ~= nil, "GlowLight is a Kit.Light fixture")
	eq(light.Shadows, false, "the glow casts no shadow (behind fabric)")
	truthy(P.Plate.Tag ~= "" and P.Plate.RoomAttribute ~= "" and P.Plate.GuiName ~= "", "the plate's names")
	eq(P.Plate.MinLine, 0.75 * Kit.Detail.SIGN_LINE, "the plate's minimum line (b29-plates-4)")
	truthy(P.Plate.MinLine < P.Plate.Line, "the minimum is under the line")
	truthy(P.DeskReach > 0 and P.Window > 0 and P.MinGroup >= 2, "the group's values")
	truthy(P.LeadRise > 0 and P.LeadRise < Plan.Z_MAIN - Plan.Z_LOWER, "LeadRise is under a storey")
	truthy(P.TableKey ~= "E", "TABLE FOR N keeps off the DESK prompt's default key")
	-- the marker over the table top: its lower edge over the tablet's slab, its upper edge under the lowered hood
	local tab = Kit.Food.Models.Tablet
	local tabletH = tab.Foot.T + tab.D * math.sin(math.rad(tab.Tilt))
	truthy(P.MarkerLift - P.MarkerHeight / 2 > tabletH, "the marker clears the tablet")
	truthy(P.MarkerLift + P.MarkerHeight / 2 < Plan.HOOD_Z[1] - Kit.Detail.HOOD_DROP - (Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T),
		"the marker stays under the lowered hood")
	truthy(Kit.Light[P.Plate.WashLight] ~= nil and Kit.Light[P.Plate.WashLight].Shadows == false,
		"the plate's washer is a Kit.Light fixture with no shadow")
	truthy(P.Plate.WashOut > 0, "the washer stands out from the plate")
	for _, text in { P.TableFormat, P.DeskAction, P.MarkerText, P.MarkerSeatText, P.JoinTitle, P.CancelText,
		P.NoPlayersText, P.InviteFormat, P.InviteTable, P.JoinText, P.NotNowText, P.DeskTitle, P.FreeText, P.BookedText,
		P.BookedYouText, P.BookText, P.ReleaseText } do
		local words = string.gsub(text, "%%%a", "") -- a format's slot (%d, %s) is not a word
		eq(string.upper(words), words, "screen text in capitals: " .. text)
	end
end)

-- ---------------------------------------------------------------- the tipsy NPC walk (6b3-E)
-- LifeBodies.tipsyWalk: at the wobbly walk's level an NPC's Walk base track is WobblyWalk and its speed the player's
-- rule (Tipsy.walkSpeed through SprintRules.base). NpcBody.gait rates every Walk track by Kit.Npc.WalkStride, so
-- WobblyWalk's stride must be that; and NpcWalk gives up only on no progress (ProgressMin within BlockedTime), so the
-- slower walk must still make it. The rig's height scale is NpcScale (Model:ScaleTo scales a rig of StrideHipHeight).
test("the tipsy NPC walk: WobblyWalk at the default walk's stride, slower than a stroll, still making progress", function()
	local R, N = Kit.Food.Tipsy, Kit.Npc
	eq(R.Walk.Anim, N.Anim.WobblyWalk, "the NPC walk loop is the player's")
	truthy(R.Walk.Anim ~= 0, "WobblyWalk has its uploaded id")
	eq(R.Walk.Hip, N.StrideHipHeight, "one height scale for both rules")
	truthy(math.abs(R.Walk.Stride / R.Walk.Cycle - N.WalkStride) < 1e-9, "WobblyWalk's stride is the walk's")
	eq(Tipsy.effects(R, R.Effects.Walk, false).Walk, true, "the walk shows at its level")
	eq(Tipsy.effects(R, R.Effects.Walk - 1, false).Walk, false, "and not below it")
	local scale = N.NpcScale
	local speed = SprintRules.base(N.WalkSpeed, Tipsy.walkSpeed(R, scale))
	truthy(speed <= N.WalkSpeed, "a tipsy NPC walks no faster than its stroll")
	truthy(speed > N.MovingSpeed, "fast enough that its walk plays")
	truthy(speed * N.BlockedTime > N.ProgressMin, "it gains ProgressMin within BlockedTime, so no walk gives up")
	local name, rate = NpcBody.gait(speed, scale, true, N)
	eq(name, NpcBody.Track.Walk, "it walks, not runs")
	truthy(math.abs(rate - speed / Tipsy.walkSpeed(R, scale)) < 1e-9, "gait's rate is the wobbly walk's own")
end)

-- ---------------------------------------------------------------- totals
test("Kit.Npc.Speech.Greeters: roster roles saying StaffLines actions that have lines", function()
	local roles = {}
	for _, e in N.Staff do
		roles[e.role] = true
	end
	for role, action in N.Speech.Greeters do
		truthy(roles[role] ~= nil, "Greeters names role '" .. role .. "', which no Kit.Npc.Staff entry has")
		truthy(StaffLines.ACTION[action] ~= nil, "Greeters." .. role .. " says '" .. action .. "', not a StaffLines action")
		truthy(StaffLines.LINES[action] ~= nil and #StaffLines.LINES[action] > 0, action .. " has no lines")
	end
end)

test("Kit.ShowVenues' HypeAction: a StaffLines action naming its venue's Kit.ShowCrowd label alone", function()
	for _, shown in Kit.ShowCrowd.Venues do
		local action = Kit.ShowVenues[shown.id].Djs.HypeAction
		if action ~= nil then
			truthy(StaffLines.ACTION[action] ~= nil, shown.id .. " says '" .. action .. "', not a StaffLines action")
			local named = 0
			for _, line in StaffLines.LINES[action] do
				if string.find(line, shown.label, 1, true) ~= nil then
					named += 1
				end
				for _, other in Kit.ShowCrowd.Venues do
					truthy(
						other.id == shown.id or string.find(line, other.label, 1, true) == nil,
						shown.id .. "'s line '" .. line .. "' names " .. other.label
					)
				end
			end
			truthy(named > 0, shown.id .. "'s lines never name " .. shown.label)
		end
	end
	truthy(Kit.ShowVenues.hanmadang.Djs.HypeAction ~= nil, "the stadium has no hype action of its own")
	truthy(Kit.ShowVenues.eclipse.Djs.HypeAction == nil, "ECLIPSE keeps DjHype")
end)

test("Kit's copies of the NPC names equal NpcNames' (the NPC tag, the sit prompt attribute, the house folder)", function()
	truthy(Kit.Npc.Tag == NpcNames.Tag.Npc, "Kit.Npc.Tag is not NpcNames.Tag.Npc")
	truthy(Kit.Sound.Footsteps.npcTag == NpcNames.Tag.Npc, "Kit.Sound.Footsteps.npcTag is not NpcNames.Tag.Npc")
	truthy(Kit.Seats.ClientAttribute == NpcNames.Attr.SitPromptName, "Kit.Seats.ClientAttribute is not SitPromptName's")
	truthy(table.find(Kit.Seats.BodyFolders, NpcNames.Inst.DalbitHouse) ~= nil, "BodyFolders lacks the house's folder")
	truthy(Kit.Npc.Client[NpcNames.Attr.HostLine] ~= nil, "Kit.Npc.Client has no HostLine greeting")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
