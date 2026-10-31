-- Offline tests for the right-edge discs' places (the pure module studio/player/client/EdgeSlot.luau), on Kit's own
-- values: Kit.Display.EdgeButtons, Kit.Display's spacing and scale clamp, Kit.Atmosphere.Panel.EdgeName (the
-- STAFF disc, the one only some players have) and Kit.ClubLife.Client.EdgeName (the DANCE disc, shown only in the
-- club). Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- studio/lifts/tests/hud.luau's). Run from the repo root:
--     luau studio/player/tests/edge.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EdgeSlot = require("../client/EdgeSlot")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local P = Kit.Display
local EDGE: string = Kit.Display.EdgeButtons
local STAFF: string = Kit.Atmosphere.Panel.EdgeName
local DANCE: string = Kit.ClubLife.Client.EdgeName
-- A longer list than the house's (its own and five more), so the overflow is proven past a second column.
local LONG = EDGE .. ",Fifth,Sixth,Seventh,Eighth,Ninth"
-- The screens: width and height (the viewport, which sets the HUD scale), and the topbar's inset over them (Roblox's,
-- not a Kit value): desktops, a tablet, landscape phones and a portrait phone.
local TOPBAR = 58
local SCREENS = {
	{ 1920, 1080 },
	{ 1366, 768 },
	{ 1024, 768 },
	{ 844, 390 },
	{ 667, 375 },
	{ 390, 844 },
}

local function scale(viewH: number): number
	return math.clamp(viewH / P.ReferenceHeight, P.MinScale, P.MaxScale)
end

-- every disc of `order` this player has (STAFF for staff, DANCE in the club), in order, placed on a screen w x viewH
local function placeAll(order: string, staff: boolean, dance: boolean, w: number, viewH: number)
	local h, s = viewH - TOPBAR, scale(viewH)
	local has = { [STAFF] = staff, [DANCE] = dance }
	local discs = {}
	for _, name in string.split(order, ",") do
		if has[name] ~= false then
			local slot = EdgeSlot.place(order, name, has, h, s, P)
			truthy(slot ~= nil, name .. " placed")
			-- its box on the screen, px from the top left
			local right, centre = w - slot.inset, h / 2 - slot.rise
			table.insert(discs, { name = name, slot = slot, right = right, left = right - slot.size,
				top = centre - slot.size / 2, bottom = centre + slot.size / 2 })
		end
	end
	return discs, h, s
end

