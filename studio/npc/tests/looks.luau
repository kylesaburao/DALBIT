-- Offline tests for the house's looks (phase 6a): HouseLookData's customers and staff, checked against what NpcLooks
-- can wear, the Kit.Npc.Staff roster, Garments' kinds and the club's 13 looks. Run from the repo root:
--     luau studio/npc/tests/looks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. NpcLooks, ClubLooks
-- and Kit touch Roblox at load, so what this checks against them is typed here as the tests' own, by hand from those
-- files: the kinds NpcLooks.describe takes per slot, the roster's count per uniform, and the club's looks.
local HouseLookData = require("../HouseLookData")
local Garments = require("../Garments")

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

local function check(cond: any, what: string)
	if not cond then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- what the looks are checked against
-- the kinds NpcLooks.describe takes in each slot (its CONSTANTS and the body's properties)
local SLOT_KINDS = {
	head = { ClassicHead = true },
	face = { ClassicFace = true },
	pants = { ClassicPants = true },
	hair = { Hair = true },
	accessories = { Hat = true, Face = true, Back = true },
	layered = {
		TShirt = true,
		Shirt = true,
		Sweater = true,
		Jacket = true,
		Pants = true,
		Shorts = true,
		DressSkirt = true,
	},
}
local BODY_PARTS = { "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } -- each body slot takes its own name's kind
local SCALES = { "height", "width", "depth", "head", "proportion", "bodyType" }

-- Kit.Npc.Staff's roster, counted by uniform (its look key)
local ROSTER = {
	HwaHost = 1,
	HwaFront = 11, -- the nine servers and the glass bar's two bartenders
	Kitchen = 3, -- two line cooks and the pass
	UmbraBar = 1,
	EclipseStaff = 4, -- the service bar's two bartenders, the coat check, the VIP host
	EclipseSecurity = 1,
	HallDj = 1,
}

-- the uniforms whose looks vary their clothes: ECLIPSE's staff, all in black, in a black tee, knit or shirt
local VARIED = { EclipseStaff = true }

-- each uniform's Part garments (the user's round 2 and round 4, Q14)
local UNIFORM_GARMENTS = { HwaFront = "Apron", Kitchen = "ChefFront", UmbraBar = "Waistcoat" }

-- ClubLooks.LOOKS: name, face id, hair id, skin (0..255 channels) and layered ids, innermost first
local CLUB = {
	{ "Seoyeon", 86487766, 9244111257, "245,228,214", { 9274510026, 9240757332 } },
	{ "Yui", 4018627046, 7193442167, "240,219,200", { 7272465495, 11625093004, 8516648620 } },
	{ "Mei", 209994875, 1772372988, "236,210,182", { 7272465495, 9240758221 } },
	{ "Jiwoo", 209995366, 80922251, "233,205,178", { 9274510026, 9118511264, 7272475646 } },
	{ "Aoi", 7317793, 9244097555, "242,214,186", { 8721962419, 11625093004, 8516620262 } },
	{ "Xinyi", 86487766, 7193448258, "240,219,200", { 7192695838, 9240758221 } },
	{ "Haeun", 4018627046, 80922343, "236,210,182", { 7272465495, 9240757332, 8516648620 } },
	{ "Jiayi", 209995366, 9244111257, "233,205,178", { 9274510026, 9240758221, 8516620262 } },
	{ "Minjun", 86487700, 7193401217, "242,214,186", { 9112474888, 7192553841 } },
	{ "Sota", 7074786, 9243976603, "245,228,214", { 9112474888, 7192549218 } },
	{ "Wei", 144075659, 9243992729, "236,210,182", { 9240757332 } },
	{ "Dohyun", 7074764, 6993758617, "233,205,178", { 9118511264 } },
	{ "Hina", 209994875, 1772372988, "242,214,186", { 7272465495, 9118511264, 7272475646 } },
}


-- ---------------------------------------------------------------- helpers
local function skinKey(c): string
	return string.format("%d,%d,%d", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

local function idList(items): string
	local ids = {}
	for _, it in items do
		table.insert(ids, tostring(it.id))
	end
	return table.concat(ids, ",")
end

-- every house look with where it is: { look, where }
local function allLooks()
	local out = {}
	for i, l in HouseLookData.CUSTOMERS do
		table.insert(out, { look = l, where = "customer " .. i .. " " .. tostring(l.name) })
	end
	for key, pool in HouseLookData.STAFF do
		for i, l in pool do
			table.insert(out, { look = l, where = key .. " " .. i .. " " .. tostring(l.name) })
		end
	end
	return out
end

-- every item a look wears, with its slot's allowed kinds: { item, kinds, slot }
local function wornItems(l)
	local out = {}
	local function add(it, kinds, slot)
		table.insert(out, { item = it, kinds = kinds, slot = slot })
	end
	add(l.head, SLOT_KINDS.head, "head")
	add(l.face, SLOT_KINDS.face, "face")
	if l.pants then
		add(l.pants, SLOT_KINDS.pants, "pants")
	end
	add(l.hair, SLOT_KINDS.hair, "hair")
	for _, it in l.layered do
		add(it, SLOT_KINDS.layered, "layered")
	end
	for _, it in l.accessories do
		add(it, SLOT_KINDS.accessories, "accessories")
	end
	if l.body then
		for _, part in BODY_PARTS do
			add(l.body[part], { [part] = true }, "body." .. part)
		end
	end
	if l.shoes then
		add(l.shoes.left, { LeftShoe = true }, "shoes.left")
		add(l.shoes.right, { RightShoe = true }, "shoes.right")
	end
	return out
end

-- ---------------------------------------------------------------- tests
test("every look has every slot NpcLooks needs, and an intent", function()
	for _, e in allLooks() do
		local l, w = e.look, e.where
		check(type(l.name) == "string" and #l.name > 0, w .. ": no name")
		check(l.skin and type(l.skin.R) == "number", w .. ": no skin")
		for _, s in SCALES do
			check(type(l.scales[s]) == "number" and l.scales[s] > 0, w .. ": no scale " .. s)
		end
		check(l.head and l.face and l.hair, w .. ": a classic slot is empty")
		check(#l.layered > 0, w .. ": no layered clothes")
		check(type(l.accessories) == "table", w .. ": no accessories list")
		check(type(l.garments) == "table", w .. ": no garments list")
		check(type(l.intent) == "string" and #l.intent > 0, w .. ": no intent")
		check(not string.find(l.intent, "\n"), w .. ": the intent is more than one line")
	end
end)

test("every item id is a positive integer of a kind its slot takes", function()
	for _, e in allLooks() do
		for _, x in wornItems(e.look) do
			local it = x.item
			check(it, `{e.where}: {x.slot} is empty`)
			local whole = type(it.id) == "number" and it.id == math.floor(it.id)
			check(whole and it.id > 0, `{e.where}: {x.slot} id {it.id}`)
			check(x.kinds[it.kind], `{e.where}: {x.slot} {it.name} is {it.kind}`)
			check(type(it.name) == "string" and #it.name > 0, `{e.where}: {x.slot} {it.id} has no name`)
		end
	end
end)

test("an id has one name and one kind everywhere", function()
	local seen = {}
	for _, e in allLooks() do
		for _, x in wornItems(e.look) do
			local it = x.item
			local was = seen[it.id]
			if was then
				eq(it.name, was.name, `{it.id}'s name`)
				eq(it.kind, was.kind, `{it.id}'s kind`)
			end
			seen[it.id] = it
		end
	end
end)

test("the customers: catalog.md's 40, 21 women and 19 men, 12 skin tones, no classic pants", function()
	local customers = HouseLookData.CUSTOMERS
	eq(#customers, 40, "customers")
	local women, skins, tones = 0, {}, 0
	for _, l in customers do
		if l.body.Torso.name == "Woman Torso" then
			women += 1
		else
			eq(l.body.Torso.name, "Man Torso", l.name .. "'s torso: the Woman or the Man body")
		end
		local k = skinKey(l.skin)
		if not skins[k] then
			skins[k] = true
			tones += 1
		end
		eq(l.pants, nil, l.name .. "'s classic pants (they paint shoes and cloth under the layered ones)")
		eq(l.role, nil, l.name .. "'s role")
		eq(#l.garments, 0, l.name .. "'s garments")
	end
	eq(women, 21, "women")
	eq(#customers - women, 19, "men")
	eq(tones, 12, "skin tones")
	eq(customers[1].name, "Eunji", "the first")
	eq(customers[40].name, "Idris", "the last")
end)

test("every customer wears shoes, a left and a right of one pair", function()
	local shod = 0
	for _, l in HouseLookData.CUSTOMERS do
		if l.shoes then
			shod += 1
			check(l.shoes.left.id ~= l.shoes.right.id, l.name .. ": one shoe twice")
		end
	end
	eq(shod, 40, "customers with shoes")
end)

test("every name is unique, the club's included", function()
	local names = {}
	for _, c in CLUB do
		names[c[1]] = "club"
	end
	for _, e in allLooks() do
		check(not names[e.look.name], `{e.where}: {e.look.name} is taken ({names[e.look.name]})`)
		names[e.look.name] = e.where
	end
end)

test("no twins: no two looks, house or club, share face, hair and skin", function()
	local seen = {}
	for _, c in CLUB do
		local k = `{c[2]}|{c[3]}|{c[4]}`
		check(not seen[k], `club {c[1]} twins {seen[k]}`)
		seen[k] = "club " .. c[1]
	end
	for _, e in allLooks() do
		local l = e.look
		local k = `{l.face.id}|{l.hair.id}|{skinKey(l.skin)}`
		check(not seen[k], `{e.where} twins {seen[k]}`)
		seen[k] = e.where
	end
end)

test("no customer repeats a club look (its hair and its whole outfit)", function()
	local club = {}
	for _, c in CLUB do
		club[`{c[3]}|{table.concat(c[5], ",")}`] = c[1]
	end
	for i, l in HouseLookData.CUSTOMERS do
		local k = `{l.hair.id}|{idList(l.layered)}`
		check(not club[k], `customer {i} {l.name} repeats club {club[k]}`)
	end
end)

-- each uniform's looks: the roster's staff in it wear them in order, and again past the last (HouseRules.staffLooks)
local POOL = { HwaHost = 1, HwaFront = 7, Kitchen = 3, UmbraBar = 1, EclipseStaff = 3, EclipseSecurity = 1, HallDj = 1 }

test("every roster uniform has its looks, at most one per staff in it, and no uniform is extra", function()
	for key, n in ROSTER do
		local pool = HouseLookData.STAFF[key]
		check(pool, "no looks for " .. key)
		eq(#pool, POOL[key], key .. "'s looks")
		check(#pool <= n, `{key}: {#pool} looks for {n} staff, one never worn`)
	end
	for key in HouseLookData.STAFF do
		check(ROSTER[key], "a uniform no one wears: " .. key)
	end
end)

test("a uniform's looks share its clothes and shoes (but ECLIPSE's) and differ in face, hair and skin", function()
	for key, pool in HouseLookData.STAFF do
		local first = pool[1]
		local faces, hairs, skins = {}, {}, {}
		for i, l in pool do
			local w = `{key} {i} {l.name}`
			eq(l.role, key, w .. "'s role")
			if not VARIED[key] then
				eq(idList(l.layered), idList(first.layered), w .. "'s clothes")
				eq(idList({ l.shoes.left, l.shoes.right }), idList({ first.shoes.left, first.shoes.right }),
					w .. "'s shoes")
			end
			eq(table.concat(l.garments, ","), table.concat(first.garments, ","), w .. "'s garments")
			check(not faces[l.face.id], w .. ": a face its uniform already wears")
			check(not hairs[l.hair.id], w .. ": a hair its uniform already wears")
			check(not skins[skinKey(l.skin)], w .. ": a skin its uniform already wears")
			faces[l.face.id], hairs[l.hair.id], skins[skinKey(l.skin)] = true, true, true
		end
	end
end)

test("the uniforms' garments: the apron, the chef front, the waistcoat, and none elsewhere", function()
	for key, pool in HouseLookData.STAFF do
		for i, l in pool do
			eq(table.concat(l.garments, ","), UNIFORM_GARMENTS[key] or "", `{key} {i} {l.name}'s garments`)
		end
	end
end)

test("every garment a look names is one of Garments' kinds", function()
	local kinds = {}
	for kind in Garments.KINDS do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	eq(table.concat(kinds, ","), "Apron,ChefFront,Waistcoat", "Garments.KINDS")
	for _, e in allLooks() do
		for _, g in e.look.garments do
			check(Garments.KINDS[g], `{e.where}: no garment {g}`)
		end
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