-- on screen, apart from each other, no lower than one pitch under the middle (the dance disc's spot) and in order,
-- for every disc of `order`
local function check(order: string, staff: boolean, dance: boolean, w: number, viewH: number)
	local discs, h, s = placeAll(order, staff, dance, w, viewH)
	local where = w .. "x" .. viewH .. (if staff then " staff" else "") .. (if dance then " club" else "")
	local margin, size, pitch = P.ScreenMargin * s, P.ButtonSize * s, (P.ButtonSize + P.ButtonGap) * s
	for i, d in discs do
		truthy(d.top >= margin - 1e-9, d.name .. " ScreenMargin under the top at " .. where)
		truthy(d.bottom <= h / 2 + pitch + size / 2 + 1e-9, d.name .. " no lower than the lowest row at " .. where)
		truthy(d.bottom <= h - margin + 1e-9, d.name .. " ScreenMargin over the bottom at " .. where)
		truthy(d.left >= 0 and d.right <= w - margin + 1e-9, d.name .. " inside the width at " .. where)
		near(d.slot.size, size, d.name .. "'s size at " .. where)
		for j = i + 1, #discs do
			local o = discs[j]
			local apart = d.right <= o.left + 1e-9 or o.right <= d.left + 1e-9 or d.bottom <= o.top + 1e-9
				or o.bottom <= d.top + 1e-9
			truthy(apart, d.name .. " clear of " .. o.name .. " at " .. where)
		end
		-- the order: the next disc further up the edge column (or an even column's next down), or one column in
		local n = discs[i + 1]
		if n then
			local a, b = d.slot, n.slot
			local up = a.column % 2 == 1
			local next = if b.column == a.column then (if up then b.rise > a.rise else b.rise < a.rise)
				else b.column == a.column + 1 and b.inset > a.inset
			truthy(next, n.name .. " follows " .. d.name .. " at " .. where)
		end
	end
	return discs
end

test("index: a disc's place among the discs this player has", function()
	local order = "A,B,C,D" -- the tests' own list
	truthy(EdgeSlot.index(order, "C", { A = true }) == 3, "every disc before it had: third")
	truthy(EdgeSlot.index(order, "C", { A = false }) == 2, "one lacked: second")
	truthy(EdgeSlot.index(order, "D", {}) == 4, "a disc not named in has counts")
	truthy(EdgeSlot.index(order, "A", { A = false }) == 1, "a disc's own place, had or not")
	truthy(EdgeSlot.index(order, "E", {}) == nil, "a name not in the list")
	truthy(EdgeSlot.place(order, "E", {}, 1000, 1, P) == nil, "no place for a name not in the list")
	truthy(table.find(string.split(EDGE, ","), STAFF), "the STAFF disc is in Kit.Display.EdgeButtons")
	truthy(table.find(string.split(EDGE, ","), DANCE), "the DANCE disc is in Kit.Display.EdgeButtons")
end)

-- every combination of the discs that come and go: staff or not, in the club or not
local CASES = { { true, true }, { true, false }, { false, true }, { false, false } }

test("every disc on screen, clear of the others, in order: house list, staff and not, in the club and not", function()
	for _, screen in SCREENS do
		for _, case in CASES do
			check(EDGE, case[1], case[2], screen[1], screen[2])
		end
	end
end)

test("the same past a second column: a longer list", function()
	for _, screen in SCREENS do
		for _, case in CASES do
			check(LONG, case[1], case[2], screen[1], screen[2])
		end
	end
	local discs = check(LONG, true, true, 667, 375)
	truthy(discs[#discs].slot.column >= 3, "667x375 needs a third column")
end)

-- EdgeButtons' first disc stands lowest in every layout (the settings gear, by its order in Kit: the user wants it at
-- the bottom of the column)
test("the list's first disc is the lowest on every screen, staff and not, past any overflow", function()
	local gear = string.split(EDGE, ",")[1]
	for _, screen in SCREENS do
		for _, case in CASES do
			local discs = placeAll(EDGE, case[1], case[2], screen[1], screen[2])
			local mine
			for _, d in discs do
				if d.name == gear then
					mine = d
				end
			end
			truthy(mine ~= nil, "the gear placed at " .. screen[1])
			for _, d in discs do
				if d ~= mine then
					truthy(d.bottom <= mine.bottom, d.name .. " not below the gear at " .. screen[1] .. "x" .. screen[2])
				end
			end
		end
	end
end)

test("one column where the screen allows it: the rule's own place (desktops and a tablet)", function()
	for _, screen in { { 1920, 1080 }, { 1366, 768 }, { 1024, 768 } } do
		for _, case in CASES do
			local discs, _, s = placeAll(EDGE, case[1], case[2], screen[1], screen[2])
			for i, d in discs do
				near(d.slot.inset, P.ScreenMargin * s, d.name .. " on the edge at " .. screen[1])
				near(d.slot.rise, (i - 2) * (P.ButtonSize + P.ButtonGap) * s, d.name .. " its index up at " .. screen[1])
			end
		end
	end
end)

-- the disc named `name` among `discs`
local function find(discs, name: string)
	for _, d in discs do
		if d.name == name then
			return d
		end
	end
	return nil
end

-- in ECLIPSE: the gear lowest, one pitch under DANCE, and DANCE at the dance disc's spot (the edge's middle,
-- ScreenMargin in), staff or not
test("in the club: the gear lowest, one pitch under DANCE at the dance disc's spot", function()
	local gearName = string.split(EDGE, ",")[1]
	for _, screen in SCREENS do
		for _, staff in { true, false } do
			local discs, _, s = placeAll(EDGE, staff, true, screen[1], screen[2])
			local pitch = (P.ButtonSize + P.ButtonGap) * s
			local gear, dance = find(discs, gearName), find(discs, DANCE)
			local where = screen[1] .. "x" .. screen[2] .. (if staff then " staff" else "")
			truthy(gear == discs[1] and dance == discs[2], "the gear then DANCE at " .. where)
			near(dance.slot.inset, P.ScreenMargin * s, "DANCE on the edge at " .. where)
			near(dance.slot.rise, 0, "DANCE at the middle at " .. where)
			near(gear.slot.inset, dance.slot.inset, "the gear under DANCE at " .. where)
			near(gear.slot.rise, dance.slot.rise - pitch, "the gear one pitch under DANCE at " .. where)
		end
	end
end)

-- outside the club: no DANCE; the gear at the same lowest spot and the next disc (STAFF for staff) at DANCE's
test("outside the club: the gear at the same lowest spot, the next disc over it", function()
	local order = string.split(EDGE, ",")
	for _, screen in SCREENS do
		for _, staff in { true, false } do
			local club = placeAll(EDGE, staff, true, screen[1], screen[2])
			local out = placeAll(EDGE, staff, false, screen[1], screen[2])
			local where = screen[1] .. "x" .. screen[2] .. (if staff then " staff" else "")
			truthy(out[1].name == order[1], "the gear first at " .. where)
			near(out[1].slot.rise, club[1].slot.rise, "the gear's spot kept at " .. where)
			near(out[1].slot.inset, club[1].slot.inset, "the gear's column kept at " .. where)
			truthy(find(out, DANCE) == nil, "no DANCE at " .. where)
			-- the list's next disc this player has, DANCE gone
			local next
			for i = 2, #order do
				if order[i] ~= DANCE and (staff or order[i] ~= STAFF) then
					next = order[i]
					break
				end
			end
			truthy(next ~= nil and (not staff or next == STAFF), "STAFF next for staff in the list")
			truthy(out[2].name == next, next .. " next at " .. where)
			near(out[2].slot.rise, find(club, DANCE).slot.rise, next .. " at DANCE's spot at " .. where)
		end
	end
end)

-- a screen too short for every disc: the column's lowest rows as above, the rest one column in, all clear
test("a short screen: the second column still holds the overflow", function()
	for _, screen in { { 667, 375 }, { 640, 360 }, { 844, 390 } } do
		local discs, h, s = placeAll(EDGE, true, true, screen[1], screen[2])
		local where = screen[1] .. "x" .. screen[2]
		truthy(EdgeSlot.rows(h, s, P) < #discs, "too short for every disc at " .. where)
		truthy(discs[#discs].slot.column == 2, "the last disc one column in at " .. where)
		check(EDGE, true, true, screen[1], screen[2])
		check(LONG, true, true, screen[1], screen[2])
	end
end)

-- a disc that comes and goes leaves no gap: the disc after it in the list takes its place
test("a disc the player lacks or that is hidden takes no place: the next takes its spot", function()
	for _, screen in SCREENS do
		for _, gone in { STAFF, DANCE } do
			local full = placeAll(EDGE, true, true, screen[1], screen[2])
			local less = placeAll(EDGE, gone ~= STAFF, gone ~= DANCE, screen[1], screen[2])
			truthy(#less == #full - 1, gone .. " left out at " .. screen[1])
			for i, d in full do
				if d.name == gone then
					local next = less[i]
					if next then
						near(next.slot.inset, d.slot.inset, next.name .. " at " .. gone .. "'s column, " .. screen[1])
						near(next.slot.rise, d.slot.rise, next.name .. " at " .. gone .. "'s height, " .. screen[1])
					end
				end
			end
		end
	end
end)

test("a landscape phone: the overflow goes one column in, from the top down", function()
	local discs, h, s = placeAll(EDGE, true, true, 844, 390)
	local pitch = (P.ButtonSize + P.ButtonGap) * s
	local rows = EdgeSlot.rows(h, s, P)
	truthy(rows < #discs, "the column is too short for every disc")
	for i, d in discs do
		local second = i > rows
		near(d.slot.inset, P.ScreenMargin * s + (if second then pitch else 0), d.name .. "'s column")
	end
	near(discs[1].slot.rise, -pitch, "the first disc one pitch under the middle")
	near(discs[rows + 1].slot.rise, (rows - 2) * pitch, "the first overflow beside the edge column's top")
end)

test("the spacing system: every disc's inset, rise and size whole Units at scale 1, on every screen", function()
	for _, screen in SCREENS do
		local discs = placeAll(EDGE, true, true, screen[1], screen[2])
		for _, d in discs do
			-- at the HUD scale s every length is s times a whole number of Units
			local s = scale(screen[2])
			for _, v in { d.slot.inset, d.slot.rise, d.slot.size } do
				local units = v / s / P.Unit
				near(units, math.round(units), d.name .. " on the grid at " .. screen[1] .. "x" .. screen[2])
			end
		end
	end
	near((P.ButtonSize + P.ButtonGap) % P.Unit, 0, "the pitch on the grid")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
